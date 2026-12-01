import SwiftUI

/// The generation screen as a swipe deck.
///
/// A random generator is a stream you triage, which is exactly what a card
/// deck is for — so the three things you can do with a result became the three
/// directions you can throw the card.
///
/// Tinder's *mechanics*, in MontUI's clothing: the cards are square, nothing
/// springs or overshoots, the verdict is a word rather than a pictograph, and
/// the only colours are the two the language allows inline. Save is signalled
/// with white at full brightness instead of a third accent, because mustard is
/// reserved for full-screen onboarding and "if two things need telling apart
/// and neither is a state, one of them is brighter".
struct SwipeDeckView: View {

    @Environment(Studio.self) private var env
    @State private var drag: CGSize = .zero
    @State private var committing = false
    @State private var showPrompt = false

    /// How far a card travels before the swipe counts.
    private let threshold: CGFloat = 110

    private var heading: Verdict? {
        guard !committing else { return nil }
        return Verdict.previewed(translation: drag, threshold: threshold)
    }

    var body: some View {
        @Bindable var studio = env

        VStack(alignment: .leading, spacing: 0) {
            header
            card
            footer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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
        VStack(alignment: .leading, spacing: 12) {
            // The wordmark: Thin and Black meeting at one size. That contrast
            // is the logo in this language.
            HStack(spacing: 0) {
                Text("ran").font(.mont(26, .thin))
                Text("Gen").font(.mont(26, .black))
                Spacer()
                Button("Prompt") { showPrompt = true }
                    .buttonStyle(MontWord(size: 11, rest: MontWhite.dim))
            }
            .foregroundStyle(.white)

            HStack(alignment: .top, spacing: 28) {
                MontMetric(value: "\(env.seenCount)", label: "Seen")
                MontMetric(value: "\(env.keptCount)", label: "Kept")
                MontMetric(
                    value: env.imageSeed.seedCode,
                    label: env.settings.engine.supportsSeed ? "Seed" : "No seed"
                )
                Spacer()
            }
        }
        .padding(.top, Mont.topInset)
        .padding(.leading, Mont.padLeft)
        .padding(.trailing, Mont.padRight)
        .padding(.bottom, 14)
    }

    // MARK: - Card

    private var card: some View {
        ZStack {
            // The next card, waiting. Enough to say more is coming, no more.
            Rectangle()
                .fill(Mont.white(MontWhite.track))
                .padding(.top, 10)

            Rectangle()
                .fill(Mont.surface)
                .overlay {
                    if let image = env.currentImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                    }
                }
                .overlay { busyOverlay }
                .overlay(alignment: .topLeading) { verdictBadge }
                .clipped()
                .offset(drag)
                .rotationEffect(.degrees(Double(drag.width) / 28), anchor: .bottom)
                .gesture(swipe)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: .infinity)
    }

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

    @ViewBuilder
    private var verdictBadge: some View {
        if let heading {
            Text(heading.word)
                .font(.mont(34, .black))
                .kerning(-0.4)
                .textCase(.uppercase)
                .foregroundStyle(tint(for: heading))
                .padding(.top, 18)
                .padding(.leading, Mont.padLeft)
        }
    }

    /// Live and Danger are the language's two inline state colours. Save is
    /// the brightest thing instead of a third accent.
    private func tint(for verdict: Verdict) -> Color {
        switch verdict {
        case .rerollPrompt: return Mont.danger
        case .reusePrompt: return Mont.live
        case .saveImage: return Mont.white(MontWhite.active)
        }
    }

    @ViewBuilder
    private var busyOverlay: some View {
        switch env.phase {
        case let .generating(fraction, label):
            VStack(alignment: .leading, spacing: 10) {
                Spacer()
                Text(label)
                    .montDetail()
                    .foregroundStyle(Mont.white(MontWhite.detail))
                // The 9% track is what makes a bar at zero exist on black.
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(Mont.white(MontWhite.track))
                        Rectangle().fill(.white)
                            .frame(width: geometry.size.width * CGFloat(fraction))
                    }
                }
                .frame(height: 18)
            }
            .padding(.leading, Mont.padLeft)
            .padding(.trailing, Mont.padRight)
            .padding(.bottom, 16)
            .background(.black.opacity(0.4))

        case let .preparing(label):
            captionOverlay(label)

        case .awaitingPlayground:
            captionOverlay("Finish in Apple's sheet")

        case let .failed(message):
            VStack(alignment: .leading, spacing: 10) {
                Text("Stopped")
                    .font(.mont(20, .semibold))
                    .kerning(-0.4)
                    .foregroundStyle(Mont.danger)
                Text(message)
                    .montBody()
                    .foregroundStyle(Mont.white(MontWhite.detail))
                    .fixedSize(horizontal: false, vertical: true)
                Button("Try again") { env.generate() }
                    .buttonStyle(MontWord(size: 13))
                    .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .padding(.leading, Mont.padLeft)
            .padding(.trailing, Mont.padRight)
            .padding(.bottom, 16)
            .background(Mont.surface)

        case .idle:
            if env.currentImage == nil {
                captionOverlay(env.unusableReason(env.settings.engine) ?? "Pull a card")
            }
        }
    }

    private func captionOverlay(_ text: String) -> some View {
        Text(text)
            .montDetail()
            .foregroundStyle(Mont.white(MontWhite.detail))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .padding(.leading, Mont.padLeft)
            .padding(.trailing, Mont.padRight)
            .padding(.bottom, 16)
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(alignment: .leading, spacing: 14) {
            // The prompt this card was drawn from. Prose, so not upper case.
            Text(env.currentSpec?.prompt ?? env.previewSpec.prompt)
                .montBody()
                .foregroundStyle(Mont.white(MontWhite.detail))
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            MontHair()

            HStack(alignment: .top, spacing: 0) {
                ForEach(Verdict.allCases) { verdict in
                    Button {
                        commit(verdict)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(verdict.word)
                                .montCommand()
                                .textCase(.uppercase)
                            Text(verdict.detail)
                                .montStatus()
                                .foregroundStyle(Mont.white(MontWhite.disabled))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(MontWord(size: 15))
                    .disabled(!canSwipe)
                    .opacity(canSwipe ? 1 : MontWhite.disabled)
                }
            }
        }
        .padding(.top, 14)
        .padding(.leading, Mont.padLeft)
        .padding(.trailing, Mont.padRight)
        .padding(.bottom, 10)
    }

    // MARK: - Commit

    private func commit(_ verdict: Verdict) {
        guard canSwipe else { return }
        committing = true
        withAnimation(Mont.panel) { drag = verdict.exit }

        Task {
            // Let the card clear the screen before the next one takes its
            // place — 180ms, the language's panel duration.
            try? await Task.sleep(for: .milliseconds(180))
            env.apply(verdict)
            drag = .zero
            committing = false
        }
    }
}
