import SwiftUI

/// The shell: the deck, and a taskbar of words.
///
/// Not a `TabView`, deliberately. MontUI forbids pictographic glyphs and
/// prefers a word to an icon, and a system tab bar insists on an image per
/// item — so this is the language's own taskbar instead: full-width, square,
/// unfilled at rest, with brightness carrying which screen you are on.
struct RootView: View {

    enum Screen: String, CaseIterable, Identifiable {
        case deck, saved, models, settings

        var id: String { rawValue }

        var word: String {
            switch self {
            case .deck: return "Deck"
            case .saved: return "Saved"
            case .models: return "Models"
            case .settings: return "Settings"
            }
        }
    }

    @Environment(Studio.self) private var env
    @State private var screen: Screen = .deck

    var body: some View {
        VStack(spacing: 0) {
            screenContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            taskbar
        }
        .background(.black)
        .ignoresSafeArea(edges: .top)
    }

    @ViewBuilder
    private var screenContent: some View {
        switch screen {
        case .deck:
            SwipeDeckView()
        case .saved:
            NavigationStack { LibraryView() }
        case .models:
            NavigationStack { ModelsView() }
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
                        VStack(spacing: 4) {
                            Text(item.word)
                                .montDetail()
                                .textCase(.uppercase)
                            // A count, where there is one worth knowing.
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
                        .padding(.top, 12)
                        .padding(.bottom, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(Mont.surface)
            .animation(Mont.stateChange, value: screen)
        }
    }
}
