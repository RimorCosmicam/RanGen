import SwiftUI

/// Shared look. Dark by default — generated images read better against it.
enum Theme {
    static let accent = Color(red: 0.55, green: 0.47, blue: 1.0)
    static let accentWarm = Color(red: 1.0, green: 0.45, blue: 0.62)
    static let surface = Color(white: 0.11)
    static let surfaceRaised = Color(white: 0.16)
    static let hairline = Color(white: 1.0).opacity(0.08)

    static var brandGradient: LinearGradient {
        LinearGradient(
            colors: [accent, accentWarm],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

/// A rounded panel used for every block of content.
struct Card<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
    }
}

/// Small capsule label — slot badges, engine names, seed codes.
struct Pill: View {
    let text: String
    var tint: Color = .secondary
    var filled = false

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .foregroundStyle(filled ? Color.black : tint)
            .background(
                Capsule().fill(filled ? tint : tint.opacity(0.14))
            )
    }
}

/// The big call-to-action at the bottom of the compose screen.
struct PrimaryButtonStyle: ButtonStyle {
    var enabled = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            // `background(_:in:)` takes a ShapeStyle, and a Group is a View,
            // not a ShapeStyle — so the two branches are erased to
            // AnyShapeStyle rather than wrapped in a Group.
            .background(
                enabled
                    ? AnyShapeStyle(Theme.brandGradient)
                    : AnyShapeStyle(Color.gray.opacity(0.25)),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .foregroundStyle(enabled ? .white : .secondary)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

extension View {
    /// Transient message banner, used for save confirmations and errors.
    func toast(_ message: Binding<String?>) -> some View {
        overlay(alignment: .bottom) {
            if let text = message.wrappedValue {
                Text(text)
                    .font(.footnote.weight(.medium))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: text) {
                        try? await Task.sleep(for: .seconds(2.6))
                        message.wrappedValue = nil
                    }
            }
        }
        .animation(.spring(duration: 0.3), value: message.wrappedValue)
    }
}
