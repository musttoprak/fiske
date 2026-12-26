import AppKit
import FiskeCore
import ServiceManagement
import SwiftUI
@preconcurrency import UserNotifications

@MainActor
final class AppModel: ObservableObject {
    struct Recognised: Equatable {
        let gesture: MouseGesture
        let date: Date
    }

    @Published var settings: FiskeSettings {
        didSet {
            guard settings != oldValue else { return }
            engine.apply(settings)
            save()
        }
    }
    @Published private(set) var isTrusted = false
    @Published private(set) var isConnected = false
    @Published private(set) var battery: Int?
    @Published private(set) var contacts: [Contact] = []
    @Published private(set) var recognised: Recognised?
    @Published private(set) var launchAtLogin = false

    /// Live finger drawing costs a little work, so it runs only while the window is open.
    var isWindowVisible = false {
        didSet { liveContacts.enabled = isWindowVisible }
    }

    private static let key = "settings"
    private let isDemo: Bool
    private let engine = Engine()
    private let runner = ActionRunner()
    private let liveContacts = Throttle()
    private var timers: [Timer] = []
    private var alerted = false

    init(demo: Bool = false) {
        isDemo = demo
        let stored = demo ? nil : UserDefaults.standard.data(forKey: Self.key)
        settings = stored.flatMap { try? JSONDecoder().decode(FiskeSettings.self, from: $0) } ?? FiskeSettings()
        if demo { loadDemo() } else { start() }
    }

    private func start() {
        engine.apply(settings)
        engine.onGesture = { [weak self] gesture, action in
            MainActor.assumeIsolated {
                self?.recognised = Recognised(gesture: gesture, date: .now)
                self?.runner.run(action)
            }
        }
        engine.onScrollStep = { [weak self] mode, distance in
            MainActor.assumeIsolated { self?.runner.scroll(mode, by: distance) }
        }
        engine.onContacts = { [weak self, liveContacts] contacts in
            guard liveContacts.shouldPass(force: contacts.isEmpty) else { return }
            DispatchQueue.main.async { self?.contacts = contacts }
        }

        let touch = TouchMonitor.shared
        touch.onMouseFrame = { [engine] in engine.handleFrame($0, at: $1) }
        touch.onTrackpadFrame = { [engine] in engine.setTrackpadFingers($0) }
        touch.onConnectionChange = { [weak self] connected in
            MainActor.assumeIsolated {
                self?.isConnected = connected
                self?.refreshBattery()
            }
        }
        touch.start()

        let center = NSWorkspace.shared.notificationCenter
        engine.setFrontApp(NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
        center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [engine] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            engine.setFrontApp(app?.bundleIdentifier)
        }
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            touch.scheduleScan(after: 2)
        }

        checkPermission()
        timers.append(.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkPermission() }
        })
        timers.append(.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshBattery() }
        })
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func save() {
        guard !isDemo, let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }

    // MARK: Permission

    private func checkPermission() {
        let trusted = AXIsProcessTrusted() && engine.startEventTap()
        if trusted != isTrusted { isTrusted = trusted }
    }

    func requestPermission() {
        // Adds Fiske to the Accessibility list, then opens that page.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: Battery

    func refreshBattery() {
        guard !isDemo else { return }
        battery = Battery.mouseLevel()
        guard let battery else { return }
        if battery > settings.batteryAlertLevel { alerted = false }
        guard settings.batteryAlert, battery <= settings.batteryAlertLevel, !alerted else { return }
        alerted = true
        let content = UNMutableNotificationContent()
        content.title = L("Magic Mouse is at \(battery)%", "Magic Mouse şarjı %\(battery)")
        content.body = L("It can't be used while charging, so plug it in on your next break.",
                         "Şarj olurken kullanılamıyor; ilk molanda kabloya tak.")
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert]) { granted, _ in
            if granted { center.add(UNNotificationRequest(identifier: "battery", content: content, trigger: nil)) }
        }
    }

    // MARK: General

    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSAlert(error: error).runModal()
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func resetSettings() {
        settings = FiskeSettings()
    }

    private func loadDemo() {
        isTrusted = true
        isConnected = true
        battery = 82
        launchAtLogin = true
        recognised = Recognised(gesture: .threeFingerTap, date: .distantFuture)
        contacts = [Contact(id: 1, x: 12, y: 62), Contact(id: 2, x: 25.5, y: 69), Contact(id: 3, x: 39, y: 64)]
        settings.profiles = [
            AppProfile(bundleID: "com.apple.Safari", name: "Safari", overrides: [.threeFingerSwipeDown: Action(.closeTab)]),
        ]
    }
}

/// Lets about 40 updates a second through to the interface.
private final class Throttle: @unchecked Sendable {
    private let lock = NSLock()
    private var last = 0.0
    private var isEnabled = false

    var enabled: Bool {
        get { lock.withLock { isEnabled } }
        set { lock.withLock { isEnabled = newValue } }
    }

    func shouldPass(force: Bool) -> Bool {
        lock.withLock {
            let now = ProcessInfo.processInfo.systemUptime
            guard isEnabled, force || now - last > 0.025 else { return false }
            last = now
            return true
        }
    }
}
