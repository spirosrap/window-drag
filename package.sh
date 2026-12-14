#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
if [[ -z "${APP_IDENTITY:-}" || "$APP_IDENTITY" == "-" ]]; then
  print -u2 "Packaging requires APP_IDENTITY. For a local install, use ./install.sh."
  exit 1
fi
./test.sh
./build.sh

cd .build
zip="Window-Drag-macOS.zip"
ditto -c -k --keepParent --norsrc --noextattr --noacl "Window Drag.app" "$zip"
shasum -a 256 "$zip" > "$zip.sha256"
shasum -a 256 -c "$zip.sha256"
print "Release files are in .build/"
