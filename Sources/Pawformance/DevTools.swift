import AppKit
import PawKit
import SwiftUI

/// Hidden command-line helpers for development and docs:
///
///   Pawformance --render-screenshots <dir>   popover screenshots (light + dark) for the README
///   Pawformance --diagnose                   prints status item geometry, then quits
enum DevTools {
    static var diagnose: Bool { CommandLine.arguments.contains("--diagnose") }

    /// Returns true when a dev command ran and the app should exit.
    static func run() -> Bool {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--render-screenshots") {
            let dir = URL(fileURLWithPath: i + 1 < args.count ? args[i + 1] : ".")
            renderScreenshots(to: dir)
            return true
        }
        return false
    }

    static func report(button: NSStatusBarButton, runner: NSView) {
        let rect = button.cell?.imageRect(forBounds: button.bounds) ?? .zero
        let hasContents = runner.layer?.contents != nil
        print("""
        status button bounds: \(button.bounds)
        image rect:           \(rect)
        runner frame:         \(runner.frame)
        runner has frame img: \(hasContents)
        title:                '\(button.title)'
        appearance:           \(button.effectiveAppearance.name.rawValue)
        window:               \(button.window.map { "\($0.frame)" } ?? "none")
        """)
        fflush(stdout)
    }

    /// A borderless window that can become key, so controls render in their active colours.
    private final class KeyableWindow: NSWindow {
        override var canBecomeKey: Bool { true }
        override var canBecomeMain: Bool { true }
    }

    private static func renderScreenshots(to dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        // Briefly become the active app so switches and segmented controls show their accent colour.
        NSApp.setActivationPolicy(.accessory)
        NSApp.finishLaunching()
        NSApp.activate(ignoringOtherApps: true)

        let settings = AppSettings.shared
        let monitor = SystemMonitor()
        monitor.injectDemoData()
        let runner = RunnerState()
        let sprite = RunnerSprite(species: settings.species)
        runner.image = RunnerSprite.image(sprite.run(at: 0.25), height: 54, color: .paw, template: false)
        runner.strideRate = 2.1

        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            var shots: [PopoverView.Tab: CGImage] = [:]
            for tab in PopoverView.Tab.allCases {
                let view = PopoverView(settings: settings, monitor: monitor, runner: runner,
                                       onQuit: {}, onActivityMonitor: {}, initialTab: tab)
                let host = NSHostingView(rootView: view)
                host.appearance = NSAppearance(named: appearance)
                let size = host.fittingSize
                let window = KeyableWindow(contentRect: NSRect(x: -4000, y: -4000, width: size.width, height: size.height),
                                           styleMask: .borderless, backing: .buffered, defer: false)
                window.appearance = NSAppearance(named: appearance)
                let card = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
                card.material = .popover
                card.state = .active
                card.wantsLayer = true
                card.layer?.cornerRadius = 14
                card.layer?.masksToBounds = true
                host.frame = card.bounds
                card.addSubview(host)
                window.contentView = card
                window.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: true)
                RunLoop.main.run(until: Date().addingTimeInterval(0.5))
                host.layoutSubtreeIfNeeded()
                if let rep = card.bitmapImageRepForCachingDisplay(in: card.bounds) {
                    card.cacheDisplay(in: card.bounds, to: rep)
                    shots[tab] = rep.cgImage
                }
                window.orderOut(nil)
            }
            let ordered = PopoverView.Tab.allCases.compactMap { shots[$0] }
            write(sideBySide(ordered, gap: 32), to: dir.appendingPathComponent("screenshot-\(name).png"))
            if CommandLine.arguments.contains("--each") {
                // One image per tab, for composing App Store screenshots.
                for (tab, image) in shots { write(image, to: dir.appendingPathComponent("popover-\(name)-\(tab.rawValue.lowercased()).png")) }
            }
        }
    }

    private static func write(_ image: CGImage?, to url: URL) {
        guard let image else { return }
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: url)
        print("wrote \(url.lastPathComponent) \(image.width)×\(image.height)")
    }

    private static func context(_ w: Int, _ h: Int) -> CGContext? {
        CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    private static func sideBySide(_ shots: [CGImage], gap: Int) -> CGImage? {
        let w = shots.reduce(0) { $0 + $1.width } + gap * max(0, shots.count - 1)
        let h = shots.map(\.height).max() ?? 0
        guard let ctx = context(w, h) else { return nil }
        var x = 0
        for img in shots {
            ctx.draw(img, in: CGRect(x: x, y: h - img.height, width: img.width, height: img.height))
            x += img.width + gap
        }
        return ctx.makeImage()
    }

}

extension SystemMonitor {
    /// Plausible numbers for screenshots.
    func injectDemoData() {
        var s = SystemSnapshot()
        s.cpu = 0.37
        s.perCore = Array([0.62, 0.48, 0.55, 0.31, 0.12, 0.08, 0.21, 0.05, 0.44, 0.18].prefix(ProcessInfo.processInfo.activeProcessorCount))
        s.gpu = 0.22
        s.memoryUsed = 11_700_000_000
        s.memoryTotal = 17_179_869_184
        s.netDown = 2_400_000
        s.netUp = 180_000
        s.storageUsed = 612_400_000_000
        s.storageTotal = 994_660_000_000
        s.diskRead = 38_000_000
        s.diskWrite = 6_200_000
        s.battery = BatteryStatus(charge: 0.82, isCharging: false, onPower: false, fullyCharged: false,
                                  minutesRemaining: 252, cycleCount: 212, designCycles: 1000,
                                  designCapacity: 5103, fullChargeCapacity: 4700, temperature: 31,
                                  watts: -6.2, health: 0.91, healthIsEstimate: false, condition: "Normal")
        #if APPSTORE
        // The App Store build reads thermal pressure only, and estimates battery health.
        s.battery?.healthIsEstimate = true
        #else
        s.thermals = ThermalReading(cpu: 52, cpuMax: 61, gpu: 44, ssd: 38, battery: 31, fans: [1850], fanMax: [7200])
        #endif
        var h: [Metric: [Double]] = [:]
        for (k, m) in Metric.allCases.enumerated() {
            h[m] = (0..<Self.historyLength).map { i in
                let x = Double(i) / 9 + Double(k)
                return max(0.02, min(0.98, 0.35 + 0.22 * sin(x) + 0.12 * sin(x * 2.7 + 1) + Double(k) * 0.04))
            }
        }
        let thermal: [Double] = (0..<Self.historyLength).map { (i: Int) -> Double in
            let x = Double(i)
            let slow: Double = 0.12 * sin(x / 7)
            let fast: Double = 0.05 * sin(x / 2.3)
            return 0.3 + slow + fast
        }
        #if APPSTORE
        setDemo(snapshot: s, history: h) // no temperatures, so no temperature history
        #else
        setDemo(snapshot: s, history: h, thermalHistory: thermal)
        #endif
    }
}
