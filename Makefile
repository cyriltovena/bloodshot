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
TEST_APP = build/test/Bloodshot.app/Contents
TEST_BIN = $(TEST_APP)/MacOS/Bloodshot
MIN_MACOS := $(shell plutil -extract LSMinimumSystemVersion raw Info.plist)
NOTICES = third-party/blood/LICENSE third-party/blood/THIRD-PARTY-NOTICES.md third-party/blood/UNICODE-LICENSE.txt
BLOOD_SOURCES := $(filter-out package.blood,$(wildcard *.blood))
SOURCES := $(BLOOD_SOURCES) package.blood package.lock Info.plist Makefile
COMPILE = BLOOD_CPU=generic MACOSX_DEPLOYMENT_TARGET=$(MIN_MACOS) "$(BLOOD)" build

.PHONY: all check test run install release
all: $(BIN)

build/packages: package.blood package.lock Makefile
	mkdir -p build/arm64 build/x86_64
	"$(BLOOD)" pkg fetch --frozen
	touch $@

build/arm64/Bloodshot: $(SOURCES) build/packages
	$(COMPILE) bloodshot.main --release --target macos-arm64 -o $@

build/x86_64/Bloodshot: $(SOURCES) build/packages
	$(COMPILE) bloodshot.main --release --target macos-x64 --lto full -o $@

build/Bloodshot.icns: $(SOURCES) build/packages
	mkdir -p build/Bloodshot.iconset
	$(COMPILE) bloodshot.artwork.main --release --target macos-arm64 -o build/artwork
	build/artwork
	iconutil -c icns build/Bloodshot.iconset

$(BIN): build/arm64/Bloodshot build/x86_64/Bloodshot build/Bloodshot.icns Flow.metal LICENSE $(NOTICES) third-party/transfusion/LICENSE Info.plist Makefile
	mkdir -p $(APP)/Resources/Licenses/Blood $(APP)/Resources/Licenses/Transfusion $(APP)/MacOS
	# Remove the previous host's library on incremental builds.
	rm -f $(APP)/Frameworks/$(LIB)
	lipo -create build/arm64/Bloodshot build/x86_64/Bloodshot -output $@
	cp -X build/Bloodshot.icns build/Status.png build/Status@2x.png Flow.metal $(APP)/Resources/
	cp -X LICENSE $(APP)/Resources/Licenses/
	cp -X $(NOTICES) $(APP)/Resources/Licenses/Blood/
	cp -X third-party/transfusion/LICENSE $(APP)/Resources/Licenses/Transfusion/
	cp -X Info.plist $(APP)/
	@$(SIGN) $(BUNDLE)

# Only the native tests and benchmarks need a C ABI. They run in a separate
# ad hoc signed bundle with a different identifier from the installed app.
build/$(LIB): $(SOURCES) build/packages
	$(COMPILE) bloodshot --release --target macos-arm64 --emit cdylib --emit-header build/bs.h -o $@

$(TEST_BIN): $(BIN) build/$(LIB) $(wildcard tests/*.m tests/*.h)
	mkdir -p $(TEST_APP)/MacOS $(TEST_APP)/Frameworks
	ditto $(APP)/Resources $(TEST_APP)/Resources
	cp -X Info.plist $(TEST_APP)/
	plutil -replace CFBundleIdentifier -string dev.cyriltovena.bloodshot.tests $(TEST_APP)/Info.plist
	cp -X build/$(LIB) $(TEST_APP)/Frameworks/
	codesign --force --timestamp=none --sign - $(TEST_APP)/Frameworks/$(LIB)
	xcrun clang -Wall -Wextra -O2 -fobjc-arc -arch arm64 -mmacosx-version-min=$(MIN_MACOS) \
		-Ibuild tests/*.m build/$(LIB) -Wl,-rpath,@executable_path/../Frameworks -Wl,-dead_strip -Wl,-x \
		-framework AppKit -framework QuartzCore -framework Metal -framework MetalKit -framework Vision \
		-framework Carbon -framework UniformTypeIdentifiers -framework ServiceManagement -o $@
	codesign --force --timestamp=none --sign - build/test/Bloodshot.app

check: build/packages
	"$(BLOOD)" check $(BLOOD_SOURCES)
	"$(BLOOD)" lint $(BLOOD_SOURCES)

test: all $(TEST_BIN)
	"$(BLOOD)" test
	$(BIN) --smoke
	$(TEST_BIN) --smoke
	sh tests/install-link.sh
run: all
	open $(BUNDLE)
install: all
	@if [ -L "$(INSTALLED_APP)" ]; then \
		echo "$(INSTALLED_APP) is a symbolic link. Use make run or set INSTALLED_APP to a different path."; exit 1; fi
	@if [ -z "$(SIGN_IDENTITY)" ]; then \
		echo "For the first install, set SIGN_IDENTITY to your Apple Development certificate. See README.md."; exit 1; fi
	@if ps -ax -o comm= | grep -Fxq "$(INSTALLED_APP)/Contents/MacOS/Bloodshot"; then \
		echo "Quit the installed Bloodshot before replacing it."; exit 1; fi
	@mkdir -p "$(dir $(INSTALLED_APP))"
	@$(SIGN) $(BUNDLE)
	ditto $(BUNDLE) "$(INSTALLED_APP)"
	rm -f "$(INSTALLED_APP)/Contents/Frameworks/$(LIB)"
	codesign --verify --deep --strict "$(INSTALLED_APP)"
release:
	BLOOD="$(BLOOD)" ./scripts/package-macos.sh
