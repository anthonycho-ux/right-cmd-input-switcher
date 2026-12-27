import Cocoa
import Carbon
import Foundation

// MARK: - Input Source Switcher (Pre-cached TIS handles for < 20ms switching)

final class InputSourceSwitcher {
    private let abcID = "com.apple.keylayout.ABC"
    private let koreanID = "com.apple.inputmethod.Korean.2SetKorean"

    private var abcSource: TISInputSource?
    private var koreanSource: TISInputSource?

    init() {
        refreshSources()
    }

    func refreshSources() {
        abcSource = findSource(id: abcID)
        koreanSource = findSource(id: koreanID)
    }

    private func findSource(id: String) -> TISInputSource? {
        let filter = [kTISPropertyInputSourceID: id] as CFDictionary
        guard let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource] else {
            return nil
        }
        return list.first
    }

    func currentSourceID() -> String? {
        let current = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
        guard let ptr = TISGetInputSourceProperty(current, kTISPropertyInputSourceID) else { return nil }
        return Unmanaged<CFString>.fromOpaque(ptr).takeUnretainedValue() as String
    }

    @discardableResult
    func toggle() -> (targetID: String, status: OSStatus, elapsedMs: Double) {
        if abcSource == nil || koreanSource == nil {
            refreshSources()
        }

        let currentID = currentSourceID() ?? abcID
        let target: TISInputSource?
        let targetID: String

        if currentID == abcID {
            target = koreanSource
            targetID = koreanID
        } else {
            target = abcSource
            targetID = abcID
        }

        guard let resolvedTarget = target else {
            return (targetID, -1, 0)
        }

        let t0 = DispatchTime.now().uptimeNanoseconds
        var status = TISSelectInputSource(resolvedTarget)
        if status != noErr {
            // cached handles can go stale after input-source list changes; refresh once
            refreshSources()
            if let fresh = (targetID == abcID ? abcSource : koreanSource) {
                status = TISSelectInputSource(fresh)
            }
        }
        let t1 = DispatchTime.now().uptimeNanoseconds
        let elapsedMs = Double(t1 - t0) / 1_000_000.0
        return (targetID, status, elapsedMs)
    }

    func select(id: String) -> (status: OSStatus, elapsedMs: Double) {
        guard let src = (id == abcID ? abcSource : (id == koreanID ? koreanSource : findSource(id: id))) else {
            return (-1, 0)
        }
        let t0 = DispatchTime.now().uptimeNanoseconds
        let status = TISSelectInputSource(src)
        let t1 = DispatchTime.now().uptimeNanoseconds
        return (status, Double(t1 - t0) / 1_000_000.0)
    }
}

// MARK: - Event Tap Daemon

enum SwitchMode: String {
    case keydown
    case tap
}

final class RightCmdTapWatcher {
    private let switcher: InputSourceSwitcher
    private let mode: SwitchMode
    private let verbose: Bool

    private let rightCmdKeyCode: Int64 = 54 // 0x36 kVK_RightCommand
    private let rightCmdDeviceMask: UInt64 = 0x00000010 // NX_DEVICERCMDKEYMASK

    private var isRightCmdDown = false
    private var otherKeyPressedWhileDown = false
    private var eventTap: CFMachPort?

    init(switcher: InputSourceSwitcher, mode: SwitchMode, verbose: Bool) {
        self.switcher = switcher
        self.mode = mode
        self.verbose = verbose
    }

    func start() {
        // Never toggle the input source at startup: a failed/permission-denied
        // start (e.g. launchd respawn loop) would flip the user's input source.
        let initial = switcher.currentSourceID() ?? "com.apple.keylayout.ABC"

        let mask: CGEventMask =
            (1 << CGEventType.flagsChanged.rawValue) |
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.leftMouseDown.rawValue) |
            (1 << CGEventType.rightMouseDown.rawValue)

        let refcon = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, refcon in
                guard let refcon = refcon else { return Unmanaged.passUnretained(event) }
                let watcher = Unmanaged<RightCmdTapWatcher>.fromOpaque(refcon).takeUnretainedValue()
                return watcher.handleEvent(type: type, event: event)
            },
            userInfo: refcon
        ) else {
            fputs("Error: Failed to create CGEventTap. Grant Accessibility permission to this binary/terminal.\n", stderr)
            fflush(stderr)
            sleep(30)
            exit(1)
        }

        self.eventTap = tap
        let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        if verbose {
            print("right-cmd-switcher started (mode=\(mode.rawValue), initial=\(initial))")
            fflush(stdout)
        }

        CFRunLoopRun()
    }

    private func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        if type != .flagsChanged {
            if isRightCmdDown {
                otherKeyPressedWhileDown = true
            }
            return Unmanaged.passUnretained(event)
        }

        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        guard keyCode == rightCmdKeyCode else {
            return Unmanaged.passUnretained(event)
        }

        let rawFlags = event.flags.rawValue
        let rCmdActive = (rawFlags & rightCmdDeviceMask) != 0

        if rCmdActive && !isRightCmdDown {
            // KeyDown of Right Command
            isRightCmdDown = true
            otherKeyPressedWhileDown = false

            if mode == .keydown {
                let result = switcher.toggle()
                if verbose {
                    let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "?"
                    print(String(format: "[keydown] front=%@ cur=%@ -> %@ (status=%d, %.3f ms)", front, switcher.currentSourceID() ?? "nil", result.targetID, result.status, result.elapsedMs))
                    fflush(stdout)
                }
                // Consume the Right Command modifier event so it doesn't stick or trigger Command shortcuts
                return nil
            }
        } else if !rCmdActive && isRightCmdDown {
            // KeyUp of Right Command
            isRightCmdDown = false

            if mode == .keydown {
                return nil
            }

            if mode == .tap && !otherKeyPressedWhileDown {
                let result = switcher.toggle()
                if verbose {
                    let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "?"
                    print(String(format: "[tap] front=%@ -> %@ (status=%d, %.3f ms)", front, result.targetID, result.status, result.elapsedMs))
                    fflush(stdout)
                }
            }
        }

        return Unmanaged.passUnretained(event)
    }
}

// MARK: - Benchmark & CLI

func runBenchmark(rounds: Int) {
    let switcher = InputSourceSwitcher()
    let initial = switcher.currentSourceID() ?? "com.apple.keylayout.ABC"
    print("Initial input source: \(initial)")

    // Warmup
    _ = switcher.toggle()
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.03))
    _ = switcher.select(id: initial)
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.03))

    var times: [Double] = []
    for i in 1...rounds {
        let r1 = switcher.toggle()
        times.append(r1.elapsedMs)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.03))

        let r2 = switcher.toggle()
        times.append(r2.elapsedMs)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.03))

        print(String(format: "Round %2d: -> %-40@ %.3f ms | -> %-40@ %.3f ms",
                     i, r1.targetID, r1.elapsedMs, r2.targetID, r2.elapsedMs))
    }

    _ = switcher.select(id: initial)

    let sorted = times.sorted()
    let minMs = sorted.first ?? 0
    let maxMs = sorted.last ?? 0
    let avgMs = times.reduce(0, +) / Double(max(times.count, 1))
    let p95Index = min(Int(Double(sorted.count) * 0.95), max(sorted.count - 1, 0))
    let p95Ms = sorted[p95Index]

    print(String(format: "Summary (%d switches): min=%.3f ms, avg=%.3f ms, p95=%.3f ms, max=%.3f ms",
                 times.count, minMs, avgMs, p95Ms, maxMs))
    print("Restored input source: \(switcher.currentSourceID() ?? "unknown")")
}

func printUsage() {
    print("""
    right-cmd-switcher - Sub-20ms macOS input source switcher for Right Command

    Usage:
      right-cmd-switcher [--mode keydown|tap] [--verbose]
      right-cmd-switcher --bench [rounds]
      right-cmd-switcher --help

    Modes:
      keydown  Switch immediately on Right Command press (default, < 20ms total)
      tap      Switch on Right Command release if no other key was pressed (allows Cmd+key combos)
    """)
}

var mode: SwitchMode = .keydown
var verbose = true
var benchRounds: Int? = nil

var args = Array(CommandLine.arguments.dropFirst())
var idx = 0
while idx < args.count {
    switch args[idx] {
    case "--mode":
        if idx + 1 < args.count, let parsed = SwitchMode(rawValue: args[idx + 1]) {
            mode = parsed
            idx += 1
        } else {
            fputs("Invalid --mode value. Use 'keydown' or 'tap'.\n", stderr)
            exit(1)
        }
    case "--verbose", "-v":
        verbose = true
    case "--bench":
        if idx + 1 < args.count, let n = Int(args[idx + 1]) {
            benchRounds = n
            idx += 1
        } else {
            benchRounds = 5
        }
    case "--help", "-h":
        printUsage()
        exit(0)
    default:
        fputs("Unknown argument: \(args[idx])\n", stderr)
        printUsage()
        exit(1)
    }
    idx += 1
}

if let rounds = benchRounds {
    runBenchmark(rounds: rounds)
    exit(0)
}

let switcher = InputSourceSwitcher()
let watcher = RightCmdTapWatcher(switcher: switcher, mode: mode, verbose: verbose)
watcher.start()
