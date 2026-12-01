import SwiftUI

// MontUI — the design language used by MiniMate, MiniDex, AirMate and
// miniPape, documented at /Projects/Mont. Black, square, set in Poppins
// Black. The numbers here are that document's numbers, copied rather than
// retyped, because drift starts when someone types 0.9 since it looked about
// right.
//
// The one idea: everything decoration used to say, the type says instead.

/// White carries the whole hierarchy, through opacity alone.
enum MontWhite {
    static let active = 1.0      // selected, live, pressed
    static let primary = 0.92    // text at rest
    static let detail = 0.62     // explanatory line under a row
    static let dim = 0.58        // unselected, secondary action
    static let disabled = 0.35   // present but unavailable
    static let hair = 0.14       // the only separator there is
    static let track = 0.09      // the unfilled part of a control
}

enum Mont {

    // MARK: - Colour

    /// One value, used by every panel and bar, so they cannot drift apart.
    /// Not a dark grey and not a blur.
    static let surface = Color.black.opacity(0.92)

    /// Accents carry a *state*, one at a time, never decoration. If two
    /// things need telling apart and neither is a state, one of them is
    /// brighter — not coloured.
    static let mustard = Color(red: 0xD8 / 255, green: 0xA6 / 255, blue: 0x28 / 255)
    static let live = Color(red: 0x2E / 255, green: 0x9E / 255, blue: 0x5B / 255)
    static let danger = Color(red: 0xC0 / 255, green: 0x39 / 255, blue: 0x2B / 255)

    /// Not part of MontUI, which allows one accent at a time. The deck's three
    /// verdict blocks were asked for as red / blue / green, so this is a
    /// deliberate departure — kept to the same weight and saturation as the
    /// two the language does define, so the trio at least reads as a set.
    static let deckBlue = Color(red: 0x2D / 255, green: 0x6C / 255, blue: 0xDF / 255)

    static func white(_ alpha: Double) -> Color { .white.opacity(alpha) }

    // MARK: - Layout

    static let topInset: CGFloat = 44
    /// Padding is asymmetric: text hangs off a generous left margin where the
    /// eye returns to it, and nothing needs the right one.
    static let padLeft: CGFloat = 22
    static let padRight: CGFloat = 14
    static let rowGap: CGFloat = 9

    // MARK: - Motion
    //
    // Functional, never expressive. Nothing bounces, springs or overshoots —
    // a square that overshoots looks broken, not lively. So: no .spring()
    // anywhere in this app.

    static let stateChange = Animation.easeOut(duration: 0.14)
    static let panel = Animation.easeOut(duration: 0.18)
    static let fullScreen = Animation.easeInOut(duration: 0.32)
}

/// The five weights. Addressed by PostScript name because each ships as its
/// own family, so asking for `Poppins` at `.black` gets you the system face
/// instead, silently.
enum MontFace: String {
    case thin = "Poppins-Thin"
    case light = "Poppins-Light"
    case regular = "Poppins-Regular"
    case semibold = "Poppins-SemiBold"
    case black = "Poppins-Black"
}

extension Font {
    static func mont(_ size: CGFloat, _ face: MontFace = .black) -> Font {
        .custom(face.rawValue, size: size)
    }
}

/// The production type scale. Small, because the screen is small.
///
/// Letter-spacing is slightly negative on titles and slightly positive on the
/// smallest labels; everything between sits at zero.
extension View {

    /// 20 / SemiBold — large title.
    func montTitle() -> some View {
        font(.mont(20, .semibold)).kerning(-0.4)
    }

    /// 16 / SemiBold — medium title.
    func montTitleMedium() -> some View {
        font(.mont(16, .semibold)).kerning(-0.2)
    }

    /// 15 / Black — the main interactive line.
    func montCommand() -> some View {
        font(.mont(15)).kerning(0)
    }

    /// 14 / Black — panel row.
    func montPanelRow() -> some View {
        font(.mont(14)).kerning(0)
    }

    /// 13 / Black — row, metric value.
    func montRow() -> some View {
        font(.mont(13)).kerning(0)
    }

    /// 12 / Regular — body prose. Not upper case.
    func montBody() -> some View {
        font(.mont(12, .regular)).kerning(0)
    }

    /// 11 / Black — the detail line under a row. Not upper case.
    func montDetail() -> some View {
        font(.mont(11)).kerning(0.5)
    }

    /// 10 / Black — toggle state, metric label.
    func montSmall() -> some View {
        font(.mont(10)).kerning(0.5)
    }

    /// 9 / Black — status marks.
    func montStatus() -> some View {
        font(.mont(9)).kerning(0.5)
    }
}

/// A Mont surface: a full-width black rectangle. That is the whole
/// specification. Square, no border, no shadow, no gradient — the 92% black
/// is the entire separation.
struct MontSurface<Content: View>: View {
    var top: CGFloat = 16
    var bottom: CGFloat = 12
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(.top, top)
            .padding(.bottom, bottom)
            .padding(.leading, Mont.padLeft)
            .padding(.trailing, Mont.padRight)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Mont.surface)
    }
}

/// A word that acts as a button, with no box around it.
///
/// This is what Black-as-the-default buys: a word set in Regular looks like
/// prose, the same word in Black looks like a control. Pressed state brightens
/// along the ladder rather than growing a background.
struct MontWord: ButtonStyle {
    var size: CGFloat = 13
    var rest: Double = MontWhite.primary
    var tint: Color?

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.mont(size))
            .kerning(size <= 11 ? 0.5 : 0)
            .textCase(.uppercase)
            .foregroundStyle(tint ?? Mont.white(configuration.isPressed ? MontWhite.active : rest))
            .opacity(tint != nil && configuration.isPressed ? 0.7 : 1)
            .animation(Mont.stateChange, value: configuration.isPressed)
    }
}

/// A label whose brightness states what it is — selected items are brighter,
/// never boxed, pilled or filled.
struct MontChip: View {
    let text: String
    var on = false
    var tint: Color?

    var body: some View {
        Text(text)
            .montDetail()
            .textCase(.uppercase)
            .foregroundStyle(tint ?? Mont.white(on ? MontWhite.active : MontWhite.dim))
    }
}

/// A section heading: 9 Black, upper case, over a hairline.
struct MontHeading: View {
    let text: String

    var body: some View {
        Text(text)
            .montStatus()
            .textCase(.uppercase)
            .foregroundStyle(Mont.white(MontWhite.disabled))
    }
}

/// The 56 × 18 toggle. The word names what the control currently *is*, not
/// what pressing it would do.
struct MontToggle: View {
    @Binding var isOn: Bool
    var onWord = "ON"
    var offWord = "OFF"

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            ZStack(alignment: isOn ? .leading : .trailing) {
                Rectangle().fill(Mont.white(MontWhite.track))
                Rectangle().fill(.white).frame(width: 28)
                Text(isOn ? onWord : offWord)
                    .montSmall()
                    .foregroundStyle(.white)
                    .blendMode(.difference)
                    .frame(width: 28)
                    .frame(maxWidth: .infinity, alignment: isOn ? .trailing : .leading)
            }
            .frame(width: 56, height: 18)
        }
        .buttonStyle(.plain)
        .animation(Mont.stateChange, value: isOn)
    }
}

/// Full-width × 18. The 9% track is what makes a slider at zero exist on a
/// black panel.
struct MontSlider: View {
    @Binding var value: Double
    var range: ClosedRange<Double>
    var step: Double = 1

    var body: some View {
        GeometryReader { geometry in
            let fraction = (value - range.lowerBound) / (range.upperBound - range.lowerBound)
            ZStack(alignment: .leading) {
                Rectangle().fill(Mont.white(MontWhite.track))
                Rectangle().fill(.white).frame(width: max(0, geometry.size.width * fraction))
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { drag in
                    let ratio = min(max(0, drag.location.x / geometry.size.width), 1)
                    let raw = range.lowerBound + ratio * (range.upperBound - range.lowerBound)
                    value = (raw / step).rounded() * step
                }
            )
        }
        .frame(height: 18)
    }
}

/// A metric: value in Black 13, label in Black 10 beneath it.
struct MontMetric: View {
    let value: String
    let label: String
    var tint: Color?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .montRow()
                .foregroundStyle(tint ?? Mont.white(MontWhite.primary))
            Text(label)
                .montSmall()
                .textCase(.uppercase)
                .foregroundStyle(Mont.white(MontWhite.disabled))
        }
    }
}

/// The one-pixel separator. There is no other.
struct MontHair: View {
    var body: some View {
        Rectangle()
            .fill(Mont.white(MontWhite.hair))
            .frame(height: 1)
    }
}

extension View {
    /// A transient status line. Appears and moves; it does not dissolve.
    func montToast(_ message: Binding<String?>) -> some View {
        overlay(alignment: .bottom) {
            if let text = message.wrappedValue {
                Text(text)
                    .montDetail()
                    .foregroundStyle(Mont.white(MontWhite.primary))
                    .multilineTextAlignment(.leading)
                    .padding(.vertical, 12)
                    .padding(.leading, Mont.padLeft)
                    .padding(.trailing, Mont.padRight)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Mont.surface)
                    .transition(.move(edge: .bottom))
                    .task(id: text) {
                        try? await Task.sleep(for: .seconds(2.6))
                        message.wrappedValue = nil
                    }
            }
        }
        .animation(Mont.panel, value: message.wrappedValue)
    }
}

extension View {
    /// Drags a SwiftUI `List` towards the language: black behind it, white
    /// type in Poppins, hairline separators, no inset card look.
    ///
    /// A `List` will never be fully Mont — it brings its own insets and its
    /// own selection fills — but on the screens that are genuinely lists
    /// (options, models, settings) it earns its keep with search, swipe
    /// actions and keyboard handling.
    func montList() -> some View {
        listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(.black)
            .font(.mont(13, .regular))
            .foregroundStyle(Mont.white(MontWhite.primary))
            .listRowSeparatorTint(Mont.white(MontWhite.hair))
            .tint(.white)
    }
}
