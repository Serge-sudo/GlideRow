#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=".build/GlideRow.app"
if [[ -d "$app" ]]; then
  # Outputs live under .build. Only clear our own generated app.
  rm -rf "$app"
fi
mkdir -p .build/ModuleCache .build/AppIcon.iconset "$app/Contents/MacOS" "$app/Contents/Resources"
args=(-swift-version 5 -target "$(uname -m)-apple-macos14.0" -module-cache-path .build/ModuleCache)
xcrun swiftc "${args[@]}" Sources/{Controls,Buttons,Gestures,Shortcut}.swift Tests/GestureTests.swift -o .build/gesture-tests
.build/gesture-tests
xcrun swiftc "${args[@]}" Sources/Shortcut.swift Tests/ShortcutTests.swift -o .build/shortcut-tests
.build/shortcut-tests
xcrun swiftc "${args[@]}" Sources/Updates.swift Tests/UpdateTests.swift -o .build/update-tests
.build/update-tests
xcrun clang -fobjc-arc -fblocks -framework Foundation Tests/BridgeTests.m -o .build/bridge-tests
.build/bridge-tests
xcrun swiftc "${args[@]}" Tools/Icon.swift -o .build/icon
.build/icon .build/AppIcon.iconset "$app/Contents/Resources/AppIcon.icns"
cp Info.plist "$app/Contents/Info.plist"
cp LICENSE "$app/Contents/Resources/LICENSE"
plutil -lint "$app/Contents/Info.plist"
xcrun clang -fobjc-arc -fblocks -O2 -Wall -mmacosx-version-min=14.0 -c Sources/TouchBridge.m -o .build/TouchBridge.o
state_sources=(Sources/{AppState,Buttons,Controls,GestureAccess,Gestures,LayoutDraft,Shortcut,Trackpad}.swift)
for suite in EditorTests GestureAccessTests; do
  xcrun swiftc "${args[@]}" -import-objc-header Sources/TouchBridge.h "${state_sources[@]}" \
    "Tests/$suite.swift" .build/TouchBridge.o -o ".build/$suite"
  ".build/$suite"
done
xcrun swiftc "${args[@]}" -O -import-objc-header Sources/TouchBridge.h Sources/*.swift .build/TouchBridge.o -o "$app/Contents/MacOS/GlideRow"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --verbose=2 "$app"
echo "Ready: $PWD/$app"
