import Foundation

/// Converts text between case formats.
public struct CaseConverter: Sendable {
    /// Smart mode keeps acronyms (NASA) and mixed-case names (iPhone) intact, and
    /// leaves small words (a, of, the) lowercase in Title Case.
    public var smart: Bool

    public init(smart: Bool = true) {
        self.smart = smart
    }

    public func convert(_ text: String, to format: CaseFormat) -> String {
        if let map = characterMap(text, to: format) {
            return map.joined()
        }
        return convertIdentifier(text, to: format)
    }

    /// Converts attributed text, keeping each character's attributes where the
    /// format allows it.
    public func convert(_ text: NSAttributedString, to format: CaseFormat) -> NSAttributedString {
        let plain = text.string
        guard text.length > 0 else { return text }

        guard let map = characterMap(plain, to: format) else {
            // Identifier formats rebuild the text, so use the first character's style.
            let attributes = text.attributes(at: 0, effectiveRange: nil)
            return NSAttributedString(string: convert(plain, to: format), attributes: attributes)
        }

        let result = NSMutableAttributedString()
        var offset = 0
        for (character, replacement) in zip(plain, map) {
            let attributes = text.attributes(at: offset, effectiveRange: nil)
            result.append(NSAttributedString(string: replacement, attributes: attributes))
            offset += character.utf16.count
        }
        return result
    }

    /// For formats that only change case: the replacement for each `Character` of `text`.
    public func characterMap(_ text: String, to format: CaseFormat) -> [String]? {
        let characters = Array(text)
        switch format {
        case .upper: return characters.map { $0.uppercased() }
        case .lower: return characters.map { $0.lowercased() }
        case .title: return titleMap(characters)
        case .sentence: return sentenceMap(characters)
        case .camel, .pascal, .snake, .kebab, .constant: return nil
        }
    }

    // MARK: - Title Case

    private static let minorWords: Set<String> = [
        "a", "an", "the", "and", "but", "or", "nor", "for", "as", "at", "by",
        "in", "of", "on", "per", "to", "via", "vs", "en",
    ]

    private func titleMap(_ characters: [Character]) -> [String] {
        var output = characters.map { String($0) }
        let words = Self.words(in: characters)
        let shouting = !characters.contains(where: \.isLowercase)

        for (index, range) in words.enumerated() {
            let word = String(characters[range])
            if smart && !shouting && Self.isSpecialCased(word) { continue }

            let isEdge = index == 0 || index == words.count - 1
            let afterBreak = Self.follows(characters, range.lowerBound, breakers: Self.clauseBreakers)
            if smart && !isEdge && !afterBreak && Self.minorWords.contains(word.lowercased()) {
                lowercase(range, in: characters, into: &output)
            } else {
                capitalize(range, in: characters, into: &output)
            }
        }
        return output
    }

    // MARK: - Sentence case

    private func sentenceMap(_ characters: [Character]) -> [String] {
        var output = characters.map { $0.lowercased() }
        let shouting = !characters.contains(where: \.isLowercase)

        for range in Self.words(in: characters) {
            let word = String(characters[range])
            let lower = word.lowercased()
            if smart && !shouting && Self.isSpecialCased(word) {
                for i in range { output[i] = String(characters[i]) }
            } else if lower == "i" || lower.hasPrefix("i'") || lower.hasPrefix("i\u{2019}")
                        || Self.follows(characters, range.lowerBound, breakers: Self.sentenceBreakers) {
                capitalize(range, in: characters, into: &output)
            }
        }
        return output
    }

    // MARK: - Identifier formats

    private func convertIdentifier(_ text: String, to format: CaseFormat) -> String {
        // Convert line by line so a multi-line selection keeps its lines and indentation.
        var result = ""
        var line = ""
        for character in text {
            if character.isNewline {
                result += convertIdentifierLine(line, to: format)
                result.append(character)
                line = ""
            } else {
                line.append(character)
            }
        }
        return result + convertIdentifierLine(line, to: format)
    }

    private func convertIdentifierLine(_ line: String, to format: CaseFormat) -> String {
        let words = Self.identifierWords(in: line)
        guard !words.isEmpty else { return line }

        let leading = line.prefix(while: \.isWhitespace)
        let trailing = String(line.reversed().prefix(while: \.isWhitespace).reversed())
        let capitalized = { (word: String) in word.prefix(1).uppercased() + word.dropFirst().lowercased() }

        let body: String
        switch format {
        case .camel:
            body = words[0].lowercased() + words.dropFirst().map(capitalized).joined()
        case .pascal:
            body = words.map(capitalized).joined()
        case .snake:
            body = words.map { $0.lowercased() }.joined(separator: "_")
        case .kebab:
            body = words.map { $0.lowercased() }.joined(separator: "-")
        case .constant:
            body = words.map { $0.uppercased() }.joined(separator: "_")
        case .upper, .lower, .title, .sentence:
            body = line
        }
        return leading + body + trailing
    }

    /// Splits "parseHTTPResponse v2", "some-name", "SOME_NAME" etc. into words.
    static func identifierWords(in line: String) -> [String] {
        let characters = Array(line)
        var words: [String] = []
        var current = ""

        for (i, character) in characters.enumerated() {
            if character.isLetter || character.isNumber {
                if let previous = current.last {
                    let next = i + 1 < characters.count ? characters[i + 1] : nil
                    let lowerToUpper = (previous.isLowercase || previous.isNumber) && character.isUppercase
                    let acronymEnd = previous.isUppercase && character.isUppercase && (next?.isLowercase ?? false)
                    if lowerToUpper || acronymEnd {
                        words.append(current)
                        current = ""
                    }
                }
                current.append(character)
            } else if apostrophes.contains(character) {
                continue // "don't" -> "dont"
            } else if !current.isEmpty {
                words.append(current)
                current = ""
            }
        }
        if !current.isEmpty { words.append(current) }
        return words
    }

    // MARK: - Helpers

    private static let apostrophes: Set<Character> = ["'", "\u{2019}"]
    private static let clauseBreakers: Set<Character> = [":", ".", "!", "?", "\u{2014}", "\u{2013}"]
    private static let sentenceBreakers: Set<Character> = [".", "!", "?"]
    private static let openers: Set<Character> = ["\"", "'", "(", "[", "{", "\u{201C}", "\u{2018}", "\u{00AB}"]

    /// Ranges of words: runs of letters/digits, with apostrophes kept inside words ("don't").
    static func words(in characters: [Character]) -> [Range<Int>] {
        var result: [Range<Int>] = []
        var i = 0
        while i < characters.count {
            guard characters[i].isLetter || characters[i].isNumber else { i += 1; continue }
            var j = i + 1
            while j < characters.count {
                let c = characters[j]
                if c.isLetter || c.isNumber {
                    j += 1
                } else if apostrophes.contains(c), j + 1 < characters.count, characters[j + 1].isLetter {
                    j += 1
                } else {
                    break
                }
            }
            result.append(i..<j)
            i = j
        }
        return result
    }

    /// Acronyms (NASA) and mixed-case words (iPhone, McDonald) that shouldn't be recased.
    static func isSpecialCased(_ word: String) -> Bool {
        let letters = word.filter(\.isLetter)
        guard letters.count >= 2 else { return false }
        if letters.allSatisfy(\.isUppercase) { return true }
        let hasLower = letters.contains(where: \.isLowercase)
        let innerUpper = letters.dropFirst().contains(where: \.isUppercase)
        return hasLower && innerUpper
    }

    /// Whether the word starting at `index` begins the text, a line, or follows one of `breakers`.
    static func follows(_ characters: [Character], _ index: Int, breakers: Set<Character>) -> Bool {
        var i = index - 1
        while i >= 0 {
            let c = characters[i]
            if c.isNewline { return true }
            if c.isWhitespace || openers.contains(c) { i -= 1; continue }
            return breakers.contains(c)
        }
        return true
    }

    private func capitalize(_ range: Range<Int>, in characters: [Character], into output: inout [String]) {
        var first = true
        for i in range {
            if first && (characters[i].isLetter || characters[i].isNumber) {
                output[i] = characters[i].uppercased()
                first = false
            } else {
                output[i] = characters[i].lowercased()
            }
        }
    }

    private func lowercase(_ range: Range<Int>, in characters: [Character], into output: inout [String]) {
        for i in range { output[i] = characters[i].lowercased() }
    }
}
