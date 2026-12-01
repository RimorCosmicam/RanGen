import Foundation
import Observation

/// Downloads a model's compiled `.mlmodelc` tree from Hugging Face, one file
/// at a time, straight into the Models folder.
///
/// Deliberately no archive handling: the repos listed in `ModelCatalog`
/// publish plain file trees, so there is nothing to unzip and nothing to add
/// as a dependency. Files land in a hidden `.incoming-*` folder and are moved
/// into place only once every byte has arrived, so a cancelled or failed
/// download can never leave a half-model that looks installed.
@Observable
@MainActor
final class ModelDownloader {

    enum Phase: Equatable {
        case idle
        case listing
        case downloading
        case installing
        case failed(String)

        var isBusy: Bool {
            self == .listing || self == .downloading || self == .installing
        }
    }

    private(set) var phase: Phase = .idle
    private(set) var activeModelID: String?
    private(set) var completedBytes: Int64 = 0
    private(set) var totalBytes: Int64 = 0
    private(set) var currentFileName: String = ""

    private var task: Task<Void, Never>?
    private var downloader: SequentialFileDownloader?

    var fraction: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1.0, Double(completedBytes) / Double(totalBytes))
    }

    var progressDescription: String {
        let done = ByteCountFormatter.string(fromByteCount: completedBytes, countStyle: .file)
        let total = ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
        return "\(done) of \(total)"
    }

    func isDownloading(_ model: CatalogModel) -> Bool {
        activeModelID == model.id && phase.isBusy
    }

    // MARK: - Driving

    func start(_ model: CatalogModel, library: ModelLibrary) {
        guard task == nil else { return }
        activeModelID = model.id
        completedBytes = 0
        totalBytes = model.approxBytes
        currentFileName = ""
        phase = .listing

        task = Task { [weak self] in
            guard let self else { return }
            do {
                try await self.run(model, library: library)
                self.phase = .idle
            } catch is CancellationError {
                self.phase = .idle
            } catch {
                self.phase = .failed(error.localizedDescription)
            }
            self.activeModelID = nil
            self.task = nil
        }
    }

    func cancel() {
        downloader?.cancel()
        task?.cancel()
        task = nil
        downloader = nil
        phase = .idle
        activeModelID = nil
    }

    // MARK: - Work

    private func run(_ model: CatalogModel, library: ModelLibrary) async throws {
        let files = try await listFiles(model)
        guard !files.isEmpty else {
            throw DownloadError.emptyManifest(model.repo)
        }
        totalBytes = files.reduce(0) { $0 + max($1.size, 0) }
        if totalBytes == 0 { totalBytes = model.approxBytes }

        let staging = library.modelsURL
            .appendingPathComponent(".incoming-\(model.id)", isDirectory: true)
        try? FileManager.default.removeItem(at: staging)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)

        phase = .downloading
        let downloader = SequentialFileDownloader()
        self.downloader = downloader

        do {
            for file in files {
                try Task.checkCancellation()
                currentFileName = file.displayName

                guard let source = file.remoteURL(repo: model.repo) else { continue }
                let destination = staging.appendingPathComponent(file.relativePath)
                try FileManager.default.createDirectory(
                    at: destination.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )

                let temporary = try await downloader.fetch(source) { [weak self] delta in
                    Task { @MainActor in
                        self?.completedBytes += delta
                    }
                }
                try? FileManager.default.removeItem(at: destination)
                try FileManager.default.moveItem(at: temporary, to: destination)
            }
        } catch {
            downloader.finish()
            self.downloader = nil
            try? FileManager.default.removeItem(at: staging)
            throw error
        }

        downloader.finish()
        self.downloader = nil

        phase = .installing
        guard ModelValidator.findResourceRoot(in: staging) != nil else {
            try? FileManager.default.removeItem(at: staging)
            throw DownloadError.incompleteModel
        }

        let destination = library.uniqueDestination(for: model.id)
        try FileManager.default.moveItem(at: staging, to: destination)
        completedBytes = totalBytes
        library.refresh()
    }

    // MARK: - Manifest

    struct RemoteFile {
        let relativePath: String
        let size: Int64

        var displayName: String {
            (relativePath as NSString).lastPathComponent
        }

        func remoteURL(repo: String) -> URL? {
            // Hugging Face serves raw blobs from /resolve/main/<path>.
            var components = URLComponents()
            components.scheme = "https"
            components.host = "huggingface.co"
            components.path = "/\(repo)/resolve/main/\(fullPath)"
            return components.url
        }

        fileprivate var fullPath: String = ""
    }

    private struct ManifestResponse: Decodable {
        struct Sibling: Decodable {
            let rfilename: String
            let size: Int64?
        }
        let siblings: [Sibling]?
    }

    /// Asks Hugging Face what's in the repo, then keeps just the files under
    /// the model's compiled-resources prefix.
    private func listFiles(_ model: CatalogModel) async throws -> [RemoteFile] {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "huggingface.co"
        components.path = "/api/models/\(model.repo)"
        components.queryItems = [URLQueryItem(name: "blobs", value: "true")]
        guard let url = components.url else { throw DownloadError.badRepo(model.repo) }

        let (data, response) = try await URLSession.shared.data(from: url)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw DownloadError.httpStatus(http.statusCode, model.repo)
        }

        let manifest = try JSONDecoder().decode(ManifestResponse.self, from: data)
        // Some repos keep the compiled resources at the repo root, in which
        // case there is no prefix to strip at all.
        let prefix = model.pathPrefix.isEmpty
            ? ""
            : (model.pathPrefix.hasSuffix("/") ? model.pathPrefix : model.pathPrefix + "/")

        return (manifest.siblings ?? []).compactMap { sibling -> RemoteFile? in
            guard prefix.isEmpty || sibling.rfilename.hasPrefix(prefix) else { return nil }
            let relative = String(sibling.rfilename.dropFirst(prefix.count))
            guard !relative.isEmpty, !relative.hasSuffix(".DS_Store") else { return nil }
            // At the repo root, skip the housekeeping files that aren't part
            // of the model.
            if prefix.isEmpty, !relative.contains("/") {
                let keep = ["merges.txt", "vocab.json"]
                guard keep.contains(relative) else { return nil }
            }
            var file = RemoteFile(relativePath: relative, size: sibling.size ?? 0)
            file.fullPath = sibling.rfilename
            return file
        }
        // Smallest first: the manifest and config files arrive almost
        // instantly, so progress starts moving immediately instead of sitting
        // at zero through a 650 MB U-Net.
        .sorted { $0.size < $1.size }
    }

    enum DownloadError: LocalizedError {
        case badRepo(String)
        case httpStatus(Int, String)
        case emptyManifest(String)
        case incompleteModel

        var errorDescription: String? {
            switch self {
            case let .badRepo(repo):
                return "Couldn't build a URL for \(repo)."
            case let .httpStatus(code, repo):
                return "Hugging Face returned HTTP \(code) for \(repo)."
            case let .emptyManifest(repo):
                return "No matching files found in \(repo). The repo layout may have changed."
            case .incompleteModel:
                return "The download finished but the result isn't a complete model."
            }
        }
    }
}

/// A small wrapper that turns `URLSessionDownloadTask` into something
/// `await`-able while still reporting byte-level progress.
///
/// `URLSession`'s own async `download(from:)` gives no progress callbacks, and
/// streaming 650 MB through `AsyncBytes` a byte at a time is far too slow — so
/// this drives the delegate API directly.
final class SequentialFileDownloader: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {

    private lazy var session: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 60
        configuration.timeoutIntervalForResource = 60 * 60
        return URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
    }()

    private var continuation: CheckedContinuation<URL, Error>?
    private var onDelta: (@Sendable (Int64) -> Void)?
    private var activeTask: URLSessionDownloadTask?

    func fetch(_ url: URL, onDelta: @escaping @Sendable (Int64) -> Void) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            self.onDelta = onDelta
            let task = session.downloadTask(with: url)
            self.activeTask = task
            task.resume()
        }
    }

    func cancel() {
        activeTask?.cancel()
    }

    /// Tears down the session. Required because a delegate-backed URLSession
    /// retains its delegate — without this the downloader never deallocates.
    func finish() {
        session.invalidateAndCancel()
    }

    private func resume(_ result: Result<URL, Error>) {
        guard let continuation else { return }
        self.continuation = nil
        continuation.resume(with: result)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        onDelta?(bytesWritten)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        if let http = downloadTask.response as? HTTPURLResponse,
           !(200..<300).contains(http.statusCode) {
            resume(.failure(URLError(.badServerResponse)))
            return
        }
        // `location` is deleted the moment this method returns, so the move
        // has to happen synchronously, right here.
        let holding = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        do {
            try FileManager.default.moveItem(at: location, to: holding)
            resume(.success(holding))
        } catch {
            resume(.failure(error))
        }
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        if let error {
            resume(.failure(error))
        }
    }
}
