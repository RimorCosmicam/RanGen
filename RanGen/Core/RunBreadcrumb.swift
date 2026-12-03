import Foundation

/// Where the last generation had got to, written to disk as it goes.
///
/// When iOS kills the app for using too much memory there is no error, no
/// log and no chance to say anything — the app is simply gone. So each stage
/// of a run is written down before it starts, and the record is removed when
/// the run ends by any normal route. A record still there at the next launch
/// means the run never ended, and it says which stage killed it.
enum RunBreadcrumb {

    static var fileURL: URL = FileManager.default
        .urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("last-run-stage.txt")

    static func mark(_ stage: String) {
        try? Data(stage.utf8).write(to: fileURL, options: .atomic)
    }

    static func clear() {
        try? FileManager.default.removeItem(at: fileURL)
    }

    /// The stage an interrupted run died in, if there was one. Reading it
    /// clears it, so it's reported once.
    static func takeInterrupted() -> String? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        clear()
        let stage = String(decoding: data, as: UTF8.self)
        return stage.isEmpty ? nil : stage
    }
}
