#!/usr/bin/env bash
set -euo pipefail

LABEL="com.acmac.right-cmd-f18"
PLIST="$HOME/Library/LaunchAgents/${LABEL}.plist"
UID_NUM="$(id -u)"

mkdir -p "$HOME/Library/LaunchAgents"

cat > "$PLIST" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.acmac.right-cmd-f18</string>
    <key>ProgramArguments</key>
    <array>
        <string>/usr/bin/hidutil</string>
        <string>property</string>
        <string>--set</string>
        <string>{"UserKeyMapping":[{"HIDKeyboardModifierMappingSrc":30064771303,"HIDKeyboardModifierMappingDst":30064771181}]}</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
</dict>
</plist>
EOF

plutil -lint "$PLIST" >/dev/null

# Remove legacy daemon if present
launchctl bootout "gui/${UID_NUM}/com.acmac.right-cmd-switcher" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/com.acmac.right-cmd-switcher.plist"

# Load one-shot hidutil LaunchAgent (Right Command -> F18)
launchctl bootout "gui/${UID_NUM}/${LABEL}" 2>/dev/null || true
launchctl bootstrap "gui/${UID_NUM}" "$PLIST"

# Bind macOS "Select the previous input source" (key 60) to F18 (kVK_F18=79, Fn flag=8388608)
defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 60 \
  "<dict><key>enabled</key><true/><key>value</key><dict><key>parameters</key><array><integer>65535</integer><integer>79</integer><integer>8388608</integer></array><key>type</key><string>standard</string></dict></dict>"

/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u

echo "Installed: Right Command -> F18 -> macOS input source toggle (key 60)."
echo "Zero daemon, zero Accessibility permission."
hidutil property --get UserKeyMapping
