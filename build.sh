#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"

if [[ -z "${APP_IDENTITY:-}" || "$APP_IDENTITY" == "-" ]]; then
  print -u2 "Set APP_IDENTITY to a signing identity from: security find-identity -v -p codesigning"
  exit 1
fi

plutil -lint Info.plist
minimum=$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' Info.plist)
app=".build/Window Drag.app"
binary="$app/Contents/MacOS/WindowDrag"
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/Info.plist"

# Use one deployment target for both slices and the app's Info.plist.
for arch in arm64 x86_64; do
  xcrun swiftc -swift-version 5 -O -target "$arch-apple-macos$minimum" \
    -module-cache-path "${TMPDIR:-/tmp}/window-drag-modules" \
    WindowDrag.swift main.swift -o ".build/WindowDrag-$arch"
done
xcrun lipo -create .build/WindowDrag-arm64 .build/WindowDrag-x86_64 -output "$binary"
slices=$(xcrun lipo -archs "$binary")
for arch in arm64 x86_64; do
  [[ " $slices " == *" $arch "* ]] || { print -u2 "Missing architecture $arch"; exit 1; }
done
codesign --force --options runtime --sign "$APP_IDENTITY" "$app"
codesign --verify --deep --strict --all-architectures --verbose=2 "$app"
print "Built $app"
