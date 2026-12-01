import CoreGraphics
import CoreML
import Foundation

#if canImport(StableDiffusion)
import StableDiffusion
#endif

/// Stable Diffusion on the Neural Engine, via Apple's ml-stable-diffusion.
///
/// Wrapped in `#if canImport(StableDiffusion)` so the app still builds and
/// runs if the Swift package hasn't resolved yet — it just reports the
/// pipeline as unavailable instead of failing to compile.
///
/// This is the only engine that honours a seed, which makes it the one that
/// can deliver RanGen's actual promise: same prompt, same seed, same image.
final class CoreMLDiffusionGenerator: ImageGenerating, @unchecked Sendable {

    private(set) var engineLabel = "Stable Diffusion"
    private(set) var loadedModelID: String?

    #if canImport(StableDiffusion)
    private var basePipeline: StableDiffusionPipeline?
    private var xlPipeline: StableDiffusionXLPipeline?
    #endif

    /// Whether this build actually contains the pipeline.
    static var isPipelineCompiledIn: Bool {
        #if canImport(StableDiffusion)
        return true
        #else
        return false
        #endif
    }

    var hasLoadedModel: Bool { loadedModelID != nil }

    // MARK: - Loading

    /// Loads a model's resources, unloading any previous one first.
    ///
    /// Loading is the slow part — tens of seconds on first run while Core ML
    /// compiles for the Neural Engine — so it's kept separate from
    /// `generate` and only redone when the chosen model changes.
    func prepare(
        model: InstalledModel,
        onProgress: @escaping @Sendable (GenerationProgress) -> Void
    ) async throws {
        #if canImport(StableDiffusion)
        guard loadedModelID != model.id else { return }
        unload()

        onProgress(GenerationProgress(fraction: 0.05, label: "Loading \(model.displayName)…"))

        let resources = model.resourcesURL
        let isXL = model.isXL

        do {
            let loaded: (base: StableDiffusionPipeline?, xl: StableDiffusionXLPipeline?) =
                try await Task.detached(priority: .userInitiated) {
                    let configuration = MLModelConfiguration()
                    // The split-einsum conversions are built for this.
                    configuration.computeUnits = .cpuAndNeuralEngine

                    if isXL {
                        let pipeline = try StableDiffusionXLPipeline(
                            resourcesAt: resources,
                            configuration: configuration,
                            reduceMemory: true
                        )
                        try pipeline.loadResources()
                        return (nil, pipeline)
                    } else {
                        let pipeline = try StableDiffusionPipeline(
                            resourcesAt: resources,
                            controlNet: [],
                            configuration: configuration,
                            reduceMemory: true
                        )
                        try pipeline.loadResources()
                        return (pipeline, nil)
                    }
                }.value

            basePipeline = loaded.base
            xlPipeline = loaded.xl
            loadedModelID = model.id
            engineLabel = model.displayName
        } catch {
            throw GeneratorError.modelLoadFailed(error.localizedDescription)
        }
        #else
        _ = model
        _ = onProgress
        throw GeneratorError.pipelineUnavailable
        #endif
    }

    func unload() {
        #if canImport(StableDiffusion)
        basePipeline?.unloadResources()
        xlPipeline?.unloadResources()
        basePipeline = nil
        xlPipeline = nil
        #endif
        loadedModelID = nil
    }

    // MARK: - Generating

    func generate(
        _ request: GenerationRequest,
        onProgress: @escaping @Sendable (GenerationProgress) -> Void
    ) async throws -> CGImage {
        #if canImport(StableDiffusion)
        guard basePipeline != nil || xlPipeline != nil else {
            throw GeneratorError.noModelInstalled
        }

        let base = basePipeline
        let xl = xlPipeline

        let image: CGImage? = try await Task.detached(priority: .userInitiated) {
            var configuration = StableDiffusionPipeline.Configuration(prompt: request.prompt)
            configuration.negativePrompt = request.negativePrompt
            configuration.stepCount = request.stepCount
            configuration.seed = request.seed.truncatedToUInt32
            configuration.guidanceScale = request.guidanceScale
            configuration.imageCount = 1
            configuration.disableSafety = true
            configuration.schedulerType = .dpmSolverMultistepScheduler

            let report: (Int, Int) -> Bool = { step, total in
                let fraction = total > 0 ? Double(step) / Double(total) : 0
                onProgress(GenerationProgress(
                    fraction: 0.1 + fraction * 0.9,
                    label: "Step \(step) of \(total)"
                ))
                return !Task.isCancelled
            }

            let images: [CGImage?]
            if let xl {
                images = try xl.generateImages(configuration: configuration) { progress in
                    report(progress.step, progress.stepCount)
                }
            } else if let base {
                images = try base.generateImages(configuration: configuration) { progress in
                    report(progress.step, progress.stepCount)
                }
            } else {
                images = []
            }
            return images.compactMap { $0 }.first
        }.value

        if Task.isCancelled { throw GeneratorError.cancelled }
        guard let image else { throw GeneratorError.producedNoImage }
        return image
        #else
        _ = request
        _ = onProgress
        throw GeneratorError.pipelineUnavailable
        #endif
    }
}
