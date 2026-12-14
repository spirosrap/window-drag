#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"

# Local builds need no certificate. Distribution builds set APP_IDENTITY explicitly.
identity="${APP_IDENTITY:--}"
plutil -lint Info.plist
minimum=$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' Info.plist)
app=".build/Window Drag.app"
binary="$app/Contents/MacOS/WindowDrag"
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/Info.plist"

compile_slice() {
  xcrun swiftc -swift-version 5 -O -target "${1}-apple-macos$minimum" \
    -module-cache-path "${TMPDIR:-/tmp}/window-drag-modules" \
    WindowDrag.swift DialogRouter.swift main.swift -o "$2"
}

if [[ "$identity" == "-" ]]; then
  # Standalone Command Line Tools may ship compatibility libraries only for the host.
  arch=$(uname -m)
  print "Building for this Mac ($arch)…"
  compile_slice "$arch" "$binary"
  print "Signing locally (ad hoc, no certificate required)"
  codesign --force --options runtime --timestamp=none --sign - "$app"
else
  for arch in arm64 x86_64; do
    compile_slice "$arch" ".build/WindowDrag-$arch"
  done
  xcrun lipo -create .build/WindowDrag-arm64 .build/WindowDrag-x86_64 -output "$binary"
  slices=$(xcrun lipo -archs "$binary")
  for arch in arm64 x86_64; do
    [[ " $slices " == *" $arch "* ]] || { print -u2 "Missing architecture $arch"; exit 1; }
  done
  codesign --force --options runtime --sign "$identity" "$app"
fi
codesign --verify --deep --strict --all-architectures --verbose=2 "$app"
print "Built $app"
