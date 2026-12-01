import Foundation
import Observation

#if canImport(FoundationModels)
import FoundationModels
#endif

/// Invents dropdown options using the on-device language model.
///
/// This is the thing the built-in catalog can never do: the catalog knows
/// about 36 kinds of slot, but you can type `<cyberpunk prosthetic>` or
/// `<obscure regional pastry>` and get twenty usable options for it anyway —
/// offline, on device, with nothing leaving the phone.
///
/// Guarded by `#if canImport(FoundationModels)` so the app still compiles
/// against SDKs that predate the framework.
@Observable
@MainActor
final class OptionInventor {

    enum Status: Equatable {
        case ready
        case unsupported(String)

        var isReady: Bool { self == .ready }

        var explanation: String {
            switch self {
            case .ready:
                return "Apple's on-device model is ready. Nothing leaves your phone."
            case let .unsupported(reason):
                return reason
            }
        }
    }

    private(set) var isWorking = false
    var lastError: String?

    /// Whether the on-device model can be used right now.
    static var status: Status {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return .ready
            case let .unavailable(reason):
                return .unsupported(Self.describe(reason))
            @unknown default:
                return .unsupported("Apple's on-device model is unavailable on this device.")
            }
        }
        return .unsupported("Generating options needs iOS 26 or later.")
        #else
        return .unsupported("This build was compiled without the Foundation Models framework.")
        #endif
    }

    #if canImport(FoundationModels)
    @available(iOS 26.0, *)
    private static func describe(_ reason: SystemLanguageModel.Availability.UnavailableReason) -> String {
        switch reason {
        case .deviceNotEligible:
            return "This device doesn't support Apple Intelligence."
        case .appleIntelligenceNotEnabled:
            return "Turn on Apple Intelligence in Settings to generate option lists."
        case .modelNotReady:
            return "Apple's on-device model is still downloading. Try again shortly."
        @unknown default:
            return "Apple's on-device model is unavailable right now."
        }
    }
    #endif

    // MARK: - Options

    /// Asks for `count` fresh options for a slot, avoiding anything already
    /// in the list.
    func inventOptions(
        slotName: String,
        existing: [String],
        count: Int = 16
    ) async -> [String] {
        isWorking = true
        defer { isWorking = false }
        lastError = nil

        let avoid = existing.isEmpty
            ? ""
            : "\n\nAlready in the list — do not repeat these or produce near-duplicates:\n"
                + existing.prefix(40).map { "- \($0)" }.joined(separator: "\n")

        let instructions = """
        You write option lists for an image-prompt generator. You will be given \
        the name of a slot, and you reply with concrete, vivid options that \
        could be dropped straight into an image prompt.

        Rules:
        - One option per line. Nothing else — no numbering, no bullets, no \
        commentary, no headings.
        - Each option is a short noun phrase or fragment, 1 to 6 words, \
        lowercase unless it's a proper noun.
        - Options must be visually distinct from each other.
        - No quotation marks around options.
        """

        let prompt = """
        Slot name: \(slotName)

        Write \(count) options for this slot.\(avoid)
        """

        guard let raw = await respond(instructions: instructions, prompt: prompt) else {
            return []
        }
        return Self.parseList(raw, excluding: existing, limit: count)
    }

    /// Invents a whole template, slots and all.
    func inventTemplate(theme: String) async -> String? {
        isWorking = true
        defer { isWorking = false }
        lastError = nil

        let knownSlots = SlotCatalog.allKeys.joined(separator: ", ")
        let instructions = """
        You write prompt templates for an image generator. A template is one \
        line of text with placeholder slots in angle brackets, like:

        <hair color> anime girl, <pose> at <place>, looking up at the sky, <art style>, <lighting>

        Rules:
        - Reply with the template only. One line. No explanation, no quotes.
        - Use between 3 and 6 slots.
        - Prefer slot names from this list where they fit: \(knownSlots)
        - The text between slots should read naturally.
        """

        let prompt = theme.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Write one template on any subject you like."
            : "Write one template on this theme: \(theme)"

        guard let raw = await respond(instructions: instructions, prompt: prompt) else {
            return nil
        }
        let line = raw
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first(where: { $0.contains("<") && $0.contains(">") })
        return line?.trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
    }

    // MARK: - Model plumbing

    private func respond(instructions: String, prompt: String) async -> String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            guard case .available = SystemLanguageModel.default.availability else {
                lastError = Self.status.explanation
                return nil
            }
            do {
                let session = LanguageModelSession(instructions: instructions)
                let response = try await session.respond(to: prompt)
                return response.content
            } catch {
                lastError = "The on-device model couldn't finish: \(error.localizedDescription)"
                return nil
            }
        }
        #endif
        lastError = Self.status.explanation
        return nil
    }

    // MARK: - Parsing

    /// Turns a model's reply into a clean option list.
    ///
    /// Models drift towards bullets and numbering however firmly you ask them
    /// not to, so strip that defensively rather than trusting the format.
    static func parseList(_ raw: String, excluding existing: [String], limit: Int) -> [String] {
        let existingKeys = Set(existing.map { normalizeKey($0) })
        var seen = Set<String>()
        var result: [String] = []

        for line in raw.split(whereSeparator: \.isNewline) {
            var text = String(line).trimmingCharacters(in: .whitespaces)

            // Leading "1. ", "1) ", "- ", "* ", "• ".
            text = text.replacingOccurrences(
                of: "^\\s*(?:[0-9]{1,3}\\s*[.):]|[-*•–—])\\s*",
                with: "",
                options: .regularExpression
            )
            text = text.trimmingCharacters(in: CharacterSet(charactersIn: "\"'`“”‘’ "))
            text = text.trimmingCharacters(in: .whitespaces)

            guard !text.isEmpty, text.count <= 80 else { continue }
            // Drop anything that reads like prose or a heading.
            guard !text.hasSuffix(":"), text.split(separator: " ").count <= 8 else { continue }

            let key = normalizeKey(text)
            guard !key.isEmpty, !existingKeys.contains(key), seen.insert(key).inserted else { continue }

            result.append(text)
            if result.count >= limit { break }
        }
        return result
    }

    /// Collapses a option to a comparison key.
    ///
    /// Punctuation becomes a space rather than being deleted, so "jet-black"
    /// and "jet black" compare equal — models love to hyphenate, and without
    /// this the duplicate filter lets both through.
    private static func normalizeKey(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: "[^a-z0-9]+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }
}
