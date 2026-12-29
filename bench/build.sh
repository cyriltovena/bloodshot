#!/bin/bash
# Build the same test host against an already-built checkout.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
cd "${1:?pass a BloodClip checkout with a completed make test}"
# Each checkout can have a different product name.
name=$(plutil -extract CFBundleExecutable raw Info.plist)
app="build/bench/$name.app"
native=.
flags=(-I.)
if [[ -f tests/Mac.m ]]; then
    native=tests
    flags=(-Itests -DBLOOD_EDITOR)
fi
sources=("$here/EditorBench.m" "$native/Access.m" "$native/Capture.m")
# Older checkouts still build the artwork in Objective-C.
if [[ -f Icon.m ]]; then sources+=(Icon.m); fi
if [[ "${2:-}" == --metal ]]; then
    app=build/bench/Metal.app
    sources=("$here/MetalBench.m")
fi
mkdir -p build/bench
ditto "build/$name.app" "$app"
if [[ $native == tests ]]; then
    mkdir -p "$app/Contents/Frameworks"
    cp -X "build/lib$name.dylib" "$app/Contents/Frameworks/"
    codesign --force --timestamp=none --sign - "$app/Contents/Frameworks/lib$name.dylib"
fi
plutil -replace CFBundleIdentifier -string dev.cyriltovena.bloodclip.bench "$app/Contents/Info.plist"
min=$(plutil -extract LSMinimumSystemVersion raw Info.plist)
xcrun clang -Wall -Wextra -O2 -fobjc-arc -arch arm64 -mmacosx-version-min="$min" \
    -Ibuild "${flags[@]}" "${sources[@]}" "build/lib$name.dylib" \
    -Wl,-rpath,@executable_path/../Frameworks -Wl,-dead_strip -Wl,-x \
    -framework AppKit -framework QuartzCore -framework Metal -framework MetalKit -framework Vision \
    -framework Carbon -framework UniformTypeIdentifiers -framework ServiceManagement \
    -o "$app/Contents/MacOS/$name"
codesign --force --timestamp=none --sign - "$app"
codesign --verify --deep --strict "$app"
if [[ "${2:-}" != --metal ]]; then
    (cd build/bench && "./$name.app/Contents/MacOS/$name" --fixture)
fi
