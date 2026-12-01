import CoreGraphics
import Foundation

enum ImageCrop {

    /// Centre-crops to a target width ÷ height ratio.
    ///
    /// Returns the original when it already matches, and never returns nil —
    /// losing the image you just waited a minute for because a crop failed
    /// would be a poor trade.
    static func centred(_ image: CGImage, aspect: CGFloat) -> CGImage {
        guard aspect > 0 else { return image }
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)
        guard width > 0, height > 0 else { return image }

        let current = width / height
        guard abs(current - aspect) > 0.001 else { return image }

        var cropWidth = width
        var cropHeight = height
        if current > aspect {
            cropWidth = (height * aspect).rounded(.down)
        } else {
            cropHeight = (width / aspect).rounded(.down)
        }
        guard cropWidth >= 1, cropHeight >= 1 else { return image }

        let rect = CGRect(
            x: ((width - cropWidth) / 2).rounded(.down),
            y: ((height - cropHeight) / 2).rounded(.down),
            width: cropWidth,
            height: cropHeight
        )
        return image.cropping(to: rect) ?? image
    }
}
