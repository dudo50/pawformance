import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Offscreen RGBA canvas with PNG and animated GIF output.
final class Bitmap {
    let ctx: CGContext
    let width: Int, height: Int

    init(_ width: Int, _ height: Int) {
        self.width = width
        self.height = height
        ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high
    }

    var rect: CGRect { CGRect(x: 0, y: 0, width: width, height: height) }

    func clear() { ctx.clear(rect) }

    func fill(_ color: CGColor, _ r: CGRect? = nil) {
        ctx.setFillColor(color)
        ctx.fill(r ?? rect)
    }

    func image() -> CGImage { ctx.makeImage()! }

    /// Runs AppKit text drawing against this bitmap.
    func withAppKit(_ body: () -> Void) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        body()
        NSGraphicsContext.restoreGraphicsState()
    }

    /// Draws text with its baseline-left at `at`. Returns the drawn width.
    @discardableResult
    func text(_ s: String, at: CGPoint, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor,
              mono: Bool = false, align: NSTextAlignment = .left, kern: CGFloat = 0) -> CGFloat {
        let font = mono ? NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
                        : NSFont.systemFont(ofSize: size, weight: weight)
        let str = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color, .kern: kern])
        let w = str.size().width
        var x = at.x
        if align == .center { x -= w / 2 } else if align == .right { x -= w }
        withAppKit { str.draw(at: CGPoint(x: x, y: at.y + font.descender)) }
        return w
    }

    func savePNG(_ url: URL) {
        Self.write(images: [image()], to: url, type: .png, delays: [])
    }

    static func write(images: [CGImage], to url: URL, type: UTType, delays: [Double]) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, images.count, nil) else {
            fatalError("cannot write \(url.path)")
        }
        if type == .gif {
            CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        }
        for (i, img) in images.enumerated() {
            let props: CFDictionary? = type == .gif
                ? [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delays[i],
                                                   kCGImagePropertyGIFUnclampedDelayTime: delays[i]]] as CFDictionary
                : nil
            CGImageDestinationAddImage(dest, img, props)
        }
        guard CGImageDestinationFinalize(dest) else { fatalError("failed to finalize \(url.path)") }
        let bytes = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
        print(String(format: "  wrote %@ (%.0f KB)", url.lastPathComponent, Double(bytes) / 1024))
    }
}

extension CGColor {
    static func hex(_ v: UInt32, _ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                blue: CGFloat(v & 0xFF) / 255, alpha: a)
    }
}

extension NSColor {
    static func hex(_ v: UInt32, _ a: CGFloat = 1) -> NSColor { NSColor(cgColor: .hex(v, a))! }
}
