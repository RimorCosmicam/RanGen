import CoreGraphics
import XCTest
@testable import RanGen

/// The deck's gesture semantics. Getting these wrong means a swipe quietly
/// does the opposite of what the card said it would, which is the one failure
/// a swipe interface cannot survive.
final class VerdictTests: XCTestCase {

    private let threshold: CGFloat = 110

    private func verdict(_ dx: CGFloat, _ dy: CGFloat) -> Verdict? {
        Verdict.from(translation: CGSize(width: dx, height: dy), threshold: threshold)
    }

    // MARK: - Directions

    func testRightIsLikeAndReusesThePrompt() {
        XCTAssertEqual(verdict(200, 0), .reusePrompt)
    }

    func testLeftIsDislikeAndRerollsThePrompt() {
        XCTAssertEqual(verdict(-200, 0), .rerollPrompt)
    }

    func testUpIsSuperLikeAndSavesTheImage() {
        XCTAssertEqual(verdict(0, -300), .saveImage)
    }

    func testDownIsNotAVerdict() {
        // Nothing is mapped downward, so a downward drag must spring back
        // rather than silently doing something.
        XCTAssertNil(verdict(0, 300))
        XCTAssertNil(verdict(0, 900))
    }

    // MARK: - Thresholds

    func testShortDragsCommitNothing() {
        XCTAssertNil(verdict(0, 0))
        XCTAssertNil(verdict(109, 0))
        XCTAssertNil(verdict(-109, 0))
        XCTAssertNil(verdict(0, -109))
    }

    func testJustPastTheThresholdCommits() {
        XCTAssertEqual(verdict(111, 0), .reusePrompt)
        XCTAssertEqual(verdict(-111, 0), .rerollPrompt)
        XCTAssertEqual(verdict(0, -111), .saveImage)
    }

    // MARK: - Ambiguous drags

    func testUpwardWinsWhenItDominates() {
        // Travelling up and drifting right should still save, not like.
        XCTAssertEqual(verdict(130, -400), .saveImage)
        XCTAssertEqual(verdict(-130, -400), .saveImage)
    }

    func testSidewaysWinsWhenItDominates() {
        XCTAssertEqual(verdict(400, -130), .reusePrompt)
        XCTAssertEqual(verdict(-400, -130), .rerollPrompt)
    }

    func testDiagonalDownwardResolvesSideways() {
        // Down means nothing, so a down-right drag is still a like.
        XCTAssertEqual(verdict(300, 300), .reusePrompt)
        XCTAssertEqual(verdict(-300, 300), .rerollPrompt)
    }

    // MARK: - Preview

    func testThePreviewBadgeAppearsBeforeTheSwipeWouldCommit() {
        let small = CGSize(width: 40, height: 0)
        XCTAssertNil(
            Verdict.from(translation: small, threshold: threshold),
            "40pt must not commit"
        )
        XCTAssertEqual(
            Verdict.previewed(translation: small, threshold: threshold), .reusePrompt,
            "but the card should already be saying what it will do"
        )
    }

    func testThePreviewStillShowsNothingAtRest() {
        XCTAssertNil(Verdict.previewed(translation: .zero, threshold: threshold))
    }

    // MARK: - Semantics

    /// A super-like is a like that also keeps the card, exactly as in Tinder.
    func testSaveIsASupersetOfLike() {
        XCTAssertTrue(Verdict.saveImage.savesImage)
        XCTAssertFalse(Verdict.reusePrompt.savesImage)
        XCTAssertFalse(Verdict.rerollPrompt.savesImage)

        // Neither like nor super-like rolls new options: both keep the prompt.
        XCTAssertFalse(Verdict.saveImage.rollsNewCombo)
        XCTAssertFalse(Verdict.reusePrompt.rollsNewCombo)
        XCTAssertTrue(Verdict.rerollPrompt.rollsNewCombo)
    }

    func testEveryVerdictHasCopyAndAnExitDirection() {
        for verdict in Verdict.allCases {
            XCTAssertFalse(verdict.word.isEmpty)
            XCTAssertFalse(verdict.detail.isEmpty)
            XCTAssertNotEqual(verdict.exit, .zero, "\(verdict.word) must leave the deck")
        }
    }

    func testExitDirectionsMatchTheGestures() {
        XCTAssertGreaterThan(Verdict.reusePrompt.exit.width, 0)
        XCTAssertLessThan(Verdict.rerollPrompt.exit.width, 0)
        XCTAssertLessThan(Verdict.saveImage.exit.height, 0)
    }
}
