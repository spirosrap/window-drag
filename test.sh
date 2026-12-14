#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
mkdir -p .build
xcrun swiftc -swift-version 5 -module-cache-path "${TMPDIR:-/tmp}/window-drag-modules" \
  WindowDrag.swift DialogRouter.swift Tests/main.swift -o .build/check
.build/check
