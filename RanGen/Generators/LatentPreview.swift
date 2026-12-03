import CoreGraphics
import Foundation

/// A preview frame made straight from the latents, without the VAE.
///
/// Decoding a frame properly means loading the VAE decoder while the U-Net is
/// still resident. On SDXL at 1024px those two together are more than iOS
/// lets a sideloaded app hold, and the app is killed partway through a run.
///
/// Stable Diffusion's four latent channels map to colour almost linearly, so
/// a fixed 4 × 3 matrix gets a blurry but faithful thumbnail — composition,
/// colour and light — for the cost of a few multiply-adds per pixel. The
/// factors are the widely used ones from ComfyUI's latent previewer, fitted
/// against real VAE decodes for each model family.
enum LatentPreview {

    struct Family {
        /// Rows are latent channels, columns are R, G, B.
        let factors: [[Float]]
        let bias: [Float]
    }

    static let sd = Family(
        factors: [
            [0.3512, 0.2297, 0.3227],
            [0.3250, 0.4974, 0.2350],
            [-0.2829, 0.1762, 0.2721],
            [-0.2120, -0.2616, -0.7177],
        ],
        bias: [0, 0, 0]
    )

    static let sdxl = Family(
        factors: [
            [0.3651, 0.4232, 0.4341],
            [-0.2533, -0.0042, 0.1068],
            [0.1076, 0.1111, -0.0362],
            [-0.3165, -0.2492, -0.2188],
        ],
        bias: [0.1084, -0.0175, -0.0011]
    )

    /// Pixels for a single latent laid out as `[4, height, width]`
    /// (channel-major, as Core ML hands it over once the batch of one is
    /// dropped). Returns RGBA, 8 bits per channel, or nil if the sizes
    /// don't add up.
    static func rgba(latent: [Float], height: Int, width: Int, family: Family) -> [UInt8]? {
        let plane = height * width
        guard plane > 0, latent.count == 4 * plane else { return nil }

        var pixels = [UInt8](repeating: 255, count: plane * 4)
        for index in 0..<plane {
            for colour in 0..<3 {
                var value = family.bias[colour]
                for channel in 0..<4 {
                    value += latent[channel * plane + index] * family.factors[channel][colour]
                }
                // The approximation lands in roughly -1…1, like the decoder.
                let unit = min(max((value + 1) / 2, 0), 1)
                pixels[index * 4 + colour] = UInt8((unit * 255).rounded())
            }
        }
        return pixels
    }

    static func image(latent: [Float], height: Int, width: Int, isXL: Bool) -> CGImage? {
        guard let pixels = rgba(latent: latent, height: height, width: width, family: isXL ? sdxl : sd),
              let provider = CGDataProvider(data: Data(pixels) as CFData)
        else { return nil }

        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }
}
