import XCTest
@testable import CapitalizeCore

final class CaseConverterTests: XCTestCase {
    let smart = CaseConverter(smart: true)
    let simple = CaseConverter(smart: false)

    // MARK: Upper / lower

    func testUpperLower() {
        XCTAssertEqual(smart.convert("hello World 42", to: .upper), "HELLO WORLD 42")
        XCTAssertEqual(smart.convert("HeLLo WORLD", to: .lower), "hello world")
    }

    // MARK: Title Case

    func testSimpleTitle() {
        XCTAssertEqual(simple.convert("the lord OF the rings", to: .title), "The Lord Of The Rings")
        XCTAssertEqual(simple.convert("don't stop", to: .title), "Don't Stop")
        XCTAssertEqual(simple.convert("it\u{2019}s fine", to: .title), "It\u{2019}s Fine")
    }

    func testSmartTitleMinorWords() {
        XCTAssertEqual(smart.convert("the lord of the rings", to: .title), "The Lord of the Rings")
        XCTAssertEqual(smart.convert("what are you up to", to: .title), "What Are You Up To")
        XCTAssertEqual(smart.convert("star wars: a new hope", to: .title), "Star Wars: A New Hope")
    }

    func testSmartTitleKeepsAcronymsAndBrands() {
        XCTAssertEqual(smart.convert("my new iPhone from NASA", to: .title), "My New iPhone From NASA")
        XCTAssertEqual(smart.convert("learning JavaScript and HTML", to: .title), "Learning JavaScript and HTML")
    }

    func testSmartTitleOnShoutingTextRecasesEverything() {
        XCTAssertEqual(smart.convert("THE LORD OF THE RINGS", to: .title), "The Lord of the Rings")
    }

    func testTitlePunctuationAndLines() {
        XCTAssertEqual(
            simple.convert("well-known (a.k.a.) items\nnew line\ttab", to: .title),
            "Well-Known (A.K.A.) Items\nNew Line\tTab"
        )
        XCTAssertEqual(smart.convert("the 3rd TIME", to: .title), "The 3rd TIME")
        XCTAssertEqual(simple.convert("élan ÜBER", to: .title), "Élan Über")
    }

    // MARK: Sentence case

    func testSentenceCase() {
        XCTAssertEqual(
            smart.convert("hello there. how are you? i think i'm fine!\nnew line", to: .sentence),
            "Hello there. How are you? I think I'm fine!\nNew line"
        )
        XCTAssertEqual(smart.convert("HELLO THERE. HOW ARE YOU?", to: .sentence), "Hello there. How are you?")
    }

    func testSentenceCaseKeepsAcronymsInMixedText() {
        XCTAssertEqual(smart.convert("We met at NASA with my iPhone", to: .sentence), "We met at NASA with my iPhone")
        XCTAssertEqual(simple.convert("We met at NASA", to: .sentence), "We met at nasa")
    }

    // MARK: Identifier formats

    func testIdentifierFormats() {
        let input = "Parse HTTP response"
        XCTAssertEqual(smart.convert(input, to: .camel), "parseHttpResponse")
        XCTAssertEqual(smart.convert(input, to: .pascal), "ParseHttpResponse")
        XCTAssertEqual(smart.convert(input, to: .snake), "parse_http_response")
        XCTAssertEqual(smart.convert(input, to: .kebab), "parse-http-response")
        XCTAssertEqual(smart.convert(input, to: .constant), "PARSE_HTTP_RESPONSE")
    }

    func testIdentifierRoundTrips() {
        XCTAssertEqual(smart.convert("parseHTTPResponse", to: .snake), "parse_http_response")
        XCTAssertEqual(smart.convert("parse_http_response", to: .camel), "parseHttpResponse")
        XCTAssertEqual(smart.convert("some-kebab-name", to: .constant), "SOME_KEBAB_NAME")
        XCTAssertEqual(smart.convert("MAX_RETRY_COUNT", to: .camel), "maxRetryCount")
        XCTAssertEqual(smart.convert("version2Beta", to: .kebab), "version2-beta")
        XCTAssertEqual(smart.convert("don't panic!", to: .snake), "dont_panic")
    }

    func testIdentifierKeepsLinesAndIndentation() {
        XCTAssertEqual(smart.convert("  first name\n  last name ", to: .snake), "  first_name\n  last_name ")
        XCTAssertEqual(smart.convert("a b\r\nc d", to: .kebab), "a-b\r\nc-d")
    }

    // MARK: Attributed text

    func testAttributedKeepsPerCharacterAttributes() {
        let bold = NSAttributedString.Key("bold")
        let text = NSMutableAttributedString(string: "hello ")
        text.append(NSAttributedString(string: "world", attributes: [bold: true]))

        let result = smart.convert(text, to: .upper)
        XCTAssertEqual(result.string, "HELLO WORLD")
        XCTAssertNil(result.attribute(bold, at: 0, effectiveRange: nil))
        var range = NSRange()
        XCTAssertEqual(result.attribute(bold, at: 6, effectiveRange: &range) as? Bool, true)
        XCTAssertEqual(range, NSRange(location: 6, length: 5))
    }

    func testAttributedHandlesMultiUnitCharacters() {
        let tag = NSAttributedString.Key("tag")
        let text = NSMutableAttributedString(string: "👍🏽 ok", attributes: [tag: 1])
        text.addAttribute(tag, value: 2, range: NSRange(location: (text.string as NSString).length - 2, length: 2))
        let result = smart.convert(text, to: .upper)
        XCTAssertEqual(result.string, "👍🏽 OK")
        XCTAssertEqual(result.attribute(tag, at: result.length - 1, effectiveRange: nil) as? Int, 2)
    }

    func testEmpty() {
        for format in CaseFormat.allCases {
            XCTAssertEqual(smart.convert("", to: format), "")
        }
    }

    // MARK: Press mapping

    func testPressMappingFollowLight() {
        let cycle: [CaseFormat] = [.title, .sentence, .snake]
        XCTAssertNil(formatForPress(count: 0, capsLockOn: true, mode: .followLight, selection: "x", cycle: cycle))
        XCTAssertEqual(formatForPress(count: 1, capsLockOn: true, mode: .followLight, selection: "x", cycle: cycle), .upper)
        XCTAssertEqual(formatForPress(count: 1, capsLockOn: false, mode: .followLight, selection: "X", cycle: cycle), .lower)
        XCTAssertEqual(formatForPress(count: 2, capsLockOn: false, mode: .followLight, selection: "x", cycle: cycle), .title)
        XCTAssertEqual(formatForPress(count: 3, capsLockOn: true, mode: .followLight, selection: "x", cycle: cycle), .sentence)
        XCTAssertEqual(formatForPress(count: 4, capsLockOn: false, mode: .followLight, selection: "x", cycle: cycle), .snake)
        XCTAssertEqual(formatForPress(count: 5, capsLockOn: true, mode: .followLight, selection: "x", cycle: cycle), .title)
        XCTAssertNil(formatForPress(count: 2, capsLockOn: false, mode: .followLight, selection: "x", cycle: []))
    }

    func testPressMappingKeepOff() {
        XCTAssertEqual(formatForPress(count: 1, capsLockOn: true, mode: .keepOff, selection: "Hello", cycle: []), .upper)
        XCTAssertEqual(formatForPress(count: 1, capsLockOn: true, mode: .keepOff, selection: "HELLO", cycle: []), .lower)
        XCTAssertEqual(formatForPress(count: 1, capsLockOn: false, mode: .keepOff, selection: "123", cycle: []), .lower)
    }

    func testExamples() {
        XCTAssertEqual(CaseFormat.title.example, "The Quick Brown Fox")
        XCTAssertEqual(CaseFormat.camel.example, "theQuickBrownFox")
    }
}
