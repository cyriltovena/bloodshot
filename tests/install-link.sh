#!/bin/sh
# A local install must never follow the Applications link into Homebrew.
set -eu
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
mkdir "$dir/managed"
ln -s "$dir/managed" "$dir/Bloodshot.app"

# Skip the build and keep both paths in this fixture, even on failure.
if MAKEFLAGS='' make -o all install SIGN_IDENTITY=- BUNDLE="$dir/source.app" \
    INSTALLED_APP="$dir/Bloodshot.app" >"$dir/result" 2>&1; then
    echo "Expected make install to refuse a symbolic link." >&2
    exit 1
fi
grep -Fq 'is a symbolic link' "$dir/result" || { cat "$dir/result" >&2; exit 1; }
test "$(readlink "$dir/Bloodshot.app")" = "$dir/managed"
