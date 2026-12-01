import SwiftUI

struct ComposeView: View {
    @Environment(Studio.self) private var env
    @State private var showResult = false
    @State private var isAskingTheme = false
    @State private var themeText = ""
    @State private var editingSlot: Slot?

    var body: some View {
        @Bindable var studio = env

        ScrollView {
            VStack(spacing: 14) {
                engineRow
                templateCard
                rolledCard
                slotsSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .background(Color.black)
        .navigationTitle("RanGen")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { generateBar }
        .navigationDestination(isPresented: $showResult) { ResultView() }
        .onChange(of: env.resultToken) { _, _ in showResult = true }
        .sheet(item: $editingSlot) { slot in
            SlotEditorView(slotName: slot.name)
        }
        .alert("Write a template", isPresented: $isAskingTheme) {
            TextField("A theme, or leave blank", text: $themeText)
            Button("Cancel", role: .cancel) {}
            Button("Write it") {
                let theme = themeText
                themeText = ""
                Task { await env.inventTemplate(theme: theme) }
            }
        } message: {
            Text("Apple's on-device model will write a prompt template with slots in it. Nothing leaves your phone.")
        }
        .toast($studio.toast)
        .modifier(ImagePlaygroundSheetModifier())
    }

    // MARK: - Engine

    private var engineRow: some View {
        Card(padding: 12) {
            HStack(spacing: 12) {
                Image(systemName: env.settings.engine.systemImage)
                    .font(.title3)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(env.settings.engine.title).font(.subheadline.weight(.semibold))
                    Text(engineDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                if !env.settings.engine.supportsSeed {
                    Pill(text: "no seed", tint: .orange)
                }
            }
        }
    }

    private var engineDetail: String {
        if let reason = env.unusableReason(env.settings.engine) { return reason }
        if env.settings.engine == .coreML, let model = env.activeModel {
            return model.displayName
        }
        return env.settings.engine.subtitle
    }

    // MARK: - Template

    private var templateCard: some View {
        @Bindable var studio = env
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("PROMPT TEMPLATE")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                    .kerning(0.8)

                TextEditor(text: $studio.templateText)
                    .font(.callout)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 92)
                    .padding(10)
                    .background(Color.black.opacity(0.4), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.hairline, lineWidth: 1))

                Text("Wrap a slot in angle brackets, like <hair color>. Or declare its options inline: <dawn|dusk|midnight>.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)

                HStack(spacing: 8) {
                    Button {
                        env.shuffleTemplate()
                    } label: {
                        Label("Shuffle", systemImage: "shuffle")
                    }

                    Menu {
                        ForEach(SlotCatalog.allKeys, id: \.self) { key in
                            Button(key) { insertSlot(key) }
                        }
                    } label: {
                        Label("Add slot", systemImage: "plus.circle")
                    }

                    if OptionInventor.status.isReady {
                        Button {
                            isAskingTheme = true
                        } label: {
                            Label("Write one", systemImage: "sparkles")
                        }
                    }
                    Spacer()
                }
                .font(.caption.weight(.medium))
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }

    private func insertSlot(_ key: String) {
        let trimmed = env.templateText.trimmingCharacters(in: .whitespacesAndNewlines)
        let separator = trimmed.isEmpty || trimmed.hasSuffix(",") ? "" : ", "
        env.templateText = trimmed + separator + "<\(key)>"
    }

    // MARK: - Rolled prompt

    private var rolledCard: some View {
        let spec = env.previewSpec
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("THIS ROLL")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                        .kerning(0.8)
                    Spacer()
                    if env.pinnedCount > 0 {
                        Button("Unpin \(env.pinnedCount)") { env.unpinAll() }
                            .font(.caption2)
                    }
                }

                Text(spec.prompt.isEmpty ? "Your prompt will appear here." : spec.prompt)
                    .font(.callout)
                    .foregroundStyle(spec.prompt.isEmpty ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.primary))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Pill(text: "combo \(env.optionsSeed.seedCode)", tint: Theme.accent)
                    Pill(text: "seed \(env.imageSeed.seedCode)", tint: Theme.accentWarm)
                    Spacer()
                }

                HStack(spacing: 8) {
                    Button {
                        env.newCombo()
                    } label: {
                        Label("New combo", systemImage: "die.face.5")
                    }
                    Button {
                        env.newSeed()
                    } label: {
                        Label("New seed", systemImage: "arrow.triangle.2.circlepath")
                    }
                    Spacer()
                }
                .font(.caption.weight(.medium))
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }

    // MARK: - Slots

    private var slotsSection: some View {
        let spec = env.previewSpec
        return VStack(alignment: .leading, spacing: 10) {
            if env.slots.isEmpty {
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("No slots yet").font(.subheadline.weight(.semibold))
                        Text("Add one with the button above, or type a name in angle brackets anywhere in the prompt. There are \(SlotCatalog.totalOptionCount) built-in options across \(SlotCatalog.allKeys.count) categories.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                HStack {
                    Text("SLOTS")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                        .kerning(0.8)
                    Spacer()
                    Text("\(env.slots.count)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 4)

                ForEach(env.slots) { slot in
                    SlotRow(
                        slot: slot,
                        rolledValue: spec.values[slot.name],
                        onTap: { editingSlot = slot }
                    )
                }
            }
        }
    }

    // MARK: - Generate

    private var generateBar: some View {
        VStack(spacing: 10) {
            switch env.phase {
            case let .preparing(label):
                busyRow(label: label, fraction: nil)
            case let .generating(fraction, label):
                busyRow(label: label, fraction: fraction)
            case .awaitingPlayground:
                Text("Finish up in Apple's Image Playground sheet…")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            case let .failed(message):
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            case .idle:
                EmptyView()
            }

            if !env.phase.isBusy {
                Button {
                    env.generate()
                } label: {
                    Label("Generate", systemImage: "sparkles")
                }
                .buttonStyle(PrimaryButtonStyle(enabled: canGenerate))
                .disabled(!canGenerate)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.ultraThinMaterial)
    }

    private func busyRow(label: String, fraction: Double?) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(label).font(.caption.weight(.medium))
                if let fraction {
                    ProgressView(value: fraction).tint(Theme.accent)
                } else {
                    ProgressView().controlSize(.small)
                }
            }
            Button("Cancel") { env.cancel() }
                .font(.caption)
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
    }

    private var canGenerate: Bool {
        !env.previewSpec.prompt.isEmpty && env.isUsable(env.settings.engine)
    }
}

/// Attaches Apple's Image Playground sheet when the SDK and OS allow it.
private struct ImagePlaygroundSheetModifier: ViewModifier {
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
