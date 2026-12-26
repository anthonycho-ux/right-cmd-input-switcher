import Cocoa
import Carbon

// Automated regression loop for the Right Command input-source switcher.
//
// Posts synthetic Right Command flagsChanged down/up pairs (keycode 54 with the
// NX_DEVICERCMDKEYMASK bit) and verifies the system's selected input source
// flips exactly once per tap. A double toggle (the old Karabiner + daemon
// collision) shows up as two transitions and a net no-op.

let koreanMarker = "Korean"
let abcMarker = "ABC"

func selectedSource() -> String {
    let v = CFPreferencesCopyAppValue("AppleSelectedInputSources" as CFString,
                                      "com.apple.HIToolbox" as CFString) as? [[String: Any]] ?? []
    let s = String(describing: v)
    if s.contains(koreanMarker) { return "KOREAN" }
    if s.contains(abcMarker) { return "ABC" }
    return "?"
}

func postTap() {
    let src = CGEventSource(stateID: .hidSystemState)
    for down in [true, false] {
        if let ev = CGEvent(keyboardEventSource: src, virtualKey: 54, keyDown: down) {
            ev.type = .flagsChanged
            ev.flags = down ? CGEventFlags(rawValue: 0x00100010) : CGEventFlags(rawValue: 0)
            ev.post(tap: .cghidEventTap)
        }
        usleep(down ? 120_000 : 0)
    }
}

func stableState() -> String {
    var last = selectedSource()
    for _ in 0..<20 {
        usleep(30_000)
        let cur = selectedSource()
        if cur == last && cur != "?" { return cur }
        last = cur
    }
    return last
}

let args = Array(CommandLine.arguments.dropFirst())
var taps = 6
var intervalMs = 1200
var i = 0
while i < args.count {
    switch args[i] {
    case "--taps": if i + 1 < args.count, let n = Int(args[i + 1]) { taps = n; i += 1 }
    case "--interval-ms": if i + 1 < args.count, let n = Int(args[i + 1]) { intervalMs = n; i += 1 }
    case "--help", "-h":
        print("usage: test-loop [--taps N] [--interval-ms MS]")
        exit(0)
    default:
        fputs("unknown argument: \(args[i])\n", stderr)
        exit(2)
    }
    i += 1
}

var passed = 0
print("right-cmd-switcher test loop: \(taps) synthetic taps, \(intervalMs) ms apart")
for n in 1...taps {
    let before = stableState()
    postTap()
    // Observe for the full interval, recording ordered distinct states.
    var states: [String] = []
    let steps = max(1, intervalMs / 40)
    for _ in 0..<steps {
        usleep(40_000)
        let s = selectedSource()
        if s != "?" && s != states.last { states.append(s) }
    }
    let after = states.last ?? before
    let transitions = states.count
    let verdict: String
    if transitions == 1 && after != before {
        verdict = "PASS (1 transition)"
        passed += 1
    } else if transitions >= 2 {
        verdict = "FAIL (double toggle: \(states.joined(separator: " → ")))"
    } else {
        verdict = "FAIL (no toggle)"
    }
    print("tap \(n): \(before) → \(after)  \(verdict)")
}

print("summary: \(passed)/\(taps) taps single-toggled")
exit(passed == taps ? 0 : 1)
