import CoreGraphics
import Foundation
import UIKit

/// Deterministic abstract art, drawn with Core Graphics.
///
/// This is not a diffusion model and does not pretend to be. It exists so the
/// whole app — rolling options, re-rolling seeds, saving, the library — is
/// usable and testable the moment you launch it, before a 1 GB download
/// finishes. Same prompt plus same seed always draws exactly the same canvas,
/// which also makes it the engine the unit tests run against.
final class ProceduralGenerator: ImageGenerating {

    let engineLabel = "Procedural (offline)"

    /// Smallest canvas `generate` will draw.
    ///
    /// This is a floor, not the output size: the app asks for 1024. It only
    /// guards against a caller passing something absurd, and nothing in the
    /// app does — only tests, which call `draw(prompt:seed:side:)` directly
    /// and are unclamped so they can render small and fast.
    ///
    /// A request below this is raised to it rather than rejected, so callers
    /// always get an image back.
    static let minimumSide = 512

    func generate(
        _ request: GenerationRequest,
        onProgress: @escaping @Sendable (GenerationProgress) -> Void
    ) async throws -> CGImage {
        onProgress(GenerationProgress(fraction: 0.1, label: "Composing"))
        let side = max(Self.minimumSide, request.side)
        let prompt = request.prompt
        let seed = request.seed

        let image: CGImage? = await Task.detached(priority: .userInitiated) {
            Self.draw(prompt: prompt, seed: seed, side: side)
        }.value

        onProgress(GenerationProgress(fraction: 1.0, label: "Done"))
        guard let image else { throw GeneratorError.producedNoImage }
        return image
    }

    // MARK: - Drawing

    static func draw(prompt: String, seed: UInt64, side: Int) -> CGImage? {
        var rng = SplitMix64(seed: seed ^ stableHash(prompt))
        func unit() -> Double { Double(rng.next() >> 11) / 9_007_199_254_740_992.0 }
        func between(_ low: Double, _ high: Double) -> Double { low + (high - low) * unit() }

        // The prompt picks the palette; the seed picks the arrangement. So a
        // re-rolled seed keeps the mood but changes the picture.
        var paletteRNG = SplitMix64(seed: stableHash(prompt))
        func paletteUnit() -> Double { Double(paletteRNG.next() >> 11) / 9_007_199_254_740_992.0 }

        let baseHue = paletteUnit()
        let spread = [0.08, 0.14, 0.33, 0.5][Int(paletteRNG.next() % 4)]
        let saturation = 0.35 + paletteUnit() * 0.45
        func hue(_ step: Double) -> UIColor {
            UIColor(
                hue: CGFloat((baseHue + step * spread).truncatingRemainder(dividingBy: 1.0)),
                saturation: CGFloat(saturation),
                brightness: CGFloat(0.35 + paletteUnit() * 0.5),
                alpha: 1.0
            )
        }
        let palette = (0..<5).map { hue(Double($0) - 2.0) }

        let size = CGSize(width: side, height: side)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)

        let uiImage = renderer.image { context in
            let cg = context.cgContext
            let full = CGRect(origin: .zero, size: size)
            let space = CGColorSpaceCreateDeviceRGB()

            // 1. Background gradient.
            let skyColors = [palette[0].cgColor, palette[1].cgColor, palette[2].cgColor]
            if let gradient = CGGradient(
                colorsSpace: space, colors: skyColors as CFArray, locations: [0, 0.55, 1]
            ) {
                cg.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: 0, y: 0),
                    end: CGPoint(x: between(0, Double(side)) * 0.4, y: Double(side)),
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                )
            }

            // 2. Soft blobs — the bulk of the image's character.
            let blobCount = 7 + Int(rng.next() % 6)
            for index in 0..<blobCount {
                let color = palette[Int(rng.next() % UInt64(palette.count))]
                let radius = between(Double(side) * 0.08, Double(side) * 0.45)
                let center = CGPoint(
                    x: between(-0.1, 1.1) * Double(side),
                    y: between(-0.1, 1.1) * Double(side)
                )
                let inner = color.withAlphaComponent(CGFloat(between(0.25, 0.6))).cgColor
                let outer = color.withAlphaComponent(0).cgColor
                guard let gradient = CGGradient(
                    colorsSpace: space, colors: [inner, outer] as CFArray, locations: [0, 1]
                ) else { continue }
                cg.saveGState()
                cg.setBlendMode(index % 3 == 0 ? .screen : .softLight)
                cg.drawRadialGradient(
                    gradient,
                    startCenter: center, startRadius: 0,
                    endCenter: center, endRadius: CGFloat(radius),
                    options: []
                )
                cg.restoreGState()
            }

            // 3. A horizon, sometimes — gives the eye something to hold.
            if unit() < 0.65 {
                let horizon = CGFloat(between(0.45, 0.8)) * size.height
                cg.saveGState()
                cg.setBlendMode(.multiply)
                cg.setFillColor(palette[4].withAlphaComponent(0.55).cgColor)
                cg.fill(CGRect(x: 0, y: horizon, width: size.width, height: size.height - horizon))
                cg.restoreGState()

                // A disc sitting on it.
                if unit() < 0.7 {
                    let r = CGFloat(between(Double(side) * 0.04, Double(side) * 0.13))
                    let cx = CGFloat(between(0.15, 0.85)) * size.width
                    cg.saveGState()
                    cg.setBlendMode(.screen)
                    cg.setFillColor(palette[3].withAlphaComponent(0.85).cgColor)
                    cg.fillEllipse(in: CGRect(x: cx - r, y: horizon - r * 1.2, width: r * 2, height: r * 2))
                    cg.restoreGState()
                }
            }

            // 4. Ribbons.
            let ribbonCount = 2 + Int(rng.next() % 5)
            for _ in 0..<ribbonCount {
                let path = CGMutablePath()
                let startY = CGFloat(between(0, 1)) * size.height
                path.move(to: CGPoint(x: -20, y: startY))
                let segments = 3 + Int(rng.next() % 3)
                var x: CGFloat = -20
                var y = startY
                let step = (size.width + 40) / CGFloat(segments)
                for _ in 0..<segments {
                    let nextX = x + step
                    let nextY = CGFloat(between(0, 1)) * size.height
                    path.addQuadCurve(
                        to: CGPoint(x: nextX, y: nextY),
                        control: CGPoint(x: x + step / 2, y: CGFloat(between(0, 1)) * size.height)
                    )
                    x = nextX
                    y = nextY
                }
                _ = y
                cg.saveGState()
                cg.setBlendMode(.overlay)
                cg.setLineWidth(CGFloat(between(1.0, Double(side) / 90.0)))
                cg.setStrokeColor(
                    palette[Int(rng.next() % UInt64(palette.count))]
                        .withAlphaComponent(CGFloat(between(0.15, 0.5))).cgColor
                )
                cg.addPath(path)
                cg.strokePath()
                cg.restoreGState()
            }

            // 5. Film grain.
            cg.saveGState()
            cg.setBlendMode(.overlay)
            let grains = side * 4
            for _ in 0..<grains {
                let brightness = CGFloat(between(0, 1))
                cg.setFillColor(UIColor(white: brightness, alpha: 0.05).cgColor)
                cg.fill(CGRect(
                    x: CGFloat(between(0, Double(side))),
                    y: CGFloat(between(0, Double(side))),
                    width: 1.5, height: 1.5
                ))
            }
            cg.restoreGState()

            // 6. Vignette.
            let mid = CGPoint(x: size.width / 2, y: size.height / 2)
            if let vignette = CGGradient(
                colorsSpace: space,
                colors: [
                    UIColor.black.withAlphaComponent(0).cgColor,
                    UIColor.black.withAlphaComponent(0.45).cgColor,
                ] as CFArray,
                locations: [0.55, 1]
            ) {
                cg.drawRadialGradient(
                    vignette,
                    startCenter: mid, startRadius: 0,
                    endCenter: mid, endRadius: size.width * 0.75,
                    options: [.drawsAfterEndLocation]
                )
            }
            _ = full
        }

        return uiImage.cgImage
    }
}
