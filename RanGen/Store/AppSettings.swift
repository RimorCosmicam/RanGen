import Foundation
import Observation

/// User-facing generation settings, persisted in UserDefaults.
@Observable
@MainActor
final class AppSettings {

    private enum Key {
        static let engine = "engine"
        static let selectedModelID = "selectedModelID"
        static let stepCount = "stepCount"
        static let guidanceScale = "guidanceScale"
        static let negativePrompt = "negativePrompt"
        static let autosave = "autosaveToLibrary"
        static let template = "lastTemplate"
        static let outputUpscale = "outputUpscale"
        static let outputShape = "outputShape"
        static let followModelDefaults = "followModelDefaults"
    }

    private let defaults = UserDefaults.standard

    var engine: Engine {
        didSet { defaults.set(engine.rawValue, forKey: Key.engine) }
    }

    /// Which installed model to use. Nil means "the first one available".
    var selectedModelID: String? {
        didSet { defaults.set(selectedModelID, forKey: Key.selectedModelID) }
    }

    var stepCount: Int {
        didSet { defaults.set(stepCount, forKey: Key.stepCount) }
    }

    var guidanceScale: Double {
        didSet { defaults.set(guidanceScale, forKey: Key.guidanceScale) }
    }

    var negativePrompt: String {
        didSet { defaults.set(negativePrompt, forKey: Key.negativePrompt) }
    }

    /// Keep every generated image automatically, or only the ones you save.
    ///
    /// Off by default now the deck exists: swiping is a triage loop, and a
    /// library that also keeps everything you rejected isn't a library.
    var autosaveToLibrary: Bool {
        didSet { defaults.set(autosaveToLibrary, forKey: Key.autosave) }
    }

    var lastTemplate: String {
        didSet { defaults.set(lastTemplate, forKey: Key.template) }
    }

    /// Resampling applied to Core ML output, whose native resolution is fixed
    /// by the model conversion. Defaults to 2x, so a 512px model yields a
    /// 1024px image — bigger and cleaner on screen, though not more detailed.
    var outputUpscale: Int {
        didSet { defaults.set(outputUpscale, forKey: Key.outputUpscale) }
    }

    /// The shape every result is cropped to.
    var outputShape: OutputShape {
        didSet { defaults.set(outputShape.rawValue, forKey: Key.outputShape) }
    }

    /// Take steps and guidance from the model instead of the sliders.
    ///
    /// On by default because the right numbers differ by an order of
    /// magnitude between a base model and a Turbo one — 25 steps at guidance
    /// 7.5 versus 2 steps at guidance 0 — and a Turbo model run with base
    /// settings looks burnt, which reads as "this app is broken".
    var followModelDefaults: Bool {
        didSet { defaults.set(followModelDefaults, forKey: Key.followModelDefaults) }
    }

    init() {
        let stored = defaults.string(forKey: Key.engine) ?? ""
        // Default to Apple's model when the device can do it with no download,
        // otherwise to the engine that always works.
        let fallback: Engine = ImagePlaygroundSupport.isAvailable ? .applePlayground : .procedural
        engine = Engine(rawValue: stored) ?? fallback

        selectedModelID = defaults.string(forKey: Key.selectedModelID)
        stepCount = defaults.object(forKey: Key.stepCount) as? Int ?? 20
        guidanceScale = defaults.object(forKey: Key.guidanceScale) as? Double ?? 7.5
        negativePrompt = defaults.string(forKey: Key.negativePrompt)
            ?? "blurry, low quality, watermark, text, extra limbs, deformed hands"
        autosaveToLibrary = defaults.object(forKey: Key.autosave) as? Bool ?? false
        lastTemplate = defaults.string(forKey: Key.template) ?? TemplatePresets.default
        // 1x by default: resampling softens, and a soft image reads as a
        // bad model rather than a stretched one.
        outputUpscale = defaults.object(forKey: Key.outputUpscale) as? Int ?? 1
        outputShape = OutputShape(rawValue: defaults.string(forKey: Key.outputShape) ?? "") ?? .selfie
        followModelDefaults = defaults.object(forKey: Key.followModelDefaults) as? Bool ?? true
    }

    /// Steps the UI offers. Few steps is the difference between a 6-second and
    /// a 40-second wait on-device, so it's worth exposing.
    static let stepChoices = [8, 12, 16, 20, 25, 30, 40]
}
