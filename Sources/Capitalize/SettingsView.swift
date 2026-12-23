import AppKit
import CapitalizeCore
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @ObservedObject var settings: Settings
    @ObservedObject var updater: Updater

    var body: some View {
        TabView {
            GeneralTab(settings: settings)
                .tabItem { Label("General", systemImage: "gearshape") }
            FormatsTab(settings: settings)
                .tabItem { Label("Formats", systemImage: "textformat") }
            AppsTab(settings: settings)
                .tabItem { Label("Apps", systemImage: "square.grid.2x2") }
            AboutTab(updater: updater)
                .tabItem { Label("About", systemImage: "info.circle") }
        }
        .frame(width: 520, height: 470)
    }
}

// MARK: - General

private struct GeneralTab: View {
    @ObservedObject var settings: Settings
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Section {
                Toggle("Enable Capitalize", isOn: settings.binding(\.isEnabled))
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { on in
                        do {
                            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                        } catch {
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }
            }

            Section("Caps Lock") {
                Picker("After converting", selection: settings.binding(\.capsLockMode)) {
                    Text("Caps Lock follows the light — on makes UPPERCASE, off makes lowercase")
                        .tag(CapsLockMode.followLight)
                    Text("Caps Lock turns back off — each press flips UPPERCASE ⇄ lowercase")
                        .tag(CapsLockMode.keepOff)
                }
                .pickerStyle(.radioGroup)

                VStack(alignment: .leading) {
                    Slider(value: settings.binding(\.pressWindow), in: 0.2...0.6) {
                        Text("Double-press speed")
                    } minimumValueLabel: {
                        Text("Fast").font(.caption)
                    } maximumValueLabel: {
                        Text("Slow").font(.caption)
                    }
                    Text("Presses within \(Int(settings.pressWindow * 1000)) ms count as a double press.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Section("Conversion") {
                Toggle(isOn: settings.binding(\.smartCase)) {
                    Text("Smart capitalisation")
                    Text("Keeps acronyms (NASA) and names (iPhone). Title Case leaves small words like “of” and “the” lowercase.")
                }
                Toggle(isOn: settings.binding(\.preserveFormatting)) {
                    Text("Keep formatting")
                    Text("Keeps bold, italics, fonts and colours in apps like Notes, Pages, Mail and Word.")
                }
                Toggle("Show a label with the new format", isOn: settings.binding(\.showHUD))
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Formats

private struct FormatsTab: View {
    @ObservedObject var settings: Settings

    var body: some View {
        Form {
            Section {
                LabeledContent("1 press") {
                    Text(settings.capsLockMode == .followLight ? "UPPERCASE / lowercase (follows the Caps Lock light)" : "UPPERCASE ⇄ lowercase")
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(settings.cycle.enumerated()), id: \.element) { index, format in
                    LabeledContent("\(index + 2) presses") {
                        Text(format.displayName).foregroundStyle(.secondary)
                    }
                }
                if settings.cycle.isEmpty {
                    Text("Extra presses do nothing. Turn on a format below.")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Quick presses")
            } footer: {
                Text("Pressing more times than there are formats wraps around to the first one.")
            }

            Section("Formats for extra presses") {
                ForEach(CaseFormat.cyclable) { format in
                    Toggle(isOn: settings.cycleBinding(for: format)) {
                        HStack {
                            Text(format.displayName)
                            Spacer()
                            Text(format.example)
                                .font(.system(.body, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section {
                Text("Every format is also in the menu bar under Convert Selection.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Apps

private struct AppsTab: View {
    @ObservedObject var settings: Settings

    var body: some View {
        Form {
            Section {
                Toggle(isOn: settings.binding(\.clipboardFallback)) {
                    Text("Use the clipboard in other apps")
                    Text("Some apps don’t share their selected text with macOS. Capitalize can copy it with ⌘C instead, then puts your clipboard back. Turn this off to leave those apps alone.")
                }
            }

            Section {
                if settings.excludedApps.isEmpty {
                    Text("No apps excluded.").foregroundStyle(.secondary)
                }
                ForEach(settings.excludedApps, id: \.self) { bundleID in
                    HStack {
                        AppLabel(bundleID: bundleID)
                        Spacer()
                        Button {
                            settings.setExcluded(bundleID, false)
                        } label: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .help("Remove")
                    }
                }
                Button("Add App…", action: addApp)
            } header: {
                Text("Never convert in these apps")
            } footer: {
                Text("Caps Lock works normally in excluded apps. You can also exclude the current app from the menu bar.")
            }
        }
        .formStyle(.grouped)
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = true
        panel.prompt = "Exclude"
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            if let id = Bundle(url: url)?.bundleIdentifier { settings.setExcluded(id, true) }
        }
    }
}

private struct AppLabel: View {
    let bundleID: String

    var body: some View {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        HStack(spacing: 8) {
            if let url {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable().frame(width: 20, height: 20)
                Text(FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: ""))
            } else {
                Image(systemName: "app.dashed").frame(width: 20, height: 20)
                Text(bundleID)
            }
        }
    }
}

// MARK: - About

private struct AboutTab: View {
    @ObservedObject var updater: Updater

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "Version \(short) (\(build))"
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().frame(width: 96, height: 96)
            Text("Capitalize").font(.title.bold())
            Text(version).foregroundStyle(.secondary)
            Text("Change the case of selected text with Caps Lock.")
                .foregroundStyle(.secondary)

            Divider().padding(.horizontal, 60)

            Button("Check for Updates…") { updater.checkForUpdates() }
            Toggle("Check for updates automatically", isOn: Binding(
                get: { updater.automaticallyChecks },
                set: { updater.automaticallyChecks = $0 }))
                .toggleStyle(.checkbox)

            Link("github.com/sourabhsoni0104/Capitalize",
                 destination: URL(string: "https://github.com/sourabhsoni0104/Capitalize")!)
                .font(.caption)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}

// MARK: - Window

final class SettingsWindowController {
    private var window: NSWindow?

    func show(settings: Settings, updater: Updater) {
        if window == nil {
            let hosting = NSHostingController(rootView: SettingsView(settings: settings, updater: updater))
            let window = NSWindow(contentViewController: hosting)
            window.title = "Capitalize Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
