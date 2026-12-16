/**
 * ==============================================================================
 * LibGodot for Crystal - GDExtension Loader Bridge (crystal_bridge.cpp)
 * ==============================================================================
 *
 * Architecture & Design:
 * ----------------------
 * This file implements the native C++ GDExtension loader bridge connecting the
 * Godot Engine 4.x runtime to dynamically compiled Crystal shared libraries
 * (game.dll on Windows, game.so on Linux).
 *
 * Architectural Invariants:
 * 1. Entry Point Handshake: Exports `crystal_library_init`, the sole native
 * symbol mandated by Godot's GDExtension specification.
 * 2. Memory Pinning: Pins the loader bridge DLL in process memory across
 * reloads, preventing unmapping crashes while Godot's ClassDB retains function
 * pointers.
 * 3. GC Thread Safety: Bootstraps Boehm Garbage Collector foreign thread
 * registration before foreign engine threads call into Crystal.
 * 4. Modular Separation:
 *    - common.hpp: System headers, platform abstractions, SEH crash dumps.
 *    - gdextension_api.hpp: Cached Godot C-API function pointers and logging.
 *    - bridge_types.hpp: C-ABI data structures (VariantArg, CrystalClassDesc,
 * BridgeAPI).
 *    - gc_support.hpp: Boehm GC foreign engine thread registration.
 *    - editor_doc.hpp: In-Editor XML Help Documentation harvester.
 *    - dispatch_signals.hpp: Method bind dispatch, Variant marshaling,
 * CustomCallable.
 *    - extension_instance.hpp: GenericExtensionInstance lifecycle and property
 * access.
 *    - classdb_registry.hpp: ClassDB class registration and reflection.
 *    - bridge_api.hpp: Master BridgeAPI function table and exported C API.
 *    - module_loader.hpp: Dynamic library loading, shadow copying, and hot
 * reloading.
 * ==============================================================================
 */

#include "bridge_api.hpp"
#include "bridge_types.hpp"
#include "classdb_registry.hpp"
#include "common.hpp"
#include "dispatch_signals.hpp"
#include "editor_doc.hpp"
#include "extension_instance.hpp"
#include "gc_support.hpp"
#include "gdextension_api.hpp"
#include "godot_version.h"
#include "module_loader.hpp"

// Track active extensions sharing this bridge instance
static int g_active_extension_count = 0;

// ==============================================================================
// GDExtension Module Lifecycle Callbacks
// ==============================================================================

/**
 * Callback invoked by Godot at distinct initialization levels (CORE, SERVERS,
 * SCENE, EDITOR).
 *
 * @param p_userdata Opaque pointer to the GDExtensionClassLibraryPtr assigned
 * by Godot.
 * @param p_level Active engine initialization level.
 *
 * Execution Flow:
 * - Level CORE & SERVERS: No-op for high-level Crystal gameplay extensions.
 * - Level SCENE: Initializes common method binds and boots Crystal runtime
 * (`load_crystal_game_library`).
 * - Level EDITOR: Registers deferred editor plugins/tools and flushes XML
 * documentation into `EditorHelp`.
 */
static void initialize_crystal_module(void *p_userdata,
                                      GDExtensionInitializationLevel p_level) {
  // --- Segment 1: Library Pointer & Level Caching ---
  // Cache the active GDExtensionClassLibraryPtr from Godot's userdata. This
  // handle is required when registering classes with ClassDB to bind them to
  // this specific extension.
  if (p_userdata) {
    g_library = (GDExtensionClassLibraryPtr)p_userdata;
  }
  g_current_init_level = p_level;

  // --- Segment 1.5: SERVERS Level Initialization (Single-Threaded Web Guard) ---
  // Godot 4.8 single-threaded (nothreads) Web builds wrap
  // WorkerThreadPool::wait_for_group_task_completion() inside #ifdef THREADS_ENABLED
  // while _add_group_task() still allocates from PagedAllocator<WorkerThreadPool::Group>.
  // RendererSceneCull constructs right after SERVERS initialization and reads
  // rendering/limits/spatial_indexer/threaded_cull_minimum_instances into thread_cull_threshold.
  // Clamping it to INT32_MAX before RenderingServerDefault is constructed prevents per-frame
  // Group leaks and ~PagedAllocator errors at exit without requiring game changes.
  if (p_level == GDEXTENSION_INITIALIZATION_SERVERS) {
#if defined(__EMSCRIPTEN__) && !defined(__EMSCRIPTEN_PTHREADS__)
    if (gd_global_get_singleton && gd_classdb_get_method_bind &&
        gd_object_method_bind_call && gd_get_variant_from_type_constructor) {
      void *sn_ps = make_string_name("ProjectSettings");
      GDExtensionObjectPtr ps = gd_global_get_singleton(sn_ps);
      void *sn_set = make_string_name("set_setting");
      GDExtensionMethodBindPtr mb_set =
          gd_classdb_get_method_bind(sn_ps, sn_set, 402577236ULL);
      free_string_name(sn_set);
      free_string_name(sn_ps);
      if (ps && mb_set) {
        void *key_str = make_string(
            "rendering/limits/spatial_indexer/threaded_cull_minimum_instances");
        GDExtensionVariantFromTypeConstructorFunc from_str =
            gd_get_variant_from_type_constructor(GDEXTENSION_VARIANT_TYPE_STRING);
        GDExtensionVariantFromTypeConstructorFunc from_int =
            gd_get_variant_from_type_constructor(GDEXTENSION_VARIANT_TYPE_INT);
        if (key_str && from_str && from_int) {
          alignas(void *) char var_key[GD_VARIANT_SIZE] = {0};
          alignas(void *) char var_val[GD_VARIANT_SIZE] = {0};
          alignas(void *) char var_ret[GD_VARIANT_SIZE] = {0};
          int64_t threshold = 2147483647LL;
          from_str(var_key, key_str);
          from_int(var_val, &threshold);
          const void *call_args[2] = {var_key, var_val};
          GDExtensionCallError call_err = {};
          gd_object_method_bind_call(
              mb_set, ps, (const GDExtensionConstVariantPtr *)call_args, 2,
              var_ret, &call_err);
          if (gd_variant_destroy) {
            gd_variant_destroy(var_ret);
            gd_variant_destroy(var_val);
            gd_variant_destroy(var_key);
          }
        }
        free_string(key_str);

        void *nav_key = make_string(
            "navigation/avoidance/thread_model/avoidance_use_multiple_threads");
        GDExtensionVariantFromTypeConstructorFunc from_bool =
            gd_get_variant_from_type_constructor(GDEXTENSION_VARIANT_TYPE_BOOL);
        if (nav_key && from_str && from_bool) {
          alignas(void *) char var_nkey[GD_VARIANT_SIZE] = {0};
          alignas(void *) char var_nval[GD_VARIANT_SIZE] = {0};
          alignas(void *) char var_nret[GD_VARIANT_SIZE] = {0};
          uint8_t b_false = 0;
          from_str(var_nkey, nav_key);
          from_bool(var_nval, &b_false);
          const void *nav_args[2] = {var_nkey, var_nval};
          GDExtensionCallError nav_err;
          gd_object_method_bind_call(
              mb_set, ps, (const GDExtensionConstVariantPtr *)nav_args, 2,
              var_nret, &nav_err);
          if (gd_variant_destroy) {
            gd_variant_destroy(var_nret);
            gd_variant_destroy(var_nval);
            gd_variant_destroy(var_nkey);
          }
        }
        free_string(nav_key);
      }
    }
#endif
  }
  // --- Segment 2: SCENE Level Initialization (Runtime Bootstrapping) ---
  // Godot scene tree and core server singletons are now available.
  // Configure worker environment, resolve common Node/Object method binds, and
  // load game.dll.
  else if (p_level == GDEXTENSION_INITIALIZATION_SCENE) {
#ifndef _WIN32
    // Restrict Crystal worker threads to 1 by default in shared library mode to
    // avoid thread storms
    setenv("CRYSTAL_WORKERS", "1", 0);
#endif
    g_classes_registered_in_current_cycle.clear();
    init_common_method_binds();
    godot_log_verbose(
        "[CrystalBridge] Initializing generic Crystal GDExtension host...");
    load_crystal_game_library((GDExtensionClassLibraryPtr)p_userdata);
    if (!is_editor_active()) {
      s_is_reloading = 0;
    }
  }
  // --- Segment 3: EDITOR Level Initialization (Tool & Help Registration) ---
  // In editor builds, Godot reaches this level after the main editor interface
  // is fully booted. Register tool classes (EditorPlugin, syntax highlighters)
  // and flush doc comments into EditorHelp.
  else if (p_level == GDEXTENSION_INITIALIZATION_EDITOR) {
    register_deferred_editor_classes();
    bridge_flush_editor_help();
    s_is_reloading = 0;
  }
}

#ifdef _WIN32
static bool s_handler_installed = false;
static PVOID g_veh_handler = NULL;
#endif

/**
 * Callback invoked by Godot during engine shutdown or live extension reload.
 *
 * @param p_userdata Pointer to the GDExtensionClassLibraryPtr being
 * deinitialized.
 * @param p_level Current deinitialization level (executed in reverse order:
 * EDITOR -> SCENE -> SERVERS -> CORE).
 *
 * Safety & Teardown Rules:
 * - Editor classes must be unregistered at EDITOR level before editor
 * singletons are destroyed.
 * - Scene classes must be unregistered at SCENE level in reverse registration
 * order.
 * - Deinit callbacks defined in Crystal must run before unloading the shared
 * library.
 * - StringName caches must be preserved across reloads to avoid Godot static
 * string pool corruption.
 */
static void
deinitialize_crystal_module(void *p_userdata,
                            GDExtensionInitializationLevel p_level) {
  // --- Segment 1: Library Handle Recovery ---
  // Recover the library pointer being unloaded, falling back to global library
  // handle if null.
  GDExtensionClassLibraryPtr lib = (GDExtensionClassLibraryPtr)p_userdata;
  if (!lib) {
    lib = g_library;
  }

  // --- Segment 2: EDITOR Level Teardown ---
  // Godot manages native GDExtension ClassDB unregistration automatically.
  // We simply clear our per-library tracking structures and allow Godot core
  // to manage class lifecycles safely across reloads and shutdown.
  if (p_level == GDEXTENSION_INITIALIZATION_EDITOR) {
#if defined(__ANDROID__) || defined(ANDROID)
    if (is_editor_active()) {
      s_is_reloading = 1;
    }
#endif
    if (lib) {
      g_library_editor_classes.erase(lib);
    }
  }
  // --- Segment 3: SCENE Level Teardown ---
  // Execute Crystal deinitialization callbacks for this library.
  else if (p_level == GDEXTENSION_INITIALIZATION_SCENE) {
#if defined(__ANDROID__) || defined(ANDROID)
    if (is_editor_active()) {
      s_is_reloading = 1;
    }
#endif
    if (lib) {
      auto it = g_library_deinit_callbacks.find(lib);
      if (it != g_library_deinit_callbacks.end()) {
        for (auto fn : it->second) {
          if (fn)
            fn();
        }
        g_library_deinit_callbacks.erase(it);
      }
      g_library_frame_callbacks.erase(lib);
      g_library_main_loop_shutdown_callbacks.erase(lib);
      g_library_editor_classes.erase(lib);
      g_library_scene_classes.erase(lib);

      // Unregister classes registered under this specific library only.
      // During reload, Godot unregisters from ClassDB and marks them reloading in extension_classes.
      // During final shutdown, Godot unregisters from ClassDB and erases them from extension_classes.
      if (gd_classdb_unregister_extension_class) {
        for (int i = (int)g_registered_class_order.size() - 1; i >= 0; i--) {
          const std::string &cname = g_registered_class_order[i];
          auto pcd_it = g_persistent_class_descs.find(cname);
          if (pcd_it != g_persistent_class_descs.end() && pcd_it->second && pcd_it->second->is_registered_in_classdb) {
            PersistentClassDesc *pcd = pcd_it->second;
            if (pcd->registered_library == lib || (!pcd->registered_library && lib == g_library)) {
              void *target_lib = pcd->registered_library ? pcd->registered_library : lib;
              void *sn = make_string_name(cname.c_str());
              gd_classdb_unregister_extension_class(target_lib, sn);
              free_string_name(sn);
              pcd->is_registered_in_classdb = false;
              pcd->registered_library = nullptr;
              pcd->registered_property_names.clear();
              pcd->registered_signal_names.clear();
              pcd->registered_constant_names.clear();
              pcd->registered_method_names.clear();
            }
          }
        }
      }
      g_classes_registered_in_current_cycle.clear();
    }

    // --- Segment 4: Active Extension Counter & Final Cleanup ---
    g_active_extension_count--;
    if (g_active_extension_count <= 0 && !s_is_reloading) {
      g_active_extension_count = 0;

      // Final pass: ensure all registered extension classes are unregistered from ClassDB
      // before the backing game DLL is unloaded to prevent 0xC0000005 in ClassDB::cleanup().
      if (gd_classdb_unregister_extension_class) {
        for (int i = (int)g_registered_class_order.size() - 1; i >= 0; i--) {
          const std::string &cname = g_registered_class_order[i];
          auto pcd_it = g_persistent_class_descs.find(cname);
          if (pcd_it != g_persistent_class_descs.end() && pcd_it->second && pcd_it->second->is_registered_in_classdb) {
            PersistentClassDesc *pcd = pcd_it->second;
            void *target_lib = pcd->registered_library ? pcd->registered_library : g_library;
            void *sn = make_string_name(cname.c_str());
            gd_classdb_unregister_extension_class(target_lib, sn);
            free_string_name(sn);
            pcd->is_registered_in_classdb = false;
            pcd->registered_library = nullptr;
            pcd->registered_property_names.clear();
            pcd->registered_signal_names.clear();
            pcd->registered_constant_names.clear();
            pcd->registered_method_names.clear();
          }
        }
      }
      g_classes_registered_in_current_cycle.clear();

      for (auto &pair : g_library_deinit_callbacks) {
        for (auto fn : pair.second) {
          if (fn)
            fn();
        }
      }
      g_library_deinit_callbacks.clear();
      g_library_editor_classes.clear();
      g_library_scene_classes.clear();
      g_deferred_editor_classes.clear();
      g_editor_doc_xmls.clear();
      g_loader_registered = 0;
      g_saver_registered = 0;
      g_language_registered = 0;
      g_registered_class_order.clear();

      unload_crystal_game_library();
      bridge_cleanup_string_name_cache();
    }
  }
  // --- Segment 5: SERVERS Level Teardown (Single-Threaded Web Group Cleanup) ---
  // In Godot 4.8 single-threaded (nothreads) Web builds, WorkerThreadPool::_add_group_task()
  // runs tasks synchronously inline on the main thread and allocates a trivially-destructible
  // Group from group_allocator (GROUPS_PAGE_SIZE = 256), while wait_for_group_task_completion()
  // has its body wrapped in #ifdef THREADS_ENABLED. Reconciling group_allocator after MainLoop,
  // ScriptServer, and SCENE teardown have completed allows ~PagedAllocator<Group>() to execute
  // _reset(false) and memfree its page pools cleanly instead of leaking them at exit.
  else if (p_level == GDEXTENSION_INITIALIZATION_SERVERS) {
#if defined(__EMSCRIPTEN__) && !defined(__EMSCRIPTEN_PTHREADS__)
    if (!s_is_reloading && g_active_extension_count <= 0 &&
        gd_global_get_singleton && gd_string_name_new_with_utf8_chars &&
        sizeof(void *) == 4) {
      alignas(void *) char sn_wtp[sizeof(void *)] = {0};
      gd_string_name_new_with_utf8_chars(sn_wtp, "WorkerThreadPool");
      GDExtensionObjectPtr wtp = gd_global_get_singleton(sn_wtp);
      if (gd_string_name_destroy) {
        gd_string_name_destroy(sn_wtp);
      }
      if (wtp) {
        uint32_t *words = reinterpret_cast<uint32_t *>(wtp);
        for (size_t base_w = 24; base_w <= 64; ++base_w) {
          if (words[base_w + 4] == 10U && words[base_w + 5] == 1023U &&
              words[base_w + 6] == 1024U && words[base_w + 12] == 8U &&
              words[base_w + 13] == 255U && words[base_w + 14] == 256U) {
            uint32_t page_pool_ptr = words[base_w + 8];
            uint32_t avail_pool_ptr = words[base_w + 9];
            uint32_t pages_allocated = words[base_w + 10];
            uint32_t allocs_available = words[base_w + 11];
            uint32_t capacity = pages_allocated * 256U;
            if (pages_allocated > 0U && pages_allocated <= 4096U &&
                page_pool_ptr != 0U && avail_pool_ptr != 0U &&
                allocs_available < capacity) {
              words[base_w + 11] = capacity;
            }
            break;
          }
        }
      }
    }
#endif
  }
}

/**
 * Validates semantic version compatibility between target engine and runtime
 * engine.
 *
 * @param expected Null-terminated target semver string (e.g. "4.8-stable").
 * @param actual Null-terminated active Godot version string (e.g.
 * "4.8.beta1.official").
 * @return True if all expected version tokens match the active engine string.
 */
static inline bool bridge_version_matches(const char *expected,
                                          const char *actual) {
  if (!expected || !actual)
    return false;
  std::string exp_str(expected);
  std::string act_str(actual);

  // --- Segment 1: Alphanumeric Tokenizer ---
  // Normalizes version strings by stripping 'v' prefixes and treating
  // punctuation as token separators.
  auto tokenize = [](const std::string &s) {
    std::vector<std::string> tokens;
    std::string cur;
    for (size_t i = 0; i < s.size(); ++i) {
      char c = s[i];
      if ((c == 'v' || c == 'V') && cur.empty() && i + 1 < s.size() &&
          isdigit((unsigned char)s[i + 1])) {
        continue;
      }
      if (isalnum((unsigned char)c)) {
        cur += (char)tolower(c);
      } else {
        if (!cur.empty()) {
          tokens.push_back(cur);
          cur.clear();
        }
      }
    }
    if (!cur.empty())
      tokens.push_back(cur);
    return tokens;
  };

  std::vector<std::string> exp_tokens = tokenize(exp_str);
  std::vector<std::string> act_tokens = tokenize(act_str);

  if (exp_tokens.empty() || act_tokens.empty())
    return false;

  // --- Segment 2: Subset Token Matching ---
  // Ensures that every token specified in expected version exists in the actual
  // version.
  const char *stages[] = {"dev", "alpha", "beta", "rc"};
  for (const auto &exp : exp_tokens) {
    bool found = false;
    for (const auto &act : act_tokens) {
      if (exp == act) {
        found = true;
        break;
      }
      for (const char *stage : stages) {
        if (exp.rfind(stage, 0) == 0 && (act == stage || act == exp)) {
          found = true;
          break;
        }
      }
      if (found)
        break;
    }
    if (!found)
      return false;
  }
  return true;
}

// ==============================================================================
// GDExtension Library Master Entry Point
// ==============================================================================

/**
 * Master GDExtension entry point exported from crystal_bridge.dll / .so.
 *
 * @param p_get_proc_address Godot's C-API symbol lookup function pointer.
 * @param p_library Opaque handle to the extension library assigned by the
 * engine.
 * @param r_initialization Pointer to output struct to populate with init/deinit
 * callbacks.
 * @return GDExtensionBool (1 for success, 0 for abort).
 */
extern "C" GDE_EXPORT GDExtensionBool
crystal_library_init(GDExtensionInterfaceGetProcAddress p_get_proc_address,
                     GDExtensionClassLibraryPtr p_library,
                     GDExtensionInitialization *r_initialization) {
#if !defined(_WIN32) && !defined(__EMSCRIPTEN__)
  // --- Segment 0: Single-Master Bridge Forwarding ---
  // On Android, OS_Android::copy_dynamic_library unlinks and recreates the
  // cached .so on a new inode during GDExtension reloads, causing Bionic to map
  // a second copy of libcrystal_bridge.so in the same process. Forward any
  // secondary copy directly to the pinned primary bridge instance for this PID
  // so all ClassDB descriptors, StringName caches, and BridgeAPI pointers stay
  // 100% unified.
  {
    char master_key[64] = {0};
    snprintf(master_key, sizeof(master_key), "__LAPIS_MASTER_BRIDGE_%lu",
             (unsigned long)getpid());
    const char *master_env = getenv(master_key);
    if (master_env && master_env[0] != '\0') {
      unsigned long long raw_addr = 0;
      if (sscanf(master_env, "%llx", &raw_addr) == 1 && raw_addr != 0) {
        GDExtensionInitializationFunction master_fn =
            (GDExtensionInitializationFunction)(uintptr_t)raw_addr;
        if (master_fn != &crystal_library_init) {
          return master_fn(p_get_proc_address, p_library, r_initialization);
        }
      }
    } else {
      char addr_buf[32] = {0};
      snprintf(addr_buf, sizeof(addr_buf), "%llx",
               (unsigned long long)(uintptr_t)&crystal_library_init);
      setenv(master_key, addr_buf, 1);
    }
  }
#endif

  // --- Segment 1: Engine Version Verification ---
  // Enforces engine version compatibility unless explicitly bypassed by
  // LAPIS_SKIP_VERSION_CHECK. Prevents subtle ABI memory corruption caused by
  // mismatched Godot C-API function signatures.
#ifdef LIBGODOT_TARGET_VERSION
  const char *skip_ver_env = getenv("LAPIS_SKIP_VERSION_CHECK");
  bool skip_ver = (skip_ver_env && (strcmp(skip_ver_env, "1") == 0 ||
                                    strcmp(skip_ver_env, "true") == 0));
  if (!skip_ver) {
    GDExtensionInterfaceGetGodotVersion get_godot_version =
        (GDExtensionInterfaceGetGodotVersion)p_get_proc_address(
            "get_godot_version");
    if (get_godot_version) {
      GDExtensionGodotVersion gv;
      memset(&gv, 0, sizeof(gv));
      get_godot_version(&gv);
      if (gv.string &&
          !bridge_version_matches(LIBGODOT_TARGET_VERSION, gv.string)) {
        fprintf(stderr, "\n===================================================="
                        "==============\n");
        fprintf(
            stderr,
            "  [CrystalBridge] FATAL ERROR: Godot engine version mismatch!\n");
        fprintf(stderr, "  Bridge compiled for : %s\n",
                LIBGODOT_TARGET_VERSION);
        fprintf(stderr, "  Running Godot       : %s\n", gv.string);
        fprintf(stderr, "  Please recompile with matching engine or run 'make "
                        "setup-dev'.\n");
        fprintf(stderr, "  (Set LAPIS_SKIP_VERSION_CHECK=1 to bypass)\n");
        fprintf(stderr, "======================================================"
                        "============\n\n");
        return 0;
      }
    }
  }
#endif

  // --- Segment 2: Memory Pinning Across Live Reloads ---
  // When Godot reloads an extension (e.g. F5 in editor), it calls FreeLibrary
  // on the DLL. However, Godot's ClassDB and MessageQueue retain function
  // pointers and userdata pointers across reloads. If the DLL is unmapped from
  // virtual address space, subsequent dispatches immediately trigger
  // EXCEPTION_ACCESS_VIOLATION (0xC0000005). Pinning the bridge ensures the
  // loader code and static wrappers stay resident permanently.
#ifdef _WIN32
  HMODULE hBridgeMod = NULL;
  GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_PIN |
                         GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS,
                     (LPCSTR)&crystal_library_init, &hBridgeMod);
#elif !defined(__EMSCRIPTEN__)
  Dl_info dli;
  if (dladdr((void *)&crystal_library_init, &dli) && dli.dli_fname) {
    dlopen(dli.dli_fname, RTLD_NOW | RTLD_NODELETE);
  }
#endif

  g_active_extension_count++;

  // --- Segment 3: Boehm GC Bootstrapping & Thread Registration ---
  // Discover Boehm GC dynamic symbols (from gc.dll on Windows or libgc on
  // Linux) and immediately register the current engine main thread with GC.
#ifndef _WIN32
  record_main_thread();
#endif
  init_gc_library();
  ensure_gc_thread_registered();

  // --- Segment 4: Windows Crash Interceptor (VEH) Installation ---
  // Install custom vectored exception handler to capture backtraces for access
  // violations.
#ifdef _WIN32
  if (!s_handler_installed) {
    s_handler_installed = true;
    g_veh_handler = AddVectoredExceptionHandler(1, custom_crash_handler);
  }
#else
  setenv("CRYSTAL_WORKERS", "1", 0);
#endif

  // --- Segment 5: C-API Function Pointer Resolution ---
  // Cache the root proc address function and library pointer, then resolve all
  // required GDExtension interface function pointers from Godot's C function
  // table.
  gd_get_proc_address = p_get_proc_address;
  g_library = p_library;

  gd_string_name_new_with_utf8_chars =
      (GDExtensionInterfaceStringNameNewWithUtf8Chars)p_get_proc_address(
          "string_name_new_with_utf8_chars");
  gd_string_new_with_utf8_chars =
      (GDExtensionInterfaceStringNewWithUtf8Chars)p_get_proc_address(
          "string_new_with_utf8_chars");
  gd_variant_destroy =
      (GDExtensionInterfaceVariantDestroy)p_get_proc_address("variant_destroy");
  gd_classdb_construct_object =
      (GDExtensionInterfaceClassdbConstructObject)p_get_proc_address(
          "classdb_construct_object3");
  if (gd_classdb_construct_object) {
    gd_using_construct_object3 = true;
  } else {
    gd_using_construct_object3 = false;
    gd_classdb_construct_object =
        (GDExtensionInterfaceClassdbConstructObject)p_get_proc_address(
            "classdb_construct_object");
  }
  gd_object_set_instance =
      (GDExtensionInterfaceObjectSetInstance)p_get_proc_address(
          "object_set_instance");
  gd_classdb_register_extension_class6 =
      (GDExtensionInterfaceClassdbRegisterExtensionClass6)p_get_proc_address(
          "classdb_register_extension_class6");
  gd_classdb_unregister_extension_class =
      (GDExtensionInterfaceClassdbUnregisterExtensionClass)p_get_proc_address(
          "classdb_unregister_extension_class");
  gd_classdb_register_extension_class_property =
      (GDExtensionInterfaceClassdbRegisterExtensionClassProperty)
          p_get_proc_address("classdb_register_extension_class_property");
  gd_classdb_register_extension_class_property_group =
      (GDExtensionInterfaceClassdbRegisterExtensionClassPropertyGroup)
          p_get_proc_address("classdb_register_extension_class_property_group");
  gd_classdb_register_extension_class_property_subgroup =
      (GDExtensionInterfaceClassdbRegisterExtensionClassPropertySubgroup)
          p_get_proc_address(
              "classdb_register_extension_class_property_subgroup");
  gd_classdb_register_extension_class_integer_constant =
      (GDExtensionInterfaceClassdbRegisterExtensionClassIntegerConstant)
          p_get_proc_address(
              "classdb_register_extension_class_integer_constant");
  gd_classdb_register_extension_class_signal =
      (GDExtensionInterfaceClassdbRegisterExtensionClassSignal)
          p_get_proc_address("classdb_register_extension_class_signal");
  gd_classdb_register_extension_class_method =
      (GDExtensionInterfaceClassdbRegisterExtensionClassMethod)
          p_get_proc_address("classdb_register_extension_class_method");
  gd_classdb_get_method_bind =
      (GDExtensionInterfaceClassdbGetMethodBind)p_get_proc_address(
          "classdb_get_method_bind");
  gd_object_method_bind_ptrcall =
      (GDExtensionInterfaceObjectMethodBindPtrcall)p_get_proc_address(
          "object_method_bind_ptrcall");
  gd_object_method_bind_call =
      (GDExtensionInterfaceObjectMethodBindCall)p_get_proc_address(
          "object_method_bind_call");
  gd_editor_help_load_xml_from_utf8_chars =
      (GDExtensionsInterfaceEditorHelpLoadXmlFromUtf8Chars)p_get_proc_address(
          "editor_help_load_xml_from_utf8_chars");
  gd_global_get_singleton =
      (GDExtensionInterfaceGlobalGetSingleton)p_get_proc_address(
          "global_get_singleton");
  gd_get_variant_from_type_constructor =
      (GDExtensionInterfaceGetVariantFromTypeConstructor)p_get_proc_address(
          "get_variant_from_type_constructor");
  gd_get_variant_to_type_constructor =
      (GDExtensionInterfaceGetVariantToTypeConstructor)p_get_proc_address(
          "get_variant_to_type_constructor");
  gd_variant_get_type = (GDExtensionInterfaceVariantGetType)p_get_proc_address(
      "variant_get_type");
  gd_variant_get_object_instance_id =
      (GDExtensionInterfaceVariantGetObjectInstanceId)p_get_proc_address(
          "variant_get_object_instance_id");
  gd_object_get_instance_from_id =
      (GDExtensionInterfaceObjectGetInstanceFromId)p_get_proc_address(
          "object_get_instance_from_id");
  gd_object_destroy =
      (GDExtensionInterfaceObjectDestroy)p_get_proc_address("object_destroy");
  gd_object_get_instance_id =
      (GDExtensionInterfaceObjectGetInstanceId)p_get_proc_address(
          "object_get_instance_id");
  gd_object_get_class_name =
      (GDExtensionInterfaceObjectGetClassName)p_get_proc_address(
          "object_get_class_name");
  gd_ref_set_object =
      (GDExtensionInterfaceRefSetObject)p_get_proc_address("ref_set_object");
  gd_ref_get_object =
      (GDExtensionInterfaceRefGetObject)p_get_proc_address("ref_get_object");
  gd_variant_stringify =
      (GDExtensionInterfaceVariantStringify)p_get_proc_address(
          "variant_stringify");
  gd_string_to_utf8_chars =
      (GDExtensionInterfaceStringToUtf8Chars)p_get_proc_address(
          "string_to_utf8_chars");
  gd_get_library_path = (GDExtensionInterfaceGetLibraryPath)p_get_proc_address(
      "get_library_path");
  gd_array_operator_index =
      (GDExtensionInterfaceArrayOperatorIndex)p_get_proc_address("array_operator_index");
  gd_array_operator_index_const =
      (GDExtensionInterfaceArrayOperatorIndexConst)p_get_proc_address("array_operator_index_const");
  gd_array_set_typed =
      (GDExtensionInterfaceArraySetTyped)p_get_proc_address("array_set_typed");

  GDExtensionInterfaceVariantGetPtrInternalGetter get_internal =
      (GDExtensionInterfaceVariantGetPtrInternalGetter)p_get_proc_address(
          "variant_get_ptr_internal_getter");
  if (get_internal) {
    gd_variant_get_internal_ptr_object =
        get_internal(GDEXTENSION_VARIANT_TYPE_OBJECT);
  }

  // Logging & error functions
  gd_print_error =
      (GDExtensionInterfacePrintError)p_get_proc_address("print_error");
  gd_print_error_with_message =
      (GDExtensionInterfacePrintErrorWithMessage)p_get_proc_address(
          "print_error_with_message");
  gd_print_warning =
      (GDExtensionInterfacePrintWarning)p_get_proc_address("print_warning");
  gd_print_warning_with_message =
      (GDExtensionInterfacePrintWarningWithMessage)p_get_proc_address(
          "print_warning_with_message");
  gd_variant_get_ptr_utility_function =
      (GDExtensionInterfaceVariantGetPtrUtilityFunction)p_get_proc_address(
          "variant_get_ptr_utility_function");
  gd_variant_get_ptr_constructor =
      (GDExtensionInterfaceVariantGetPtrConstructor)p_get_proc_address(
          "variant_get_ptr_constructor");
  gd_variant_get_ptr_destructor =
      (GDExtensionInterfaceVariantGetPtrDestructor)p_get_proc_address(
          "variant_get_ptr_destructor");
  gd_variant_get_ptr_builtin_method =
      (GDExtensionInterfaceVariantGetPtrBuiltinMethod)p_get_proc_address(
          "variant_get_ptr_builtin_method");
  gd_variant_get_ptr_keyed_setter =
      (GDExtensionInterfaceVariantGetPtrKeyedSetter)p_get_proc_address(
          "variant_get_ptr_keyed_setter");

  gd_callable_custom_create2 =
      (GDExtensionInterfaceCallableCustomCreate2)p_get_proc_address(
          "callable_custom_create2");
  gd_callable_custom_create =
      (GDExtensionInterfaceCallableCustomCreate)p_get_proc_address(
          "callable_custom_create");
  gd_variant_new_nil =
      (GDExtensionInterfaceVariantNewNil)p_get_proc_address("variant_new_nil");
  gd_placeholder_script_instance_create =
      (GDExtensionInterfacePlaceHolderScriptInstanceCreate)p_get_proc_address(
          "placeholder_script_instance_create");
  gd_packed_byte_array_operator_index =
      (GDExtensionInterfacePackedByteArrayOperatorIndex)p_get_proc_address(
          "packed_byte_array_operator_index");
  gd_packed_byte_array_operator_index_const =
      (GDExtensionInterfacePackedByteArrayOperatorIndexConst)p_get_proc_address(
          "packed_byte_array_operator_index_const");

  // --- Segment 6: Variant Destructors and Utility Builtins ---
  // Resolve type-specific destructors and utility built-in functions (print,
  // printerr, print_verbose) using Godot's 64-bit utility function hashes.
  if (gd_variant_get_ptr_destructor) {
    gd_string_destroy =
        gd_variant_get_ptr_destructor(GDEXTENSION_VARIANT_TYPE_STRING);
    gd_string_name_destroy =
        gd_variant_get_ptr_destructor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
    gd_callable_destroy =
        gd_variant_get_ptr_destructor(GDEXTENSION_VARIANT_TYPE_CALLABLE);
  }

  if (gd_variant_get_ptr_utility_function &&
      gd_string_name_new_with_utf8_chars) {
    void *sn_print = make_string_name("print");
    gd_util_print =
        gd_variant_get_ptr_utility_function(sn_print, 2648703342ULL);
    free_string_name(sn_print);

    void *sn_printerr = make_string_name("printerr");
    gd_util_printerr =
        gd_variant_get_ptr_utility_function(sn_printerr, 2648703342ULL);
    free_string_name(sn_printerr);

    void *sn_print_verbose = make_string_name("print_verbose");
    gd_util_print_verbose =
        gd_variant_get_ptr_utility_function(sn_print_verbose, 2648703342ULL);
    free_string_name(sn_print_verbose);
  }

  if (gd_get_variant_from_type_constructor) {
    gd_variant_from_string =
        gd_get_variant_from_type_constructor(GDEXTENSION_VARIANT_TYPE_STRING);
  }

  gd_register_main_loop_callbacks =
      (GDExtensionInterfaceRegisterMainLoopCallbacks)p_get_proc_address(
          "register_main_loop_callbacks");
  static GDExtensionClassLibraryPtr s_main_loop_callbacks_lib = nullptr;
  if (gd_register_main_loop_callbacks && p_library &&
      (!s_main_loop_callbacks_lib || s_main_loop_callbacks_lib == p_library)) {
    s_main_loop_callbacks_lib = p_library;
    static GDExtensionMainLoopCallbacks ml_cbs = {
        nullptr, bridge_on_main_loop_shutdown, bridge_on_main_loop_frame};
    gd_register_main_loop_callbacks(p_library, &ml_cbs);
  }

  // --- Segment 7: Return Initialization Structure ---
  // Populate the output struct with our lifecycle entry points. On single-threaded
  // WebAssembly builds, start at SERVERS so ProjectSettings thread-cull thresholds
  // are clamped before RenderingServerDefault / RendererSceneCull constructs.
  r_initialization->initialize = initialize_crystal_module;
  r_initialization->deinitialize = deinitialize_crystal_module;
#if defined(__EMSCRIPTEN__) && !defined(__EMSCRIPTEN_PTHREADS__)
  r_initialization->minimum_initialization_level =
      GDEXTENSION_INITIALIZATION_SERVERS;
#else
  r_initialization->minimum_initialization_level =
      GDEXTENSION_INITIALIZATION_SCENE;
#endif
  r_initialization->userdata = p_library;

  return 1;
}
