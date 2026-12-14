#!/usr/bin/env bash
# Compiles the pure ChromeRegion placement file with the host self-check and
# runs it on the Mac (no Simulator, no UIKit).

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
OUT="${TMPDIR:-/tmp}/openrct2-chrome-region-tests"
mkdir -p "$OUT"

xcrun swiftc -O \
    "$ROOT/ios/platform/chrome/ChromeRegionPlacement.swift" \
    "$ROOT/ios/tests/ChromeRegionTests/main.swift" \
    -o "$OUT/chrome-region-tests"

"$OUT/chrome-region-tests"
