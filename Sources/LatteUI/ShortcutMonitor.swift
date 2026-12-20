import AppKit
import ApplicationServices
import CoreGraphics
import OSLog

/// Watches for the configured shortcuts system-wide with a CoreGraphics event
/// tap, which is the only way to see the brightness media keys while another
/// app is frontmost. Matched events are swallowed so macOS does not also
/// change the built-in display. Requires Accessibility access.
@MainActor
final class ShortcutMonitor {
    enum StartResult: Equatable {
        case running
        case needsAccessibilityAccess
        case failed(String)
    }

    /// While the recorder is capturing keys, the tap lets everything through
    /// so the combination being recorded is not swallowed and acted on.
    var isSuspended = false

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var bindings: [(KeyboardShortcutSpec, @MainActor () -> Void)] = []
    /// Decides whether a plain (unmodified) brightness key press should be
    /// swallowed, for the range lock. Receives 2 for up, 3 for down.
    var plainBrightnessKeyGate: (@MainActor (Int) -> Bool)?
    private let logger = Logger(subsystem: AppIdentity.logSubsystem, category: "shortcuts")

    var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    /// Shows the system prompt that sends the user to Privacy & Security.
    func requestAccess() {
        // The value of kAXTrustedCheckOptionPrompt; the global itself is not
        // concurrency-safe to reference under Swift 6.
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    func start(bindings: [(KeyboardShortcutSpec, @MainActor () -> Void)]) -> StartResult {
        self.bindings = bindings
        if tap != nil {
            return .running
        }
        guard isTrusted else {
            return .needsAccessibilityAccess
        }

        guard let systemDefined = CGEventType(rawValue: 14) else {  // NX_SYSDEFINED
            return .failed("This macOS does not report system-defined key events.")
        }
        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << systemDefined.rawValue)
        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        guard
            let tap = CGEvent.tapCreate(
                tap: .cgSessionEventTap,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: CGEventMask(mask),
                callback: { _, type, event, userInfo in
                    guard let userInfo else { return Unmanaged.passUnretained(event) }
                    let monitor = Unmanaged<ShortcutMonitor>.fromOpaque(userInfo).takeUnretainedValue()
                    // The tap's run-loop source lives on the main run loop.
                    let swallow = MainActor.assumeIsolated {
                        monitor.handle(type: type, event: event)
                    }
                    return swallow ? nil : Unmanaged.passUnretained(event)
                },
                userInfo: userInfo
            )
        else {
            return .failed(
                "macOS refused the keyboard event tap. Check Accessibility and Input Monitoring in Privacy & Security.")
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        runLoopSource = source
        logger.notice("Global brightness shortcuts active")
        return .running
    }

    func stop() {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        tap = nil
        runLoopSource = nil
        bindings = []
    }

    private var swallowedPlainKeyDown = false

    /// Returns `true` when the event matched a shortcut and must be swallowed.
    private func handle(type: CGEventType, event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return false
        }
        guard !isSuspended else { return false }
        let modifiers = NSEvent.ModifierFlags(rawValue: UInt(event.flags.rawValue))
        if type == .keyDown {
            let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
            guard event.getIntegerValueField(.keyboardEventAutorepeat) == 0 else {
                return bindings.contains { $0.0.matches(keyCode: keyCode, modifiers: modifiers) }
            }
            for (shortcut, action) in bindings where shortcut.matches(keyCode: keyCode, modifiers: modifiers) {
                action()
                return true
            }
            return false
        }
        guard let nsEvent = NSEvent(cgEvent: event), nsEvent.subtype.rawValue == 8 else { return false }
        let mediaKey = Int((nsEvent.data1 & 0xFFFF_0000) >> 16)
        let isDown = ((nsEvent.data1 & 0xFF00) >> 8) == 0xA
        let isBrightnessKey =
            mediaKey == KeyboardShortcutSpec.brightnessUpMediaKey
            || mediaKey == KeyboardShortcutSpec.brightnessDownMediaKey
        if isBrightnessKey,
            modifiers.intersection(KeyboardShortcutSpec.relevantModifiers).isEmpty,
            let plainBrightnessKeyGate
        {
            if isDown {
                swallowedPlainKeyDown = plainBrightnessKeyGate(mediaKey)
                return swallowedPlainKeyDown
            }
            // Swallow the key-up too when the key-down was swallowed.
            return swallowedPlainKeyDown
        }
        for (shortcut, action) in bindings where shortcut.matches(mediaKey: mediaKey, modifiers: modifiers) {
            if isDown {
                action()
            }
            return true  // swallow both the down and the up
        }
        return false
    }
}
