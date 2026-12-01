import Foundation
import XCTest
@testable import RanGen

/// Step-distilled models need settings an order of magnitude apart from a base
/// model, and nothing inside a Core ML bundle records which kind you have.
final class DistillationTests: XCTestCase {

    func testDetectsTurboFromTheFolderName() {
        XCTAssertEqual(Distillation.detect(from: "sd-turbo-384-6bit"), .turbo)
        XCTAssertEqual(Distillation.detect(from: "coreml-SD-Turbo-palettized"), .turbo)
        XCTAssertEqual(Distillation.detect(from: "SDXL_TURBO"), .turbo)
    }

    func testDetectsLCM() {
        XCTAssertEqual(Distillation.detect(from: "coreml-dreamshaper-8-lcm-6bit"), .lcm)
        XCTAssertEqual(Distillation.detect(from: "DreamShaper-8-LCM"), .lcm)
    }

    func testBaseModelsAreNotDistilled() {
        XCTAssertEqual(Distillation.detect(from: "coreml-stable-diffusion-2-1-base-palettized"), .none)
        XCTAssertEqual(Distillation.detect(from: "anything-v4"), .none)
    }

    /// Turbo's whole trick is no classifier-free guidance. Leaving guidance on
    /// is what makes a Turbo model look burnt.
    func testTurboRunsFewStepsWithNoGuidance() {
        XCTAssertEqual(Distillation.turbo.steps, 2)
        XCTAssertEqual(Distillation.turbo.guidance, 0)
    }

    func testBaseRunsManyStepsWithGuidance() {
        XCTAssertEqual(Distillation.none.steps, 25)
        XCTAssertGreaterThan(Distillation.none.guidance, 5)
    }

    func testTurboIsDramaticallyFewerStepsThanBase() {
        XCTAssertLessThan(Distillation.turbo.steps * 5, Distillation.none.steps)
    }

    /// Apple's pipeline ships no LCM scheduler, so an LCM model is driven by a
    /// solver it wasn't distilled for. The app has to say so.
    func testLCMCarriesAWarning() {
        let warning = Distillation.lcm.warning
        XCTAssertNotNil(warning)
        XCTAssertTrue(warning!.lowercased().contains("lcm"))
    }

    func testTurboCarriesItsCaveatToo() {
        XCTAssertNotNil(Distillation.turbo.warning)
    }

    func testBaseModelsNeedNoWarning() {
        XCTAssertNil(Distillation.none.warning)
    }
}

/// Reading the converted resolution out of a model instead of assuming 512.
final class NativeSizeTests: XCTestCase {

    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("RanGenSize-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    /// Core ML writes a JSON *array* at the root, and the shape as a *string*.
    /// Both are easy to guess wrong, and both fail silently when you do.
    private func writeMetadata(_ shape: String, unet: String = "Unet.mlmodelc") throws {
        let directory = root.appendingPathComponent(unet, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let json = """
        [{"inputSchema":[
          {"name":"sample","shape":"\(shape)","type":"MultiArray"},
          {"name":"timestep","shape":"[1]","type":"MultiArray"}
        ]}]
        """
        try Data(json.utf8).write(to: directory.appendingPathComponent("metadata.json"))
    }

    func testReads384FromA48Latent() throws {
        try writeMetadata("[1, 4, 48, 48]")
        let size = ModelValidator.nativeSize(resourcesAt: root)
        XCTAssertEqual(size?.width, 384)
        XCTAssertEqual(size?.height, 384)
    }

    func testReads512FromA64Latent() throws {
        try writeMetadata("[1, 4, 64, 64]")
        XCTAssertEqual(ModelValidator.nativeSize(resourcesAt: root)?.width, 512)
    }

    func testReadsANonSquareConversion() throws {
        // 96 x 64 latent = 768 tall, 512 wide — a portrait model.
        try writeMetadata("[1, 4, 96, 64]")
        let size = ModelValidator.nativeSize(resourcesAt: root)
        XCTAssertEqual(size?.height, 768)
        XCTAssertEqual(size?.width, 512)
    }

    func testFallsBackToChunkedUnet() throws {
        try writeMetadata("[1, 4, 64, 64]", unet: "UnetChunk1.mlmodelc")
        XCTAssertEqual(ModelValidator.nativeSize(resourcesAt: root)?.width, 512)
    }

    func testMissingMetadataIsNil() {
        XCTAssertNil(ModelValidator.nativeSize(resourcesAt: root))
    }

    func testMalformedMetadataIsNil() throws {
        let directory = root.appendingPathComponent("Unet.mlmodelc", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: directory.appendingPathComponent("metadata.json"))
        XCTAssertNil(ModelValidator.nativeSize(resourcesAt: root))
    }

    func testShapeWithTooFewDimensionsIsNil() throws {
        try writeMetadata("[1, 4]")
        XCTAssertNil(ModelValidator.nativeSize(resourcesAt: root))
    }
}
