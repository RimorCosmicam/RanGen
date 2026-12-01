import UIKit
import XCTest
@testable import RanGen

/// The offline engine is the one place determinism can be checked end to end,
/// all the way to pixels.
final class ProceduralGeneratorTests: XCTestCase {

    private func png(prompt: String, seed: UInt64, side: Int = 96) throws -> Data {
        let image = try XCTUnwrap(ProceduralGenerator.draw(prompt: prompt, seed: seed, side: side))
        return try XCTUnwrap(UIImage(cgImage: image).pngData())
    }

    func testSamePromptAndSeedDrawTheSamePixels() throws {
        let first = try png(prompt: "lavender anime girl at a rooftop", seed: 777)
        let second = try png(prompt: "lavender anime girl at a rooftop", seed: 777)
        XCTAssertEqual(first, second)
    }

    func testNewSeedChangesTheImage() throws {
        let first = try png(prompt: "lavender anime girl at a rooftop", seed: 1)
        let second = try png(prompt: "lavender anime girl at a rooftop", seed: 2)
        XCTAssertNotEqual(first, second)
    }

    func testNewPromptChangesTheImage() throws {
        let first = try png(prompt: "a quiet harbour", seed: 5)
        let second = try png(prompt: "a loud harbour", seed: 5)
        XCTAssertNotEqual(first, second)
    }

    func testProducesRequestedSize() throws {
        let image = try XCTUnwrap(ProceduralGenerator.draw(prompt: "x", seed: 1, side: 128))
        XCTAssertEqual(image.width, 128)
        XCTAssertEqual(image.height, 128)
    }

    func testHandlesEmptyPrompt() throws {
        XCTAssertNoThrow(try png(prompt: "", seed: 0))
    }

    func testGenerateHonoursASizeAtOrAboveTheFloor() async throws {
        let generator = ProceduralGenerator()
        let side = ProceduralGenerator.minimumSide + 64
        let request = GenerationRequest(prompt: "a test", seed: 1234, side: side)
        let sawProgress = SendableFlag()
        let image = try await generator.generate(request) { _ in sawProgress.set() }
        XCTAssertEqual(image.width, side)
        XCTAssertTrue(sawProgress.value)
    }

    /// `generate` raises an undersized request to `minimumSide` instead of
    /// drawing a smudge. Asserted explicitly, because an undocumented clamp
    /// is indistinguishable from a bug.
    func testGenerateRaisesAnUndersizedRequestToTheFloor() async throws {
        let generator = ProceduralGenerator()
        let request = GenerationRequest(prompt: "a test", seed: 1234, side: 16)
        let image = try await generator.generate(request) { _ in }
        XCTAssertEqual(image.width, ProceduralGenerator.minimumSide)
    }

    func testGenerateIsDeterministicThroughThePublicAPI() async throws {
        let generator = ProceduralGenerator()
        let request = GenerationRequest(prompt: "repeatable", seed: 42, side: ProceduralGenerator.minimumSide)
        let a = try await generator.generate(request) { _ in }
        let b = try await generator.generate(request) { _ in }
        XCTAssertEqual(UIImage(cgImage: a).pngData(), UIImage(cgImage: b).pngData())
    }

    func testEnginesDeclareSeedSupportHonestly() {
        XCTAssertTrue(Engine.coreML.supportsSeed)
        XCTAssertTrue(Engine.procedural.supportsSeed)
        XCTAssertFalse(Engine.applePlayground.supportsSeed)
        XCTAssertFalse(Engine.applePlayground.isHeadless)
        XCTAssertTrue(Engine.procedural.isHeadless)
    }

    func testEveryEngineHasPresentableCopy() {
        for engine in Engine.allCases {
            XCTAssertFalse(engine.title.isEmpty)
            XCTAssertFalse(engine.subtitle.isEmpty)
            XCTAssertFalse(engine.systemImage.isEmpty)
        }
    }
}


/// A progress callback is `@Sendable`, so it can't mutate a captured local.
/// This is the smallest thing that can record "it fired" from inside one.
private final class SendableFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var flag = false

    func set() {
        lock.lock(); flag = true; lock.unlock()
    }

    var value: Bool {
        lock.lock(); defer { lock.unlock() }; return flag
    }
}
