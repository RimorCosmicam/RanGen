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

/// A model worth having that *doesn't* publish a plain file tree — it ships a
/// single zip. iOS Files can unzip those itself, so rather than bundle an
/// archive library we point people at the download and let them drop the
/// result into RanGen's folder.
struct ManualModel: Identifiable, Hashable {
    let id: String
    let name: String
    let detail: String
    let repo: String
    let approxBytes: Int64

    var downloadPageURL: URL? {
        URL(string: "https://huggingface.co/\(repo)/tree/main")
    }

    var approxSizeDescription: String {
        ByteCountFormatter.string(fromByteCount: approxBytes, countStyle: .file)
    }
}

enum ModelCatalog {

    /// Sizes below are the measured totals of each repo's compiled folder.
    static let downloadable: [CatalogModel] = [
        CatalogModel(
            id: "sd-turbo-384-6bit",
            name: "SD-Turbo 384 · 6-bit",
            detail: "Two steps instead of twenty-five. Adversarially distilled, so it runs with guidance switched off entirely — far and away the fastest thing that works on device. Small frame, so it suits faces and single subjects better than wide scenes.",
            repo: "jivenchy/sd-turbo-coreml-384-6bit",
            pathPrefix: "",
            approxBytes: 1_070_000_000,
            side: 384,
            badge: "fastest"
        ),
        CatalogModel(
            id: "sd21-base-palettized-se2",
            name: "SD 2.1 base · palettized",
            detail: "The best size-to-quality trade on an iPhone. 6-bit palettized weights, split-einsum v2 for the Neural Engine.",
            repo: "apple/coreml-stable-diffusion-2-1-base-palettized",
            pathPrefix: "split_einsum_v2/compiled",
            approxBytes: 1_141_000_000,
            side: 512,
            badge: "best quality"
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

    /// Anime-leaning community models. These are exactly the ones you want for
    /// an "<hair color> anime girl" prompt, but they're zip-only.
    static let manual: [ManualModel] = [
        ManualModel(
            id: "sd-turbo-512",
            name: "SD-Turbo 512 · palettized",
            detail: "The same two-step speed at a full 512 frame. Zip-only, so it goes in through the Files folder.",
            repo: "zhubofei/coreml-sd-turbo-palettized",
            approxBytes: 1_080_000_000
        ),
        ManualModel(
            id: "anything-v4",
            name: "Anything v4.0 / v4.5",
            detail: "Anime-focused. Download anything-v4_split-einsum.zip, unzip it in Files, drop the folder into RanGen.",
            repo: "coreml-community/coreml-anything-v4.0",
            approxBytes: 1_970_000_000
        ),
        ManualModel(
            id: "waifu-diffusion-14",
            name: "Waifu Diffusion v1.4",
            detail: "Anime illustration model trained on Danbooru-style tags — comma-separated tags work better than prose.",
            repo: "coreml-community/coreml-waifu-diffusion-v1-4",
            approxBytes: 5_900_000_000
        ),
        ManualModel(
            id: "counterfeit",
            name: "Counterfeit",
            detail: "Polished anime aesthetic with strong backgrounds. Large — pick the split-einsum build.",
            repo: "coreml-community/coreml-Counterfeit",
            approxBytes: 7_880_000_000
        ),
    ]
}
