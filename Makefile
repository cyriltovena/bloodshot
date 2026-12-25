BLOOD ?= $(HOME)/.blood/bin/blood
BUNDLE ?= build/Bloodshot.app
INSTALLED_APP ?= $(HOME)/Applications/Bloodshot.app
# Reuse the installed development certificate. Ad hoc signatures identify a
# single binary, so rebuilding can invalidate an existing Screen Recording grant.
SIGN_IDENTITY ?= $(shell codesign -dvv "$(INSTALLED_APP)" 2>&1 | sed -n 's/^Authority=\(Apple Development:.*\)/\1/p')
SIGN := codesign --force --timestamp=none --sign "$(or $(SIGN_IDENTITY),-)"
APP = $(BUNDLE)/Contents
BIN = $(APP)/MacOS/Bloodshot
LIB = libBloodshot.dylib
MIN_MACOS := $(shell plutil -extract LSMinimumSystemVersion raw Info.plist)
NOTICES = third-party/blood/LICENSE third-party/blood/THIRD-PARTY-NOTICES.md third-party/blood/UNICODE-LICENSE.txt

.PHONY: all test run install release
all: $(BIN)
build/$(LIB): $(wildcard *.blood) Cocoa.m package.lock Info.plist Makefile
	mkdir -p build/arm64 build/x86_64
	"$(BLOOD)" pkg fetch --frozen
	BLOOD_CPU=generic MACOSX_DEPLOYMENT_TARGET=$(MIN_MACOS) "$(BLOOD)" build bloodshot \
		--release --target macos-arm64 --emit cdylib --emit-header build/bs.h -o build/arm64/$(LIB)
	BLOOD_CPU=generic MACOSX_DEPLOYMENT_TARGET=$(MIN_MACOS) "$(BLOOD)" build bloodshot \
		--release --target macos-x64 --lto full --emit cdylib --emit-header build/x86_64/bs.h -o build/x86_64/$(LIB)
	cmp build/bs.h build/x86_64/bs.h
	lipo -create build/arm64/$(LIB) build/x86_64/$(LIB) -output $@
build/Bloodshot.icns: Icon.h IconTool.m Bridge.h build/$(LIB) Makefile
	mkdir -p build/Bloodshot.iconset
	xcrun clang -Wall -Wextra -fobjc-arc -Ibuild IconTool.m build/$(LIB) \
		-Wl,-rpath,@executable_path -framework AppKit -o build/icon
	build/icon
	iconutil -c icns build/Bloodshot.iconset
$(BIN): Mac.m Bridge.h Access.m Access.h Icon.h Capture.m Capture.h Flow.m Flow.h Flow.metal build/$(LIB) Info.plist build/Bloodshot.icns LICENSE $(NOTICES) Makefile
	mkdir -p $(APP)/Resources/Licenses/Blood $(APP)/MacOS $(APP)/Frameworks
	cp -X build/$(LIB) $(APP)/Frameworks/
	@$(SIGN) $(APP)/Frameworks/$(LIB)
	cp -X build/Bloodshot.icns build/Status.png build/Status@2x.png Flow.metal $(APP)/Resources/
	cp -X LICENSE $(APP)/Resources/Licenses/
	cp -X $(NOTICES) $(APP)/Resources/Licenses/Blood/
	cp -X Info.plist $(APP)/
	xcrun clang -Wall -Wextra -O2 -fobjc-arc -arch arm64 -arch x86_64 -mmacosx-version-min=$(MIN_MACOS) \
		-Ibuild Mac.m Access.m Capture.m Flow.m build/$(LIB) -Wl,-rpath,@executable_path/../Frameworks -Wl,-dead_strip -Wl,-x \
		-framework AppKit -framework QuartzCore -framework Metal -framework MetalKit -framework Vision \
		-framework Carbon -framework UniformTypeIdentifiers -framework ServiceManagement -o $@
	@$(SIGN) $(BUNDLE)
test: all
	"$(BLOOD)" test
	$(BIN) --smoke
run: all
	open $(BUNDLE)
install: all
	@if [ -z "$(SIGN_IDENTITY)" ]; then \
		echo "For the first install, set SIGN_IDENTITY to your Apple Development certificate. See README.md."; exit 1; fi
	@if ps -ax -o comm= | grep -Fxq "$(INSTALLED_APP)/Contents/MacOS/Bloodshot"; then \
		echo "Quit the installed Bloodshot before replacing it."; exit 1; fi
	@mkdir -p "$(dir $(INSTALLED_APP))"
	@$(SIGN) $(APP)/Frameworks/$(LIB)
	@$(SIGN) $(BUNDLE)
	ditto $(BUNDLE) "$(INSTALLED_APP)"
	codesign --verify --deep --strict "$(INSTALLED_APP)"
release:
	BLOOD="$(BLOOD)" ./scripts/package-macos.sh
