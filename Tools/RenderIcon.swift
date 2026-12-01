import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Renders the RanGen app icon at 1024x1024.
//
// MontUI: black, square, Poppins. The wordmark is Thin over Black at ONE
// size — that contrast is the logo — hung off a generous left margin, with a
// single mustard rule beneath it. Mustard is the language's poster colour,
// and an icon is the one poster-scale surface in the app.

let side = 1024.0
let fontsDirectory = URL(fileURLWithPath: CommandLine.arguments[1])
let outputURL = URL(fileURLWithPath: CommandLine.arguments[2])

// Register the shipped Poppins files so CoreText can see them by name.
for file in ["poppins_thin.ttf", "poppins_black.ttf"] {
    let url = fontsDirectory.appendingPathComponent(file)
    guard CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil) else {
        FileHandle.standardError.write("could not register \(file)\n".data(using: .utf8)!)
        exit(1)
    }
}

func font(_ name: String, _ size: CGFloat) -> CTFont {
    let created = CTFontCreateWithName(name as CFString, size, nil)
    // CTFontCreateWithName silently substitutes a fallback, so verify we got
    // what we asked for rather than shipping an icon in Helvetica.
    let actual = CTFontCopyPostScriptName(created) as String
    guard actual == name else {
        FileHandle.standardError.write("wanted \(name), got \(actual)\n".data(using: .utf8)!)
        exit(1)
    }
    return created
}

// Design figures, as fractions of the side so they scale exactly.
let margin = side * 0.100
let type = side * 0.340
let topBaseline = side * 0.430      // "ran"
let bottomBaseline = side * 0.723   // "Gen"
let ruleTop = side * 0.781
let ruleHeight = side * 0.0234

let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let context = CGContext(
    data: nil, width: Int(side), height: Int(side),
    bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
) else { exit(1) }

// The icon is fully opaque black — iOS applies its own corner mask, so the
// artwork itself stays square.
context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
context.fill(CGRect(x: 0, y: 0, width: side, height: side))

@discardableResult
func draw(_ text: String, face: String, baselineFromTop: CGFloat) -> CGFloat {
    // .font and .foregroundColor are AppKit/UIKit keys; this tool links
    // neither, so use CoreText's own attribute names.
    let attributed = NSAttributedString(
        string: text,
        attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font(face, type),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String):
                CGColor(red: 1, green: 1, blue: 1, alpha: 1),
        ]
    )
    let line = CTLineCreateWithAttributedString(attributed)
    // CoreGraphics counts up from the bottom; the design counts down.
    context.textPosition = CGPoint(x: margin, y: side - baselineFromTop)
    CTLineDraw(line, context)
    return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
}

draw("ran", face: "Poppins-Thin", baselineFromTop: topBaseline)
// The rule is exactly as wide as the word above it, measured rather than
// guessed — a mustard line that overshoots "Gen" by a few pixels is the sort
// of thing you cannot unsee once you have noticed it.
let ruleWidth = draw("Gen", face: "Poppins-Black", baselineFromTop: bottomBaseline)

// The one mustard line. #D8A628.
context.setFillColor(CGColor(red: 0xD8 / 255, green: 0xA6 / 255, blue: 0x28 / 255, alpha: 1))
context.fill(CGRect(
    x: margin,
    y: side - ruleTop - ruleHeight,
    width: ruleWidth,
    height: ruleHeight
))

guard let image = context.makeImage(),
      let destination = CGImageDestinationCreateWithURL(
          outputURL as CFURL, UTType.png.identifier as CFString, 1, nil
      )
else { exit(1) }
CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else { exit(1) }
print("wrote \(Int(side))x\(Int(side)) icon to \(outputURL.lastPathComponent)")
