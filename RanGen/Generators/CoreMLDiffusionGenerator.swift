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
        RunBreadcrumb.mark("loading \(model.displayName) with \(MemoryBudget.availableDescription) of memory free")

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
            // Guidance below 1 only produces a batch of one because the
            // package is pinned to an ml-stable-diffusion `main` commit. The
            // 1.1.x releases ignore guidance when batching and always send two
            // embeddings, so a Turbo U-Net rejects every run with "(2 x 1024
            // x 1 x 77) does not match (1 x 1024 x 1 x 77)". Do not move the
            // pin back to a version tag until a release contains
            // "Allow not using classifier free guidance" (apple/ml-stable-diffusion#360).
            configuration.guidanceScale = request.guidanceScale
            configuration.imageCount = 1
            configuration.disableSafety = true
            configuration.schedulerType = .dpmSolverMultistepScheduler
            if request.karrasSpacing {
                configuration.schedulerTimestepSpacing = .karras
            }
            // SDXL's VAE was trained with a different latent scale. Decoding
            // its latents with SD 1.x/2.x's 0.18215 comes out blown-out and
            // smeary — Apple's own CLI swaps this in for every XL run.
            if xl != nil {
                configuration.encoderScaleFactor = 0.13025
                configuration.decoderScaleFactor = 0.13025
            }
            // Without this the intermediate latents are raw noise, which
            // makes a preview frame worse than no preview at all.
            configuration.useDenoisedIntermediates = true

            // Frames come from the latents through a linear colour map, not
            // from the VAE. `progress.currentImages` would load the decoder
            // while the U-Net is still in memory — on SDXL that pair is what
            // got the app killed — so it must never be called here.
            let isXL = xl != nil
            let report: (Int, Int, [MLShapedArray<Float32>]) -> Bool = { step, total, latents in
                let fraction = total > 0 ? Double(step) / Double(total) : 0
                RunBreadcrumb.mark(step >= total
                    ? "decoding the finished image"
                    : "denoising, step \(step + 1) of \(total)")
                var frame: CGImage?
                if let latent = latents.first, latent.shape.count == 4 {
                    frame = LatentPreview.image(
                        latent: latent.scalars,
                        height: latent.shape[2],
                        width: latent.shape[3],
                        isXL: isXL
                    )
                }
                onProgress(GenerationProgress(
                    fraction: 0.1 + fraction * 0.9,
                    label: "Frame \(step) of \(total)",
                    step: step,
                    stepCount: total,
                    preview: frame
                ))
                return !Task.isCancelled
            }

            RunBreadcrumb.mark("reading the prompt")
            let images: [CGImage?]
            if let xl {
                images = try xl.generateImages(configuration: configuration) { progress in
                    report(progress.step + 1, progress.stepCount, progress.currentLatentSamples)
                }
            } else if let base {
                images = try base.generateImages(configuration: configuration) { progress in
                    report(progress.step + 1, progress.stepCount, progress.currentLatentSamples)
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
