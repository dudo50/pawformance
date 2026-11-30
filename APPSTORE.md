# Publishing Pawformance on the Mac App Store

The App Store build is the same app, built with the `APPSTORE` flag and run in the App Sandbox.
Two things differ from the GitHub/Homebrew build, both because Apple requires it:

- **No temperatures or fan speeds.** Those come from the SMC and the private sensor hub, which the
  sandbox blocks and App Review rejects. The Thermals card shows macOS's thermal pressure instead
  ("No throttling", "Warm", "Hot · throttling").
- **Battery health is estimated** from the battery's own capacity figures (marked "est."), because
  a sandboxed app shouldn't spawn `system_profiler`.

Everything else (CPU, GPU, memory, network, storage, disk activity, battery, every animal, nap and
trick, launch at login) works in the sandbox; this was checked with a sandboxed build.

## 1. One-time setup in your Apple Developer account

All of this is under [developer.apple.com/account](https://developer.apple.com/account) →
Certificates, Identifiers & Profiles, team `FXXAHXZ4H8`.

1. **App ID.** Identifiers → **+** → App IDs → App → description "Pawformance", *Bundle ID:
   Explicit*, and type `io.github.dudo50.pawformance` into the Bundle ID box (Continue stays
   greyed out until it's filled in). There's no platform to pick: App IDs now cover iOS, macOS
   and the rest at once. Leave every capability unticked, then **Continue** → **Register**.
2. **Two certificates**, easiest from Xcode → Settings → Accounts → your team →
   **Manage Certificates… → +**:
   - **Apple Distribution** (signs the app)
   - **Mac Installer Distribution** (signs the `.pkg`)

   They land in your login keychain. List their exact names with:

   ```bash
   security find-identity -v -p codesigning
   ```

   ```bash
   security find-identity -v -p basic | grep "Installer"
   ```
3. **Provisioning profile.** Profiles → **+** → Distribution → **Mac App Store Connect** →
   the App ID above → the Apple Distribution certificate → name it "Pawformance Mac App Store"
   → Download.
4. **App record.** In [App Store Connect](https://appstoreconnect.apple.com/apps) → **+ New App**:
   platform *macOS*, name *Pawformance* (if it's taken, try *Pawformance: Menu Bar Pet*),
   language *English (U.S.)*, bundle ID `io.github.dudo50.pawformance`, SKU `pawformance`.

## 2. Build the package

```bash
APP_IDENTITY="Apple Distribution: <your name> (FXXAHXZ4H8)" \
INSTALLER_IDENTITY="3rd Party Mac Developer Installer: <your name> (FXXAHXZ4H8)" \
PROVISIONING_PROFILE=~/Downloads/Pawformance_Mac_App_Store.provisionprofile \
./scripts/build-appstore.sh 1.8.0
```

It builds the universal `APPSTORE` flavour, embeds the profile, signs it sandboxed, checks that
no private sensor APIs are left in the binary, and writes `dist-appstore/Pawformance.pkg`.
(The installer certificate may be named "Mac Installer Distribution: …"; use whatever
`security find-identity` shows.) Each upload needs a higher build number; the script uses the
commit count, so commit before building again.

To try the App Store flavour yourself without any certificates, run
`./scripts/build-appstore.sh` with no identities: it makes an ad-hoc signed, sandboxed
`dist-appstore/Pawformance.app`.

## 3. Upload

Install [Transporter](https://apps.apple.com/app/transporter/id1450874784) (free, from Apple),
sign in with your Apple ID, drag in `dist-appstore/Pawformance.pkg` and click **Deliver**. After
a few minutes the build appears in App Store Connect under the app's **TestFlight** tab, and you
can pick it on the version page.

## 4. The listing

Paste these into the app's version page in App Store Connect.

**Subtitle** (30): `Your Mac's workload, as a pet`

**Promotional text** (170):
> A cat, dog, horse, penguin or T. rex runs across your menu bar as fast as your Mac works: faster strides under load, a nap when it's idle.

**Description:**
> Pawformance puts a little runner in your menu bar that moves as fast as your Mac works. When the processor is busy it gallops flat out with speed lines; when the Mac is idle it curls up for a nap.
>
> Pick from twelve animals, each drawn with its own run: a cat, a German Shepherd, a corgi, a fox, a wolf, a rabbit that really hops, a horse, a cheetah, a hamster in its wheel, a penguin that waddles, a T. rex and a swallow on the wing. Every one has its own way of sleeping, and its own tricks: play bows, pounces, binkies, a howl, a roar, a barrel roll and more.
>
> Click the runner for your Mac at a glance:
> • CPU, with every core
> • GPU
> • Memory
> • Network, down and up
> • Storage and disk activity
> • Battery, with health and cycle count
> • Thermal pressure
>
> Choose what sets the pace (CPU, GPU, memory, network or disk), how fast it runs, and how much energy the animation may use. It draws in the menu bar's own colours in light and dark mode, respects Low Power Mode and Reduce Motion, and uses about 1% CPU even at a full sprint.
>
> No account, no ads, no tracking: Pawformance collects no data at all. It's free and open source.

**Keywords** (100): `cpu,monitor,menu bar,cat,runner,gpu,memory,battery,network,stats,system,activity,usage,pet,load`

**Support URL:** `https://github.com/dudo50/pawformance/issues`
**Marketing URL:** `https://dudo50.github.io/pawformance/`
**Privacy Policy URL:** `https://dudo50.github.io/pawformance/privacy.html`

**Category:** Utilities. **Price:** Free. **Age rating:** answer "None" everywhere (4+).
**Copyright:** `2026 Dusan Morhac`

**App Privacy:** choose **Data Not Collected**.

**Screenshots:** the four 2880 × 1800 images in `AppStore/screenshots/` (regenerate with
`./.build-appstore/debug/Pawformance --render-screenshots <dir> --each` from an `APPSTORE`
debug build, then `swift run pawformance-assets appstore AppStore/screenshots <dir>`).

**Notes for App Review:**
> Pawformance is a menu bar app with no Dock icon or main window. After launch, look for the running cat at the right of the menu bar (next to the clock); click it to open the stats, the animal picker and the settings. The animal's speed follows CPU load, so it runs faster while the Mac is busy. No account or sign-in is needed. The app reads only whole-system activity totals through public macOS APIs, makes no network connections and collects no data.

**Export compliance** is answered already: the build declares no non-exempt encryption
(`ITSAppUsesNonExemptEncryption` is `false`).

Then **Add for Review** → **Submit**. Reviews usually take a day or two.

## Later versions

Bump the version, commit, run `./scripts/build-appstore.sh X.Y.Z` with the same variables, upload
with Transporter, fill in "What's New" and submit. Keep the App Store and GitHub versions in step
by cutting both from the same tag.
