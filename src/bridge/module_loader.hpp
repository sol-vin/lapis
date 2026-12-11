#pragma once

#include "common.hpp"
#include "gdextension_api.hpp"
#include "bridge_types.hpp"
#include "gc_support.hpp"
#include "dispatch_signals.hpp"
#include "extension_instance.hpp"
#include "classdb_registry.hpp"
#include "bridge_api.hpp"

/**
 * ==============================================================================
 * LibGodot - Dynamic Library Loading, Shadow Copying & Hot-Reloading (module_loader.hpp)
 * ==============================================================================
 *
 * Architecture & Design:
 * ----------------------
 * In Godot development workflows, game logic is frequently recompiled while the Godot
 * Editor remains open. On Windows, loading a dynamic library via standard Win32 `LoadLibraryA`
 * places a mandatory shared read-lock on the file on disk. Consequently, subsequent compiler
 * invocations fail with OS error `LNK1104: cannot open file 'bin/game.dll'`.
 *
 * The Shadow Loading Subsystem resolves this invariant:
 * 1. Timestamped Shadow Copies: Instead of loading `game.dll` directly, the loader creates
 *    a uniquely named copy (`game_loaded_<PID>_<TIMESTAMP>.dll`) in the target directory.
 * 2. Unlocked Production Binary: `bin/game.dll` remains completely unlocked on disk, allowing
 *    the Crystal compiler to rebuild the game at any moment while the Godot Editor stays running.
 * 3. Hot-Reloading Trigger: When the editor detects a build completion (or receives F5/F6),
 *    Godot calls GDExtension reload. The loader sweeps orphaned shadow files and creates a new
 *    shadow copy with the latest timestamp.
 * 4. PDB Symbol Synchronization: On Windows, debuggers like radare2 require symbol files. The loader
 *    detects companion `.pdb` files and creates matching `game_loaded_<PID>_<TIMESTAMP>.pdb` files,
 *    allowing live breakpoint resolution without locking the developer's primary PDB.
 * ==============================================================================
 */

/**
 * Copies a binary file from source path to destination path.
 *
 * @param src Null-terminated path to source file.
 * @param dst Null-terminated path to destination file.
 * @return True on success; false on failure.
 *
 * Implementation Details:
 * - Windows: Uses `CopyFileA(src, dst, FALSE)` with `bFailIfExists=FALSE` to overwrite.
 * - POSIX: Performs chunked 8KB buffer transfers via kernel `open`/`read`/`write` descriptors
 *   with octal mode `0755` preserving execution permissions.
 */
inline bool bridge_copy_file(const char *src, const char *dst) {
#ifdef _WIN32
    return CopyFileA(src, dst, FALSE) != 0;
#else
    int in_fd = open(src, O_RDONLY);
    if (in_fd < 0) return false;
    int out_fd = open(dst, O_WRONLY | O_CREAT | O_TRUNC, 0755);
    if (out_fd < 0) {
        close(in_fd);
        return false;
    }
    char buf[8192];
    ssize_t bytes;
    bool success = true;
    while ((bytes = read(in_fd, buf, sizeof(buf))) > 0) {
        if (write(out_fd, buf, bytes) != bytes) {
            success = false;
            break;
        }
    }
    close(in_fd);
    close(out_fd);
    return success && (bytes >= 0);
#endif
}

/**
 * Deletes a file on disk.
 *
 * @param path Null-terminated path of the file to remove.
 */
inline void bridge_delete_file(const char *path) {
#ifdef _WIN32
    DeleteFileA(path);
#else
    unlink(path);
#endif
}

/**
 * Retrieves the operating system Process ID (PID) for the active host process.
 *
 * @return Process identifier integer.
 */
inline unsigned long bridge_get_pid() {
#ifdef _WIN32
    return (unsigned long)GetCurrentProcessId();
#else
    return (unsigned long)getpid();
#endif
}

/**
 * Retrieves a high-resolution monotonic millisecond timestamp.
 *
 * @return Monotonic time in milliseconds since system boot.
 */
inline uint64_t bridge_get_tick_count() {
#ifdef _WIN32
    return GetTickCount64();
#else
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return ((uint64_t)ts.tv_sec * 1000ULL) + ((uint64_t)ts.tv_nsec / 1000000ULL);
#endif
}

/**
 * Loads a dynamic shared library into the current process address space.
 *
 * @param path Filesystem path to the dynamic library.
 * @return Module handle (HMODULE on Windows, void* on POSIX) or nullptr on error.
 *
 * Implementation Details:
 * - Windows: Uses `LoadLibraryExA` with `LOAD_WITH_ALTERED_SEARCH_PATH` so dependent DLLs
 *   located in the same directory as the target DLL are automatically discovered.
 * - POSIX: Uses `dlopen` with `RTLD_NOW | RTLD_LOCAL | RTLD_DEEPBIND` to prefer internal symbols.
 */
#if defined(__ANDROID__) || defined(ANDROID)
#include <sys/stat.h>

static char g_android_app_cache_dir[MAX_PATH] = {0};

inline const char *bridge_get_android_cache_dir() {
    if (g_android_app_cache_dir[0] != '\0') {
        return g_android_app_cache_dir;
    }
    const char *env_cache = getenv("LAPIS_ANDROID_CACHE_DIR");
    if (env_cache && env_cache[0] != '\0' && bridge_file_exists(env_cache)) {
        strncpy(g_android_app_cache_dir, env_cache, sizeof(g_android_app_cache_dir) - 1);
        return g_android_app_cache_dir;
    }
    Dl_info dli;
    if (dladdr((void*)&bridge_get_android_cache_dir, &dli) && dli.dli_fname) {
        const char *dyn_pos = strstr(dli.dli_fname, "/dynamic_libraries/");
        if (dyn_pos && (size_t)(dyn_pos - dli.dli_fname) < sizeof(g_android_app_cache_dir)) {
            size_t len = (size_t)(dyn_pos - dli.dli_fname);
            memcpy(g_android_app_cache_dir, dli.dli_fname, len);
            g_android_app_cache_dir[len] = '\0';
            setenv("LAPIS_ANDROID_CACHE_DIR", g_android_app_cache_dir, 1);
            return g_android_app_cache_dir;
        }
    }
    int cmd_fd = open("/proc/self/cmdline", O_RDONLY);
    if (cmd_fd >= 0) {
        char pkg[256] = {0};
        ssize_t n = read(cmd_fd, pkg, sizeof(pkg) - 1);
        close(cmd_fd);
        if (n > 0) {
            pkg[n] = '\0';
            char *colon = strchr(pkg, ':');
            if (colon) *colon = '\0';
            if (pkg[0] != '\0' && strchr(pkg, '/') == nullptr) {
                char cand1[MAX_PATH] = {0};
                snprintf(cand1, sizeof(cand1), "/data/user/0/%s/cache", pkg);
                if (bridge_file_exists(cand1)) {
                    strncpy(g_android_app_cache_dir, cand1, sizeof(g_android_app_cache_dir) - 1);
                    setenv("LAPIS_ANDROID_CACHE_DIR", g_android_app_cache_dir, 1);
                    return g_android_app_cache_dir;
                }
                snprintf(cand1, sizeof(cand1), "/data/data/%s/cache", pkg);
                if (bridge_file_exists(cand1)) {
                    strncpy(g_android_app_cache_dir, cand1, sizeof(g_android_app_cache_dir) - 1);
                    setenv("LAPIS_ANDROID_CACHE_DIR", g_android_app_cache_dir, 1);
                    return g_android_app_cache_dir;
                }
            }
        }
    }
    return "";
}

inline bool bridge_stage_android_exec_so(const char *src_path, char *out_staged, size_t out_cap) {
    if (!src_path || src_path[0] == '\0' || !bridge_file_exists(src_path)) {
        return false;
    }
    const char *cache_root = bridge_get_android_cache_dir();
    if (!cache_root || cache_root[0] == '\0') {
        return false;
    }
    char exec_dir[MAX_PATH] = {0};
    snprintf(exec_dir, sizeof(exec_dir), "%s/lapis_exec", cache_root);
    mkdir(exec_dir, 0700);

    // Compute short FNV-1a directory hash so multi-addon .so names never collide
    uint32_t h = 2166136261u;
    const char *base = strrchr(src_path, '/');
    size_t dir_len = base ? (size_t)(base - src_path) : 0;
    const char *fname = base ? (base + 1) : src_path;
    for (size_t i = 0; i < dir_len; i++) {
        h ^= (uint8_t)src_path[i];
        h *= 16777619u;
    }

    snprintf(out_staged, out_cap, "%s/%08x_%s", exec_dir, h, fname);
    char meta_path[MAX_PATH] = {0};
    snprintf(meta_path, sizeof(meta_path), "%s.meta", out_staged);

    struct stat src_st;
    if (stat(src_path, &src_st) != 0) {
        return false;
    }
    char expected_meta[128] = {0};
    snprintf(expected_meta, sizeof(expected_meta), "%lld:%lld",
             (long long)src_st.st_size, (long long)src_st.st_mtime);

    if (bridge_file_exists(out_staged) && bridge_file_exists(meta_path)) {
        int mfd = open(meta_path, O_RDONLY);
        if (mfd >= 0) {
            char actual_meta[128] = {0};
            ssize_t mn = read(mfd, actual_meta, sizeof(actual_meta) - 1);
            close(mfd);
            if (mn > 0 && strcmp(actual_meta, expected_meta) == 0) {
                chmod(out_staged, 0500);
                return true;
            }
        }
    }

    // Unlink old inode first so we never mutate an active mmap'd .so in place (avoids SIGBUS)
    chmod(out_staged, 0600);
    unlink(out_staged);
    if (!bridge_copy_file(src_path, out_staged)) {
        return false;
    }
    chmod(out_staged, 0500);

    int mfd = open(meta_path, O_WRONLY | O_CREAT | O_TRUNC, 0600);
    if (mfd >= 0) {
        (void)write(mfd, expected_meta, strlen(expected_meta));
        close(mfd);
    }
    return true;
}

inline bool bridge_globalize_res_path(const char *res_uri, char *out_buf, size_t out_cap) {
    if (!out_buf || out_cap == 0) return false;
    out_buf[0] = '\0';
    if (!gd_global_get_singleton || !gd_classdb_get_method_bind || !gd_object_method_bind_ptrcall ||
        !gd_string_new_with_utf8_chars || !gd_string_to_utf8_chars) {
        return false;
    }
    void *sn_ps = make_string_name("ProjectSettings");
    GDExtensionObjectPtr ps_obj = gd_global_get_singleton(sn_ps);
    if (!ps_obj) {
        free_string_name(sn_ps);
        return false;
    }
    void *sn_gp = make_string_name("globalize_path");
    GDExtensionMethodBindPtr mb_gp = gd_classdb_get_method_bind(sn_ps, sn_gp, 3135753539ULL);
    free_string_name(sn_gp);
    free_string_name(sn_ps);
    if (!mb_gp) return false;

    uint8_t arg_str[64] = {0};
    uint8_t ret_str[64] = {0};
    gd_string_new_with_utf8_chars((GDExtensionUninitializedStringPtr)&arg_str[0], res_uri ? res_uri : "res://");
    const GDExtensionConstTypePtr args[1] = { (GDExtensionConstTypePtr)&arg_str[0] };
    gd_object_method_bind_ptrcall(mb_gp, ps_obj, args, (GDExtensionTypePtr)&ret_str[0]);
    int64_t len = gd_string_to_utf8_chars((GDExtensionConstStringPtr)&ret_str[0], out_buf, (GDExtensionInt)(out_cap - 1));
    if (gd_string_destroy) {
        gd_string_destroy((GDExtensionStringPtr)&arg_str[0]);
        gd_string_destroy((GDExtensionStringPtr)&ret_str[0]);
    }
    if (len <= 0 || (size_t)len >= out_cap) {
        out_buf[0] = '\0';
        return false;
    }
    out_buf[len] = '\0';
    while (len > 1 && (out_buf[len - 1] == '/' || out_buf[len - 1] == '\\')) {
        out_buf[--len] = '\0';
    }
    return out_buf[0] != '\0';
}
#endif

inline HMODULE bridge_load_library(const char *path) {
#ifdef _WIN32
    char abs_path[MAX_PATH] = {0};
    if (GetFullPathNameA(path, sizeof(abs_path), abs_path, NULL) > 0) {
        HMODULE h = LoadLibraryExA(abs_path, NULL, LOAD_WITH_ALTERED_SEARCH_PATH);
        if (h) return h;
    }
    HMODULE h = LoadLibraryExA(path, NULL, LOAD_WITH_ALTERED_SEARCH_PATH);
    if (!h) h = LoadLibraryA(path);
    return h;
#elif defined(__ANDROID__) || defined(ANDROID)
    if (!path || path[0] == '\0') return nullptr;
    char resolved_path_buf[MAX_PATH] = {0};
    const char *eff_path = path;
    if (path[0] != '/' && realpath(path, resolved_path_buf) != nullptr) {
        eff_path = resolved_path_buf;
    }
    // Shared storage (/storage/emulated/0, /sdcard, /mnt) is mounted MS_NOEXEC on Android;
    // stage into app_data_file (<cache>/lapis_exec) with 0500 permissions before dlopen.
    bool on_external_storage = (strncmp(eff_path, "/storage/", 9) == 0) ||
                               (strncmp(eff_path, "/sdcard/", 8) == 0) ||
                               (strncmp(eff_path, "/mnt/", 5) == 0);
    if (!on_external_storage) {
        if (strncmp(eff_path, "/data/", 6) == 0 && bridge_file_exists(eff_path)) {
            chmod(eff_path, 0500);
        }
        void *h = dlopen(eff_path, RTLD_NOW | RTLD_LOCAL);
        if (h) return h;
    }
    if (bridge_file_exists(eff_path)) {
        char staged_so[MAX_PATH] = {0};
        if (bridge_stage_android_exec_so(eff_path, staged_so, sizeof(staged_so))) {
            void *hExistingStaged = dlopen(staged_so, RTLD_NOLOAD | RTLD_NOW);
            if (hExistingStaged) return hExistingStaged;
            return dlopen(staged_so, RTLD_NOW | RTLD_LOCAL);
        }
    }
    return dlopen(eff_path, RTLD_NOW | RTLD_LOCAL);
#else
#ifdef RTLD_DEEPBIND
    return dlopen(path, RTLD_NOW | RTLD_LOCAL | RTLD_DEEPBIND);
#else
    return dlopen(path, RTLD_NOW | RTLD_LOCAL);
#endif
#endif
}

/**
 * Resolves an exported symbol address from a loaded dynamic library.
 *
 * @param hMod Loaded module handle.
 * @param proc_name Null-terminated C string of the exported function identifier.
 * @return Raw pointer to the function entry point or nullptr if not found.
 */
inline void* bridge_get_proc(HMODULE hMod, const char *proc_name) {
#ifdef _WIN32
    return (void*)GetProcAddress(hMod, proc_name);
#else
    return dlsym(hMod, proc_name);
#endif
}

/**
 * Formats the last operating system dynamic linker error into a caller-supplied buffer.
 *
 * @param out_buf Destination character buffer.
 * @param buf_size Maximum capacity of output buffer in bytes.
 */
inline void bridge_get_last_error(char *out_buf, size_t buf_size) {
#ifdef _WIN32
    DWORD err = GetLastError();
    FormatMessageA(FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_IGNORE_INSERTS,
                   NULL, err, MAKELANGID(LANG_NEUTRAL, SUBLANG_DEFAULT),
                   out_buf, (DWORD)buf_size, NULL);
#else
    const char *err = dlerror();
    if (err) {
        snprintf(out_buf, buf_size, "%s", err);
    } else {
        snprintf(out_buf, buf_size, "Unknown dlopen error");
    }
#endif
}

/**
 * Internal helper to retrieve file modification time in seconds since epoch.
 */
inline uint64_t get_file_mtime(const char *path) {
#ifdef _WIN32
    WIN32_FILE_ATTRIBUTE_DATA data;
    if (GetFileAttributesExA(path, GetFileExInfoStandard, &data)) {
        ULARGE_INTEGER uli;
        uli.LowPart = data.ftLastWriteTime.dwLowDateTime;
        uli.HighPart = data.ftLastWriteTime.dwHighDateTime;
        return (uli.QuadPart / 10000000ULL) - 11644473600ULL;
    }
    return 0;
#else
    struct stat st;
    if (stat(path, &st) == 0) {
        return (uint64_t)st.st_mtime;
    }
    return 0;
#endif
}

/** Public file modification time wrapper */
inline uint64_t bridge_get_file_mtime(const char *path) {
    return get_file_mtime(path);
}

/** Tracking structure for a dynamically loaded Crystal module */
struct LoadedModuleInfo {
    HMODULE handle;       /** OS module handle */
    uint64_t mtime;       /** Modification timestamp when loaded */
};

static HMODULE g_hGame = NULL;
static std::vector<HMODULE> g_loaded_modules;
static std::unordered_map<std::string, LoadedModuleInfo> g_loaded_modules_map;
static std::unordered_set<std::string> g_loaded_module_paths;
static std::vector<std::string> g_created_shadow_files;
static std::unordered_set<std::string> g_scanned_shadow_dirs;

/**
 * Scans the bridge directory and removes stale temporary shadow copies
 * (`*_loaded_*.dll/so/pdb`) left behind by closed or crashed editor sessions.
 *
 * @param dir Target directory containing bridge and game libraries.
 *
 * Safety & Segments:
 * - Segment 1: Scans for shadow DLL files matching `*_loaded_*.dll`.
 * - Segment 2: Scans for shadow PDB debug symbols matching `*_loaded_*.pdb`.
 * - Segment 3: POSIX directory iteration with `opendir`/`readdir` filtering for `_loaded_`.
 */
inline void cleanup_old_shadow_dlls(const char *dir) {
    if (!dir || dir[0] == '\0') return;
    g_scanned_shadow_dirs.insert(std::string(dir));
#ifdef _WIN32
    // --- Segment 1: Win32 Shadow DLL Scan & Removal ---
    char search_pattern[MAX_PATH];
    snprintf(search_pattern, sizeof(search_pattern), "%s\\*_loaded_*.dll", dir);

    WIN32_FIND_DATAA fd;
    HANDLE hFind = FindFirstFileA(search_pattern, &fd);
    if (hFind != INVALID_HANDLE_VALUE) {
        do {
            char file_path[MAX_PATH];
            snprintf(file_path, sizeof(file_path), "%s\\%s", dir, fd.cFileName);
            DeleteFileA(file_path);
        } while (FindNextFileA(hFind, &fd));
        FindClose(hFind);
    }

    // --- Segment 2: Win32 Shadow PDB Scan & Removal ---
    snprintf(search_pattern, sizeof(search_pattern), "%s\\*_loaded_*.pdb", dir);
    hFind = FindFirstFileA(search_pattern, &fd);
    if (hFind != INVALID_HANDLE_VALUE) {
        do {
            char file_path[MAX_PATH];
            snprintf(file_path, sizeof(file_path), "%s\\%s", dir, fd.cFileName);
            DeleteFileA(file_path);
        } while (FindNextFileA(hFind, &fd));
        FindClose(hFind);
    }
#else
    // --- Segment 3: POSIX Shadow Library Scan & Removal ---
    DIR *d = opendir(dir);
    if (!d) return;
    struct dirent *entry;
    while ((entry = readdir(d)) != nullptr) {
        if (strstr(entry->d_name, "_loaded_") != nullptr) {
            char file_path[MAX_PATH];
            snprintf(file_path, sizeof(file_path), "%s/%s", dir, entry->d_name);
            unlink(file_path);
        }
    }
    closedir(d);
#endif
}

/**
 * Unloads all loaded Crystal game and addon modules and resets internal tracking.
 * Called when extension count reaches zero or during engine shutdown.
 * Re-sweeps scanned directories to clean up unlocked shadow copies.
 *
 * NOTE: We deliberately do NOT call FreeLibrary/dlclose on Crystal modules here
 * because the Boehm GC runtime registers CRT TLS callbacks and thread exit handlers
 * that dereference module virtual memory during process termination. Calling
 * FreeLibrary unmaps those addresses before the CRT finishes, causing C0000005.
 * The OS reclaims all module memory and file locks cleanly when the process terminates,
 * and cleanup_old_shadow_dlls sweeps all unlocked shadow copies on start, reload, and exit.
 */
typedef void (*CrystalLifecycleFn)();
static std::unordered_map<std::string, CrystalLifecycleFn> g_module_frame_callbacks;
static std::unordered_map<std::string, CrystalLifecycleFn> g_module_main_loop_shutdown_callbacks;

inline void bridge_on_main_loop_frame() {
    for (auto &kv : g_library_frame_callbacks) {
        for (auto fn : kv.second) {
            if (fn) {
                fn();
            }
        }
    }
    if (g_library_frame_callbacks.empty()) {
        for (auto &kv : g_module_frame_callbacks) {
            if (kv.second) {
                kv.second();
            }
        }
    }
}

inline void bridge_on_main_loop_shutdown() {
    for (auto &kv : g_library_main_loop_shutdown_callbacks) {
        auto &cbs = kv.second;
        for (auto it = cbs.rbegin(); it != cbs.rend(); ++it) {
            if (*it) {
                (*it)();
            }
        }
    }
    if (g_library_main_loop_shutdown_callbacks.empty()) {
        for (auto &kv : g_module_main_loop_shutdown_callbacks) {
            if (kv.second) {
                kv.second();
            }
        }
    }
}

inline void unload_crystal_game_library() {
    // Re-sweep all recorded directories where shadow copies were present
    for (const auto &d : g_scanned_shadow_dirs) {
        cleanup_old_shadow_dlls(d.c_str());
    }

    g_library_frame_callbacks.clear();
    g_library_main_loop_shutdown_callbacks.clear();
    g_module_frame_callbacks.clear();
    g_module_main_loop_shutdown_callbacks.clear();
    g_created_shadow_files.clear();
    g_loaded_module_paths.clear();
    g_loaded_modules_map.clear();
    g_loaded_modules.clear();
    g_hGame = NULL;
}

/**
 * Determines whether the bridge should create a temporary shadow copy
 * (`game_loaded_<PID>_<timestamp>.dll/so`) before loading the Crystal library.
 *
 * Rules:
 * 1. Disabled on mobile/embedded targets (Android) where filesystems are sandboxed.
 * 2. Disabled in standalone game runtime (`!is_editor_active()`), where recompilation is not occurring.
 * 3. Can be explicitly disabled via `LIBGODOT_NO_SHADOW=1` or `LIBGODOT_HOT_RELOAD=0`.
 */
inline bool bridge_should_use_shadow_copy() {
#ifndef _WIN32
    return false;
#else
    if (!is_editor_active()) {
        return false;
    }
    const char *no_shadow = getenv("LIBGODOT_NO_SHADOW");
    if (no_shadow && (strcmp(no_shadow, "1") == 0 || strcmp(no_shadow, "true") == 0)) {
        return false;
    }
    const char *hot_reload = getenv("LIBGODOT_HOT_RELOAD");
    if (hot_reload && (strcmp(hot_reload, "0") == 0 || strcmp(hot_reload, "false") == 0)) {
        return false;
    }
    return true;
#endif
}

/**
 * Checks whether a library filename represents a core runtime dependency or system DLL
 * (such as Boehm GC, PCRE2, OpenSSL, LLVM, zlib, etc.) that should not be dynamically
 * loaded as a Crystal game/addon module.
 */
inline bool is_runtime_dependency_library(const char *name) {
    if (!name || name[0] == '\0' || name[0] == '.' || name[0] == '~') return true;
    if (strstr(name, "crystal_bridge") != nullptr) return true;
    if (strstr(name, "_loaded_") != nullptr) return true;
    if (strstr(name, "plugin") != nullptr) return true;

    // Convert filename to lowercase for case-insensitive matching
    std::string lower(name);
    for (char &c : lower) {
        c = (char)tolower((unsigned char)c);
    }

    const char *ignored_patterns[] = {
        "crystal_bridge",
        "lapis_compiler",
        "libgodot",
        "gc.dll",
        "libgc",
        "iconv",
        "pcre2",
        "libssl",
        "libcrypto",
        "libvlc",
        "libxml",
        "llvm",
        "yaml",
        "zlib",
        "libz",
        "vcruntime",
        "msvcp",
        "ucrtbase",
        "api-ms-win"
    };

    for (const char *pat : ignored_patterns) {
        if (lower.find(pat) != std::string::npos) {
            return true;
        }
    }

    return false;
}

/**
 * Locates, shadow-copies, loads, and initializes the Crystal game library (game.dll / game.so).
 *
 * @param p_library Opaque handle to the active GDExtension library.
 *
 * Internal Execution Segments:
 * - Segment 1: Resolve the bridge directory from own loaded module address.
 * - Segment 2: Query GDExtension library path via `gd_get_library_path` for multi-addon isolation.
 * - Segment 3: Clean up stale shadow copies from previous closed editor sessions.
 * - Segment 4: Construct platform-specific candidate binary names (plugin, game, addon).
 * - Segment 5: Enumerate bridge directory for any custom addon DLL/SO files.
 * - Segment 6: Fall back to project relative paths if bridge is in an addon subfolder.
 * - Segment 7: Preload Win32 runtime dependencies (gc.dll, iconv-2.dll, pcre2-8.dll).
 * - Segment 8: Canonicalize paths and filter against already loaded module sets.
 * - Segment 9: Perform timestamped shadow copy on Windows (preventing compiler file lock).
 * - Segment 10: Copy companion .pdb for radare2 source-level debugging of shadow DLL.
 * - Segment 11: Dynamic LoadLibrary, resolve `crystal_godot_init(&g_bridge_api)`, and register GC thread.
 */
#ifdef LAPIS_STATIC_BRIDGE
extern "C" void crystal_godot_init(const BridgeAPI *api);

#if defined(__EMSCRIPTEN__)
typedef void (*CrystalInitFn)(const BridgeAPI *api);

extern "C" __attribute__((used, visibility("default")))
int lapis_web_load_game_dylib(const char *dylib_name) {
    if (!dylib_name || dylib_name[0] == '\0') return 0;
    void *hMod = dlopen(dylib_name, RTLD_NOW | RTLD_LOCAL);
    if (!hMod) {
        char err_buf[256];
        bridge_get_last_error(err_buf, sizeof(err_buf));
        char log_buf[512];
        snprintf(log_buf, sizeof(log_buf), "[CrystalBridge] Web dlopen failed for %s (%s)", dylib_name, err_buf);
        godot_log_warning(log_buf, nullptr, "lapis_web_load_game_dylib", __FILE__, __LINE__);
        return 0;
    }
    CrystalInitFn init_fn = (CrystalInitFn)dlsym(hMod, "crystal_godot_init");
    if (!init_fn) {
        godot_log_error("[CrystalBridge] Missing crystal_godot_init in web game module", nullptr, "lapis_web_load_game_dylib", __FILE__, __LINE__);
        return 0;
    }
    g_classes_registered_in_current_cycle.clear();
    bool prev_plugin_flag = s_loading_plugin_module;
    s_loading_plugin_module = false;
    init_fn(&g_bridge_api);
    s_loading_plugin_module = prev_plugin_flag;

    CrystalLifecycleFn frame_fn = (CrystalLifecycleFn)dlsym(hMod, "crystal_godot_frame");
    if (frame_fn) {
        g_module_frame_callbacks["web_game"] = frame_fn;
    }
    CrystalLifecycleFn ml_shutdown_fn = (CrystalLifecycleFn)dlsym(hMod, "crystal_godot_main_loop_shutdown");
    if (ml_shutdown_fn) {
        g_module_main_loop_shutdown_callbacks["web_game"] = ml_shutdown_fn;
    }
    if (g_current_init_level >= GDEXTENSION_INITIALIZATION_EDITOR) {
        register_deferred_editor_classes();
        bridge_flush_editor_help();
    }
    return 1;
}
#endif
#endif

inline void load_crystal_game_library(GDExtensionClassLibraryPtr p_library = nullptr) {
    if (p_library) {
        g_library = p_library;
    }
#ifdef LAPIS_STATIC_BRIDGE
    if (!g_primary_library && p_library) {
        g_primary_library = p_library;
    }
    godot_log_verbose("[CrystalBridge] Initializing statically linked Crystal WebAssembly/monolithic module...");
    s_loading_plugin_module = is_editor_active();
    crystal_godot_init(&g_bridge_api);
    s_loading_plugin_module = false;
#if defined(__EMSCRIPTEN__)
    if (is_editor_active()) {
        const char *marker_path = "/tmp/.lapis_boot_dylib";
        int mfd = open(marker_path, O_RDONLY);
        if (mfd >= 0) {
            char boot_dylib[256] = {0};
            ssize_t n = read(mfd, boot_dylib, sizeof(boot_dylib) - 1);
            close(mfd);
            unlink(marker_path);
            if (n > 0) {
                boot_dylib[n] = '\0';
                char *nl = strpbrk(boot_dylib, "\r\n");
                if (nl) *nl = '\0';
                if (boot_dylib[0] != '\0') {
                    lapis_web_load_game_dylib(boot_dylib);
                }
            }
        }
    }
#endif
    return;
#endif
    char bridge_dir[MAX_PATH] = {0};

    // --- Segment 1: Bridge Directory Resolution ---
    // Identify the absolute filesystem directory containing this bridge binary using
    // its own function pointer address (`&load_crystal_game_library`).
#ifdef _WIN32
    HMODULE hBridge = NULL;
    if (GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT, (LPCSTR)&load_crystal_game_library, &hBridge)) {
        if (GetModuleFileNameA(hBridge, bridge_dir, sizeof(bridge_dir))) {
            char *slash_bwd = strrchr(bridge_dir, '\\');
            char *slash_fwd = strrchr(bridge_dir, '/');
            char *last_slash = (slash_fwd > slash_bwd) ? slash_fwd : slash_bwd;
            if (last_slash) {
                *last_slash = '\0';
            }
        }
    }
#else
    Dl_info dlinfo;
    if (dladdr((void*)&load_crystal_game_library, &dlinfo) && dlinfo.dli_fname) {
        strncpy(bridge_dir, dlinfo.dli_fname, sizeof(bridge_dir) - 1);
        char *last_slash = strrchr(bridge_dir, '/');
        if (last_slash) {
            *last_slash = '\0';
        }
    }
#if defined(__ANDROID__) || defined(ANDROID)
    (void)bridge_get_android_cache_dir();
#endif
#endif

    // --- Segment 2: GDExtension Multi-Addon Path Isolation ---
    // If multiple distinct GDExtensions share the same loaded bridge DLL in memory,
    // invoke Godot's `gd_get_library_path` on the specific library pointer to resolve
    // that addon's dedicated subfolder rather than assuming the root bridge directory.
    GDExtensionClassLibraryPtr lib_target = p_library ? p_library : g_library;
    char active_lib_res_path[MAX_PATH] = {0};
    if (gd_get_library_path && lib_target && gd_string_to_utf8_chars) {
        uint8_t gd_str_storage[64] = {0};
        GDExtensionUninitializedStringPtr gd_str = (GDExtensionUninitializedStringPtr)&gd_str_storage[0];
        gd_get_library_path(lib_target, gd_str);
        char lib_path[MAX_PATH] = {0};
        int64_t len = gd_string_to_utf8_chars((GDExtensionConstStringPtr)gd_str, lib_path, sizeof(lib_path) - 1);
        if (len >= 0 && len < (int64_t)sizeof(lib_path)) {
            lib_path[len] = '\0';
        }
        if (gd_string_destroy) {
            gd_string_destroy((GDExtensionStringPtr)gd_str);
        }

        if (lib_path[0] != '\0') {
            strncpy(active_lib_res_path, lib_path, sizeof(active_lib_res_path) - 1);

            // Ignore nested sub-project .gdextension manifests if Godot's scanner picked up
            // template/, template-addon/, performance/, test/, or examples/ subdirectories.
            if (strncmp(lib_path, "res://template/", 15) == 0 ||
                strncmp(lib_path, "res://template-addon/", 21) == 0 ||
                strncmp(lib_path, "res://performance/", 18) == 0 ||
                strncmp(lib_path, "res://test/", 11) == 0 ||
                strncmp(lib_path, "res://examples/", 15) == 0) {
                return;
            }

            if (strncmp(lib_path, "res://addons/crystal_integration/", 33) == 0 || !g_primary_library) {
                g_primary_library = lib_target;
            }

            const char *p = lib_path;
            if (strncmp(p, "res://", 6) == 0) p += 6;
#if defined(__ANDROID__) || defined(ANDROID)
            const char *dyn_strip = strstr(p, "/dynamic_libraries/");
            if (dyn_strip) {
                p = dyn_strip + strlen("/dynamic_libraries");
            }
#endif

            char resolved_addon_dir[MAX_PATH] = {0};
            if (p[0] == '/' || (p[0] != '\0' && p[1] == ':') || (p[0] == '\\' && p[1] == '\\')) {
                // p is already an absolute or Windows UNC path
                strncpy(resolved_addon_dir, p, sizeof(resolved_addon_dir) - 1);
            } else {
#if defined(__ANDROID__) || defined(ANDROID)
                // On Android Editor, OS_Android::open_dynamic_library copies ONLY libcrystal_bridge.so
                // into `<cache>/dynamic_libraries/addons/...`, while libplugin.so & libgame.so live
                // inside the real project directory (`ProjectSettings.globalize_path("res://")`).
                bool resolved_from_android_proj = false;
                char global_proj_root[MAX_PATH] = {0};
                if (bridge_globalize_res_path("res://", global_proj_root, sizeof(global_proj_root)) && global_proj_root[0] != '\0') {
                    setenv("LAPIS_ANDROID_PROJECT_DIR", global_proj_root, 1);
                    char gp_cand[MAX_PATH] = {0};
                    snprintf(gp_cand, sizeof(gp_cand), "%s/%s", global_proj_root, p);
                    if (bridge_file_exists(gp_cand)) {
                        strncpy(resolved_addon_dir, gp_cand, sizeof(resolved_addon_dir) - 1);
                        resolved_from_android_proj = true;
                    }
                }
                if (!resolved_from_android_proj && strstr(bridge_dir, "/dynamic_libraries/") != nullptr) {
                    char cwd_buf[MAX_PATH] = {0};
                    if (getcwd(cwd_buf, sizeof(cwd_buf)) != nullptr && cwd_buf[0] != '\0') {
                        char cwd_cand[MAX_PATH] = {0};
                        snprintf(cwd_cand, sizeof(cwd_cand), "%s/%s", cwd_buf, p);
                        if (bridge_file_exists(cwd_cand)) {
                            strncpy(resolved_addon_dir, cwd_cand, sizeof(resolved_addon_dir) - 1);
                            resolved_from_android_proj = true;
                        }
                    }
                    if (!resolved_from_android_proj) {
                        const char *env_proj = getenv("LAPIS_ANDROID_PROJECT_DIR");
                        if (env_proj && env_proj[0] != '\0') {
                            char env_cand[MAX_PATH] = {0};
                            snprintf(env_cand, sizeof(env_cand), "%s/%s", env_proj, p);
                            if (bridge_file_exists(env_cand)) {
                                strncpy(resolved_addon_dir, env_cand, sizeof(resolved_addon_dir) - 1);
                                resolved_from_android_proj = true;
                            }
                        }
                    }
                }
                if (!resolved_from_android_proj)
#endif
                {
                    // Find the project root prefix from the bridge_dir path
                    char *addons_pos = strstr(bridge_dir, "/addons/");
                    if (!addons_pos) addons_pos = strstr(bridge_dir, "\\addons\\");
                    if (!addons_pos) addons_pos = strstr(bridge_dir, "/addons\\");
                    if (!addons_pos) addons_pos = strstr(bridge_dir, "\\addons/");
                    if (addons_pos) {
                        size_t prefix_len = (size_t)(addons_pos - bridge_dir + 1); // includes trailing '/' or '\\'
                        snprintf(resolved_addon_dir, sizeof(resolved_addon_dir), "%.*s%s", (int)prefix_len, bridge_dir, p);
                    } else {
                        strncpy(resolved_addon_dir, p, sizeof(resolved_addon_dir) - 1);
                    }
                }
            }

            char *slash_fwd = strrchr(resolved_addon_dir, '/');
            char *slash_bwd = strrchr(resolved_addon_dir, '\\');
            char *slash = (slash_fwd > slash_bwd) ? slash_fwd : slash_bwd;
            if (slash) *slash = '\0';

            // Check if resolved_addon_dir already ends with /bin or \bin
            size_t rlen = strlen(resolved_addon_dir);
            bool already_has_bin = (rlen >= 4 && (strcmp(resolved_addon_dir + rlen - 4, "/bin") == 0 || strcmp(resolved_addon_dir + rlen - 4, "\\bin") == 0));

            if (already_has_bin) {
                if (bridge_file_exists(resolved_addon_dir)) {
                    strncpy(bridge_dir, resolved_addon_dir, sizeof(bridge_dir) - 1);
                }
            } else {
#if defined(__ANDROID__) || defined(ANDROID)
                char android_abi_subfolder[MAX_PATH] = {0};
#if defined(__x86_64__) || defined(_M_X64)
                snprintf(android_abi_subfolder, sizeof(android_abi_subfolder), "%s/bin/android/x86_64", resolved_addon_dir);
#else
                snprintf(android_abi_subfolder, sizeof(android_abi_subfolder), "%s/bin/android/arm64-v8a", resolved_addon_dir);
#endif
                if (bridge_file_exists(android_abi_subfolder)) {
                    strncpy(bridge_dir, android_abi_subfolder, sizeof(bridge_dir) - 1);
                } else
#endif
                {
                    char bin_subfolder[MAX_PATH] = {0};
                    snprintf(bin_subfolder, sizeof(bin_subfolder), "%s/bin", resolved_addon_dir);
                    if (bridge_file_exists(bin_subfolder)) {
                        strncpy(bridge_dir, bin_subfolder, sizeof(bridge_dir) - 1);
                    } else if (resolved_addon_dir[0] != '\0' && bridge_file_exists(resolved_addon_dir)) {
                        strncpy(bridge_dir, resolved_addon_dir, sizeof(bridge_dir) - 1);
                    }
                }
            }
        }
    }

    if (bridge_dir[0] != '\0') {
        char dir_log[512];
        snprintf(dir_log, sizeof(dir_log), "[CrystalBridge] Resolved bridge directory: %s", bridge_dir);
        godot_log_verbose(dir_log);
    }

    // --- Segment 3: Stale Shadow Artifact Cleanup ---
    // Remove temporary DLLs and PDBs left behind from previous engine sessions.
    cleanup_old_shadow_dlls(bridge_dir);
    {
        char root_bin_dir[MAX_PATH] = {0};
        snprintf(root_bin_dir, sizeof(root_bin_dir), "%s/../../../bin", bridge_dir);
        if (bridge_file_exists(root_bin_dir)) {
            cleanup_old_shadow_dlls(root_bin_dir);
        }
        if (bridge_file_exists("bin")) {
            cleanup_old_shadow_dlls("bin");
        }
    }

    bool use_shadow = bridge_should_use_shadow_copy();
    uint64_t ts = bridge_get_tick_count();
    unsigned long pid = bridge_get_pid();

    // --- Segment 4: Candidate Library Names by Platform ---
#ifdef _WIN32
    const char *candidate_names[] = { "plugin.dll", "game.dll", "crystal_addon.dll" };
    const char *path_sep = "\\";
    const char *shadow_ext = "dll";
#elif defined(__ANDROID__) || defined(ANDROID)
    const char *candidate_names[] = { "libplugin.so", "libgame.so", "libcrystal_addon.so" };
    const char *path_sep = "/";
    const char *shadow_ext = "so";
#elif defined(__APPLE__)
    const char *candidate_names[] = { "plugin.dylib", "game.dylib", "libgame.dylib", "crystal_addon.dylib" };
    const char *path_sep = "/";
    const char *shadow_ext = "dylib";
#else
    const char *candidate_names[] = { "plugin.so", "game.so", "crystal_addon.so" };
    const char *path_sep = "/";
    const char *shadow_ext = "so";
#endif

    std::vector<std::string> to_load;
    bool loaded_game_or_addon = false;
    bool is_crystal_integration = (strstr(bridge_dir, "crystal_integration") != nullptr) ||
                                  (strstr(bridge_dir, "addons") == nullptr);
    if (active_lib_res_path[0] != '\0' && strstr(active_lib_res_path, "addons/") != nullptr &&
        strstr(active_lib_res_path, "crystal_integration") == nullptr) {
        is_crystal_integration = false;
    }

    // --- Segment 5: Primary Directory Scanning ---
    // Check candidate binaries sitting directly adjacent to crystal_bridge.
    if (bridge_dir[0] != '\0') {
#ifdef _WIN32
        SetDllDirectoryA(bridge_dir);
#endif
        // For addons (non-crystal_integration), prioritize the addon's specific binary: addons/<name>/bin/<name>.ext
        if (!is_crystal_integration) {
            std::string bdir(bridge_dir);
            size_t bin_pos = bdir.rfind("bin");
            if (bin_pos != std::string::npos && bin_pos > 0 && (bdir[bin_pos - 1] == '/' || bdir[bin_pos - 1] == '\\')) {
                size_t name_end = bin_pos - 1;
                size_t name_start = bdir.find_last_of("/\\", name_end - 1);
                if (name_start != std::string::npos && name_start < name_end) {
                    std::string addon_name = bdir.substr(name_start + 1, name_end - name_start - 1);
                    if (!addon_name.empty()) {
                        char addon_bin_path[MAX_PATH] = {0};
#ifdef _WIN32
                        snprintf(addon_bin_path, sizeof(addon_bin_path), "%s%s%s.dll", bridge_dir, path_sep, addon_name.c_str());
#elif defined(__ANDROID__) || defined(ANDROID)
                        snprintf(addon_bin_path, sizeof(addon_bin_path), "%s%slib%s.so", bridge_dir, path_sep, addon_name.c_str());
#elif defined(__APPLE__)
                        snprintf(addon_bin_path, sizeof(addon_bin_path), "%s%slib%s.dylib", bridge_dir, path_sep, addon_name.c_str());
                        if (!bridge_file_exists(addon_bin_path)) {
                            snprintf(addon_bin_path, sizeof(addon_bin_path), "%s%s%s.dylib", bridge_dir, path_sep, addon_name.c_str());
                        }
#else
                        snprintf(addon_bin_path, sizeof(addon_bin_path), "%s%slib%s.so", bridge_dir, path_sep, addon_name.c_str());
                        if (!bridge_file_exists(addon_bin_path)) {
                            snprintf(addon_bin_path, sizeof(addon_bin_path), "%s%s%s.so", bridge_dir, path_sep, addon_name.c_str());
                        }
#endif
                        if (bridge_file_exists(addon_bin_path)) {
                            to_load.push_back(std::string(addon_bin_path));
                            loaded_game_or_addon = true;
                        }
                    }
                }
            }
        }

        for (size_t c = 0; c < sizeof(candidate_names) / sizeof(candidate_names[0]); c++) {
            bool is_plugin = (strstr(candidate_names[c], "plugin") != nullptr);
            if (!is_editor_active() && is_plugin) {
                continue; // Do not load editor plugins in standalone game runtime
            }
            if (is_plugin && !is_crystal_integration) {
                continue; // Non-crystal_integration addons never load editor plugin
            }
#if defined(__ANDROID__) || defined(ANDROID)
            if (!is_plugin && is_crystal_integration && !loaded_game_or_addon) {
                char hot_buf[MAX_PATH] = {0};
                const char *hot_env = getenv("LAPIS_ANDROID_HOT_RELOAD_SO");
                if (hot_env && hot_env[0] != '\0' && bridge_file_exists(hot_env)) {
                    strncpy(hot_buf, hot_env, sizeof(hot_buf) - 1);
                } else {
                    const char *acache = bridge_get_android_cache_dir();
                    if (acache && acache[0] != '\0') {
                        char ptr_file[MAX_PATH] = {0};
                        snprintf(ptr_file, sizeof(ptr_file), "%s/lapis_hot_reload/active_game_so_%lu.txt", acache, pid);
                        int pfd = open(ptr_file, O_RDONLY);
                        if (pfd >= 0) {
                            ssize_t pn = read(pfd, hot_buf, sizeof(hot_buf) - 1);
                            close(pfd);
                            if (pn > 0) {
                                hot_buf[pn] = '\0';
                                char *nl = strpbrk(hot_buf, "\r\n");
                                if (nl) *nl = '\0';
                                if (!bridge_file_exists(hot_buf)) {
                                    hot_buf[0] = '\0';
                                }
                            }
                        }
                    }
                }
                if (hot_buf[0] != '\0') {
                    chmod(hot_buf, 0500);
                    to_load.push_back(std::string(hot_buf));
                    loaded_game_or_addon = true;
                    continue;
                }
            }
#endif
            if (loaded_game_or_addon && !is_plugin) {
                continue;
            }
            char test_path[MAX_PATH] = {0};
            snprintf(test_path, sizeof(test_path), "%s%s%s", bridge_dir, path_sep, candidate_names[c]);
            if (bridge_file_exists(test_path)) {
                to_load.push_back(std::string(test_path));
                if (!is_plugin) {
                    loaded_game_or_addon = true;
                }
            }
        }

        // If standard names not found, search directory for any custom addon DLL/SO
        if (to_load.empty()) {
#ifdef _WIN32
            char search_pattern[MAX_PATH];
            snprintf(search_pattern, sizeof(search_pattern), "%s\\*.dll", bridge_dir);
            WIN32_FIND_DATAA fd;
            HANDLE hFind = FindFirstFileA(search_pattern, &fd);
            if (hFind != INVALID_HANDLE_VALUE) {
                do {
                    // Skip system runtime dlls and existing shadow dlls
                    if (!is_runtime_dependency_library(fd.cFileName)) {
                        char full_path[MAX_PATH];
                        snprintf(full_path, sizeof(full_path), "%s\\%s", bridge_dir, fd.cFileName);
                        to_load.push_back(std::string(full_path));
                        loaded_game_or_addon = true;
                        break; // Each addon directory only houses a single Crystal extension binary
                    }
                } while (FindNextFileA(hFind, &fd));
                FindClose(hFind);
            }
#else
            DIR *d = opendir(bridge_dir);
            if (d) {
                struct dirent *entry;
                while ((entry = readdir(d)) != nullptr) {
                    const char *name = entry->d_name;
                    size_t len = strlen(name);
                    bool is_lib = (len > 3 && strcmp(name + len - 3, ".so") == 0) ||
                                  (len > 6 && strcmp(name + len - 6, ".dylib") == 0);
                    if (is_lib && !is_runtime_dependency_library(name)) {
                        char full_path[MAX_PATH];
                        snprintf(full_path, sizeof(full_path), "%s/%s", bridge_dir, name);
                        to_load.push_back(std::string(full_path));
                        loaded_game_or_addon = true;
                        break; // Each addon directory only houses a single Crystal extension binary
                    }
                }
                closedir(d);
            }
#endif
        }

        // --- Segment 6: Relative Project Directory Traversal ---
        // If bridge sits in crystal_integration (`addons/crystal_integration/bin/`), check the root game binary and plugin.
        if (!loaded_game_or_addon && is_crystal_integration) {
            char rel_game_path[MAX_PATH] = {0};
            snprintf(rel_game_path, sizeof(rel_game_path), "%s%s..%s..%s..%sbin%sgame.%s",
                     bridge_dir, path_sep, path_sep, path_sep, path_sep, path_sep, shadow_ext);
            if (bridge_file_exists(rel_game_path)) {
                to_load.push_back(std::string(rel_game_path));
                loaded_game_or_addon = true;
            }
        }
        if (is_editor_active() && is_crystal_integration) {
            bool has_plugin = false;
            for (const auto &p : to_load) {
                if (p.find("plugin") != std::string::npos) {
                    has_plugin = true;
                    break;
                }
            }
            if (!has_plugin) {
                char rel_plugin_path[MAX_PATH] = {0};
                snprintf(rel_plugin_path, sizeof(rel_plugin_path), "%s%s..%s..%s..%sbin%splugin.%s",
                         bridge_dir, path_sep, path_sep, path_sep, path_sep, path_sep, shadow_ext);
                if (bridge_file_exists(rel_plugin_path)) {
                    to_load.insert(to_load.begin(), std::string(rel_plugin_path));
                }
            }
        }
    }

    // --- Segment 7: Windows Runtime Dependency Preloading ---
    // Ensure gc.dll, iconv-2.dll, and pcre2-8.dll are pre-loaded in memory so dynamic linkage
    // inside game.dll resolves immediately without relying on system PATH.
#ifdef _WIN32
    const char *runtime_deps[] = { "gc.dll", "iconv-2.dll", "pcre2-8.dll" };
    for (int r = 0; r < 3; r++) {
        char dep_path[MAX_PATH];
        if (bridge_dir[0] != '\0') {
            snprintf(dep_path, sizeof(dep_path), "%s\\%s", bridge_dir, runtime_deps[r]);
            LoadLibraryA(dep_path);
        }
        LoadLibraryA(runtime_deps[r]);
    }
#endif

    // --- Segment 8: Fallback Search Path Resolution ---
    bool loaded_plugin = false;
    for (const auto &p : to_load) {
        if (p.find("plugin") != std::string::npos) {
            loaded_plugin = true;
            break;
        }
    }

    if (is_crystal_integration && (!loaded_game_or_addon || (is_editor_active() && !loaded_plugin))) {
#ifdef _WIN32
        const char *fallbacks[] = {
            "bin/plugin.dll",
            "plugin.dll",
            "addons/crystal_integration/bin/plugin.dll",
            "bin/game.dll",
            "game.dll",
            "template/bin/game.dll",
            "addons/crystal_integration/bin/game.dll"
        };
#elif defined(__ANDROID__) || defined(ANDROID)
#if defined(__x86_64__) || defined(_M_X64)
        const char *fallbacks[] = {
            "addons/crystal_integration/bin/android/x86_64/libplugin.so",
            "libplugin.so",
            "addons/crystal_integration/bin/android/x86_64/libgame.so",
            "bin/android/x86_64/libgame.so",
            "libgame.so",
            "game.so"
        };
#else
        const char *fallbacks[] = {
            "addons/crystal_integration/bin/android/arm64-v8a/libplugin.so",
            "libplugin.so",
            "addons/crystal_integration/bin/android/arm64-v8a/libgame.so",
            "bin/android/arm64-v8a/libgame.so",
            "libgame.so",
            "game.so"
        };
#endif
#elif defined(__APPLE__)
        const char *fallbacks[] = {
            "bin/plugin.dylib",
            "plugin.dylib",
            "addons/crystal_integration/bin/plugin.dylib",
            "bin/game.dylib",
            "game.dylib",
            "bin/libgame.dylib",
            "libgame.dylib",
            "template/bin/game.dylib",
            "addons/crystal_integration/bin/game.dylib"
        };
#else
        const char *fallbacks[] = {
            "bin/plugin.so",
            "plugin.so",
            "addons/crystal_integration/bin/plugin.so",
            "bin/game.so",
            "game.so",
            "template/bin/game.so",
            "addons/crystal_integration/bin/game.so"
        };
#endif
        for (size_t i = 0; i < sizeof(fallbacks) / sizeof(fallbacks[0]); i++) {
            bool is_plugin = (strstr(fallbacks[i], "plugin") != nullptr);
            if (!is_editor_active() && is_plugin) {
                continue;
            }
            if (is_plugin && (!is_crystal_integration || loaded_plugin)) {
                continue;
            }
            if (loaded_game_or_addon && !is_plugin) {
                continue;
            }
            if (bridge_file_exists(fallbacks[i])) {
                if (is_plugin) {
                    to_load.insert(to_load.begin(), std::string(fallbacks[i]));
                    loaded_plugin = true;
                } else {
                    to_load.push_back(std::string(fallbacks[i]));
                    loaded_game_or_addon = true;
                }
            }
        }
    }

#if defined(__ANDROID__) || defined(ANDROID)
    // On Android, if not found on filesystem, try loading directly via linker search path
    if (to_load.empty()) {
        HMODULE hSys = bridge_load_library("libgame.so");
        if (hSys) {
            godot_log_verbose("[CrystalBridge] Loaded game library via system dlopen('libgame.so')");
            g_hGame = hSys;
            g_loaded_modules.push_back(hSys);
            typedef void (*CrystalInitFn)(const BridgeAPI *api);
            CrystalInitFn init_fn = (CrystalInitFn)bridge_get_proc(hSys, "crystal_godot_init");
            if (init_fn) init_fn(&g_bridge_api);
            return;
        }
    }
#endif

    if (to_load.empty()) {
        godot_log_print("[CrystalBridge] No game or plugin library found yet. Click 'Build Crystal' in the editor to compile your project.");
        return;
    }

    typedef void (*CrystalInitFn)(const BridgeAPI *api);

    std::unordered_set<std::string> loaded_in_pass;

    // --- Segment 9: Module Processing, Shadow Copying & Loading ---
    for (size_t i = 0; i < to_load.size(); i++) {
        const std::string &candidate_path = to_load[i];
        char canonical_path[MAX_PATH] = {0};
#ifdef _WIN32
        if (_fullpath(canonical_path, candidate_path.c_str(), MAX_PATH)) {
            for (char *p = canonical_path; *p; p++) {
                if (*p == '/') *p = '\\';
                *p = (char)tolower(*p);
            }
        } else {
            snprintf(canonical_path, sizeof(canonical_path), "%s", candidate_path.c_str());
        }
#else
        if (realpath(candidate_path.c_str(), canonical_path) == nullptr) {
            snprintf(canonical_path, sizeof(canonical_path), "%s", candidate_path.c_str());
        }
#endif
        if (loaded_in_pass.count(canonical_path) > 0) {
            continue;
        }
        loaded_in_pass.insert(canonical_path);

        uint64_t current_mtime = bridge_get_file_mtime(candidate_path.c_str());
        auto map_it = g_loaded_modules_map.find(canonical_path);
        bool is_already_loaded = (map_it != g_loaded_modules_map.end());
        bool is_plugin = (strstr(candidate_path.c_str(), "plugin") != nullptr);

        if (is_already_loaded) {
            s_is_reloading = 1;
            bridge_reset_editor_help_cache();
            if (current_mtime == map_it->second.mtime) {
                // Module DLL was not recompiled; re-run its crystal_godot_init to ensure
                // its classes and methods are registered if ClassDB was cleared on reload
                HMODULE hMod = map_it->second.handle;
                if (hMod) {
                    CrystalInitFn init_fn = (CrystalInitFn)bridge_get_proc(hMod, "crystal_godot_init");
                    if (init_fn) {
                        s_loading_plugin_module = is_plugin;
                        init_fn(&g_bridge_api);
                        s_loading_plugin_module = false;
                    }
                }
                continue;
            }
        }

        HMODULE hModule = NULL;

        // --- Segment 10: Shadow Copy Creation (Windows File-Lock Avoidance) ---
        if (use_shadow) {
            // Sweep stale unlocked shadow copies in the candidate directory before generating a new shadow copy
            std::string cand_dir = candidate_path;
            size_t last_s = cand_dir.find_last_of("/\\");
            if (last_s != std::string::npos) {
                cand_dir = cand_dir.substr(0, last_s);
                cleanup_old_shadow_dlls(cand_dir.c_str());
            }

            char shadow_path[MAX_PATH] = {0};
            do {
                snprintf(shadow_path, sizeof(shadow_path), "%s_loaded_%lu_%llu.%s", candidate_path.c_str(), pid, (unsigned long long)ts, shadow_ext);
                ts++;
            } while (bridge_file_exists(shadow_path));

            if (!bridge_copy_file(candidate_path.c_str(), shadow_path)) {
                char err_buf[256];
                bridge_get_last_error(err_buf, sizeof(err_buf));
                char log_buf[512];
                snprintf(log_buf, sizeof(log_buf), "[CrystalBridge] Copy failed from %s to %s (%s)", candidate_path.c_str(), shadow_path, err_buf);
                godot_log_error(log_buf, nullptr, "load_crystal_game_library", __FILE__, __LINE__);
            } else {
                g_created_shadow_files.push_back(std::string(shadow_path));
            }

            // Copy companion PDB on Windows so radare2 can debug shadow DLL with full symbols
#ifdef _WIN32
            size_t c_len = candidate_path.length();
            if (c_len > 4 && candidate_path.compare(c_len - 4, 4, ".dll") == 0) {
                std::string orig_pdb = candidate_path.substr(0, c_len - 4) + ".pdb";
                if (!bridge_file_exists(orig_pdb.c_str())) {
                    // Check project bin directory if candidate is in addons/<name>/bin
                    char rel_pdb[MAX_PATH] = {0};
                    snprintf(rel_pdb, sizeof(rel_pdb), "%s%s..%s..%s..%sbin%sgame.pdb",
                             bridge_dir, path_sep, path_sep, path_sep, path_sep, path_sep);
                    if (bridge_file_exists(rel_pdb)) {
                        orig_pdb = std::string(rel_pdb);
                    }
                }
                if (bridge_file_exists(orig_pdb.c_str())) {
                    std::string shadow_pdb = std::string(shadow_path);
                    size_t s_len = shadow_pdb.length();
                    if (s_len > 4 && shadow_pdb.compare(s_len - 4, 4, ".dll") == 0) {
                        shadow_pdb = shadow_pdb.substr(0, s_len - 4) + ".pdb";
                        if (bridge_copy_file(orig_pdb.c_str(), shadow_pdb.c_str())) {
                            g_created_shadow_files.push_back(shadow_pdb);
                        }
                    }
                }
            }
#endif
            hModule = bridge_load_library(shadow_path);
            if (hModule) {
                char buf[512];
                snprintf(buf, sizeof(buf), "[CrystalBridge] Loaded library from %s via shadow copy %s", candidate_path.c_str(), shadow_path);
                godot_log_verbose(buf);
            } else {
                char err_buf[256];
                bridge_get_last_error(err_buf, sizeof(err_buf));
                char log_buf[512];
                snprintf(log_buf, sizeof(log_buf), "[CrystalBridge] Failed to load library %s (%s)", shadow_path, err_buf);
                godot_log_warning(log_buf, nullptr, "load_crystal_game_library", __FILE__, __LINE__);
            }
        } else {
            // Direct loading (e.g. standalone production runner without shadow copying)
#ifdef _WIN32
            HMODULE hExisting = GetModuleHandleA(candidate_path.c_str());
            if (!hExisting) hExisting = GetModuleHandleA(canonical_path);
            if (hExisting) {
                hModule = hExisting;
            }
#else
            void *hExisting = dlopen(canonical_path, RTLD_NOLOAD | RTLD_NOW);
            if (!hExisting) hExisting = dlopen(candidate_path.c_str(), RTLD_NOLOAD | RTLD_NOW);
            if (hExisting) {
                hModule = (HMODULE)hExisting;
            }
#endif
            if (!hModule) {
                hModule = bridge_load_library(candidate_path.c_str());
                if (hModule) {
                    char buf[512];
                    snprintf(buf, sizeof(buf), "[CrystalBridge] Loaded library directly from %s", candidate_path.c_str());
                    godot_log_verbose(buf);
                } else {
                    char err_buf[256];
                    bridge_get_last_error(err_buf, sizeof(err_buf));
                    char log_buf[512];
                    snprintf(log_buf, sizeof(log_buf), "[CrystalBridge] Failed to load library %s (%s)", candidate_path.c_str(), err_buf);
                    godot_log_warning(log_buf, nullptr, "load_crystal_game_library", __FILE__, __LINE__);
                }
            }
        }

        // --- Segment 11: Crystal Initialization Handshake & GC Hook ---
        if (hModule) {
            g_loaded_modules_map[canonical_path] = { hModule, current_mtime };
            g_loaded_module_paths.insert(canonical_path);
            g_hGame = hModule;
            g_loaded_modules.push_back(hModule);

            CrystalInitFn init_fn = (CrystalInitFn)bridge_get_proc(hModule, "crystal_godot_init");
            if (init_fn) {
                s_loading_plugin_module = is_plugin;
                init_fn(&g_bridge_api);
                s_loading_plugin_module = false;
            } else {
                godot_log_error("Failed to find 'crystal_godot_init' in loaded library", nullptr, "load_crystal_game_library", __FILE__, __LINE__);
            }
            CrystalLifecycleFn frame_fn = (CrystalLifecycleFn)bridge_get_proc(hModule, "crystal_godot_frame");
            if (frame_fn) {
                g_module_frame_callbacks[canonical_path] = frame_fn;
            }
            CrystalLifecycleFn ml_shutdown_fn = (CrystalLifecycleFn)bridge_get_proc(hModule, "crystal_godot_main_loop_shutdown");
            if (ml_shutdown_fn) {
                g_module_main_loop_shutdown_callbacks[canonical_path] = ml_shutdown_fn;
            }
            init_gc_library(hModule);
            ensure_gc_thread_registered();
        }
    }
}

/**
 * Pre-caches frequently used Godot engine method binds and utility functions.
 * Resolves StringNames and queries ClassDB once at SCENE level to avoid per-call lookups.
 *
 * Segments:
 * - Segment 1: Caches Node process methods (`set_physics_process`, `set_process`).
 * - Segment 2: Caches global utility functions (`print`, `printerr`, `is_instance_id_valid`, `instance_from_id`).
 * - Segment 3: Caches Object reflection methods (`get_instance_id`).
 * - Segment 4: Resolves string-to-variant constructor.
 */
inline void init_common_method_binds() {
    // --- Segment 1: Node Process Controls ---
    void *sn_node = make_string_name("Node");
    void *sn_spp = make_string_name("set_physics_process");
    void *sn_sp = make_string_name("set_process");

    mb_set_physics_process = gd_classdb_get_method_bind(sn_node, sn_spp, 2586408642);
    mb_set_process = gd_classdb_get_method_bind(sn_node, sn_sp, 2586408642);

    free_string_name(sn_node);
    free_string_name(sn_spp);
    free_string_name(sn_sp);

    // --- Segment 2: Global Utility Functions ---
    if (gd_variant_get_ptr_utility_function) {
        void *sn_p = make_string_name("print");
        gd_util_print = gd_variant_get_ptr_utility_function(sn_p, 2648703342ULL);
        free_string_name(sn_p);

        void *sn_perr = make_string_name("printerr");
        gd_util_printerr = gd_variant_get_ptr_utility_function(sn_perr, 2648703342ULL);
        free_string_name(sn_perr);

        void *sn_iiiv = make_string_name("is_instance_id_valid");
        gd_util_is_instance_id_valid = gd_variant_get_ptr_utility_function(sn_iiiv, 2232439758ULL);
        free_string_name(sn_iiiv);

        void *sn_ifi = make_string_name("instance_from_id");
        gd_util_instance_from_id = gd_variant_get_ptr_utility_function(sn_ifi, 1156694636ULL);
        free_string_name(sn_ifi);
    }

    // --- Segment 3: Object Reflection Methods ---
    if (gd_classdb_get_method_bind) {
        void *sn_obj = make_string_name("Object");
        void *sn_gid = make_string_name("get_instance_id");
        mb_object_get_instance_id = gd_classdb_get_method_bind(sn_obj, sn_gid, 3905245786ULL);
        free_string_name(sn_obj);
        free_string_name(sn_gid);
    }

    // --- Segment 4: Variant Conversion Constructors ---
    if (gd_get_variant_from_type_constructor) {
        gd_variant_from_string = gd_get_variant_from_type_constructor(GDEXTENSION_VARIANT_TYPE_STRING);
    }

    // --- Segment 5: PackedByteArray & Image Buffer Fast-Path ---
    if (gd_variant_get_ptr_constructor) {
        gd_packed_byte_array_constructor_empty = gd_variant_get_ptr_constructor(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, 0);
    }
    if (gd_variant_get_ptr_destructor) {
        gd_packed_byte_array_destructor = gd_variant_get_ptr_destructor(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);
    }
    if (gd_variant_get_ptr_builtin_method) {
        void *sn_resize = make_string_name("resize");
        gd_packed_byte_array_resize = gd_variant_get_ptr_builtin_method(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, sn_resize, 848867239ULL);
        free_string_name(sn_resize);
    }
    if (gd_classdb_get_method_bind) {
        void *sn_image = make_string_name("Image");
        void *sn_set_data = make_string_name("set_data");
        void *sn_get_data = make_string_name("get_data");
        mb_image_set_data = gd_classdb_get_method_bind(sn_image, sn_set_data, 2740482212ULL);
        mb_image_get_data = gd_classdb_get_method_bind(sn_image, sn_get_data, 2362200018ULL);
        free_string_name(sn_image);
        free_string_name(sn_set_data);
        free_string_name(sn_get_data);
    }
}
