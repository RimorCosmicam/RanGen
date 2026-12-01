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

    func testDetectsLightning() {
        XCTAssertEqual(Distillation.detect(from: "realvisxl-v5-lightning-6bit"), .lightning)
        XCTAssertEqual(Distillation.detect(from: "coreml-sdxl-lightning-4step-ios"), .lightning)
    }

    /// Lightning keeps a little guidance and runs on Karras spacing; it is
    /// the only preset that changes the schedule.
    func testLightningKeepsSomeGuidanceOnKarras() {
        XCTAssertEqual(Distillation.lightning.steps, 5)
        XCTAssertGreaterThanOrEqual(Distillation.lightning.guidance, 1)
        XCTAssertTrue(Distillation.lightning.usesKarrasSpacing)
        XCTAssertFalse(Distillation.turbo.usesKarrasSpacing)
        XCTAssertFalse(Distillation.none.usesKarrasSpacing)
        XCTAssertNil(Distillation.lightning.warning)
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
    private func writeMetadata(
        _ shape: String,
        hidden: String? = nil,
        unet: String = "Unet.mlmodelc"
    ) throws {
        let directory = root.appendingPathComponent(unet, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let hiddenEntry = hidden.map {
            #"{"name":"encoder_hidden_states","shape":"\#($0)","type":"MultiArray"},"#
        } ?? ""
        let json = """
        [{"inputSchema":[
          \(hiddenEntry)
          {"name":"sample","shape":"\(shape)","type":"MultiArray"},
          {"name":"timestep","shape":"[1]","type":"MultiArray"}
        ]}]
        """
        try Data(json.utf8).write(to: directory.appendingPathComponent("metadata.json"))
    }

    // MARK: - Guidance capability
    //
    // Apple's pipeline concatenates the negative and positive embeddings when
    // guidanceScale >= 1.0, so a batch-one conversion fails outright with
    // "MultiArray shape (2 x 1024 x 1 x 77) does not match (1 x 1024 x 1 x 77)".
    // These are the real shapes, measured from both models.

    func testNormalModelReportsBatchTwo() throws {
        try writeMetadata("[2, 4, 64, 64]", hidden: "[2, 1024, 1, 77]")
        XCTAssertEqual(ModelValidator.unetBatchSize(resourcesAt: root), 2)
    }

    func testTurboModelReportsBatchOne() throws {
        try writeMetadata("[1, 4, 48, 48]", hidden: "[1, 1024, 1, 77]")
        XCTAssertEqual(ModelValidator.unetBatchSize(resourcesAt: root), 1)
    }

    /// The batch has to come from the hidden-states input when both are
    /// present — that is the one the error actually names.
    func testPrefersTheHiddenStatesInput() throws {
        try writeMetadata("[2, 4, 64, 64]", hidden: "[1, 1024, 1, 77]")
        XCTAssertEqual(ModelValidator.unetBatchSize(resourcesAt: root), 1)
    }

    func testFallsBackToSampleWhenHiddenStatesAreAbsent() throws {
        try writeMetadata("[1, 4, 48, 48]")
        XCTAssertEqual(ModelValidator.unetBatchSize(resourcesAt: root), 1)
    }

    func testUnreadableMetadataIsNil() {
        // Nil means "unknown", and an unknown model is assumed to support
        // guidance — the common case, and the one that was working already.
        XCTAssertNil(ModelValidator.unetBatchSize(resourcesAt: root))
    }

    func testBatchSizeDoesNotDisturbTheResolutionReading() throws {
        try writeMetadata("[2, 4, 64, 64]", hidden: "[2, 1024, 1, 77]")
        XCTAssertEqual(ModelValidator.nativeSize(resourcesAt: root)?.width, 512)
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

/// The safety net for when reading the model's batch dimension doesn't work:
/// Core ML's own rejection is recognised and the run is retried without
/// guidance, rather than dying with a shape mismatch the user can't act on.
@MainActor
final class GuidedBatchRejectionTests: XCTestCase {

    private struct Failure: LocalizedError {
        let text: String
        var errorDescription: String? { text }
    }

    func testRecognisesCoreMLsRejection() {
        let real = Failure(text: """
        MultiArray shape (2 x 1024 x 1 x 77) does not match the shape \
        (1 x 1024 x 1 x 77) specified in the model description
        """)
        XCTAssertTrue(Studio.isGuidedBatchRejection(real))
    }

    func testIgnoresUnrelatedFailures() {
        XCTAssertFalse(Studio.isGuidedBatchRejection(Failure(text: "Out of memory")))
        XCTAssertFalse(Studio.isGuidedBatchRejection(Failure(text: "The file doesn't exist")))
        XCTAssertFalse(Studio.isGuidedBatchRejection(GeneratorError.producedNoImage))
        XCTAssertFalse(Studio.isGuidedBatchRejection(GeneratorError.noModelInstalled))
    }

    /// A shape error that isn't about the guided batch must not trigger a
    /// pointless second attempt.
    func testIgnoresOtherShapeErrors() {
        XCTAssertFalse(Studio.isGuidedBatchRejection(
            Failure(text: "Tensor rank does not match the shape expected")
        ))
    }
}

/// What happens when the metadata the parser needs simply isn't there.
final class MissingMetadataFallbackTests: XCTestCase {

    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("RanGenFallback-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    /// Builds a valid model folder with NO metadata.json anywhere.
    private func makeModel(named name: String) throws -> URL {
        let folder = root.appendingPathComponent(name, isDirectory: true)
        for part in ["TextEncoder.mlmodelc", "VAEDecoder.mlmodelc", "Unet.mlmodelc"] {
            let directory = folder.appendingPathComponent(part, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try Data("x".utf8).write(to: directory.appendingPathComponent("weights.bin"))
        }
        for file in ["merges.txt", "vocab.json"] {
            try Data("x".utf8).write(to: folder.appendingPathComponent(file))
        }
        return folder
    }

    func testTurboWithoutMetadataStillDisablesGuidance() throws {
        let model = try XCTUnwrap(ModelValidator.inspect(folder: makeModel(named: "sd-turbo-384-6bit")))
        XCTAssertNil(ModelValidator.unetBatchSize(resourcesAt: model.resourcesURL))
        XCTAssertFalse(
            model.supportsGuidance,
            "with no metadata to read, the name is the only signal left"
        )
        XCTAssertEqual(model.guidanceEvidence, .inferredFromName)
        XCTAssertFalse(model.guidanceEvidence.isMeasured)
    }

    /// The evidence has to be distinguishable from a real reading, or a
    /// missing metadata file looks identical to a working one.
    func testEvidenceSaysWhereTheAnswerCameFrom() {
        XCTAssertTrue(GuidanceEvidence.measured(2).isMeasured)
        XCTAssertTrue(GuidanceEvidence.measured(2).label.contains("read"))
        XCTAssertTrue(GuidanceEvidence.inferredFromName.label.contains("no metadata"))
        XCTAssertTrue(GuidanceEvidence.assumed.label.contains("no metadata"))
    }

    func testMeasuredBatchDecidesGuidance() throws {
        // A real reading beats any inference from the name.
        XCTAssertTrue(GuidanceEvidence.measured(2).label.contains("batch 2"))
        XCTAssertTrue(GuidanceEvidence.measured(1).label.contains("batch 1"))
    }

    func testLCMWithoutMetadataAlsoDisablesGuidance() throws {
        let model = try XCTUnwrap(ModelValidator.inspect(folder: makeModel(named: "dreamshaper-8-lcm")))
        XCTAssertFalse(model.supportsGuidance)
    }

    /// A base model with no metadata must keep guidance — turning it off
    /// everywhere would quietly ruin every normal model's output.
    func testBaseModelWithoutMetadataKeepsGuidance() throws {
        let model = try XCTUnwrap(ModelValidator.inspect(folder: makeModel(named: "coreml-stable-diffusion-2-1-base")))
        XCTAssertTrue(model.supportsGuidance)
        XCTAssertEqual(model.guidanceEvidence, .assumed)
    }
}
