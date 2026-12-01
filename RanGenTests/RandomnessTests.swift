import XCTest
@testable import RanGen

/// The determinism guarantees everything else rests on.
final class RandomnessTests: XCTestCase {

    func testSameSeedProducesSameSequence() {
        var a = SplitMix64(seed: 12345)
        var b = SplitMix64(seed: 12345)
        let first = (0..<64).map { _ in a.next() }
        let second = (0..<64).map { _ in b.next() }
        XCTAssertEqual(first, second)
    }

    func testDifferentSeedsDiverge() {
        var a = SplitMix64(seed: 1)
        var b = SplitMix64(seed: 2)
        let first = (0..<32).map { _ in a.next() }
        let second = (0..<32).map { _ in b.next() }
        XCTAssertNotEqual(first, second)
    }

    func testSequenceDoesNotImmediatelyRepeat() {
        var generator = SplitMix64(seed: 99)
        let values = (0..<1000).map { _ in generator.next() }
        XCTAssertEqual(Set(values).count, values.count, "SplitMix64 should not collide within 1000 draws")
    }

    /// The whole reason the app doesn't use `Hasher`: this must hold across
    /// processes, not just within one.
    func testStableHashIsPinnedToKnownValues() {
        // FNV-1a 64-bit reference values.
        XCTAssertEqual(stableHash(""), 0xcbf2_9ce4_8422_2325)
        XCTAssertEqual(stableHash("a"), 0xaf63_dc4c_8601_ec8c)
        XCTAssertEqual(stableHash("foobar"), 0x8594_4171_f739_67e8)
    }

    func testStableHashDiffersByInput() {
        XCTAssertNotEqual(stableHash("anime girl"), stableHash("anime  girl"))
    }

    func testSeedCodeRoundTrips() {
        let seed: UInt64 = 0x7F3A_91C4_0000_0000
        let code = seed.seedCode
        XCTAssertEqual(code, "7F3A-91C4")
        // The short code is lossy by design, so parse a full-width code.
        let full = String(format: "%016llX", seed)
        XCTAssertEqual(UInt64(seedCode: full), seed)
    }

    func testSeedCodeRejectsNonsense() {
        XCTAssertNil(UInt64(seedCode: ""))
        XCTAssertNil(UInt64(seedCode: "zzzz"))
        XCTAssertNotNil(UInt64(seedCode: "beef"))
    }

    func testSeededPickIsDeterministicAndInRange() {
        let options = ["a", "b", "c", "d", "e"]
        var first = SplitMix64(seed: 7)
        var second = SplitMix64(seed: 7)
        for _ in 0..<50 {
            let left = options.seededPick(using: &first)
            let right = options.seededPick(using: &second)
            XCTAssertEqual(left, right)
            XCTAssertTrue(options.contains(left!))
        }
    }

    func testSeededPickOnEmptyArrayIsNil() {
        var generator = SplitMix64(seed: 1)
        let empty: [String] = []
        XCTAssertNil(empty.seededPick(using: &generator))
    }
}
