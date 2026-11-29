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
            let frames = zoom ? [sprite.run[0], sprite.run[3], sprite.run[6], sprite.run[9], sprite.nap[2]]
                              : sprite.run + [sprite.turbo[3], sprite.nap[0], sprite.nap[6]]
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
                RunnerSprite.draw(sprite.run[f], in: bmp.ctx, rect: rect.insetBy(dx: 6, dy: 6), color: ink)
            }
            bmp.text(species.name, at: CGPoint(x: 10, y: y + cell.height - 24), size: 16, weight: .semibold, color: .darkGray)
        }
        bmp.savePNG(url)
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
            let trick = sprite.trick.isEmpty ? [sprite.turbo[1], sprite.turbo[4], sprite.turbo[7], sprite.turbo[10], sprite.turbo[11]]
                : [2, 6, 10, 13, 17].map { sprite.trick[$0 * n / 20] }
            let frames = trick + [sprite.turbo[3], sprite.nap[4]]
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
                    let frame = f == 9 ? sprite.nap[2] : f == 6 && !sprite.trick.isEmpty ? sprite.trick[8] : sprite.run[f]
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

        // CPU meter along the bottom
        let track = CGRect(x: tile.minX + 150 * s, y: tile.minY + 150 * s, width: 524 * s, height: 44 * s)
        ctx.addPath(CGPath(roundedRect: track, cornerWidth: 22 * s, cornerHeight: 22 * s, transform: nil))
        ctx.setFillColor(.hex(0xFFFFFF, 0.28)); ctx.fillPath()
        let fill = CGRect(x: track.minX, y: track.minY, width: track.width * 0.72, height: track.height)
        ctx.addPath(CGPath(roundedRect: fill, cornerWidth: 22 * s, cornerHeight: 22 * s, transform: nil))
        ctx.setFillColor(.hex(0xFFFFFF, 0.95)); ctx.fillPath()

        // The cat, mid-sprint with speed lines
        let sprite = RunnerSprite(species: .cat)
        let runner = CGRect(x: tile.minX + 40 * s, y: tile.minY + 222 * s, width: 744 * s, height: 432 * s)
        RunnerSprite.draw(sprite.turbo[3], in: ctx, rect: runner, color: .hex(0xFFFFFF), faintAlpha: 0.55, accentAlpha: 0.85)
        ctx.restoreGState()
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
        RunnerSprite.draw(cat.run[4], in: ctx, rect: CGRect(x: 900, y: 640 - barH + 9, width: 80, height: 46), color: .hex(0xFFFFFF))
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
        let pick: [(Species, Int)] = [(.horse, 2), (.wolf, 8), (.dog, 7), (.fox, 4), (.cat, 9), (.bunny, 3), (.corgi, 6),
                                      (.cheetah, 1), (.hamster, 5)]
        let w: CGFloat = 1160 / CGFloat(pick.count)
        for (i, (s, f)) in pick.enumerated() {
            let sprite = RunnerSprite(species: s)
            let rect = CGRect(x: 60 + CGFloat(i) * w, y: ground - 2, width: w, height: w * RunnerSprite.canvas.height / RunnerSprite.canvas.width)
            let color: CGColor = s.id == Species.cat.id ? coral : .hex(0xFFFFFF, 0.92)
            RunnerSprite.draw(sprite.run[f], in: ctx, rect: rect, color: color, faintAlpha: 0.4)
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

    struct Scene { let species: Species; let metric: String; let from: Double; let to: Double }

    static func hero(to url: URL) {
        let W = 960, H = 300
        let fps = 20.0, perScene = 1.3
        let scenes = [
            Scene(species: .cat, metric: "CPU", from: 0.12, to: 0.42),
            Scene(species: .dog, metric: "CPU", from: 0.42, to: 0.74),
            Scene(species: .cheetah, metric: "CPU", from: 0.86, to: 1.0),
            Scene(species: .fox, metric: "GPU", from: 0.7, to: 0.55),
            Scene(species: .wolf, metric: "Memory", from: 0.55, to: 0.68),
            Scene(species: .bunny, metric: "Network", from: 0.5, to: 0.32),
            Scene(species: .corgi, metric: "Disk", from: 0.48, to: 0.66),
            Scene(species: .cat, metric: "CPU", from: 0.03, to: 0.02),
        ]
        let sprites = Dictionary(uniqueKeysWithValues: Species.all.map { ($0.id, RunnerSprite(species: $0)) })
        let frameCount = Int(Double(scenes.count) * perScene * fps)
        var images: [CGImage] = []
        var phase = 0.0, napPhase = 0.0
        let bmp = Bitmap(W, H)
        let scale: CGFloat = 3.6 // menu bar zoom: 1pt = 3.6px
        let barH = 24 * scale

        for i in 0..<frameCount {
            let t = Double(i) / fps
            let si = min(scenes.count - 1, Int(t / perScene))
            let scene = scenes[si]
            let local = (t - Double(si) * perScene) / perScene
            let ease = local * local * (3 - 2 * local)
            let load = scene.from + (scene.to - scene.from) * ease
            let napping = si == scenes.count - 1 && local > 0.25
            let sprite = sprites[scene.species.id]!
            let rate = Animator.strideRate(load: load)
            phase = (phase + rate / fps).truncatingRemainder(dividingBy: 1)
            napPhase = (napPhase + 0.4 / fps).truncatingRemainder(dividingBy: 1)
            let frames = napping ? sprite.nap : load > 0.75 ? sprite.turbo : sprite.run
            let p = napping ? napPhase : phase
            let frame = frames[min(frames.count - 1, Int(p * Double(frames.count)))]

            backdrop(bmp)
            let ctx = bmp.ctx
            // menu bar
            bmp.fill(.hex(0x000000, 0.32), CGRect(x: 0, y: CGFloat(H) - barH, width: CGFloat(W), height: barH))
            bmp.fill(.hex(0xFFFFFF, 0.1), CGRect(x: 0, y: CGFloat(H) - barH, width: CGFloat(W), height: 1))
            let midY = CGFloat(H) - barH / 2
            // right side: clock, battery, then our runner
            bmp.text("Sun 9:41", at: CGPoint(x: CGFloat(W) - 26, y: midY - 15), size: 13 * scale, weight: .medium, color: .white, align: .right)
            let battery = CGRect(x: CGFloat(W) - 330, y: midY - 5.5 * scale, width: 24 * scale, height: 11 * scale)
            ctx.addPath(CGPath(roundedRect: battery, cornerWidth: 3 * scale, cornerHeight: 3 * scale, transform: nil))
            ctx.setStrokeColor(.hex(0xFFFFFF, 0.75)); ctx.setLineWidth(1.1 * scale); ctx.strokePath()
            bmp.fill(.hex(0xFFFFFF, 0.9), battery.insetBy(dx: 2 * scale, dy: 2 * scale).divided(atDistance: 14 * scale, from: .minXEdge).slice)
            let label = scene.metric == "Network" ? Format.rate(load * 9_000_000, compact: true)
                : scene.metric == "Disk" ? Format.rate(load * 60_000_000, compact: true) : Format.percent(load)
            let labelX = battery.minX - 26
            bmp.text(label, at: CGPoint(x: labelX, y: midY - 15), size: 13 * scale, weight: .regular, color: .white, mono: true, align: .right)
            let runnerW = RunnerSprite.canvas.width * scale, runnerH = RunnerSprite.canvas.height * scale
            let runnerRect = CGRect(x: labelX - 4 * 13 * scale * 0.62 - runnerW - 4, y: midY - runnerH / 2, width: runnerW, height: runnerH)
            RunnerSprite.draw(frame, in: ctx, rect: runnerRect, color: .hex(0xFFFFFF))
            // a hint of other menu extras on the left
            for k in 0..<3 {
                let r = CGRect(x: 40 + CGFloat(k) * 70, y: midY - 6 * scale, width: 12 * scale, height: 12 * scale)
                ctx.addPath(CGPath(roundedRect: r, cornerWidth: 3 * scale, cornerHeight: 3 * scale, transform: nil))
                ctx.setFillColor(.hex(0xFFFFFF, 0.16)); ctx.fillPath()
            }
            // highlight ring around the runner
            let ring = runnerRect.insetBy(dx: -10, dy: -6)
            ctx.addPath(CGPath(roundedRect: ring, cornerWidth: 14, cornerHeight: 14, transform: nil))
            ctx.setStrokeColor(CGColor.hex(0xFF6E4A, 0.9)); ctx.setLineWidth(3); ctx.strokePath()

            // Caption block
            let name = napping ? "\(scene.species.name) is napping" : scene.species.name
            bmp.text(name, at: CGPoint(x: 56, y: 120), size: 34, weight: .bold, color: .white)
            bmp.text("\(scene.metric) \(label)", at: CGPoint(x: 56, y: 70), size: 26, weight: .semibold,
                     color: NSColor(cgColor: coral)!, mono: true)
            let track = CGRect(x: 56, y: 40, width: 300, height: 12)
            ctx.addPath(CGPath(roundedRect: track, cornerWidth: 6, cornerHeight: 6, transform: nil))
            ctx.setFillColor(.hex(0xFFFFFF, 0.14)); ctx.fillPath()
            let fill = CGRect(x: track.minX, y: track.minY, width: max(12, track.width * load), height: track.height)
            ctx.addPath(CGPath(roundedRect: fill, cornerWidth: 6, cornerHeight: 6, transform: nil))
            ctx.setFillColor(load > 0.75 ? pink : coral); ctx.fillPath()

            // Big runner
            let big = CGRect(x: 420, y: 26, width: 480, height: 166)
            bmp.fill(.hex(0xFFFFFF, 0.12), CGRect(x: 440, y: 31, width: 460, height: 2))
            RunnerSprite.draw(frame, in: ctx, rect: big, color: .hex(0xFFFFFF), faintAlpha: 0.38)

            images.append(bmp.image())
        }
        Bitmap.write(images: images, to: url, type: .gif, delays: Array(repeating: 1 / fps, count: images.count))
    }

    // MARK: - Pack GIF: everyone running at once

    static func pack(to url: URL) {
        let cols = 5, rows = (Species.all.count + cols - 1) / cols
        let cellW: CGFloat = 200, cellH: CGFloat = 140, pad: CGFloat = 14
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
