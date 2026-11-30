import Accelerate
import CoreGraphics
import Foundation
#if canImport(AppKit)
import AppKit
#endif

/// All frames of one animal, fitted into the menu bar canvas.
public final class RunnerSprite {
    /// Canvas in points. 18pt tall fits every menu bar, notch or not.
    public static let canvas = CGSize(width: 31, height: 18)
    /// Frames per stride, per breath and per trick: enough for smooth motion even at a slow trot.
    public static let runFrameCount = 24
    public static let napFrameCount = 24
    public static let trickFrameCount = 32

    public let species: Species
    public let run: [SpriteFrame]
    /// Run frames with speed lines, used under heavy load.
    public let turbo: [SpriteFrame]
    public let nap: [SpriteFrame]
    /// Frames for each of the species' frame-based tricks (zoomies are a speed burst, no frames).
    public let tricks: [Species.Trick: [SpriteFrame]]
    /// The signature trick's frames.
    public var trick: [SpriteFrame] { tricks[species.trick] ?? [] }

    /// The animal standing still, at the same scale as its run (the animal picker).
    public static func standing(_ s: Species) -> SpriteFrame { Rig.standing(s) ?? RunnerSprite(species: s).run(at: 0) }

    /// The frame nearest to `phase` (0…1) of the stride, breath or trick, whatever the frame count.
    public func run(at phase: Double) -> SpriteFrame { Self.pick(run, phase) }
    public func turbo(at phase: Double) -> SpriteFrame { Self.pick(turbo, phase) }
    public func nap(at phase: Double) -> SpriteFrame { Self.pick(nap, phase) }
    public func trick(at phase: Double) -> SpriteFrame? { trick.isEmpty ? nil : Self.pick(trick, phase) }
    private static func pick(_ frames: [SpriteFrame], _ phase: Double) -> SpriteFrame {
        frames[Int(((phase - floor(phase)) * Double(frames.count)).rounded(.down)) % frames.count]
    }

    /// Stride length of the everyday run (0.5 = easy lope, 1 = flat out); turbo runs flat out.
    public static let runStride: CGFloat = 0.8

    public init(species: Species) {
        self.species = species
        let n = Self.runFrameCount
        let rigged = Rig.supports(species)
        let rawRun = (0..<n).map { RunnerRenderer.run(species, t: CGFloat($0) / CGFloat(n)) }
        let rawNap = (0..<Self.napFrameCount).map { RunnerRenderer.nap(species, t: CGFloat($0) / CGFloat(Self.napFrameCount)) }

        // Fit the whole stride (not each frame) so the animal never jitters in size.
        let box = rawRun.reduce(CGRect.null) { $0.union($1.bounds) }
        let reserve: CGFloat = 3.6, right: CGFloat = 0.4, ground: CGFloat = 0.35, top: CGFloat = 0.25
        let availW = Self.canvas.width - reserve - right
        let availH = Self.canvas.height - ground - top
        let scale = min(availW / box.width, availH / box.height)
        let x0 = reserve + (availW - box.width * scale) / 2
        let fit = CGAffineTransform(translationX: x0, y: ground)
            .scaledBy(x: scale, y: scale)
            .translatedBy(x: -box.minX, y: -box.minY)

        // The stride comes from the rig (Runner set 2.0); naps and tricks still use the
        // pose renderer, fitted to its own stride so they keep their size.
        run = rigged ? Rig.frames(species, count: n, amp: Self.runStride) : rawRun.map { $0.transformed(fit) }

        // Naps can be longer than strides (head on paws); nudge them back inside if needed.
        let napBox = rawNap.reduce(CGRect.null) { $0.union($1.bounds.applying(fit)) }
        let overflow = max(0, napBox.maxX - (Self.canvas.width - right))
        let napFit = fit.concatenating(CGAffineTransform(translationX: -overflow, y: 0))

        // Sleepy z's drift up from the head, kept inside the canvas. Rigged sleepers lie down on
        // the rig, at the same scale as their run.
        let rigNaps = rigged && Rig.supportsNap(species) ? Rig.naps(species, count: Self.napFrameCount) : []
        nap = rawNap.enumerated().map { i, raw in
            var f = rigNaps.isEmpty ? raw.transformed(napFit) : rigNaps[i]
            let t = CGFloat(i) / CGFloat(Self.napFrameCount)
            let ceiling = Self.canvas.height - 0.4
            for k in 0..<3 {
                let p = (t + CGFloat(k) / 3).truncatingRemainder(dividingBy: 1)
                guard p < 0.9 else { continue }
                let size = 1.1 + p * 1.5
                var start = f.anchor + CGPoint(x: -1.4, y: 0.6)
                start.y = min(start.y, ceiling - 4.4) // tall sleepers: z's float beside the head
                let rise = max(0, min(p * 6, ceiling - size - start.y))
                let o = CGPoint(x: start.x - p * 6.5, y: start.y + rise)
                let z = [o + CGPoint(x: 0, y: size), o + CGPoint(x: size, y: size), o, o + CGPoint(x: size, y: 0)]
                f.accents.append(Geo.stroke(z, width: 0.5 + p * 0.15))
            }
            return f
        }

        // Tricks can leap higher or rear taller than a stride; shrink them around the ground
        // point just enough to stay inside the canvas.
        var rawTricks: [Species.Trick: [SpriteFrame]] = [:]
        for kind in species.tricks {
            let frames = (0..<Self.trickFrameCount).compactMap {
                RunnerRenderer.trick(species, kind, t: CGFloat($0) / CGFloat(Self.trickFrameCount))
            }
            if !frames.isEmpty { rawTricks[kind] = frames }
        }
        // One fit for all tricks, so the animal stays the same size whichever it does.
        let rawTrick = rawTricks.values.flatMap { $0 }
        let trickBox = rawTrick.reduce(CGRect.null) { $0.union($1.extent.applying(fit)) }
        var trickFit = fit
        if !trickBox.isNull {
            let maxW = Self.canvas.width - 0.6, maxH = Self.canvas.height - ground - top
            // Size by the full height, including anything that dips below the ground (a loop),
            // since that part gets lifted back up afterwards.
            let k = min(1, maxW / trickBox.width, maxH / (trickBox.maxY - min(trickBox.minY, ground)))
            let cx = min(max(trickBox.midX, trickBox.width * k / 2 + 0.3), Self.canvas.width - trickBox.width * k / 2 - 0.3)
            trickFit = fit.concatenating(
                CGAffineTransform(translationX: cx, y: ground).scaledBy(x: k, y: k).translatedBy(x: -trickBox.midX, y: -ground))
        }
        // Nothing may sink below the ground line either.
        let sunk = ground - rawTrick.reduce(CGRect.null) { $0.union($1.bounds.applying(trickFit)) }.minY
        if sunk > 0 { trickFit = trickFit.concatenating(CGAffineTransform(translationX: 0, y: sunk)) }
        // Rigged animals do their tricks on the rig (falling back to the pose renderer per trick).
        let rigTricks = rigged ? Rig.tricks(species, count: Self.trickFrameCount) : [:]
        tricks = rawTricks.mapValues { $0.map { $0.transformed(trickFit) } }.merging(rigTricks) { $1 }

        // Turbo: the rig at full stride with speed lines sliding past.
        if rigged {
            turbo = Rig.frames(species, count: n, amp: 1, lines: true)
            return
        }
        // Speed lines trail behind the animal at hip height; fast frames add quirks like panting.
        let h = box.height * scale
        let fast = (0..<n).map { RunnerRenderer.run(species, t: CGFloat($0) / CGFloat(n), fast: true).transformed(fit) }
        turbo = fast.enumerated().map { i, frame in
            var f = frame
            for (k, level) in [CGFloat(0.38), 0.56, 0.72].enumerated() {
                let jitter = CGFloat((i + k * 2) % 3) * 0.45
                let len: CGFloat = [2.4, 3.2, 2.0][k]
                let endX = x0 - 0.2 - jitter
                let y = ground + h * level
                f.accents.append(Geo.capsule(CGPoint(x: endX - len, y: y), 0.28, CGPoint(x: endX, y: y), 0.36))
            }
            return f
        }
    }

    // MARK: Drawing

    /// Radius, in canvas units, of the fillets that blend body parts into one silhouette.
    public static var fillet: CGFloat = 0.36
    /// Opacity of a rigged runner's far side, and of its markings.
    public static var farAlpha: CGFloat = 0.42
    public static var toneAlpha: CGFloat = 0.4

    /// Draws `frame` scaled into `rect`, keeping aspect ratio.
    ///
    /// Each layer is rendered as one smoothed silhouette rather than a pile of shapes: the parts
    /// are filled into a supersampled mask, blurred and re-thresholded (a morphological closing),
    /// and the result is merged with the original so creases fill in while thin details survive.
    /// Far legs and ears are part of the same solid silhouette. `faintAlpha` is the opacity of
    /// props (the hamster wheel).
    public static func draw(_ frame: SpriteFrame, in ctx: CGContext, rect: CGRect, color: CGColor,
                            flip: Bool = false, faintAlpha: CGFloat = 0.45, accentAlpha: CGFloat = 0.8) {
        ctx.saveGState()
        let device = ctx.userSpaceToDeviceSpaceTransform
        let deviceScale = max(1, hypot(device.a, device.b))
        let s = min(rect.width / canvas.width, rect.height / canvas.height)
        ctx.translateBy(x: rect.minX + (rect.width - canvas.width * s) / 2,
                        y: rect.minY + (rect.height - canvas.height * s) / 2)
        ctx.scaleBy(x: s, y: s)
        if flip {
            ctx.translateBy(x: canvas.width, y: 0)
            ctx.scaleBy(x: -1, y: 1)
        }
        let area = CGRect(origin: .zero, size: canvas)
        let pxPerUnit = s * deviceScale
        let opaque = color.copy(alpha: 1) ?? color
        ctx.interpolationQuality = .high
        ctx.setAlpha(color.alpha)
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)

        func paint(_ paths: [CGPath], alpha: CGFloat) {
            guard let mask = silhouette(paths, pxPerUnit: pxPerUnit) else { return }
            ctx.saveGState()
            ctx.setAlpha(alpha)
            ctx.clip(to: area, mask: mask)
            ctx.setFillColor(opaque)
            ctx.fill(area)
            ctx.restoreGState()
        }

        // Props (the hamster wheel) behind, then the whole animal as one solid silhouette, far
        // legs included, like a classic running-animal silhouette.
        if !frame.props.isEmpty {
            ctx.setAlpha(faintAlpha)
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            ctx.setFillColor(opaque)
            for p in frame.props { ctx.addPath(p); ctx.fillPath() }
            ctx.endTransparencyLayer()
            ctx.setAlpha(1)
        }
        // A rigged runner's far side: one faint layer, so overlapping legs don't double up.
        if !frame.far.isEmpty {
            ctx.setAlpha(farAlpha)
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            ctx.setFillColor(opaque)
            for p in frame.far { ctx.addPath(p); ctx.fillPath() }
            ctx.endTransparencyLayer()
            ctx.setAlpha(1)
        }
        paint(frame.faint + frame.solid, alpha: 1)
        ctx.setFillColor(opaque)
        for p in frame.fur { ctx.addPath(p); ctx.fillPath() }

        ctx.setBlendMode(.clear)
        for p in frame.holes { ctx.addPath(p); ctx.fillPath() }
        ctx.setBlendMode(.normal)

        // Markings refill their cut-outs at a lower opacity; then crisp details on top.
        if !frame.tone.isEmpty {
            ctx.setAlpha(toneAlpha)
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            ctx.setFillColor(opaque)
            for p in frame.tone { ctx.addPath(p); ctx.fillPath() }
            ctx.endTransparencyLayer()
            ctx.setAlpha(1)
        }
        ctx.setFillColor(opaque)
        for p in frame.top { ctx.addPath(p); ctx.fillPath() }

        ctx.setAlpha(accentAlpha)
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.setFillColor(opaque)
        for p in frame.accents { ctx.addPath(p); ctx.fillPath() }
        ctx.endTransparencyLayer()

        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }

    /// A grayscale mask of `paths` (in canvas units) at `pxPerUnit`, with creases filled in.
    static func silhouette(_ paths: [CGPath], pxPerUnit: CGFloat) -> CGImage? {
        guard !paths.isEmpty, pxPerUnit > 0 else { return nil }
        let targetW = canvas.width * pxPerUnit, targetH = canvas.height * pxPerUnit
        // Supersample (up to 4×) so the closing can be antialiased on the way back down.
        let ss = max(1, min(4, (4_000_000 / max(1, targetW * targetH)).squareRoot()))
        let k = pxPerUnit * ss
        let W = Int((canvas.width * k).rounded(.up)), H = Int((canvas.height * k).rounded(.up))
        let rowBytes = (W + 15) & ~15
        let gray = CGColorSpaceCreateDeviceGray()
        guard let big = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: rowBytes,
                                  space: gray, bitmapInfo: CGImageAlphaInfo.none.rawValue),
              let data = big.data else { return nil }
        big.scaleBy(x: k, y: k)
        big.setFillColor(gray: 1, alpha: 1)
        for p in paths { big.addPath(p); big.fillPath() }

        let radius = Int((fillet * k).rounded())
        if radius >= 1 { close(data, width: W, height: H, rowBytes: rowBytes, radius: radius) }

        guard let hi = big.makeImage() else { return nil }
        guard ss > 1.01 else { return hi }
        let w = Int(targetW.rounded(.up)), h = Int(targetH.rounded(.up))
        guard let small = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                    space: gray, bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return hi }
        small.interpolationQuality = .high
        small.draw(hi, in: CGRect(x: 0, y: 0, width: w, height: h))
        return small.makeImage()
    }

    /// In place: result = max(original, threshold(blur(original))). Fills concave creases where
    /// parts meet without eroding thin parts or tips.
    private static func close(_ data: UnsafeMutableRawPointer, width W: Int, height H: Int, rowBytes: Int, radius: Int) {
        let count = rowBytes * H
        let a = UnsafeMutableRawPointer.allocate(byteCount: count, alignment: 16)
        let b = UnsafeMutableRawPointer.allocate(byteCount: count, alignment: 16)
        defer { a.deallocate(); b.deallocate() }
        var src = vImage_Buffer(data: data, height: vImagePixelCount(H), width: vImagePixelCount(W), rowBytes: rowBytes)
        var tmp = vImage_Buffer(data: a, height: vImagePixelCount(H), width: vImagePixelCount(W), rowBytes: rowBytes)
        var out = vImage_Buffer(data: b, height: vImagePixelCount(H), width: vImagePixelCount(W), rowBytes: rowBytes)
        let kernel = UInt32(radius * 2 + 1)
        let flags = vImage_Flags(kvImageEdgeExtend)
        vImageTentConvolve_Planar8(&src, &tmp, nil, 0, 0, kernel, kernel, 0, flags)
        vImageTentConvolve_Planar8(&tmp, &out, nil, 0, 0, kernel, kernel, 0, flags)
        // Soft threshold just below 50% (a hair of dilation), then keep the brighter of the two.
        var lut = [UInt8](repeating: 0, count: 256)
        for i in 0..<256 { lut[i] = UInt8(max(0, min(255, (Double(i) - 112) * 255 / 28 + 0))) }
        let o = data.assumingMemoryBound(to: UInt8.self)
        let blurred = b.assumingMemoryBound(to: UInt8.self)
        for i in 0..<count {
            let v = lut[Int(blurred[i])]
            if v > o[i] { o[i] = v }
        }
    }

    /// A pre-rasterized frame for swapping into a CALayer (`scale` = pixels per point).
    public static func cgImage(_ frame: SpriteFrame, height: CGFloat = 18, scale: CGFloat = 2,
                               color: CGColor, flip: Bool = false) -> CGImage? {
        let w = Int((canvas.width * height / canvas.height).rounded(.up) * scale), h = Int(height * scale)
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        draw(frame, in: ctx, rect: CGRect(x: 0, y: 0, width: w, height: h), color: color, flip: flip)
        return ctx.makeImage()
    }

    #if canImport(AppKit)
    /// A resolution-independent image of `frame`. Template images adapt to light/dark menu bars.
    public static func image(_ frame: SpriteFrame, height: CGFloat = 18, color: NSColor = .black,
                             template: Bool = true, flip: Bool = false) -> NSImage {
        let size = NSSize(width: (canvas.width * height / canvas.height).rounded(.up), height: height)
        let image = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            draw(frame, in: ctx, rect: rect, color: color.cgColor, flip: flip)
            return true
        }
        image.isTemplate = template
        return image
    }

    /// Like `image`, but rasterized once at 1× and 2× so showing it is a cheap blit.
    /// This is what the menu bar uses: redraws cost almost nothing.
    public static func bitmapImage(_ frame: SpriteFrame, height: CGFloat = 18, color: NSColor = .black,
                                   template: Bool = true, flip: Bool = false) -> NSImage {
        let size = NSSize(width: (canvas.width * height / canvas.height).rounded(.up), height: height)
        let image = NSImage(size: size)
        for scale in [1, 2] {
            guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale,
                                             pixelsHigh: Int(size.height) * scale, bitsPerSample: 8, samplesPerPixel: 4,
                                             hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                             bytesPerRow: 0, bitsPerPixel: 0),
                  let ctx = NSGraphicsContext(bitmapImageRep: rep) else { continue }
            rep.size = size
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = ctx
            draw(frame, in: ctx.cgContext, rect: CGRect(origin: .zero, size: CGSize(width: size.width * CGFloat(scale), height: size.height * CGFloat(scale))),
                 color: color.cgColor, flip: flip)
            NSGraphicsContext.restoreGraphicsState()
            image.addRepresentation(rep)
        }
        image.isTemplate = template
        return image
    }
    #endif
}
