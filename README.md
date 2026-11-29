<p align="center">
  <img src="docs/assets/icon-512.png" width="128" height="128" alt="Pawformance app icon: a cat sprinting over a CPU meter">
</p>

<h1 align="center">Pawformance</h1>

<p align="center">
  <b>A menu bar pet that runs as fast as your Mac works.</b><br>
  Cats, dogs, foxes, bunnies and more sprint across your macOS menu bar at the speed of your CPU, GPU, memory, network or disk.<br>
  <b>Completely free and open source.</b> No ads, no in-app purchases, no subscriptions, no accounts, no tracking.
</p>

<p align="center">
  <a href="https://github.com/dudo50/pawformance/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/dudo50/pawformance?color=ff6e4a&label=release"></a>
  <a href="https://github.com/dudo50/pawformance/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/dudo50/pawformance/total?color=ff3d77"></a>
  <a href="https://github.com/dudo50/pawformance/stargazers"><img alt="GitHub stars" src="https://img.shields.io/github/stars/dudo50/pawformance?style=flat&color=ffb547"></a>
  <img alt="100% free" src="https://img.shields.io/badge/price-100%25%20free-2ea44f">
  <img alt="Open source" src="https://img.shields.io/badge/open%20source-MIT-2ea44f">
  <img alt="macOS 13+" src="https://img.shields.io/badge/macOS-13%2B-1d1b26?logo=apple">
  <img alt="Apple silicon and Intel" src="https://img.shields.io/badge/universal-Apple%20silicon%20%2B%20Intel-1d1b26">
  <a href="https://github.com/dudo50/pawformance/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/dudo50/pawformance/actions/workflows/ci.yml/badge.svg"></a>
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/github/license/dudo50/pawformance?color=7b5cff"></a>
</p>

<p align="center">
  <a href="https://github.com/dudo50/pawformance/releases/latest/download/Pawformance.dmg"><b>⬇ Download for Mac</b></a> ·
  <a href="https://dudo50.github.io/pawformance/">Website</a> ·
  <a href="#-meet-the-pack">Meet the pack</a> ·
  <a href="CONTRIBUTING.md#add-an-animal-in-5-minutes">Add your own animal</a>
</p>

<p align="center">
  <img src="docs/assets/hero.gif" width="860" alt="Pawformance in the macOS menu bar: a cat, dog, cheetah, fox, bunny and corgi run faster as CPU load rises, then the cat naps when the Mac is idle">
</p>

Pawformance is a **completely free, open-source macOS menu bar app that shows your CPU usage as a running animal**. The busier your Mac, the faster your pet runs. When your Mac idles, it curls up for a nap. It's a lightweight, privacy-friendly **RunCat alternative** written natively in Swift, with eight original animals drawn entirely from code.

## ✨ Features

- 🐾 **Eight animals, three gaits.** Cat, Dog, Corgi, Fox, Bunny, Horse, Cheetah and Hamster. Each gallops, hops or trots with its own build.
- 🎭 **Every animal has quirks.** Every minute or two your pet does something on its own: the cat gets the zoomies, the fox dives for mice, the bunny binkies, the horse bucks, the dog chases its tail, the hamster loops its wheel. Click it for a trick any time.
- ⚡ **Speed follows what you care about:** CPU, GPU, memory, network or disk throughput.
- 💤 **Naps when idle, each its own way.** A tail-wrapped loaf, a corgi sploot, a fox curled in its tail, a horse dozing on its feet.
- 💨 **Speed lines at heavy load**, plus optional **heat colors** (green → orange → red).
- 📊 **A real system monitor in the popover:** live sparklines, per-core CPU bars, GPU utilization, memory used and total, network up/down, thermal state and uptime.
- 🔋 **Battery health:** charge, time left, Apple's own *Maximum Capacity* and *Condition* (the same numbers as System Settings), cycle count against the rated cycles, temperature and live power draw.
- 🌡️ **Thermals:** CPU temperature with history, hottest sensor, GPU and SSD temperatures, fan speed and thermal pressure (throttling). Works on Apple silicon (M1 through the latest chips) and Intel Macs.
- 💾 **Storage at a glance:** startup disk capacity used and free (matching Finder, purgeable space included), a capacity bar that turns red when you're low on space, and live disk read/write activity.
- 🪶 **Featherlight.** About **1% CPU while sprinting** and under 20 MB of memory (measured on Apple silicon). Frames are rasterized once and swapped in a Core Animation layer. Nothing is redrawn or re-laid out per frame.
- 🔋 **Energy-aware.** Choose Saver, Balanced or Smooth frame caps. Low Power Mode and Reduce Motion are respected automatically, and the animation stops completely while the display sleeps.
- 🌗 **Crisp everywhere.** Vector-drawn, so it's sharp on any display and matches light and dark menu bars.
- 🖱️ **Right-click** for a quick menu: switch animals or metrics, or ask for a trick. Run left or right, show or hide the percentage, launch at login.
- 💸 **Completely free and open source.** MIT licensed. No ads, no in-app purchases, no subscriptions, no "pro" version. Every feature is for everyone.
- 🔒 **Private by design.** No network requests, no analytics, no accounts.

## 🐾 Meet the pack

<p align="center">
  <img src="docs/assets/pack.gif" width="860" alt="All eight Pawformance runners running at once: cat, dog, corgi, fox, bunny, horse, cheetah and hamster">
</p>

| Runner | Gait | Quirky moves | Naps |
| --- | --- | --- | --- |
| 🐈 Cat | gallop | zoomies, big stretch, flying leap | tail wrapped around its paws |
| 🐕 Dog | gallop | play bow, chasing its tail, zoomies · pants when running hard | chin on paws, tail thumping |
| 🐶 Corgi | gallop | frapping zoomies, tail chase, play bow · tiny legs scramble faster | full sploot |
| 🦊 Fox | gallop | mouse pounce, flying leap, spin | curled up in its tail |
| 🐇 Bunny | hop | binky, periscope, zoomies | loaf, ear flicking |
| 🐎 Horse | gallop | rearing up, bucking, gallop burst · long loping strides | dozing standing up |
| 🐆 Cheetah | gallop | sprint burst, flying leap, stretch · turbo from 60% load | stretched out, tail tip flicking |
| 🐹 Hamster | trot | loop-the-loop, stuffing cheeks, wild spinning · runs in its wheel | curled in a ball in the wheel |

## 🎭 Every animal has quirks

Every minute or two, while it runs, your pet does something quirky on its own. Want one now? Click your pet at the top of the popover, try a move from the Pack tab, or right-click it in the menu bar → **Do a Trick!** Hover the ⓘ next to **Tricks & quirks** in Settings to see what your animal does, or switch the surprises off.

<p align="center">
  <img src="docs/assets/tricks.gif" width="860" alt="All eight animals doing their quirky moves: cat zoomies, dog play bow and tail chase, fox mouse pounce and leap, bunny binky and periscope, horse rearing and bucking, cheetah leap, hamster loop-the-loop and stuffing its cheeks">
</p>

And when your Mac goes quiet, each one naps its own way:

<p align="center">
  <img src="docs/assets/naps.gif" width="860" alt="All eight animals asleep: cat in a tail-wrapped loaf, dog chin on paws, corgi sploot, fox curled in its tail, bunny loaf, horse dozing standing up, cheetah stretched out, hamster in a ball inside its wheel">
</p>

**Want a penguin, a dino or your own dog?** Every animal is about 30 lines of numbers. See [Add an animal in 5 minutes](CONTRIBUTING.md#add-an-animal-in-5-minutes).

## 📸 Screenshots

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/screenshot-menubar-dark.png">
  <img src="docs/assets/screenshot-menubar-light.png" width="424" alt="Pawformance in the macOS menu bar with its popover open: CPU, GPU, memory, network, storage, battery health and thermals">
</picture>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/screenshot-dark.png">
  <img src="docs/assets/screenshot-light.png" alt="Pawformance popover: the Stats tab with CPU, GPU, memory, network, storage, battery health and thermals; the Pack tab to choose an animal; and the Settings tab">
</picture>

## 📦 Install

**Download:** grab [**Pawformance.dmg**](https://github.com/dudo50/pawformance/releases/latest/download/Pawformance.dmg) and drag it to Applications.

**Homebrew:**

```bash
brew tap dudo50/tap && brew trust dudo50/tap && brew install --cask pawformance
```

(Homebrew 7+ asks you to `brew trust` third-party taps once.)

**Build from source** (Xcode or just the Command Line Tools):

```bash
git clone https://github.com/dudo50/pawformance.git && cd pawformance && ./scripts/build-app.sh && open dist/Pawformance.app
```

> [!NOTE]
> **First launch:** Pawformance isn't notarized by Apple yet (that needs a paid developer account), so macOS will warn that it can't verify the developer. Open **System Settings → Privacy & Security** and click **Open Anyway**. Alternatively, run `xattr -dr com.apple.quarantine /Applications/Pawformance.app` once. The source is right here if you'd like to check what you're running.

Requires macOS 13 Ventura or later. Universal binary for Apple silicon and Intel.

## ⚙️ How it works

Pawformance reads the same kernel counters Activity Monitor uses (`host_processor_info`, `host_statistics64`, IOKit accelerator and block-storage statistics, and interface byte counters) once per second. Disk capacity is checked every 15 seconds. It maps the chosen load onto a stride rate: a gentle trot at idle, a full sprint at 100%.

The animals aren't sprite sheets. Each one is a set of proportions (body length, leg segments, ear and tail style) fed to a small **procedural animation rig**:

- legs swing on phase-offset sinusoids, and knees fold only during the swing phase;
- the spine stretches and gathers each stride, arching when the legs gather;
- the lowest paw is pinned to the ground, and a little airtime is added at full stretch;
- far-side legs are drawn semi-transparent for depth, and the eye is a cut-out.

That makes every runner resolution-independent and smooth (12 frames per stride), and it lets a new animal be added without drawing a single pixel. The same code renders the menu bar frames, the app icon and every GIF in this README.

## 🆚 Why another menu bar runner?

| | Pawformance |
| --- | --- |
| Price | Completely free, open source (MIT). No ads, no in-app purchases |
| Animals | 8 built in, add more with a pull request |
| Speed source | CPU, GPU, memory, network or disk |
| Storage | Capacity used and free, disk read/write |
| Battery | Health, condition, cycles, time left, watts |
| Thermals | CPU/GPU/SSD temperatures, fans, throttling |
| Idle behaviour | Naps (with z's) |
| Stats | Per-core CPU, GPU, memory, network, storage, battery, thermals, uptime |
| Own CPU usage | About 1% at full sprint |
| Telemetry | None |

Pawformance is an independent project inspired by the much-loved idea of menu bar runners. It isn't affiliated with RunCat or its authors, and all of its artwork is original.

## 🗺️ Roadmap

- [ ] More animals: penguin (waddle), dinosaur, bird (flight). [Help wanted!](https://github.com/dudo50/pawformance/issues?q=is%3Aissue+is%3Aopen+label%3A%22new+animal%22)
- [ ] Top processes in the Stats tab
- [ ] Multiple runners at once (for example, a cat for CPU and a dog for memory)
- [ ] Localization
- [ ] Notarized builds and auto-updates (Sparkle)

Have an idea? [Open a discussion](https://github.com/dudo50/pawformance/discussions) or [request an animal](https://github.com/dudo50/pawformance/issues/new?template=new_animal.yml).

## ❓ FAQ

<details>
<summary><b>Is Pawformance really free?</b></summary>

Yes, completely. Pawformance is free and open source under the MIT license: no ads, no in-app purchases, no subscriptions, no paid tier, no accounts and no tracking. All the code is in this repository, and you can build it yourself, fork it or contribute.
</details>

<details>
<summary><b>Does Pawformance slow down my Mac?</b></summary>

No. It samples once per second and, at full sprint, uses about 1% of one core. It never redraws faster than the stride needs, it caps itself in Low Power Mode, and it stops completely while the display sleeps.
</details>

<details>
<summary><b>How is CPU usage calculated?</b></summary>

From per-core tick counters (`user + system + nice` over the total) since the previous sample: the same source as Activity Monitor's CPU graph. Memory "used" is app + wired + compressed memory, also matching Activity Monitor.
</details>

<details>
<summary><b>Why does macOS say it can't verify the developer?</b></summary>

Builds are ad-hoc signed, not notarized. See the note under Install. The release workflow already supports Developer ID signing and notarization once a certificate is added.
</details>

<details>
<summary><b>Which Macs show temperatures and fans?</b></summary>

All of them, as far as the hardware allows. On Apple silicon, Pawformance reads the on-chip sensor hub: per-core sensors on M1/M2, and die sensors on newer chips. Every Mac also gets the SMC, whose sensors are discovered at runtime rather than hard-coded per model, so new Macs work without an update. Intel Macs use the SMC's CPU, GPU, SSD and battery sensors. Fans come from the SMC, and fanless Macs like the MacBook Air simply show no fan. Virtual machines expose no sensors, so the card shows only thermal pressure there.
</details>

<details>
<summary><b>Where does battery health come from?</b></summary>

Live charge, cycles, temperature and power come from the battery controller. *Maximum Capacity* and *Condition* come from macOS itself, so they match System Settings → Battery exactly. That figure is fetched in the background at launch and every few hours. On older Macs that don't report it, Pawformance estimates it from full-charge vs design capacity and marks it "est.". Desktop Macs simply don't show the card.
</details>

<details>
<summary><b>How is storage measured?</b></summary>

Capacity comes from the startup volume ("Macintosh HD"). Free space includes purgeable space, the same "Available" figure Finder and System Settings show, and disk sizes use decimal units like Finder. Disk activity is the read + write throughput of all block storage devices, from the counters `iostat` uses.
</details>

<details>
<summary><b>Does it collect any data?</b></summary>

No. Pawformance makes no network requests at all. The only links it opens are the GitHub pages you click on.
</details>

<details>
<summary><b>Can I hide the percentage or make the pet run left?</b></summary>

Yes. Both are in the Settings tab and the right-click menu.
</details>

<details>
<summary><b>Is there a Windows or Linux version?</b></summary>

Not yet. Pawformance is a native macOS app. The animal rig in `PawKit` is plain Core Graphics and could be ported, so contributions are welcome.
</details>

## 🤝 Contributing

Pull requests are very welcome, especially **new animals**. Start with [CONTRIBUTING.md](CONTRIBUTING.md). Issues labelled [`good first issue`](https://github.com/dudo50/pawformance/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22) are a great place to begin.

```bash
swift build && ./scripts/test.sh          # build + tests
swift run pawformance-assets contact .    # contact sheet of every animal, every frame
./scripts/render-assets.sh                # regenerate icon, GIFs and screenshots
```

If Pawformance made you smile, **[give it a ⭐](https://github.com/dudo50/pawformance/stargazers)**. It really helps other Mac users find it.

<a href="https://star-history.com/#dudo50/pawformance&Date">
  <img src="https://api.star-history.com/svg?repos=dudo50/pawformance&type=Date" alt="Star history chart for Pawformance" width="600">
</a>

## 📄 License

Completely free and open source under the [MIT license](LICENSE). Made with 🐾 and Swift.
