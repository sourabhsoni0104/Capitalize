import AppKit
import CapitalizeCore

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let settings = Settings.shared
    private let monitor = CapsLockMonitor()
    private let converter = SelectionConverter()
    private let hud = HUD()
    private let updater = Updater()
    private let settingsWindow = SettingsWindowController()
    private var trustTimer: Timer?
    /// The app that was in front when the menu opened (the menu doesn't steal focus).
    private var menuTargetApp: NSRunningApplication?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setUpStatusItem()
        updater.start()

        monitor.onPress = { [weak self] press in
            self?.converter.submit(.press(press))
        }
        converter.onConverted = { [weak self] result in
            self?.didConvert(result)
        }

        if Accessibility.isTrusted(prompt: true) {
            log.info("Accessibility granted; monitoring Caps Lock")
            monitor.start()
        } else {
            log.info("Waiting for Accessibility access")
            waitForAccessibility()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // Opening the app again (e.g. from Finder) shows Settings.
        openSettings()
        return false
    }

    private func didConvert(_ result: SelectionConverter.Result) {
        if settings.showHUD {
            hud.show(result.format.displayName, anchor: result.bounds)
        }
        if case .press = result.request, settings.capsLockMode == .keepOff {
            // Always reset, even if the state reads as off already, so the next press
            // is seen as a fresh "on".
            monitor.noteState(false)
            CapsLockControl.turnOff()
            log.info("Turned Caps Lock back off")
        }
    }

    /// The global event monitor only works once Accessibility is granted, so poll
    /// until the user flips the switch in System Settings.
    private func waitForAccessibility() {
        trustTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            guard Accessibility.isTrusted(prompt: false) else { return }
            timer.invalidate()
            self?.trustTimer = nil
            log.info("Accessibility granted; monitoring Caps Lock")
            self?.monitor.start()
            self?.updateIcon()
        }
    }

    // MARK: - Menu bar

    private func setUpStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        updateIcon()
    }

    private func updateIcon() {
        let active = settings.isEnabled && Accessibility.isTrusted(prompt: false)
        statusItem.button?.image = Self.menuBarIcon(active: active)
        statusItem.button?.appearsDisabled = !active
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menuTargetApp = NSWorkspace.shared.frontmostApplication

        if Accessibility.isTrusted(prompt: false) {
            let enabled = item("Enabled", #selector(toggleEnabled))
            enabled.state = settings.isEnabled ? .on : .off
            menu.addItem(enabled)
        } else {
            menu.addItem(item("Grant Accessibility Access…", #selector(openAccessibility)))
        }

        if let app = menuTargetApp, let bundleID = app.bundleIdentifier, app.processIdentifier != getpid() {
            let excluded = settings.isExcluded(bundleID)
            let name = app.localizedName ?? bundleID
            menu.addItem(item(excluded ? "Enable in \(name)" : "Disable in \(name)", #selector(toggleCurrentApp)))
        }

        menu.addItem(.separator())
        let convert = NSMenuItem(title: "Convert Selection", action: nil, keyEquivalent: "")
        let formats = NSMenu()
        for format in CaseFormat.allCases {
            let entry = item(format.displayName, #selector(convertSelection(_:)))
            entry.representedObject = format.rawValue
            entry.toolTip = format.example
            formats.addItem(entry)
        }
        convert.submenu = formats
        menu.addItem(convert)

        menu.addItem(.separator())
        menu.addItem(item("Settings…", #selector(openSettings), key: ","))
        menu.addItem(item("Check for Updates…", #selector(checkForUpdates)))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Capitalize", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func toggleEnabled() {
        settings.isEnabled.toggle()
        updateIcon()
    }

    @objc private func toggleCurrentApp() {
        guard let bundleID = menuTargetApp?.bundleIdentifier else { return }
        settings.setExcluded(bundleID, !settings.isExcluded(bundleID))
    }

    @objc private func convertSelection(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let format = CaseFormat(rawValue: raw) else { return }
        // Let the menu close and focus settle back on the text before converting.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            self.converter.submit(.format(format))
        }
    }

    @objc private func openAccessibility() {
        _ = Accessibility.isTrusted(prompt: true)
        Accessibility.openSettings()
    }

    @objc private func openSettings() {
        settingsWindow.show(settings: settings, updater: updater)
    }

    @objc private func checkForUpdates() {
        NSApp.activate(ignoringOtherApps: true)
        updater.checkForUpdates()
    }

    /// A small keycap with "Aa", matching the app icon. The LED dot is filled when active.
    private static func menuBarIcon(active: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 20, height: 18), flipped: false) { _ in
            let cap = NSBezierPath(roundedRect: NSRect(x: 1.5, y: 1.5, width: 17, height: 15), xRadius: 4, yRadius: 4)
            cap.lineWidth = 1.4
            NSColor.black.setStroke()
            cap.stroke()

            let led = NSBezierPath(ovalIn: NSRect(x: 4, y: 11.2, width: 2.8, height: 2.8))
            NSColor.black.setFill()
            if active { led.fill() } else { led.lineWidth = 0.8; led.stroke() }

            let font = NSFont.systemFont(ofSize: 7.5, weight: .heavy)
            let text = NSAttributedString(string: "Aa", attributes: [.font: font, .foregroundColor: NSColor.black])
            let size = text.size()
            text.draw(at: NSPoint(x: 10.6 - size.width / 2, y: 1.9))
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Capitalize"
        return image
    }
}
