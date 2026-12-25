#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
xcrun swiftc -module-cache-path "$PWD/.build/Cache" Shared/Ephemeris.swift Shared/SessionClock.swift Checks/main.swift -o .build/checks
.build/checks
