import Foundation
import Observation
import UIKit

/// The app's single source of truth: the template, its slots, the two seeds,
/// and whatever image came out last.
///
/// The two seeds are the heart of it. `optionsSeed` decides *which options get
/// picked*; `imageSeed` decides *the image noise*. Keeping them apart is what
/// makes the three actions on a result genuinely distinct:
///
///   Save         — keep this exact image
///   New seed     — same resolved prompt, different image
///   New combo    — roll fresh options, so a different prompt entirely
@Observable
@MainActor
final class Studio {

    enum Phase: Equatable {
        case idle
        case preparing(String)
        case generating(Double, String)
        case awaitingPlayground
        case failed(String)

        var isBusy: Bool {
            switch self {
            case .idle, .failed: return false
            case .preparing, .generating, .awaitingPlayground: return true
            }
        }
    }

    // MARK: - Template state

    var templateText: String {
        didSet {
            guard templateText != oldValue else { return }
            settings.lastTemplate = templateText
            syncSlots()
        }
    }

    private(set) var template: PromptTemplate
    private(set) var slots: [Slot] = []

    var optionsSeed: UInt64
    var imageSeed: UInt64

    // MARK: - Output state

    private(set) var phase: Phase = .idle
    private(set) var currentSpec: GenerationSpec?
    private(set) var currentImage: UIImage?
    private(set) var currentEngineLabel: String = ""
    private(set) var savedGeneration: Generation?
    var toast: String?

    /// Bumped every time a generation *completes*. The compose screen watches
    /// this to push the result, rather than watching `currentImage` — which
    /// also changes when a saved item is reopened from the Library, and would
    /// otherwise shove the user into a result screen they didn't ask for.
    private(set) var resultToken = 0

    /// Deck tallies, shown as metrics above the card.
    private(set) var seenCount = 0
    private(set) var keptCount = 0

    /// The latest partially denoised frame, shown on the card while the model
    /// works. Cleared the moment a run starts, so a new generation never
    /// shows the tail of the last one.
    private(set) var previewImage: UIImage?
    private(set) var previewStep = 0
    private(set) var previewStepCount = 0

    /// Set when the Image Playground sheet should be shown.
    var isPlaygroundPresented = false
    private(set) var playgroundConcept: String = ""

    // MARK: - Collaborators

    let settings: AppSettings
    let library: LibraryStore
    let models: ModelLibrary
    let downloader: ModelDownloader
    let inventor: OptionInventor

    private let procedural = ProceduralGenerator()
    private let coreML = CoreMLDiffusionGenerator()
    private var work: Task<Void, Never>?

    /// Collaborators are injectable for tests, but passed as `nil` rather than
    /// defaulted to `AppSettings()` and friends.
    ///
    /// A default argument is evaluated in a *nonisolated* context even when
    /// the initialiser it belongs to is `@MainActor`, so a `@MainActor` type
    /// can't be constructed there. Building them in the body instead puts the
    /// work back inside this initialiser's isolation.
    init(
        settings: AppSettings? = nil,
        library: LibraryStore? = nil,
        models: ModelLibrary? = nil,
        downloader: ModelDownloader? = nil,
        inventor: OptionInventor? = nil
    ) {
        let settings = settings ?? AppSettings()
        self.settings = settings
        self.library = library ?? LibraryStore()
        self.models = models ?? ModelLibrary()
        self.downloader = downloader ?? ModelDownloader()
        self.inventor = inventor ?? OptionInventor()

        let initial = settings.lastTemplate
        self.templateText = initial
        self.template = PromptTemplate(initial)
        self.optionsSeed = .freshSeed()
        self.imageSeed = .freshSeed()
        syncSlots()

        // A run that never ended means iOS killed the app mid-generation,
        // almost always for memory. Say where, since nothing else will.
        if let stage = RunBreadcrumb.takeInterrupted() {
            toast = "The last run was killed while \(stage) — the phone ran out of memory for this model."
        }
    }

    // MARK: - Slots

    /// Rebuilds the slot list from the template, preserving any customisation
    /// the user has made to a slot that's still present.
    func syncSlots() {
        let parsed = PromptTemplate(templateText)
        let previous = Dictionary(slots.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })

        var rebuilt: [Slot] = []
        for name in parsed.slotNames {
            if var kept = previous[name] {
                // If the template's inline options changed, follow them.
                let inline = parsed.inlineOptions(for: name)
                if !inline.isEmpty, kept.source == .inline, kept.options != inline {
                    kept.options = inline
                    if let pinned = kept.choice.pinnedValue, !inline.contains(pinned) {
                        kept.choice = .random
                    }
                }
                rebuilt.append(kept)
            } else {
                rebuilt.append(Slot.make(name: name, inlineOptions: parsed.inlineOptions(for: name)))
            }
        }
        template = parsed
        slots = rebuilt
    }

    func slot(named name: String) -> Slot? {
        slots.first { $0.name == name }
    }

    private func update(_ name: String, _ transform: (inout Slot) -> Void) {
        guard let index = slots.firstIndex(where: { $0.name == name }) else { return }
        var slot = slots[index]
        transform(&slot)
        slots[index] = slot
    }

    func pin(_ value: String?, on name: String) {
        update(name) { $0.choice = value.map { Slot.Choice.pinned($0) } ?? .random }
    }

    func addOption(_ raw: String, to name: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        update(name) { slot in
            guard !slot.options.contains(where: { $0.caseInsensitiveCompare(text) == .orderedSame }) else { return }
            slot.options.append(text)
            if slot.source == .empty { slot.source = .custom }
        }
    }

    func removeOption(_ value: String, from name: String) {
        update(name) { slot in
            slot.options.removeAll { $0 == value }
            if slot.choice.pinnedValue == value { slot.choice = .random }
        }
    }

    func resetOptionsToCatalog(for name: String) {
        update(name) { slot in
            let inline = template.inlineOptions(for: name)
            if !inline.isEmpty {
                slot.options = inline
                slot.source = .inline
            } else {
                slot.options = SlotCatalog.options(for: name)
                slot.source = slot.options.isEmpty ? .empty : .catalog
            }
            slot.choice = .random
        }
    }

    /// Asks the on-device language model for more options for a slot.
    func inventMoreOptions(for name: String) async {
        guard let slot = slot(named: name) else { return }
        let invented = await inventor.inventOptions(
            slotName: slot.displayName, existing: slot.options
        )
        guard !invented.isEmpty else {
            toast = inventor.lastError ?? "The model didn't return any usable options."
            return
        }
        update(name) { current in
            current.options.append(contentsOf: invented)
            current.source = current.options.count == invented.count ? .generated : current.source
        }
        toast = "Added \(invented.count) option\(invented.count == 1 ? "" : "s") to \(slot.displayName)"
    }

    /// Replaces the template with one the on-device model writes.
    func inventTemplate(theme: String) async {
        guard let line = await inventor.inventTemplate(theme: theme) else {
            toast = inventor.lastError ?? "The model didn't return a template."
            return
        }
        templateText = line
        newCombo()
        toast = "New template written on device"
    }

    // MARK: - Seeds

    /// What the next generation *would* produce, recomputed live so the
    /// resolved prompt is visible before committing to a slow render.
    var previewSpec: GenerationSpec {
        GenerationSpec.roll(
            template: template,
            slots: slots,
            optionsSeed: optionsSeed,
            imageSeed: imageSeed
        )
    }

    /// New option combination *and* new image noise.
    func newCombo() {
        optionsSeed = .freshSeed()
        imageSeed = .freshSeed()
    }

    /// Same resolved prompt, different image.
    func newSeed() {
        imageSeed = .freshSeed()
    }

    func shuffleTemplate() {
        var candidate = TemplatePresets.random()
        if candidate == templateText {
            candidate = TemplatePresets.all.first { $0 != templateText } ?? candidate
        }
        templateText = candidate
        newCombo()
    }

    // MARK: - Models

    var activeModel: InstalledModel? {
        if let id = settings.selectedModelID,
           let match = models.models.first(where: { $0.id == id }) {
            return match
        }
        return models.models.first
    }

    /// Engines the device can actually use right now.
    func isUsable(_ engine: Engine) -> Bool {
        switch engine {
        case .procedural: return true
        case .applePlayground: return ImagePlaygroundSupport.isAvailable
        case .coreML: return CoreMLDiffusionGenerator.isPipelineCompiledIn && !models.models.isEmpty
        }
    }

    func unusableReason(_ engine: Engine) -> String? {
        guard !isUsable(engine) else { return nil }
        switch engine {
        case .procedural:
            return nil
        case .applePlayground:
            return ImagePlaygroundSupport.unavailableReason
        case .coreML:
            return CoreMLDiffusionGenerator.isPipelineCompiledIn
                ? "No model installed yet — Settings, then Models."
                : "This build doesn't include the Core ML diffusion pipeline."
        }
    }

    // MARK: - Generating

    func generate() {
        guard !phase.isBusy else { return }
        let spec = previewSpec
        currentSpec = spec
        savedGeneration = nil
        previewImage = nil
        previewStep = 0
        previewStepCount = 0
        phase = .idle

        switch settings.engine {
        case .applePlayground:
            guard ImagePlaygroundSupport.isAvailable else {
                phase = .failed(ImagePlaygroundSupport.unavailableReason)
                return
            }
            playgroundConcept = spec.prompt
            isPlaygroundPresented = true
            phase = .awaitingPlayground

        case .coreML, .procedural:
            work = Task { await runHeadless(spec) }
        }
    }

    /// Same prompt, new noise — then regenerate.
    func regenerateWithNewSeed() {
        newSeed()
        generate()
    }

    /// Fresh option roll — then regenerate.
    func regenerateWithNewCombo() {
        newCombo()
        generate()
    }

    func cancel() {
        work?.cancel()
        work = nil
        phase = .idle
    }

    private func runHeadless(_ spec: GenerationSpec) async {
        // Any way out of this function is a run that ended on its own terms.
        defer { RunBreadcrumb.clear() }
        let engine = settings.engine
        var generator: ImageGenerating = procedural
        // The procedural engine draws vectors and gradients, so a larger
        // canvas costs little and is genuinely sharper — unlike a diffusion
        // model, whose resolution is fixed by how it was converted.
        var side = 1024

        if engine == .coreML {
            guard CoreMLDiffusionGenerator.isPipelineCompiledIn else {
                phase = .failed(GeneratorError.pipelineUnavailable.localizedDescription)
                return
            }
            guard let model = activeModel else {
                phase = .failed(GeneratorError.noModelInstalled.localizedDescription)
                return
            }
            phase = .preparing("Loading \(model.displayName)…")
            do {
                try await coreML.prepare(model: model) { [weak self] progress in
                    Task { @MainActor in self?.phase = .preparing(progress.label) }
                }
            } catch {
                phase = .failed(error.localizedDescription)
                return
            }
            generator = coreML
            // Read from the model's own metadata, so a 384px Turbo or a
            // non-square conversion is driven at its real resolution.
            side = model.nativeSide
        }

        phase = .generating(0, engine == .coreML ? "Starting the pipeline…" : "Drawing…")

        // A Turbo model wants 2 steps at guidance 0; a base model wants ~25 at
        // 7.5. Run either with the other's numbers and the output looks like a
        // broken app rather than a misconfigured one, so the model's own
        // figures win unless the user has taken the wheel.
        var steps = settings.stepCount
        var guidance = settings.guidanceScale
        if engine == .coreML, settings.followModelDefaults, let model = activeModel {
            steps = model.recommendedSteps
            guidance = model.recommendedGuidance
        }
        // A batch-one conversion physically cannot do classifier-free
        // guidance, and asking it to fails the run outright. This is not a
        // preference the settings get to override, and it is checked against
        // the model itself rather than inferred from its name — which is what
        // let a guidance-free model through in the first place.
        if engine == .coreML, let model = activeModel, !model.supportsGuidance {
            guidance = 0
        }
        // The SDXL pipeline has no guidance-free path: it always runs the
        // negative and positive prompts as a pair and blends them by the
        // guidance scale. At 0 that blend is the negative prompt alone, so
        // the picture ignores what was asked for. 1 is "prompt only".
        if engine == .coreML, let model = activeModel, model.isXL {
            guidance = max(guidance, 1)
        }
        let karras = engine == .coreML && (activeModel?.distillation.usesKarrasSpacing ?? false)

        let aspect = settings.outputShape.aspect

        // Two attempts at most. Reading the U-Net's batch dimension should
        // already have caught a guidance-free model, but that depends on the
        // metadata being present and shaped as expected — and when it isn't,
        // the run dies with a shape mismatch that the user can do nothing
        // about. So if the model turns out not to accept a guided batch, drop
        // guidance and go again rather than reporting a wall.
        var attemptGuidance = guidance
        var lastError: Error?

        for attempt in 0..<2 {
            var request = GenerationRequest(
                prompt: spec.prompt,
                negativePrompt: engine == .coreML ? settings.negativePrompt : "",
                seed: spec.imageSeed,
                stepCount: steps,
                guidanceScale: Float(attemptGuidance),
                side: side
            )
            request.karrasSpacing = karras

            do {
                let cgImage = try await generator.generate(request) { [weak self] progress in
                Task { @MainActor in
                    guard let self else { return }
                        self.phase = .generating(progress.fraction, progress.label)
                        self.previewStep = progress.step
                        self.previewStepCount = progress.stepCount
                        if let frame = progress.preview {
                            // Crop the preview the way the result will be
                            // cropped, so the frames aren't a different shape
                            // from the end.
                            self.previewImage = UIImage(
                                cgImage: ImageCrop.centred(frame, aspect: aspect)
                            )
                        }
                    }
                }
                guard !Task.isCancelled else { phase = .idle; return }

                // Crop first, then resample: cropping after an upscale would
                // throw away pixels we had just paid to invent.
                var output = ImageCrop.centred(cgImage, aspect: aspect)
                if engine == .coreML, settings.outputUpscale > 1 {
                    output = ImageUpscaler.upscaled(output, factor: settings.outputUpscale)
                }
                finish(image: UIImage(cgImage: output), spec: spec, engineLabel: generator.engineLabel)
                return
            } catch is CancellationError {
                phase = .idle
                return
            } catch {
                lastError = error
                guard attempt == 0,
                      engine == .coreML,
                      attemptGuidance >= 1,
                      Self.isGuidedBatchRejection(error)
                else { break }

                attemptGuidance = 0
                toast = "This model can't use guidance — retrying without it"
                phase = .generating(0, "Retrying without guidance…")
            }
        }

        phase = .failed(lastError?.localizedDescription ?? "The model stopped without a reason.")
    }

    /// Whether a failure is Core ML rejecting a guided batch.
    ///
    /// The pipeline concatenates the negative and positive embeddings when
    /// guidance is on, so a model converted for a batch of one refuses with
    /// "MultiArray shape (2 x ...) does not match the shape (1 x ...)".
    static func isGuidedBatchRejection(_ error: Error) -> Bool {
        let text = String(describing: error) + " " + error.localizedDescription
        return text.contains("does not match the shape") && text.contains("MultiArray shape")
    }

    // MARK: - Image Playground hand-off

    /// Called by the view when Apple's sheet hands back a file.
    func acceptPlaygroundImage(at url: URL) {
        guard let data = try? Data(contentsOf: url), let image = UIImage(data: data) else {
            phase = .failed("Image Playground returned a file that couldn't be read.")
            return
        }
        // Apple's sheet decides its own dimensions, so crop it to match
        // everything else in the deck.
        let shaped = image.cgImage.map {
            UIImage(cgImage: ImageCrop.centred($0, aspect: settings.outputShape.aspect))
        } ?? image
        finish(image: shaped, spec: currentSpec ?? previewSpec, engineLabel: "Image Playground")
    }

    func playgroundDismissed() {
        if case .awaitingPlayground = phase { phase = .idle }
    }

    // MARK: - Finishing

    private func finish(image: UIImage, spec: GenerationSpec, engineLabel: String) {
        currentImage = image
        previewImage = nil
        currentSpec = spec
        currentEngineLabel = engineLabel
        phase = .idle
        resultToken += 1
        seenCount += 1
        if settings.autosaveToLibrary {
            savedGeneration = library.add(image: image, spec: spec, engine: engineLabel)
        }
    }

    // MARK: - Saving

    func saveToPhotos() async {
        guard let image = currentImage else { return }
        // Keep it in the app's own library too, so the spec survives even if
        // autosave is off.
        if savedGeneration == nil, let spec = currentSpec {
            savedGeneration = library.add(image: image, spec: spec, engine: currentEngineLabel)
        }
        let outcome = await PhotoSaver.save(image)
        toast = outcome.message
    }

    // MARK: - The deck

    /// Applies a swipe and immediately starts the next image.
    ///
    /// Saving does not block the next card: the write to Photos needs an
    /// authorisation round-trip the first time, and making the deck wait on
    /// that would ruin the one thing a swipe deck has to get right.
    func apply(_ verdict: Verdict) {
        if verdict.savesImage, let image = currentImage, let spec = currentSpec {
            if savedGeneration == nil {
                savedGeneration = library.add(image: image, spec: spec, engine: currentEngineLabel)
            }
            keptCount += 1
            Task { [image] in
                let outcome = await PhotoSaver.save(image)
                toast = outcome.message
            }
        }

        if verdict.rollsNewCombo {
            newCombo()
        } else {
            // A like and a super-like both keep the resolved prompt and move
            // only the image seed.
            newSeed()
        }
        generate()
    }

    /// Kicks the deck off when it first appears, but never fights a
    /// generation already running or an image already on screen.
    /// Headless engines only. Image Playground has to present Apple's sheet,
    /// and throwing that up unasked the instant the app opens is exactly what
    /// made the deck look broken: a system window appears over a black card
    /// and nothing explains why.
    func primeDeckIfNeeded() {
        guard settings.engine.isHeadless else { return }
        guard currentImage == nil, !phase.isBusy else { return }
        guard !previewSpec.prompt.isEmpty, isUsable(settings.engine) else { return }
        generate()
    }

    // MARK: - Library round-trip

    /// Reopens a saved generation as the live state, so it can be re-rolled.
    func load(_ generation: Generation) {
        templateText = generation.spec.template
        optionsSeed = generation.spec.optionsSeed
        imageSeed = generation.spec.imageSeed
        syncSlots()
        // Pin the saved values so the prompt reads exactly as it did, even if
        // the catalog has changed since.
        for (name, value) in generation.spec.values {
            if slots.contains(where: { $0.name == name }) {
                addOption(value, to: name)
                pin(value, on: name)
            }
        }
        currentSpec = generation.spec
        currentImage = library.image(for: generation)
        currentEngineLabel = generation.engine
        savedGeneration = generation
        phase = .idle
    }

    /// Unpins everything — the quickest way back to full randomness.
    func unpinAll() {
        for slot in slots where slot.isPinned {
            pin(nil, on: slot.name)
        }
    }

    var pinnedCount: Int { slots.filter(\.isPinned).count }
}
