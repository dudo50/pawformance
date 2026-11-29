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
        runner.image = RunnerSprite.image(sprite.run[3], height: 54, color: .paw, template: false)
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
            if let stats = shots[.stats] {
                write(menuBarShot(popover: stats, sprite: sprite, dark: name == "dark"),
                      to: dir.appendingPathComponent("screenshot-menubar-\(name).png"))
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

    /// The popover hanging from a menu bar over a wallpaper, like a real screenshot (2× pixels).
    private static func menuBarShot(popover: CGImage, sprite: RunnerSprite, dark: Bool) -> CGImage? {
        let s: CGFloat = 2
        let popW = CGFloat(popover.width), popH = CGFloat(popover.height)
        let W = max(popW + 520, 1400), barH = 24 * s, arrowH = 11 * s
        let H = barH + 8 * s + arrowH + popH + 36 * s
        guard let ctx = context(Int(W), Int(H)) else { return nil }
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        func rgb(_ v: UInt32, _ a: CGFloat = 1) -> CGColor {
            CGColor(srgbRed: CGFloat(v >> 16 & 0xff) / 255, green: CGFloat(v >> 8 & 0xff) / 255, blue: CGFloat(v & 0xff) / 255, alpha: a)
        }

        // Wallpaper
        let wall = dark ? [rgb(0x1B1530), rgb(0x3B1F4A), rgb(0x9A3D4E)] : [rgb(0xF6E7FF), rgb(0xFFE3D6), rgb(0xFFC9B5)]
        let gradient = CGGradient(colorsSpace: space, colors: wall as CFArray, locations: [0, 0.6, 1])!
        ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: H), end: CGPoint(x: W, y: 0), options: [])

        // Menu bar
        let ink = dark ? NSColor.white : NSColor.black.withAlphaComponent(0.85)
        ctx.setFillColor(dark ? rgb(0x000000, 0.35) : rgb(0xFFFFFF, 0.55))
        ctx.fill(CGRect(x: 0, y: H - barH, width: W, height: barH))
        let midY = H - barH / 2
        let font = NSFont.systemFont(ofSize: 13 * s, weight: .medium)
        let mono = NSFont.monospacedDigitSystemFont(ofSize: 12 * s, weight: .regular)
        func text(_ str: String, _ f: NSFont, rightEdge: CGFloat) -> CGFloat {
            let a = NSAttributedString(string: str, attributes: [.font: f, .foregroundColor: ink])
            let w = a.size().width
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
            a.draw(at: CGPoint(x: rightEdge - w, y: midY - a.size().height / 2))
            NSGraphicsContext.restoreGraphicsState()
            return w
        }
        var x = W - 18 * s
        x -= text("Sun 9:41", font, rightEdge: x) + 16 * s
        // battery glyph
        let batt = CGRect(x: x - 25 * s, y: midY - 5.5 * s, width: 22 * s, height: 11 * s)
        ctx.addPath(CGPath(roundedRect: batt, cornerWidth: 3 * s, cornerHeight: 3 * s, transform: nil))
        ctx.setStrokeColor(ink.withAlphaComponent(0.6).cgColor); ctx.setLineWidth(1.1 * s); ctx.strokePath()
        ctx.setFillColor(ink.cgColor)
        ctx.fill(batt.insetBy(dx: 2 * s, dy: 2 * s).divided(atDistance: 14 * s, from: .minXEdge).slice)
        x = batt.minX - 16 * s

        // Our status item, highlighted because its popover is open.
        let label = NSAttributedString(string: "37%", attributes: [.font: mono])
        let itemW = 31 * s + 4 * s + label.size().width + 14 * s
        let item = CGRect(x: x - itemW, y: H - barH + 2 * s, width: itemW, height: barH - 4 * s)
        ctx.addPath(CGPath(roundedRect: item, cornerWidth: 5 * s, cornerHeight: 5 * s, transform: nil))
        ctx.setFillColor(dark ? rgb(0xFFFFFF, 0.2) : rgb(0x000000, 0.1)); ctx.fillPath()
        let runnerRect = CGRect(x: item.minX + 7 * s, y: midY - 9 * s, width: 31 * s, height: 18 * s)
        RunnerSprite.draw(sprite.run[4], in: ctx, rect: runnerRect, color: ink.cgColor)
        _ = text("37%", mono, rightEdge: item.maxX - 7 * s)
        // a few other menu extras
        for k in 0..<3 {
            let r = CGRect(x: item.minX - CGFloat(k + 1) * 34 * s, y: midY - 7 * s, width: 15 * s, height: 14 * s)
            ctx.addPath(CGPath(roundedRect: r, cornerWidth: 3 * s, cornerHeight: 3 * s, transform: nil))
            ctx.setFillColor(ink.withAlphaComponent(0.35).cgColor); ctx.fillPath()
        }

        // Popover under the item, arrow pointing at the runner.
        let anchorX = runnerRect.midX
        let popX = min(max(anchorX - popW / 2, 24 * s), W - popW - 24 * s)
        let popTop = H - barH - 6 * s - arrowH
        let popRect = CGRect(x: popX, y: popTop - popH, width: popW, height: popH)
        // sample the popover's own background for the arrow
        var px = [UInt8](repeating: 0, count: 4)
        if let one = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
                               bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
           let crop = popover.cropping(to: CGRect(x: popover.width / 2, y: 6, width: 1, height: 1)) {
            one.draw(crop, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        let arrowColor = CGColor(srgbRed: CGFloat(px[0]) / 255, green: CGFloat(px[1]) / 255, blue: CGFloat(px[2]) / 255, alpha: 1)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -14 * s), blur: 34 * s, color: rgb(0x000000, dark ? 0.55 : 0.28))
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.draw(popover, in: popRect)
        let tip = CGPoint(x: anchorX, y: popTop + arrowH)
        ctx.move(to: CGPoint(x: anchorX - 13 * s, y: popTop - 1))
        ctx.addLine(to: tip)
        ctx.addLine(to: CGPoint(x: anchorX + 13 * s, y: popTop - 1))
        ctx.closePath()
        ctx.setFillColor(arrowColor); ctx.fillPath()
        ctx.endTransparencyLayer()
        ctx.restoreGState()

        // Crop to the interesting part: the right side of the bar and the popover.
        let left = max(0, min(popRect.minX, item.minX - 4 * 34 * s) - 60 * s)
        return ctx.makeImage()?.cropping(to: CGRect(x: left, y: 0, width: W - left, height: H))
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
        s.thermals = ThermalReading(cpu: 52, cpuMax: 61, gpu: 44, ssd: 38, battery: 31, fans: [1850], fanMax: [7200])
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
        setDemo(snapshot: s, history: h, thermalHistory: thermal)
    }
}
