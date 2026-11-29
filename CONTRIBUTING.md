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
   static let otter = Species(id: "otter", name: "Otter", emoji: "🦦", blurb: "Built for splashing.") {
       $0.bodyLength = 10; $0.hipRadius = 2.2; $0.chestRadius = 2.3
       $0.frontUpper = 2.2; $0.frontLower = 1.6; $0.frontFoot = 0.6; $0.hindUpper = 2.2; $0.hindLower = 1.6; $0.hindFoot = 1.1
       $0.headRadius = 1.9; $0.snoutLength = 0.8; $0.snoutRadius = 0.8
       $0.ears = .round(radius: 0.5)
       $0.tail = .wag(length: 6, width: 0.9, angle: .pi + 0.1)
   }
   ```

2. **Add it to `Species.all`** (this sets its place in the picker).

3. **Look at it** frame by frame:

   ```bash
   swift run pawformance-assets contact /tmp && open /tmp/contact.png
   ```

   Tweak the numbers until it looks right. Useful knobs:
   - `gait`: `.gallop`, `.hop` or `.trot` for four legs (`.waddle`, `.stride` and `.flight` are the penguin, dinosaur and bird rigs)
   - `frontUpper`, `frontLower`, `frontFoot` / `hindUpper`, `hindLower`, `hindFoot`: the three leg bones (upper arm, forearm, pastern / thigh, shin, metatarsus). The hind leg is scaled so the animal stands level.
   - `spineFlex`, `pitchAmp`, `suspension`: how bouncy the stride is
   - `ears`: `.pointed`, `.floppy`, `.long`, `.round` or `.none`
   - `tail`: `.whip`, `.wag`, `.bushy`, `.pom`, `.flowing`, `.saber` or `.none`
   - `bellyTuck`, `backLine`, `archAmount`: body shape (greyhound tuck, round back, arching stride)
   - `cheeks`, `jaw`: head shape (cats and hamsters have cheeks, dogs and horses have jaws)
   - `hindPaw`: big feet (bunnies)
   - `tricks`: two or three quirky moves, e.g. `[.pounce, .leap, .spin]` (the first is the signature move)
   - `napStyle`: `.loaf`, `.tailWrap`, `.curl`, `.sploot`, `.chinDown`, `.standing` or `.ball`
   - `turboAt`, `paceBoost`, `pantsWhenFast`, `wheelRadius`: running quirks
   - `quirk`: one line describing all of the above, for reviewers (the app keeps quirks a surprise)

   Check the stride with `swift run pawformance-assets gait /tmp otter && open /tmp/gait.png` (standing pose plus six moments of the run), and every move of every animal with `swift run pawformance-assets tricks /tmp && open /tmp/tricks.png`.

4. **Run the tests.** `./scripts/test.sh` checks that every frame of every animal stays inside the menu bar canvas and touches the ground.

5. **Regenerate the docs assets** with `./scripts/render-assets.sh`, then open a pull request with a screenshot of your contact sheet. 🎉

Need a new gait (a kangaroo hop, a snake slither) or a new ear or tail style? That's a slightly bigger change in `Locomotion.swift` (where the feet go during a stride) and `RunnerRenderer.swift`. Open an issue first so we can sketch it together.

Keep the drawing simple: every animal is one solid silhouette, and at 18 points tall fine detail (fur tufts, spots, face lines) only reads as noise.

## Guidelines

- **Keep it light.** Pawformance must stay at about 1% CPU. Don't add per-frame drawing, layout or allocations on the hot path in `StatusItemController.tick()`.
- **Original art only.** Animals are drawn procedurally. Please don't contribute sprites copied from other apps or games.
- **No tracking, no network calls.**
- Match the existing style (Swift API Design Guidelines, 4-space indent) and keep pull requests focused.
- Use clear commit messages, for example `Add otter runner` or `Fix nap pose clipping for hamster`.

## Reporting bugs

Please use the [bug report form](https://github.com/dudo50/pawformance/issues/new?template=bug_report.yml) and include your macOS version and Mac model. For security issues, see [SECURITY.md](SECURITY.md).

By contributing you agree that your contributions are licensed under the [MIT License](LICENSE) and that you'll follow our [Code of Conduct](CODE_OF_CONDUCT.md).
