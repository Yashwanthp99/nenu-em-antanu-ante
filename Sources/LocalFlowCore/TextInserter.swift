import AppKit
import Carbon.HIToolbox

public enum TextInserter {
    /// Marks our own Cmd+V so the hotkey monitor ignores it.
    public static let eventTag: Int64 = 0x4C464C57
    public static var inputIsProtected: Bool { IsSecureEventInputEnabled() }

    public static func snapshot(_ pb: NSPasteboard) -> [NSPasteboardItem] {
        (pb.pasteboardItems ?? []).map { old in
            let copy = NSPasteboardItem()
            for t in old.types { if let data = old.data(forType: t) { copy.setData(data, forType: t) } }
            return copy
        }
    }

    /// Puts text on the pasteboard, runs `paste`, then restores what was there unless something else was copied meanwhile.
    @MainActor public static func withTemporaryText(_ text: String, on pb: NSPasteboard, delay: Double = 0.6, paste: () -> Void) async {
        let saved = snapshot(pb)
        pb.clearContents()
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        // Asks clipboard history apps not to store it.
        item.setString("", forType: .init("org.nspasteboard.TransientType"))
        item.setString("", forType: .init("org.nspasteboard.ConcealedType"))
        pb.writeObjects([item])
        let mine = pb.changeCount
        paste()
        try? await Task.sleep(for: .seconds(delay))
        guard pb.changeCount == mine else { return }
        pb.clearContents()
        if !saved.isEmpty { pb.writeObjects(saved) }
    }

    @MainActor public static func paste(_ text: String) async {
        await withTemporaryText(text, on: .general) {
            let source = CGEventSource(stateID: .privateState)
            for down in [true, false] {
                let e = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: down)
                e?.flags = .maskCommand
                e?.setIntegerValueField(.eventSourceUserData, value: eventTag)
                e?.post(tap: .cghidEventTap)
            }
        }
    }
}
