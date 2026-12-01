import Foundation

/// A prompt with `<slot>` holes in it.
///
/// Two syntaxes are supported:
///   `<hair color>`              — looked up in `SlotCatalog`
///   `<dawn|dusk|midnight>`      — options declared inline, right in the prompt
///
/// Anything that isn't a well-formed slot is kept as literal text, so a stray
/// `<` or a `2 < 3` never breaks the parse.
struct PromptTemplate: Equatable {

    enum Token: Equatable {
        case literal(String)
        case slot(name: String, inlineOptions: [String])
    }

    let raw: String
    let tokens: [Token]

    init(_ raw: String) {
        self.raw = raw
        self.tokens = Self.parse(raw)
    }

    // MARK: - Parsing

    private static func parse(_ raw: String) -> [Token] {
        var tokens: [Token] = []
        var literal = ""
        var index = raw.startIndex

        func flushLiteral() {
            if !literal.isEmpty {
                tokens.append(.literal(literal))
                literal = ""
            }
        }

        while index < raw.endIndex {
            let character = raw[index]
            guard character == "<" else {
                literal.append(character)
                index = raw.index(after: index)
                continue
            }

            // Look for a closing ">" with no newline and no nested "<" between.
            var scan = raw.index(after: index)
            var inner = ""
            var closed = false
            while scan < raw.endIndex {
                let c = raw[scan]
                if c == ">" { closed = true; break }
                if c == "<" || c.isNewline { break }
                inner.append(c)
                scan = raw.index(after: scan)
            }

            let trimmed = inner.trimmingCharacters(in: .whitespaces)
            guard closed, !trimmed.isEmpty else {
                // Not a slot — treat the "<" as ordinary text.
                literal.append(character)
                index = raw.index(after: index)
                continue
            }

            flushLiteral()
            if trimmed.contains("|") {
                let options = trimmed
                    .split(separator: "|", omittingEmptySubsequences: true)
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
                tokens.append(.slot(name: trimmed, inlineOptions: options))
            } else {
                tokens.append(.slot(name: trimmed, inlineOptions: []))
            }
            index = raw.index(after: scan)
        }

        flushLiteral()
        return tokens
    }

    // MARK: - Slots

    /// Slot names in the order they appear, deduplicated. A name repeated in
    /// the template is one slot, so `<mood> ... <mood>` always agrees with
    /// itself.
    var slotNames: [String] {
        var seen = Set<String>()
        var ordered: [String] = []
        for token in tokens {
            guard case let .slot(name, _) = token else { continue }
            if seen.insert(name).inserted { ordered.append(name) }
        }
        return ordered
    }

    /// Inline options declared for a slot name, if it used the `a|b|c` form.
    func inlineOptions(for name: String) -> [String] {
        for token in tokens {
            if case let .slot(slotName, options) = token, slotName == name, !options.isEmpty {
                return options
            }
        }
        return []
    }

    var hasSlots: Bool { !slotNames.isEmpty }

    // MARK: - Rendering

    /// Substitutes values into the template. A slot with no value is rendered
    /// as its own name, so an unfilled prompt still reads sensibly.
    func render(values: [String: String]) -> String {
        var output = ""
        for token in tokens {
            switch token {
            case let .literal(text):
                output += text
            case let .slot(name, inline):
                if let value = values[name], !value.isEmpty {
                    output += value
                } else if inline.count == 1 {
                    output += inline[0]
                } else {
                    output += name.contains("|") ? (inline.first ?? name) : name
                }
            }
        }
        return Self.tidy(output)
    }

    /// Cleans up the seams left by substitution — doubled spaces, a space
    /// before a comma, trailing punctuation pile-ups.
    static func tidy(_ text: String) -> String {
        var result = text
        for (pattern, replacement) in [
            ("[ \\t]+", " "),
            (" +([,.;:!?])", "$1"),
            ("(,\\s*){2,}", ", "),
            ("^[\\s,]+", ""),
            ("[\\s,]+$", ""),
        ] {
            result = result.replacingOccurrences(
                of: pattern, with: replacement,
                options: .regularExpression
            )
        }
        return result
    }
}
