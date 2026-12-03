import Foundation

/// A model RanGen can fetch directly, file by file, from Hugging Face.
///
/// Only repositories that publish an *unzipped* `.mlmodelc` tree appear here,
/// because then the download needs no archive handling at all — we just copy
/// the files into place.
struct CatalogModel: Identifiable, Hashable {
    let id: String
    let name: String
    let detail: String
    /// Hugging Face repo, e.g. "apple/coreml-stable-diffusion-2-1-base-palettized".
    let repo: String
    /// Folder inside the repo holding the compiled resources.
    let pathPrefix: String
    let approxBytes: Int64
    let side: Int
    /// Short label shown beside the name, when it earns one.
    let badge: String?

    var approxSizeDescription: String {
        ByteCountFormatter.string(fromByteCount: approxBytes, countStyle: .file)
    }

    var repoURL: URL? { URL(string: "https://huggingface.co/\(repo)") }
}

/// A model that ships as a single zip rather than a plain file tree.
///
/// RanGen can't stream those in directly, and rather than bundle an archive
/// library the app points straight at the file — iOS Files unzips natively.
/// The link is to the *exact zip*, not the repo: landing on a Hugging Face
/// root full of `original/`, `split_einsum/` and eight near-identical
/// archives is how you end up downloading 2 GB of the wrong thing.
struct ManualModel: Identifiable, Hashable {
    let id: String
    let name: String
    let detail: String
    let repo: String
    /// Path to the archive inside the repo.
    let file: String
    let approxBytes: Int64
    /// Native resolution, since some of these are portrait and need no crop.
    let resolution: String
    /// True when the build is compiled for the Neural Engine.
    let neuralEngine: Bool

    /// A direct download, forced rather than previewed.
    var downloadURL: URL? {
        URL(string: "https://huggingface.co/\(repo)/resolve/main/\(file)?download=true")
    }

    var fileName: String { (file as NSString).lastPathComponent }

    var approxSizeDescription: String {
        ByteCountFormatter.string(fromByteCount: approxBytes, countStyle: .file)
    }

    /// One line under the name: what you get and how fast it runs.
    var summary: String {
        "\(resolution) · \(approxSizeDescription) · "
            + (neuralEngine ? "Neural Engine" : "GPU, slower")
    }
}

enum ModelCatalog {

    /// Sizes below are the measured totals of each repo's compiled folder.
    static let downloadable: [CatalogModel] = [
        CatalogModel(
            id: "realvisxl-v5-lightning-6bit",
            name: "RealVisXL v5 Lightning · 6-bit",
            detail: "SDXL at 1024px — a league above the 512px models. Only loads if the app was signed with the increased-memory entitlement; a free Apple ID usually strips it and iOS closes the app while loading. Check Settings → Memory free: it needs well over 3 GB.",
            repo: "LocalMuseAI/coreml-realvisxl-v5-lightning-6bit",
            pathPrefix: "",
            approxBytes: 3_121_000_000,
            side: 1024,
            badge: "needs memory"
        ),
        CatalogModel(
            id: "realistic-vision-5-1-6bit",
            name: "Realistic Vision 5.1 · 6-bit",
            detail: "The best-known photoreal fine-tune of SD 1.5: skin, hair, fabric and light that the base model can't do. Same size class as SD-Turbo, so it fits a sideloaded app's memory. 25 steps, guidance 7.5.",
            repo: "darkmaniac7/TokForge-RealisticVision-5.1-CoreML-6bit",
            pathPrefix: "Resources",
            approxBytes: 957_638_467,
            side: 512,
            badge: "recommended"
        ),
        CatalogModel(
            id: "epicrealism-6bit",
            name: "epiCRealism · 6-bit",
            detail: "Photoreal SD 1.5 fine-tune with a more cinematic, graded look than Realistic Vision. Same size and settings.",
            repo: "darkmaniac7/TokForge-epiCRealism-CoreML-6bit",
            pathPrefix: "Resources",
            approxBytes: 957_638_162,
            side: 512,
            badge: nil
        ),
        CatalogModel(
            id: "sd-turbo-384-6bit",
            name: "SD-Turbo 384 · 6-bit",
            detail: "Two steps instead of twenty-five. Adversarially distilled, so it runs with guidance switched off entirely — far and away the fastest thing that works on device. Small frame, so it suits faces and single subjects better than wide scenes.",
            repo: "jivenchy/sd-turbo-coreml-384-6bit",
            pathPrefix: "",
            approxBytes: 1_070_000_000,
            side: 384,
            badge: "fastest, rough"
        ),
        CatalogModel(
            id: "sd21-base-palettized-se2",
            name: "SD 2.1 base · palettized",
            detail: "The best size-to-quality trade on an iPhone. 6-bit palettized weights, split-einsum v2 for the Neural Engine.",
            repo: "apple/coreml-stable-diffusion-2-1-base-palettized",
            pathPrefix: "split_einsum_v2/compiled",
            approxBytes: 1_141_000_000,
            side: 512,
            badge: nil
        ),
        CatalogModel(
            id: "sd15-palettized-se2",
            name: "SD 1.5 · palettized",
            detail: "Older base model, but far more community LoRAs and prompt lore were built around it. Also palettized.",
            repo: "apple/coreml-stable-diffusion-v1-5-palettized",
            pathPrefix: "split_einsum_v2/compiled",
            approxBytes: 1_566_000_000,
            side: 512,
            badge: nil
        ),
        CatalogModel(
            id: "sd21-base-se",
            name: "SD 2.1 base · full precision",
            detail: "Unquantized weights. Noticeably larger and slower to load; marginally cleaner output.",
            repo: "apple/coreml-stable-diffusion-2-1-base",
            pathPrefix: "split_einsum/compiled",
            approxBytes: 2_600_000_000,
            side: 512,
            badge: nil
        ),
    ]

    /// Four, each linked to one exact file. Counterfeit is gone — at 7.9 GB
    /// it was never a sensible thing to put on a phone.
    static let manual: [ManualModel] = [
        ManualModel(
            id: "anything-v4-portrait",
            name: "Anything v4 · portrait",
            detail: "Anime model converted at 512x768, so it generates selfie-shaped images natively with nothing cropped away. The one to get if portrait anime is what you're after.",
            repo: "coreml-community/coreml-anything-v4.0",
            file: "original/512x768/anything-v4_original_512x768.zip",
            approxBytes: 1_970_000_000,
            resolution: "512x768 portrait",
            neuralEngine: false
        ),
        ManualModel(
            id: "anything-v4-square",
            name: "Anything v4 · square",
            detail: "The same anime model built for the Neural Engine. Considerably faster than the portrait build, but square — RanGen crops it to shape.",
            repo: "coreml-community/coreml-anything-v4.0",
            file: "split_einsum/anything-v4_split-einsum.zip",
            approxBytes: 1_970_000_000,
            resolution: "512x512 square",
            neuralEngine: true
        ),
        ManualModel(
            id: "wd14-portrait",
            name: "Waifu Diffusion 1.4 · portrait",
            detail: "Also 512x768 and also anime, trained on Danbooru-style tags — comma-separated tags work better with this one than flowing prose.",
            repo: "coreml-community/coreml-waifu-diffusion-v1-4",
            file: "original/512x768/wd-1-4-anime_e2_original_512x768.zip",
            approxBytes: 2_390_000_000,
            resolution: "512x768 portrait",
            neuralEngine: false
        ),
        ManualModel(
            id: "sd-turbo-512",
            name: "SD-Turbo 512",
            detail: "Two-step generation at a full 512 frame, for the Neural Engine. Same speed trick as the 384 model in the list above, with more pixels.",
            repo: "zhubofei/coreml-sd-turbo-palettized",
            file: "coreml-sd-turbo-palettized_split_einsum_v2_compiled.zip",
            approxBytes: 1_090_000_000,
            resolution: "512x512 square",
            neuralEngine: true
        ),
    ]
}
