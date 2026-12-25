#!/bin/sh
# Build the public bundle without using the developer's local app or certificate.
set -eu
cd "$(dirname "$0")/.."
export COPYFILE_DISABLE=1 LC_ALL=C
umask 022

version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
minimum=$(plutil -extract LSMinimumSystemVersion raw Info.plist)
printf '%s\n' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'
name="bloodshot-$version-macos-universal"
mkdir -p dist
stage=$(mktemp -d 'dist/.bloodshot.XXXXXXXX')
trap 'rm -rf "$stage"' EXIT
app="$stage/$name/Bloodshot.app"
exe="$app/Contents/MacOS/Bloodshot"
lib="$app/Contents/Frameworks/libBloodshot.dylib"

make -B BUNDLE="$app" SIGN_IDENTITY=- test
cp -X LICENSE "$stage/$name/"
plutil -lint "$app/Contents/Info.plist"
for binary in "$exe" "$lib"; do
    for arch in arm64 x86_64; do
        lipo "$binary" -verify_arch "$arch"
        test "$(xcrun vtool -arch "$arch" -show-build "$binary" | awk '/minos/ {print $2}')" = "$minimum"
        codesign -dv --arch "$arch" "$binary" 2>&1 | grep -q '^Signature=adhoc$'
    done
done
for arch in arm64 x86_64; do
    otool -arch "$arch" -L "$exe" | grep -Fq '@rpath/libBloodshot.dylib'
done
test "$("$exe" --version)" = "Bloodshot $version"
codesign --verify --all-architectures --deep --strict "$app"

# Keep local account names, Finder metadata and build times out of the archive.
epoch=${SOURCE_DATE_EPOCH:-$(git log -1 --format=%ct 2>/dev/null || date +%s)}
stamp=$(date -u -r "$epoch" +%Y%m%d%H%M.%S)
TZ=UTC find "$stage/$name" -exec touch -t "$stamp" {} +
tar -cf "$stage/$name.tar" --format ustar --no-mac-metadata --no-xattrs --no-acls --no-fflags \
    --uid 0 --gid 0 --uname root --gname wheel -C "$stage" "$name"
gzip -n -9 "$stage/$name.tar"
(
    cd "$stage"
    shasum -a 256 "$name.tar.gz" > "$name.tar.gz.sha256"
    shasum -a 256 -c "$name.tar.gz.sha256"
    mkdir verify
    tar -xf "$name.tar.gz" -C verify
    codesign --verify --all-architectures --deep --strict "verify/$name/Bloodshot.app"
    diff -qr "$name" "verify/$name"
)
mv "$stage/$name.tar.gz" "$stage/$name.tar.gz.sha256" dist/
cat "dist/$name.tar.gz.sha256"
