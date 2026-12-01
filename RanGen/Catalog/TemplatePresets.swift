import Foundation

/// Starter templates. The first one is the example that started this whole app.
enum TemplatePresets {
    static let all: [String] = [
        "<hair color> anime girl, <pose> at <place>, looking up at the sky, <art style>, <lighting>",
        "a <mood> portrait of <profession>, <outfit> in <fabric>, <camera angle>, <lighting>, <color palette>",
        "<creature> in <place> at <time of day>, <weather>, <art style>, <composition>",
        "<fantasy class> resting at <place>, <expression>, <accessory>, <genre>, <art style>",
        "<animal> asleep among <flower>, <shot type>, <lens>, <film stock>, <color palette>",
        "<food> on a table by a window, <lighting>, <texture>, <medium>, <mood>",
        "a <vehicle> crossing <place> in <era>, <weather>, <art style>, <color palette>",
        "<hair style> <hair color> character with <eye color> eyes, <expression>, <outfit>, <background>, <art style>",
        "an interior of <place>, <time of day>, <lighting>, <material>, <composition>, <mood>",
        "<season> in <place>, <weather>, <background>, <color palette>, <medium>",
    ]

    static var `default`: String { all[0] }

    static func random() -> String { all.randomElement() ?? `default` }
}
