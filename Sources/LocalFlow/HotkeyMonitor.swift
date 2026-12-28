import AppKit
import Carbon.HIToolbox
import LocalFlowCore

/// Watches fn system-wide. Runs on the main run loop.
final class HotkeyMonitor {
    var onAction: (HotkeyState.Action) -> Void = { _ in }
    private var state = HotkeyState()
    private var tap: CFMachPort?
    var isRunning: Bool { tap != nil }

    func start() -> Bool {
        guard tap == nil else { return true }
        let mask = [CGEventType.flagsChanged, .keyDown, .keyUp].reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, me in
                let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(me!).takeUnretainedValue()
                return monitor.handle(type, event) ? nil : Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else { return false }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
        return true
    }

    func reset() { state.reset() }

    /// Returns true to swallow the event.
    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            // An fn release may have been missed, so never leave the microphone on.
            state.resetAll()
            send(.cancel)
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        guard event.getIntegerValueField(.eventSourceUserData) != TextInserter.eventTag else { return false }
        let key = Int(event.getIntegerValueField(.keyboardEventKeycode))
        let input: HotkeyState.Event
        switch type {
        case .flagsChanged:
            if key == kVK_Function { input = event.flags.contains(.maskSecondaryFn) ? .fnDown : .fnUp }
            else { input = .otherKey }
        case .keyDown: input = key == kVK_Space ? .space : key == kVK_Escape ? .escape : .otherKey
        case .keyUp where key == kVK_Space: input = .spaceUp
        default: return false
        }
        let result = state.handle(input, at: ProcessInfo.processInfo.systemUptime)
        if result.action != .none { send(result.action) }
        return result.swallow
    }

    private func send(_ action: HotkeyState.Action) { DispatchQueue.main.async { self.onAction(action) } }
}
