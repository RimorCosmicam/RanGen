import CoreGraphics
import Foundation

/// The shape of the finished image.
///
/// Diffusion models are converted at a fixed resolution — almost all the
/// Core ML conversions in the wild are square — so a portrait result is a
/// centre crop of a square generation, not a portrait generation. That costs
/// real pixels and can clip a head, which is worth knowing: the only true fix
/// is a model converted at a portrait resolution, and RanGen will use one
/// automatically if you drop it in, because it reads the native size out of
/// the model rather than assuming.
enum OutputShape: String, CaseIterable, Identifiable, Codable {
    case selfie
    case square
    case tall

    var id: String { rawValue }

    /// Width ÷ height.
    var aspect: CGFloat {
        switch self {
        case .selfie: return 3.0 / 4.0
        case .square: return 1
        case .tall: return 9.0 / 16.0
        }
    }

    var word: String {
        switch self {
        case .selfie: return "Selfie"
        case .square: return "Square"
        case .tall: return "Tall"
        }
    }

    var ratioLabel: String {
        switch self {
        case .selfie: return "3:4"
        case .square: return "1:1"
        case .tall: return "9:16"
        }
    }

    /// Pixel size for an engine that can draw at any size, given a long edge.
    func size(longEdge: Int) -> (width: Int, height: Int) {
        guard aspect < 1 else { return (longEdge, longEdge) }
        return (Int((CGFloat(longEdge) * aspect).rounded()), longEdge)
    }
}
