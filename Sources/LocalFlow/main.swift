import AppKit

MainActor.assumeIsolated {
    let controller = AppController()
    NSApplication.shared.delegate = controller
    NSApplication.shared.setActivationPolicy(.accessory)
    withExtendedLifetime(controller) { NSApplication.shared.run() }
}
