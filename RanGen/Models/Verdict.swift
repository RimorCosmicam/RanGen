import CoreGraphics
import Foundation

/// What a swipe on the deck means.
///
/// The three gestures are the three things you can do with a generated image,
/// and they follow Tinder's own semantics: a super-like is a like that also
/// keeps the card, not a separate kind of judgement. So `saveImage` does
/// everything `reusePrompt` does and saves the picture on the way past.
///
/// - left, dislike:     this prompt isn't working — roll a new option combo
/// - right, like:       this prompt is working — same prompt, new image
/// - up, super-like:    keep this image, then carry on with the same prompt
enum Verdict: String, CaseIterable, Identifiable {
    case rerollPrompt
    case reusePrompt
    case saveImage

    var id: String { rawValue }

    /// Shown on the card while you drag, and on the word buttons beneath it.
    /// A word, not an icon — MontUI prefers one and forbids pictographs.
    var word: String {
        switch self {
        case .rerollPrompt: return "Reroll"
        case .reusePrompt: return "Reuse"
        case .saveImage: return "Save"
        }
    }

    /// The line under the word, explaining what it does.
    var detail: String {
        switch self {
        case .rerollPrompt: return "New option combo"
        case .reusePrompt: return "Same prompt, new image"
        case .saveImage: return "Keep it, then carry on"
        }
    }

    /// Whether this verdict writes the image to the library and Photos.
    var savesImage: Bool { self == .saveImage }

    /// Whether this verdict rolls a fresh set of slot options. When false the
    /// resolved prompt is kept and only the image seed moves.
    var rollsNewCombo: Bool { self == .rerollPrompt }

    /// Which way the card leaves the deck.
    var exit: CGSize {
        switch self {
        case .rerollPrompt: return CGSize(width: -700, height: 0)
        case .reusePrompt: return CGSize(width: 700, height: 0)
        case .saveImage: return CGSize(width: 0, height: -900)
        }
    }

    /// Resolves a drag into a verdict, or nil if it hasn't gone far enough.
    ///
    /// Upward wins over sideways when it dominates, so a swipe that drifts
    /// while travelling up still reads as a save rather than flipping to a
    /// like at the last moment.
    static func from(translation: CGSize, threshold: CGFloat) -> Verdict? {
        let up = -translation.height
        let across = translation.width

        if up > threshold, up > abs(across) { return .saveImage }
        guard abs(across) > threshold else { return nil }
        return across > 0 ? .reusePrompt : .rerollPrompt
    }

    /// The verdict a drag is *heading towards*, for the badge shown mid-drag.
    /// Lower bar than committing, so the card tells you what it will do before
    /// you have to trust it.
    static func previewed(translation: CGSize, threshold: CGFloat) -> Verdict? {
        from(translation: translation, threshold: threshold * 0.3)
    }
}
