#!/usr/bin/env bash
set -euo pipefail

echo "=== 1. Karabiner-Elements Config ==="
if [[ -f "$HOME/.config/karabiner/karabiner.json" ]]; then
  cat "$HOME/.config/karabiner/karabiner.json"
else
  echo "No ~/.config/karabiner/karabiner.json found"
fi

echo ""
echo "=== 2. Running Karabiner Processes ==="
ps aux | grep -i karabiner | grep -v grep || true

echo ""
echo "=== 3. macOS SymbolicHotKeys (60=Prev Input Source, 61=Next Input Source) ==="
python3 - <<'PY'
import subprocess, plistlib
raw = subprocess.check_output(["defaults", "export", "com.apple.symbolichotkeys", "-"])
d = plistlib.loads(raw).get("AppleSymbolicHotKeys", {})
for k in ["60", "61"]:
    print(f"HotKey {k}: {d.get(k)}")
PY

echo ""
echo "=== 4. Enabled Input Sources ==="
defaults read com.apple.HIToolbox AppleEnabledInputSources

echo ""
echo "=== 5. TISSelectInputSource Latency Benchmark ==="
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ ! -x "$SCRIPT_DIR/.build/right-cmd-switcher" ]]; then
  make -C "$SCRIPT_DIR" build
fi
"$SCRIPT_DIR/.build/right-cmd-switcher" --bench 5
