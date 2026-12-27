#!/usr/bin/env bash
set -euo pipefail

LABEL="com.acmac.right-cmd-f18"
PLIST="$HOME/Library/LaunchAgents/${LABEL}.plist"
UID_NUM="$(id -u)"

launchctl bootout "gui/${UID_NUM}/${LABEL}" 2>/dev/null || true
rm -f "$PLIST"

hidutil property --set '{"UserKeyMapping":[]}' >/dev/null

# Restore macOS default Ctrl+Space (ASCII 32, kVK_Space 49, Control 262144) for key 60
defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 60 \
  "<dict><key>enabled</key><true/><key>value</key><dict><key>parameters</key><array><integer>32</integer><integer>49</integer><integer>262144</integer></array><key>type</key><string>standard</string></dict></dict>"

/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u

echo "Uninstalled: cleared Right Command mapping and restored Ctrl+Space for input switching."
