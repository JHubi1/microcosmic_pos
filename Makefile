.DEFAULT_GOAL := all
MAKEFLAGS += --no-builtin-rules --warn-undefined-variables

DART           ?= dart
ASSET_SCRIPT   ?= tool/generate_asset_integrity.dart
ARCHIVE_SCRIPT ?= tool/generate_archive.dart
ENTRYPOINT     ?= bin/microcosmic_pos.dart
ASSETS_DIR     ?= bin/assets
BUILD_DIR      ?= build

TARGETS := linux_arm64 linux_x64 windows_arm64 #windows_x64

ifeq ($(OS),Windows_NT)
	TMP_DIR    := build\tmp
	TMP_BIN    := build\tmp\microcosmic_pos
	TMP_ASSETS := build\tmp\assets

	RM_DIR      = if exist "$(1)" rmdir /S /Q "$(1)"
	MKDIR_DIR   = if not exist "$(1)" mkdir "$(1)"
	COPY_DIR    = (if exist "$(2)" rmdir /S /Q "$(2)") && xcopy "$(1)" "$(2)" /E /I /Y /Q >NUL
	ARCHIVE_CMD = set TARGET_OS=$(1) && set TARGET_ARCH=$(2) && $(DART) run $(ARCHIVE_SCRIPT)
	EXE_EXT    := .exe
else
	TMP_DIR    := build/tmp
	TMP_BIN    := build/tmp/microcosmic_pos
	TMP_ASSETS := build/tmp/assets

	RM_DIR      = rm -rf "$(1)"
	MKDIR_DIR   = mkdir -p "$(1)"
	COPY_DIR    = rm -rf "$(2)" && cp -R "$(1)" "$(2)"
	ARCHIVE_CMD = TARGET_OS=$(1) TARGET_ARCH=$(2) $(DART) run $(ARCHIVE_SCRIPT)
	EXE_EXT    :=
endif

.PHONY: all prepare compile clean $(addprefix compile-,$(TARGETS))

all: prepare compile

prepare:
	$(DART) run $(ASSET_SCRIPT)

compile: $(addprefix compile-,$(TARGETS))

define COMPILE_TEMPLATE
compile-$(1):
	$(call RM_DIR,$(TMP_DIR))
	$(call MKDIR_DIR,$(TMP_DIR))
	$(DART) compile exe --define=armIntegrityCheck=true --target-os $(2) --target-arch $(3) --output $(TMP_BIN)$(4) $(ENTRYPOINT)
	$(call COPY_DIR,$(ASSETS_DIR),$(TMP_ASSETS))
	$(call ARCHIVE_CMD,$(2),$(3))
	$(call RM_DIR,$(TMP_DIR))
endef

$(eval $(call COMPILE_TEMPLATE,linux_arm64,linux,arm64,))
$(eval $(call COMPILE_TEMPLATE,linux_x64,linux,x64,))
$(eval $(call COMPILE_TEMPLATE,windows_arm64,windows,arm64,.exe))
# $(eval $(call COMPILE_TEMPLATE,windows_x64,windows,x64,.exe))

clean:
	$(call RM_DIR,$(BUILD_DIR))
