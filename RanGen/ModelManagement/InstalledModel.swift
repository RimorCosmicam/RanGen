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

    /// The resolution the model was converted at. Apple's SDXL conversions are
    /// 1024; the SD 1.5/2.1 ones are 512.
    var nativeSide: Int { isXL ? 1024 : 512 }

    var sizeDescription: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }

    var architectureDescription: String {
        var parts: [String] = [isXL ? "SDXL" : "SD 1.x/2.x"]
        if isChunked { parts.append("chunked U-Net") }
        parts.append("\(nativeSide)×\(nativeSide)")
        return parts.joined(separator: " · ")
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
        return InstalledModel(
            id: folder.lastPathComponent,
            resourcesURL: root,
            displayName: prettify(folder.lastPathComponent),
            isXL: exists("TextEncoder2.mlmodelc"),
            isChunked: !exists("Unet.mlmodelc"),
            hasVAEEncoder: exists("VAEEncoder.mlmodelc"),
            sizeBytes: directorySize(folder)
        )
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
