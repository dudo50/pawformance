import AppKit
import Foundation
import PawKit

// Usage: swift run pawformance-assets <command> [output dir]
//   contact  – frame-by-frame sheet of every animal (for tuning)
//   strip    – one big sheet per animal: standing, napping and ten moments of the stride
//   standing – every animal standing still (the animal picker's pose)
//   icon     – the app icon at 1024 px and at Dock/Finder/menu sizes, side by side
//   appstore – Mac App Store screenshots (2880×1800) from popover renders (see APPSTORE.md)
//   all      – icon, README GIFs, social preview and favicon into docs/assets + Resources

let args = CommandLine.arguments.dropFirst()
let command = args.first ?? "all"
let root = URL(fileURLWithPath: args.dropFirst().first ?? FileManager.default.currentDirectoryPath)

switch command {
case "contact":
    Assets.contactSheet(to: root.appendingPathComponent("contact.png"))
case "zoom":
    Assets.contactSheet(to: root.appendingPathComponent("zoom.png"), zoom: true)
case "strip":
    Assets.stripSheet(to: root, only: CommandLine.arguments.count > 3 ? Array(CommandLine.arguments.dropFirst(3)) : nil)
case "gait":
    Assets.gaitSheet(to: root.appendingPathComponent("gait.png"), only: CommandLine.arguments.count > 3 ? Array(CommandLine.arguments.dropFirst(3)) : nil)
case "hero":
    Assets.heroPreview = root.appendingPathComponent("hero-frames.png")
    Assets.hero(to: root.appendingPathComponent("hero.gif"))
case "large":
    let only = CommandLine.arguments.count > 3 ? Array(CommandLine.arguments.dropFirst(3)) : nil
    Assets.largeSheet(to: root.appendingPathComponent("large.png"), only: only)
case "tricks":
    Assets.trickSheet(to: root.appendingPathComponent("tricks.png"))
case "quirks":
    Assets.quirkSheet(to: root.appendingPathComponent("quirks.png"))
case "small":
    Assets.smallSheet(to: root.appendingPathComponent("small.png"))
case "icon":
    Assets.iconPreview(to: root.appendingPathComponent("icon-preview.png"))
case "standing":
    Assets.standingSheet(to: root.appendingPathComponent("standing.png"))
case "appstore":
    // swift run pawformance-assets appstore <out dir> <dir with popover-*.png>
    let popovers = URL(fileURLWithPath: CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : root.path)
    Assets.appStoreScreenshots(popovers: popovers, to: root)
case "all":
    Assets.renderAll(repo: root)
default:
    print("unknown command \(command)")
    exit(1)
}
