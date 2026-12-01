import Foundation

/// A Core ML diffusion model sitting on disk, ready to load.
struct InstalledModel: Identifiable, Hashable {
    /// The folder name inside Models/ — stable, so it's the identity.
    let id: String
    /// The *resource root*: the folder that directly contains TextEncoder.mlmodelc
    /// and friends. Not necessarily the folder the user dropped in.
    let resourcesURL: URL
    var displayName: String
    var isXL: Bool
    var isChunked: Bool
    var hasVAEEncoder: Bool
    var sizeBytes: Int64

    /// The resolution the model was actually converted at, read out of the
    /// U-Net's metadata rather than assumed. Non-square conversions exist, so
    /// both dimensions are kept.
    var nativeWidth: Int
    var nativeHeight: Int

    /// Whether the model is step-distilled, which changes the right settings
    /// by an order of magnitude.
    var distillation: Distillation

    /// Where the guidance decision came from. Recorded rather than just
    /// resolved, because "we read batch 2 from the model" and "we could not
    /// read anything so we assumed" produce the same answer and have very
    /// different causes — and the second one is a bug worth seeing.
    var guidanceEvidence: GuidanceEvidence

    /// Whether the U-Net can take a batch of two, which is what
    /// classifier-free guidance needs: the pipeline concatenates the negative
    /// and positive embeddings and runs both at once. A batch-one conversion
    /// run with guidance fails outright with "MultiArray shape
    /// (2 x 1024 x 1 x 77) does not match (1 x 1024 x 1 x 77)".
    var supportsGuidance: Bool {
        switch guidanceEvidence {
        case let .measured(batch): return batch >= 2
        case .inferredFromName: return false
        case .assumed: return true
        }
    }

    var nativeSide: Int { max(nativeWidth, nativeHeight) }

    /// Steps and guidance this model actually wants.
    var recommendedSteps: Int { distillation.steps }
    var recommendedGuidance: Double { distillation.guidance }

    /// Shown in the UI when a model needs a caveat.
    var warning: String? { distillation.warning }

    var resolutionDescription: String { "\(nativeWidth)x\(nativeHeight)" }

    var sizeDescription: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }

    var architectureDescription: String {
        var parts: [String] = [isXL ? "SDXL" : "SD 1.x/2.x"]
        if distillation != .none { parts.append(distillation.word) }
        if isChunked { parts.append("chunked U-Net") }
        parts.append(resolutionDescription)
        return parts.joined(separator: " · ")
    }
}

/// How the app decided whether a model can take classifier-free guidance.
enum GuidanceEvidence: Hashable {
    /// The U-Net's batch dimension, read from its metadata.
    case measured(Int)
    /// The metadata could not be read, and the name says turbo or lcm.
    case inferredFromName
    /// The metadata could not be read and the name suggests nothing.
    case assumed

    /// Shown in Settings. If a Turbo model reads anything other than
    /// "batch 1" here, the metadata is not reaching the device.
    var label: String {
        switch self {
        case let .measured(batch): return "batch \(batch), read from the model"
        case .inferredFromName: return "from the name, no metadata found"
        case .assumed: return "assumed, no metadata found"
        }
    }

    var isMeasured: Bool {
        if case .measured = self { return true }
        return false
    }
}

/// Step-distilled variants, which want wildly different settings from a base
/// model — and in one case aren't really supported at all.
enum Distillation: String, Hashable {
    case none
    case turbo
    case lcm
    /// SDXL-Lightning and its fine-tunes (RealVisXL Lightning, Juggernaut
    /// Lightning…). Progressive-adversarial distillation that, unlike Turbo,
    /// keeps a little guidance: about five steps at 1–2.
    case lightning

    /// Guessed from the folder name, which is all there is to go on: nothing
    /// in a Core ML bundle records how a model was distilled.
    static func detect(from name: String) -> Distillation {
        let lower = name.lowercased()
        if lower.contains("lightning") { return .lightning }
        if lower.contains("turbo") { return .turbo }
        if lower.contains("lcm") { return .lcm }
        return .none
    }

    var word: String {
        switch self {
        case .none: return ""
        case .turbo: return "Turbo"
        case .lcm: return "LCM"
        case .lightning: return "Lightning"
        }
    }

    /// Turbo is adversarially distilled: it runs in a handful of steps with no
    /// classifier-free guidance at all. That is where the speed comes from,
    /// and leaving guidance at 7.5 produces burnt nonsense.
    var steps: Int {
        switch self {
        case .none: return 25
        case .turbo: return 2
        case .lcm: return 8
        case .lightning: return 5
        }
    }

    var guidance: Double {
        switch self {
        case .none: return 7.5
        case .turbo: return 0
        case .lcm: return 1.5
        case .lightning: return 1.5
        }
    }

    /// Lightning's reference sampler is DPM++ with Karras sigmas; on five
    /// steps the spacing matters more than the solver. Apple's DPM-Solver
    /// supports Karras, so this is the one distillation that gets its own
    /// schedule rather than an approximation of one.
    var usesKarrasSpacing: Bool { self == .lightning }

    var warning: String? {
        switch self {
        case .none, .lightning:
            return nil
        case .turbo:
            return "Turbo wants 1-4 steps and no guidance. Apple's pipeline has no trailing timestep spacing, so this runs a little off its reference setup."
        case .lcm:
            return "Apple's pipeline has no LCM scheduler, so an LCM model gets driven by a solver it wasn't distilled for. Expect soft, washed-out results — Turbo is the distillation that actually works on device."
        }
    }
}

/// Decides whether a folder is a usable set of Core ML diffusion resources.
enum ModelValidator {

    /// Files Apple's pipeline needs at the resource root.
    static func isResourceRoot(_ url: URL) -> Bool {
        let fm = FileManager.default
        func exists(_ name: String) -> Bool {
            fm.fileExists(atPath: url.appendingPathComponent(name).path)
        }
        guard exists("merges.txt"), exists("vocab.json") else { return false }
        guard exists("TextEncoder.mlmodelc"), exists("VAEDecoder.mlmodelc") else { return false }
        let hasUnet = exists("Unet.mlmodelc")
        let hasChunks = exists("UnetChunk1.mlmodelc") && exists("UnetChunk2.mlmodelc")
        return hasUnet || hasChunks
    }

    /// Looks for a resource root at `url` or shallowly beneath it.
    ///
    /// This is what makes the Files drop-in folder forgiving: people unzip an
    /// archive and get `MyModel/split_einsum/compiled/…`, and we find it
    /// instead of telling them the model is invalid.
    static func findResourceRoot(in url: URL, maxDepth: Int = 3) -> URL? {
        if isResourceRoot(url) { return url }
        guard maxDepth > 0 else { return nil }
        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(
            at: url, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]
        ) else { return nil }
        // Deterministic order so the same drop always resolves the same way.
        for child in children.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let isDirectory = (try? child.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
            guard isDirectory, !child.lastPathComponent.hasSuffix(".mlmodelc") else { continue }
            if let found = findResourceRoot(in: child, maxDepth: maxDepth - 1) { return found }
        }
        return nil
    }

    /// Builds an `InstalledModel` for a dropped-in or downloaded folder.
    static func inspect(folder: URL) -> InstalledModel? {
        guard let root = findResourceRoot(in: folder) else { return nil }
        let fm = FileManager.default
        func exists(_ name: String) -> Bool {
            fm.fileExists(atPath: root.appendingPathComponent(name).path)
        }
        let distillation = Distillation.detect(from: folder.lastPathComponent)
        let isXL = exists("TextEncoder2.mlmodelc")
        let measured = nativeSize(resourcesAt: root)
        let fallback = isXL ? 1024 : 512

        return InstalledModel(
            id: folder.lastPathComponent,
            resourcesURL: root,
            displayName: prettify(folder.lastPathComponent),
            isXL: isXL,
            isChunked: !exists("Unet.mlmodelc"),
            hasVAEEncoder: exists("VAEEncoder.mlmodelc"),
            sizeBytes: directorySize(folder),
            nativeWidth: measured?.width ?? fallback,
            nativeHeight: measured?.height ?? fallback,
            distillation: distillation,
            // Read it from the model when we can. When we can't — the
            // parser is proven against the real file, so that means the
            // metadata isn't there — fall back to what the name says, because
            // assuming guidance works is what fails a Turbo model outright.
            guidanceEvidence: unetBatchSize(resourcesAt: root).map { .measured($0) }
                ?? (distillation == .none ? .assumed : .inferredFromName)
        )
    }

    /// The batch dimension the U-Net was converted for: 2 for a normal model
    /// that does classifier-free guidance, 1 for a guidance-free one such as
    /// SD-Turbo.
    static func unetBatchSize(resourcesAt root: URL) -> Int? {
        for unet in ["Unet.mlmodelc", "UnetChunk1.mlmodelc"] {
            let url = root
                .appendingPathComponent(unet, isDirectory: true)
                .appendingPathComponent("metadata.json")
            guard let data = try? Data(contentsOf: url),
                  let parsed = try? JSONSerialization.jsonObject(with: data)
            else { continue }
            let entries = (parsed as? [[String: Any]]) ?? [(parsed as? [String: Any]) ?? [:]]
            for entry in entries {
                guard let inputs = entry["inputSchema"] as? [[String: Any]] else { continue }
                for wanted in ["encoder_hidden_states", "sample"] {
                    for input in inputs where input["name"] as? String == wanted {
                        guard let text = input["shape"] as? String else { continue }
                        let numbers = text
                            .components(separatedBy: CharacterSet(charactersIn: "[], "))
                            .compactMap { Int($0) }
                        if let batch = numbers.first, batch > 0 { return batch }
                    }
                }
            }
        }
        return nil
    }

    /// Reads the resolution a model was converted at out of the U-Net's
    /// `metadata.json`, via its latent `sample` input: the shape is
    /// `[batch, channels, height/8, width/8]`, because the VAE scales by 8.
    ///
    /// Two traps in that file, both of which fail silently if you guess at
    /// them: the root is a JSON *array*, and `shape` is a *string* like
    /// "[1, 4, 48, 48]" rather than an array of numbers.
    static func nativeSize(resourcesAt root: URL) -> (width: Int, height: Int)? {
        for unet in ["Unet.mlmodelc", "UnetChunk1.mlmodelc"] {
            let url = root
                .appendingPathComponent(unet, isDirectory: true)
                .appendingPathComponent("metadata.json")
            guard let data = try? Data(contentsOf: url),
                  let parsed = try? JSONSerialization.jsonObject(with: data)
            else { continue }

            let entries: [[String: Any]]
            if let array = parsed as? [[String: Any]] {
                entries = array
            } else if let single = parsed as? [String: Any] {
                entries = [single]
            } else {
                continue
            }

            for entry in entries {
                guard let inputs = entry["inputSchema"] as? [[String: Any]] else { continue }
                for input in inputs where input["name"] as? String == "sample" {
                    guard let text = input["shape"] as? String else { continue }
                    let numbers = text
                        .components(separatedBy: CharacterSet(charactersIn: "[], "))
                        .compactMap { Int($0) }
                    guard numbers.count >= 4 else { continue }
                    let height = numbers[numbers.count - 2] * 8
                    let width = numbers[numbers.count - 1] * 8
                    guard height > 0, width > 0 else { continue }
                    return (width, height)
                }
            }
        }
        return nil
    }

    static func prettify(_ folderName: String) -> String {
        folderName
            .replacingOccurrences(of: "coreml-", with: "")
            .replacingOccurrences(of: "stable-diffusion", with: "SD")
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
    }

    static func directorySize(_ url: URL) -> Int64 {
        let fm = FileManager.default
        guard let walker = fm.enumerator(
            at: url, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]
        ) else { return 0 }
        var total: Int64 = 0
        for case let item as URL in walker {
            let values = try? item.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
            if values?.isRegularFile == true, let size = values?.fileSize {
                total += Int64(size)
            }
        }
        return total
    }
}
