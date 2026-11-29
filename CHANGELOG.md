# Changelog

All notable changes to Pawformance are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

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

[Unreleased]: https://github.com/dudo50/pawformance/compare/v1.2.0...HEAD
[1.2.0]: https://github.com/dudo50/pawformance/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/dudo50/pawformance/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/dudo50/pawformance/releases/tag/v1.0.0
