<p align="center">
  <img src="https://dudo50.github.io/pawformance/assets/icon-512.png?v=e407cf24" width="128" height="128" alt="Pawformance app icon: a cat sprinting over a CPU meter">
</p>

<h1 align="center">Pawformance</h1>

<p align="center">
  <b>A menu bar pet that runs as fast as your Mac works.</b><br>
  Cats, dogs, wolves, penguins, a T. rex and more race across your macOS menu bar at the speed of your CPU, GPU, memory, network or disk.<br>
  <b>Completely free and open source.</b> No ads, no in-app purchases, no subscriptions, no accounts, no tracking.
</p>

<p align="center">
  <a href="https://github.com/dudo50/pawformance/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/dudo50/pawformance?color=ff6e4a&label=release"></a>
  <a href="https://github.com/dudo50/pawformance/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/dudo50/pawformance/total?color=ff3d77"></a>
  <a href="https://github.com/dudo50/pawformance/stargazers"><img alt="GitHub stars" src="https://img.shields.io/github/stars/dudo50/pawformance?style=flat&color=ffb547"></a>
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
  <img src="https://dudo50.github.io/pawformance/assets/hero.gif?v=bfe9e682" width="860" alt="Pawformance in the macOS menu bar: a cat, dog, cheetah, horse, dinosaur, penguin and bird run faster as the load rises, next to a live load graph, then the cat naps when the Mac is idle">
</p>

Pawformance is a **macOS menu bar app that shows your CPU usage as a running animal**. The busier your Mac, the faster your pet runs. When your Mac idles, it curls up for a nap. It's lightweight, private, and written natively in Swift, with twelve original animals drawn entirely from code.

## ✨ Features

**🐾 A pet with a personality**

- **Twelve animals that really move.** Cat, dog, corgi, fox, wolf, bunny, horse, cheetah, hamster, penguin, dinosaur and bird. They gallop, hop, trot, waddle, stride and fly, each with its own build.
- **Runs on the load you pick:** CPU, GPU, memory, network or disk. Speed lines at full tilt, optional heat colors.
- **Naps when your Mac is idle**, and has a few surprises up its sleeve. Keep an eye on it.

**📊 A real system monitor** (click the pet)

- **Live stats:** sparklines, per-core CPU, GPU, memory, network up/down and uptime.
- **Battery health:** Apple's own *Maximum Capacity* and *Condition*, cycle count, temperature and power draw.
- **Thermals:** CPU, GPU and SSD temperatures, fan speed and throttling, on Apple silicon and Intel.
- **Storage:** used and free (matching Finder), plus live disk read/write.

**🪶 Light, crisp and private**

- **About 1% CPU** and under 20 MB of memory. Honors Low Power Mode and Reduce Motion, and rests while the display sleeps.
- **Vector-drawn**, sharp on any display and in light or dark menu bars.
- **Right-click** to switch animals or metrics, change direction, or launch at login.
- **In 17 languages**, from German, French and Spanish to Czech, Turkish, Japanese and Chinese. [Help translate](CONTRIBUTING.md#translations).
- **No tracking**: no analytics, no accounts. The only network request is a daily check for updates, which you can turn off.

## 🐾 Meet the pack

<p align="center">
  <img src="https://dudo50.github.io/pawformance/assets/pack.gif?v=ec0bc12b" width="860" alt="All twelve Pawformance runners at once: cat, dog, corgi, fox, wolf, bunny, horse, cheetah, hamster, penguin, dinosaur and bird">
</p>

| Runner | Gait | Personality |
| --- | --- | --- |
| 🐈 Cat | gallop | The classic. Sprints, naps, judges you. |
| 🐕 Dog | gallop | A loyal German Shepherd: ears up, tail out, all heart. |
| 🐶 Corgi | gallop | Tiny legs. Maximum effort. |
| 🦊 Fox | gallop | Quick, brown, and very fluffy. |
| 🐺 Wolf | gallop | Leader of the pack. Built for the long run. |
| 🐇 Bunny | hop | Hops harder the more you compile. |
| 🐎 Horse | gallop | Full gallop when the fans spin up. |
| 🐆 Cheetah | gallop | For when your CPU hits 100%. |
| 🐹 Hamster | trot | A wheel-certified athlete. |
| 🐧 Penguin | waddle | Waddles with purpose. |
| 🦖 Dinosaur | stride | A T. rex, tiny arms and all. |
| 🐦 Bird | flight | A swallow on the wing. Lands for a nap. |

**Want an otter, an owl or your own dog?** Every animal is about 30 lines of numbers. See [Add an animal in 5 minutes](CONTRIBUTING.md#add-an-animal-in-5-minutes).

## 📸 Screenshots

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://dudo50.github.io/pawformance/assets/screenshot-dark.png?v=8e7904d5">
  <img src="https://dudo50.github.io/pawformance/assets/screenshot-light.png?v=91c0ebd8" alt="Pawformance popover: the Stats tab with CPU, GPU, memory, network, storage, battery health and thermals; the Pack tab to choose an animal; and the Settings tab">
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
> **Signed and notarized.** Downloads from Releases and Homebrew are signed with a Developer ID and notarized by Apple, so Pawformance opens with a double-click, without a "can't verify the developer" warning. It then keeps itself up to date: it checks for a new version once a day (right-click the pet → **Check for Updates…** to check now).

Requires macOS 13 Ventura or later. Universal binary for Apple silicon and Intel.

## ⚙️ How it works

Pawformance reads the same kernel counters Activity Monitor uses (`host_processor_info`, `host_statistics64`, IOKit accelerator and block-storage statistics, and interface byte counters) once per second. Disk capacity is checked once a minute. It maps the chosen load onto a stride rate: a gentle trot at idle, a full sprint at 100%.

The animals aren't sprite sheets. Each one is drawn the way an illustrator would, from reference proportions: a side-view outline of the torso and of the head, real bone lengths, and the width of every leg at every joint. A small **procedural animation rig** brings the drawing to life:

- every leg has three bones and a foot, like the real thing: upper arm, forearm and pastern in front; thigh, shin and metatarsus behind, with elbows, hocks and wrists that fold the right way. Legs hang from the body outline (the hamstrings from the point of the buttock, the forearm from the brisket), so body and legs are one smooth shape;
- gaits are driven by where the feet go, as in game animation: each paw is planted and slides back with the ground, then lifts, folds and swings forward, and the joints are solved with inverse kinematics, so feet never slide or float. The footfalls follow high-speed studies of real animals: the rotary gallop of cats and dogs, a horse's transverse gallop, a rabbit's hop, a trot, a theropod's two-legged stride, a penguin's waddle and a swallow's wingbeat;
- the spine stretches and gathers each stride, the body rises into the air between footfalls, the head stays steady the way a running animal's does, and the tail follows through;
- each frame is one clean, solid silhouette, far legs included, and the eye is a cut-out.

That makes every runner resolution-independent and smooth (24 frames per stride), and it lets a new animal be added without drawing a single pixel. The same code renders the menu bar frames, the app icon and every GIF in this README.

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

Only versions before 1.8.1 do that: they weren't notarized yet. From 1.8.1 on, every download is signed with a Developer ID and notarized by Apple, so it opens normally. Update with `brew upgrade --cask pawformance` or grab the [latest release](https://github.com/dudo50/pawformance/releases/latest). To open an older copy anyway, use **System Settings → Privacy & Security → Open Anyway**.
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

No. Pawformance has no analytics or tracking and sends nothing about you or your Mac. Its only network request is a daily check on GitHub for a new version, which you can turn off in Settings (the App Store version doesn't make it at all: the App Store updates it). The only links it opens are the GitHub pages you click on.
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

[MIT](LICENSE). Made with 🐾 and Swift.
