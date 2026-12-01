import SwiftUI

#if canImport(ImagePlayground)
import ImagePlayground
#endif

/// Attaches Apple's Image Playground sheet when the SDK and OS allow it.
///
/// Lives in its own file because the deck owns the generation flow now, and
/// the prompt editor no longer presents it.
struct ImagePlaygroundSheetModifier: ViewModifier {
    @Environment(Studio.self) private var env

    func body(content: Content) -> some View {
        #if canImport(ImagePlayground)
        if #available(iOS 18.4, *) {
            let studio = env
            content.imagePlaygroundSheet(
                isPresented: Binding(
                    get: { studio.isPlaygroundPresented },
                    set: { studio.isPlaygroundPresented = $0 }
                ),
                concept: studio.playgroundConcept,
                onCompletion: { url in studio.acceptPlaygroundImage(at: url) },
                onCancellation: { studio.playgroundDismissed() }
            )
        } else {
            content
        }
        #else
        content
        #endif
    }
}
