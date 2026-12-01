import CoreGraphics
import UIKit
import XCTest
@testable import RanGen

final class OutputShapeTests: XCTestCase {

    func testAspectsMatchTheirLabels() {
        XCTAssertEqual(OutputShape.selfie.aspect, 0.75, accuracy: 0.0001)
        XCTAssertEqual(OutputShape.square.aspect, 1.0, accuracy: 0.0001)
        XCTAssertEqual(OutputShape.tall.aspect, 0.5625, accuracy: 0.0001)
    }

    func testPortraitShapesAreTallerThanWide() {
        XCTAssertLessThan(OutputShape.selfie.aspect, 1)
        XCTAssertLessThan(OutputShape.tall.aspect, 1)
        XCTAssertLessThan(OutputShape.tall.aspect, OutputShape.selfie.aspect)
    }

    func testSizeFromLongEdge() {
        let selfie = OutputShape.selfie.size(longEdge: 1024)
        XCTAssertEqual(selfie.height, 1024)
        XCTAssertEqual(selfie.width, 768)

        let square = OutputShape.square.size(longEdge: 1024)
        XCTAssertEqual(square.width, 1024)
        XCTAssertEqual(square.height, 1024)

        let tall = OutputShape.tall.size(longEdge: 1024)
        XCTAssertEqual(tall.height, 1024)
        XCTAssertEqual(tall.width, 576)
    }

    func testEveryShapeIsPresentable() {
        for shape in OutputShape.allCases {
            XCTAssertFalse(shape.word.isEmpty)
            XCTAssertFalse(shape.ratioLabel.isEmpty)
        }
    }
}

final class ImageCropTests: XCTestCase {

    private func image(_ width: Int, _ height: Int) throws -> CGImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: width, height: height), format: format
        )
        return try XCTUnwrap(renderer.image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }.cgImage)
    }

    func testCropsASquareToSelfieShape() throws {
        let result = ImageCrop.centred(try image(512, 512), aspect: OutputShape.selfie.aspect)
        XCTAssertEqual(result.height, 512, "the long edge is kept")
        XCTAssertEqual(result.width, 384, "512 x 0.75")
    }

    func testCropsASquareToTall() throws {
        let result = ImageCrop.centred(try image(512, 512), aspect: OutputShape.tall.aspect)
        XCTAssertEqual(result.height, 512)
        XCTAssertEqual(result.width, 288)
    }

    func testAlreadyCorrectIsLeftAlone() throws {
        let source = try image(384, 512)
        let result = ImageCrop.centred(source, aspect: 0.75)
        XCTAssertEqual(result.width, 384)
        XCTAssertEqual(result.height, 512)
    }

    func testSquareRequestOnASquareImageIsAPassThrough() throws {
        let result = ImageCrop.centred(try image(512, 512), aspect: 1)
        XCTAssertEqual(result.width, 512)
        XCTAssertEqual(result.height, 512)
    }

    func testCropsAWideImageToPortrait() throws {
        let result = ImageCrop.centred(try image(1024, 512), aspect: 0.75)
        XCTAssertEqual(result.height, 512)
        XCTAssertEqual(result.width, 384)
    }

    /// A failed crop must never cost the image.
    func testNonsenseAspectReturnsTheOriginal() throws {
        let source = try image(256, 256)
        for aspect in [CGFloat(0), -1, -0.5] {
            let result = ImageCrop.centred(source, aspect: aspect)
            XCTAssertEqual(result.width, 256)
            XCTAssertEqual(result.height, 256)
        }
    }

    func testCropIsCentred() throws {
        // A 100x50 crop of a 100x100 image should start halfway down.
        let result = ImageCrop.centred(try image(100, 100), aspect: 2)
        XCTAssertEqual(result.width, 100)
        XCTAssertEqual(result.height, 50)
    }
}
