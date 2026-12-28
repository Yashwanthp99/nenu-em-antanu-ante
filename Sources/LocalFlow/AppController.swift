import AppKit
import AVFoundation
import LocalFlowCore
import ServiceManagement

@MainActor final class AppController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let hotkey = HotkeyMonitor(), recorder = AudioRecorder(), overlay = Overlay(), cleaner = TextCleaner()
    private var engine: SpeechEngine = WhisperEngine(modelPath: Settings.modelPath)
    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var recording = false
    private var limit: Timer?
    private var work: Task<Void, Never>?
    private var pending = 0
    private var last: Dictation?
    static let maximumMinutes = 10.0

    func applicationDidFinishLaunching(_: Notification) {
        Settings.createDictionaryIfNeeded()
        let menu = NSMenu()
        menu.delegate = self
        status.menu = menu
        icon(listening: false)
        recorder.onLevel = { [weak self] in self?.overlay.level($0) }
        recorder.onFailure = { [weak self] message in
            guard let self else { return }
            hotkey.reset(); endRecording(); overlay.show(message, for: 3)
        }
        hotkey.onAction = { [weak self] in self?.perform($0) }
        AVCaptureDevice.requestAccess(for: .audio) { _ in }
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        waitForPermission()
    }

    func applicationWillTerminate(_: Notification) { engine.shutDown() }

    private func waitForPermission() {
        if AXIsProcessTrusted(), hotkey.start() { return overlay.show("nenu em antanu ante.. is ready. Hold fn to talk.", for: 3) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.waitForPermission() }
    }

    private let idleIcon = Artwork.menuBar(listening: false), listeningIcon = Artwork.menuBar(listening: true)
    private func icon(listening: Bool) {
        status.button?.image = listening ? listeningIcon : idleIcon
        status.button?.setAccessibilityLabel("nenu em antanu ante..")
    }

    private func perform(_ action: HotkeyState.Action) {
        switch action {
        case .none: break
        case .start:
            guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
                hotkey.reset()
                return overlay.show("Allow the microphone in System Settings > Privacy & Security", for: 4)
            }
            recording = true
            recorder.start(microphone: Settings.microphone)
            engine.preload()
            if Settings.cleanup { cleaner.preload() }
            icon(listening: true)
            overlay.show("Listening", recording: true)
            limit = .scheduledTimer(withTimeInterval: Self.maximumMinutes * 60, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.hotkey.reset(); self?.perform(.stop) }
            }
        case .handsFree: if recording { overlay.show("Hands-free. Press fn to finish, Esc to cancel", recording: true) }
        case .cancel:
            guard recording else { return }
            endRecording(); recorder.stop { _ in }
            pending > 0 ? overlay.show("Typing…") : overlay.close()
        case .stop:
            guard recording else { return }
            endRecording()
            overlay.show("Typing…")
            pending += 1
            recorder.stop { [weak self] samples in MainActor.assumeIsolated { self?.process(samples) } }
        }
    }

    private func endRecording() { recording = false; limit?.invalidate(); icon(listening: false) }

    /// Dictations are typed in the order they were spoken.
    private func process(_ samples: [Float]) {
        let previous = work, engine = engine, cleaner = Settings.cleanup ? cleaner : nil
        work = Task {
            await previous?.value
            var message: String?
            do {
                let d = try await Pipeline.run(samples, engine: engine, cleaner: cleaner, hint: Settings.hint)
                if d.typed.isEmpty { message = "Didn't catch any speech" } else {
                    last = d
                    if TextInserter.inputIsProtected { message = "This field is protected. Use Copy Last Dictation in the menu." }
                    else { await TextInserter.paste(d.typed + " ") }
                }
            } catch { message = error.localizedDescription }
            pending -= 1
            if !recording { message.map { overlay.show($0, for: 4) } ?? (pending == 0 ? overlay.close() : ()) }
        }
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, to m: NSMenu? = nil, on: Bool = false, _ action: @escaping () -> Void) {
            let item = ActionItem(title, action); item.state = on ? .on : .off; (m ?? menu).addItem(item)
        }
        func submenu(_ title: String) -> NSMenu {
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: ""), sub = NSMenu()
            item.submenu = sub; menu.addItem(item); return sub
        }
        menu.addItem(NSMenuItem(title: hotkey.isRunning ? "Hold fn to talk, fn+space for hands-free" : "Waiting for Accessibility permission", action: nil, keyEquivalent: ""))
        if !hotkey.isRunning {
            add("Open Accessibility Settings…") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!) }
        }
        if let last {
            add("Copy Last Dictation") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(last.typed, forType: .string) }
            menu.addItem(NSMenuItem(title: String(format: "Last: speech %.1fs, cleanup %.1fs%@", last.speechSeconds, last.cleanupSeconds, last.usedLLM ? "" : " (rules only)"), action: nil, keyEquivalent: ""))
        }
        menu.addItem(.separator())
        add("Clean Up with LLM", on: Settings.cleanup) { Settings.cleanup.toggle() }
        let models = submenu("Speech Model")
        for (name, file) in Settings.models {
            add(name, to: models, on: Settings.model == file) { [weak self] in
                guard let self else { return }
                Settings.model = file; engine.unload(); engine = WhisperEngine(modelPath: Settings.modelPath)
            }
        }
        let mics = submenu("Microphone")
        add("System Default", to: mics, on: Settings.microphone == nil) { Settings.microphone = nil }
        for device in AudioRecorder.devices() { add(device.name, to: mics, on: Settings.microphone == device.uid) { Settings.microphone = device.uid } }
        add("Edit Dictionary…") { NSWorkspace.shared.open(Settings.dictionaryURL) }
        add("Start at Login", on: SMAppService.mainApp.status == .enabled) { [weak self] in
            do { try SMAppService.mainApp.status == .enabled ? SMAppService.mainApp.unregister() : SMAppService.mainApp.register() }
            catch { self?.overlay.show("Could not change the login setting", for: 3) }
        }
        menu.addItem(.separator())
        add("Quit nenu em antanu ante..") { NSApp.terminate(nil) }
    }
}

final class ActionItem: NSMenuItem {
    private let run: () -> Void
    init(_ title: String, _ run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
    }
    required init(coder: NSCoder) { fatalError() }
    @objc private func fire() { run() }
}
