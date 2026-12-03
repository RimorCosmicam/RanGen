import CoreGraphics
import XCTest
@testable import RanGen

/// Preview frames must come from the latents alone — loading the VAE beside
/// an SDXL U-Net is what got the app killed.
final class LatentPreviewTests: XCTestCase {

    func testZeroLatentIsMidGreyForSD() {
        let pixels = LatentPreview.rgba(latent: [Float](repeating: 0, count: 4 * 2 * 3),
                                        height: 2, width: 3, family: LatentPreview.sd)
        XCTAssertEqual(pixels?.count, 2 * 3 * 4)
        // No bias on SD, so 0 maps to the middle of the range.
        XCTAssertEqual(pixels?[0], 128)
        XCTAssertEqual(pixels?[1], 128)
        XCTAssertEqual(pixels?[2], 128)
        XCTAssertEqual(pixels?[3], 255)
    }

    func testSDXLBiasShiftsZeroLatent() {
        let pixels = LatentPreview.rgba(latent: [Float](repeating: 0, count: 4),
                                        height: 1, width: 1, family: LatentPreview.sdxl)!
        // Red bias is positive, green negative.
        XCTAssertGreaterThan(pixels[0], 128)
        XCTAssertLessThan(pixels[1], 128)
    }

    /// Channel-major layout: the first `plane` values are channel 0.
    func testReadsChannelMajorLayout() {
        // 1×2 image. Pixel 0 gets +2 on channel 0, pixel 1 gets nothing.
        let latent: [Float] = [2, 0,   0, 0,   0, 0,   0, 0]
        let pixels = LatentPreview.rgba(latent: latent, height: 1, width: 2, family: LatentPreview.sd)!
        XCTAssertGreaterThan(pixels[0], pixels[4], "only the first pixel should brighten")
    }

    func testClampsInsteadOfWrapping() {
        let pixels = LatentPreview.rgba(latent: [100, 100, 100, -100], height: 1, width: 1,
                                        family: LatentPreview.sd)!
        XCTAssertEqual(pixels[0], 255)
    }

    func testRejectsMismatchedSizes() {
        XCTAssertNil(LatentPreview.rgba(latent: [0, 0, 0], height: 1, width: 1, family: LatentPreview.sd))
        XCTAssertNil(LatentPreview.rgba(latent: [], height: 0, width: 0, family: LatentPreview.sd))
    }

    func testBuildsAnImageAtLatentResolution() {
        let image = LatentPreview.image(latent: [Float](repeating: 0.1, count: 4 * 128 * 128),
                                        height: 128, width: 128, isXL: true)
        XCTAssertEqual(image?.width, 128)
        XCTAssertEqual(image?.height, 128)
    }
}

/// A run iOS kills leaves its stage on disk; a run that ends normally doesn't.
final class RunBreadcrumbTests: XCTestCase {

    private var original: URL!

    override func setUp() {
        original = RunBreadcrumb.fileURL
        RunBreadcrumb.fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("breadcrumb-\(UUID().uuidString).txt")
    }

    override func tearDown() {
        RunBreadcrumb.clear()
        RunBreadcrumb.fileURL = original
    }

    func testInterruptedRunReportsItsLastStage() {
        RunBreadcrumb.mark("loading model")
        RunBreadcrumb.mark("denoising, step 2 of 5")
        XCTAssertEqual(RunBreadcrumb.takeInterrupted(), "denoising, step 2 of 5")
    }

    func testReportsOnlyOnce() {
        RunBreadcrumb.mark("decoding the finished image")
        _ = RunBreadcrumb.takeInterrupted()
        XCTAssertNil(RunBreadcrumb.takeInterrupted())
    }

    func testFinishedRunLeavesNothing() {
        RunBreadcrumb.mark("reading the prompt")
        RunBreadcrumb.clear()
        XCTAssertNil(RunBreadcrumb.takeInterrupted())
    }
}
