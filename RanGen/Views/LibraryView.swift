import SwiftUI

/// What you kept. Newest first.
///
/// A grid in MontUI: cells get no fill, not at rest and not when selected.
/// The images are the only colour on the screen, which is the point.
struct LibraryView: View {
    @Environment(Studio.self) private var env
    @State private var selected: Generation?

    private let columns = [
        GridItem(.flexible(), spacing: 1),
        GridItem(.flexible(), spacing: 1),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MontSurface(top: Mont.topInset, bottom: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Saved")
                            .montTitle()
                            .textCase(.uppercase)
                            .foregroundStyle(.white)
                        HStack(alignment: .top, spacing: 28) {
                            MontMetric(value: "\(env.library.items.count)", label: "Images")
                            MontMetric(value: env.library.totalSizeDescription, label: "On disk")
                            Spacer()
                        }
                    }
                    Spacer()
                }
            }
            MontHair()

            if env.library.items.isEmpty {
                MontSurface {
                    Text("Swipe a card up to keep it. Each one remembers its prompt and both seeds, so you can carry on from it later.")
                        .montBody()
                        .foregroundStyle(Mont.white(MontWhite.detail))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 1) {
                        ForEach(env.library.items) { item in
                            Button { selected = item } label: { cell(item) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(.black)
        .navigationBarHidden(true)
        .sheet(item: $selected) { item in
            LibraryDetailView(generation: item)
        }
    }

    private func cell(_ item: Generation) -> some View {
        ZStack {
            Rectangle().fill(Mont.white(MontWhite.track))
            if let image = env.library.image(for: item) {
                Image(uiImage: image).resizable().scaledToFill()
            }
        }
        .aspectRatio(1, contentMode: .fill)
        .clipped()
        .overlay(alignment: .bottomLeading) {
            Text(item.spec.imageSeed.seedCode)
                .montStatus()
                .foregroundStyle(.white)
                .padding(.vertical, 4)
                .padding(.horizontal, 6)
                .background(.black.opacity(0.55))
        }
    }
}

/// One saved generation, and the way back into the deck from it.
struct LibraryDetailView: View {
    let generation: Generation

    @Environment(Studio.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let image = env.library.image(for: generation) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                }

                MontSurface(top: 16) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .top, spacing: 28) {
                            MontMetric(value: generation.spec.optionsSeed.seedCode, label: "Combo")
                            MontMetric(value: generation.spec.imageSeed.seedCode, label: "Seed")
                            Spacer()
                        }

                        Text(generation.spec.prompt)
                            .montBody()
                            .foregroundStyle(Mont.white(MontWhite.primary))
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)

                        MontHair()

                        MontHeading(text: "Template")
                        Text(generation.spec.template)
                            .montBody()
                            .foregroundStyle(Mont.white(MontWhite.detail))
                            .fixedSize(horizontal: false, vertical: true)

                        Text("\(generation.engine) · \(generation.createdAt.formatted(date: .abbreviated, time: .shortened))")
                            .montStatus()
                            .foregroundStyle(Mont.white(MontWhite.disabled))
                    }
                }

                MontHair()

                MontSurface {
                    VStack(alignment: .leading, spacing: 16) {
                        Button {
                            env.load(generation)
                            dismiss()
                        } label: {
                            Text("Carry on from this")
                                .montCommand()
                                .textCase(.uppercase)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(MontWord(size: 15))

                        Button {
                            guard let image = env.library.image(for: generation) else { return }
                            Task {
                                let outcome = await PhotoSaver.save(image)
                                env.toast = outcome.message
                            }
                        } label: {
                            Text("Save to Photos")
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(MontWord(size: 13, rest: MontWhite.dim))

                        Button {
                            confirmDelete = true
                        } label: {
                            Text("Delete")
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(MontWord(size: 13, tint: Mont.danger))
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .background(.black)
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
            Text("Removed from RanGen. Anything already in Photos stays there.")
        }
    }
}
