# =============================================================================
# Lapis for Crystal - Root Makefile
# =============================================================================
#
# Builds the complete Lapis Crystal toolchain, editor test suite, and examples:
#   - crystal_bridge.dll (GDExtension C++ loader bridge)
#   - game.dll (Crystal game library for Godot GDExtension host/editor)
#   - game.exe (Crystal standalone executable for Lapis host paradigm)
#   - Syncs binaries & runtime DLLs to bin/, test/bin/, template/bin/, and examples/*/bin/
#
# Usage:
#   make               - Build everything (bridge, test, examples, template, sync & verify)
#   make bridge        - Build bin/crystal_bridge.dll from C++ source
#   make test_project  - Build test/bin/game.dll test suite project
#   make examples      - Build all example projects in examples/
#   make template      - Build template project
#   make game_dll      - Build and sync game.dll across all targets
#   make deps          - Copy Crystal runtime DLLs (gc, iconv, pcre2)
#   make sync          - Sync compiled binaries from bin/ to all consumer projects
#   make engine        - Recompile Godot engine shared library (libgodot.dll) via SCons
#   make test          - Run Crystal specs and Godot headless smoke tests
#   make docs          - Generate HTML API documentation
#   make run           - Run editor test project with godot.exe
#   make editor        - Open editor test project in Godot editor
#   make clean         - Clean built artifacts (retains libgodot.dll)
#   make help          - Display this help message
# =============================================================================

# Tool configuration
CRYSTAL      ?= crystal
CXX          ?= g++
SCONS        ?= scons
GODOT        ?= ./godot.exe
ENTRY        ?= src/main.cr
SCONS_JOBS   ?= 7

# Platform and OS detection
ifeq ($(OS),Windows_NT)
	PLATFORM        = windows
	SO_EXT          = dll
	EXE_EXT         = .exe
	GODOT           ?= ./godot.exe
	CXXFLAGS        ?= -std=c++17 -O2 -g -I rsrc -I src/bridge -static -static-libgcc -static-libstdc++
	LINK_FLAGS      ?= /DLL /ENTRY:_DllMainCRTStartup /EXPORT:crystal_godot_init
else
	UNAME_S := $(shell uname -s 2>/dev/null)
	ifeq ($(UNAME_S),Darwin)
		PLATFORM        = macos
		SO_EXT          = dylib
		EXE_EXT         =
		GODOT           ?= ./godot
		CXX             ?= clang++
		CXXFLAGS        ?= -std=c++17 -O2 -fPIC -I rsrc -I src/bridge
		LINK_FLAGS      ?= -dynamiclib -Wl,-exported_symbol,_crystal_godot_init
	else
		PLATFORM        = linux
		SO_EXT          = so
		EXE_EXT         =
		GODOT           ?= ./godot
		CXX             ?= g++
		CXXFLAGS        ?= -std=c++17 -O2 -fPIC -I rsrc -I src/bridge
		LINK_FLAGS      ?= -shared
	endif
endif

# Optional release mode: make RELEASE=1
CRYSTAL_FLAGS =
ifeq ($(RELEASE), 1)
	CRYSTAL_FLAGS += --release
	CXXFLAGS      += -DLIBGODOT_RELEASE=1 -DNDEBUG
	export RELEASE
endif

# Optional compile-time log elision: make NO_LOG=1
ifeq ($(NO_LOG), 1)
	CRYSTAL_FLAGS += -Dno_log
	export NO_LOG
endif

# Optional trace logging in release builds: make LOG_TRACE=1
ifeq ($(LOG_TRACE), 1)
	CRYSTAL_FLAGS += -Dlog_trace
	export LOG_TRACE
endif

# Output artifacts
BIN_DIR          = bin
TEST_BIN_DIR     = bin
TEMPLATE_BIN_DIR = template/bin
EXAMPLES_DIR     = examples
LAPIS            = $(BIN_DIR)/lapis$(EXE_EXT)
BRIDGE_LIB       = $(BIN_DIR)/crystal_bridge.$(SO_EXT)
PLUGIN_LIB       = $(BIN_DIR)/plugin.$(SO_EXT)
PLUGIN_ENTRY     ?= src/editor/plugin.cr
GAME_LIB         = $(BIN_DIR)/game.$(SO_EXT)
GAME_EXE         = $(BIN_DIR)/game$(EXE_EXT)
LIBGODOT_LIB     = $(BIN_DIR)/libgodot.$(SO_EXT)

# Aliases for backwards compatibility
BRIDGE_DLL       = $(BRIDGE_LIB)
PLUGIN_DLL       = $(PLUGIN_LIB)
GAME_DLL         = $(GAME_LIB)
LIBGODOT_DLL     = $(LIBGODOT_LIB)

.PHONY: all lapis install uninstall bridge plugin test_project test_standalone package_installer package-installer windows_installer windows-installer installer package_tests package-tests package_lapis package-lapis package_deb package-deb package_template package-template package_template_addon package-template-addon package_examples package-examples package_addon package-addon package_all package-all package_release package-release package_perf package-perf package_benchmarks package-benchmarks benchmarks benchmarks_run benchmarks-run package_game package-game package_web package-web package_source package-source new_addon new-addon new_example new-example setup_dev setup-dev setup_web setup-web run_editor run-editor run_test run-test run_ci_local run-ci-local ci-local ci ci_wasm ci-wasm test_web test-web wasm web game_web game-web template_web template-web template_addon_web template-addon-web examples_web examples-web perf_web perf-web export_templates export-templates recompile_addons recompile-addons verify_editor verify-editor test_wsl test-wsl report_android report-android examples examples_exe template template_addon perf perf_standalone perf_run perf_editor game_dll game_exe android package_android generate dump_api project_bindings deps addons sync engine spec spec_cli spec-cli test_cli test-cli test tests debug debug_editor debug-editor decompile analyze audit lint security docs run editor clean help

# Embedded source and manifest dependencies for the Lapis CLI binary (excludes bin/, lib/, .godot/, dist/, log/, and directory mtimes)
LAPIS_EMBEDDED_SOURCES = \
	$(wildcard tools/lapis/src/*.cr tools/lapis/src/*/*.cr tools/lapis/src/*/*/*.cr tools/lapis/src/*/*/*/*.cr tools/lapis/*.yml) \
	$(wildcard tools/installer/*.cr scripts/windows/install_deps.ps1 rsrc/windows/installer_manifest.res rsrc/windows/lapis_icon.res rsrc/gdextension_interface.h rsrc/web/lapis_web_editor_bridge.js rsrc/web/lapis_compiler.worker.js) \
	$(filter-out src/main.cr,$(wildcard src/*.cr)) \
	$(wildcard src/lapis/*.cr src/lapis/*/*.cr src/libgodot/*.cr src/libgodot/*/*.cr src/libgodot/*/*/*.cr src/editor/*.cr src/editor/*/*.cr src/bridge/*.cpp src/bridge/*.hpp src/bridge/*.h) \
	$(wildcard addons/crystal_integration/*.gd addons/crystal_integration/*.cfg addons/crystal_integration/*.gdextension addons/crystal_integration/*.sym addons/crystal_integration/*.svg) \
	$(wildcard template/Makefile template/README.md template/project.godot template/export_presets.cfg template/shard*.yml template/.ameba.yml template/.gitignore template/.githooks/* template/.github/workflows/*.yml template/scenes/*.tscn template/src/*.cr template/src/*/*.cr template/src/*/*/*.cr template/spec/*.cr template/spec/*/*.cr template/benchmarks/*.cr template/docs_src/*/*.yml) \
	$(wildcard template-addon/Makefile template-addon/README.md template-addon/project.godot template-addon/export_presets.cfg template-addon/shard*.yml template-addon/.ameba.yml template-addon/.gitignore template-addon/.githooks/* template-addon/addons/crystal_addon/*.gd template-addon/addons/crystal_addon/*.cfg template-addon/addons/crystal_addon/*.gdextension template-addon/.github/workflows/*.yml template-addon/src/*.cr template-addon/src/*/*.cr template-addon/src/*/*/*.cr template-addon/spec/*.cr template-addon/spec/*/*.cr template-addon/benchmarks/*.cr template-addon/docs_src/*/*.yml) \
	shard.yml godot-version.yml crystal-toolchain.yml

# Compile Lapis CLI toolchain if not present or source changed
$(LAPIS): $(LAPIS_EMBEDDED_SOURCES)
	@echo "[Lapis] Compiling Lapis toolchain $(LAPIS)..."
	@git config core.hooksPath .githooks || true
	@shards update --skip-postinstall || shards install --skip-postinstall || true
	@(cd tools/lapis && (shards update --skip-postinstall || shards install --skip-postinstall)) || true
ifeq ($(PLATFORM),windows)
	@mkdir -p $(BIN_DIR)
	@$(CRYSTAL) build --release --static tools/installer/lapis_installer_stub.cr -o $(BIN_DIR)/lapis_installer_stub.exe
	@$(CRYSTAL) build $(CRYSTAL_FLAGS) --static --link-flags "/STACK:0x2000000" tools/lapis/src/lapis.cr -o $(LAPIS)
else ifeq ($(PLATFORM),macos)
	@mkdir -p $(BIN_DIR)
	@rm -f $(LAPIS).tmp $(LAPIS)
	@GC_PFX=$$(brew --prefix bdw-gc 2>/dev/null || echo /opt/homebrew/opt/bdw-gc); \
	if [ -f "$$GC_PFX/lib/libgc.1.dylib" ]; then \
		cp -L "$$GC_PFX/lib/libgc.1.dylib" $(BIN_DIR)/libgc.1.dylib; \
		chmod 755 $(BIN_DIR)/libgc.1.dylib; \
		install_name_tool -id "@rpath/libgc.1.dylib" $(BIN_DIR)/libgc.1.dylib 2>/dev/null || true; \
		codesign --force --sign - $(BIN_DIR)/libgc.1.dylib 2>/dev/null || true; \
		cp -f $(BIN_DIR)/libgc.1.dylib $(BIN_DIR)/libgc.dylib; \
	fi
	@$(CRYSTAL) build $(CRYSTAL_FLAGS) --link-flags "-Wl,-headerpad_max_install_names -L$(shell brew --prefix bdw-gc 2>/dev/null || echo /opt/homebrew/opt/bdw-gc)/lib -Wl,-rpath,@executable_path -Wl,-rpath,@executable_path/addons/crystal_integration/bin -Wl,-rpath,@executable_path/../addons/crystal_integration/bin -Wl,-rpath,$(shell brew --prefix bdw-gc 2>/dev/null || echo /opt/homebrew/opt/bdw-gc)/lib" tools/lapis/src/lapis.cr -o $(LAPIS).tmp
	@for gcp in $$(otool -L $(LAPIS).tmp | awk '/libgc\..*\.dylib/ {print $$1}'); do install_name_tool -change "$$gcp" "@rpath/libgc.1.dylib" $(LAPIS).tmp 2>/dev/null || true; done
	@codesign --force --sign - $(LAPIS).tmp 2>/dev/null || true
	@chmod +x $(LAPIS).tmp
	@if ! ./$(LAPIS).tmp --version >/dev/null 2>&1; then \
		rm -f $(LAPIS).tmp; \
		$(CRYSTAL) build $(CRYSTAL_FLAGS) --link-flags "-L$(shell brew --prefix bdw-gc 2>/dev/null || echo /opt/homebrew/opt/bdw-gc)/lib -Wl,-rpath,@executable_path -Wl,-rpath,@executable_path/addons/crystal_integration/bin -Wl,-rpath,@executable_path/../addons/crystal_integration/bin -Wl,-rpath,$(shell brew --prefix bdw-gc 2>/dev/null || echo /opt/homebrew/opt/bdw-gc)/lib" tools/lapis/src/lapis.cr -o $(LAPIS).tmp; \
		chmod +x $(LAPIS).tmp; \
	fi
	@mv -f $(LAPIS).tmp $(LAPIS)
else
	@$(CRYSTAL) build --link-flags "-Wl,-rpath,\$$ORIGIN -Wl,-rpath,\$$ORIGIN/../share/lapis/addons/crystal_integration/bin -Wl,-rpath,\$$ORIGIN/../lib/lapis" $(CRYSTAL_FLAGS) tools/lapis/src/lapis.cr -o $(LAPIS)
endif
	@$(if $(filter 1,$(SKIP_AUTO_INSTALL)),,LAPIS_NO_AUTO_SYNC=1 ./$(LAPIS) install --sync-existing || true)

lapis: $(LAPIS)

# Install Lapis CLI toolchain globally to system/user PATH
install: $(LAPIS)
	@$(LAPIS) install $(if $(INSTALL_DIR),--dir "$(INSTALL_DIR)",) $(if $(PREFIX),--prefix "$(PREFIX)",) $(if $(filter 1,$(FORCE)),--force,)

# Uninstall Lapis CLI toolchain globally
uninstall: $(LAPIS)
	@$(LAPIS) install --uninstall $(if $(INSTALL_DIR),--dir "$(INSTALL_DIR)",) $(if $(PREFIX),--prefix "$(PREFIX)",)

# Run Carbon version bump and multi-target file synchronization
bump_version bump-version bump:
	@sh .githooks/pre-commit

# Default target: compile lapis, bridge, plugin, test project, standalone runner, examples, template, template_addon, perf, sync DLLs, run test suite, and Windows installer
all: lapis dirs deps bridge plugin addons dummy_addons test_project test_standalone examples template template_addon perf perf_standalone sync $(if $(filter 1,$(SKIP_TESTS)),,test) $(if $(filter windows,$(PLATFORM)),$(if $(filter 1,$(SKIP_INSTALLER)),,package_installer),)
	@echo ===================================================================
	@echo   Lapis Crystal library build completed successfully!
	@echo   Run 'make run' to launch test runner or 'make editor' for editor.
	@echo ===================================================================

# Ensure output directories exist
dirs: $(LAPIS)
	@$(LAPIS) dirs

# Compile C++ GDExtension bridge and sync to consumer projects
bridge: dirs src/bridge/crystal_bridge.cpp $(wildcard src/bridge/*.hpp) $(wildcard src/bridge/*.h)
	@echo [Bridge] Compiling GDExtension bridge $(BRIDGE_LIB)...
ifeq ($(PLATFORM),macos)
	$(CXX) -dynamiclib $(CXXFLAGS) src/bridge/crystal_bridge.cpp -o $(BRIDGE_LIB)
else
	$(CXX) -shared $(CXXFLAGS) src/bridge/crystal_bridge.cpp -o $(BRIDGE_LIB)
endif
	@$(LAPIS) sync

# Compile Crystal editor integration plugin library (plugin.dll)
plugin: dirs deps bridge
	@echo [Plugin] Compiling Crystal editor integration plugin $(PLUGIN_LIB)...
	@$(LAPIS) build --entry $(PLUGIN_ENTRY) --output $(PLUGIN_LIB) --link-flags "$(LINK_FLAGS)" $(if $(filter 1,$(RELEASE)),--release,) --flags "-Dlibgodot_addon -Deditor"
	@$(LAPIS) sync

# Synchronize addons across root, test, template, and examples
addons: dirs
	@$(LAPIS) sync --addons-only

# Build dummy test addons for multi-addon isolation stress tests
dummy_addons: dirs deps bridge
	@$(LAPIS) build addons $(if $(filter 1,$(RELEASE)),--release,)
	@$(LAPIS) sync

# Build test project (compiles root bin/game.dll from ENTRY)
test_project: dirs deps bridge addons dummy_addons
	@echo [Test] Building host test suite library $(GAME_LIB)...
	@$(LAPIS) build --entry $(ENTRY) --output $(GAME_LIB) --link-flags "$(LINK_FLAGS)" $(if $(filter 1,$(RELEASE)),--release,)
	@$(LAPIS) sync

# Build standalone test project executable
test_standalone: dirs deps bridge addons dummy_addons
	@echo [Test] Building standalone test suite executable $(GAME_EXE)...
	@$(LAPIS) build --entry $(ENTRY) --output $(GAME_EXE) $(if $(filter 1,$(RELEASE)),--release,)
	@$(LAPIS) sync

# Build all showcase examples in examples/
examples: dirs deps bridge addons
	@echo [Examples] Building all projects in $(EXAMPLES_DIR)...
	@$(LAPIS) build examples $(if $(filter 1,$(RELEASE)),--release,)

# Build standalone executables for all projects in examples/
examples_exe: dirs deps bridge addons
	@echo [Examples] Building standalone executables for all projects in $(EXAMPLES_DIR)...
	@$(LAPIS) build examples --exe $(if $(filter 1,$(RELEASE)),--release,)

# Build starter game template project
template: dirs deps bridge addons
	@echo [Template] Building template project...
	$(MAKE) -C template RELEASE=$(RELEASE)

# Build addon starter template project
template_addon: dirs deps bridge addons
	@echo [TemplateAddon] Building template-addon project...
	$(MAKE) -C template-addon RELEASE=$(RELEASE)

# Dedicated performance stress testing project
perf: dirs deps bridge addons
	@echo [Performance] Building performance stress benchmark...
	$(MAKE) -C performance RELEASE=$(RELEASE)

# Build standalone performance suite executable
perf_standalone: dirs deps bridge addons
	@echo [Performance] Building standalone performance benchmark executable...
	$(MAKE) -C performance standalone RELEASE=$(RELEASE)

# Provision WebAssembly toolchain & Godot web_dlink export templates
setup_web setup-web: $(LAPIS)
	@echo [SetupWeb] Provisioning WebAssembly runtime archives and Godot web_dlink templates...
	@$(LAPIS) setup web $(if $(VERSION),-v "$(VERSION)",) $(if $(filter 1,$(FORCE)),-f,)

# Cross-compile root Lapis project into a Godot 4.8 SIDE_MODULE=2 game.wasm
game_web game-web: $(LAPIS)
	@echo [Web] Cross-compiling root Lapis project to WebAssembly...
	@$(LAPIS) build web -p . $(if $(filter 1,$(RELEASE)),-r,) $(if $(filter 1,$(FORCE)),-F,) $(if $(filter 1,$(THREADS)),--threads,)

# Cross-compile starter game template to WebAssembly
template_web template-web: $(LAPIS)
	@echo [Template:Web] Cross-compiling template project to WebAssembly...
	$(MAKE) -C template web RELEASE=$(or $(RELEASE),1) FORCE=$(FORCE)

# Cross-compile standalone addon template to WebAssembly
template_addon_web template-addon-web: $(LAPIS)
	@echo [TemplateAddon:Web] Cross-compiling template-addon project to WebAssembly...
	$(MAKE) -C template-addon web RELEASE=$(or $(RELEASE),1) FORCE=$(FORCE)

# Cross-compile all showcase examples in examples/ to WebAssembly
examples_web examples-web: $(LAPIS)
	@echo [Examples:Web] Cross-compiling all projects in $(EXAMPLES_DIR) to WebAssembly...
	@$(LAPIS) build examples --web $(if $(filter 1,$(RELEASE)),-r,-r) $(if $(filter 1,$(FORCE)),-F,)

# Cross-compile performance stress suite to WebAssembly
perf_web perf-web: $(LAPIS)
	@echo [Performance:Web] Cross-compiling performance suite to WebAssembly...
	$(MAKE) -C performance web RELEASE=$(or $(RELEASE),1) FORCE=$(FORCE)

# Build WebAssembly side modules across Lapis, template, template-addon, examples, and performance
wasm web: game_web template_web template_addon_web examples_web perf_web
	@echo [Web] All Lapis WebAssembly (wasm32) targets compiled successfully!

# Package playable HTML5 / WebAssembly distribution bundle
package_web package-web: $(LAPIS)
	@echo [Package:Web] Packaging HTML5 / WebAssembly distribution...
	@$(LAPIS) package web -p "$(or $(PROJECT),template)" $(if $(NAME),-n "$(NAME)",) $(if $(filter 0,$(RELEASE)),,-r) $(if $(or $(TARGET_DIR),$(EXPORT_DIR)),-t "$(or $(TARGET_DIR),$(EXPORT_DIR))",) $(if $(or $(OUTPUT),$(ZIP_NAME)),-o "$(or $(OUTPUT),$(ZIP_NAME))",) $(if $(filter 1,$(FORCE)),-f,) $(if $(filter 1,$(THREADS)),--threads,)

# Run end-to-end WebAssembly compatibility audit, builds, and binary verification
ci_wasm ci-wasm test_web test-web: $(LAPIS)
	@echo [CI:WASM] Auditing Web compatibility across templates, examples, and performance...
	@$(LAPIS) analyze --web-check -p template
	@$(LAPIS) analyze --web-check -p template-addon
	@$(LAPIS) analyze --web-check -p examples/basic_demo
	@$(LAPIS) analyze --web-check -p examples/crshader_demo
	@$(LAPIS) analyze --web-check -p examples/multiplayer_demo
	@$(LAPIS) analyze --web-check -p performance
	@$(MAKE) wasm RELEASE=$(or $(RELEASE),1) FORCE=$(FORCE)
	@echo [CI:WASM] All WebAssembly audits and SIDE_MODULE=2 builds passed!

# Provision Android SDK/NDK, Bionic static archives, debug keystore, and Godot Android templates
setup_android setup-android: $(LAPIS)
	@echo [SetupAndroid] Provisioning Android toolchain, runtime archives, and Godot Android templates...
	@$(LAPIS) setup android $(if $(VERSION),-v "$(VERSION)",) $(if $(filter 1,$(FORCE)),-f,)

# Cross-compile Android ELF shared libraries (arm64-v8a & x86_64, 16KB page-aligned) across templates & examples
android game_android game-android: $(LAPIS)
	@echo [Android] Cross-compiling Lapis projects to Android ELF (16KB page-aligned)...
	@$(LAPIS) build android -p template --abi="$(or $(ABI),arm64-v8a,x86_64)" $(if $(filter 0,$(RELEASE)),,-r) $(if $(filter 1,$(FORCE)),-F,)
	@$(LAPIS) build android -p template-addon --abi="$(or $(ABI),arm64-v8a,x86_64)" $(if $(filter 0,$(RELEASE)),,-r) $(if $(filter 1,$(FORCE)),-F,)
	@$(LAPIS) build examples --android --abi="$(or $(ABI),arm64-v8a,x86_64)" $(if $(filter 0,$(RELEASE)),,-r) $(if $(filter 1,$(FORCE)),-F,)
	@$(LAPIS) build android -p performance --abi="$(or $(ABI),arm64-v8a,x86_64)" $(if $(filter 0,$(RELEASE)),,-r) $(if $(filter 1,$(FORCE)),-F,)
	@echo [Android] All Lapis Android ELF targets compiled & verified!

# Package signed, 16KB page-aligned Android APK or AAB
package_android package-android: $(LAPIS)
	@echo [Package:Android] Packaging signed Android distribution...
	@$(LAPIS) package android -p "$(or $(PROJECT),template)" --abi="$(or $(ABI),arm64-v8a,x86_64)" $(if $(NAME),-n "$(NAME)",) $(if $(filter 0,$(RELEASE)),,-r) $(if $(or $(TARGET_DIR),$(EXPORT_DIR)),-t "$(or $(TARGET_DIR),$(EXPORT_DIR))",) $(if $(or $(OUTPUT),$(APK_NAME)),-o "$(or $(OUTPUT),$(APK_NAME))",) $(if $(filter 1,$(FORCE)),-f,) $(if $(filter 1,$(AAB)),--aab,)

# Run end-to-end Android compatibility audit, ELF builds, APK packaging, and verification
ci_android ci-android report_android report-android: $(LAPIS)
	@echo [CI:Android] Auditing Android compatibility across templates, examples, and performance...
	@$(LAPIS) analyze --android-check -p template
	@$(LAPIS) analyze --android-check -p template-addon
	@$(LAPIS) analyze --android-check -p examples/basic_demo
	@$(LAPIS) analyze --android-check -p examples/crshader_demo
	@$(LAPIS) analyze --android-check -p examples/multiplayer_demo
	@$(LAPIS) analyze --android-check -p performance
	@$(MAKE) android RELEASE=$(or $(RELEASE),1) FORCE=$(FORCE)
	@echo [CI:Android] All Android audits and 16KB ELF builds passed!

# Package standalone test suite into tests-<platform>.zip
package_tests package-tests: test_standalone
	@echo [Package] Packaging standalone test suite...
	@$(LAPIS) package tests $(if $(TARGET_DIR),-t "$(TARGET_DIR)",) $(if $(ZIP_NAME),-o "$(ZIP_NAME)",) $(if $(filter 1,$(RELEASE)),-r,)

# Package standalone performance benchmark into perf-<platform>.zip
package_perf package-perf: perf_standalone
	@echo [Package] Packaging standalone performance benchmark...
	@$(LAPIS) package perf $(if $(TARGET_DIR),-t "$(TARGET_DIR)",) $(if $(or $(ARCHIVE_NAME),$(ZIP_NAME)),-o "$(or $(ARCHIVE_NAME),$(ZIP_NAME))",) $(if $(filter 1,$(RELEASE)),-r,)

# Package starter template project into template-project.zip
package_template package-template: template
	@echo [Package] Packaging starter template project...
	@$(LAPIS) package template $(if $(ZIP_NAME),-o "$(ZIP_NAME)",) $(if $(or $(filter 1,$(BUNDLE)),$(filter 1,$(BUNDLE_BINARIES))),--bundle-binaries,)

# Package addon starter template into template-addon-project.zip
package_template_addon package-template-addon: template_addon
	@echo [Package] Packaging addon starter template...
	@$(LAPIS) package template-addon $(if $(ZIP_NAME),-o "$(ZIP_NAME)",) $(if $(or $(filter 1,$(BUNDLE)),$(filter 1,$(BUNDLE_BINARIES))),--bundle-binaries,)

# Package standalone examples (with source + installed scripts + binaries) into examples-<platform>.zip
package_examples package-examples: examples
	@echo [Package] Packaging standalone examples...
	@$(LAPIS) package examples $(if $(ZIP_NAME),-o "$(ZIP_NAME)",)

# Package official crystal_integration addon into godot-crystal-addon.zip
package_addon package-addon: $(LAPIS)
	@echo [Package] Packaging official Crystal integration addon...
	@$(LAPIS) package addon $(if $(PLATFORM),--platform "$(PLATFORM)",) $(if $(ZIP_NAME),-o "$(ZIP_NAME)",) $(if $(TARGET_DIR),-t "$(TARGET_DIR)",)

# Package standalone Lapis toolchain into lapis-<platform>.zip / tar.gz
package_lapis package-lapis: $(LAPIS)
	@echo [Package] Packaging standalone Lapis toolchain...
	@$(LAPIS) package lapis $(if $(PLATFORM),--platform "$(PLATFORM)",) $(if $(TARGET_DIR),-t "$(TARGET_DIR)",) $(if $(or $(ARCHIVE_NAME),$(ZIP_NAME)),-o "$(or $(ARCHIVE_NAME),$(ZIP_NAME))",) $(if $(filter 1,$(RELEASE)),-r,)

# Package Lapis Debian (.deb) package
package_deb package-deb: $(LAPIS)
ifneq ($(PLATFORM),linux)
	@echo "Error: Debian package (.deb) can only be built on Linux (current platform: $(PLATFORM))."
	@exit 1
else
	@echo [Package] Packaging Lapis Debian package...
	@$(LAPIS) package deb $(if $(TARGET_DIR),-t "$(TARGET_DIR)",) $(if $(or $(DEB_NAME),$(OUTPUT)),-o "$(or $(DEB_NAME),$(OUTPUT))",) $(if $(VERSION),-v "$(VERSION)",) $(if $(ARCH),-a "$(ARCH)",)
endif

# Package standalone Windows GUI installer executable (.exe)
package_installer package-installer windows_installer windows-installer installer: $(LAPIS)
ifneq ($(PLATFORM),windows)
	@echo "Error: Windows installer (.exe) can only be built on Windows (current platform: $(PLATFORM))."
	@exit 1
else
	@echo [Package] Packaging Windows installer executable...
	@$(LAPIS) package windows-installer $(if $(TARGET_DIR),-t "$(TARGET_DIR)",) $(if $(or $(INSTALLER_NAME),$(OUTPUT)),-o "$(or $(INSTALLER_NAME),$(OUTPUT))",) $(if $(VERSION),-v "$(VERSION)",) $(if $(filter 1,$(RELEASE)),-r,)
endif

# Package all release archives and checksums into bin/release_dist/
package_all package-all package_release package-release:
	@echo "[Package] Packaging all release archives into $(or $(OUTPUT_DIR),$(TARGET_DIR),bin/release_dist)..."
	@$(LAPIS) package release $(if $(or $(OUTPUT_DIR),$(TARGET_DIR)),-t "$(or $(OUTPUT_DIR),$(TARGET_DIR))",) $(if $(filter 1,$(SKIP_TESTS)),--skip-tests,) $(if $(filter 1,$(SKIP_PERF)),--skip-perf,) $(if $(filter 1,$(SKIP_BENCHMARKS)),--skip-benchmarks,)

# Package Crystal vs GDScript benchmarks suite
package_benchmarks package-benchmarks:
	@echo [Package] Packaging benchmarks into $(or $(OUTPUT_DIR),$(TARGET_DIR),bin/release_dist)...
	@$(LAPIS) package benchmarks $(if $(or $(OUTPUT_DIR),$(TARGET_DIR)),-t "$(or $(OUTPUT_DIR),$(TARGET_DIR))",) $(if $(or $(OUTPUT),$(ARCHIVE)),-o "$(or $(OUTPUT),$(ARCHIVE))",) $(if $(filter 1,$(RELEASE)),-r,)

# Build benchmarks suite binaries
benchmarks:
	@echo [Benchmarks] Building Crystal vs GDScript benchmarks suite...
	@$(MAKE) -C benchmarks build RELEASE=$(RELEASE)

# Run benchmarks and output visual bar chart
benchmarks_run benchmarks-run: benchmarks
	@echo [Benchmarks] Running Crystal vs GDScript benchmarks and generating chart...
	@$(MAKE) -C benchmarks run ITERATIONS=$(or $(ITERATIONS),3)

# Package playable standalone Godot game (binary + PCK + runtime DLLs)
package_game package-game:
	@echo [Package] Packaging playable standalone Godot game...
	@$(LAPIS) package game $(if $(or $(PROJECT),$(PATH)),-p "$(or $(PROJECT),$(PATH))",) $(if $(NAME),-n "$(NAME)",) $(if $(filter 1,$(RELEASE)),-r,) $(if $(filter 1,$(DEBUG)),--debug,) $(if $(or $(TARGET_DIR),$(EXPORT_DIR)),-t "$(or $(TARGET_DIR),$(EXPORT_DIR))",) $(if $(filter 1,$(FORCE)),-f,)

# Package portable project source archive (.zip) excluding non-source directories
package_source package-source: $(LAPIS)
	@echo [Package] Packaging portable project source archive...
	@$(LAPIS) package source $(if $(or $(PROJECT),$(PATH)),-p "$(or $(PROJECT),$(PATH))",) $(if $(NAME),-n "$(NAME)",) $(if $(or $(OUTPUT),$(ZIP_NAME)),-o "$(or $(OUTPUT),$(ZIP_NAME))",) $(if $(or $(TARGET_DIR),$(EXPORT_DIR)),-t "$(or $(TARGET_DIR),$(EXPORT_DIR))",)

# Scaffold a new compiled Crystal GDExtension addon project
new_addon new-addon:
ifeq ($(strip $(NAME)),)
	@echo Error: 'NAME' parameter is required.
	@echo Usage: make new-addon NAME=my_addon [DIR=path/to/addon] [AUTHOR="Author"] [DESC="Description"]
	@exit 1
else
	@echo [Scaffold] Scaffolding new Crystal GDExtension Addon '$(NAME)'...
	@$(LAPIS) scaffold addon $(NAME) $(if $(or $(DIR),$(TARGET),$(TARGET_PATH)),-d "$(or $(DIR),$(TARGET),$(TARGET_PATH))",) $(if $(AUTHOR),-a "$(AUTHOR)",) $(if $(or $(DESC),$(DESCRIPTION)),--desc "$(or $(DESC),$(DESCRIPTION))",)
endif

# Scaffold a new Lapis showcase example project
new_example new-example:
ifeq ($(strip $(NAME)),)
	@echo Error: 'NAME' parameter is required.
	@echo Usage: make new-example NAME=my_example [DIR=path/to/example]
	@exit 1
else
	@echo [Scaffold] Scaffolding new Lapis Example '$(NAME)'...
	@$(LAPIS) scaffold example $(NAME) $(if $(or $(DIR),$(TARGET),$(TARGET_PATH)),-d "$(or $(DIR),$(TARGET),$(TARGET_PATH))",)
endif


perf_run: perf
	@echo [Performance] Launching performance stress benchmark...
	$(MAKE) -C performance run ARGS="$(ARGS)"

perf_editor: perf
	@echo [Performance] Opening performance project in Godot Editor...
	$(MAKE) -C performance editor

# Compile game_dll for all consumers and synchronize
game_dll: dirs deps bridge addons test_project examples template template_addon perf sync
	@echo [Build] All game library targets compiled and synced!

game_exe: dirs deps bridge
	@echo [Standalone] Compiling standalone game executable from $(ENTRY)...
	@$(LAPIS) build --entry $(ENTRY) --output $(GAME_EXE) $(if $(filter 1,$(RELEASE)),--release,)

# Generate Crystal bindings from Godot extension_api.json
dump_api: $(LAPIS)
	@echo [API] Dumping extension_api.json from Godot...
	@$(LAPIS) bind engine --dump

generate bind_engine: $(LAPIS)
	@echo [Generator] Generating complete Godot bindings from extension_api.json...
	@$(LAPIS) bind engine

# Generate typed Crystal bindings for project custom GDScript and plugin nodes
project_bindings bind_project: $(LAPIS)
	@echo [API] Dumping and generating typed bindings for project custom GDScript and plugin nodes...
	@$(LAPIS) bind project $(if $(PROJECT),-p $(PROJECT),-p template)

# Copy Crystal runtime dependencies and libgodot to all bin dirs
deps: dirs
	@echo [Dependencies] Ensuring runtime libraries are available in bin/ and template/bin/...
	@shards install --skip-postinstall || true
	@$(LAPIS) deps

# Synchronize compiled binaries and runtime dependencies to consumer projects
sync: addons
	@echo [Sync] Syncing runtime libraries and bridge to template/bin and examples...
	@$(LAPIS) sync
	@$(MAKE) $(LAPIS)

# Build Godot engine shared library from source (requires godot-src and scons)
engine:
	@echo Compiling Godot Engine shared library $(LIBGODOT_LIB) via SCons...
	$(SCONS) -C godot-src target=template_debug dev_build=yes library_type=shared_library -j$(SCONS_JOBS)
	@$(LAPIS) sync
	@echo $(LIBGODOT_LIB) updated successfully!

# Update and synchronize Table of Contents across all skills in .agents/skills/
skills_toc update_skills_toc update-skills-toc:
	@echo [Skills] Updating Table of Contents with exact line numbers across all skills...
	@$(CRYSTAL) run tools/update_skill_tocs.cr

# Check that Table of Contents across all skills in .agents/skills/ are up to date
check_skills_toc check-skills-toc:
	@echo [Skills] Verifying Table of Contents line numbers across all skills...
	@$(CRYSTAL) run tools/update_skill_tocs.cr -- --check

# Run Crystal unit specifications (spec and tools/lapis/spec)
spec: check_skills_toc
	@echo "[Spec] Running Phase 1a: Engine & EditorDriver specifications (spec)..."
	$(CRYSTAL) spec spec
	@echo "[Spec] Running Phase 1b: Lapis CLI specifications (tools/lapis/spec)..."
	$(CRYSTAL) spec tools/lapis/spec

# Run only Lapis CLI toolchain unit specifications
spec_cli spec-cli test_cli test-cli:
	@echo "[Spec] Running Phase 1b: Lapis CLI specifications (tools/lapis/spec)..."
	$(CRYSTAL) spec tools/lapis/spec

# Run complete test suites and verification (Crystal specs, in-editor @tool tests, standalone runner, runtime project tests, smoke tests)
test tests: test_standalone
	@$(LAPIS) test $(if $(filter 1,$(SKIP_SPECS)),--skip-specs,) $(if $(filter 1,$(SKIP_TOOL_TESTS)),--skip-tool-tests,) $(if $(filter 1,$(SKIP_RUNTIME_TESTS)),--skip-runtime-tests,) $(if $(filter 1,$(TUI)),--tui,) $(if $(or $(filter 1,$(NO_TUI)),$(filter 0,$(TUI))),--no-tui,)

# Run headless in-editor live reload and inspector node selection test
test_editor test-editor:
	@echo [Test] Running in-editor live reload and inspector verification...
	$(CRYSTAL) spec spec/editor_reload_spec.cr

# Unified test runner (supports interactive UI or automated suite)
run_test run-test:
ifeq ($(or $(filter 1,$(INTERACTIVE)),$(filter 1,$(UI))),1)
	@echo Launching Crystal Lapis Interactive Test Runner...
	@$(LAPIS) run -p .
else
	@$(LAPIS) test $(if $(filter 1,$(SKIP_SPECS)),--skip-specs,) $(if $(filter 1,$(SKIP_TOOL_TESTS)),--skip-tool-tests,) $(if $(filter 1,$(SKIP_RUNTIME_TESTS)),--skip-runtime-tests,) $(if $(filter 1,$(TUI)),--tui,) $(if $(or $(filter 1,$(NO_TUI)),$(filter 0,$(TUI))),--no-tui,)
endif

# Run complete local CI test matrix harness
run_ci_local run-ci-local ci-local ci:
	@$(LAPIS) test

# Download and configure Godot engine binary for development
setup_dev setup-dev:
	@$(LAPIS) setup $(if $(VERSION),-v "$(VERSION)",)

# Generate offline HTML documentation
docs:
	@$(LAPIS) docs

# Launch test project using Godot
run:
	@echo Launching Crystal Lapis Test Runner...
	@$(LAPIS) run -p .

# Launch Godot editor for test project
editor:
	@echo Opening Godot Editor for Test Project...
	@$(LAPIS) editor -p .

# Unified Godot editor launcher with shadow logging, auto-quit, and debug flags
run_editor run-editor:
	@$(LAPIS) editor -p "$(or $(PROJECT),$(PATH),.)" $(if $(or $(QUIT),$(QUIT_AFTER)),--quit-after $(or $(QUIT),$(QUIT_AFTER)),)

# Run project under radare2 native debugger
debug:
	@echo Launching Crystal Lapis under radare2 Debugger...
	@$(LAPIS) editor -r -p "$(or $(PROJECT),$(PATH),.)" --debug

# Open Godot Editor under radare2 native debugger
debug_editor debug-editor:
	@echo Opening Godot Editor under radare2 Debugger...
	@$(LAPIS) editor -p "$(or $(PROJECT),$(PATH),.)" --debug $(if $(or $(QUIT),$(QUIT_AFTER)),--quit-after $(or $(QUIT),$(QUIT_AFTER)),)

# Native decompile target via radare2
decompile:
	@$(LAPIS) decompile $(if $(BIN),$(BIN),bin/game.$(SO_EXT)) $(TARGET) $(if $(filter 1,$(ASM)),--asm,) $(if $(filter 1,$(SIDE_BY_SIDE)),--side-by-side,) $(if $(filter 1,$(VERIFY)),--verify,)

# Native binary analysis, hardening audit, and section budget verification via radare2
analyze audit:
	@$(LAPIS) analyze $(if $(BIN),$(BIN),bin/game.$(SO_EXT)) $(if $(filter 1,$(JSON)),--json,) $(if $(filter 1,$(BUDGET)),--budget-check,) $(if $(filter 1,$(QUICK)),--quick,) $(if $(OUTPUT),-o "$(OUTPUT)",)

# Built-in Crystal static linting & Ameba-Security vulnerability auditing
lint: $(LAPIS)
	@$(LAPIS) lint $(ARGS)

security: $(LAPIS)
	@$(LAPIS) lint --security $(ARGS)

# Recompile all Crystal addons found across a project
recompile_addons recompile-addons:
	@$(LAPIS) build addons $(if $(filter 1,$(RELEASE)),--release,)

# Clean build artifacts (preserves libgodot.dll and runtime DLLs)
clean:
	@$(LAPIS) clean

# Display help menu
help:
	@echo =========================================================================================
	@echo   Lapis for Crystal - Root Build and Command Reference
	@echo =========================================================================================
	@echo   CORE BUILD TARGETS:
	@echo     make                        Build bridge, test project, examples, template, sync, verify
	@echo     make bridge                 Compile C++ GDExtension bridge: bin/crystal_bridge.dll
	@echo     make plugin                 Compile Crystal editor plugin library: bin/plugin.dll
	@echo     make test_project           Compile test suite library: test/bin/game.dll
	@echo     make examples               Compile all showcase projects in examples/
	@echo     make template               Compile starter game template: template/bin/game.dll
	@echo     make template_addon         Compile addon starter template: template-addon/
	@echo     make perf                   Compile performance stress benchmark: performance/
	@echo     make game_dll               Compile and synchronize game.dll across all targets
	@echo     make wasm                   Cross-compile WASM side modules across Lapis, templates, examples, perf
	@echo     make package-web            Package playable HTML5 / WebAssembly bundle [PROJECT=template]
	@echo     make ci-wasm                Run Web compatibility audit and build all WASM targets
	@echo     make deps                   Verify and copy runtime DLLs: gc, iconv, pcre2, libgodot
	@echo     make sync                   Synchronize binaries and addons across consumer projects
	@echo     make clean                  Remove compiled game and bridge binaries
	@echo     make install                Install Lapis CLI globally [INSTALL_DIR=...] [PREFIX=...] [FORCE=1]
	@echo     make uninstall              Uninstall Lapis CLI globally [INSTALL_DIR=...] [PREFIX=...]
	@echo.
	@echo   SCAFFOLDING TARGETS:
	@echo     make new-addon NAME=^<n^>      Scaffold new addon [DIR=...] [AUTHOR=...] [DESC=...]
	@echo     make new-example NAME=^<n^>    Scaffold new example project [DIR=...]
	@echo.
	@echo   PACKAGING TARGETS:
	@echo     make package-game           Package playable game [PROJECT=.] [RELEASE=1] [FORCE=1]
	@echo     make package-source         Package portable source zip [PROJECT=.] [OUTPUT=...] [TARGET_DIR=...]
	@echo     make package-release        Package all release archives into bin/release_dist/
	@echo     make package-installer      Package standalone Windows GUI installer executable .exe
	@echo     make package-deb            Package Lapis Debian package .deb
	@echo     make package-tests          Package standalone test runner into tests-^<platform^>.zip
	@echo     make package-template       Package starter template into template-project.zip
	@echo     make package-template-addon Package addon template into template-addon-project.zip
	@echo     make package-examples       Package examples into examples-^<platform^>.zip
	@echo     make package-addon          Package crystal_integration addon into zip
	@echo     make package-perf           Package performance benchmark into perf-^<platform^>.zip
	@echo     make package-benchmarks     Package benchmarks suite into benchmarks-^<platform^>.zip
	@echo.
	@echo   BENCHMARKS:
	@echo     make benchmarks             Compile Crystal vs GDScript benchmarks suite
	@echo     make benchmarks-run         Run benchmarks and generate comparative SVG/ANSI chart [ITERATIONS=3]
	@echo.
	@echo   EXECUTION, TESTING AND DEBUGGING:
	@echo     make run                    Launch test suite in Godot
	@echo     make editor                 Open test suite in Godot Editor
	@echo     make run-editor             Launch editor [PROJECT=...] [LOG=...] [QUIT=...] [DEBUG=1]
	@echo     make run-test               Run tests [UI=1] [SKIP_SPECS=1] [SKIP_RUNTIME_TESTS=1]
	@echo     make run-ci-local           Simulate local GitHub Actions CI matrix harness
	@echo     make test                   Run complete test suite and verification specs
	@echo     make spec                   Run headless Crystal unit specifications: test/spec
	@echo     make debug                  Run test suite under radare2 native debugger [PROJECT=...]
	@echo     make debug-editor           Open Godot Editor under radare2 native debugger [PROJECT=...]
	@echo     make decompile              Decompile binary symbols with radare2 [BIN=...] [TARGET=...]
	@echo     make analyze                Perform radare2 binary, GC, and security hardening audit [BIN=...] [JSON=1] [BUDGET=1]
	@echo.
	@echo   ENGINE AND DEVELOPER TOOLS:
	@echo     make setup-dev              Download/setup Godot engine binary [VERSION=...]
	@echo     make export-templates       Ensure Godot export templates installed [VERSION=...]
	@echo     make recompile-addons       Recompile all Crystal addons in project [PROJECT=...]
	@echo     make verify-editor          Verify editor launch, hot-reload, clean exit [PROJECT=...]
	@echo     make test-wsl               Run Linux test suite inside WSL: Ubuntu
	@echo     make report-android         Audit Android binaries and APK artifacts
	@echo     make dump_api               Dump extension_api.json from Godot
	@echo     make generate               Generate typed Crystal bindings from extension_api.json
	@echo     make project_bindings       Generate typed bindings for project custom GDScript
	@echo     make docs                   Generate offline HTML API documentation in docs/
	@echo =========================================================================================
