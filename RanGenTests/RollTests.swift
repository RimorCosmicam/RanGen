import XCTest
@testable import RanGen

/// The behaviour that makes the three result actions meaningfully different.
final class RollTests: XCTestCase {

    private func slots(for template: PromptTemplate) -> [Slot] {
        template.slotNames.map {
            Slot.make(name: $0, inlineOptions: template.inlineOptions(for: $0))
        }
    }

    func testSameSeedsProduceIdenticalRolls() {
        let template = PromptTemplate("<hair color> girl at <place>, <mood>")
        let built = slots(for: template)
        let first = GenerationSpec.roll(template: template, slots: built, optionsSeed: 42, imageSeed: 7)
        let second = GenerationSpec.roll(template: template, slots: built, optionsSeed: 42, imageSeed: 7)
        XCTAssertEqual(first, second)
        XCTAssertEqual(first.prompt, second.prompt)
    }

    /// "Regenerate changing the seed but the same prompt" — the image seed must
    /// have no influence at all on which options get chosen.
    func testImageSeedDoesNotAffectTheResolvedPrompt() {
        let template = PromptTemplate("<hair color> girl at <place>, <mood>, <lighting>")
        let built = slots(for: template)
        let a = GenerationSpec.roll(template: template, slots: built, optionsSeed: 42, imageSeed: 1)
        let b = GenerationSpec.roll(template: template, slots: built, optionsSeed: 42, imageSeed: 999_999)
        XCTAssertEqual(a.prompt, b.prompt)
        XCTAssertEqual(a.values, b.values)
        XCTAssertNotEqual(a.imageSeed, b.imageSeed)
    }

    /// "Generate using a new random option combo" — a new options seed really
    /// does land on a different combination.
    func testOptionsSeedChangesTheCombination() {
        let template = PromptTemplate("<hair color> girl at <place>, <mood>, <lighting>, <art style>")
        let built = slots(for: template)
        var distinct = Set<String>()
        for seed in UInt64(0)..<40 {
            distinct.insert(
                GenerationSpec.roll(template: template, slots: built, optionsSeed: seed, imageSeed: 0).prompt
            )
        }
        XCTAssertGreaterThan(distinct.count, 30, "40 option seeds should give many distinct prompts")
    }

    /// The template text is mixed into the random stream, so reusing a seed on
    /// a different template gives a genuinely new roll rather than carrying
    /// the old values across.
    ///
    /// Checked across many seeds rather than one: two templates sharing slots
    /// can legitimately agree on a single seed by chance, and a test that
    /// hinges on one lucky draw isn't testing anything.
    func testSameSeedOnDifferentTemplatesDiverges() {
        let first = PromptTemplate("<mood> at <place>")
        let second = PromptTemplate("<place> in a <mood> way")
        var divergences = 0
        for seed in UInt64(0)..<25 {
            let a = GenerationSpec.roll(
                template: first, slots: slots(for: first), optionsSeed: seed, imageSeed: 0
            )
            let b = GenerationSpec.roll(
                template: second, slots: slots(for: second), optionsSeed: seed, imageSeed: 0
            )
            if a.values != b.values { divergences += 1 }
        }
        XCTAssertGreaterThan(divergences, 20)
    }

    /// Regression test. A pinned slot used to skip its draw from the random
    /// stream, which silently shifted every slot after it — so pinning one
    /// option scrambled all the others. A pinned slot must still consume
    /// exactly one value.
    func testPinningOneSlotDoesNotDisturbTheOthers() {
        let template = PromptTemplate("<hair color> girl at <place>, <mood>, <lighting>")
        var built = slots(for: template)

        let before = GenerationSpec.roll(
            template: template, slots: built, optionsSeed: 2024, imageSeed: 0
        )

        // Pin the FIRST slot — the worst case, since everything follows it.
        let pinIndex = built.firstIndex { $0.name == "hair color" }!
        built[pinIndex].choice = .pinned("jet black")

        let after = GenerationSpec.roll(
            template: template, slots: built, optionsSeed: 2024, imageSeed: 0
        )

        XCTAssertEqual(after.values["hair color"], "jet black")
        for untouched in ["place", "mood", "lighting"] {
            XCTAssertEqual(
                before.values[untouched], after.values[untouched],
                "Pinning <hair color> changed what <\(untouched)> rolled"
            )
        }
    }

    func testPinnedValueSurvivesEveryReroll() {
        let template = PromptTemplate("<hair color> girl at <place>")
        var built = slots(for: template)
        built[built.firstIndex { $0.name == "place" }!].choice = .pinned("a rooftop above a sleeping city")

        for seed in UInt64(0)..<25 {
            let spec = GenerationSpec.roll(template: template, slots: built, optionsSeed: seed, imageSeed: seed)
            XCTAssertEqual(spec.values["place"], "a rooftop above a sleeping city")
        }
    }

    func testEmptySlotYieldsNoValueButStillRenders() {
        let template = PromptTemplate("a <not a real category name> thing")
        let built = slots(for: template)
        XCTAssertEqual(built.first?.source, .empty)
        let spec = GenerationSpec.roll(template: template, slots: built, optionsSeed: 1, imageSeed: 1)
        XCTAssertNil(spec.values["not a real category name"])
        XCTAssertEqual(spec.prompt, "a not a real category name thing")
    }

    func testEmptySlotDoesNotDisturbLaterSlots() {
        let withEmpty = PromptTemplate("<nonsense slot name>, <place>, <mood>")
        let withoutPin = slots(for: withEmpty)
        let a = GenerationSpec.roll(template: withEmpty, slots: withoutPin, optionsSeed: 11, imageSeed: 0)

        var pinned = withoutPin
        pinned[0].choice = .pinned("anything")
        let b = GenerationSpec.roll(template: withEmpty, slots: pinned, optionsSeed: 11, imageSeed: 0)

        XCTAssertEqual(a.values["place"], b.values["place"])
        XCTAssertEqual(a.values["mood"], b.values["mood"])
    }

    func testInlineSlotsResolveToTheirOwnOptions() {
        let template = PromptTemplate("sky at <dawn|dusk|midnight>")
        let built = slots(for: template)
        XCTAssertEqual(built.first?.source, .inline)
        for seed in UInt64(0)..<30 {
            let spec = GenerationSpec.roll(template: template, slots: built, optionsSeed: seed, imageSeed: 0)
            XCTAssertTrue(["dawn", "dusk", "midnight"].contains(spec.values["dawn|dusk|midnight"]!))
        }
    }

    func testSpecIsCodableRoundTrip() throws {
        let template = PromptTemplate(TemplatePresets.default)
        let spec = GenerationSpec.roll(
            template: template, slots: slots(for: template), optionsSeed: 77, imageSeed: 88
        )
        let data = try JSONEncoder().encode(spec)
        let decoded = try JSONDecoder().decode(GenerationSpec.self, from: data)
        XCTAssertEqual(spec, decoded)
    }

    func testSlotChoiceIsCodable() throws {
        let slot = Slot(name: "mood", options: ["a", "b"], source: .custom, choice: .pinned("a"))
        let data = try JSONEncoder().encode(slot)
        let decoded = try JSONDecoder().decode(Slot.self, from: data)
        XCTAssertEqual(decoded.choice.pinnedValue, "a")
        XCTAssertEqual(decoded, slot)
    }
}
