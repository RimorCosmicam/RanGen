import Foundation
import Observation

/// Owns the on-disk model folder and what's in it.
///
/// The folder lives in the app's Documents directory and the app declares
/// `UIFileSharingEnabled`, so it shows up in Files under
/// **On My iPhone › RanGen › Models**. Anything valid dropped in there is
/// picked up on the next refresh — no app update, no download, no re-signing.
@Observable
@MainActor
final class ModelLibrary {

    private(set) var models: [InstalledModel] = []
    private(set) var isScanning = false
    private(set) var isImporting = false
    var lastError: String?

    private let fileManager = FileManager.default

    var documentsURL: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    var modelsURL: URL {
        documentsURL.appendingPathComponent("Models", isDirectory: true)
    }

    init() {
        prepareFolders()
        refresh()
    }

    // MARK: - Folders

    /// Creates Models/ and leaves a note in it explaining the drop-in format,
    /// because the folder is the user interface here.
    func prepareFolders() {
        do {
            try fileManager.createDirectory(at: modelsURL, withIntermediateDirectories: true)
        } catch {
            lastError = "Couldn't create the Models folder: \(error.localizedDescription)"
            return
        }

        let readme = modelsURL.appendingPathComponent("READ ME — how to add a model.txt")
        guard !fileManager.fileExists(atPath: readme.path) else { return }
        let text = """
        RanGen — dropping in your own models
        ====================================

        Put each model in its OWN FOLDER inside this Models folder.

        A folder counts as a model when it contains (at any level, RanGen will
        go looking a few folders deep):

            merges.txt
            vocab.json
            TextEncoder.mlmodelc
            VAEDecoder.mlmodelc
            Unet.mlmodelc          (or UnetChunk1.mlmodelc + UnetChunk2.mlmodelc)

        Optional, used when present:

            VAEEncoder.mlmodelc    (needed only for image-to-image)
            TextEncoder2.mlmodelc  (marks the model as SDXL, 1024x1024)

        Where to get them
        -----------------
        Any Core ML conversion of Stable Diffusion works. Good sources:

          huggingface.co/apple              — official conversions
          huggingface.co/coreml-community   — community + anime models

        Most community models ship as a .zip. Download it in Safari, tap it in
        Files to unzip (iOS does this natively), then drag the unzipped folder
        in here. Prefer builds with "split_einsum" in the name — those are
        compiled for the Neural Engine and are much faster on iPhone.

        Converting your own
        -------------------
        Use Apple's converter on a Mac:

          pip install -e git+https://github.com/apple/ml-stable-diffusion
          python -m python_coreml_stable_diffusion.torch2coreml \\
            --convert-unet --convert-text-encoder --convert-vae-decoder \\
            --model-version <hf-model-id> --bundle-resources-for-swift-cli \\
            --attention-implementation SPLIT_EINSUM_V2 -o out

        The folder you want is out/Resources.

        In RanGen, go to Settings then Models and pull down to refresh.
        """
        try? text.write(to: readme, atomically: true, encoding: .utf8)
    }

    // MARK: - Scanning

    func refresh() {
        isScanning = true
        defer { isScanning = false }

        guard let entries = try? fileManager.contentsOfDirectory(
            at: modelsURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            models = []
            return
        }

        models = entries
            .filter { url in
                // Skip the README and any half-finished download.
                guard !url.lastPathComponent.hasPrefix(".incoming") else { return false }
                let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
                return isDirectory
            }
            .compactMap { ModelValidator.inspect(folder: $0) }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    /// Folders that are present but not usable — worth surfacing, since a
    /// silently ignored 2 GB download is maddening.
    func unusableFolderNames() -> [String] {
        guard let entries = try? fileManager.contentsOfDirectory(
            at: modelsURL, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]
        ) else { return [] }
        return entries.compactMap { url -> String? in
            let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
            guard isDirectory, !url.lastPathComponent.hasPrefix(".incoming") else { return nil }
            return ModelValidator.inspect(folder: url) == nil ? url.lastPathComponent : nil
        }
        .sorted()
    }

    // MARK: - Import

    /// Copies a folder the user picked in the Files browser into Models/.
    func importFolder(at pickedURL: URL) async {
        isImporting = true
        defer { isImporting = false }

        let scoped = pickedURL.startAccessingSecurityScopedResource()
        defer { if scoped { pickedURL.stopAccessingSecurityScopedResource() } }

        guard ModelValidator.findResourceRoot(in: pickedURL) != nil else {
            lastError = """
            That folder doesn't look like a Core ML diffusion model — \
            it needs TextEncoder.mlmodelc, VAEDecoder.mlmodelc, a U-Net, \
            merges.txt and vocab.json somewhere inside.
            """
            return
        }

        let destination = uniqueDestination(for: pickedURL.lastPathComponent)
        do {
            try await Task.detached(priority: .userInitiated) { [fileManager] in
                try fileManager.copyItem(at: pickedURL, to: destination)
            }.value
        } catch {
            lastError = "Couldn't copy that model in: \(error.localizedDescription)"
            try? fileManager.removeItem(at: destination)
            return
        }
        refresh()
    }

    func uniqueDestination(for name: String) -> URL {
        var candidate = modelsURL.appendingPathComponent(name, isDirectory: true)
        var suffix = 2
        while fileManager.fileExists(atPath: candidate.path) {
            candidate = modelsURL.appendingPathComponent("\(name) \(suffix)", isDirectory: true)
            suffix += 1
        }
        return candidate
    }

    // MARK: - Delete

    func delete(_ model: InstalledModel) {
        let folder = modelsURL.appendingPathComponent(model.id, isDirectory: true)
        do {
            try fileManager.removeItem(at: folder)
        } catch {
            lastError = "Couldn't delete that model: \(error.localizedDescription)"
        }
        refresh()
    }
}
