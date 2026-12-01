import SwiftUI

/// The generation screen: one card, three ways to throw it.
///
/// Tinder's mechanics. The card is the shape of the result, the prompt rides
/// on the card to buy vertical room, and the three verdicts are equal blocks
/// of colour across the bottom — red, blue, green, as asked for, which is a
/// deliberate step outside MontUI's one-accent rule.
struct SwipeDeckView: View {

    @Environment(Studio.self) private var env
    @State private var drag: CGSize = .zero
    @State private var committing = false
    @State private var showPrompt = false

    private let threshold: CGFloat = 110

    private var heading: Verdict? {
        guard !committing else { return nil }
        return Verdict.previewed(translation: drag, threshold: threshold)
    }

    var body: some View {
        @Bindable var studio = env

        VStack(spacing: 0) {
            header
            card
                .frame(maxHeight: .infinity)
            verdictBar
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .montToast($studio.toast)
        .sheet(isPresented: $showPrompt) {
            NavigationStack { ComposeView() }
        }
        .task { env.primeDeckIfNeeded() }
        .modifier(ImagePlaygroundSheetModifier())
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            HStack(spacing: 0) {
                Text("ran").font(.mont(22, .thin))
                Text("Gen").font(.mont(22, .black))
            }
            .foregroundStyle(.white)

            Spacer()

            Text("\(env.keptCount) kept")
                .montStatus()
                .textCase(.uppercase)
                .foregroundStyle(Mont.white(MontWhite.dim))

            Text(env.settings.engine.supportsSeed ? env.imageSeed.seedCode : "no seed")
                .montStatus()
                .foregroundStyle(Mont.white(MontWhite.disabled))

            Button("Prompt") { showPrompt = true }
                .buttonStyle(MontWord(size: 11, rest: MontWhite.active))
        }
        // The safe area already clears the Dynamic Island; MontUI's 44pt
        // top inset on top of that pushed the wordmark into the middle of
        // nowhere.
        .padding(.top, 8)
        .padding(.leading, Mont.padLeft)
        .padding(.trailing, Mont.padRight)
        .padding(.bottom, 10)
    }

    // MARK: - Card

    private var card: some View {
        ZStack {
            // The next card, waiting.
            Rectangle()
                .fill(Mont.white(MontWhite.track))
                .padding(.top, 8)

            Rectangle()
                .fill(Mont.surface)
                .overlay { face }
                .overlay(alignment: .bottom) { promptStrip }
                .overlay(alignment: .topLeading) { badge }
                .clipped()
                .offset(drag)
                .rotationEffect(.degrees(Double(drag.width) / 30), anchor: .bottom)
                .gesture(swipe)
        }
        .aspectRatio(env.settings.outputShape.aspect, contentMode: .fit)
    }

    /// What fills the card: the finished image, or the frame the model is
    /// partway through, or an explanation.
    @ViewBuilder
    private var face: some View {
        if let image = env.currentImage {
            Image(uiImage: image).resizable().scaledToFill()
        } else if let frame = env.previewImage {
            // A partially denoised frame. Far more informative than a bar:
            // you can see at a glance whether this one is worth the wait.
            Image(uiImage: frame).resizable().scaledToFill()
        } else {
            status
        }
    }

    @ViewBuilder
    private var status: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch env.phase {
            case let .preparing(label):
                Text(label).montDetail().foregroundStyle(Mont.white(MontWhite.detail))
            case .generating:
                Text("Working").montDetail().foregroundStyle(Mont.white(MontWhite.detail))
            case .awaitingPlayground:
                Text("Finish in Apple's sheet")
                    .montDetail().foregroundStyle(Mont.white(MontWhite.detail))
            case let .failed(message):
                Text("Stopped")
                    .font(.mont(20, .semibold)).kerning(-0.4)
                    .foregroundStyle(Mont.danger)
                Text(message)
                    .montBody().foregroundStyle(Mont.white(MontWhite.detail))
                    .fixedSize(horizontal: false, vertical: true)
                Button("Try again") { env.generate() }
                    .buttonStyle(MontWord(size: 13))
            case .idle:
                if let reason = env.unusableReason(env.settings.engine) {
                    Text(reason)
                        .montBody().foregroundStyle(Mont.white(MontWhite.detail))
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Button("Deal a card") { env.generate() }
                        .buttonStyle(MontWord(size: 15))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .padding(.leading, Mont.padLeft)
        .padding(.trailing, Mont.padRight)
        .padding(.bottom, 56)
    }

    /// The prompt, and the frame counter while the model is mid-run.
    @ViewBuilder
    private var promptStrip: some View {
        VStack(alignment: .leading, spacing: 6) {
            if case .generating = env.phase, env.previewStepCount > 0 {
                HStack(spacing: 8) {
                    Text("Frame \(env.previewStep) / \(env.previewStepCount)")
                        .montStatus()
                        .textCase(.uppercase)
                        .foregroundStyle(.white)
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(Mont.white(MontWhite.track))
                            Rectangle().fill(.white).frame(
                                width: geometry.size.width
                                    * CGFloat(env.previewStep)
                                    / CGFloat(max(1, env.previewStepCount))
                            )
                        }
                    }
                    .frame(height: 3)
                }
            }

            Text(env.currentSpec?.prompt ?? env.previewSpec.prompt)
                .montBody()
                .foregroundStyle(.white)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, Mont.padLeft)
        .padding(.trailing, Mont.padRight)
        .padding(.vertical, 10)
        .background(.black.opacity(0.72))
    }

    @ViewBuilder
    private var badge: some View {
        if let heading {
            Text(heading.word)
                .font(.mont(32, .black))
                .textCase(.uppercase)
                .foregroundStyle(.white)
                .padding(.vertical, 8)
                .padding(.horizontal, 14)
                .background(tint(for: heading))
                .padding(.top, 16)
                .padding(.leading, Mont.padLeft)
        }
    }

    private func tint(for verdict: Verdict) -> Color {
        switch verdict {
        case .rerollPrompt: return Mont.danger
        case .saveImage: return Mont.deckBlue
        case .reusePrompt: return Mont.live
        }
    }

    // MARK: - Gesture

    private var swipe: some Gesture {
        DragGesture()
            .onChanged { value in
                guard canSwipe else { return }
                drag = value.translation
            }
            .onEnded { value in
                guard canSwipe else { return }
                if let verdict = Verdict.from(translation: value.translation, threshold: threshold) {
                    commit(verdict)
                } else {
                    withAnimation(Mont.stateChange) { drag = .zero }
                }
            }
    }

    private var canSwipe: Bool {
        env.currentImage != nil && !env.phase.isBusy && !committing
    }

    // MARK: - Verdict bar
    //
    // Three equal blocks, left to right in the order the gestures sit:
    // reroll goes left, save goes up (so it takes the middle), reuse goes
    // right. One word each — the explanation lives in Settings, not under
    // your thumb.

    private var verdictBar: some View {
        HStack(spacing: 1) {
            block(.rerollPrompt)
            block(.saveImage)
            block(.reusePrompt)
        }
        .frame(height: 58)
    }

    private func block(_ verdict: Verdict) -> some View {
        Button {
            commit(verdict)
        } label: {
            Text(verdict.word)
                .font(.mont(15))
                .textCase(.uppercase)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(tint(for: verdict).opacity(canSwipe ? 1 : 0.3))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!canSwipe)
    }

    // MARK: - Commit

    private func commit(_ verdict: Verdict) {
        guard canSwipe else { return }
        committing = true
        withAnimation(Mont.panel) { drag = verdict.exit }

        Task {
            try? await Task.sleep(for: .milliseconds(180))
            env.apply(verdict)
            drag = .zero
            committing = false
        }
    }
}
