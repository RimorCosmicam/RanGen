import SwiftUI

struct RootView: View {
    @Environment(Studio.self) private var studio

    var body: some View {
        TabView {
            Tab("Studio", systemImage: "wand.and.stars") {
                NavigationStack { ComposeView() }
            }
            Tab("Library", systemImage: "square.grid.2x2") {
                NavigationStack { LibraryView() }
            }
            Tab("Models", systemImage: "cube.box") {
                NavigationStack { ModelsView() }
            }
            Tab("Settings", systemImage: "gearshape") {
                NavigationStack { SettingsView() }
            }
        }
        .tint(Theme.accent)
    }
}
