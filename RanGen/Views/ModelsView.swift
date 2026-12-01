import SwiftUI
import UniformTypeIdentifiers

/// Model management: what's installed, what can be downloaded, and how to drop
/// your own in through the Files app.
struct ModelsView: View {
    @Environment(Studio.self) private var env
    @State private var showImporter = false
    @State private var pendingDelete: InstalledModel?

    var body: some View {
        @Bindable var studio = env

        List {
            installedSection
            addYourOwnSection
            downloadSection
            communitySection
        }
        .montList()
        .navigationTitle("Models")
        .refreshable { env.models.refresh() }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case let .success(urls):
                guard let url = urls.first else { return }
                Task { await env.models.importFolder(at: url) }
            case let .failure(error):
                env.models.lastError = error.localizedDescription
            }
        }
        .alert(
            "Couldn't add that model",
            isPresented: Binding(
                get: { env.models.lastError != nil },
                set: { if !$0 { env.models.lastError = nil } }
            )
        ) {
            Button("OK", role: .cancel) { env.models.lastError = nil }
        } message: {
            Text(env.models.lastError ?? "")
        }
        .confirmationDialog(
            "Delete this model?",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let model = pendingDelete { env.models.delete(model) }
                pendingDelete = nil
            }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("\(pendingDelete?.sizeDescription ?? "") will be freed. You can download or drop it in again later.")
        }
        .montToast($studio.toast)
    }

    // MARK: - Installed

    private var installedSection: some View {
        Section {
            if env.models.models.isEmpty {
                Text("No models installed. Download one below, or add your own from Files.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(env.models.models) { model in
                    Button {
                        env.settings.selectedModelID = model.id
                    } label: {
                        HStack(spacing: 12) {
                            Text(isSelected(model) ? "In use" : "Use")
                                .montStatus()
                                .textCase(.uppercase)
                                .foregroundStyle(Mont.white(isSelected(model) ? MontWhite.active : MontWhite.dim))
                                .frame(width: 44, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(model.displayName)
                                    .font(.subheadline.weight(.medium))
                                Text("\(model.architectureDescription) · \(model.sizeDescription)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                    }
                    .foregroundStyle(.primary)
                    .swipeActions {
                        Button(role: .destructive) {
                            pendingDelete = model
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }

            let unusable = env.models.unusableFolderNames()
            if !unusable.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Not recognised as models", systemImage: "exclamationmark.triangle")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                    Text(unusable.joined(separator: ", "))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("Each needs merges.txt, vocab.json, TextEncoder.mlmodelc, VAEDecoder.mlmodelc and a U-Net somewhere inside.")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        } header: {
            Text("Installed")
        } footer: {
            if !env.models.models.isEmpty {
                Text("Tap to choose which model the Stable Diffusion engine uses. Swipe to delete.")
            }
        }
    }

    private func isSelected(_ model: InstalledModel) -> Bool {
        env.activeModel?.id == model.id
    }

    // MARK: - Drop-in

    private var addYourOwnSection: some View {
        Section {
            Button {
                showImporter = true
            } label: {
                HStack {
                    Label("Pick a folder from Files", systemImage: "folder.badge.plus")
                    Spacer()
                    if env.models.isImporting { ProgressView().controlSize(.small) }
                }
            }
            .disabled(env.models.isImporting)

            VStack(alignment: .leading, spacing: 6) {
                Text("Or drop models straight in")
                    .font(.caption.weight(.semibold))
                Text("RanGen has its own folder in Files, at **On My iPhone › RanGen › Models**. Put a model folder in there and pull to refresh — no download needed.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text("Community models usually ship as a .zip. Download it in Safari, tap it in Files to unzip, then move the folder in. There's a READ ME in the folder with the full format.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        } header: {
            Text("Add your own")
        }
    }

    // MARK: - Download

    private var downloadSection: some View {
        Section {
            ForEach(ModelCatalog.downloadable) { model in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(model.name).font(.subheadline.weight(.semibold))
                                if let badge = model.badge {
                                    MontChip(text: badge, on: true)
                                }
                            }
                            Text(model.approxSizeDescription)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        downloadControl(model)
                    }

                    Text(model.detail)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if env.downloader.isDownloading(model) {
                        VStack(alignment: .leading, spacing: 4) {
                            ProgressView(value: env.downloader.fraction).tint(.white)
                            HStack {
                                Text(env.downloader.progressDescription)
                                Spacer()
                                Text(env.downloader.currentFileName).lineLimit(1)
                            }
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.tertiary)
                        }
                    }
                }
                .padding(.vertical, 2)
            }

            if case let .failed(message) = env.downloader.phase {
                Text(message)
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }
        } header: {
            Text("Download")
        } footer: {
            Text("Fetched directly from Hugging Face over Wi-Fi. Files land in a staging folder and only become a model once every byte has arrived, so a cancelled download can't leave a broken one behind.")
        }
    }

    private func downloadControl(_ model: CatalogModel) -> some View {
        Group {
            if env.downloader.isDownloading(model) {
                Button("Cancel") { env.downloader.cancel() }
                    .font(.caption)
            } else if env.downloader.phase.isBusy {
                Text("waiting")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            } else {
                Button {
                    env.downloader.start(model, library: env.models)
                } label: {
                    Label("Get", systemImage: "arrow.down.circle")
                        .font(.caption.weight(.semibold))
                }
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }

    // MARK: - Community

    private var communitySection: some View {
        Section {
            ForEach(ModelCatalog.manual) { model in
                VStack(alignment: .leading, spacing: 6) {
                    Text(model.name)
                        .montPanelRow()
                        .textCase(.uppercase)
                        .foregroundStyle(Mont.white(MontWhite.primary))

                    Text(model.summary)
                        .montStatus()
                        .textCase(.uppercase)
                        .foregroundStyle(
                            Mont.white(model.neuralEngine ? MontWhite.detail : MontWhite.disabled)
                        )

                    Text(model.detail)
                        .montBody()
                        .foregroundStyle(Mont.white(MontWhite.detail))
                        .fixedSize(horizontal: false, vertical: true)

                    if let url = model.downloadURL {
                        Link(destination: url) {
                            Text("Download \(model.fileName)")
                                .montDetail()
                                .foregroundStyle(Mont.live)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.top, 2)
                    }
                }
                .padding(.vertical, 4)
            }
        } header: {
            Text("Add by hand")
        } footer: {
            Text(manualSteps)
        }
    }

    /// The three steps, spelled out. The previous version linked to a repo
    /// root containing eight near-identical archives across `original/` and
    /// `split_einsum/` folders, which told you nothing about which one an
    /// iPhone wants — so every link above now points at one exact file.
    private var manualSteps: String {
        """
        1. Tap a download above. Safari saves the .zip to Files.
        2. In Files, tap the .zip to unzip it.
        3. Drag the unzipped folder into On My iPhone › RanGen › Models, then pull to refresh here.

        Portrait builds generate selfie-shaped images with nothing cropped \
        away, but run on the GPU. Neural Engine builds are much faster and \
        square, so RanGen crops them to shape. RanGen reads each model's real \
        resolution from the model itself, so either works without being told.
        """
    }
}
