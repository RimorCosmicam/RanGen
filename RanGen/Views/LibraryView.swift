import SwiftUI

/// Everything you've generated, newest first. Each item keeps its spec, so any
/// of them can be reopened in the Studio and re-rolled.
struct LibraryView: View {
    @Environment(Studio.self) private var env
    @State private var selected: Generation?

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
    ]

    var body: some View {
        Group {
            if env.library.items.isEmpty {
                ContentUnavailableView {
                    Label("Nothing saved yet", systemImage: "square.grid.2x2")
                } description: {
                    Text("Generated images land here automatically. Each one remembers the prompt and both seeds that made it.")
                }
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(env.library.items) { item in
                            Button {
                                selected = item
                            } label: {
                                thumbnail(item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                }
                .background(Color.black)
            }
        }
        .navigationTitle("Library")
        .sheet(item: $selected) { item in
            LibraryDetailView(generation: item)
        }
    }

    private func thumbnail(_ item: Generation) -> some View {
        ZStack(alignment: .bottomLeading) {
            if let image = env.library.image(for: item) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle().fill(Theme.surface)
            }
        }
        .aspectRatio(1, contentMode: .fill)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .overlay(alignment: .bottomLeading) {
            Text(item.spec.imageSeed.seedCode)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(.black.opacity(0.55), in: Capsule())
                .padding(6)
        }
    }
}

/// One saved generation, with the spec spelled out and a route back into the
/// Studio.
struct LibraryDetailView: View {
    let generation: Generation

    @Environment(Studio.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var isSaving = false
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if let image = env.library.image(for: generation) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }

                    HStack(spacing: 8) {
                        Pill(text: "combo \(generation.spec.optionsSeed.seedCode)", tint: Theme.accent)
                        Pill(text: "seed \(generation.spec.imageSeed.seedCode)", tint: Theme.accentWarm)
                        Spacer()
                        Text(generation.createdAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }

                    Card {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("PROMPT")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.secondary)
                                .kerning(0.8)
                            Text(generation.spec.prompt)
                                .font(.callout)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                            Divider().overlay(Theme.hairline)
                            Text("TEMPLATE")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.secondary)
                                .kerning(0.8)
                            Text(generation.spec.template)
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(generation.engine)
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }

                    VStack(spacing: 10) {
                        Button {
                            env.load(generation)
                            dismiss()
                        } label: {
                            Label("Open in Studio", systemImage: "wand.and.stars")
                        }
                        .buttonStyle(PrimaryButtonStyle())

                        HStack(spacing: 10) {
                            Button {
                                guard let image = env.library.image(for: generation) else { return }
                                isSaving = true
                                Task {
                                    let outcome = await PhotoSaver.save(image)
                                    env.toast = outcome.message
                                    isSaving = false
                                }
                            } label: {
                                Label("Save", systemImage: "square.and.arrow.down")
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                            }
                            .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 14))

                            Button(role: .destructive) {
                                confirmDelete = true
                            } label: {
                                Label("Delete", systemImage: "trash")
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                            }
                            .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 14))
                        }
                        .font(.subheadline.weight(.medium))
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .background(Color.black)
            .navigationTitle("Saved")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog(
                "Delete this image?",
                isPresented: $confirmDelete,
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    env.library.delete(generation)
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The image and its prompt are removed from RanGen's library. Anything already saved to Photos stays there.")
            }
        }
    }
}
