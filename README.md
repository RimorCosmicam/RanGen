# RanGen

A prompt slot machine for iPhone. You write a prompt with holes in it, RanGen
fills the holes at random, and generates the image **entirely on device**.

```
<hair color> anime girl, <pose> at <place>, looking up at the sky, <art style>, <lighting>
```

→ *"lavender anime girl, sitting on the edge with legs dangling at a rooftop
above a sleeping city, looking up at the sky, 90s anime cel animation, golden
backlight with lens flare"*

Then do one of three things with the result:

| | |
|---|---|
| **Save** | Keep this exact image. Goes to Photos, and to RanGen's library with the prompt and both seeds attached. |
| **New seed** | Same resolved prompt, different image. |
| **New combo** | Roll fresh options — a different prompt entirely. |

No account. No API key. No server. Nothing leaves the phone.

---

## Two seeds, not one

This is the bit that makes the three buttons genuinely different.

- `optionsSeed` decides **which options get picked**
- `imageSeed` decides **the image noise**

They're independent, so "same prompt, new image" and "new prompt" are separate
actions rather than two names for a reroll. Both are shown in the UI as short
codes (`7F3A-91C4`) so a result you liked can be found again.

Randomness runs through SplitMix64 seeded explicitly — never `Swift.Hasher`,
which is seeded per process and would change the meaning of a saved seed
between launches.

**Pinning a slot does not disturb the others.** A pinned slot still draws from
the random stream and discards the result, so every slot consumes exactly one
value whether pinned or not. Pin `<hair color>` and the other slots keep
rolling exactly as they did. There's a regression test for this.

## The option lists

**609 options across 36 categories**, built in. Among them:

*People* — hair colour, hair style, eye colour, expression, pose, outfit,
fabric, accessory
*Place* — place, background, time of day, weather, season
*Look* — art style, medium, lighting, colour palette, texture, material
*Camera* — camera angle, shot type, lens, composition, film stock
*Feel* — mood, genre, era
*Things* — creature, animal, flower, food, drink, vehicle, profession,
fantasy class

Slot names are matched through **95 synonyms**, so `<outfit>`, `<clothing>` and
`<clothes>` all resolve, as do `<colour palette>`, `<palette>` and
`<color scheme>`. Plurals work too.

Three ways to get options a slot doesn't have:

1. **Inline** — declare them in the prompt: `<dawn|dusk|midnight>`
2. **By hand** — type them into the slot editor
3. **On device** — tap ✨ and Apple's language model writes 16 more

That third one works for slot names the catalog has never heard of. Type
`<cyberpunk prosthetic>` and you get usable options for it, offline.

## Engines

| Engine | Seed | Download | Notes |
|---|---|---|---|
| **Stable Diffusion** | ✅ real | ~1.1 GB | Core ML on the Neural Engine via [apple/ml-stable-diffusion](https://github.com/apple/ml-stable-diffusion). The only engine that can actually reproduce a result. |
| **Image Playground** | ❌ none | none | Apple's own on-device model. Zero setup on an Apple Intelligence device — but it's a *system sheet*, so each image needs a tap in Apple's UI, and there's no seed parameter anywhere in the API. A toy mode. |
| **Procedural** | ✅ real | none | Deterministic abstract art drawn with Core Graphics. Not a diffusion model and doesn't pretend to be — it exists so the whole app works the moment you launch it, and it's what the tests run against. |

## Speed, and why there's no LCM

Short answer: **use SD-Turbo, not LCM.**

Apple's `ml-stable-diffusion` ships three schedulers — `pndm`,
`dpmSolverMultistep` and `discreteFlow` (for SD3). There is **no LCM
scheduler**, so an LCM-distilled U-Net gets driven by a solver it was never
distilled for, and the results come out soft and washed out. RanGen detects
`lcm` in a model's folder name and says so rather than letting you wonder why
it looks wrong.

SD-Turbo is distilled adversarially instead, and runs fine on a standard
scheduler: **2 steps, guidance 0**, against 25 steps at guidance 7.5 for a
base model. That is the speed you were looking for. One caveat: Turbo's
reference setup wants `trailing` timestep spacing, and Apple's
`TimeStepSpacing` offers only `linspace`, `leading` and `karras` — so it runs
slightly off-reference, which in practice costs a little fidelity rather than
breaking it.

Because those two regimes are an order of magnitude apart, **the model's own
settings win by default**. A Turbo model run at guidance 7.5 looks burnt; a
base model run at 2 steps looks like noise. Either reads as "this app is
broken" rather than "this is misconfigured". Turn it off in Settings to drive
the sliders yourself.

RanGen also reads each model's **real converted resolution** out of the
U-Net's `metadata.json` instead of assuming 512, so a 384px Turbo or a
non-square conversion is driven at its true size. Two traps there, both of
which fail silently: that file's root is a JSON *array*, and `shape` is a
*string* like `"[1, 4, 48, 48]"`.

## Shape

The deck is portrait, because the target is a selfie-shaped result.

Be clear about what that is: nearly every Core ML conversion in the wild is
square, so a portrait result is a **centre crop of a square generation**, not
a portrait generation. It costs real pixels and it can clip a head. The honest
fix is a model converted at a portrait resolution — and since RanGen reads the
native size from the model, dropping one in Just Works.

## Models

**Download in app** — the Models tab fetches Apple's Core ML conversions
straight from Hugging Face, file by file. No archive handling, because those
repos publish plain `.mlmodelc` trees. Files land in a hidden staging folder
and only become a model once every byte has arrived, so a cancelled download
can't leave a broken one behind.

- SD 2.1 base, palettized — 1.1 GB, best size-to-quality on an iPhone
- SD 1.5, palettized — 1.6 GB
- SD 2.1 base, full precision — 2.6 GB

**Drop your own in** — RanGen has a folder in Files at
**On My iPhone › RanGen › Models**. Put a model folder in there, pull to
refresh, done. There's also a folder picker in the app.

A folder counts as a model when it contains, *at any depth*:

```
merges.txt  vocab.json
TextEncoder.mlmodelc  VAEDecoder.mlmodelc
Unet.mlmodelc   (or UnetChunk1.mlmodelc + UnetChunk2.mlmodelc)
```

Optional: `VAEEncoder.mlmodelc` (image-to-image), `TextEncoder2.mlmodelc`
(marks it as SDXL, 1024×1024).

The "at any depth" matters: people unzip an archive and get
`MyModel/split_einsum/compiled/…`, and RanGen goes looking rather than
declaring the model invalid.

**Anime models** — [coreml-community](https://huggingface.co/coreml-community)
has Anything v4, Waifu Diffusion and Counterfeit, which is what you actually
want for the example prompt. Those ship as a single `.zip`, so RanGen can't
stream them in directly — but iOS Files unzips natively, which is why there's
no archive library in this repo. Download in Safari, tap to unzip, drag the
folder into RanGen. Prefer any build with `split_einsum` in the name; those are
compiled for the Neural Engine.

---

## Building in public

**There is no Xcode on the machine this was written on.** Not a joke — the app
was written against the SDK docs and `#if canImport` guards, and
[CI](.github/workflows/ci.yml) is the compiler. Every push builds and tests on
a macOS runner against an iPhone 16 Pro simulator.

So: **if the badge is red, the code is wrong, and the build log is the review.**

Two frameworks are behind `#if canImport` so the project compiles on older
SDKs, with the feature compiled out rather than the build broken:

- `ImagePlayground` (iOS 18.1+ SDK) — Apple's image model
- `FoundationModels` (iOS 26+ SDK) — the on-device option writer

CI prints which of the two the runner's SDK actually covered, so a green build
says exactly how much was verified.

### Install the unsigned IPA

Every successful CI run uploads a `RanGen-unsigned-ipa` artifact containing
the `.ipa` and a `BUILD-INFO.txt` that records the commit, the Xcode version
it was built with, and whether `ImagePlayground` and `FoundationModels` were
compiled in or out of that specific binary.

Download it from the
[Actions tab](../../actions) — open the newest green run, then **Artifacts**
at the bottom.

**It is unsigned, so it will not install on its own.** It has to be re-signed
with an Apple ID first:

| Tool | How |
|---|---|
| [Sideloadly](https://sideloadly.io) | Plug the iPhone in, drag the `.ipa` on, enter your Apple ID, click Start. |
| [AltStore](https://altstore.io) | Install AltServer on the Mac, then **AltStore ▸ My Apps ▸ +** and pick the `.ipa`. |

Unzip the artifact first — GitHub serves artifacts as a `.zip`, so you want the
`.ipa` inside it, not the download itself.

#### What a free Apple ID can and can't do

Worth knowing before you spend time on it:

- **Apps expire after 7 days.** Re-sign and reinstall to keep going. A paid
  account gets a year.
- **The increased-memory entitlement isn't available.** A free-provisioned app
  keeps the standard memory limit, and loading a ~1.1 GB Core ML model is
  exactly the thing iOS kills — so the **Stable Diffusion engine may not run**
  this way. The Procedural and Image Playground engines are unaffected, so the
  slot machine itself — templates, dropdowns, pinning, both seeds, re-rolls,
  the library, the on-device option writer — is all fully testable.
- **Three sideloaded apps at a time**, per Apple's limit.

If on-device Stable Diffusion is the part you care about most, a paid
Developer account (or just installing Xcode and pressing ⌘R) is the route that
actually gets you there.

### Run it

```bash
open RanGen.xcodeproj
```

Target is iOS 18.0, iPhone-only, portrait. Xcode resolves
`apple/ml-stable-diffusion` on first open. Change
`PRODUCT_BUNDLE_IDENTIFIER` from `dev.rangen.RanGen` to something of your own
before running on a device.

For the Core ML engine on a physical device, consider enabling the increased
memory limit — see the comment in [`RanGen/RanGen.entitlements`](RanGen/RanGen.entitlements).
It's deliberately not wired into the build settings, because a signing failure
there would stop you running the app at all.

### Tests

The suite covers the parts worth protecting: RNG determinism (pinned to known
FNV-1a vectors), template parsing including malformed input, the two-seed
separation, catalog invariants, model-folder validation, and the on-device
model's output parser — which is where the real brittleness lives, since
language models drift toward bullets however firmly you ask them not to.

```bash
xcodebuild test -project RanGen.xcodeproj -scheme RanGen \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro'
```

## Layout

```
RanGen/
  Core/              SplitMix64, stable hashing
  Models/            PromptTemplate parser, Slot, GenerationSpec
  Catalog/           the 609 options and the starter templates
  Generators/        engine protocol + the three engines + option inventor
  ModelManagement/   validation, Hugging Face catalog, downloader
  Store/             Studio (the state), library, settings, Photos
  Views/             SwiftUI screens
RanGenTests/         the suite above
```
