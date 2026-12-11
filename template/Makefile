# =============================================================================
# Crystal Godot Template Makefile
# =============================================================================

# Platform and OS detection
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

ENTRY        ?= src/main.cr
LAPIS        ?= $(if $(wildcard ./bin/lapis$(EXE_EXT)),./bin/lapis$(EXE_EXT),$(if $(wildcard ../bin/lapis$(EXE_EXT)),../bin/lapis$(EXE_EXT),$(if $(wildcard ../../bin/lapis$(EXE_EXT)),../../bin/lapis$(EXE_EXT),lapis$(EXE_EXT))))

BIN_DIR       = bin
GAME_LIB      = $(BIN_DIR)/game.$(SO_EXT)
GAME_EXE      = $(BIN_DIR)/game$(EXE_EXT)
BRIDGE_SRC    = ../bin/crystal_bridge.$(SO_EXT)
SOURCE_DIR    = $(if $(wildcard ../src),../src,$(if $(wildcard lib/libgodot/src),lib/libgodot/src,lib))

# Backward-compatibility alias
GAME_DLL      = $(GAME_LIB)

CRYSTAL_FLAGS =
ifeq ($(strip $(RELEASE)),1)
	CRYSTAL_FLAGS += --release
endif

.PHONY: all build game_dll game-dll game_exe game-exe web wasm package_web package-web run_web run-web android package_android package-android run_android run-android setup_android setup-android package_game package-game package_source package-source deps bridge extension_list addons project_bindings project-bindings bindings rebuild export export_release export-release run editor run_editor run-editor test spec docs setup_dev setup-dev setup_web setup-web clean help

all: dirs deps bridge extension_list addons project_bindings game_dll game_exe
	@echo ===================================================================
	@echo   Template game library and playable executable built successfully!
	@echo ===================================================================

build: game_dll

dirs:
	@$(LAPIS) dirs

deps: dirs
	@$(LAPIS) deps -t $(BIN_DIR)

bridge: dirs
	@$(LAPIS) sync

extension_list: dirs
	@$(LAPIS) sync

addons:
	@$(LAPIS) sync --addons-only

project_bindings project-bindings: dirs
	@echo [Template] Dumping project custom GDScript and plugin nodes...
	@$(LAPIS) bind project -p .

bindings: project_bindings

game_dll game-dll: dirs deps bridge extension_list addons project_bindings
	@echo [Template] Compiling game.$(SO_EXT) from $(ENTRY)...
	@$(LAPIS) build -e $(ENTRY) -o $(GAME_LIB) -l '$(LINK_FLAGS)' $(if $(filter 1,$(RELEASE)),-r,) -s $(SOURCE_DIR)
	@$(LAPIS) sync

game_exe game-exe: dirs deps bridge extension_list addons game_dll
	@echo [Template] Packaging complete playable game executable...
	@$(LAPIS) package game -p . -n $(or $(NAME),game) $(if $(filter 1,$(RELEASE)),-r,)

package_game package-game: all
	@echo [Template] Packaging playable standalone game...
	@$(LAPIS) package game -p . -n $(or $(NAME),game) $(if $(filter 1,$(RELEASE)),-r,) $(if $(or $(TARGET_DIR),$(EXPORT_DIR)),-t "$(or $(TARGET_DIR),$(EXPORT_DIR))",) $(if $(filter 1,$(FORCE)),-f,)

package_source package-source:
	@echo [Template] Packaging portable project source archive...
	@$(LAPIS) package source -p . $(if $(NAME),-n "$(NAME)",) $(if $(or $(OUTPUT),$(ZIP_NAME)),-o "$(or $(OUTPUT),$(ZIP_NAME))",) $(if $(or $(TARGET_DIR),$(EXPORT_DIR)),-t "$(or $(TARGET_DIR),$(EXPORT_DIR))",)

web wasm:
	@echo [Template] Cross-compiling game.wasm (wasm32-unknown-emscripten SIDE_MODULE=2)...
	@$(LAPIS) build web -p . $(if $(filter 1,$(RELEASE)),-r,) $(if $(filter 1,$(FORCE)),-F,) $(if $(filter 1,$(THREADS)),--threads,) -s $(SOURCE_DIR)

package_web package-web:
	@echo [Template] Packaging playable HTML5 / WebAssembly bundle...
	@$(LAPIS) package web -p . $(if $(NAME),-n "$(NAME)",) $(if $(filter 0,$(RELEASE)),,-r) $(if $(or $(TARGET_DIR),$(EXPORT_DIR)),-t "$(or $(TARGET_DIR),$(EXPORT_DIR))",) $(if $(or $(OUTPUT),$(ZIP_NAME)),-o "$(or $(OUTPUT),$(ZIP_NAME))",) $(if $(filter 1,$(FORCE)),-f,) $(if $(filter 1,$(THREADS)),--threads,)

run_web run-web:
	@echo [Template] Starting local HTML5 / WebGL preview server...
	@$(LAPIS) run --web -p . $(if $(PORT),--port $(PORT),)

setup_web setup-web:
	@$(LAPIS) setup web $(if $(VERSION),-v "$(VERSION)",) $(if $(filter 1,$(FORCE)),-f,)

android:
	@echo [Template] Cross-compiling Android libgame.so (16KB page-aligned)...
	@$(LAPIS) build android -p . --abi="$(or $(ABI),arm64-v8a,x86_64)" $(if $(filter 0,$(RELEASE)),,-r) $(if $(filter 1,$(FORCE)),-F,) -s $(SOURCE_DIR)

package_android package-android:
	@echo [Template] Packaging signed Android APK...
	@$(LAPIS) package android -p . --abi="$(or $(ABI),arm64-v8a,x86_64)" $(if $(NAME),-n "$(NAME)",) $(if $(filter 0,$(RELEASE)),,-r) $(if $(or $(TARGET_DIR),$(EXPORT_DIR)),-t "$(or $(TARGET_DIR),$(EXPORT_DIR))",) $(if $(or $(OUTPUT),$(APK_NAME)),-o "$(or $(OUTPUT),$(APK_NAME))",) $(if $(filter 1,$(FORCE)),-f,) $(if $(filter 1,$(AAB)),--aab,)

run_android run-android:
	@echo [Template] Installing and launching APK on connected Android device/emulator...
	@$(LAPIS) run --android -p . $(if $(DEVICE),--device "$(DEVICE)",) $(if $(ABI),--abi "$(ABI)",)

setup_android setup-android:
	@$(LAPIS) setup android $(if $(VERSION),-v "$(VERSION)",) $(if $(filter 1,$(FORCE)),-f,)

run: all
	@echo [Template] Running project with Godot...
	$(GODOT) --path .

editor: all
	@echo [Template] Opening project in Godot Editor...
	$(GODOT) --editor --path .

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

rebuild: clean all

export: all
	@echo [Template] Exporting project to export/ directory...
	@$(LAPIS) package game -p . -n $(or $(NAME),game) -t $(or $(TARGET_DIR),export) -f

export_release export-release: dirs deps bridge extension_list addons project_bindings
	@echo [Template] Exporting optimized release project to export/ directory...
	@$(LAPIS) package game -p . -n $(or $(NAME),game) -t $(or $(TARGET_DIR),export) -r -f

test spec:
	@echo [Template] Running Crystal specifications...
	@crystal spec

docs:
	@$(LAPIS) docs

benchmark bench: all
	@echo [Template] Running project performance benchmarks...
	@$(LAPIS) benchmarks run html

help:
	@echo ===================================================================
	@echo   Lapis Template - Build and Export Commands
	@echo ===================================================================
	@echo   make                Build game library, runnable executable, and sync
	@echo   make rebuild        Clean and rebuild all artifacts
	@echo   make game-dll       Compile game shared library (game.$(SO_EXT))
	@echo   make game-exe       Package playable game executable into bin/
	@echo   make package-game   Package standalone playable game
	@echo   make web            Cross-compile WebAssembly side module (game.wasm)
	@echo   make package-web    Export playable HTML5 / WebGL bundle and .zip
	@echo   make run-web        Launch local HTTP server to preview WebGL export
	@echo   make export         Export standalone game package to export/
	@echo   make export-release Export release optimized game package to export/
	@echo   make test           Run Crystal specifications (spec/ and spec/editor/)
	@echo   make docs           Generate offline HTML API documentation in docs/
	@echo   make run            Launch game in Godot
	@echo   make editor         Open project in Godot Editor
	@echo   make run-editor     Launch editor with diagnostics
	@echo   make setup-dev      Download and install Godot engine
	@echo   make setup-hooks    Configure git pre-commit auto-increment hook
	@echo   make bump-version   Increment patch version in shard.yml
	@echo   make tag            Create git release tag from current shard.yml version
	@echo   make clean          Remove built binaries and export directories
	@echo ===================================================================

