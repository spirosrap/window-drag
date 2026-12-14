#!/bin/zsh -f
# Integration checks use an isolated home directory and never open the app.
set -euo pipefail
cd "${0:A:h}/.."
scratch=$(mktemp -d "${TMPDIR:-/tmp}/window-drag-check.XXXXXXXX")
trap '/bin/rm -R -- "$scratch"' EXIT
export HOME="$scratch/Test Home"
export WINDOW_DRAG_NO_OPEN=1
unset APP_IDENTITY
app="$HOME/Applications/Window Drag.app"
mkdir -p "$HOME"
check_app() {
  codesign --verify --deep --strict --all-architectures "$app"
  codesign -dv "$app" 2>&1 | grep -F 'Signature=adhoc'
  [[ -x "$app/Contents/MacOS/WindowDrag" ]]
  [[ "$(xcrun lipo -archs "$app/Contents/MacOS/WindowDrag")" == "$(uname -m)" ]]
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist")" == com.spiros.ChatWindowDrag ]]
}

./install.sh
check_app
touch "$app/stale"
APP_IDENTITY="Must not be used" ./install.sh
[[ ! -e "$app/stale" ]]
check_app

# Test collisions with an unrelated folder and a symlink without rebuilding.
original="$scratch/original.app"
mv "$app" "$original"
must_refuse() {
  if xcrun swift -module-cache-path "${TMPDIR:-/tmp}/window-drag-modules" \
      Scripts/Install.swift "$original" "$HOME/Applications" > "$scratch/log" 2>&1; then
    print -u2 "Unexpectedly replaced a conflicting item"
    exit 1
  fi
  grep -F "Another item already exists" "$scratch/log"
}
mkdir "$app"
touch "$app/keep"
must_refuse
[[ -f "$app/keep" ]]
mv "$app" "$scratch/conflict"
ln -s "$original" "$app"
must_refuse
[[ -L "$app" ]]
if ./package.sh > "$scratch/log" 2>&1; then
  print -u2 "Packaging accepted a missing signing identity"
  exit 1
fi
grep -F "Packaging requires APP_IDENTITY" "$scratch/log"
print "Passed local install, ad-hoc update, conflict and packaging checks."
