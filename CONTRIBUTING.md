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

## Add an animal in 5 minutes

1. **Add an entry** to `Sources/PawKit/Species.swift`. Start by copying the animal closest to yours:

   ```swift
   static let wolf = Species(id: "wolf", name: "Wolf", emoji: "🐺", blurb: "Runs with the pack.") {
       $0.bodyLength = 10; $0.hipRadius = 2.3; $0.chestRadius = 2.8
       $0.frontUpper = 3.3; $0.frontLower = 3.1; $0.hindUpper = 3.5; $0.hindLower = 3.1
       $0.headRadius = 2.2; $0.snoutLength = 2.4; $0.snoutRadius = 0.85
       $0.ears = .pointed(size: 2.4, width: 0.8, tilt: 0.2)
       $0.tail = .bushy(length: 7, width: 1.0, lift: 0.1)
   }
   ```

2. **Add it to `Species.all`** (this sets its place in the picker).

3. **Look at it** frame by frame:

   ```bash
   swift run pawformance-assets contact /tmp && open /tmp/contact.png
   ```

   Tweak the numbers until it looks right. Useful knobs:
   - `gait`: `.gallop`, `.hop` or `.trot`
   - `spineFlex`, `pitchAmp`, `suspension`: how bouncy the stride is
   - `frontSwing` / `hindSwing`: how far the legs reach
   - `ears`: `.pointed`, `.floppy`, `.long`, `.round` or `.none`
   - `tail`: `.whip`, `.wag`, `.bushy`, `.pom`, `.flowing` or `.none`
   - `napsStanding`: for animals that sleep on their feet
   - `bellyTuck`, `backLine`, `archAmount`: body shape (greyhound tuck, round back, arching stride)
   - `cheeks`, `jaw`: head shape (cats and hamsters have cheeks, dogs and horses have jaws)
   - `hindPaw`: big feet (bunnies), and `spots` for a spotted coat
   - `tricks`: two or three quirky moves, e.g. `[.pounce, .leap, .spin]` (the first is the signature move)
   - `napStyle`: `.loaf`, `.tailWrap`, `.curl`, `.sploot`, `.chinDown`, `.standing` or `.ball`
   - `turboAt`, `paceBoost`, `pantsWhenFast`, `wheelRadius`: running quirks
   - `quirk`: one friendly line describing all of the above (shown in the app)

   See every move of every animal with `swift run pawformance-assets tricks /tmp && open /tmp/tricks.png`.

4. **Run the tests.** `./scripts/test.sh` checks that every frame of every animal stays inside the menu bar canvas and touches the ground.

5. **Regenerate the docs assets** with `./scripts/render-assets.sh`, then open a pull request with a screenshot of your contact sheet. 🎉

Need a new gait (a penguin waddle, a bird flapping) or a new ear or tail style? That's a slightly bigger change in `RunnerRenderer.swift`. Open an issue first so we can sketch it together.

## Guidelines

- **Keep it light.** Pawformance must stay at about 1% CPU. Don't add per-frame drawing, layout or allocations on the hot path in `StatusItemController.tick()`.
- **Original art only.** Animals are drawn procedurally. Please don't contribute sprites copied from other apps or games.
- **No tracking, no network calls.**
- Match the existing style (Swift API Design Guidelines, 4-space indent) and keep pull requests focused.
- Use clear commit messages, for example `Add wolf runner` or `Fix nap pose clipping for hamster`.

## Reporting bugs

Please use the [bug report form](https://github.com/dudo50/pawformance/issues/new?template=bug_report.yml) and include your macOS version and Mac model. For security issues, see [SECURITY.md](SECURITY.md).

By contributing you agree that your contributions are licensed under the [MIT License](LICENSE) and that you'll follow our [Code of Conduct](CODE_OF_CONDUCT.md).
