import CapitalizeCore
import Combine
import Foundation
import SwiftUI

/// User preferences, stored in UserDefaults. Safe to read from any thread;
/// write from the main thread so SwiftUI updates.
final class Settings: ObservableObject {
    static let shared = Settings()

    private let defaults = UserDefaults.standard

    private enum Key {
        static let enabled = "enabled"
        static let capsLockMode = "capsLockMode"
        static let pressWindow = "pressWindow"
        static let cycle = "cycle"
        static let smartCase = "smartCase"
        static let preserveFormatting = "preserveFormatting"
        static let showHUD = "showHUD"
        static let clipboardFallback = "clipboardFallback"
        static let excludedApps = "excludedApps"
    }

    private init() {
        defaults.register(defaults: [
            Key.enabled: true,
            Key.capsLockMode: CapsLockMode.followLight.rawValue,
            Key.pressWindow: 0.35,
            Key.cycle: [CaseFormat.title, .sentence].map(\.rawValue),
            Key.smartCase: true,
            Key.preserveFormatting: true,
            Key.showHUD: true,
            Key.clipboardFallback: true,
            Key.excludedApps: [String](),
        ])
    }

    var isEnabled: Bool {
        get { defaults.bool(forKey: Key.enabled) }
        set { objectWillChange.send(); defaults.set(newValue, forKey: Key.enabled) }
    }

    var capsLockMode: CapsLockMode {
        get { CapsLockMode(rawValue: defaults.string(forKey: Key.capsLockMode) ?? "") ?? .followLight }
        set { objectWillChange.send(); defaults.set(newValue.rawValue, forKey: Key.capsLockMode) }
    }

    /// Presses closer together than this count as a double/triple press.
    var pressWindow: Double {
        get { defaults.double(forKey: Key.pressWindow) }
        set { objectWillChange.send(); defaults.set(newValue, forKey: Key.pressWindow) }
    }

    /// Formats the 2nd, 3rd, … quick presses step through, in `CaseFormat.cyclable` order.
    var cycle: [CaseFormat] {
        get { (defaults.stringArray(forKey: Key.cycle) ?? []).compactMap(CaseFormat.init(rawValue:)) }
        set {
            objectWillChange.send()
            let ordered = CaseFormat.cyclable.filter(newValue.contains)
            defaults.set(ordered.map(\.rawValue), forKey: Key.cycle)
        }
    }

    var smartCase: Bool {
        get { defaults.bool(forKey: Key.smartCase) }
        set { objectWillChange.send(); defaults.set(newValue, forKey: Key.smartCase) }
    }

    var preserveFormatting: Bool {
        get { defaults.bool(forKey: Key.preserveFormatting) }
        set { objectWillChange.send(); defaults.set(newValue, forKey: Key.preserveFormatting) }
    }

    var showHUD: Bool {
        get { defaults.bool(forKey: Key.showHUD) }
        set { objectWillChange.send(); defaults.set(newValue, forKey: Key.showHUD) }
    }

    /// Use ⌘C to read the selection in apps that don't expose it via Accessibility.
    var clipboardFallback: Bool {
        get { defaults.bool(forKey: Key.clipboardFallback) }
        set { objectWillChange.send(); defaults.set(newValue, forKey: Key.clipboardFallback) }
    }

    /// Bundle identifiers of apps where Caps Lock is left alone.
    var excludedApps: [String] {
        get { defaults.stringArray(forKey: Key.excludedApps) ?? [] }
        set { objectWillChange.send(); defaults.set(Array(Set(newValue)).sorted(), forKey: Key.excludedApps) }
    }

    func isExcluded(_ bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        return excludedApps.contains(bundleID)
    }

    func setExcluded(_ bundleID: String, _ excluded: Bool) {
        var apps = excludedApps
        apps.removeAll { $0 == bundleID }
        if excluded { apps.append(bundleID) }
        excludedApps = apps
    }

    func binding<Value>(_ keyPath: ReferenceWritableKeyPath<Settings, Value>) -> Binding<Value> {
        Binding(get: { self[keyPath: keyPath] }, set: { self[keyPath: keyPath] = $0 })
    }

    func cycleBinding(for format: CaseFormat) -> Binding<Bool> {
        Binding(
            get: { self.cycle.contains(format) },
            set: { on in
                var formats = self.cycle.filter { $0 != format }
                if on { formats.append(format) }
                self.cycle = formats
            }
        )
    }
}
