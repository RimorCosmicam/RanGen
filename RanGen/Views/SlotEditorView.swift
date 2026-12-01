import SwiftUI

/// Edits one slot: pin a value, add your own, or have the on-device model
/// invent more.
struct SlotEditorView: View {
    let slotName: String

    @Environment(Studio.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var newOption = ""
    @FocusState private var isAddFieldFocused: Bool

    private var slot: Slot? { env.slot(named: slotName) }

    var body: some View {
        NavigationStack {
            Group {
                if let slot {
                    content(slot)
                } else {
                    ContentUnavailableView(
                        "Slot removed",
                        systemImage: "questionmark.square.dashed",
                        description: Text("This slot is no longer in the template.")
                    )
                }
            }
            .navigationTitle(slot?.displayName ?? slotName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.fontWeight(.semibold)
                }
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button {
                            env.resetOptionsToCatalog(for: slotName)
                        } label: {
                            Label("Reset to built-in options", systemImage: "arrow.counterclockwise")
                        }
                        if let slot, slot.isPinned {
                            Button {
                                env.pin(nil, on: slotName)
                            } label: {
                                Label("Unpin", systemImage: "pin.slash")
                            }
                        }
                    } label: {
                        // A word, not a glyph: MontUI allows vector icons but
                        // prefers a word wherever one fits.
                        Text("More")
                            .montDetail()
                            .textCase(.uppercase)
                            .foregroundStyle(Mont.white(MontWhite.dim))
                    }
                }
            }
        }
        .presentationDetents([.large])
    }

    @ViewBuilder
    private func content(_ slot: Slot) -> some View {
        List {
            Section {
                Button {
                    env.pin(nil, on: slotName)
                } label: {
                    HStack {
                        Label("Random every roll", systemImage: "die.face.5")
                        Spacer()
                        if slot.choice.isRandom {
                            Text("On")
                                .montStatus()
                                .textCase(.uppercase)
                                .foregroundStyle(Mont.white(MontWhite.active))
                        }
                    }
                }
                .foregroundStyle(.primary)

                if !slot.options.isEmpty {
                    Button {
                        // Roll once and pin the result — a quick way to lock in
                        // something you liked without scrolling for it.
                        var generator = SplitMix64(seed: .freshSeed())
                        if let picked = slot.options.seededPick(using: &generator) {
                            env.pin(picked, on: slotName)
                        }
                    } label: {
                        Label("Roll one and pin it", systemImage: "dice")
                    }
                }
            } footer: {
                Text(footerText(slot))
            }

            Section("Options (\(filtered(slot).count))") {
                if filtered(slot).isEmpty {
                    Text(slot.options.isEmpty
                         ? "No options yet. Add one below, or let the on-device model write some."
                         : "Nothing matches “\(search)”.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ForEach(filtered(slot), id: \.self) { option in
                    Button {
                        env.pin(option, on: slotName)
                    } label: {
                        HStack {
                            Text(option)
                            Spacer()
                            if slot.choice.pinnedValue == option {
                                Text("Pinned")
                                    .montStatus()
                                    .textCase(.uppercase)
                                    .foregroundStyle(Mont.live)
                            }
                        }
                    }
                    .foregroundStyle(.primary)
                    .swipeActions {
                        Button(role: .destructive) {
                            env.removeOption(option, from: slotName)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }

            Section {
                HStack {
                    TextField("Add your own option", text: $newOption)
                        .focused($isAddFieldFocused)
                        .onSubmit(commitNewOption)
                        .submitLabel(.done)
                    Button {
                        commitNewOption()
                    } label: {
                        Text("Add")
                            .montDetail()
                            .textCase(.uppercase)
                    }
                    .disabled(newOption.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                Button {
                    Task { await env.inventMoreOptions(for: slotName) }
                } label: {
                    HStack {
                        Label(
                            env.inventor.isWorking ? "Writing options…" : "Generate 16 more on device",
                            systemImage: "sparkles"
                        )
                        Spacer()
                        if env.inventor.isWorking { ProgressView().controlSize(.small) }
                    }
                }
                .disabled(!OptionInventor.status.isReady || env.inventor.isWorking)
            } footer: {
                Text(OptionInventor.status.explanation)
            }
        }
        .montList()
        .searchable(text: $search, prompt: "Filter options")
    }

    private func footerText(_ slot: Slot) -> String {
        if let pinned = slot.choice.pinnedValue {
            return "Pinned to “\(pinned)”. This slot will use that value on every roll until you unpin it."
        }
        return "A pinned slot keeps its value while the rest keep rolling — and pinning never changes what the other slots draw."
    }

    private func filtered(_ slot: Slot) -> [String] {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return slot.options }
        return slot.options.filter { $0.localizedCaseInsensitiveContains(query) }
    }

    private func commitNewOption() {
        let text = newOption
        newOption = ""
        env.addOption(text, to: slotName)
        isAddFieldFocused = false
    }
}
