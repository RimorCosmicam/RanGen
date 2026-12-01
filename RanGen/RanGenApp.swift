import SwiftUI

@main
struct RanGenApp: App {
    @State private var studio = Studio()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(studio)
                .preferredColorScheme(.dark)
        }
    }
}
