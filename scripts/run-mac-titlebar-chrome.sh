#!/usr/bin/env bash
# Research: TopToolbar 1:1 in macOS titlebar chrome (research/mac-titlebar-chrome).
# Launch via `open -n` only — do not spawn Terminal.app windows.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKG="$ROOT/macos/mockups/MacLiquidGlassLayouts"
cd "$PKG"
swift build -c release
BIN="$(swift build -c release --show-bin-path)/MacLiquidGlassLayouts"
# Prefer LaunchServices open; never `exec` into a Terminal tab.
open -n "$BIN" --args "$@"
