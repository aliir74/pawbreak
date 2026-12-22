SHELL := /bin/bash
APP := .build/PawBreak.app
CONTENTS := $(APP)/Contents
SOURCES := $(wildcard Sources/*.swift)
# Update the copy that is already installed, so an upgrade never leaves two.
INSTALL_DIR ?= $(shell for d in /Applications "$$HOME/Applications"; do \
	[ -d "$$d/PawBreak.app" ] && echo "$$d" && exit; done; \
	[ -w /Applications ] && echo /Applications || echo "$$HOME/Applications")
export MACOSX_DEPLOYMENT_TARGET := 13.0
.PHONY: build install test

build: $(SOURCES) Resources/Info.plist .build/PawBreak.icns
	mkdir -p $(CONTENTS)/{MacOS,Resources}
	cp Resources/Info.plist $(CONTENTS)/
	cp .build/PawBreak.icns $(CONTENTS)/Resources/
	swiftc -O $(SOURCES) -o $(CONTENTS)/MacOS/PawBreak
	codesign --force --sign - $(APP)
	codesign --verify --strict $(APP)

.build/PawBreak.icns: Sources/Art.swift Sources/Progress.swift scripts/Icon.swift
	mkdir -p .build/PawBreak.iconset
	swiftc $^ -o .build/icon
	.build/icon .build/PawBreak.iconset
	iconutil -c icns .build/PawBreak.iconset -o $@

install: build
	mkdir -p "$(INSTALL_DIR)"
	ditto $(APP) "$(INSTALL_DIR)/PawBreak.app"
	open "$(INSTALL_DIR)/PawBreak.app"

test:
	mkdir -p .build/tests
	swiftc -D UITEST $(SOURCES) Tests/UITests.swift -o .build/tests/UITests
	cd .build/tests && ./UITests
