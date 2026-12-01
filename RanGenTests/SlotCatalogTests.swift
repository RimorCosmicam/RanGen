import XCTest
@testable import RanGen

/// Guards the shipped option lists. A catalog is content, and content rots —
/// these are the checks that keep it honest.
final class SlotCatalogTests: XCTestCase {

    func testNoListIsEmpty() {
        for (key, options) in SlotCatalog.lists {
            XCTAssertFalse(options.isEmpty, "Catalog list '\(key)' is empty")
        }
    }

    func testEveryListHasEnoughVariety() {
        for (key, options) in SlotCatalog.lists {
            XCTAssertGreaterThanOrEqual(
                options.count, 8,
                "Catalog list '\(key)' has only \(options.count) options — too few to feel random"
            )
        }
    }

    func testNoDuplicatesWithinAList() {
        for (key, options) in SlotCatalog.lists {
            let normalized = options.map { $0.lowercased() }
            XCTAssertEqual(
                Set(normalized).count, normalized.count,
                "Catalog list '\(key)' contains duplicates"
            )
        }
    }

    func testNoOptionIsBlankOrPadded() {
        for (key, options) in SlotCatalog.lists {
            for option in options {
                XCTAssertFalse(option.isEmpty, "Blank option in '\(key)'")
                XCTAssertEqual(
                    option, option.trimmingCharacters(in: .whitespacesAndNewlines),
                    "Option '\(option)' in '\(key)' has stray whitespace"
                )
            }
        }
    }

    func testOptionsContainNoTemplateSyntax() {
        // An option containing "<" or "|" would be re-parsed as a slot and
        // produce nonsense.
        for (key, options) in SlotCatalog.lists {
            for option in options {
                XCTAssertFalse(option.contains("<"), "Option '\(option)' in '\(key)' contains '<'")
                XCTAssertFalse(option.contains("|"), "Option '\(option)' in '\(key)' contains '|'")
            }
        }
    }

    // MARK: - Lookup

    func testNormalizeHandlesCaseSpacingAndSeparators() {
        XCTAssertEqual(SlotCatalog.normalize("  Hair   Color "), "hair color")
        XCTAssertEqual(SlotCatalog.normalize("hair_color"), "hair color")
        XCTAssertEqual(SlotCatalog.normalize("HAIR-COLOR"), "hair color")
    }

    func testSynonymsResolve() {
        XCTAssertEqual(SlotCatalog.canonicalKey(for: "clothing"), "outfit")
        XCTAssertEqual(SlotCatalog.canonicalKey(for: "clothes"), "outfit")
        XCTAssertEqual(SlotCatalog.canonicalKey(for: "cloth"), "fabric")
        XCTAssertEqual(SlotCatalog.canonicalKey(for: "location"), "place")
        XCTAssertEqual(SlotCatalog.canonicalKey(for: "palette"), "color palette")
        XCTAssertEqual(SlotCatalog.canonicalKey(for: "colour palette"), "color palette")
        XCTAssertEqual(SlotCatalog.canonicalKey(for: "angle"), "camera angle")
        XCTAssertEqual(SlotCatalog.canonicalKey(for: "vibe"), "mood")
    }

    func testPluralsResolve() {
        XCTAssertEqual(SlotCatalog.canonicalKey(for: "places"), "place")
        XCTAssertEqual(SlotCatalog.canonicalKey(for: "moods"), "mood")
        XCTAssertEqual(SlotCatalog.canonicalKey(for: "poses"), "pose")
    }

    func testUnknownSlotResolvesToNothing() {
        XCTAssertNil(SlotCatalog.canonicalKey(for: "zorblatt frequency"))
        XCTAssertTrue(SlotCatalog.options(for: "zorblatt frequency").isEmpty)
    }

    func testEverySynonymPointsAtARealList() {
        for (synonym, target) in SlotCatalog.synonyms {
            XCTAssertNotNil(
                SlotCatalog.lists[target],
                "Synonym '\(synonym)' points at missing list '\(target)'"
            )
        }
    }

    func testSynonymsDoNotShadowRealKeys() {
        for synonym in SlotCatalog.synonyms.keys {
            XCTAssertNil(
                SlotCatalog.lists[synonym],
                "'\(synonym)' is both a real list and a synonym — the synonym can never fire"
            )
        }
    }

    func testSlotMakePrefersInlineThenCatalogThenEmpty() {
        XCTAssertEqual(Slot.make(name: "mood", inlineOptions: ["x"]).source, .inline)
        XCTAssertEqual(Slot.make(name: "mood", inlineOptions: []).source, .catalog)
        XCTAssertEqual(Slot.make(name: "wat", inlineOptions: []).source, .empty)
    }

    func testCatalogIsSubstantial() {
        XCTAssertGreaterThan(SlotCatalog.allKeys.count, 25)
        XCTAssertGreaterThan(SlotCatalog.totalOptionCount, 500)
    }
}
