import AppKit

/// The summary shown while the pointer rests on the pet: a small tooltip-style panel pinned just
/// under the menu bar item.
///
/// It stands in for AppKit's tooltip. AppKit can miss the pointer leaving the menu bar when it
/// moves on quickly, keeps counting it as hovering, and opens the tooltip wherever the pointer has
/// got to by then: over other apps, in the middle of the screen. Here the pointer's real position
/// is checked before the panel opens and ten times a second while the pointer is on the pet, the
/// panel is placed under the item rather than at the pointer, and nothing runs once it leaves.
final class HoverSummary: NSObject {
    /// The text, asked for when the panel opens and again for each new sample while it's open.
    var text: () -> String = { "" }
    /// While this is true (the popover is open) the summary stays hidden.
    var isBlocked: () -> Bool = { false }

    private weak var view: NSView?
    private var panel: NSPanel?
    private let label = NSTextField(wrappingLabelWithString: "")
    private var watch: Timer?
    private var hoverStart: CFTimeInterval = 0
    /// Set by a click: no summary until the pointer has left the pet.
    private var dismissed = false

    private static let maxWidth: CGFloat = 300, radius: CGFloat = 6, gap: CGFloat = 4
    private static let inset = NSSize(width: 7, height: 4)
    /// AppKit's own tooltip delay, which people can change with the NSInitialToolTipDelay default (ms).
    private static var delay: TimeInterval {
        let ms = UserDefaults.standard.double(forKey: "NSInitialToolTipDelay")
        return ms > 0 ? ms / 1000 : 0.8
    }

    init(view: NSView) {
        self.view = view
        super.init()
        view.addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                            owner: self, userInfo: nil))
    }

    @objc(mouseEntered:) func mouseEntered(with event: NSEvent) {
        guard watch == nil else { return }
        hoverStart = CACurrentMediaTime()
        let t = Timer(timeInterval: 0.1, target: self, selector: #selector(check), userInfo: nil, repeats: true)
        t.tolerance = 0.02
        RunLoop.main.add(t, forMode: .common)
        watch = t
    }

    @objc(mouseExited:) func mouseExited(with event: NSEvent) { stop() }

    /// Hides the summary until the pointer leaves the pet and comes back (after a click).
    func dismiss() {
        dismissed = true
        panel?.orderOut(nil)
    }

    /// Hides the summary and stops watching the pointer.
    func stop() {
        watch?.invalidate()
        watch = nil
        dismissed = false
        panel?.orderOut(nil)
    }

    /// Puts fresh numbers in the summary if it's open.
    func refresh() {
        guard let panel, panel.isVisible else { return }
        let text = text()
        guard text != label.stringValue else { return }
        label.stringValue = text
        place(panel, x: panel.frame.minX)
    }

    @objc private func check() {
        guard pointerIsOnItem() else { stop(); return }
        if dismissed || isBlocked() {
            panel?.orderOut(nil)
        } else if panel?.isVisible != true, CACurrentMediaTime() - hoverStart >= Self.delay {
            show()
        }
    }

    /// Asks where the pointer is rather than trusting entered/exited events, which can be missed.
    private func pointerIsOnItem() -> Bool {
        guard let window = view?.window, window.isVisible else { return false }
        let p = NSEvent.mouseLocation, f = window.frame
        return p.x >= f.minX && p.x <= f.maxX && p.y >= f.minY && p.y <= f.maxY // inclusive: the pointer can sit on the screen's top edge
    }

    private func show() {
        guard let item = view?.window?.frame else { return }
        let panel = self.panel ?? makePanel()
        self.panel = panel
        label.stringValue = text()
        place(panel, x: min(max(NSEvent.mouseLocation.x, item.minX), item.maxX)) // under the pointer, like a tooltip
        panel.orderFrontRegardless()
        panel.invalidateShadow()
    }

    /// Sizes the panel to the text and hangs it just under the menu bar item, kept on screen.
    private func place(_ panel: NSPanel, x: CGFloat) {
        guard let window = view?.window, let cell = label.cell else { return }
        let fit = cell.cellSize(forBounds: NSRect(x: 0, y: 0, width: Self.maxWidth, height: .greatestFiniteMagnitude))
        let text = NSSize(width: ceil(fit.width), height: ceil(fit.height))
        label.frame = NSRect(origin: NSPoint(x: Self.inset.width, y: Self.inset.height), size: text)
        let size = NSSize(width: text.width + 2 * Self.inset.width, height: text.height + 2 * Self.inset.height)
        let screen = (window.screen ?? NSScreen.main)?.frame ?? window.frame
        let left = min(max(x, screen.minX + Self.gap), screen.maxX - size.width - Self.gap)
        panel.setFrame(NSRect(x: left, y: window.frame.minY - Self.gap - size.height, width: size.width, height: size.height),
                       display: true)
        panel.invalidateShadow()
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 100, height: 20),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = .popUpMenu
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle, .transient]

        let background = NSVisualEffectView(frame: panel.contentLayoutRect)
        background.material = .toolTip
        background.state = .active
        background.blendingMode = .behindWindow
        background.maskImage = Self.roundedMask
        label.font = .monospacedDigitSystemFont(ofSize: NSFont.toolTipsFont(ofSize: 0).pointSize, weight: .regular)
        label.textColor = .labelColor
        label.isSelectable = false
        background.addSubview(label)
        let outline = Outline(frame: background.bounds)
        outline.autoresizingMask = [.width, .height]
        background.addSubview(outline)
        panel.contentView = background
        return panel
    }

    private static let roundedMask: NSImage = {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }()

    /// The hairline edge macOS draws around tooltips, in the colour for the current appearance.
    private final class Outline: NSView {
        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override var wantsUpdateLayer: Bool { true }
        override func updateLayer() {
            layer?.cornerRadius = HoverSummary.radius
            layer?.borderWidth = 1 / max(1, window?.backingScaleFactor ?? 2)
            layer?.borderColor = NSColor.separatorColor.cgColor
        }
    }
}
