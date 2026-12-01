import Foundation

/// Everything needed to reproduce one image. This is the unit RanGen saves,
/// shares and re-rolls.
struct GenerationSpec: Codable, Hashable {
    /// The template as typed, slots and all.
    var template: String
    /// The slot values this roll landed on.
    var values: [String: String]
    /// The finished prompt that actually went to the model.
    var prompt: String
    /// Drives *which options* get picked.
    var optionsSeed: UInt64
    /// Drives the *image* noise. Independent, so each can be re-rolled alone.
    var imageSeed: UInt64

    /// Rolls slot values for a template. The options seed fully determines
    /// the outcome, so the same seed always produces the same combination.
    static func roll(
        template: PromptTemplate,
        slots: [Slot],
        optionsSeed: UInt64,
        imageSeed: UInt64
    ) -> GenerationSpec {
        var values: [String: String] = [:]
        // Mix the template into the stream so the same seed on a different
        // template gives a genuinely different roll.
        var generator = SplitMix64(seed: optionsSeed ^ stableHash(template.raw))
        // Resolve in template order for stability, not dictionary order.
        let byName = Dictionary(uniqueKeysWithValues: slots.map { ($0.name, $0) })
        for name in template.slotNames {
            guard let slot = byName[name] else { continue }
            if let value = slot.resolve(using: &generator) {
                values[name] = value
            }
        }
        return GenerationSpec(
            template: template.raw,
            values: values,
            prompt: template.render(values: values),
            optionsSeed: optionsSeed,
            imageSeed: imageSeed
        )
    }
}

/// A saved image plus the spec that produced it.
struct Generation: Identifiable, Codable, Hashable {
    let id: UUID
    var spec: GenerationSpec
    /// File name inside the library's images directory.
    var imageFileName: String
    var createdAt: Date
    /// Human-readable record of what made it, e.g. "SD 2.1 base (palettized)".
    var engine: String

    init(
        id: UUID = UUID(),
        spec: GenerationSpec,
        imageFileName: String,
        createdAt: Date = Date(),
        engine: String
    ) {
        self.id = id
        self.spec = spec
        self.imageFileName = imageFileName
        self.createdAt = createdAt
        self.engine = engine
    }
}
