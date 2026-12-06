import AppKit
import Combine
import PawKit
import QuartzCore
import SwiftUI

/// Live frame for the popover's big preview. Only updated while the popover is open.
final class RunnerState: ObservableObject {
    @Published var image = NSImage()
    @Published var strideRate: Double = 0
    @Published var napping = false
}

extension NSColor {
    static let paw = NSColor(srgbRed: 1.0, green: 0.43, blue: 0.29, alpha: 1)
}

/// The runner lives in its own layer on top of the status button. Swapping `layer.contents`
/// is a pure Core Animation update: no Auto Layout pass, no button redraw. This keeps
/// Pawformance's own CPU use tiny even at full sprint.
final class RunnerLayerView: NSView {
    var onAppearanceChange: (() -> Void)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        layer?.contentsGravity = .resizeAspect
        layer?.contentsScale = 2
        setAccessibilityElement(false)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {}
    override func hitTest(_ point: NSPoint) -> NSView? { nil } // clicks go to the button

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        onAppearanceChange?()
    }

    func show(_ image: CGImage) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer?.contents = image
        CATransaction.commit()
    }

    /// The colour a template image would get in the current menu bar appearance.
    var templateColor: CGColor {
        var color = CGColor(gray: 0, alpha: 0.85)
        effectiveAppearance.performAsCurrentDrawingAppearance { color = NSColor.labelColor.cgColor }
        return color
    }
}

/// Owns the menu bar item and runs the animation loop.
///
/// Energy notes: frames are rasterized once per animal into a layer; the loop schedules
/// one-shot timers only as often as the stride needs (capped by the energy mode, Low Power
/// Mode and Reduce Motion) and stops completely while the screen sleeps or is locked.
final class StatusItemController: NSObject, NSPopoverDelegate, NSViewToolTipOwner {
    private let settings: AppSettings
    private let monitor: SystemMonitor
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    let runner = RunnerState()
    /// The hover summary's area on the button, and the bounds it was registered for.
    private var tooltipTag: NSView.ToolTipTag?
    private var tooltipBounds = NSRect.zero

    private var sprite: RunnerSprite
    private let runnerView = RunnerLayerView()
    /// Rasterized frames, built lazily per set ("run", "turbo", "nap", "trick.pounce"...) and
    /// thrown away only when the animal, direction or colour really changes.
    private var frameCache: [String: [CGImage]] = [:]
    /// Frame caches for other colours (e.g. the light and dark menu bar), so flipping between
    /// them costs nothing after the first time.
    private var colorStash: [CGColor: [String: [CGImage]]] = [:]
    /// Big coloured frames for the popover preview, rasterized once per frame.
    private var previewCache: [String: [Int: NSImage]] = [:]
    private var frameSpecies = ""
    private var frameFlip = false
    private var frameColor = CGColor(gray: 0, alpha: 1)
    /// Resolved once per appearance change, not per frame.
    private lazy var menuBarColor: CGColor = runnerView.templateColor
    private var timer: Timer?
    private var phase: Double = 0
    private var load: Double = 0
    private var targetLoad: Double = 0
    private var lastTick = CACurrentMediaTime()
    private var quietSamples = 0
    private var napping = false
    private var paused = false
    private var shownFrame = -1
    private var shownMode = ""
    private var bag = Set<AnyCancellable>()
    /// The frame-based trick playing right now, and how far through it we are (0..<1).
    private var currentTrick: Species.Trick?
    private var trickProgress: Double?
    /// End of a zoomies burst.
    private var zoomiesUntil: CFTimeInterval = 0
    /// The first trick comes soon so people discover them; later ones every minute or two.
    private var nextTrickAt = CACurrentMediaTime() + Double.random(in: 20...40)
    private var reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    private static let napBelow = 0.05, wakeAbove = 0.08, samplesToNap = 3

    init(settings: AppSettings, monitor: SystemMonitor) {
        self.settings = settings
        self.monitor = monitor
        sprite = RunnerSprite(species: settings.species)
        super.init()
        configureButton()
        configurePopover()
        observe()
        rebuildImagesIfNeeded()
        update(with: monitor.snapshot)
        scheduleTick(after: 0.05)
        if DevTools.diagnose {
            DispatchQueue.main.asyncAfter(deadline: .now() + 7) { [self] in
                if let button = statusItem.button { DevTools.report(button: button, runner: runnerView) }
                let s = monitor.snapshot
                print("metrics:              GPU \(s.gpu.map { Format.percent($0) } ?? "-") · memory \(Format.percent(s.memory)) · net ↓\(Format.rate(s.netDown)) ↑\(Format.rate(s.netUp)) · thermal state \(ProcessInfo.processInfo.thermalState.rawValue)")
                print("snapshot:             CPU \(Format.percent(s.cpu)) · storage \(Format.storage(s.storageUsed))/\(Format.storage(s.storageTotal)) · disk R \(Format.rate(s.diskRead)) W \(Format.rate(s.diskWrite))")
                if let b = s.battery {
                    print("battery:              \(Format.percent(b.charge)) · health \(Format.percent(b.health))\(b.healthIsEstimate ? " (est.)" : "") \(b.condition) · \(b.cycleCount) cycles · \(b.temperature.map { String(format: "%.1f °C", $0) } ?? "-") · \(b.watts.map { String(format: "%.1f W", $0) } ?? "-")")
                }
                if let t = s.thermals {
                    print("thermals:             CPU \(t.cpu.map { String(format: "%.1f", $0) } ?? "-") (max \(t.cpuMax.map { String(format: "%.1f", $0) } ?? "-")) GPU \(t.gpu.map { String(format: "%.1f", $0) } ?? "-") SSD \(t.ssd.map { String(format: "%.1f", $0) } ?? "-") fans \(t.fans)")
                } else {
                    print("thermals:             none yet")
                }
                fflush(stdout)
                NSApp.terminate(nil)
            }
        }
    }

    // MARK: Setup

    private func configureButton() {
        statusItem.autosaveName = "PawformanceRunner"
        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(clicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize - 1, weight: .regular)
        // A blank image reserves the runner's space; the runner itself is drawn by `runnerView`.
        let size = NSSize(width: RunnerSprite.canvas.width.rounded(.up), height: RunnerSprite.canvas.height)
        button.image = NSImage(size: size, flipped: false) { _ in true }
        button.addSubview(runnerView)
        // The menu bar's appearance can change often (it adapts to what's behind it). Only
        // re-rasterize when the colour we'd draw with actually changes.
        runnerView.onAppearanceChange = { [weak self] in
            guard let self else { return }
            let color = self.runnerView.templateColor
            if color != self.menuBarColor {
                self.menuBarColor = color
                self.rebuildImagesIfNeeded()
            }
        }
        button.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(forName: NSView.frameDidChangeNotification, object: button, queue: .main) { [weak self] _ in
            self?.positionRunner()
        }
    }

    private func positionRunner() {
        guard let button = statusItem.button, let cell = button.cell else { return }
        let rect = cell.imageRect(forBounds: button.bounds)
        if runnerView.frame != rect { runnerView.frame = rect }
        registerTooltip()
    }

    /// The hover summary is asked for when macOS is about to show it (`NSViewToolTipOwner`),
    /// not written into `button.toolTip`. Rewriting `toolTip` every second made AppKit re-show the
    /// tooltip at the pointer whenever it had missed the pointer leaving the menu bar, so it
    /// trailed the cursor around the screen. The area is re-registered only when the button resizes.
    private func registerTooltip() {
        guard let button = statusItem.button, button.bounds != tooltipBounds else { return }
        if let tag = tooltipTag { button.removeToolTip(tag) }
        tooltipBounds = button.bounds
        tooltipTag = button.bounds.isEmpty ? nil : button.addToolTip(button.bounds, owner: self, userData: nil)
    }

    func view(_ view: NSView, stringForToolTip tag: NSView.ToolTipTag, point: NSPoint, userData data: UnsafeMutableRawPointer?) -> String {
        let s = monitor.snapshot
        let gpu = s.gpu.map { " · GPU \(Format.percent($0))" } ?? ""
        let memory = String(localized: "Memory \(Format.percent(s.memory))")
        let disk = s.storageTotal > 0 ? " · " + String(localized: "Storage \(Format.percent(s.storage)) used") : ""
        let battery = s.battery.map {
            " · " + String(localized: "Battery \(Format.percent($0.charge)) (health \(Format.percent($0.health)))")
        } ?? ""
        let temp = s.thermals?.cpu.map { String(format: " · CPU %.0f °C", $0) } ?? ""
        return "\(settings.species.name) · CPU \(Format.percent(s.cpu))\(gpu) · \(memory) · ↓\(Format.rate(s.netDown)) ↑\(Format.rate(s.netUp))\(disk)\(battery)\(temp)"
    }

    private func configurePopover() {
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        let view = PopoverView(settings: settings, monitor: monitor, runner: runner,
                               onQuit: { NSApp.terminate(nil) },
                               onActivityMonitor: { Self.openActivityMonitor() },
                               onTrick: { [weak self] in self?.startTrick($0) })
        let host = NSHostingController(rootView: view)
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
    }

    private func observe() {
        monitor.$snapshot
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.update(with: $0) }
            .store(in: &bag)

        // @Published fires before the value changes, so hop to the next run loop turn.
        settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.settingsChanged() }
            .store(in: &bag)

        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            self?.lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        }

        let ws = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.setPaused(true) }
        }
        for name in [NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.setPaused(false) }
        }
    }

    private func settingsChanged() {
        if sprite.species.id != settings.speciesID {
            sprite = RunnerSprite(species: settings.species)
            frameCache.removeAll()
            trickProgress = nil
            zoomiesUntil = 0
        }
        if !settings.napWhenIdle { napping = false; quietSamples = 0 }
        rebuildImagesIfNeeded()
        update(with: monitor.snapshot)
        shownFrame = -1
    }

    private func setPaused(_ value: Bool) {
        guard paused != value else { return }
        paused = value
        if value {
            timer?.invalidate()
            timer = nil
            monitor.stop()
        } else {
            monitor.start()
            lastTick = CACurrentMediaTime()
            scheduleTick(after: 0.05)
        }
    }

    // MARK: Data

    private func update(with s: SystemSnapshot) {
        targetLoad = s.load(settings.metric)

        if settings.napWhenIdle {
            if targetLoad < Self.napBelow { quietSamples += 1 } else if targetLoad > Self.wakeAbove { quietSamples = 0 }
            let shouldNap = quietSamples >= Self.samplesToNap
            if shouldNap != napping { napping = shouldNap; phase = 0 }
        }

        guard let button = statusItem.button else { return }
        if settings.showLabel {
            var text = s.label(settings.metric)
            if settings.metric != .network {
                text = String(repeating: "\u{2007}", count: max(0, 4 - text.count)) + text // figure spaces keep width stable
            }
            if button.title != text { button.title = text }
            let position: NSControl.ImagePosition = settings.faceLeft ? .imageRight : .imageLeft
            if button.imagePosition != position { button.imagePosition = position }
        } else {
            if !button.title.isEmpty { button.title = "" }
            if button.imagePosition != .imageOnly { button.imagePosition = .imageOnly }
        }
        button.setAccessibilityLabel("Pawformance, \(settings.metric.title) \(s.label(settings.metric))")
        positionRunner()
    }

    // MARK: Animation

    private func heatBucket() -> Int {
        guard settings.heatColors else { return 0 }
        return load < 0.5 ? 1 : load < 0.8 ? 2 : 3
    }

    /// Drops cached frames if the animal, direction or colour changed. Cheap enough to call
    /// every tick: no string building, no colour resolution.
    private func rebuildImagesIfNeeded() {
        let bucket = heatBucket()
        let color = bucket == 0 ? menuBarColor : [NSColor.systemGreen, .systemOrange, .systemRed][bucket - 1].cgColor
        let sameLook = sprite.species.id == frameSpecies && settings.faceLeft == frameFlip
        guard !sameLook || color != frameColor else { return }
        if !sameLook { previewCache.removeAll() }
        if sameLook {
            colorStash[frameColor] = frameCache
            frameCache = colorStash.removeValue(forKey: color) ?? [:]
            if colorStash.count > 3 { colorStash.removeAll() }
        } else {
            colorStash.removeAll()
            frameCache.removeAll()
        }
        frameSpecies = sprite.species.id
        frameFlip = settings.faceLeft
        frameColor = color
        shownFrame = -1
    }

    private func frames(_ set: String, _ source: () -> [SpriteFrame]) -> [CGImage] {
        if let cached = frameCache[set] { return cached }
        let made = source().compactMap { RunnerSprite.cgImage($0, color: frameColor, flip: frameFlip) }
        frameCache[set] = made
        return made
    }

    @objc private func tick() {
        timer = nil
        guard !paused else { return }
        let now = CACurrentMediaTime()
        let dt = min(0.5, max(0, now - lastTick))
        lastTick = now
        load += (targetLoad - load) * min(1, dt * 2.5)
        rebuildImagesIfNeeded()

        let species = sprite.species
        if settings.quirks, !napping, !reduceMotion, trickProgress == nil, now >= zoomiesUntil, now >= nextTrickAt {
            startTrick()
        }
        let zooming = now < zoomiesUntil
        var rate = napping ? 0.4 : Animator.strideRate(load: zooming ? 1 : load, pace: settings.pace) * species.paceBoost
        if zooming { rate *= 1.3 }

        var mode: String
        var progress = 0.0
        if let p = trickProgress, let kind = currentTrick, !napping {
            let next = p + dt / RunnerRenderer.trickDuration(kind)
            trickProgress = next < 1 ? next : nil
            progress = min(next, 0.999)
        }
        let trickFrames = currentTrick.map { kind in self.frames("trick." + kind.rawValue) { sprite.tricks[kind] ?? [] } } ?? []
        if trickProgress != nil, !trickFrames.isEmpty {
            mode = "trick"
        } else {
            phase = (phase + dt * rate).truncatingRemainder(dividingBy: 1)
            mode = napping ? "nap" : ((zooming || load > species.turboAt) && !reduceMotion ? "turbo" : "run")
        }
        let frames: [CGImage]
        switch mode {
        case "nap": frames = self.frames("nap") { sprite.nap }
        case "turbo": frames = self.frames("turbo") { sprite.turbo }
        case "trick": frames = trickFrames
        default: frames = self.frames("run") { sprite.run }
        }
        let index = min(frames.count - 1, Int((mode == "trick" ? progress : phase) * Double(frames.count)))

        if index != shownFrame || mode != shownMode {
            shownFrame = index
            shownMode = mode
            runnerView.show(frames[index])
            if popover.isShown { publishPreview(rate: rate) }
        }

        var maxFPS = settings.energy.maxFPS
        if lowPower { maxFPS = min(maxFPS, 12) }
        if reduceMotion { maxFPS = min(maxFPS, 6) }
        let interval = mode == "trick"
            ? max(1 / maxFPS, RunnerRenderer.trickDuration(currentTrick ?? species.trick) / Double(frames.count))
            : Animator.frameInterval(strideRate: rate, frames: frames.count, maxFPS: maxFPS)
        scheduleTick(after: interval)
    }

    /// Plays one of the current animal's quirky moves now: `kind`, or a random one.
    /// Also reschedules the next spontaneous one.
    func startTrick(_ kind: Species.Trick? = nil) {
        let now = CACurrentMediaTime()
        nextTrickAt = now + Double.random(in: 45...120)
        guard !reduceMotion else { return }
        let species = sprite.species
        // Don't repeat the same move twice in a row when picking at random.
        let pool = species.tricks.count > 1 ? species.tricks.filter { $0 != currentTrick } : species.tricks
        let pick = kind ?? pool.randomElement() ?? species.trick
        if napping { napping = false; quietSamples = 0 } // a trick wakes the pet up
        if sprite.tricks[pick]?.isEmpty ?? true {
            zoomiesUntil = now + RunnerRenderer.trickDuration(pick)
            trickProgress = nil
        } else {
            currentTrick = pick
            trickProgress = 0
        }
        shownFrame = -1
        scheduleTick(after: 0.01)
    }

    private func scheduleTick(after interval: TimeInterval) {
        timer?.invalidate()
        let t = Timer(timeInterval: interval, target: self, selector: #selector(tick), userInfo: nil, repeats: false)
        t.tolerance = interval * 0.1
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func publishPreview(rate: Double) {
        let tricks = currentTrick.flatMap { sprite.tricks[$0] } ?? []
        let frames = shownMode == "nap" ? sprite.nap : shownMode == "turbo" ? sprite.turbo : shownMode == "trick" ? tricks : sprite.run
        guard frames.indices.contains(shownFrame) else { return }
        let set = shownMode == "trick" ? "trick." + (currentTrick?.rawValue ?? "") : shownMode
        if let cached = previewCache[set]?[shownFrame] {
            runner.image = cached
        } else {
            let image = RunnerSprite.bitmapImage(frames[shownFrame], height: 54, color: .paw, template: false, flip: settings.faceLeft)
            previewCache[set, default: [:]][shownFrame] = image
            runner.image = image
        }
        runner.strideRate = rate
        runner.napping = napping
    }

    // MARK: Interaction

    @objc private func clicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else {
            togglePopover()
        }
    }

    private func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
        } else if let button = statusItem.button {
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            shownFrame = -1 // force a preview frame right away
        }
    }

    private func showMenu() {
        let menu = NSMenu()
        for s in Species.all {
            let item = NSMenuItem(title: "\(s.emoji)  \(s.name)", action: #selector(pickSpecies(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = s.id
            item.state = s.id == settings.speciesID ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let follows = NSMenuItem(title: String(localized: "Speed Follows"), action: nil, keyEquivalent: "")
        let sub = NSMenu()
        for m in Metric.allCases {
            let item = NSMenuItem(title: m.title, action: #selector(pickMetric(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = m.rawValue
            item.state = m == settings.metric ? .on : .off
            sub.addItem(item)
        }
        follows.submenu = sub
        menu.addItem(follows)
        let snap = monitor.snapshot
        if snap.storageTotal > 0 {
            let title = String(localized: "\(snap.storageName): \(Format.storage(snap.storageUsed)) of \(Format.storage(snap.storageTotal)) used (\(Format.storage(snap.storageFree)) free)")
            let info = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            info.image = NSImage(systemSymbolName: "internaldrive", accessibilityDescription: String(localized: "Storage"))
            info.isEnabled = false
            menu.addItem(info)
        }
        if let b = snap.battery {
            let cycles = String(localized: "\(b.cycleCount) cycles")
            let condition = BatteryCard.conditionText(b.condition)
            let title = String(localized: "Battery: \(Format.percent(b.charge)) · Health \(Format.percent(b.health)) (\(condition)) · \(cycles)")
            let info = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            info.image = NSImage(systemSymbolName: b.isCharging ? "battery.100.bolt" : "battery.75",
                                 accessibilityDescription: String(localized: "Battery"))
            info.isEnabled = false
            menu.addItem(info)
        }
        if let t = snap.thermals, let cpu = t.cpu {
            var title = String(localized: "Thermals: CPU \(String(format: "%.0f °C", cpu))")
            if let g = t.gpu { title += String(format: " · GPU %.0f °C", g) }
            if let fan = t.fans.first {
                title += " · " + (fan < 50 ? String(localized: "Fan off") : String(localized: "Fan \(String(localized: "\(fan.formatted()) rpm"))"))
            }
            let info = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            info.image = NSImage(systemSymbolName: "thermometer.medium", accessibilityDescription: String(localized: "Thermals"))
            info.isEnabled = false
            menu.addItem(info)
        }
        let label = NSMenuItem(title: String(localized: "Show Value"), action: #selector(toggleLabel), keyEquivalent: "")
        label.target = self
        label.state = settings.showLabel ? .on : .off
        menu.addItem(label)
        menu.addItem(.separator())
        let trick = NSMenuItem(title: String(localized: "Do a Trick!"), action: #selector(doTrick), keyEquivalent: "t")
        trick.target = self
        menu.addItem(trick)
        let am = NSMenuItem(title: String(localized: "Open Activity Monitor"), action: #selector(activityMonitor), keyEquivalent: "")
        am.target = self
        menu.addItem(am)
        if Updater.shared.isAvailable {
            let update = NSMenuItem(title: String(localized: "Check for Updates…"), action: #selector(checkForUpdates), keyEquivalent: "")
            update.target = self
            menu.addItem(update)
        }
        menu.addItem(NSMenuItem(title: String(localized: "Quit Pawformance"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func pickSpecies(_ item: NSMenuItem) {
        if let id = item.representedObject as? String { settings.speciesID = id }
    }

    @objc private func pickMetric(_ item: NSMenuItem) {
        if let raw = item.representedObject as? String, let m = Metric(rawValue: raw) { settings.metric = m }
    }

    @objc private func toggleLabel() { settings.showLabel.toggle() }

    @objc private func doTrick() { startTrick() }

    @objc private func doNamedTrick(_ item: NSMenuItem) {
        if let raw = item.representedObject as? String, let kind = Species.Trick(rawValue: raw) { startTrick(kind) }
    }

    @objc private func activityMonitor() { Self.openActivityMonitor() }

    @objc private func checkForUpdates() { Updater.shared.checkForUpdates() }

    static func openActivityMonitor() {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.ActivityMonitor") {
            NSWorkspace.shared.openApplication(at: url, configuration: .init())
        }
    }
}
