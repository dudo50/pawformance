import AppKit
import Foundation
import PawKit

enum Assets {
    static let ink = CGColor.hex(0x1D1B26)
    static let coral = CGColor.hex(0xFF6E4A)
    static let pink = CGColor.hex(0xFF3D77)
    static let gold = CGColor.hex(0xFFB547)
    static let night = CGColor.hex(0x15131D)
    static let card = CGColor.hex(0x1F1C29)

    // MARK: - Tuning sheet

    /// Every animal, every frame, big. Used to tune proportions by eye.
    static func contactSheet(to url: URL, zoom: Bool = false) {
        let cell = zoom ? CGSize(width: 250, height: 145) : CGSize(width: 124, height: 72)
        let cols = zoom ? 5 : RunnerSprite.runFrameCount + 3
        let rows = Species.all.count
        let bmp = Bitmap(Int(cell.width) * cols + 90, Int(cell.height) * rows)
        bmp.fill(.hex(0xFFFFFF))
        for (r, species) in Species.all.enumerated() {
            let sprite = RunnerSprite(species: species)
            let y = CGFloat(rows - 1 - r) * cell.height
            bmp.text(species.name, at: CGPoint(x: 8, y: y + cell.height / 2), size: 15, weight: .semibold, color: .black)
            let frames = zoom ? [sprite.run(at: 0), sprite.run(at: 0.25), sprite.run(at: 0.5), sprite.run(at: 0.75), sprite.nap(at: 2.0 / 12)]
                              : sprite.run + [sprite.turbo(at: 0.25), sprite.nap(at: 0), sprite.nap(at: 0.5)]
            for (c, frame) in frames.enumerated() {
                let rect = CGRect(x: 90 + CGFloat(c) * cell.width, y: y, width: cell.width, height: cell.height)
                bmp.fill(.hex(c % 2 == 0 ? 0xF4F4F6 : 0xECECF0), rect)
                bmp.fill(.hex(0xC8C8D0), CGRect(x: rect.minX, y: rect.minY + 3, width: rect.width, height: 1))
                RunnerSprite.draw(frame, in: bmp.ctx, rect: rect.insetBy(dx: 0, dy: 2), color: ink)
            }
        }
        bmp.savePNG(url)
    }

    /// Large portraits: two moments of the stride per animal, for judging the drawing itself.
    static func largeSheet(to url: URL, only: [String]? = nil) {
        let list = Species.all.filter { only == nil || only!.contains($0.id) }
        let cell = CGSize(width: 520, height: 300)
        let bmp = Bitmap(Int(cell.width) * 2, Int(cell.height) * list.count)
        bmp.fill(.hex(0xFFFFFF))
        for (r, species) in list.enumerated() {
            let sprite = RunnerSprite(species: species)
            let y = CGFloat(list.count - 1 - r) * cell.height
            for (c, f) in [3, 9].enumerated() {
                let rect = CGRect(x: CGFloat(c) * cell.width, y: y, width: cell.width, height: cell.height)
                bmp.fill(.hex(c == 0 ? 0xF6F6F8 : 0xEFEFF3), rect)
                RunnerSprite.draw(sprite.run(at: Double(f) / 12), in: bmp.ctx, rect: rect.insetBy(dx: 6, dy: 6), color: ink)
            }
            bmp.text(species.name, at: CGPoint(x: 10, y: y + cell.height - 24), size: 16, weight: .semibold, color: .darkGray)
        }
        bmp.savePNG(url)
    }

    /// Standing pose plus six moments of the stride, big, for judging anatomy and leg action.
    static func gaitSheet(to url: URL, only: [String]? = nil) {
        let list = Species.all.filter { only == nil || only!.contains($0.id) }
        let cols = 7
        let canvas = RunnerSprite.canvas
        let cell = CGSize(width: 310, height: 180)
        let bmp = Bitmap(Int(cell.width) * cols, Int(cell.height) * list.count)
        bmp.fill(.hex(0xFFFFFF))
        for (r, s) in list.enumerated() {
            let n = RunnerSprite.runFrameCount
            let frames = [RunnerRenderer.standing(s)] + stride(from: 0, to: n, by: 2).map { RunnerRenderer.run(s, t: CGFloat($0) / CGFloat(n)) }
            let box = frames.reduce(CGRect.null) { $0.union($1.bounds) }
            let k = min((canvas.width - 1) / box.width, (canvas.height - 1.6) / box.height)
            let fit = CGAffineTransform(translationX: 0.5 - box.minX * k, y: 0.6 - box.minY * k).scaledBy(x: k, y: k)
            let y = CGFloat(list.count - 1 - r) * cell.height
            for (c, f) in frames.enumerated() {
                let rect = CGRect(x: CGFloat(c) * cell.width, y: y, width: cell.width, height: cell.height)
                bmp.fill(.hex(c % 2 == 0 ? 0xF6F6F8 : 0xEFEFF3), rect)
                let px = cell.width / canvas.width
                bmp.fill(.hex(0xB8B8C4), CGRect(x: rect.minX, y: rect.minY + 0.6 * px - 1, width: rect.width, height: 1))
                RunnerSprite.draw(f.transformed(fit), in: bmp.ctx, rect: CGRect(x: rect.minX, y: rect.minY, width: cell.width, height: canvas.height * px),
                                  color: ink)
            }
            bmp.text(s.name, at: CGPoint(x: 8, y: y + cell.height - 22), size: 15, weight: .semibold, color: .darkGray)
        }
        bmp.savePNG(url)
    }

    /// One big sheet per animal (`<id>.png`): standing, napping and ten moments of the stride, for
    /// judging the drawing and the motion up close.
    static func stripSheet(to dir: URL, only: [String]? = nil) {
        let cols = 4, cw = 640, ch = cw * 18 / 31 + 8
        for s in Species.all where only == nil || only!.contains(s.id) {
            let frames = [RunnerRenderer.standing(s), RunnerRenderer.nap(s, t: 0.25)]
                + (0..<10).map { RunnerRenderer.run(s, t: CGFloat($0) / 10) }
            let rows = (frames.count + cols - 1) / cols
            let box = frames.reduce(CGRect.null) { $0.union($1.bounds) }
            let k = min((RunnerSprite.canvas.width - 1) / box.width, (RunnerSprite.canvas.height - 1) / box.height)
            let fit = CGAffineTransform(translationX: 0.5 - box.minX * k, y: 0.5 - box.minY * k).scaledBy(x: k, y: k)
            let bmp = Bitmap(cw * cols, ch * rows)
            bmp.fill(.hex(0xFFFFFF))
            for (i, f) in frames.enumerated() {
                let rect = CGRect(x: (i % cols) * cw, y: (rows - 1 - i / cols) * ch, width: cw, height: ch)
                bmp.fill(.hex(i % 2 == 0 ? 0xF6F6F8 : 0xEFEFF3), rect)
                let px = CGFloat(cw) / RunnerSprite.canvas.width
                bmp.fill(.hex(0xC8C8D0), CGRect(x: rect.minX, y: rect.minY + 0.5 * px - 1, width: rect.width, height: 1))
                RunnerSprite.draw(f.transformed(fit), in: bmp.ctx, rect: CGRect(x: rect.minX, y: rect.minY, width: CGFloat(cw), height: RunnerSprite.canvas.height * px), color: ink)
            }
            bmp.text(s.name, at: CGPoint(x: 10, y: rows * ch - 24), size: 16, weight: .semibold, color: .darkGray)
            bmp.savePNG(dir.appendingPathComponent("\(s.id).png"))
        }
    }

    /// Every frame-based trick of every animal, five moments each.
    static func trickSheet(to url: URL) {
        let pairs = Species.all.flatMap { s in s.tricks.filter { $0 != .zoomies }.map { (s, $0) } }
        let cell = CGSize(width: 170, height: 100)
        let bmp = Bitmap(Int(cell.width) * 5 + 130, Int(cell.height) * pairs.count)
        bmp.fill(.hex(0xFFFFFF))
        for (r, (species, kind)) in pairs.enumerated() {
            let sprite = RunnerSprite(species: species)
            let frames = sprite.tricks[kind] ?? []
            let y = CGFloat(pairs.count - 1 - r) * cell.height
            bmp.text(species.name, at: CGPoint(x: 8, y: y + cell.height / 2 + 6), size: 14, weight: .semibold, color: .black)
            bmp.text(kind.rawValue, at: CGPoint(x: 8, y: y + cell.height / 2 - 12), size: 11, color: .darkGray)
            for (c, k) in [3, 7, 10, 13, 16].enumerated() where k < frames.count {
                let rect = CGRect(x: 130 + CGFloat(c) * cell.width, y: y, width: cell.width, height: cell.height)
                bmp.fill(.hex(c % 2 == 0 ? 0xF4F4F6 : 0xECECF0), rect)
                RunnerSprite.draw(frames[k], in: bmp.ctx, rect: rect.insetBy(dx: 0, dy: 2), color: ink)
            }
        }
        bmp.savePNG(url)
    }

    /// Every animal's trick (or turbo frames for zoomies), a fast frame and its nap pose.
    static func quirkSheet(to url: URL) {
        let cell = CGSize(width: 200, height: 118)
        let cols = 7
        let rows = Species.all.count
        let bmp = Bitmap(Int(cell.width) * cols + 90, Int(cell.height) * rows)
        bmp.fill(.hex(0xFFFFFF))
        for (r, species) in Species.all.enumerated() {
            let sprite = RunnerSprite(species: species)
            let y = CGFloat(rows - 1 - r) * cell.height
            bmp.text(species.name, at: CGPoint(x: 8, y: y + cell.height / 2 + 8), size: 15, weight: .semibold, color: .black)
            bmp.text(species.trick.rawValue, at: CGPoint(x: 8, y: y + cell.height / 2 - 12), size: 11, color: .darkGray)
            let n = RunnerSprite.trickFrameCount
            let trick = sprite.trick.isEmpty ? [1.0, 4, 7, 10, 11].map { sprite.turbo(at: $0 / 12) }
                : [2, 6, 10, 13, 17].map { sprite.trick[$0 * n / 20] }
            let frames = trick + [sprite.turbo(at: 0.25), sprite.nap(at: 4.0 / 12)]
            for (c, frame) in frames.enumerated() {
                let rect = CGRect(x: 90 + CGFloat(c) * cell.width, y: y, width: cell.width, height: cell.height)
                bmp.fill(.hex(c >= 5 ? 0xE6F0FA : (c % 2 == 0 ? 0xF4F4F6 : 0xECECF0)), rect)
                bmp.fill(.hex(0xC8C8D0), CGRect(x: rect.minX, y: rect.minY + 3, width: rect.width, height: 1))
                RunnerSprite.draw(frame, in: bmp.ctx, rect: rect.insetBy(dx: 0, dy: 2), color: ink)
            }
        }
        bmp.savePNG(url)
    }

    /// Actual menu bar size (18 pt at 2×), magnified with hard pixels, on light and dark bars.
    static func smallSheet(to url: URL) {
        let px = 36, zoom = 4
        let cellW = Int(RunnerSprite.canvas.width * 2) + 6
        let frames = [0, 3, 6, 9]
        let tile = Bitmap(cellW * frames.count, px + 4)
        let sheet = Bitmap(cellW * frames.count * zoom * 2 + 20, (px + 4) * zoom * Species.all.count)
        sheet.fill(.hex(0xFFFFFF))
        sheet.ctx.interpolationQuality = .none
        for (r, species) in Species.all.enumerated() {
            let sprite = RunnerSprite(species: species)
            for (k, (bg, ink)) in [(CGColor.hex(0xE8E6EC), CGColor.hex(0x000000, 0.85)), (.hex(0x24222B), .hex(0xFFFFFF))].enumerated() {
                tile.fill(bg)
                for (c, f) in frames.enumerated() {
                    let rect = CGRect(x: c * cellW + 3, y: 2, width: Int(RunnerSprite.canvas.width * 2), height: px)
                    let frame = f == 9 ? sprite.nap(at: 2.0 / 12) : f == 6 && !sprite.trick.isEmpty ? sprite.trick(at: 0.4)! : sprite.run(at: Double(f) / 12)
                    RunnerSprite.draw(frame, in: tile.ctx, rect: rect, color: ink)
                }
                let y = (Species.all.count - 1 - r) * (px + 4) * zoom
                sheet.ctx.draw(tile.image(), in: CGRect(x: k * (tile.width * zoom + 20), y: y, width: tile.width * zoom, height: tile.height * zoom))
            }
        }
        sheet.savePNG(url)
    }

    // MARK: - Everything

    static func renderAll(repo: URL) {
        let docs = repo.appendingPathComponent("docs/assets")
        print("App icon")
        appIcon(resources: repo.appendingPathComponent("Resources"), docs: docs)
        print("Social preview")
        socialPreview(to: docs.appendingPathComponent("social-preview.png"))
        print("Hero GIF")
        hero(to: docs.appendingPathComponent("hero.gif"))
        print("Pack GIF")
        pack(to: docs.appendingPathComponent("pack.gif"))
        print("Runner GIFs")
        for s in Species.all { runnerGIF(s, to: docs.appendingPathComponent("runners/\(s.id).gif")) }
    }

    // MARK: - App icon

    static func drawIcon(_ ctx: CGContext, size: CGFloat) {
        let s = size / 1024
        let tile = CGRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
        let shape = CGPath(roundedRect: tile, cornerWidth: 186 * s, cornerHeight: 186 * s, transform: nil)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10 * s), blur: 28 * s, color: .hex(0x000000, 0.35))
        ctx.addPath(shape); ctx.setFillColor(coral); ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(shape); ctx.clip()
        let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [gold, coral, pink] as CFArray,
                                  locations: [0, 0.5, 1])!
        ctx.drawLinearGradient(gradient, start: CGPoint(x: tile.minX, y: tile.maxY), end: CGPoint(x: tile.maxX, y: tile.minY), options: [])
        // soft top highlight
        let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                              colors: [CGColor.hex(0xFFFFFF, 0.28), CGColor.hex(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(glow, startCenter: CGPoint(x: tile.midX, y: tile.maxY), startRadius: 0,
                               endCenter: CGPoint(x: tile.midX, y: tile.maxY), endRadius: 620 * s, options: [])

        // A cat in full flight, drawn for the icon (the runner rig is built for 18 pt): one
        // smooth outline, far legs in a pale tint behind, its shadow on the ground below.
        let tilt: CGFloat = 0.1, small = size < 48
        let k = (small ? 7.8 : 6.5) * s
        let centre = CGPoint(x: tile.midX - 4 * s, y: tile.midY + 10 * s)
        func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            // Design space: 100 wide, y down, centred on (50, 22); turned nose-up a touch.
            let dx = x - 50, dy = 22 - y
            return CGPoint(x: centre.x + (dx * cos(tilt) - dy * sin(tilt)) * k, y: centre.y + (dx * sin(tilt) + dy * cos(tilt)) * k)
        }
        func outline(_ pts: [(CGFloat, CGFloat, Bool)]) -> CGPath { smoothOutline(pts.map { (P($0.0, $0.1), $0.2) }) }
        // A soft shadow on the ground below: the cat is in mid-air.
        if !small {
            let g = P(50, 50)
            let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                  colors: [CGColor.hex(0x8A1C2E, 0.28), CGColor.hex(0x8A1C2E, 0)] as CFArray, locations: [0, 1])!
            ctx.saveGState()
            ctx.translateBy(x: g.x, y: g.y)
            ctx.scaleBy(x: 1, y: 0.13)
            ctx.drawRadialGradient(glow, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 300 * s, options: [])
            ctx.restoreGState()
        }
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -16 * s), blur: 34 * s, color: .hex(0x8A1C2E, 0.38))
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.setFillColor(.hex(0xFFE3D6))
        ctx.addPath(outline(iconFarFront)); ctx.addPath(outline(iconFarHind)); ctx.fillPath()
        ctx.setFillColor(.hex(0xFFFFFF))
        ctx.addPath(outline(iconCat)); ctx.fillPath()
        ctx.endTransparencyLayer()
        ctx.restoreGState()
        // Eye.
        let eye = P(85.6, 12.0)
        ctx.addPath(CGPath(ellipseIn: CGRect(x: eye.x - 1.35 * k, y: eye.y - 1.35 * k, width: 2.7 * k, height: 2.7 * k), transform: nil))
        ctx.setFillColor(.hex(0x7A1A2C)); ctx.fillPath()
        ctx.restoreGState()
    }

    // The icon's cat (design space 100 wide, y down): nose, chin, the near foreleg reaching out,
    // a deep chest and tucked waist, the near hind leg driving back off a muscled haunch, the
    // tail sweeping up and tapering to a rounded tip, the back, two pricked ears.
    static let iconCat: [(CGFloat, CGFloat, Bool)] = [
        (92.0, 14.2, false), (89.8, 17.2, false), (85.6, 19.4, false), (80.6, 20.8, false), (79.4, 25.4, false),
        (84.2, 29.2, false), (90.4, 31.4, false), (96.8, 32.6, false), (99.6, 34.6, false), (96.6, 36.4, false),
        (89.6, 35.6, false), (81.6, 34.8, false), (73.8, 34.0, false), (67.6, 32.6, false), (59.6, 30.6, false),
        (50.0, 28.8, false), (41.0, 30.2, false), (32.6, 33.0, false), (25.0, 34.6, false), (17.2, 36.6, false),
        (10.0, 35.6, false), (3.6, 34.6, false), (1.6, 32.8, false), (4.4, 31.6, false), (9.2, 32.2, false),
        (15.0, 32.4, false), (18.6, 28.6, false), (20.4, 24.6, false), (22.4, 21.4, false), (24.4, 20.2, false),
        (17.8, 17.7, false), (11.7, 14.2, false), (6.7, 9.8, false), (3.3, 5.4, false), (3.5, 3.8, false),
        (5.1, 4.0, false), (8.5, 8.0, false), (13.3, 11.6, false), (19.2, 14.5, false), (25.6, 16.4, false),
        (31.0, 16.8, false), (40.0, 15.6, false), (52.0, 16.2, false), (64.0, 15.0, false), (72.6, 12.4, false),
        (75.8, 9.0, false), (75.6, 0.6, true), (80.6, 6.4, false), (84.2, 0.8, true), (87.0, 8.0, false),
        (89.2, 9.8, false), (91.2, 11.8, false),
    ]
    static let iconFarFront: [(CGFloat, CGFloat, Bool)] = [
        (70.0, 31.0, false), (79.0, 36.5, false), (86.0, 40.2, false), (91.0, 41.6, false), (93.6, 43.4, false),
        (90.6, 44.6, false), (83.4, 42.6, false), (75.0, 38.4, false), (66.0, 33.8, false),
    ]
    static let iconFarHind: [(CGFloat, CGFloat, Bool)] = [
        (33.0, 32.0, false), (26.0, 35.6, false), (18.6, 39.0, false), (11.0, 40.6, false), (5.6, 40.6, false),
        (4.2, 42.2, false), (7.0, 43.4, false), (14.0, 43.0, false), (22.4, 40.6, false), (30.4, 36.8, false),
        (36.0, 33.6, false),
    ]

    /// A closed Catmull-Rom outline; points flagged `true` stay sharp.
    static func smoothOutline(_ pts: [(CGPoint, Bool)]) -> CGPath {
        let n = pts.count, path = CGMutablePath()
        path.move(to: pts[0].0)
        for i in 0..<n {
            let p0 = pts[(i - 1 + n) % n].0, p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n].0
            let k1: CGFloat = p1.1 ? 0 : 1.0 / 6, k2: CGFloat = p2.1 ? 0 : 1.0 / 6
            path.addCurve(to: p2.0,
                          control1: CGPoint(x: p1.0.x + (p2.0.x - p0.x) * k1, y: p1.0.y + (p2.0.y - p0.y) * k1),
                          control2: CGPoint(x: p2.0.x - (p3.x - p1.0.x) * k2, y: p2.0.y - (p3.y - p1.0.y) * k2))
        }
        path.closeSubpath()
        return path
    }

    /// The app icon at full size next to the sizes it is really seen at.
    static func iconPreview(to url: URL) {
        let sizes: [Int] = [1024, 256, 128, 64, 32, 16]
        let w = sizes.reduce(0) { $0 + $1 + 24 } + 24, h = 1024 + 48
        let bmp = Bitmap(w, h)
        bmp.ctx.setFillColor(.hex(0xE9E9EE)); bmp.ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        var x = 24
        for px in sizes {
            let tile = Bitmap(px, px)
            drawIcon(tile.ctx, size: CGFloat(px))
            bmp.ctx.draw(tile.image(), in: CGRect(x: x, y: h - 24 - px, width: px, height: px))
            x += px + 24
        }
        bmp.savePNG(url)
    }

    static func appIcon(resources: URL, docs: URL) {
        let iconset = resources.appendingPathComponent("AppIcon.iconset")
        try? FileManager.default.removeItem(at: iconset)
        for (pt, scale) in [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)] {
            let px = pt * scale
            let bmp = Bitmap(px, px)
            drawIcon(bmp.ctx, size: CGFloat(px))
            let name = "icon_\(pt)x\(pt)\(scale == 2 ? "@2x" : "").png"
            Bitmap.write(images: [bmp.image()], to: iconset.appendingPathComponent(name), type: .png, delays: [])
        }
        let icns = resources.appendingPathComponent("AppIcon.icns")
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
        p.arguments = ["-c", "icns", iconset.path, "-o", icns.path]
        try? p.run(); p.waitUntilExit()
        try? FileManager.default.removeItem(at: iconset)
        print("  wrote AppIcon.icns")

        for (name, px) in [("icon-512.png", 512), ("favicon.png", 64), ("apple-touch-icon.png", 180)] {
            let bmp = Bitmap(px, px)
            drawIcon(bmp.ctx, size: CGFloat(px))
            bmp.savePNG(docs.appendingPathComponent(name))
        }
    }

    /// Every animal standing still, 4 × 3, large enough to judge.
    static func standingSheet(to url: URL) {
        let cw = 420, ch = 280, bmp = Bitmap(4 * cw, 3 * ch)
        bmp.fill(.hex(0xF2F1F6))
        for (i, s) in Species.all.enumerated() {
            let rect = CGRect(x: (i % 4) * cw, y: (2 - i / 4) * ch, width: cw, height: ch).insetBy(dx: 14, dy: 22)
            RunnerSprite.draw(RunnerSprite.standing(s), in: bmp.ctx, rect: rect, color: .hex(0x1D1D1F))
            bmp.text(s.name, at: CGPoint(x: rect.midX, y: rect.minY - 8), size: 20, weight: .semibold, color: .hex(0x5D5E66), align: .center)
        }
        bmp.savePNG(url)
    }

    // MARK: - Mac App Store screenshots (2880×1800)

    /// Four 16:10 screenshots for the App Store listing: the runner, the pack, and the popover in
    /// dark and light. `popovers` holds popover-{dark,light}-{stats,pack,settings}.png, rendered
    /// by the App Store build (`Pawformance --render-screenshots <dir> --each`).
    static func appStoreScreenshots(popovers: URL, to dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let W = 2880, H = 1800
        func popover(_ mode: String, _ tab: String) -> CGImage? {
            NSImage(contentsOf: popovers.appendingPathComponent("popover-\(mode)-\(tab).png"))?
                .cgImage(forProposedRect: nil, context: nil, hints: nil)
        }
        func headline(_ bmp: Bitmap, _ title: String, _ sub: String, dark: Bool = true) {
            let ink: NSColor = dark ? .white : .hex(0x15131D)
            bmp.text(title, at: CGPoint(x: CGFloat(W) / 2, y: 1560), size: 112, weight: .heavy, color: ink, align: .center, kern: -1.5)
            bmp.text(sub, at: CGPoint(x: CGFloat(W) / 2, y: 1450), size: 50, weight: .medium,
                     color: ink.withAlphaComponent(dark ? 0.72 : 0.66), align: .center)
        }
        func row(_ bmp: Bitmap, _ images: [CGImage], height: CGFloat, top: CGFloat, gap: CGFloat = 70) {
            let widths = images.map { CGFloat($0.width) * height / CGFloat($0.height) }
            var x = (CGFloat(W) - widths.reduce(0, +) - gap * CGFloat(images.count - 1)) / 2
            for (img, w) in zip(images, widths) {
                let r = CGRect(x: x, y: top - height, width: w, height: height)
                bmp.ctx.saveGState()
                bmp.ctx.setShadow(offset: CGSize(width: 0, height: -24), blur: 70, color: .hex(0x000000, 0.45))
                bmp.ctx.draw(img, in: r)
                bmp.ctx.restoreGState()
                x += w + gap
            }
        }

        // 1. The runner in the menu bar.
        do {
            let bmp = Bitmap(W, H)
            backdrop(bmp)
            let barH: CGFloat = 96
            bmp.fill(.hex(0xFFFFFF, 0.08), CGRect(x: 0, y: CGFloat(H) - barH, width: CGFloat(W), height: barH))
            let cat = RunnerSprite(species: .cat)
            RunnerSprite.draw(cat.run(at: 0.4), in: bmp.ctx, rect: CGRect(x: 2160, y: CGFloat(H) - barH + 14, width: 118, height: 68), color: .hex(0xFFFFFF))
            bmp.text("37%", at: CGPoint(x: 2290, y: CGFloat(H) - barH + 32), size: 38, weight: .medium, color: .white, mono: true)
            bmp.text("Mon 9:41", at: CGPoint(x: CGFloat(W) - 60, y: CGFloat(H) - barH + 32), size: 38, weight: .medium, color: .white, align: .right)
            bmp.text("A pet that runs as fast as your Mac works", at: CGPoint(x: CGFloat(W) / 2, y: 1470), size: 112, weight: .heavy,
                     color: .white, align: .center, kern: -1.5)
            bmp.text("More load, faster strides. Flat out with speed lines when it's busy, asleep when it's idle.",
                     at: CGPoint(x: CGFloat(W) / 2, y: 1360), size: 50, weight: .medium, color: NSColor(white: 1, alpha: 0.72), align: .center)
            let ground: CGFloat = 250
            bmp.fill(.hex(0xFFFFFF, 0.14), CGRect(x: 240, y: ground, width: CGFloat(W) - 480, height: 3))
            let h: CGFloat = 960, w = h * RunnerSprite.canvas.width / RunnerSprite.canvas.height
            RunnerSprite.draw(cat.turbo(at: 0.4), in: bmp.ctx, rect: CGRect(x: (CGFloat(W) - w) / 2, y: ground - h * 0.02, width: w, height: h),
                              color: .hex(0xFFFFFF))
            bmp.savePNG(dir.appendingPathComponent("appstore-1-runner.png"))
        }

        // 2. The pack.
        do {
            let bmp = Bitmap(W, H)
            backdrop(bmp)
            headline(bmp, "Twelve pets, each with its own run", "Gallops, hops, a waddle, a T. rex sprint and a swallow on the wing. Every one naps and does tricks.")
            let cols = 4, cellW: CGFloat = 620, cellH: CGFloat = 400
            let left = (CGFloat(W) - CGFloat(cols) * cellW) / 2
            for (i, s) in Species.all.enumerated() {
                let c = i % cols, r = i / cols
                let x = left + CGFloat(c) * cellW, y = 1260 - CGFloat(r + 1) * cellH
                let sprite = RunnerSprite(species: s)
                let h: CGFloat = 270, w = h * RunnerSprite.canvas.width / RunnerSprite.canvas.height
                let color: CGColor = s.id == Species.cat.id ? coral : .hex(0xFFFFFF)
                RunnerSprite.draw(sprite.run(at: Double((i * 5) % 24) / 24), in: bmp.ctx,
                                  rect: CGRect(x: x + (cellW - w) / 2, y: y + 80, width: w, height: h), color: color)
                bmp.text(s.name, at: CGPoint(x: x + cellW / 2, y: y + 40), size: 44, weight: .semibold,
                         color: NSColor(white: 1, alpha: 0.85), align: .center)
            }
            bmp.savePNG(dir.appendingPathComponent("appstore-2-pack.png"))
        }

        // 3 and 4. The popover, dark and light.
        for (n, mode) in [(3, "dark"), (4, "light")] {
            let shots = ["stats", "pack", "settings"].compactMap { popover(mode, $0) }
            guard shots.count == 3 else { print("  missing popover-\(mode)-*.png in \(popovers.path)"); continue }
            let bmp = Bitmap(W, H)
            if mode == "dark" { backdrop(bmp) } else { bmp.fill(.hex(0xEFEDF5)) }
            headline(bmp, mode == "dark" ? "Your Mac at a glance" : "At home in light and dark",
                     mode == "dark" ? "CPU, GPU, memory, network, storage and battery, with live history. One click away."
                                    : "Pick what drives the pace, how fast it runs and how much energy it may use.",
                     dark: mode == "dark")
            row(bmp, shots, height: 1250, top: 1330)
            bmp.savePNG(dir.appendingPathComponent("appstore-\(n)-popover-\(mode).png"))
        }
    }

    // MARK: - Social preview (1280×640, GitHub's recommended size)

    static func socialPreview(to url: URL) {
        let bmp = Bitmap(1280, 640)
        let ctx = bmp.ctx
        backdrop(bmp)

        // Fake menu bar strip
        let barH: CGFloat = 64
        bmp.fill(.hex(0xFFFFFF, 0.07), CGRect(x: 0, y: 640 - barH, width: 1280, height: barH))
        bmp.fill(.hex(0xFFFFFF, 0.12), CGRect(x: 0, y: 640 - barH, width: 1280, height: 1))
        let cat = RunnerSprite(species: .cat)
        RunnerSprite.draw(cat.run(at: 4.0 / 12), in: ctx, rect: CGRect(x: 900, y: 640 - barH + 9, width: 80, height: 46), color: .hex(0xFFFFFF))
        bmp.text("42%", at: CGPoint(x: 986, y: 640 - barH + 22), size: 26, weight: .medium, color: .white, mono: true)
        bmp.text("Sun 9:41", at: CGPoint(x: 1250, y: 640 - barH + 22), size: 26, weight: .medium, color: .white, align: .right)

        // Title block
        let icon = Bitmap(150, 150)
        drawIcon(icon.ctx, size: 150)
        ctx.draw(icon.image(), in: CGRect(x: 72, y: 352, width: 150, height: 150))
        bmp.text("Pawformance", at: CGPoint(x: 236, y: 418), size: 92, weight: .heavy, color: .white, kern: -1.5)
        bmp.text("A menu bar pet that runs as fast as your Mac works.", at: CGPoint(x: 240, y: 368), size: 33,
                 weight: .medium, color: NSColor(white: 1, alpha: 0.82))

        // The parade
        let ground: CGFloat = 118
        bmp.fill(.hex(0xFFFFFF, 0.14), CGRect(x: 60, y: ground, width: 1160, height: 2))
        let pick: [(Species, Int)] = [(.horse, 2), (.wolf, 8), (.dino, 3), (.dog, 7), (.fox, 4), (.cat, 9), (.bunny, 3),
                                      (.corgi, 6), (.penguin, 2), (.cheetah, 1), (.bird, 0), (.hamster, 5)]
        let w: CGFloat = 1160 / CGFloat(pick.count)
        for (i, (s, f)) in pick.enumerated() {
            let sprite = RunnerSprite(species: s)
            let rect = CGRect(x: 60 + CGFloat(i) * w, y: ground - 2, width: w, height: w * RunnerSprite.canvas.height / RunnerSprite.canvas.width)
            let color: CGColor = s.id == Species.cat.id ? coral : .hex(0xFFFFFF, 0.92)
            RunnerSprite.draw(sprite.run(at: Double(f) / 12), in: ctx, rect: rect, color: color, faintAlpha: 0.4)
        }
        bmp.text("Free & open source     \(Species.all.count) animals with quirks     CPU · GPU · Memory · Battery · Thermals", at: CGPoint(x: 640, y: 40),
                 size: 22, weight: .semibold, color: NSColor(white: 1, alpha: 0.6), align: .center)
        bmp.savePNG(url)
    }

    /// Night background with warm glows.
    static func backdrop(_ bmp: Bitmap) {
        let ctx = bmp.ctx
        bmp.fill(night)
        let space = CGColorSpace(name: CGColorSpace.sRGB)
        let g1 = CGGradient(colorsSpace: space, colors: [CGColor.hex(0xFF6E4A, 0.30), CGColor.hex(0xFF6E4A, 0)] as CFArray, locations: [0, 1])!
        let g2 = CGGradient(colorsSpace: space, colors: [CGColor.hex(0x7B5CFF, 0.26), CGColor.hex(0x7B5CFF, 0)] as CFArray, locations: [0, 1])!
        let w = CGFloat(bmp.width), h = CGFloat(bmp.height)
        ctx.drawRadialGradient(g1, startCenter: CGPoint(x: w * 0.12, y: h * 0.75), startRadius: 0,
                               endCenter: CGPoint(x: w * 0.12, y: h * 0.75), endRadius: w * 0.5, options: [])
        ctx.drawRadialGradient(g2, startCenter: CGPoint(x: w * 0.9, y: h * 0.15), startRadius: 0,
                               endCenter: CGPoint(x: w * 0.9, y: h * 0.15), endRadius: w * 0.55, options: [])
    }

    // MARK: - Hero GIF: the menu bar, zoomed in, as the load changes

    /// One beat of the intro: an animal running on one metric while its load glides `from` → `to`.
    struct Beat {
        let species: Species, metric: String, from: Double, to: Double, seconds: Double
        var nap = false
    }

    /// The intro GIF: a zoomed-in macOS menu bar with the pet at real size, the same animal big on
    /// a stage, and a live stats card whose graph shows the load driving its speed. Animals
    /// crossfade from one to the next, and the story ends with the cat napping on an idle Mac.
    /// When set, `hero` also saves a contact sheet of a few of its frames here (for review).
    static var heroPreview: URL?

    static func hero(to url: URL) {
        let W = 1000, H = 440
        let fps = 20.0
        let beats = [
            Beat(species: .cat, metric: "CPU", from: 0.06, to: 0.34, seconds: 1.7),
            Beat(species: .dog, metric: "CPU", from: 0.34, to: 0.58, seconds: 1.4),
            Beat(species: .cheetah, metric: "CPU", from: 0.58, to: 0.97, seconds: 1.6),
            Beat(species: .horse, metric: "GPU", from: 0.84, to: 0.66, seconds: 1.3),
            Beat(species: .dino, metric: "Memory", from: 0.66, to: 0.72, seconds: 1.3),
            Beat(species: .penguin, metric: "Network", from: 0.52, to: 0.38, seconds: 1.2),
            Beat(species: .bird, metric: "Disk", from: 0.38, to: 0.24, seconds: 1.2),
            Beat(species: .cat, metric: "CPU", from: 0.1, to: 0.02, seconds: 2.1, nap: true),
        ]
        let starts = beats.indices.map { i in beats[..<i].reduce(0) { $0 + $1.seconds } }
        let total = beats.reduce(0) { $0 + $1.seconds }
        let sprites = Dictionary(uniqueKeysWithValues: Species.all.map { ($0.id, RunnerSprite(species: $0)) })
        let white = NSColor.white
        let fade = 0.34
        /// A dip: the old animal fades out, then the new one fades in, so outlines never ghost.
        func dip(_ u: CGFloat) -> (out: CGFloat, in: CGFloat) { (max(0, 1 - 2 * u), max(0, 2 * u - 1)) }

        func beatAt(_ t: Double) -> (Int, Double) {
            let i = max(0, (starts.lastIndex { $0 <= t }) ?? 0)
            return (i, t - starts[i])
        }
        func load(_ i: Int, _ local: Double) -> Double {
            let b = beats[i], u = max(0, min(1, local / b.seconds))
            return b.from + (b.to - b.from) * u * u * (3 - 2 * u)
        }
        func label(_ metric: String, _ load: Double, compact: Bool = true) -> String {
            metric == "Network" ? Format.rate(load * 9_000_000, compact: compact)
                : metric == "Disk" ? Format.rate(load * 60_000_000, compact: compact) : Format.percent(load)
        }

        // Static layer: wallpaper, menu bar, menus, status icons, card.
        let barH: CGFloat = 52, zoom = barH / 24
        let bg = Bitmap(W, H)
        backdrop(bg)
        let top = CGFloat(H)
        bg.fill(.hex(0x0B0A10, 0.55), CGRect(x: 0, y: top - barH, width: CGFloat(W), height: barH))
        bg.fill(.hex(0xFFFFFF, 0.07), CGRect(x: 0, y: top - barH, width: CGFloat(W), height: 1))
        let midY = top - barH / 2, textY = midY - 13 * zoom * 0.36
        var x: CGFloat = 26
        x += bg.text("Finder", at: CGPoint(x: x, y: textY), size: 13 * zoom, weight: .bold, color: white) + 30
        for m in ["File", "Edit", "View", "Go", "Window"] {
            x += bg.text(m, at: CGPoint(x: x, y: textY), size: 13 * zoom, color: white.withAlphaComponent(0.88)) + 28
        }
        let clockW = bg.text("Sun 9:41", at: CGPoint(x: CGFloat(W) - 24, y: textY), size: 13 * zoom, weight: .medium, color: white, align: .right)
        let ctx0 = bg.ctx
        // Wi-Fi: three arcs and a dot.
        let wifi = CGPoint(x: CGFloat(W) - 24 - clockW - 40, y: midY - 7 * zoom * 0.5)
        ctx0.setStrokeColor(.hex(0xFFFFFF, 0.92)); ctx0.setLineWidth(2.6); ctx0.setLineCap(.round)
        for r in [CGFloat(8), 14, 20] {
            ctx0.addArc(center: wifi, radius: r, startAngle: .pi / 4, endAngle: .pi * 3 / 4, clockwise: false)
            ctx0.strokePath()
        }
        ctx0.setFillColor(.hex(0xFFFFFF, 0.92)); ctx0.fillEllipse(in: CGRect(x: wifi.x - 2.6, y: wifi.y - 2.6, width: 5.2, height: 5.2))
        // Battery.
        let battery = CGRect(x: wifi.x - 40 - 52, y: midY - 11, width: 48, height: 22)
        ctx0.addPath(CGPath(roundedRect: battery, cornerWidth: 6, cornerHeight: 6, transform: nil))
        ctx0.setStrokeColor(.hex(0xFFFFFF, 0.7)); ctx0.setLineWidth(2); ctx0.strokePath()
        bg.fill(.hex(0xFFFFFF, 0.92), CGRect(x: battery.minX + 4, y: battery.minY + 4, width: 30, height: battery.height - 8))
        bg.fill(.hex(0xFFFFFF, 0.6), CGRect(x: battery.maxX + 2, y: midY - 4, width: 3, height: 8))
        let labelRight = battery.minX - 24
        // Stats card.
        let card = CGRect(x: 630, y: 54, width: 340, height: 300)
        ctx0.addPath(CGPath(roundedRect: card, cornerWidth: 24, cornerHeight: 24, transform: nil))
        ctx0.setFillColor(.hex(0xFFFFFF, 0.055)); ctx0.fillPath()
        ctx0.addPath(CGPath(roundedRect: card.insetBy(dx: 0.5, dy: 0.5), cornerWidth: 24, cornerHeight: 24, transform: nil))
        ctx0.setStrokeColor(.hex(0xFFFFFF, 0.1)); ctx0.setLineWidth(1); ctx0.strokePath()
        let background = bg.image()

        let stage = CGRect(x: 24, y: 26, width: 580, height: 580 * RunnerSprite.canvas.height / RunnerSprite.canvas.width)
        let px = stage.width / RunnerSprite.canvas.width
        let groundY = stage.minY + 0.35 * px
        let graph = CGRect(x: card.minX + 26, y: card.minY + 28, width: card.width - 52, height: 92)

        let frameCount = Int(total * fps)
        var phase = 0.0, napPhase = 0.0
        var history: [Double] = []
        var images: [CGImage] = []
        let bmp = Bitmap(W, H)
        for i in 0..<frameCount {
            let t = Double(i) / fps
            let (bi, local) = beatAt(t)
            let beat = beats[bi]
            let l = load(bi, local)
            history.append(l)
            let rate = Animator.strideRate(load: l) * beat.species.paceBoost
            phase = (phase + rate / fps).truncatingRemainder(dividingBy: 1)
            napPhase = (napPhase + 0.4 / fps).truncatingRemainder(dividingBy: 1)

            func frame(_ b: Beat, _ ld: Double, napping: Bool) -> SpriteFrame {
                let sp = sprites[b.species.id]!
                let frames = napping ? sp.nap : ld > b.species.turboAt ? sp.turbo : sp.run
                let p = napping ? napPhase : phase
                return frames[min(frames.count - 1, Int(p * Double(frames.count)))]
            }
            // What's on screen: the current animal, crossfading from the previous one, and (in the
            // last beat) from running to napping.
            var layers: [(SpriteFrame, CGFloat)] = []
            let napAt = 0.55
            if beat.nap && local > napAt {
                let d = dip(CGFloat(min(1, (local - napAt) / fade)))
                if d.out > 0 { layers.append((frame(beat, l, napping: false), d.out)) }
                layers.append((frame(beat, l, napping: true), max(d.in, d.out > 0 ? 0 : 1)))
            } else if bi > 0 && local < fade {
                let d = dip(CGFloat(local / fade))
                let prev = beats[bi - 1]
                if d.out > 0 { layers.append((frame(prev, prev.to, napping: false), d.out)) }
                if d.in > 0 { layers.append((frame(beat, l, napping: false), d.in)) }
            } else {
                layers.append((frame(beat, l, napping: false), 1))
            }
            let napping = beat.nap && local > napAt

            let ctx = bmp.ctx
            ctx.draw(background, in: bmp.rect)

            // Stage: soft ground shadow, then the big animal.
            for (f, alpha) in layers {
                let b = f.bounds
                let air = max(0, b.minY - 0.4)
                let w = b.width * px * 0.62 / (1 + air * 0.12)
                let cx = stage.minX + b.midX * px
                for (k, a) in [(1.0, 0.1), (0.75, 0.1), (0.5, 0.12)] as [(CGFloat, CGFloat)] {
                    let r = CGRect(x: cx - w * k / 2, y: groundY - 7 * k, width: w * k, height: 14 * k)
                    ctx.setFillColor(.hex(0x000000, a * alpha / (1 + air * 0.25))); ctx.fillEllipse(in: r)
                }
                RunnerSprite.draw(f, in: ctx, rect: stage, color: .hex(0xFFFFFF, alpha), faintAlpha: 0.36)
            }

            // Menu bar: the pet at real size and the value.
            let value = label(beat.metric, l)
            let lw = bmp.text(value, at: CGPoint(x: labelRight, y: textY), size: 13 * zoom, color: white, mono: true, align: .right)
            let rw = RunnerSprite.canvas.width * zoom, rh = RunnerSprite.canvas.height * zoom
            let runnerRect = CGRect(x: labelRight - lw - 8 - rw, y: midY - rh / 2, width: rw, height: rh)
            for (f, alpha) in layers { RunnerSprite.draw(f, in: ctx, rect: runnerRect, color: .hex(0xFFFFFF, alpha)) }

            // Card: metric, big number, who's running, and the load graph.
            let hot = l > beat.species.turboAt
            let accent = hot ? pink : coral
            bmp.text(beat.metric.uppercased(), at: CGPoint(x: card.minX + 26, y: card.maxY - 40), size: 15, weight: .semibold,
                     color: white.withAlphaComponent(0.55), kern: 1.6)
            bmp.text("LIVE", at: CGPoint(x: card.maxX - 26, y: card.maxY - 40), size: 12, weight: .bold,
                     color: NSColor(cgColor: accent)!, align: .right, kern: 1.2)
            bmp.text(label(beat.metric, l, compact: false), at: CGPoint(x: card.minX + 24, y: card.maxY - 112), size: 58,
                     weight: .heavy, color: white, mono: true)
            let who = napping ? "\(beat.species.name) · napping" : "\(beat.species.name) · \(String(format: "%.1f", rate)) strides/s"
            bmp.text(who, at: CGPoint(x: card.minX + 26, y: card.maxY - 146), size: 17, weight: .medium,
                     color: white.withAlphaComponent(0.72))
            // Graph: the last few seconds of load.
            let n = 90
            let recent = Array(history.suffix(n))
            let step = graph.width / CGFloat(n - 1)
            let pts = recent.enumerated().map { k, v in
                CGPoint(x: graph.maxX - CGFloat(recent.count - 1 - k) * step, y: graph.minY + CGFloat(v) * graph.height)
            }
            ctx.setStrokeColor(.hex(0xFFFFFF, 0.08)); ctx.setLineWidth(1)
            for g in 0...2 {
                let y = graph.minY + graph.height * CGFloat(g) / 2
                ctx.move(to: CGPoint(x: graph.minX, y: y)); ctx.addLine(to: CGPoint(x: graph.maxX, y: y)); ctx.strokePath()
            }
            if pts.count > 1 {
                let area = CGMutablePath()
                area.move(to: CGPoint(x: pts[0].x, y: graph.minY))
                area.addLines(between: pts)
                area.addLine(to: CGPoint(x: pts[pts.count - 1].x, y: graph.minY))
                area.closeSubpath()
                ctx.saveGState()
                ctx.addPath(area); ctx.clip()
                let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [accent.copy(alpha: 0.42)!, accent.copy(alpha: 0)!] as CFArray, locations: [0, 1])!
                ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: graph.maxY), end: CGPoint(x: 0, y: graph.minY), options: [])
                ctx.restoreGState()
                let line = CGMutablePath(); line.addLines(between: pts)
                ctx.addPath(line); ctx.setStrokeColor(accent); ctx.setLineWidth(3); ctx.setLineJoin(.round); ctx.strokePath()
                if let last = pts.last {
                    ctx.setFillColor(.hex(0xFFFFFF)); ctx.fillEllipse(in: CGRect(x: last.x - 5, y: last.y - 5, width: 10, height: 10))
                }
            }
            images.append(bmp.image())
        }
        Bitmap.write(images: images, to: url, type: .gif, delays: Array(repeating: 1 / fps, count: images.count))
        if let preview = heroPreview {
            let picks = stride(from: 6, to: images.count, by: images.count / 8).prefix(8).map { images[$0] }
            let sheet = Bitmap(W * 2, H * 4)
            for (k, img) in picks.enumerated() {
                sheet.ctx.draw(img, in: CGRect(x: (k % 2) * W, y: (3 - k / 2) * H, width: W, height: H))
            }
            sheet.savePNG(preview)
        }
    }

    // MARK: - Pack GIF: everyone running at once

    static func pack(to url: URL) {
        let cols = 4, rows = (Species.all.count + cols - 1) / cols
        let cellW: CGFloat = 230, cellH: CGFloat = 150, pad: CGFloat = 14
        let W = Int(CGFloat(cols) * cellW + pad * CGFloat(cols + 1))
        let H = Int(CGFloat(rows) * cellH + pad * CGFloat(rows + 1))
        let bmp = Bitmap(W, H)
        let sprites = Species.all.map { RunnerSprite(species: $0) }
        let n = RunnerSprite.runFrameCount
        let strideRate = 1.6
        var images: [CGImage] = []
        for f in 0..<n {
            bmp.fill(night)
            for (i, sprite) in sprites.enumerated() {
                let c = i % cols, r = i / cols
                let x = cellX(c, row: r, cols: cols, count: sprites.count, cellW: cellW, pad: pad)
                let y = CGFloat(H) - pad - CGFloat(r + 1) * cellH - CGFloat(r) * pad
                let cell = CGRect(x: x, y: y, width: cellW, height: cellH)
                bmp.ctx.addPath(CGPath(roundedRect: cell, cornerWidth: 16, cornerHeight: 16, transform: nil))
                bmp.ctx.setFillColor(card); bmp.ctx.fillPath()
                let frame = sprite.run[(f + i * 5) % n]
                RunnerSprite.draw(frame, in: bmp.ctx, rect: CGRect(x: x + 14, y: y + 40, width: cellW - 28, height: cellH - 52),
                                  color: i == 0 ? coral : .hex(0xFFFFFF), faintAlpha: 0.38)
                bmp.text("\(sprite.species.name)", at: CGPoint(x: x + cellW / 2, y: y + 14), size: 17, weight: .semibold,
                         color: NSColor(white: 1, alpha: 0.85), align: .center)
            }
            images.append(bmp.image())
        }
        let delay = 1 / (strideRate * Double(n))
        Bitmap.write(images: images, to: url, type: .gif, delays: Array(repeating: delay, count: n))
    }

    static let trickNames: [Species.Trick: String] = [
        .zoomies: "zoomies!", .playBow: "play bow", .pounce: "mouse pounce", .binky: "binky", .rear: "rearing up",
        .loop: "loop-the-loop", .stretch: "big stretch", .leap: "flying leap", .spin: "chasing its tail", .buck: "bucking",
        .periscope: "periscope", .cheeks: "stuffing cheeks", .howl: "howling",
        .toboggan: "tobogganing", .flap: "flapping", .roar: "roaring", .barrelRoll: "loop-the-loop", .swoop: "swooping",
    ]
    static let napNames: [Species.NapStyle: String] = [
        .loaf: "loaf", .tailWrap: "tail-wrapped loaf", .curl: "curled in its tail", .sploot: "sploot",
        .chinDown: "chin on paws", .standing: "dozing standing up", .ball: "ball in the wheel",
    ]

    /// Left edge of grid cell `c` in row `row`; a short last row is centred.
    static func cellX(_ c: Int, row: Int, cols: Int, count: Int, cellW: CGFloat, pad: CGFloat) -> CGFloat {
        let inRow = min(cols, count - row * cols)
        return pad + CGFloat(c) * (cellW + pad) + CGFloat(cols - inRow) * (cellW + pad) / 2
    }

    /// A grid of dark cards, five across, each animal drawn by `frame(species, sprite, time)`.
    private static func grid(to url: URL, seconds: Double, fps: Double, caption: (Species, Double) -> String,
                             frame: (Species, RunnerSprite, Double) -> SpriteFrame) {
        let cols = 5, rows = (Species.all.count + cols - 1) / cols
        let cellW: CGFloat = 230, cellH: CGFloat = 160, pad: CGFloat = 14
        let W = Int(CGFloat(cols) * cellW + pad * CGFloat(cols + 1))
        let H = Int(CGFloat(rows) * cellH + pad * CGFloat(rows + 1))
        let bmp = Bitmap(W, H)
        let sprites = Species.all.map { RunnerSprite(species: $0) }
        let count = Int(seconds * fps)
        var images: [CGImage] = []
        for i in 0..<count {
            let time = Double(i) / fps
            bmp.fill(night)
            for (k, sprite) in sprites.enumerated() {
                let c = k % cols, r = k / cols
                let x = cellX(c, row: r, cols: cols, count: sprites.count, cellW: cellW, pad: pad)
                let y = CGFloat(H) - pad - CGFloat(r + 1) * cellH - CGFloat(r) * pad
                bmp.ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: cellW, height: cellH), cornerWidth: 16, cornerHeight: 16, transform: nil))
                bmp.ctx.setFillColor(card); bmp.ctx.fillPath()
                let s = sprite.species
                RunnerSprite.draw(frame(s, sprite, time), in: bmp.ctx, rect: CGRect(x: x + 12, y: y + 46, width: cellW - 24, height: cellH - 56),
                                  color: k == 0 ? coral : .hex(0xFFFFFF), faintAlpha: 0.38)
                bmp.text(s.name, at: CGPoint(x: x + cellW / 2, y: y + 24), size: 16, weight: .semibold,
                         color: NSColor(white: 1, alpha: 0.9), align: .center)
                bmp.text(caption(s, time), at: CGPoint(x: x + cellW / 2, y: y + 8), size: 12.5, weight: .medium,
                         color: NSColor(cgColor: coral)!.withAlphaComponent(0.95), align: .center)
            }
            images.append(bmp.image())
        }
        Bitmap.write(images: images, to: url, type: .gif, delays: Array(repeating: 1 / fps, count: images.count))
    }

    /// Every animal cycling through all of its quirky moves, with a little running in between.
    static func tricks(to url: URL) {
        let gap = 0.4
        /// The move playing at `time` for `s`, and how far into it, or nil while running.
        func moment(_ s: Species, _ time: Double) -> (Species.Trick, Double)? {
            var t = time
            for kind in s.tricks {
                t -= gap
                if t < 0 { return nil }
                let d = RunnerRenderer.trickDuration(kind)
                if t < d { return (kind, t / d) }
                t -= d
            }
            return nil
        }
        let longest = Species.all.map { s in s.tricks.reduce(gap) { $0 + gap + RunnerRenderer.trickDuration($1) } }.max() ?? 6
        grid(to: url, seconds: longest, fps: 14, caption: { s, time in
            moment(s, time).map { trickNames[$0.0] ?? "" } ?? "running"
        }) { s, sprite, time in
            let n = Double(RunnerSprite.runFrameCount)
            if let (kind, progress) = moment(s, time) {
                if let frames = sprite.tricks[kind] {
                    return frames[min(frames.count - 1, Int(progress * Double(frames.count)))]
                }
                let phase = (time * 3.6 * s.paceBoost).truncatingRemainder(dividingBy: 1) // zoomies
                return sprite.turbo[Int(phase * n) % sprite.turbo.count]
            }
            let phase = (time * 1.5 * s.paceBoost).truncatingRemainder(dividingBy: 1)
            return sprite.run[Int(phase * n) % sprite.run.count]
        }
    }

    /// Every animal asleep, breathing, its own way.
    static func naps(to url: URL) {
        grid(to: url, seconds: 2.5, fps: 12, caption: { s, _ in napNames[s.napStyle] ?? "" }) { _, sprite, time in
            sprite.nap[Int(time / 2.5 * Double(sprite.nap.count)) % sprite.nap.count]
        }
    }

    /// One animal on the website's card colour, one stride, looping.
    static func runnerGIF(_ s: Species, to url: URL) {
        let sprite = RunnerSprite(species: s)
        let bmp = Bitmap(248, 144)
        let n = RunnerSprite.runFrameCount
        var images: [CGImage] = []
        for f in 0..<n {
            bmp.fill(card)
            RunnerSprite.draw(sprite.run[f], in: bmp.ctx, rect: bmp.rect.insetBy(dx: 8, dy: 8), color: .hex(0xFFFFFF), faintAlpha: 0.38)
            images.append(bmp.image())
        }
        Bitmap.write(images: images, to: url, type: .gif, delays: Array(repeating: 1 / (1.6 * Double(n)), count: n))
    }
}
