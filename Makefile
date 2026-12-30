SHELL := /bin/bash
APP := .build/PawBreak.app
CONTENTS := $(APP)/Contents
SOURCES := $(wildcard Sources/*.swift)
TESTS := .build/tests
# swiftc ignores MACOSX_DEPLOYMENT_TARGET, so the oldest supported macOS goes in the target.
SWIFTC = swiftc -target $(shell uname -m)-apple-macosx13.0 $(SWIFTFLAGS)
# Extra compiler flags. CI passes -warnings-as-errors.
SWIFTFLAGS ?=
COVERAGE := -profile-generate -profile-coverage-mapping
# Update the copy that is already installed, so an upgrade never leaves two.
INSTALL_DIR ?= $(shell for d in /Applications "$$HOME/Applications"; do \
	[ -d "$$d/PawBreak.app" ] && echo "$$d" && exit; done; \
	[ -w /Applications ] && echo /Applications || echo "$$HOME/Applications")
.PHONY: build install test check

build: $(SOURCES) Resources/Info.plist .build/PawBreak.icns
	mkdir -p $(CONTENTS)/{MacOS,Resources}
	cp Resources/Info.plist $(CONTENTS)/
	cp .build/PawBreak.icns $(CONTENTS)/Resources/
	$(SWIFTC) -O $(SOURCES) -o $(CONTENTS)/MacOS/PawBreak
	codesign --force --sign - $(APP)
	codesign --verify --strict $(APP)

.build/PawBreak.icns: Sources/Art.swift Sources/Progress.swift scripts/Icon.swift
	mkdir -p .build/PawBreak.iconset
	$(SWIFTC) $^ -o .build/icon
	.build/icon .build/PawBreak.iconset
	iconutil -c icns .build/PawBreak.iconset -o $@

install: build
	mkdir -p "$(INSTALL_DIR)"
	ditto $(APP) "$(INSTALL_DIR)/PawBreak.app"
	open "$(INSTALL_DIR)/PawBreak.app"

# The app builds as one object with its entry point renamed, so the tests call the same
# main.swift that ships.
test:
	rm -rf $(TESTS)
	mkdir -p $(TESTS)/icon.iconset
	$(SWIFTC) $(COVERAGE) -enable-testing -module-name PawBreak -wmo -emit-object \
		-emit-module-path $(TESTS)/PawBreak.swiftmodule -o $(TESTS)/PawBreak.o \
		-Xfrontend -entry-point-function-name -Xfrontend pawbreak_main $(SOURCES)
	$(SWIFTC) $(COVERAGE) -I $(TESTS) $(TESTS)/PawBreak.o Tests/*.swift -o $(TESTS)/UITests
	$(SWIFTC) $(COVERAGE) Sources/Art.swift Sources/Progress.swift scripts/Icon.swift \
		-o $(TESTS)/icon
	cd $(TESTS) && LLVM_PROFILE_FILE=tests.profraw ./UITests
	cd $(TESTS) && LLVM_PROFILE_FILE=icon.profraw ./icon icon.iconset
	cd $(TESTS) && xcrun llvm-profdata merge -sparse *.profraw -o coverage.profdata

# Everything CI runs.
check:
	bash .github/check.sh
