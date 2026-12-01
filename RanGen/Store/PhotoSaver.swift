import Photos
import UIKit

/// Saves a finished image to the user's photo library.
///
/// Uses add-only authorisation, so RanGen can write a picture without ever
/// gaining the ability to read the user's existing photos.
enum PhotoSaver {

    enum Outcome {
        case saved
        case denied
        case failed(String)

        var message: String {
            switch self {
            case .saved:
                return "Saved to Photos"
            case .denied:
                return "RanGen needs permission to add photos. You can grant it in Settings › Privacy › Photos."
            case let .failed(detail):
                return "Couldn't save: \(detail)"
            }
        }
    }

    static func save(_ image: UIImage) async -> Outcome {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return .denied }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }
            return .saved
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}
