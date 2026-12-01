import SwiftUI

/// The shell: the deck, and a taskbar of words pinned to the bottom edge.
///
/// Not a `TabView`: MontUI forbids pictographic glyphs and prefers a word to
/// an icon, and a system tab bar insists on an image per item. Models used to
/// live out here and now sits inside Settings, where a thing you touch twice a
/// month belongs.
struct RootView: View {

    enum Screen: String, CaseIterable, Identifiable {
        case deck, saved, settings

        var id: String { rawValue }

        var word: String {
            switch self {
            case .deck: return "Deck"
            case .saved: return "Saved"
            case .settings: return "Settings"
            }
        }
    }

    @Environment(Studio.self) private var env
    @State private var screen: Screen = .deck

    var body: some View {
        // safeAreaInset places the bar *above* the safe area, so it floated
        // off the bottom edge with a black gap beneath it. Instead the whole
        // stack ignores the bottom safe area and the bar carries that inset
        // as padding itself — its surface reaches the true bottom of the
        // screen while the words stay clear of the home indicator.
        GeometryReader { proxy in
            VStack(spacing: 0) {
                screenContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                taskbar(bottomInset: proxy.safeAreaInsets.bottom)
            }
        }
        // The modifier belongs on the GeometryReader, not inside it. A proxy
        // that sits *within* the safe area reports zero insets, which would
        // put the words under the home indicator; one that ignores the safe
        // area reports the inset it ignored, which is the number we need.
        .ignoresSafeArea(.container, edges: .bottom)
        // `.background(.black.ignoresSafeArea())` resolves to the ShapeStyle
        // overload, and a modified view is not a ShapeStyle. The ViewBuilder
        // form takes a view, which is what this actually is.
        .background { Color.black.ignoresSafeArea() }
    }

    @ViewBuilder
    private var screenContent: some View {
        switch screen {
        case .deck:
            SwipeDeckView()
        case .saved:
            NavigationStack { LibraryView() }
        case .settings:
            NavigationStack { SettingsView() }
        }
    }

    private func taskbar(bottomInset: CGFloat) -> some View {
        VStack(spacing: 0) {
            MontHair()
            HStack(spacing: 0) {
                ForEach(Screen.allCases) { item in
                    Button {
                        screen = item
                    } label: {
                        HStack(spacing: 6) {
                            Text(item.word)
                                .montDetail()
                                .textCase(.uppercase)
                            if item == .saved, !env.library.items.isEmpty {
                                Text("\(env.library.items.count)")
                                    .montStatus()
                                    .foregroundStyle(Mont.white(MontWhite.disabled))
                            }
                        }
                        .foregroundStyle(
                            Mont.white(screen == item ? MontWhite.active : MontWhite.dim)
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.top, 11)
                        .padding(.bottom, 7)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .animation(Mont.stateChange, value: screen)
            .padding(.bottom, bottomInset)
        }
        .background(Mont.surface)
    }
}
