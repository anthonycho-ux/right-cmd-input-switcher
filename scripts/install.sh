#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLIST_SRC="$SCRIPT_DIR/launchd/com.acmac.right-cmd-switcher.plist"
PLIST_DST="$HOME/Library/LaunchAgents/com.acmac.right-cmd-switcher.plist"
BINARY="$SCRIPT_DIR/.build/right-cmd-switcher"

if [[ ! -x "$BINARY" ]]; then
  make -C "$SCRIPT_DIR" build
fi

mkdir -p "$HOME/Library/LaunchAgents"
cp "$PLIST_SRC" "$PLIST_DST"

launchctl bootout "gui/$(id -u)/com.acmac.right-cmd-switcher" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST_DST"

echo "Installed and started com.acmac.right-cmd-switcher."
echo "NOTE: Grant Accessibility permission to:"
echo "  $BINARY"
echo "in System Settings -> Privacy & Security -> Accessibility."
