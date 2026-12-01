import CoreGraphics
import UIKit
import XCTest
@testable import RanGen

final class ImageUpscalerTests: XCTestCase {

    private func solid(side: Int) throws -> CGImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: side, height: side), format: format
        )
        let image = renderer.image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        }
        return try XCTUnwrap(image.cgImage)
    }

    func testDoublesBothDimensions() throws {
        let source = try solid(side: 64)
        let result = ImageUpscaler.upscaled(source, factor: 2)
        XCTAssertEqual(result.width, 128)
        XCTAssertEqual(result.height, 128)
    }

    func testFactorOneIsAPassThrough() throws {
        let source = try solid(side: 64)
        let result = ImageUpscaler.upscaled(source, factor: 1)
        XCTAssertEqual(result.width, 64)
        XCTAssertEqual(result.height, 64)
    }

    /// A nonsense factor must not destroy the image the user just waited for.
    func testNonPositiveFactorsReturnTheOriginal() throws {
        let source = try solid(side: 32)
        for factor in [0, -1, -8] {
            XCTAssertEqual(ImageUpscaler.upscaled(source, factor: factor).width, 32)
        }
    }

    func testAspectRatioIsPreservedForNonSquareImages() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 80, height: 40), format: format)
        let source = try XCTUnwrap(renderer.image { context in
            UIColor.systemPink.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 80, height: 40))
        }.cgImage)

        let result = ImageUpscaler.upscaled(source, factor: 2)
        XCTAssertEqual(result.width, 160)
        XCTAssertEqual(result.height, 80)
    }

    func testOfferedFactorsAreLabelledAgainstTheNativeSize() {
        XCTAssertTrue(ImageUpscaler.factors.contains(1))
        XCTAssertTrue(ImageUpscaler.factors.contains(2))
        XCTAssertEqual(ImageUpscaler.label(for: 1, nativeSide: 512), "Native (512px)")
        XCTAssertEqual(ImageUpscaler.label(for: 2, nativeSide: 512), "2× — 1024px")
    }

    func testProceduralFloorIsAboveTheOldSmudgeThreshold() {
        // The floor is a guard, not the output size — but it should still be
        // a size a person would accept seeing.
        XCTAssertGreaterThanOrEqual(ProceduralGenerator.minimumSide, 512)
    }
}
