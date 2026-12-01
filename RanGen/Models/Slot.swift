import Foundation

/// One `<hole>` in the template, plus the options it can be filled with.
struct Slot: Identifiable, Hashable, Codable {

    /// Where a slot's options came from — drives the little badge in the UI.
    enum Source: String, Codable, Hashable {
        case catalog     // built into SlotCatalog
        case inline      // declared in the prompt as <a|b|c>
        case generated   // invented by the on-device language model
        case custom      // typed in by hand
        case empty       // no options yet

        var badge: String? {
            switch self {
            case .catalog: return nil
            case .inline: return "inline"
            case .generated: return "AI"
            case .custom: return "custom"
            case .empty: return "empty"
            }
        }
    }

    /// How this slot gets filled on the next roll.
    enum Choice: Hashable, Codable {
        case random
        case pinned(String)

        var pinnedValue: String? {
            if case let .pinned(value) = self { return value }
            return nil
        }

        var isRandom: Bool { self == .random }
    }

    /// The slot name exactly as written in the template — also its identity.
    let name: String
    var options: [String]
    var choice: Choice
    var source: Source

    var id: String { name }

    init(name: String, options: [String], source: Source, choice: Choice = .random) {
        self.name = name
        self.options = options
        self.source = source
        self.choice = choice
    }

    /// A display label — inline slots are named by their own option list,
    /// which is unreadable, so shorten it.
    var displayName: String {
        guard name.contains("|") else { return name }
        let parts = name.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        let head = parts.prefix(2).joined(separator: " / ")
        return parts.count > 2 ? "\(head) / …" : head
    }

    var isPinned: Bool { choice.pinnedValue != nil }

    /// Resolves this slot with the given generator.
    ///
    /// A pinned slot still *draws* from the generator and then throws the
    /// result away. That looks wasteful but it is the point: every slot
    /// consumes exactly one value from the stream whether it is pinned or
    /// not, so pinning one option never shifts what the other slots roll.
    func resolve(using generator: inout SplitMix64) -> String? {
        let draw = generator.next()
        if let pinned = choice.pinnedValue { return pinned }
        guard !options.isEmpty else { return nil }
        return options[Int(draw % UInt64(options.count))]
    }

    /// Builds a slot for a template name, preferring inline options, then the
    /// catalog, then nothing.
    static func make(name: String, inlineOptions: [String]) -> Slot {
        if !inlineOptions.isEmpty {
            return Slot(name: name, options: inlineOptions, source: .inline)
        }
        let catalogOptions = SlotCatalog.options(for: name)
        if !catalogOptions.isEmpty {
            return Slot(name: name, options: catalogOptions, source: .catalog)
        }
        return Slot(name: name, options: [], source: .empty)
    }
}
