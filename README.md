# right-cmd-input-switcher

Switch macOS input sources (e.g. `ABC` ↔ `Korean.2SetKorean`) using **Right Command** with zero background daemons and zero Accessibility permissions.

## How it works

1. A one-shot `RunAtLoad` LaunchAgent (`com.acmac.right-cmd-f18`) runs Apple's built-in `/usr/bin/hidutil` to remap **Right Command** (`0x7000000E7` / `30064771303`) to **F18** (`0x70000006D` / `30064771181`).
2. macOS's native input-source shortcut (**Select the previous input source**, `AppleSymbolicHotKeys` key `60`) is bound to **F18** (`65535, 79, 8388608`).

## Why this replaced the Swift `CGEventTap` daemon

- **0 resident processes** (one-shot LaunchAgent exits immediately with status `0`)
- **0 MB RAM**
- **0 Accessibility permissions**
- **0 code signing / TCC headaches** across macOS updates

The previous Swift `CGEventTap` implementation remains in git history if ever needed.

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/anthonycho-ux/right-cmd-input-switcher/main/install.sh | bash
```

Or from a clone:

```bash
./install.sh
```

## Uninstall

Removes the LaunchAgent, clears `UserKeyMapping`, and restores `Ctrl+Space` for input-source switching:

```bash
./uninstall.sh
```

## Trade-offs

- **Right Command is dedicated to input switching** (cannot be used as a `Cmd+C/V` modifier; Left Command is unaffected).
- **External / Bluetooth keyboards** may occasionally drop `hidutil` mappings on reconnect; re-run `./install.sh` (or `hidutil property --set ...`) if needed.
- **Already-open apps** may need one log out/in cycle to refresh the updated `AppleSymbolicHotKeys` table.
