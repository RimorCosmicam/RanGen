import CoreGraphics
import CoreImage
import Foundation

/// Scales a finished image up with Lanczos resampling.
///
/// **This does not add detail, and shouldn't be sold as if it does.** A model
/// converted at 512×512 produces 512×512 worth of real information; enlarging
/// it to 1024 gives a bigger, smoother file with the same underlying detail.
/// It's worth doing anyway — a 512px image looks soft and small on a 16 Pro's
/// display, and a clean Lanczos enlargement looks markedly better than
/// letting the OS stretch it at draw time — but the honest way to get *more*
/// detail is a model with a higher native resolution.
enum ImageUpscaler {

    /// Core Image context, reused: building one per image is wasteful and it's
    /// expensive to create.
    private static let context = CIContext(options: [.useSoftwareRenderer: false])

    /// Returns `image` scaled by `factor`, or the original if that isn't
    /// possible. Never throws — a failed upscale should cost you the
    /// enlargement, not the image you just waited a minute for.
    static func upscaled(_ image: CGImage, factor: Int) -> CGImage {
        guard factor > 1 else { return image }

        let input = CIImage(cgImage: image)
        guard let filter = CIFilter(name: "CILanczosScaleTransform") else { return image }
        filter.setValue(input, forKey: kCIInputImageKey)
        filter.setValue(factor, forKey: kCIInputScaleKey)
        filter.setValue(1.0, forKey: kCIInputAspectRatioKey)

        guard let output = filter.outputImage,
              let result = context.createCGImage(output, from: output.extent)
        else { return image }
        return result
    }

    /// The scale factors offered in Settings.
    static let factors = [1, 2]

    static func label(for factor: Int, nativeSide: Int) -> String {
        factor <= 1
            ? "Native (\(nativeSide)px)"
            : "\(factor)× — \(nativeSide * factor)px"
    }
}
