import SwiftUI

struct SettingsView: View {
    @Environment(Studio.self) private var env
    @State private var confirmClear = false

    var body: some View {
        @Bindable var studio = env

        List {
            engineSection
            outputSection
            // Always reachable. This used to be inside the Core ML branch,
            // which meant that on a device defaulting to Image Playground
            // there was no route to Models at all — you couldn't install the
            // model you needed in order to see the section that installs it.
            modelsSection
            if env.settings.engine == .coreML {
                diffusionSection
            }
            librarySection
            onDeviceSection
            aboutSection
        }
        .montList()
        .navigationTitle("Settings")
        .confirmationDialog(
            "Clear the library?",
            isPresented: $confirmClear,
            titleVisibility: .visible
        ) {
            Button("Delete everything", role: .destructive) { env.library.deleteAll() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Every saved image and prompt in RanGen is deleted. Anything you already saved to Photos stays there. This can't be undone.")
        }
        .montToast($studio.toast)
    }

    // MARK: - Engine

    private var engineSection: some View {
        Section {
            ForEach(Engine.allCases) { engine in
                Button {
                    env.settings.engine = engine
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Text(env.settings.engine == engine ? "In use" : "Use")
                            .montStatus()
                            .textCase(.uppercase)
                            .foregroundStyle(Mont.white(env.settings.engine == engine ? MontWhite.active : MontWhite.dim))
                            .frame(width: 44, alignment: .leading)
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(engine.title).font(.subheadline.weight(.medium))
                                if !engine.supportsSeed {
                                    MontChip(text: "no seed", tint: Mont.danger)
                                }
                            }
                            Text(engine.subtitle)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            if let reason = env.unusableReason(engine) {
                                Text(reason)
                                    .font(.caption2)
                                    .foregroundStyle(.orange)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer()
                    }
                }
                .foregroundStyle(.primary)
            }
        } header: {
            Text("Engine")
        } footer: {
            Text("Only Stable Diffusion honours a seed, which is what makes a result reproducible. Image Playground is Apple's own on-device model — no download at all, but it opens a system sheet and gives no seed control.")
        }
    }

    // MARK: - Output

    private var outputSection: some View {
        Section {
            Picker("Shape", selection: Binding(
                get: { env.settings.outputShape },
                set: { env.settings.outputShape = $0 }
            )) {
                ForEach(OutputShape.allCases) { shape in
                    Text("\(shape.word) \(shape.ratioLabel)").tag(shape)
                }
            }

            Picker("Size", selection: Binding(
                get: { env.settings.outputUpscale },
                set: { env.settings.outputUpscale = $0 }
            )) {
                ForEach(ImageUpscaler.factors, id: \.self) { factor in
                    Text(ImageUpscaler.label(for: factor, nativeSide: nativeSide)).tag(factor)
                }
            }
        } header: {
            Text("Output")
        } footer: {
            Text(outputFooter)
        }
    }

    private var outputFooter: String {
        "Nearly every Core ML conversion is square, so a portrait result is a "
            + "centre crop of a square generation rather than a portrait "
            + "generation. That costs real pixels and can clip a head. RanGen "
            + "reads the native size out of whatever model you install, so a "
            + "portrait-converted model would be used at its true shape."
    }

    // MARK: - Models

    private var modelsSection: some View {
        Section {
            NavigationLink {
                ModelsView()
            } label: {
                HStack {
                    Text("Models")
                    Spacer()
                    Text(env.activeModel?.displayName ?? "None installed")
                        .montDetail()
                        .foregroundStyle(Mont.white(MontWhite.dim))
                        .lineLimit(1)
                }
            }

            // The ceiling iOS kills the app at, minus what's in use. It
            // decides whether a model can load, and it's the one number a
            // crash on loading comes down to.
            HStack {
                Text("Memory free")
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(MemoryBudget.availableDescription)
                        .montDetail()
                        .foregroundStyle(Mont.white(MontWhite.dim))
                    Text("before iOS closes the app")
                        .montStatus()
                        .foregroundStyle(Mont.white(MontWhite.disabled))
                }
            }

            if let model = env.activeModel {
                HStack {
                    Text("Resolution")
                    Spacer()
                    Text(model.architectureDescription)
                        .montDetail()
                        .foregroundStyle(Mont.white(MontWhite.dim))
                }
                // Shown because it is the thing that decides whether a run
                // works at all, and because when it reads wrong this row is
                // what tells us the model's metadata didn't parse.
                HStack {
                    Text("Guidance")
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(model.supportsGuidance ? "On" : "Off")
                            .montDetail()
                            .foregroundStyle(
                                model.supportsGuidance ? Mont.white(MontWhite.dim) : Mont.live
                            )
                        Text(model.guidanceEvidence.label)
                            .montStatus()
                            .foregroundStyle(
                                Mont.white(
                                    model.guidanceEvidence.isMeasured
                                        ? MontWhite.disabled : MontWhite.detail
                                )
                            )
                    }
                }
            }

            // A Turbo model run with base settings looks burnt; a base model
            // run with Turbo settings looks like noise. Let the model decide.
            Toggle(
                "Use the model's own settings",
                isOn: Binding(
                    get: { env.settings.followModelDefaults },
                    set: { env.settings.followModelDefaults = $0 }
                )
            )
        } header: {
            Text("Model")
        } footer: {
            if let warning = env.activeModel?.warning {
                Text(warning)
            } else if env.settings.followModelDefaults, let model = env.activeModel {
                Text("Running at \(model.recommendedSteps) steps, guidance \(String(format: "%.1f", model.recommendedGuidance)) — the figures this model was distilled for. Turn this off to use the sliders below.")
            } else {
                Text("The sliders below are in charge.")
            }
        }
    }

    // MARK: - Diffusion

    private var diffusionSection: some View {
        @Bindable var studio = env
        return Section {
            Picker("Steps", selection: Binding(
                get: { env.settings.stepCount },
                set: { env.settings.stepCount = $0 }
            )) {
                ForEach(AppSettings.stepChoices, id: \.self) { count in
                    Text("\(count)").tag(count)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Guidance")
                    Spacer()
                    Text(String(format: "%.1f", env.settings.guidanceScale))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Slider(
                    value: Binding(
                        get: { env.settings.guidanceScale },
                        set: { env.settings.guidanceScale = $0 }
                    ),
                    in: 1...15,
                    step: 0.5
                )
                .tint(.white)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Negative prompt").font(.subheadline)
                TextField(
                    "What to steer away from",
                    text: Binding(
                        get: { env.settings.negativePrompt },
                        set: { env.settings.negativePrompt = $0 }
                    ),
                    axis: .vertical
                )
                .font(.caption)
                .lineLimit(2...4)
            }
        } header: {
            Text("Stable Diffusion")
        } footer: {
            Text(diffusionFooter)
        }
    }

    /// The active model’s native resolution, used to label the size picker.
    private var nativeSide: Int {
        env.activeModel?.nativeSide ?? 512
    }

    private var diffusionFooter: String {
        "Fewer steps means a faster image. On an iPhone, 8–12 steps takes a handful "
            + "of seconds; 30+ can take a minute. Guidance controls how literally the "
            + "model follows the prompt.\n\n"
            + "A model’s resolution is fixed when it is converted — this one is "
            + "\(nativeSide)px. Scaling up resamples it cleanly, which looks better than "
            + "letting the display stretch it, but it does not add detail. For genuinely "
            + "more detail you need a model converted at a higher resolution."
    }

    // MARK: - Library

    private var librarySection: some View {
        Section {
            Toggle(
                "Keep every generation",
                isOn: Binding(
                    get: { env.settings.autosaveToLibrary },
                    set: { env.settings.autosaveToLibrary = $0 }
                )
            )
            HStack {
                Text("Saved images")
                Spacer()
                Text("\(env.library.items.count) · \(env.library.totalSizeDescription)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button("Clear library", role: .destructive) { confirmClear = true }
                .disabled(env.library.items.isEmpty)
        } header: {
            Text("Library")
        } footer: {
            Text("With this off, only the images you explicitly save are kept.")
        }
    }

    // MARK: - On-device model

    private var onDeviceSection: some View {
        Section {
            HStack(alignment: .top, spacing: 10) {
                Text(OptionInventor.status.isReady ? "Ready" : "Off")
                    .montStatus()
                    .textCase(.uppercase)
                    .foregroundStyle(OptionInventor.status.isReady ? Mont.live : Mont.white(MontWhite.disabled))
                    .frame(width: 44, alignment: .leading)
                VStack(alignment: .leading, spacing: 3) {
                    Text(OptionInventor.status.isReady ? "Available" : "Unavailable")
                        .font(.subheadline.weight(.medium))
                    Text(OptionInventor.status.explanation)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } header: {
            Text("On-device option writer")
        } footer: {
            Text("When available, any slot gets a “Generate 16 more” button — including slot names the built-in catalog has never heard of. It runs on Apple's on-device language model, so it works offline and nothing is uploaded.")
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        Section {
            HStack {
                Text("Built-in options")
                Spacer()
                Text("\(SlotCatalog.totalOptionCount) across \(SlotCatalog.allKeys.count) categories")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack {
                Text("Starter templates")
                Spacer()
                Text("\(TemplatePresets.all.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack {
                Text("Version")
                Spacer()
                Text(versionString)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("About")
        } footer: {
            Text("RanGen generates everything on device. No account, no API key, no server.")
        }
    }

    private var versionString: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "0"
        let build = info?["CFBundleVersion"] as? String ?? "0"
        return "\(version) (\(build))"
    }
}
