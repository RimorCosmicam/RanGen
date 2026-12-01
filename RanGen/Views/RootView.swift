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
        screenContent
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black)
            // The bar sits at the absolute bottom: its surface bleeds into the
            // home-indicator area while the words stay clear of it.
            .safeAreaInset(edge: .bottom, spacing: 0) { taskbar }
            .ignoresSafeArea(edges: .top)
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

    private var taskbar: some View {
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
        }
        .background(Mont.surface, ignoresSafeAreaEdges: .bottom)
    }
}
