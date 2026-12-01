import Foundation

/// SplitMix64 — small, fast, and above all *deterministic*.
///
/// `Swift.Hasher` is seeded per-process, so anything built on it changes
/// between launches. RanGen's whole promise is "same seed, same result",
/// so every random decision in the app flows through this.
struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed
    }

    mutating func next() -> UInt64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

extension UInt64 {
    /// A fresh seed from the system CSPRNG.
    static func freshSeed() -> UInt64 {
        .random(in: UInt64.min ... UInt64.max)
    }

    /// Short, human-shareable form shown in the UI — "7F3A-91C4".
    var seedCode: String {
        let hex = String(format: "%016llX", self)
        let a = hex.prefix(4)
        let b = hex.dropFirst(4).prefix(4)
        return "\(a)-\(b)"
    }

    /// Parses a code produced by `seedCode`, or a plain decimal/hex number.
    init?(seedCode raw: String) {
        let cleaned = raw.uppercased().filter { $0.isHexDigit }
        guard !cleaned.isEmpty, cleaned.count <= 16, let v = UInt64(cleaned, radix: 16) else { return nil }
        self = v
    }

    /// Core ML's diffusion pipelines take a 32-bit seed.
    var truncatedToUInt32: UInt32 { UInt32(truncatingIfNeeded: self) }
}

/// FNV-1a. Stable across launches, platforms and OS versions — unlike `hashValue`.
func stableHash(_ string: String) -> UInt64 {
    var hash: UInt64 = 0xcbf2_9ce4_8422_2325
    for byte in string.utf8 {
        hash ^= UInt64(byte)
        hash = hash &* 0x0000_0100_0000_01B3
    }
    return hash
}

extension Array {
    /// Picks an element using an explicit generator. Returns nil when empty.
    func seededPick(using generator: inout SplitMix64) -> Element? {
        guard !isEmpty else { return nil }
        let index = Int(generator.next() % UInt64(count))
        return self[index]
    }
}
