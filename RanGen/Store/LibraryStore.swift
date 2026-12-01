import Foundation
import Observation
import UIKit

/// The saved-images library: PNGs on disk plus a JSON index of the specs that
/// made them.
///
/// Storing the spec alongside the pixels is the whole point — it means any
/// saved image can be re-rolled later with the same options and a new seed,
/// or reopened as a starting template months after the fact.
@Observable
@MainActor
final class LibraryStore {

    private(set) var items: [Generation] = []
    var lastError: String?

    private let fileManager = FileManager.default

    private var rootURL: URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Library", isDirectory: true)
    }

    private var imagesURL: URL {
        rootURL.appendingPathComponent("Images", isDirectory: true)
    }

    private var indexURL: URL {
        rootURL.appendingPathComponent("index.json")
    }

    init() {
        try? fileManager.createDirectory(at: imagesURL, withIntermediateDirectories: true)
        load()
    }

    // MARK: - Persistence

    private func load() {
        guard let data = try? Data(contentsOf: indexURL) else {
            items = []
            return
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            items = try decoder.decode([Generation].self, from: data)
                .sorted { $0.createdAt > $1.createdAt }
        } catch {
            // A corrupt index shouldn't cost the images — rebuild from them.
            items = []
            lastError = "The library index couldn't be read, so it was reset."
        }
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            let data = try encoder.encode(items)
            try data.write(to: indexURL, options: .atomic)
        } catch {
            lastError = "Couldn't save the library: \(error.localizedDescription)"
        }
    }

    // MARK: - Items

    func url(for generation: Generation) -> URL {
        imagesURL.appendingPathComponent(generation.imageFileName)
    }

    func image(for generation: Generation) -> UIImage? {
        UIImage(contentsOfFile: url(for: generation).path)
    }

    /// Writes the PNG and records the spec. Returns the stored item.
    @discardableResult
    func add(image: UIImage, spec: GenerationSpec, engine: String) -> Generation? {
        let id = UUID()
        let fileName = "\(id.uuidString).png"
        guard let data = image.pngData() else {
            lastError = "Couldn't encode that image as a PNG."
            return nil
        }
        let destination = imagesURL.appendingPathComponent(fileName)
        do {
            try data.write(to: destination, options: .atomic)
        } catch {
            lastError = "Couldn't write that image: \(error.localizedDescription)"
            return nil
        }

        let generation = Generation(
            id: id, spec: spec, imageFileName: fileName, engine: engine
        )
        items.insert(generation, at: 0)
        persist()
        return generation
    }

    func delete(_ generation: Generation) {
        try? fileManager.removeItem(at: url(for: generation))
        items.removeAll { $0.id == generation.id }
        persist()
    }

    func deleteAll() {
        for item in items {
            try? fileManager.removeItem(at: url(for: item))
        }
        items = []
        persist()
    }

    var totalSizeDescription: String {
        let bytes = ModelValidator.directorySize(imagesURL)
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
