#!/bin/bash
# Build the arm64 app from source, then verify the extracted release before distribution.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "$(uname -m)" != arm64 ]]; then
  echo "Run on Apple silicon without Rosetta to build the arm64 release." >&2
  exit 1
fi
version="$(plutil -extract CFBundleShortVersionString raw Info.plist)"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Expected a three-component version." >&2; exit 1; }
./build.sh
app=".build/GlideRow.app"
archive="GlideRow-macOS-arm64.zip"
stage="$(mktemp -d "$PWD/.build/package.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
ditto -c -k --norsrc --keepParent "$app" "$stage/$archive"
unzip -tq "$stage/$archive"
ditto -x -k "$stage/$archive" "$stage/check"
check="$stage/check/GlideRow.app"
test -x "$check/Contents/MacOS/GlideRow"
test "$(lipo -archs "$check/Contents/MacOS/GlideRow")" = arm64
for key in CFBundleDisplayName CFBundleName CFBundleExecutable; do
  test "$(plutil -extract "$key" raw "$check/Contents/Info.plist")" = GlideRow
done
# The original bundle identifier owns existing layouts and preferences.
test "$(plutil -extract CFBundleIdentifier raw "$check/Contents/Info.plist")" = local.edgekeys.trackpad
test "$(plutil -extract CFBundleShortVersionString raw "$check/Contents/Info.plist")" = "$version"
cmp LICENSE "$check/Contents/Resources/LICENSE"
codesign --verify --strict --verbose=2 "$check"
mkdir -p dist
mv "$stage/$archive" "dist/$archive"
(cd dist && shasum -a 256 "$archive" > "$archive.sha256" && shasum -a 256 -c "$archive.sha256")
echo "Ready for v$version in dist/"
