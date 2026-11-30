# Contributing to Pawformance

Thanks for stopping by! 🐾 Bug fixes, new animals, docs and ideas are all welcome.

## Development setup

You need macOS 13+ and either Xcode or just the Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/dudo50/pawformance.git
cd pawformance
swift build                 # build everything
./scripts/test.sh           # run the test suite
swift run Pawformance       # run the app from the terminal (Ctrl-C to quit)
./scripts/build-app.sh      # build dist/Pawformance.app, .zip and .dmg
```

Project layout:

| Path | What's inside |
| --- | --- |
| `Sources/PawKit/Species.swift` | Every animal, as numbers |
| `Sources/PawKit/RunnerRenderer.swift` | The procedural animation rig (legs, spine, head, tail, nap pose) |
| `Sources/PawKit/RunnerSprite.swift` | Fits the frames into the 31×18 pt menu bar canvas and draws them |
| `Sources/PawKit/Samplers.swift` | CPU, memory, GPU and network sampling |
| `Sources/Pawformance/` | The menu bar app (AppKit + SwiftUI) |
| `Sources/AssetRenderer/` | Renders the app icon, GIFs and social preview from the same code |
| `Tests/PawKitTests/` | Tests (Swift Testing) |

## Add an animal

Every animal is drawn the way an illustrator would: a side-view outline of the torso and of the head, traced from reference photos, plus real bone lengths. The rig attaches the neck, legs, ears and tail, plants the feet on the ground and animates everything.

1. **Add an entry** to `Sources/PawKit/Species.swift`. Start by copying the animal closest to yours (the fox is a good template) and give it its own `Look`:

   ```swift
   static let otter = Species(id: "otter", name: "Otter", emoji: "🦦", blurb: "Built for splashing.") {
       $0.look = Look(
           length: 6.8,                                   // hip joint to shoulder joint
           front: .front([1.3, 1.2, 0.5], upper: 0.6, elbow: 0.55, wrist: 0.4, pastern: 0.36,
                         foot: .paw(length: 0.55, height: 0.32)),
           hind: .hind([1.6, 1.4, 0.9], thigh: 1.2, stifle: 0.7, hock: 0.42, cannon: 0.36,
                       foot: .paw(length: 0.7, height: 0.34)),
           torso: Look.pts([...]),                         // counter-clockwise from the root of the tail
           throatAt: 12, withersAt: 13,
           neckLength: 1.8, neckAngle: 0.45, crest: 0.2, throat: 0.15,
           head: Look.pts([...]),                          // throatlatch → jaw → nose → skull → poll
           eye: CGPoint(x: 1.1, y: 0.35), ear: .init(...),
           tail: .init(length: 5, widths: [0.7, 0.6, 0.45, 0.3], droop: 0.2, curl: 0.1))
   }
   ```

2. **Add it to `Species.all`** (this sets its place in the picker).

3. **Look at it** big, standing, napping and through the stride:

   ```bash
   swift run -c release pawformance-assets strip /tmp otter && open /tmp/otter.png
   ```

   Tweak the outline until it looks right. Useful knobs:
   - `torso`: the body outline, with the hip joint at (0, 0) and the shoulder joint at (`length`, 0). Keep the thigh out of it: the hind leg draws the haunch, hanging from the point of the buttock and the flank, and the front leg hangs from the brisket.
   - `head`: the visible head outline; the neck's crest and throat lines join its first and last points.
   - `front` / `hind`: the three leg bones (upper arm, forearm, pastern / thigh, shin, metatarsus) and their widths at each joint. The hind leg is scaled so the animal stands level.
   - `gait`: `.gallop`, `.hop` or `.trot` for four legs (`.waddle`, `.stride` and `.flight` are the penguin, dinosaur and bird rigs)
   - `spineFlex`, `pitchAmp`, `suspension`, `arch`: how much the body stretches, rocks, rises and arches each stride
   - `ear`: base and tip points on the head, and where the far ear sits; `tail`: length, widths, carriage and curl; `mane` for horses
   - `tricks`: two or three quirky moves, e.g. `[.pounce, .leap, .spin]` (the first is the signature move)
   - `napStyle`: `.loaf`, `.tailWrap`, `.curl`, `.sploot`, `.chinDown`, `.standing` or `.ball`
   - `turboAt`, `paceBoost`, `pantsWhenFast`, `wheelRadius`: running quirks
   - `quirk`: one line describing all of the above, for reviewers (the app keeps quirks a surprise)

   Then check it at menu bar size with `swift run -c release pawformance-assets small /tmp && open /tmp/small.png`, and every move of every animal with `swift run -c release pawformance-assets tricks /tmp && open /tmp/tricks.png`.

4. **Run the tests.** `./scripts/test.sh` checks that every frame of every animal stays inside the menu bar canvas, touches the ground, and that elbows and hocks bend the right way.

5. **Regenerate the docs assets** with `./scripts/render-assets.sh`, then open a pull request with your strip sheet. 🎉

Need a new gait (a kangaroo hop, a snake slither) or a new body plan? That's a slightly bigger change in `Locomotion.swift` (where the feet go during a stride) and `Quadruped.swift` (how a pose becomes a silhouette). Open an issue first so we can sketch it together.

Keep the drawing simple: every animal is one solid silhouette, and at 18 points tall fine detail (fur tufts, spots, face lines) only reads as noise. Get the proportions right instead: body length against height, chest depth, leg length and head size are what make an animal read as itself.

## Translations

Pawformance speaks English, German, French, Spanish, Italian, Brazilian Portuguese, Dutch, Polish,
Czech, Slovak, Turkish, Russian, Ukrainian, Japanese, Korean and Chinese (Simplified and
Traditional). Every string lives in one String Catalog, `Resources/Localizable.xcstrings`.

- **Fix or improve a translation:** open the catalog in Xcode (or any text editor: it's JSON), change
  the text and open a pull request. Keep placeholders like `%@` and `%lld` as they are.
- **Add a language:** in Xcode, open the catalog and click **+** to add the language, then fill in
  every string. Plurals (`%lld cores`) can vary by number: use **Vary by Plural**.
- **Changed some UI text in the code?** Run `./scripts/update-strings.sh` (needs Xcode) to add the
  new strings to the catalog for translators. User-facing text goes through `String(localized:)`,
  or is a `LocalizedStringKey` literal in SwiftUI.

The build compiles the catalog into the app with `scripts/compile-strings.py`, so building still
needs only the Command Line Tools. To see the app in another language, run it with
`-AppleLanguages '(de)'`, for example
`dist/Pawformance.app/Contents/MacOS/Pawformance -AppleLanguages '(de)'`.

## Guidelines

- **Keep it light.** Pawformance must stay at about 1% CPU. Don't add per-frame drawing, layout or allocations on the hot path in `StatusItemController.tick()`.
- **Original art only.** Animals are drawn procedurally. Please don't contribute sprites copied from other apps or games.
- **No tracking, no network calls** (apart from Sparkle's update check).
- **Localize new text** with `String(localized:)` and run `./scripts/update-strings.sh` (see Translations).
- Match the existing style (Swift API Design Guidelines, 4-space indent) and keep pull requests focused.
- Use clear commit messages, for example `Add otter runner` or `Fix nap pose clipping for hamster`.

## Reporting bugs

Please use the [bug report form](https://github.com/dudo50/pawformance/issues/new?template=bug_report.yml) and include your macOS version and Mac model. For security issues, see [SECURITY.md](SECURITY.md).

By contributing you agree that your contributions are licensed under the [MIT License](LICENSE) and that you'll follow our [Code of Conduct](CODE_OF_CONDUCT.md).
