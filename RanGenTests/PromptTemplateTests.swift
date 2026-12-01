import XCTest
@testable import RanGen

final class PromptTemplateTests: XCTestCase {

    func testParsesNamedSlots() {
        let template = PromptTemplate("<hair color> anime girl at the <place>")
        XCTAssertEqual(template.slotNames, ["hair color", "place"])
    }

    func testParsesInlineOptions() {
        let template = PromptTemplate("a sky at <dawn|dusk|midnight>")
        XCTAssertEqual(template.slotNames, ["dawn|dusk|midnight"])
        XCTAssertEqual(template.inlineOptions(for: "dawn|dusk|midnight"), ["dawn", "dusk", "midnight"])
    }

    func testInlineOptionsAreTrimmedAndEmptiesDropped() {
        let template = PromptTemplate("<  a |  b  ||c >")
        let name = template.slotNames[0]
        XCTAssertEqual(template.inlineOptions(for: name), ["a", "b", "c"])
    }

    func testRepeatedSlotIsOneSlot() {
        let template = PromptTemplate("<mood> and more <mood>")
        XCTAssertEqual(template.slotNames, ["mood"])
    }

    func testRepeatedSlotRendersTheSameValueTwice() {
        let template = PromptTemplate("<mood> then <mood>")
        XCTAssertEqual(template.render(values: ["mood": "wistful"]), "wistful then wistful")
    }

    // MARK: - Malformed input must never break the parse

    func testUnclosedBracketIsLiteral() {
        let template = PromptTemplate("2 < 3 and nothing else")
        XCTAssertTrue(template.slotNames.isEmpty)
        XCTAssertEqual(template.render(values: [:]), "2 < 3 and nothing else")
    }

    func testEmptyBracketsAreLiteral() {
        let template = PromptTemplate("a <> b")
        XCTAssertTrue(template.slotNames.isEmpty)
    }

    func testNewlineInsideBracketsIsNotASlot() {
        let template = PromptTemplate("a <br\noken> b")
        XCTAssertTrue(template.slotNames.isEmpty)
    }

    func testNestedOpenBracketDoesNotSwallowTheRest() {
        let template = PromptTemplate("<a <mood>")
        XCTAssertEqual(template.slotNames, ["mood"])
    }

    func testNoSlotsIsDetected() {
        XCTAssertFalse(PromptTemplate("just text").hasSlots)
        XCTAssertTrue(PromptTemplate("<mood>").hasSlots)
    }

    // MARK: - Rendering

    func testUnfilledSlotFallsBackToItsName() {
        let template = PromptTemplate("a <mood> day")
        XCTAssertEqual(template.render(values: [:]), "a mood day")
    }

    func testTidyCollapsesSeams() {
        XCTAssertEqual(PromptTemplate.tidy("a,  , b"), "a, b")
        XCTAssertEqual(PromptTemplate.tidy("a  b"), "a b")
        XCTAssertEqual(PromptTemplate.tidy("word ,next"), "word,next")
        XCTAssertEqual(PromptTemplate.tidy("  , trimmed ,  "), "trimmed")
    }

    func testEveryPresetTemplateParsesToKnownSlots() {
        for preset in TemplatePresets.all {
            let template = PromptTemplate(preset)
            XCTAssertFalse(template.slotNames.isEmpty, "Preset has no slots: \(preset)")
            for name in template.slotNames {
                XCTAssertFalse(
                    SlotCatalog.options(for: name).isEmpty,
                    "Preset slot <\(name)> has no built-in options, so it would ship empty"
                )
            }
        }
    }
}
