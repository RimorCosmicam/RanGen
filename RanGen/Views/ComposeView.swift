import SwiftUI

/// The prompt panel: the template, and the slots it opened up.
///
/// A panel that sits over the thing it edits, so it carries no header of its
/// own — the language is explicit about that. It doesn't generate either; the
/// deck does. This screen's job ends at "use this prompt".
struct ComposeView: View {

    @Environment(Studio.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var isAskingTheme = false
    @State private var themeText = ""
    @State private var editingSlot: Slot?

    var body: some View {
        @Bindable var studio = env

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                templateBlock
                MontHair()
                rollBlock
                MontHair()
                slotsBlock
            }
        }
        .background(.black)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { useBar }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Close") { dismiss() }
                    .buttonStyle(MontWord(size: 11, rest: MontWhite.dim))
            }
        }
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
            Text("Apple's on-device model will write a template with slots in it. Nothing leaves your phone.")
        }
        .montToast($studio.toast)
    }

    // MARK: - Template

    private var templateBlock: some View {
        @Bindable var studio = env
        return MontSurface(top: 20) {
            VStack(alignment: .leading, spacing: 12) {
                MontHeading(text: "Template")

                TextEditor(text: $studio.templateText)
                    .font(.mont(13, .regular))
                    .foregroundStyle(Mont.white(MontWhite.primary))
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 86)
                    .background(Mont.white(MontWhite.track))

                Text("Wrap a slot in angle brackets, like <place>. Or give it options inline: <dawn|dusk|midnight>.")
                    .montBody()
                    .foregroundStyle(Mont.white(MontWhite.disabled))
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 20) {
                    Button("Shuffle") { env.shuffleTemplate() }
                        .buttonStyle(MontWord(size: 11, rest: MontWhite.dim))

                    Menu {
                        ForEach(SlotCatalog.allKeys, id: \.self) { key in
                            Button(key) { insertSlot(key) }
                        }
                    } label: {
                        MontChip(text: "Add slot")
                    }

                    if OptionInventor.status.isReady {
                        Button("Write one") { isAskingTheme = true }
                            .buttonStyle(MontWord(size: 11, rest: MontWhite.dim))
                    }
                    Spacer()
                }
            }
        }
    }

    private func insertSlot(_ key: String) {
        let trimmed = env.templateText.trimmingCharacters(in: .whitespacesAndNewlines)
        let separator = trimmed.isEmpty || trimmed.hasSuffix(",") ? "" : ", "
        env.templateText = trimmed + separator + "<\(key)>"
    }

    // MARK: - This roll

    private var rollBlock: some View {
        let spec = env.previewSpec
        return MontSurface {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    MontHeading(text: "This roll")
                    Spacer()
                    if env.pinnedCount > 0 {
                        Button("Unpin \(env.pinnedCount)") { env.unpinAll() }
                            .buttonStyle(MontWord(size: 11, rest: MontWhite.dim))
                    }
                }

                Text(spec.prompt.isEmpty ? "Nothing yet." : spec.prompt)
                    .montBody()
                    .foregroundStyle(Mont.white(spec.prompt.isEmpty ? MontWhite.disabled : MontWhite.primary))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(alignment: .top, spacing: 28) {
                    MontMetric(value: env.optionsSeed.seedCode, label: "Combo")
                    MontMetric(value: env.imageSeed.seedCode, label: "Seed")
                    Spacer()
                }

                HStack(spacing: 20) {
                    Button("New combo") { env.newCombo() }
                        .buttonStyle(MontWord(size: 11, rest: MontWhite.dim))
                    Button("New seed") { env.newSeed() }
                        .buttonStyle(MontWord(size: 11, rest: MontWhite.dim))
                    Spacer()
                }
            }
        }
    }

    // MARK: - Slots

    private var slotsBlock: some View {
        let spec = env.previewSpec
        return VStack(alignment: .leading, spacing: 0) {
            if env.slots.isEmpty {
                MontSurface {
                    VStack(alignment: .leading, spacing: 8) {
                        MontHeading(text: "No slots")
                        Text("Add one above, or type a name in angle brackets. There are \(SlotCatalog.totalOptionCount) built-in options across \(SlotCatalog.allKeys.count) categories.")
                            .montBody()
                            .foregroundStyle(Mont.white(MontWhite.detail))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else {
                MontSurface(bottom: 4) {
                    HStack {
                        MontHeading(text: "Slots")
                        Spacer()
                        Text("\(env.slots.count)")
                            .montStatus()
                            .foregroundStyle(Mont.white(MontWhite.disabled))
                    }
                }
                ForEach(env.slots) { slot in
                    SlotRow(
                        slot: slot,
                        rolledValue: spec.values[slot.name],
                        onTap: { editingSlot = slot }
                    )
                }
                Spacer().frame(height: 12).background(Mont.surface)
            }
        }
    }

    // MARK: - Use

    private var useBar: some View {
        VStack(spacing: 0) {
            MontHair()
            HStack(spacing: 0) {
                Button {
                    // A new prompt deserves a fresh roll, then straight back
                    // to the deck to see it.
                    env.newCombo()
                    env.generate()
                    dismiss()
                } label: {
                    Text("Use this prompt")
                        .montCommand()
                        .textCase(.uppercase)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(MontWord(size: 15))
                .disabled(env.previewSpec.prompt.isEmpty)
                .opacity(env.previewSpec.prompt.isEmpty ? MontWhite.disabled : 1)
            }
            .padding(.top, 14)
            .padding(.bottom, 10)
            .padding(.leading, Mont.padLeft)
            .padding(.trailing, Mont.padRight)
            .background(Mont.surface)
        }
    }
}
