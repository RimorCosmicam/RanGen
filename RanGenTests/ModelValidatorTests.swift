import XCTest
@testable import RanGen

/// The drop-in folder is a user interface, so its validation needs to be
/// forgiving in the right ways and strict in the rest.
final class ModelValidatorTests: XCTestCase {

    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("RanGenTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    /// Builds a fake resource root. Only the *names* matter to the validator.
    private func makeModel(
        at url: URL,
        chunked: Bool = false,
        xl: Bool = false,
        vaeEncoder: Bool = true,
        omit: [String] = []
    ) throws {
        var directories = ["TextEncoder.mlmodelc", "VAEDecoder.mlmodelc"]
        directories += chunked ? ["UnetChunk1.mlmodelc", "UnetChunk2.mlmodelc"] : ["Unet.mlmodelc"]
        if xl { directories.append("TextEncoder2.mlmodelc") }
        if vaeEncoder { directories.append("VAEEncoder.mlmodelc") }

        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        for name in directories where !omit.contains(name) {
            let directory = url.appendingPathComponent(name, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try Data(repeating: 0, count: 2048)
                .write(to: directory.appendingPathComponent("weights.bin"))
        }
        for name in ["merges.txt", "vocab.json"] where !omit.contains(name) {
            try Data("x".utf8).write(to: url.appendingPathComponent(name))
        }
    }

    func testRecognisesAFlatModel() throws {
        let folder = root.appendingPathComponent("MyModel")
        try makeModel(at: folder)
        XCTAssertTrue(ModelValidator.isResourceRoot(folder))
        let model = ModelValidator.inspect(folder: folder)
        XCTAssertNotNil(model)
        XCTAssertFalse(model!.isXL)
        XCTAssertFalse(model!.isChunked)
        XCTAssertTrue(model!.hasVAEEncoder)
        XCTAssertEqual(model!.nativeSide, 512)
    }

    /// The forgiving bit: people unzip an archive and get nested folders.
    func testFindsResourcesNestedSeveralFoldersDeep() throws {
        let nested = root
            .appendingPathComponent("anything-v4")
            .appendingPathComponent("split_einsum")
            .appendingPathComponent("compiled")
        try makeModel(at: nested)
        let folder = root.appendingPathComponent("anything-v4")
        XCTAssertFalse(ModelValidator.isResourceRoot(folder))
        let model = ModelValidator.inspect(folder: folder)
        XCTAssertNotNil(model, "Nested resources should still be found")
        XCTAssertEqual(model?.resourcesURL.lastPathComponent, "compiled")
        XCTAssertEqual(model?.id, "anything-v4", "Identity is the dropped folder, not the nested one")
    }

    func testAcceptsAChunkedUnet() throws {
        let folder = root.appendingPathComponent("Chunked")
        try makeModel(at: folder, chunked: true)
        let model = ModelValidator.inspect(folder: folder)
        XCTAssertEqual(model?.isChunked, true)
    }

    func testDetectsSDXLBySecondTextEncoder() throws {
        let folder = root.appendingPathComponent("XL")
        try makeModel(at: folder, xl: true)
        let model = ModelValidator.inspect(folder: folder)
        XCTAssertEqual(model?.isXL, true)
        XCTAssertEqual(model?.nativeSide, 1024)
    }

    func testVAEEncoderIsOptional() throws {
        let folder = root.appendingPathComponent("NoEncoder")
        try makeModel(at: folder, vaeEncoder: false)
        let model = ModelValidator.inspect(folder: folder)
        XCTAssertNotNil(model)
        XCTAssertEqual(model?.hasVAEEncoder, false)
    }

    // MARK: - The strict bits

    func testRejectsMissingTokenizerFiles() throws {
        let folder = root.appendingPathComponent("NoVocab")
        try makeModel(at: folder, omit: ["vocab.json"])
        XCTAssertNil(ModelValidator.inspect(folder: folder))
    }

    func testRejectsMissingUnet() throws {
        let folder = root.appendingPathComponent("NoUnet")
        try makeModel(at: folder, omit: ["Unet.mlmodelc"])
        XCTAssertNil(ModelValidator.inspect(folder: folder))
    }

    func testRejectsPartiallyChunkedUnet() throws {
        let folder = root.appendingPathComponent("HalfChunked")
        try makeModel(at: folder, chunked: true, omit: ["UnetChunk2.mlmodelc"])
        XCTAssertNil(ModelValidator.inspect(folder: folder))
    }

    func testRejectsAnEmptyFolder() throws {
        let folder = root.appendingPathComponent("Empty")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        XCTAssertNil(ModelValidator.inspect(folder: folder))
    }

    func testDoesNotDescendIntoMLModelCDirectories() throws {
        // A .mlmodelc is never itself a resource root; walking into one would
        // be wasted work on a folder with thousands of weight files.
        let folder = root.appendingPathComponent("Trap")
        let trap = folder.appendingPathComponent("Something.mlmodelc")
        try makeModel(at: trap)
        XCTAssertNil(ModelValidator.findResourceRoot(in: folder))
    }

    func testDirectorySizeCountsFileBytes() throws {
        let folder = root.appendingPathComponent("Sized")
        try makeModel(at: folder)
        XCTAssertGreaterThan(ModelValidator.directorySize(folder), 2048)
    }

    func testPrettifyTidiesRepoNames() {
        XCTAssertEqual(
            ModelValidator.prettify("coreml-stable-diffusion-2-1-base"),
            "SD 2 1 base"
        )
    }
}
