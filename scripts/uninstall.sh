#!/usr/bin/env bash
set -euo pipefail

PLIST_DST="$HOME/Library/LaunchAgents/com.acmac.right-cmd-switcher.plist"

launchctl bootout "gui/$(id -u)/com.acmac.right-cmd-switcher" 2>/dev/null || true
rm -f "$PLIST_DST"

echo "Stopped and removed com.acmac.right-cmd-switcher."
