import XCTest
@testable import RanGen

/// The on-device model can't be driven in CI, but its output *parser* can —
/// and that's where the brittleness actually lives.
@MainActor
final class OptionInventorTests: XCTestCase {

    func testParsesPlainLines() {
        let raw = "jet black\nplatinum blonde\nsea green"
        let result = OptionInventor.parseList(raw, excluding: [], limit: 10)
        XCTAssertEqual(result, ["jet black", "platinum blonde", "sea green"])
    }

    func testStripsNumberingAndBullets() {
        let raw = """
        1. jet black
        2) platinum blonde
        - sea green
        * copper red
        • ash brown
        """
        let result = OptionInventor.parseList(raw, excluding: [], limit: 10)
        XCTAssertEqual(result, ["jet black", "platinum blonde", "sea green", "copper red", "ash brown"])
    }

    func testStripsSurroundingQuotes() {
        let raw = "\"jet black\"\n'sea green'\n“copper red”"
        let result = OptionInventor.parseList(raw, excluding: [], limit: 10)
        XCTAssertEqual(result, ["jet black", "sea green", "copper red"])
    }

    func testDropsHeadingsAndProse() {
        let raw = """
        Here are some options:
        jet black
        This is a much longer sentence that reads like commentary rather than an option
        sea green
        """
        let result = OptionInventor.parseList(raw, excluding: [], limit: 10)
        XCTAssertEqual(result, ["jet black", "sea green"])
    }

    func testExcludesExistingOptionsCaseAndPunctuationInsensitively() {
        let raw = "Jet Black\njet-black\nsea green"
        let result = OptionInventor.parseList(raw, excluding: ["jet black"], limit: 10)
        XCTAssertEqual(result, ["sea green"])
    }

    func testDeduplicatesWithinOneReply() {
        let raw = "sea green\nSea Green\nsea  green\ncopper red"
        let result = OptionInventor.parseList(raw, excluding: [], limit: 10)
        XCTAssertEqual(result, ["sea green", "copper red"])
    }

    func testRespectsTheLimit() {
        let raw = (1...50).map { "option number \($0)" }.joined(separator: "\n")
        XCTAssertEqual(OptionInventor.parseList(raw, excluding: [], limit: 5).count, 5)
    }

    func testEmptyAndWhitespaceRepliesYieldNothing() {
        XCTAssertTrue(OptionInventor.parseList("", excluding: [], limit: 5).isEmpty)
        XCTAssertTrue(OptionInventor.parseList("\n\n   \n", excluding: [], limit: 5).isEmpty)
    }

    func testStatusIsAlwaysExplainable() {
        // Whatever the device supports, the UI must have something to show.
        XCTAssertFalse(OptionInventor.status.explanation.isEmpty)
    }
}
