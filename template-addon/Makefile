# =============================================================================
# Crystal Godot Addon Template Makefile
# =============================================================================

ADDON_NAME      ?= crystal_addon
ADDON_DIR       = addons/$(ADDON_NAME)
ADDON_BIN_DIR   = $(ADDON_DIR)/bin

ifeq ($(OS),Windows_NT)
	PLATFORM        = windows
	SO_EXT          = dll
	EXE_EXT         = .exe
	GODOT           ?= $(if $(wildcard ./godot.exe),./godot.exe,$(if $(wildcard ../godot.exe),../godot.exe,godot.exe))
	LINK_FLAGS      ?= /DLL /ENTRY:_DllMainCRTStartup /EXPORT:crystal_godot_init
else
	UNAME_S := $(shell uname -s 2>/dev/null)
	ifeq ($(UNAME_S),Darwin)
		PLATFORM        = macos
		SO_EXT          = dylib
		EXE_EXT         =
		GODOT           ?= $(if $(wildcard ./godot),./godot,$(if $(wildcard ../godot),../godot,godot))
		LINK_FLAGS      ?= -dynamiclib
	else
		PLATFORM        = linux
		SO_EXT          = so
		EXE_EXT         =
		GODOT           ?= $(if $(wildcard ./godot),./godot,$(if $(wildcard ../godot),../godot,godot))
		LINK_FLAGS      ?= -shared
	endif
endif

ENTRY           ?= src/main.cr
LAPIS           ?= $(if $(wildcard ./bin/lapis$(EXE_EXT)),./bin/lapis$(EXE_EXT),$(if $(wildcard ../bin/lapis$(EXE_EXT)),../bin/lapis$(EXE_EXT),$(if $(wildcard ../../bin/lapis$(EXE_EXT)),../../bin/lapis$(EXE_EXT),$(if $(wildcard ./lib/lapis/bin/lapis$(EXE_EXT)),./lib/lapis/bin/lapis$(EXE_EXT),lapis$(EXE_EXT)))))
GAME_LIB        = $(ADDON_BIN_DIR)/game.$(SO_EXT)
BRIDGE_SRC      = ../bin/crystal_bridge.$(SO_EXT)
SOURCE_DIR      = $(if $(wildcard ../src),../src,lib)

CRYSTAL_FLAGS   =
ifeq ($(strip $(RELEASE)),1)
	CRYSTAL_FLAGS += --release
endif

.PHONY: all build web wasm package_web package-web android package_android package-android setup_android setup-android deps bridge extension_list addons project_bindings project-bindings bindings package package_addon package-addon export export_release export-release rebuild run editor run_editor run-editor test spec docs setup_dev setup-dev setup_web setup-web clean help

all: dirs deps bridge extension_list addons project_bindings build
	@echo ===================================================================
	@echo   Crystal Godot Addon '$(ADDON_NAME)' built successfully!
	@echo   Run 'make editor' to test in editor or 'make package' to create zip.
	@echo ===================================================================

dirs:
	@$(LAPIS) dirs

deps: dirs
	@$(LAPIS) deps -t $(ADDON_BIN_DIR)

bridge: dirs
	@$(LAPIS) sync

extension_list: dirs
	@$(LAPIS) sync

addons: dirs
	@$(LAPIS) sync --addons-only

project_bindings project-bindings: dirs
	@echo [Addon] Dumping project custom GDScript and plugin nodes...
	@$(LAPIS) bind project -p .

bindings: project_bindings

build: dirs deps bridge extension_list addons project_bindings
	@echo [Addon] Compiling $(GAME_LIB) from $(ENTRY)...
	@$(LAPIS) build -e $(ENTRY) -o $(GAME_LIB) -l '$(LINK_FLAGS)' $(if $(filter 1,$(RELEASE)),-r,) -s $(SOURCE_DIR) --flags "-Dlibgodot_addon"
	@$(LAPIS) sync

package package_addon package-addon: all
	@echo [Addon] Packaging distributable zip for '$(ADDON_NAME)'...
	@$(LAPIS) package addon -p . -n $(ADDON_NAME) $(if $(TARGET_DIR),-t "$(TARGET_DIR)",)

web wasm:
	@echo [Addon] Cross-compiling $(ADDON_BIN_DIR)/web/game.wasm from $(ENTRY)...
	@$(LAPIS) build web -p . $(if $(filter 1,$(RELEASE)),-r,) $(if $(filter 1,$(FORCE)),-F,) $(if $(filter 1,$(THREADS)),--threads,) -s $(SOURCE_DIR)

package_web package-web: web
	@echo [Addon] Packaging WebAssembly addon archive and HTML5 demo...
	@$(LAPIS) package addon -p . -n $(ADDON_NAME) --platform web $(if $(TARGET_DIR),-t "$(TARGET_DIR)",)

setup_web setup-web:
	@$(LAPIS) setup web $(if $(VERSION),-v "$(VERSION)",) $(if $(filter 1,$(FORCE)),-f,)

android:
	@echo [Addon] Cross-compiling Android $(ADDON_BIN_DIR)/android/{arm64-v8a,x86_64}/libgame.so (16KB page-aligned)...
	@$(LAPIS) build android -p . --abi="$(or $(ABI),arm64-v8a,x86_64)" $(if $(filter 0,$(RELEASE)),,-r) $(if $(filter 1,$(FORCE)),-F,) -s $(SOURCE_DIR)

package_android package-android: android
	@echo [Addon] Packaging Android addon archive for '$(ADDON_NAME)'...
	@$(LAPIS) package addon -p . -n $(ADDON_NAME) --platform android $(if $(TARGET_DIR),-t "$(TARGET_DIR)",)

setup_android setup-android:
	@$(LAPIS) setup android $(if $(VERSION),-v "$(VERSION)",) $(if $(filter 1,$(FORCE)),-f,)

export: package

export_release export-release:
	@echo [Addon] Packaging release optimized distributable zip for '$(ADDON_NAME)'...
	@$(MAKE) package RELEASE=1

rebuild: clean all

editor: all
	@echo [Addon] Launching Godot Editor to test addon...
	$(GODOT) --editor --path .

run: all
	@echo [Addon] Running Godot project with addon...
	$(GODOT) --path .

run_editor run-editor: all
	@$(LAPIS) editor -p . $(if $(or $(QUIT),$(QUIT_AFTER)),--quit-after $(or $(QUIT),$(QUIT_AFTER)),)

setup_dev setup-dev: setup_hooks
	@$(LAPIS) setup $(if $(VERSION),-v "$(VERSION)",)

setup_hooks setup-hooks:
	@git config core.hookspath .githooks 2>/dev/null || true
	@echo [Git] Enabled pre-commit version auto-increment hook (.githooks/pre-commit)

bump_version bump-version bump:
	@sh .githooks/pre-commit

tag release_tag release-tag:
	@VER=$$(awk '/^version:/ {print $$2}' shard.yml 2>/dev/null | tr -d ' "\r\n'); \
	if [ -z "$$VER" ]; then VER="0.1.0"; fi; \
	TAG=$${TAG:-v$$VER}; \
	echo "Tagging release $$TAG..."; \
	git tag -a "$$TAG" -m "Release $$TAG" && \
	echo "Release tag '$$TAG' created successfully! Push it to trigger release with: git push origin $$TAG"

clean:
	@$(LAPIS) clean

test spec:
	@echo [Addon] Running Crystal specifications...
	@crystal spec

docs:
	@$(LAPIS) docs

benchmark bench: all
	@echo [Addon] Running addon performance benchmarks...
	@$(LAPIS) benchmarks run html

help:
	@echo ===================================================================
	@echo   Lapis Addon Template - Build and Export Commands
	@echo ===================================================================
	@echo   make                Build addon library and sync dependencies
	@echo   make build          Compile addon Crystal library (game.$(SO_EXT))
	@echo   make project-bindings Generate typed Crystal wrappers for GDScript nodes
	@echo   make package        Create redistributable zip in dist/
	@echo   make web            Cross-compile addon WebAssembly module (bin/web/game.wasm)
	@echo   make package-web    Package WebAssembly addon zip in dist/
	@echo   make export-release Build optimized release zip in dist/
	@echo   make test           Run Crystal specifications (spec/ and spec/editor/)
	@echo   make docs           Generate offline HTML API documentation in docs/
	@echo   make editor         Launch Godot Editor with addon loaded
	@echo   make run            Run local project with Godot
	@echo   make setup-dev      Download and install Godot engine
	@echo   make setup-hooks    Configure git pre-commit auto-increment hook
	@echo   make bump-version   Increment patch version in shard.yml
	@echo   make tag            Create git release tag from current shard.yml version
	@echo   make clean          Remove built binaries and distribution zips
	@echo ===================================================================

