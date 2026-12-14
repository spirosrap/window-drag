#!/bin/zsh -f
# Run from a checkout or feed this file to /bin/zsh -f over stdin.
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
umask 077

ensure_tools() {
  if ! xcode-select -p >/dev/null 2>&1; then
    print "Approve Apple's Command Line Tools installer. Leave Terminal open while it finishes."
    xcode-select --install
    local deadline=$(( SECONDS + 1800 ))
    until xcode-select -p >/dev/null 2>&1 && xcrun --find swiftc >/dev/null 2>&1; do
      if (( SECONDS >= deadline )); then
        print -u2 "The tools are still unavailable. Finish installing them and run this command again."
        return 1
      fi
      sleep 5
    done
  fi
  xcrun --find swiftc >/dev/null
  xcrun --sdk macosx --show-sdk-path >/dev/null
}

install_window_drag() {
  if [[ "$(uname -s)" != Darwin ]] || (( EUID == 0 )); then
    print -u2 "Run this from Terminal on your Mac as your regular user, without sudo."
    return 1
  fi
  local version=$(sw_vers -productVersion)
  if (( ${version%%.*} < 13 )); then
    print -u2 "Window Drag requires macOS 13 or later."
    return 1
  fi
  ensure_tools

  local source_dir
  if [[ -n "${ZSH_SCRIPT:-}" ]]; then
    source_dir="${ZSH_SCRIPT:A:h}"
  else
    print "Downloading Window Drag source from github.com/spirosrap/window-drag…"
    source_dir="$workspace/source"
    GIT_TERMINAL_PROMPT=0 git clone --quiet --depth 1 --branch main \
      https://github.com/spirosrap/window-drag.git "$source_dir"
    print "Source revision: $(git -C "$source_dir" rev-parse --short HEAD)"
  fi

  # Build only the source files in a fresh directory, even for a local checkout.
  mkdir "$workspace/build"
  cd "$workspace/build"
  cp "$source_dir"/{Info.plist,WindowDrag.swift,DialogRouter.swift,main.swift,build.sh,test.sh} .
  mkdir Tests
  cp "$source_dir/Tests/main.swift" Tests/
  print "Testing and compiling Window Drag…"
  /bin/zsh -f ./test.sh
  APP_IDENTITY=- /bin/zsh -f ./build.sh
  xcrun swift -module-cache-path "${TMPDIR:-/tmp}/window-drag-modules" \
    "$source_dir/Scripts/Install.swift" ".build/Window Drag.app" "$HOME/Applications"
}

# Keep startup at the end so a truncated download cannot run the installer body.
workspace=$(mktemp -d "${TMPDIR:-/tmp}/window-drag.XXXXXXXX")
trap 'cd /; /bin/rm -R -- "$workspace"' EXIT
install_window_drag
