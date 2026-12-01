import SwiftUI

/// The result screen, and the three things you can do with a result:
/// keep it, re-roll the noise, or re-roll the whole option combination.
struct ResultView: View {
    @Environment(Studio.self) private var env
    @State private var isSaving = false

    var body: some View {
        @Bindable var studio = env

        ScrollView {
            VStack(spacing: 14) {
                imageBlock
                metaBlock
                promptBlock
                if let spec = env.currentSpec, !spec.values.isEmpty {
                    valuesBlock(spec)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Color.black)
        .navigationTitle("Result")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { actionBar }
        .toast($studio.toast)
    }

    // MARK: - Image

    private var imageBlock: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Theme.surface)

            if let image = env.currentImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }

            if env.phase.isBusy {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(.black.opacity(0.55))
                VStack(spacing: 10) {
                    switch env.phase {
                    case let .generating(fraction, label):
                        ProgressView(value: fraction)
                            .tint(.white)
                            .frame(width: 150)
                        Text(label).font(.caption).foregroundStyle(.white.opacity(0.8))
                    case let .preparing(label):
                        ProgressView().tint(.white)
                        Text(label).font(.caption).foregroundStyle(.white.opacity(0.8))
                    case .awaitingPlayground:
                        ProgressView().tint(.white)
                        Text("Waiting on Image Playground…")
                            .font(.caption).foregroundStyle(.white.opacity(0.8))
                    default:
                        EmptyView()
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    // MARK: - Metadata

    private var metaBlock: some View {
        HStack(spacing: 8) {
            if let spec = env.currentSpec {
                Pill(text: "combo \(spec.optionsSeed.seedCode)", tint: Theme.accent)
                if env.settings.engine.supportsSeed {
                    Pill(text: "seed \(spec.imageSeed.seedCode)", tint: Theme.accentWarm)
                }
            }
            Spacer()
            if !env.currentEngineLabel.isEmpty {
                Text(env.currentEngineLabel)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
    }

    private var promptBlock: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("PROMPT")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                        .kerning(0.8)
                    Spacer()
                    Button {
                        UIPasteboard.general.string = env.currentSpec?.prompt
                        env.toast = "Prompt copied"
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .font(.caption)
                }
                Text(env.currentSpec?.prompt ?? "")
                    .font(.callout)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func valuesBlock(_ spec: GenerationSpec) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("WHAT IT ROLLED")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                    .kerning(0.8)
                ForEach(PromptTemplate(spec.template).slotNames, id: \.self) { name in
                    if let value = spec.values[name] {
                        HStack(alignment: .top, spacing: 8) {
                            Text(shortName(name))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(width: 96, alignment: .leading)
                            Text(value)
                                .font(.caption.weight(.medium))
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
        }
    }

    private func shortName(_ name: String) -> String {
        guard name.contains("|") else { return name }
        return "inline"
    }

    // MARK: - Actions

    private var actionBar: some View {
        VStack(spacing: 10) {
            if !env.settings.engine.supportsSeed {
                Text("\(env.settings.engine.title) doesn't expose a seed, so re-rolling gives a fresh image rather than a reproducible one.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            Button {
                isSaving = true
                Task {
                    await env.saveToPhotos()
                    isSaving = false
                }
            } label: {
                if isSaving {
                    ProgressView().tint(.white)
                } else {
                    Label("Save to Photos", systemImage: "square.and.arrow.down")
                }
            }
            .buttonStyle(PrimaryButtonStyle(enabled: env.currentImage != nil && !env.phase.isBusy))
            .disabled(env.currentImage == nil || env.phase.isBusy || isSaving)

            HStack(spacing: 10) {
                Button {
                    env.regenerateWithNewSeed()
                } label: {
                    Label(
                        env.settings.engine.supportsSeed ? "New seed" : "Roll again",
                        systemImage: "arrow.triangle.2.circlepath"
                    )
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                }
                .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 14))

                Button {
                    env.regenerateWithNewCombo()
                } label: {
                    Label("New combo", systemImage: "die.face.5")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                }
                .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .foregroundStyle(env.phase.isBusy ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.primary))
            .disabled(env.phase.isBusy)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.ultraThinMaterial)
    }
}
