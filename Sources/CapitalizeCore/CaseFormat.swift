import Foundation

/// Every case style Capitalize can convert a selection to.
public enum CaseFormat: String, CaseIterable, Codable, Sendable, Identifiable {
    case upper, lower, title, sentence, camel, pascal, snake, kebab, constant

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .upper: return "UPPERCASE"
        case .lower: return "lowercase"
        case .title: return "Title Case"
        case .sentence: return "Sentence case"
        case .camel: return "camelCase"
        case .pascal: return "PascalCase"
        case .snake: return "snake_case"
        case .kebab: return "kebab-case"
        case .constant: return "CONSTANT_CASE"
        }
    }

    /// "the quick brown fox" rendered in this format, for previews in the UI.
    public var example: String {
        CaseConverter().convert("the quick brown fox", to: self)
    }

    /// Formats that only change letter case, character by character, so the
    /// original formatting (bold, colours, …) can be carried over.
    public var preservesStructure: Bool {
        switch self {
        case .upper, .lower, .title, .sentence: return true
        case .camel, .pascal, .snake, .kebab, .constant: return false
        }
    }

    /// Formats offered for the multi-press cycle (single press is always UPPER/lower).
    public static let cyclable: [CaseFormat] = [.title, .sentence, .camel, .pascal, .snake, .kebab, .constant]
}

/// How Caps Lock's own on/off state relates to the conversion.
public enum CapsLockMode: String, CaseIterable, Codable, Sendable {
    /// Turning Caps Lock on makes the selection UPPERCASE, turning it off makes it lowercase.
    case followLight
    /// Each press flips the selection between UPPERCASE and lowercase, and Caps Lock is
    /// switched back off afterwards so you don't keep typing in capitals.
    case keepOff
}

/// Picks the format for the `count`-th quick press of Caps Lock.
///
/// - Parameters:
///   - count: 1 for a single press, 2 for a double press, and so on.
///   - capsLockOn: Caps Lock state after this press.
///   - selection: the text as it was before the first press of this burst.
///   - cycle: formats that the 2nd, 3rd, … presses step through.
public func formatForPress(count: Int, capsLockOn: Bool, mode: CapsLockMode,
                           selection: String, cycle: [CaseFormat]) -> CaseFormat? {
    guard count >= 1 else { return nil }
    if count == 1 {
        switch mode {
        case .followLight:
            return capsLockOn ? .upper : .lower
        case .keepOff:
            return selection.contains(where: \.isLowercase) ? .upper : .lower
        }
    }
    guard !cycle.isEmpty else { return nil }
    return cycle[(count - 2) % cycle.count]
}
