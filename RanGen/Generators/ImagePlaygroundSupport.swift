import Foundation

#if canImport(ImagePlayground)
import ImagePlayground
#endif

/// Availability probe for Apple's own on-device image model.
///
/// Image Playground can't be driven headlessly — it presents a system sheet
/// and hands back a file when the user taps Done — so RanGen treats it as a
/// toy mode alongside Stable Diffusion rather than as a peer engine. There's
/// no seed parameter anywhere in the API, which is why `Engine.applePlayground`
/// reports `supportsSeed == false`.
enum ImagePlaygroundSupport {

    static var isAvailable: Bool {
        #if canImport(ImagePlayground)
        if #available(iOS 18.4, *) {
            return ImagePlaygroundViewController.isAvailable
        }
        #endif
        return false
    }

    static var unavailableReason: String {
        #if canImport(ImagePlayground)
        if #available(iOS 18.4, *) {
            return """
            Image Playground isn't available. It needs an Apple Intelligence \
            capable device with Apple Intelligence turned on in Settings.
            """
        }
        return "Image Playground needs iOS 18.4 or later."
        #else
        return "This build was compiled without the Image Playground framework."
        #endif
    }
}
