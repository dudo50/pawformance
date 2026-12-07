# Changelog

All notable changes to Pawformance are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.9.3] - 2026-12-07

### Fixed
- 🖱️ **The hover summary no longer pops up in the middle of the screen.** 1.9.1 didn't fully fix it: macOS could still lose track of the pointer leaving the menu bar and open the summary over whatever app was under it. Pawformance now draws the summary itself, pinned just under your pet. It opens only while the pointer is really on the pet, closes the moment it leaves, and keeps its numbers live while it's open.

## [1.9.2] - 2026-12-06

### Changed
- 🧠 **Memory to two decimals.** The Memory card reads "24.48 of 32 GB" instead of rounding to "24 GB of 32 GB", and stays on one line in every language, up to 512 GB Macs.

## [1.9.1] - 2026-12-06

### Fixed
- 🖱️ **The hover summary stays with your pet.** It could pop up away from the menu bar and trail the cursor around the screen, catching up about once a second, until you clicked. It now appears only when you hover the pet, and still shows the latest numbers.
- 🔋 **Battery health reads correctly on macOS 27.** macOS 27 moved the battery's capacity figures, so wherever Pawformance estimates health itself (the Mac App Store version, and Macs that don't report Apple's own figure) it showed 100% and "0 of 0 mAh". It finds them again.

## [1.9.0] - 2026-12-01

### Added
- 🌍 **Pawformance speaks your language:** German, French, Spanish, Italian, Brazilian Portuguese, Dutch, Polish, Czech, Slovak, Turkish, Russian, Ukrainian, Japanese, Korean and Chinese (Simplified and Traditional), with proper plurals ("1 core", "8 cores"; "8 jader", "8 ядер") and Apple's own names for Activity Monitor, Low Power Mode and Reduce Motion. It follows the language set in System Settings. Translations live in one String Catalog, so fixing or adding a language is a small pull request (see CONTRIBUTING.md).
- 🔄 **Automatic updates.** Pawformance checks for a new version once a day and installs it in a click, through [Sparkle](https://sparkle-project.org). Right-click the pet → **Check for Updates…** to check now, or turn the daily check off in Settings. Each update is signed, and the app verifies that signature before installing. (The Mac App Store version is updated by the App Store.)

## [1.8.1] - 2026-11-30

### Changed
- ✅ **Opens with a double-click.** The download is now signed with a Developer ID certificate and notarized by Apple, so macOS opens it straight away: no "Apple could not verify…" warning and no trip to System Settings → Privacy & Security.
- 🐾 **The animal picker shows every animal standing** instead of caught mid-stride, so each one is easy to tell apart.

### Added
- 🔒 A [privacy policy](https://dudo50.github.io/pawformance/privacy.html). In short: Pawformance collects no data.

## [1.8.0] - 2026-11-30

### Changed
- 🎨 **Runner set 2.0: the whole pack redrawn on one articulated rig.** Every animal is posed from scratch each frame: four-segment legs, a spine that flexes, a neck that joins body and head, and tails, ears and manes with follow-through. Each animal has its own look: a slim cat with whiskers and a J-curved tail; a German Shepherd with tall ears and a dark saddle; a long, low corgi with a fluffy plume; a small, low fox with big ears, a needle snout and a huge brush; a long-legged wolf with a heavy ruff, running with its head low; a long-eared rabbit; a horse with a flowing mane and tail; a cheetah with spots and tear marks; a hamster in its own wheel; a penguin with a white belly; a T. rex whose jaws open wider the harder your Mac works; a fork-tailed swallow.
- 🏃 **Real gaits.** Cats, dogs, foxes, wolves and the cheetah gallop with a flexing spine, the horse gallops, the rabbit hops, the hamster scurries in a wheel that turns with it, the penguin waddles, the T. rex runs on planted feet and the swallow beats its wings. Higher load means longer strides as well as faster ones; turbo is a full stretch with speed lines sliding past.
- 🌗 **Depth that reads at 18 points.** The far legs and ear are drawn at 42%, markings (the dog's saddle, the cheetah's spots, the penguin's belly, the rabbit's inner ears) at 40%, and eyes are cut out, so the menu bar image tints correctly in light and dark mode.
- 😴 **New naps for everyone, breathing with eyes closed:** a cat loaf with its tail wrapped round, a dog with its chin on its paws, a corgi sploot, a fox and a wolf curled under their tails, a cheetah sphinx, a rabbit loaf with its ears laid back, a horse dozing on its feet with a hind hoof cocked, a hamster curled up in its wheel, a penguin asleep standing up, a T. rex lying down and a fluffed-up swallow.
- 🎪 **Every trick on the new drawings**, with the same timing: stretches, leaps, play bows (with a panting tongue), spins, the fox's pounce, the wolf's howl, the rabbit's binky and periscope, the horse's rear and buck, the hamster's loop around the wheel and stuffed cheeks, the penguin's toboggan and flap, the T. rex's roar and the swallow's barrel roll and swoop.
- 🐱 **New app icon:** a cat leaping at full stretch.
- 🎞️ **Smoother animation:** 24 frames per stride (was 12), 24 per breath while napping and 32 per trick, and the Balanced energy mode now runs at up to 24 fps.

## [1.7.0] - 2026-11-29

### Changed
- 🏃 **Natural movement for every four-legged animal.** Strides are now driven by where the feet go: each paw is planted on the ground and stays there while the body passes over it, then lifts, folds and swings forward to land again. Legs are solved from the feet, so paws no longer slide or float and elbows and hocks always bend the right way.
- 🐇 **The rabbit hops like a rabbit**: its long hind feet land together under its belly and launch it into a long stretch, the front paws land on straight legs with the hips held high, then the hind legs swing through for the next hop. Its ears sweep back as a clean pair.
- 🎨 **Cleaner, more professional drawing.** Each animal is one crisp, solid silhouette: no more see-through grey far legs, legs taper smoothly instead of looking lumpy, and the jagged fur, cheetah spots and scratchy face lines that turned to noise at menu bar size are gone.
- 🐎 The horse has a slim, arched neck and a refined head instead of a donkey's; the cheetah's head is flatter with its ears set back; the outline under every jaw is smooth.

## [1.6.0] - 2026-11-29

### Added
- 🐧 **Penguin** (waddles, flippers out), 🦖 **Dinosaur** (a T. rex on two legs, tiny arms and all) and 🐦 **Bird** (a swallow in flight that lands to nap). Each has quirks of its own.

### Changed
- 🦴 **Legs rebuilt from anatomy.** Every leg now has three bones and a foot (upper arm, forearm and pastern; thigh, shin and metatarsus) with real elbows, wrists, stifles and hocks.
- 🏃 **Gaits keyframed from real locomotion**: rotary and transverse gallops, a rabbit's half-bound, a trot, a two-legged stride, a waddle and a wingbeat. No more stiff swinging.
- 🐶 🐎 🐆 The corgi, horse and cheetah are redrawn with true proportions: a long, low, deep-chested corgi; a horse with a deep barrel, long arched neck, slim cannons and hooves; a cheetah with a small head, deep chest, wasp waist and long tail.
- 🎬 A new intro GIF: a crisp menu bar, the pet big on stage, and a live stats card whose graph shows the load driving its speed.
- The README drops the roadmap section.

### Fixed
- The ⓘ next to Tricks & quirks stays open while you move the pointer into it, so "Click for a trick" can actually be clicked.
- README images load from the website with content-hashed URLs, so GitHub never shows outdated GIFs after a release.

## [1.5.0] - 2026-11-29

### Added
- 🐺 **Wolf**: long legs, a deep chest, a thick ruff and a low bushy tail. It has a quirk of its own. (#5)

### Changed
- 🦊 The fox is more detailed: a slimmer, leggier build, a brush of a tail with guard hairs and a pointed tip, a fluffy chest and cheek ruff, inner ears, a slanted almond eye and a finer muzzle.
- Fur detail is drawn crisp on top of the smoothed silhouette, so it survives at menu bar size.
- The README features list is shorter and grouped.
- 🐕 The dog is now a German Shepherd: big upright ears, long wedge muzzle, sloping topline, angulated hind legs and a low saber tail.
- Quirks stay a surprise: the Pack tab, the ⓘ next to Tricks & quirks and the right-click menu no longer list what each animal does.
- The Pack tab shows the animals in a 3×3 grid with a single, slim "Add yours" button below.
- README and website: removed the comparison section; the docs stand on their own.

## [1.4.0] - 2026-11-29

### Changed
- 🎨 Every animal redrawn to look hand-illustrated:
  - Body, neck and head are one continuous outline (rump, belly, chest, throat, chin, nose, poll, crest) instead of stacked shapes.
  - A head profile for each species: a cat's round skull, a dog's stop and square muzzle, a fox's pointed muzzle and cheek ruff, a horse's long wedge-shaped head and jowl.
  - Anatomical legs: forearm and gaskin tapering to slim cannons, wrists and pointed hocks, sleeker paws, hooves for the horse.
  - Joins are smoothed into one silhouette, with leggier, more natural proportions.
  - The horse has a proper arched neck, a band of mane and a flowing tail, and the dog's ears hang naturally.
- The popover preview and Pack thumbnails are rendered once and cached.

## [1.3.0] - 2026-11-29

### Added
- 🎭 Quirks: every animal has three moves it does on its own every minute or two, picked at random: zoomies, play bow, tail chase, mouse pounce, flying leap, binky, periscope, rearing, bucking, big stretch, loop-the-loop and stuffing cheeks.
- Running quirks: dogs and corgis pant when running hard, corgis scramble faster, horses lope, the cheetah hits turbo at 60% load, and the hamster runs in a wheel.
- Each animal naps its own way: tail-wrapped loaf, chin on paws with a thumping tail, sploot, curled in its tail, ear flicks, dozing standing up, a ball in the wheel.
- Click your pet in the popover for a trick, try each move from the Pack tab, or right-click → Do a Trick. A "Tricks & quirks" switch, with an ⓘ hover explaining your animal's moves, turns the surprises off.
- Realistic menu bar screenshot, plus tricks and naps GIFs in the README.

### Changed
- Coral switches in Settings, aligned right.
- Website and docs state clearly that Pawformance is completely free and open source.

### Fixed
- High CPU (up to ~6%) on menu bars that switch between light and dark text often: frames are now rasterized lazily and cached per colour, back to ~1.6%.
- Storage capacity is checked once a minute instead of every 15 seconds.

## [1.2.0] - 2026-11-29

### Added
- 🔋 Battery health: charge, time left, Apple's own Maximum Capacity and Condition (matching System Settings), cycle count against rated cycles, temperature and power draw. Falls back to an estimate on Macs that don't report it.
- 🌡️ Thermals: CPU temperature with history and hottest sensor, GPU and SSD temperatures, fan speeds and thermal pressure. Works on every Apple silicon generation (sensor hub, with runtime-discovered SMC fallback) and on Intel Macs (SMC).
- Battery and thermals in the tooltip and right-click summary; core count and RAM in the Stats footer.

### Changed
- Bigger animal tiles in the Pack tab.
- More robust GPU utilization on older GPUs and battery capacity on Intel Macs.

## [1.1.0] - 2026-11-29

### Added
- 💾 Storage: startup disk capacity used and free (matching Finder, purgeable included), a capacity bar that turns red below 10% free, and live disk read/write activity in the Stats tab, tooltip and right-click menu.
- "Disk" speed source: the runner follows disk throughput.

### Changed
- 🐾 Redesigned every animal: smooth anatomical body outlines (rump, back, withers, deep chest, tucked belly), muscled thighs and shoulders that flow into the legs, shaped paws, jaws and cheeks, leaf-shaped ears, a flowing horse mane, cheetah spots and longer bunny feet.
- Slightly more compact stats cards to fit the new Storage card.

## [1.0.0] - 2026-11-29

### Added
- 🐾 Eight procedurally animated runners: Cat, Dog, Corgi, Fox, Bunny, Horse, Cheetah and Hamster, with gallop, hop and trot gaits.
- Speed can follow CPU, GPU, memory or network load.
- Nap mode with floating z's when the Mac is idle. Horses doze standing up.
- Speed lines at heavy load and optional heat colors.
- Popover with live sparklines, per-core CPU, GPU, memory, network, thermal state and uptime.
- Pace (Chill, Normal, Zoomies) and energy (Saver, Balanced, Smooth) settings, run direction, show or hide value, launch at login.
- Right-click quick menu.
- Low Power Mode, Reduce Motion and display-sleep awareness. About 1% CPU at full sprint.
- Universal binary (Apple silicon + Intel), macOS 13+.

[Unreleased]: https://github.com/dudo50/pawformance/compare/v1.9.3...HEAD
[1.9.3]: https://github.com/dudo50/pawformance/compare/v1.9.2...v1.9.3
[1.9.2]: https://github.com/dudo50/pawformance/compare/v1.9.1...v1.9.2
[1.9.1]: https://github.com/dudo50/pawformance/compare/v1.9.0...v1.9.1
[1.9.0]: https://github.com/dudo50/pawformance/compare/v1.8.1...v1.9.0
[1.8.1]: https://github.com/dudo50/pawformance/compare/v1.8.0...v1.8.1
[1.8.0]: https://github.com/dudo50/pawformance/compare/v1.7.0...v1.8.0
[1.7.0]: https://github.com/dudo50/pawformance/compare/v1.6.0...v1.7.0
[1.6.0]: https://github.com/dudo50/pawformance/compare/v1.5.0...v1.6.0
[1.5.0]: https://github.com/dudo50/pawformance/compare/v1.4.0...v1.5.0
[1.4.0]: https://github.com/dudo50/pawformance/compare/v1.3.0...v1.4.0
[1.3.0]: https://github.com/dudo50/pawformance/compare/v1.2.0...v1.3.0
[1.2.0]: https://github.com/dudo50/pawformance/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/dudo50/pawformance/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/dudo50/pawformance/releases/tag/v1.0.0
