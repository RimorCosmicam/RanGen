import CoreGraphics
import Foundation

/// Which backend makes the picture.
enum Engine: String, CaseIterable, Identifiable, Codable {
    /// Stable Diffusion running on the Neural Engine via Apple's
    /// ml-stable-diffusion. The only engine with real seed control.
    case coreML
    /// Apple's own on-device image model, via the Image Playground sheet.
    /// Zero download, but it's a system sheet and exposes no seed.
    case applePlayground
    /// Deterministic procedural art. No model, no download, instant.
    /// Always available, which makes it the honest fallback.
    case procedural

    var id: String { rawValue }

    var title: String {
        switch self {
        case .coreML: return "Stable Diffusion"
        case .applePlayground: return "Image Playground"
        case .procedural: return "Procedural"
        }
    }

    var subtitle: String {
        switch self {
        case .coreML: return "On-device Core ML. Full seed control."
        case .applePlayground: return "Apple's on-device model. No seed, no download."
        case .procedural: return "Offline abstract art. Instant, always works."
        }
    }

    var systemImage: String {
        switch self {
        case .coreML: return "cpu"
        case .applePlayground: return "apple.intelligence"
        case .procedural: return "scribble.variable"
        }
    }

    /// Whether re-rolling the seed is reproducible on this engine.
    var supportsSeed: Bool {
        switch self {
        case .coreML, .procedural: return true
        case .applePlayground: return false
        }
    }

    /// Whether the app can produce an image without the user tapping through
    /// system UI.
    var isHeadless: Bool { self != .applePlayground }
}

/// One unit of work handed to an engine.
struct GenerationRequest {
    var prompt: String
    var negativePrompt: String
    var seed: UInt64
    var stepCount: Int
    var guidanceScale: Float
    var side: Int
    /// Karras-spaced timesteps instead of linear ones. Lightning models are
    /// distilled against that schedule.
    var karrasSpacing = false

    init(
        prompt: String,
        negativePrompt: String = "",
        seed: UInt64,
        stepCount: Int = 20,
        guidanceScale: Float = 7.5,
        side: Int = 512
    ) {
        self.prompt = prompt
        self.negativePrompt = negativePrompt
        self.seed = seed
        self.stepCount = stepCount
        self.guidanceScale = guidanceScale
        self.side = side
    }
}

/// Progress from a long-running generation.
///
/// `preview` is a partially denoised frame, when the engine can produce one.
/// Decoding it runs the VAE, so engines emit it every few steps rather than
/// every step — a bar tells you something is happening, a frame tells you
/// whether it is going anywhere worth waiting for.
struct GenerationProgress {
    var fraction: Double
    var label: String
    var step: Int = 0
    var stepCount: Int = 0
    var preview: CGImage?
}

enum GeneratorError: LocalizedError {
    case noModelInstalled
    case modelLoadFailed(String)
    case pipelineUnavailable
    case producedNoImage
    case cancelled
    case playgroundUnavailable

    var errorDescription: String? {
        switch self {
        case .noModelInstalled:
            return "No Stable Diffusion model installed yet. Settings, then Models."
        case let .modelLoadFailed(detail):
            return "Couldn't load that model: \(detail)"
        case .pipelineUnavailable:
            return "This build wasn't compiled with the Core ML diffusion pipeline."
        case .producedNoImage:
            return "The model ran but returned no image."
        case .cancelled:
            return "Generation cancelled."
        case .playgroundUnavailable:
            return "Image Playground isn't available on this device. It needs Apple Intelligence turned on."
        }
    }
}

/// A headless image source. Image Playground deliberately does not conform —
/// it needs to present system UI, so it lives in the view layer instead.
protocol ImageGenerating: AnyObject {
    var engineLabel: String { get }
    func generate(
        _ request: GenerationRequest,
        onProgress: @escaping @Sendable (GenerationProgress) -> Void
    ) async throws -> CGImage
}
