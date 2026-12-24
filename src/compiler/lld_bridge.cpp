// =============================================================================
// Lapis In-Process LLVM LLD Bridge & 32 MB Isolated Compiler Engine Thread IPC
// =============================================================================
// 1. Wraps LLVM 24 LLD (`lld-link`, `ld.lld`, `ld64.lld`, `wasm-ld`) in a
//    re-entrant in-process C ABI (`lapis_lld_link` / `lapis_compiler_lld`).
// 2. Hosts the Crystal compiler runtime on a dedicated persistent 32 MB stack
//    OS thread (`lapis_compiler_engine_loop`) and bridges `lapis_compiler_init`
//    and `lapis_compiler_build` across a pure C++ mutex/condvar event queue.
//    This guarantees:
//      - Caller threads (`plugin.dll`, `libplugin.so`, `lapis.exe`) NEVER run
//        compiler-DLL Crystal code (zero TLS `Thread.current` or BoehmGC clash).
//      - Progress & diagnostic callbacks execute directly on the caller's own
//        Crystal thread!
//      - Deep recursive AST / LLVM passes always have a full 32 MB stack.
// =============================================================================

#include "lld/Common/Driver.h"
#include "llvm/ADT/ArrayRef.h"
#include "llvm/Support/CommandLine.h"
#include "llvm/Support/CrashRecoveryContext.h"
#include "llvm/Support/raw_ostream.h"

#include <atomic>
#include <condition_variable>
#include <cstring>
#include <deque>
#include <mutex>
#include <string>
#include <vector>

#if defined(_WIN32)
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#elif defined(__EMSCRIPTEN__)
#include <cstdio>
#include <cstdlib>
#include <emscripten.h>
#include <unistd.h>
#else
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <pthread.h>
#include <unistd.h>
#endif

#if defined(_WIN32)
LLD_HAS_DRIVER(coff)
LLD_HAS_DRIVER(mingw)
#endif
#if !defined(__EMSCRIPTEN__)
LLD_HAS_DRIVER(elf)
LLD_HAS_DRIVER(macho)
#endif
LLD_HAS_DRIVER(wasm)

namespace lld {
int unsafeLldMain(llvm::ArrayRef<const char *> args,
                  llvm::raw_ostream &stdoutOS, llvm::raw_ostream &stderrOS,
                  llvm::ArrayRef<DriverDef> drivers, bool exitEarly);
} // namespace lld

#if defined(_WIN32)
#define LAPIS_EXPORT extern "C" __declspec(dllexport)
#else
#define LAPIS_EXPORT extern "C" __attribute__((visibility("default")))
#endif

#if defined(__EMSCRIPTEN__)
extern "C" void GC_init();
extern "C" int GC_is_init_called();
extern "C" void GC_gcollect_and_unmap();
extern "C" int lapis_compiler_wasm_init_impl(const char *cache_dir);
extern "C" int lapis_compiler_wasm_build_impl(const char *request_json);

// Crystal's LLVM bindings reference LLVMLinkInMCJIT even with -Dwithout_interpreter,
// and LLVM's CrashRecoveryContext::HandleCrash (POSIX SIGSEGV handler, unreachable in Wasm)
// references emscripten_longjmp when LLVM static archives are built with -fno-exceptions.
extern "C" void LLVMLinkInMCJIT(void) {}
extern "C" void emscripten_longjmp(uintptr_t, int) { abort(); }

EM_JS(void, js_wasm_push_progress,
      (int stage_idx, int total_stages, const char *stage_name,
       double elapsed_ms, double heap_mb),
      {
        if (typeof self !== 'undefined' &&
            typeof self.__lapisWorkerOnProgress === 'function') {
          self.__lapisWorkerOnProgress(
              stage_idx, total_stages,
              stage_name ? UTF8ToString(stage_name) : "", elapsed_ms, heap_mb);
        }
      });

EM_JS(void, js_wasm_push_diag, (const char *diag_json), {
  if (typeof self !== 'undefined' &&
      typeof self.__lapisWorkerOnDiag === 'function') {
    self.__lapisWorkerOnDiag(diag_json ? UTF8ToString(diag_json) : '{}');
  }
});

EM_JS(int, js_wasm_is_cancelled, (), {
  if (typeof self !== 'undefined' &&
      typeof self.__lapisWorkerCheckCancel === 'function') {
    return self.__lapisWorkerCheckCancel() | 0;
  }
  return 0;
});
#elif !defined(_WIN32)
extern "C" void GC_init();
extern "C" int GC_is_init_called();
extern "C" void GC_gcollect_and_unmap();
extern "C" void GC_set_free_space_divisor(unsigned int);
extern "C" void GC_set_suspend_signal(int);
extern "C" void GC_set_thr_restart_signal(int);
extern "C" int GC_pthread_create(pthread_t *new_thread,
                                 const pthread_attr_t *attr,
                                 void *(*start_routine)(void *), void *arg);
extern "C" int GC_pthread_detach(pthread_t thread);

static void configure_isolated_compiler_gc_signals() {
#if (defined(SIGRTMIN) && defined(SIGRTMAX)) ||                                \
    (defined(__SIGRTMIN) && defined(__SIGRTMAX))
#if defined(SIGRTMIN)
  int rt_min = SIGRTMIN;
  int rt_max = SIGRTMAX;
#else
  int rt_min = __SIGRTMIN;
  int rt_max = __SIGRTMAX;
#endif
  char env_key[64];
  std::snprintf(env_key, sizeof(env_key), "LIBGODOT_GC_SIGNAL_OFFSET_%d",
                static_cast<int>(getpid()));
  const char *env_val = std::getenv(env_key);
  int offset = (env_val && *env_val) ? std::atoi(env_val) : 0;
  char next_buf[16];
  std::snprintf(next_buf, sizeof(next_buf), "%d", offset + 1);
  setenv(env_key, next_buf, 1);
#if defined(__ANDROID__)
  int base = rt_min + 2 + (offset * 2);
#else
  int base = rt_min + 6 + (offset * 2);
#endif
  if (base + 1 <= rt_max) {
    GC_set_suspend_signal(base);
    GC_set_thr_restart_signal(base + 1);
  }
#endif
}
#endif

extern "C" void lapis_compiler_engine_loop();

typedef void (*LapisProgressCbFn)(int stage_idx, int total_stages,
                                  const char *stage_name, double elapsed_ms,
                                  double heap_mb, void *user_data);
typedef void (*LapisDiagCbFn)(const char *diag_json, void *user_data);

namespace {

constexpr size_t kEngineStackBytes = 32ULL * 1024ULL * 1024ULL; // 32 MB

enum EngineCmd : int {
  kCmdNone = 0,
  kCmdInit = 1,
  kCmdBuild = 2,
};

struct EngineEvent {
  bool is_diag = false;
  int stage_idx = 0;
  int total_stages = 0;
  double elapsed_ms = 0.0;
  double heap_mb = 0.0;
  std::string text;
};

struct EngineState {
  std::mutex lld_mutex;
  std::mutex caller_mutex;
  std::mutex ipc_mutex;
  std::condition_variable ipc_cv_engine;
  std::condition_variable ipc_cv_caller;

  bool engine_thread_started = false;
  bool engine_ready = false;
  bool async_active = false;
  std::string version_banner =
      "Lapis Embedded Crystal (LLVM 24 + In-Process LLD)";

  EngineCmd pending_cmd = kCmdNone;
  std::string pending_payload;
  bool cmd_done = false;
  int cmd_exit_code = 0;
  std::atomic<bool> cancel_requested{false};
  std::deque<EngineEvent> events;
};

// Heap-allocated immortal singleton: prevents glibc `__cxa_finalize` at process
// exit from invoking `pthread_cond_destroy` on `ipc_cv_engine` while the
// detached persistent compiler thread is parked in `pthread_cond_wait`.
EngineState &state() {
  static EngineState *s = new EngineState();
  return *s;
}

#if defined(_WIN32)
DWORD WINAPI engine_thread_proc(LPVOID) {
  lapis_compiler_engine_loop();
  return 0;
}
#elif defined(__EMSCRIPTEN__)
// WebWorker compiler executes directly on the dedicated Worker OS thread.
#elif defined(__ANDROID__)
void *engine_thread_proc(void *) {
  // CRITICAL (Android): `liblapis_compiler.so` links its own private static
  // `libgc.a` (separate from `libplugin.so`'s static `libgc.a`). Initialize it
  // exclusively inside this raw `pthread_create` worker thread so caller
  // threads are never cross-registered across two BoehmGC instances.
  configure_isolated_compiler_gc_signals();
  GC_set_free_space_divisor(5);
  GC_init();
  lapis_compiler_engine_loop();
  return nullptr;
}
#else
void *engine_thread_proc(void *) {
  lapis_compiler_engine_loop();
  return nullptr;
}
#endif

bool ensure_engine_started() {
  EngineState &st = state();
  std::unique_lock<std::mutex> lk(st.ipc_mutex);
  if (st.engine_ready) {
    return true;
  }
  if (!st.engine_thread_started) {
    st.engine_thread_started = true;
#if defined(_WIN32)
    DWORD tid = 0;
    HANDLE h = CreateThread(nullptr, kEngineStackBytes, engine_thread_proc,
                            nullptr, 0, &tid);
    if (!h) {
      st.engine_thread_started = false;
      return false;
    }
    CloseHandle(h);
#elif defined(__EMSCRIPTEN__)
    st.engine_ready = true;
    return true;
#elif defined(__ANDROID__)
    pthread_attr_t attr;
    pthread_attr_init(&attr);
    if (pthread_attr_setstacksize(&attr, 64ULL * 1024ULL * 1024ULL) != 0) {
      pthread_attr_setstacksize(&attr, kEngineStackBytes);
    }
    pthread_t thr;
    int rc = pthread_create(&thr, &attr, engine_thread_proc, nullptr);
    pthread_attr_destroy(&attr);
    if (rc != 0) {
      st.engine_thread_started = false;
      return false;
    }
    pthread_detach(thr);
#else
    // Linux & macOS link shared `libgc.so.1` / `libgc.1.dylib`. Only initialize
    // BoehmGC if the host process has not already initialized it, then spawn
    // the 128 MB compiler worker thread via `GC_pthread_create` so its stack is
    // registered in the shared collector before `Crystal::init_runtime` runs.
    if (!GC_is_init_called()) {
      configure_isolated_compiler_gc_signals();
      GC_init();
    }
    pthread_attr_t attr;
    pthread_attr_init(&attr);
    if (pthread_attr_setstacksize(&attr, 128ULL * 1024ULL * 1024ULL) != 0) {
      if (pthread_attr_setstacksize(&attr, 64ULL * 1024ULL * 1024ULL) != 0) {
        pthread_attr_setstacksize(&attr, kEngineStackBytes);
      }
    }
    pthread_t thr;
    int rc = GC_pthread_create(&thr, &attr, engine_thread_proc, nullptr);
    pthread_attr_destroy(&attr);
    if (rc != 0) {
      st.engine_thread_started = false;
      return false;
    }
    GC_pthread_detach(thr);
#endif
  }
  st.ipc_cv_caller.wait(lk, [&st] { return st.engine_ready; });
  return st.engine_ready;
}

int dispatch_engine_cmd(EngineCmd cmd, const char *payload,
                        LapisProgressCbFn progress_cb, LapisDiagCbFn diag_cb,
                        void *user_data) {
  EngineState &st = state();
  std::lock_guard<std::mutex> caller_lk(st.caller_mutex);
  if (!ensure_engine_started()) {
    return 1;
  }

  {
    std::lock_guard<std::mutex> lk(st.ipc_mutex);
    st.events.clear();
    st.cmd_done = false;
    st.cmd_exit_code = 1;
    st.cancel_requested.store(false, std::memory_order_relaxed);
    st.pending_payload = payload ? payload : "";
    st.pending_cmd = cmd;
  }
  st.ipc_cv_engine.notify_one();

  std::vector<EngineEvent> batch;
  while (true) {
    batch.clear();
    bool finished = false;
    int exit_code = 1;
    {
      std::unique_lock<std::mutex> lk(st.ipc_mutex);
      st.ipc_cv_caller.wait(
          lk, [&st] { return !st.events.empty() || st.cmd_done; });
      while (!st.events.empty()) {
        batch.push_back(std::move(st.events.front()));
        st.events.pop_front();
      }
      finished = st.cmd_done;
      exit_code = st.cmd_exit_code;
    }

    for (const auto &ev : batch) {
      if (ev.is_diag) {
        if (diag_cb) {
          diag_cb(ev.text.c_str(), user_data);
        }
      } else {
        if (progress_cb) {
          progress_cb(ev.stage_idx, ev.total_stages, ev.text.c_str(),
                      ev.elapsed_ms, ev.heap_mb, user_data);
        }
      }
    }

    if (finished) {
      return exit_code;
    }
  }
}

} // namespace

// =============================================================================
// Engine-Side IPC Hooks (invoked exclusively by `lapis_compiler_engine_loop`)
// =============================================================================

extern "C" void lapis_ipc_signal_ready(const char *version_banner) {
  EngineState &st = state();
  {
    std::lock_guard<std::mutex> lk(st.ipc_mutex);
    if (version_banner && version_banner[0]) {
      st.version_banner = version_banner;
    }
    st.engine_ready = true;
  }
  st.ipc_cv_caller.notify_all();
}

extern "C" int lapis_ipc_wait_command(const char **out_payload) {
  EngineState &st = state();
  std::unique_lock<std::mutex> lk(st.ipc_mutex);
  st.ipc_cv_engine.wait(lk, [&st] { return st.pending_cmd != kCmdNone; });
  int cmd = static_cast<int>(st.pending_cmd);
  st.pending_cmd = kCmdNone;
  if (out_payload) {
    *out_payload = st.pending_payload.c_str();
  }
  return cmd;
}

extern "C" void lapis_ipc_push_progress(int stage_idx, int total_stages,
                                        const char *stage_name,
                                        double elapsed_ms, double heap_mb) {
#if defined(__EMSCRIPTEN__)
  js_wasm_push_progress(stage_idx, total_stages, stage_name, elapsed_ms,
                        heap_mb);
#else
  EngineState &st = state();
  {
    std::lock_guard<std::mutex> lk(st.ipc_mutex);
    EngineEvent ev;
    ev.is_diag = false;
    ev.stage_idx = stage_idx;
    ev.total_stages = total_stages;
    ev.elapsed_ms = elapsed_ms;
    ev.heap_mb = heap_mb;
    ev.text = stage_name ? stage_name : "";
    st.events.push_back(std::move(ev));
  }
  st.ipc_cv_caller.notify_one();
#endif
}

extern "C" void lapis_ipc_push_diag(const char *diag_json) {
#if defined(__EMSCRIPTEN__)
  js_wasm_push_diag(diag_json);
#else
  EngineState &st = state();
  {
    std::lock_guard<std::mutex> lk(st.ipc_mutex);
    EngineEvent ev;
    ev.is_diag = true;
    ev.text = diag_json ? diag_json : "";
    st.events.push_back(std::move(ev));
  }
  st.ipc_cv_caller.notify_one();
#endif
}

extern "C" int lapis_ipc_is_cancelled() {
#if defined(__EMSCRIPTEN__)
  if (js_wasm_is_cancelled() != 0) {
    return 1;
  }
#endif
  return state().cancel_requested.load(std::memory_order_relaxed) ? 1 : 0;
}

extern "C" void lapis_ipc_complete_command(int exit_code) {
#if !defined(_WIN32)
  GC_gcollect_and_unmap();
#endif
  EngineState &st = state();
  {
    std::lock_guard<std::mutex> lk(st.ipc_mutex);
    st.cmd_exit_code = exit_code;
    st.cmd_done = true;
  }
  st.ipc_cv_caller.notify_all();
}

// =============================================================================
// Public C ABI Exports (`lapis_compiler_*` & `lapis_lld_link`)
// =============================================================================

LAPIS_EXPORT int lapis_lld_link(int argc, const char **argv, char *diag_buf,
                                int diag_buf_cap) {
  if (argc <= 0 || !argv) {
    if (diag_buf && diag_buf_cap > 0) {
      diag_buf[0] = '\0';
    }
    return 1;
  }

  std::lock_guard<std::mutex> lock(state().lld_mutex);

  std::string out_str;
  std::string err_str;
  llvm::raw_string_ostream out_os(out_str);
  llvm::raw_string_ostream err_os(err_str);

  llvm::ArrayRef<const char *> args(argv, argv + argc);
#if defined(_WIN32)
  const lld::DriverDef drivers[] = {
      {lld::WinLink, &lld::coff::link},
      {lld::Gnu, &lld::elf::link},
      {lld::MinGW, &lld::mingw::link},
      {lld::Darwin, &lld::macho::link},
      {lld::Wasm, &lld::wasm::link},
  };
#elif defined(__EMSCRIPTEN__)
  const lld::DriverDef drivers[] = {
      {lld::Wasm, &lld::wasm::link},
  };
#else
  const lld::DriverDef drivers[] = {
      {lld::Gnu, &lld::elf::link},
      {lld::Darwin, &lld::macho::link},
      {lld::Wasm, &lld::wasm::link},
  };
#endif

  int ret_code = 1;
#if defined(_WIN32)
  static bool s_crc_init = false;
  if (!s_crc_init) {
    llvm::CrashRecoveryContext::Enable();
    s_crc_init = true;
  }
  lld::Result res = lld::lldMain(args, out_os, err_os, drivers);
  ret_code = res.retCode;
#else
  // On POSIX (Linux, macOS, Android ART), never install CrashRecoveryContext
  // signal handlers over BoehmGC / libsigchain SIGSEGV/SIGBUS handlers.
  ret_code =
      lld::unsafeLldMain(args, out_os, err_os, drivers, /*exitEarly=*/false);
#endif

  // Reset any process-wide `-mllvm` cl::opt mutations (such as `wasm-ld`'s
  // `-exception-model=wasm`, `-wasm-enable-sjlj`, `-wasm-use-legacy-eh`, or
  // `-disable-lsr`) back to their defaults so subsequent native x86_64/aarch64
  // TargetMachine compilations on the persistent compiler thread stay isolated.
  llvm::cl::ResetAllOptionOccurrences();

  out_os.flush();
  err_os.flush();

  if (diag_buf && diag_buf_cap > 0) {
    std::string combined = err_str;
    if (!out_str.empty()) {
      if (!combined.empty() && combined.back() != '\n') {
        combined.push_back('\n');
      }
      combined += out_str;
    }
    size_t copy_len = combined.size();
    if (copy_len >= static_cast<size_t>(diag_buf_cap)) {
      copy_len = static_cast<size_t>(diag_buf_cap - 1);
    }
    if (copy_len > 0) {
      std::memcpy(diag_buf, combined.data(), copy_len);
    }
    diag_buf[copy_len] = '\0';
  }

  return ret_code;
}

LAPIS_EXPORT const char *lapis_compiler_version() {
  ensure_engine_started();
  return state().version_banner.c_str();
}

LAPIS_EXPORT int lapis_compiler_init(const char *cache_dir) {
  return dispatch_engine_cmd(kCmdInit, cache_dir ? cache_dir : "", nullptr,
                             nullptr, nullptr);
}

LAPIS_EXPORT int lapis_compiler_build(const char *request_json,
                                      void *progress_cb, void *diag_cb,
                                      void *user_data) {
  if (!request_json) {
    return 1;
  }
  return dispatch_engine_cmd(kCmdBuild, request_json,
                             reinterpret_cast<LapisProgressCbFn>(progress_cb),
                             reinterpret_cast<LapisDiagCbFn>(diag_cb),
                             user_data);
}

LAPIS_EXPORT void lapis_compiler_cancel() {
  state().cancel_requested.store(true, std::memory_order_relaxed);
}

// Non-blocking async dispatch: wakes the 32 MB compiler thread and returns
// immediately without spawning any caller-side BoehmGC thread.
LAPIS_EXPORT int lapis_compiler_start_build(const char *request_json) {
  if (!request_json) {
    return 1;
  }
  EngineState &st = state();
  if (!st.caller_mutex.try_lock()) {
    return 2; // Another build is already active
  }
  if (!ensure_engine_started()) {
    st.caller_mutex.unlock();
    return 1;
  }
  {
    std::lock_guard<std::mutex> lk(st.ipc_mutex);
    st.events.clear();
    st.cmd_done = false;
    st.cmd_exit_code = 1;
    st.async_active = true;
    st.cancel_requested.store(false, std::memory_order_relaxed);
    st.pending_payload = request_json;
    st.pending_cmd = kCmdBuild;
  }
  st.ipc_cv_engine.notify_one();
  return 0;
}

// Non-blocking poll invoked from Godot's main thread (`_process`): drains any
// queued stage/diagnostic events and returns 1 when finished (0 while running).
LAPIS_EXPORT int lapis_compiler_poll(void *progress_cb, void *diag_cb,
                                     void *user_data, int *out_exit_code) {
  EngineState &st = state();
  std::vector<EngineEvent> batch;
  bool finished = false;
  int exit_code = 1;
  bool was_active = false;
  {
    std::lock_guard<std::mutex> lk(st.ipc_mutex);
    if (!st.async_active) {
      if (out_exit_code) {
        *out_exit_code = st.cmd_exit_code;
      }
      return 1;
    }
    was_active = true;
    while (!st.events.empty()) {
      batch.push_back(std::move(st.events.front()));
      st.events.pop_front();
    }
    finished = st.cmd_done;
    exit_code = st.cmd_exit_code;
    if (finished) {
      st.async_active = false;
    }
  }

  auto p_cb = reinterpret_cast<LapisProgressCbFn>(progress_cb);
  auto d_cb = reinterpret_cast<LapisDiagCbFn>(diag_cb);
  for (const auto &ev : batch) {
    if (ev.is_diag) {
      if (d_cb) {
        d_cb(ev.text.c_str(), user_data);
      }
    } else {
      if (p_cb) {
        p_cb(ev.stage_idx, ev.total_stages, ev.text.c_str(), ev.elapsed_ms,
             ev.heap_mb, user_data);
      }
    }
  }

  if (finished && was_active) {
    if (out_exit_code) {
      *out_exit_code = exit_code;
    }
    st.caller_mutex.unlock();
    return 1;
  }
  return 0;
}

LAPIS_EXPORT int lapis_compiler_lld(int argc, const char **argv, char *diag_buf,
                                    int diag_cap) {
  return lapis_lld_link(argc, argv, diag_buf, diag_cap);
}

#if defined(__EMSCRIPTEN__)
LAPIS_EXPORT int lapis_compiler_wasm_init(const char *cache_dir) {
  if (!GC_is_init_called()) {
    GC_init();
  }
  state().cancel_requested.store(false, std::memory_order_relaxed);
  return lapis_compiler_wasm_init_impl(cache_dir ? cache_dir : "");
}

LAPIS_EXPORT int lapis_compiler_wasm_build(const char *request_json) {
  if (!request_json) {
    return 1;
  }
  state().cancel_requested.store(false, std::memory_order_relaxed);
  int rc = lapis_compiler_wasm_build_impl(request_json);
  GC_gcollect_and_unmap();
  return rc;
}
#endif
