/// Pure fn-key logic, kept apart from the event tap so it can be tested.
public struct HotkeyState {
    public enum Event { case fnDown, fnUp, space, spaceUp, escape, otherKey }
    public enum Action: Equatable { case none, start, handsFree, stop, cancel }
    enum Mode { case idle, holding, handsFree, waitingForRelease }
    /// Shorter presses are treated as accidental taps.
    static let minimumHold = 0.25
    var mode = Mode.idle
    var pressedAt = 0.0
    var fnIsDown = false
    var swallowingSpace = false
    public init() {}

    public mutating func handle(_ event: Event, at time: Double) -> (action: Action, swallow: Bool) {
        switch event {
        case .fnDown:
            fnIsDown = true
            switch mode {
            case .idle: mode = .holding; pressedAt = time; return (.start, false)
            case .handsFree: mode = .waitingForRelease; return (.stop, false)
            default: return (.none, false)
            }
        case .fnUp:
            fnIsDown = false
            switch mode {
            case .holding: mode = .idle; return (time - pressedAt < Self.minimumHold ? .cancel : .stop, false)
            case .waitingForRelease: mode = .idle; return (.none, false)
            default: return (.none, false)
            }
        case .space:
            if mode == .holding { mode = .handsFree; swallowingSpace = true; return (.handsFree, true) }
            // Key repeats, and fn+space used to stop, must not type a space.
            if swallowingSpace || (fnIsDown && mode != .idle) { swallowingSpace = true; return (.none, true) }
            return (.none, false)
        case .spaceUp:
            defer { swallowingSpace = false }
            return (.none, swallowingSpace)
        case .escape:
            if mode == .handsFree { mode = .idle; return (.cancel, true) }
            return handle(.otherKey, at: time)
        case .otherKey:
            if mode == .holding { mode = .waitingForRelease; return (.cancel, false) }
            return (.none, false)
        }
    }

    /// Used when recording ends by itself: time limit, microphone failure or a disabled event tap.
    public mutating func reset() { mode = fnIsDown ? .waitingForRelease : .idle; swallowingSpace = false }
    /// Used when key events may have been missed.
    public mutating func resetAll() { self = HotkeyState() }
}
