import AppKit
import SwiftUI

/// Small status pill near the bottom of the screen. Never takes focus or clicks.
final class Overlay {
    final class Model: ObservableObject { @Published var text = ""; @Published var level: CGFloat = 0; @Published var recording = false }
    struct Pill: View {
        @ObservedObject var model: Model
        var body: some View {
            HStack(spacing: 8) {
                if model.recording {
                    Circle().fill(.red).frame(width: 10, height: 10).scaleEffect(1 + model.level).animation(.easeOut(duration: 0.1), value: model.level)
                }
                Text(model.text).font(.system(size: 13, weight: .medium)).lineLimit(1)
            }
            .padding(.horizontal, 16).padding(.vertical, 9)
            .background(.regularMaterial, in: Capsule()).padding(8).fixedSize()
        }
    }
    private let model = Model()
    private var hide: DispatchWorkItem?
    private lazy var panel: NSPanel = {
        let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .statusBar; p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false
        p.ignoresMouseEvents = true; p.hidesOnDeactivate = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        p.contentView = NSHostingView(rootView: Pill(model: model))
        return p
    }()

    func show(_ text: String, recording: Bool = false, for seconds: Double? = nil) {
        hide?.cancel()
        model.text = text; model.recording = recording; model.level = 0
        let size = panel.contentView!.fittingSize
        let screen = (NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main)?.visibleFrame ?? .zero
        panel.setFrame(NSRect(x: screen.midX - size.width / 2, y: screen.minY + 40, width: size.width, height: size.height), display: true)
        panel.orderFrontRegardless()
        if let seconds {
            let w = DispatchWorkItem { [weak self] in self?.close() }
            hide = w
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: w)
        }
    }
    func level(_ rms: Float) { model.level = CGFloat(min(rms * 12, 0.8)) }
    func close() { hide?.cancel(); panel.orderOut(nil) }
}
