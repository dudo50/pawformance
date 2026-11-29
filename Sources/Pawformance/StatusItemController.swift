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
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let settings: AppSettings
    private let monitor: SystemMonitor
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    let runner = RunnerState()

    private var sprite: RunnerSprite
    private let runnerView = RunnerLayerView()
    private var images: (run: [CGImage], turbo: [CGImage], nap: [CGImage]) = ([], [], [])
    private var imageKey = ""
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
        runnerView.onAppearanceChange = { [weak self] in
            self?.imageKey = ""
            self?.rebuildImagesIfNeeded()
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
    }

    private func configurePopover() {
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        let view = PopoverView(settings: settings, monitor: monitor, runner: runner,
                               onQuit: { NSApp.terminate(nil) },
                               onActivityMonitor: { Self.openActivityMonitor() })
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
            imageKey = ""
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
        let gpu = s.gpu.map { " · GPU \(Format.percent($0))" } ?? ""
        let disk = s.storageTotal > 0 ? " · Storage \(Format.percent(s.storage)) used" : ""
        let battery = s.battery.map { " · Battery \(Format.percent($0.charge)) (health \(Format.percent($0.health)))" } ?? ""
        let temp = s.thermals?.cpu.map { String(format: " · CPU %.0f °C", $0) } ?? ""
        let tip = "\(settings.species.name) · CPU \(Format.percent(s.cpu))\(gpu) · Memory \(Format.percent(s.memory)) · ↓\(Format.rate(s.netDown)) ↑\(Format.rate(s.netUp))\(disk)\(battery)\(temp)"
        if button.toolTip != tip { button.toolTip = tip }
        button.setAccessibilityLabel("Pawformance, \(settings.metric.title) \(s.label(settings.metric))")
        positionRunner()
    }

    // MARK: Animation

    private func heatBucket() -> Int {
        guard settings.heatColors else { return 0 }
        return load < 0.5 ? 1 : load < 0.8 ? 2 : 3
    }

    private func rebuildImagesIfNeeded() {
        let bucket = heatBucket()
        let color = bucket == 0 ? runnerView.templateColor
            : [NSColor.systemGreen, .systemOrange, .systemRed][bucket - 1].cgColor
        let key = "\(sprite.species.id)|\(settings.faceLeft)|\(bucket)|\(color)"
        guard key != imageKey else { return }
        imageKey = key
        let flip = settings.faceLeft
        func make(_ frames: [SpriteFrame]) -> [CGImage] {
            frames.compactMap { RunnerSprite.cgImage($0, color: color, flip: flip) }
        }
        images = (make(sprite.run), make(sprite.turbo), make(sprite.nap))
        shownFrame = -1
    }

    @objc private func tick() {
        timer = nil
        guard !paused else { return }
        let now = CACurrentMediaTime()
        let dt = min(0.5, max(0, now - lastTick))
        lastTick = now
        load += (targetLoad - load) * min(1, dt * 2.5)
        rebuildImagesIfNeeded()

        let rate = napping ? 0.4 : Animator.strideRate(load: load, pace: settings.pace)
        phase = (phase + dt * rate).truncatingRemainder(dividingBy: 1)
        let mode = napping ? "nap" : (load > 0.75 && !reduceMotion ? "turbo" : "run")
        let frames = mode == "nap" ? images.nap : mode == "turbo" ? images.turbo : images.run
        let index = min(frames.count - 1, Int(phase * Double(frames.count)))

        if index != shownFrame || mode != shownMode {
            shownFrame = index
            shownMode = mode
            runnerView.show(frames[index])
            if popover.isShown { publishPreview(rate: rate) }
        }

        var maxFPS = settings.energy.maxFPS
        if lowPower { maxFPS = min(maxFPS, 12) }
        if reduceMotion { maxFPS = min(maxFPS, 6) }
        scheduleTick(after: Animator.frameInterval(strideRate: rate, frames: frames.count, maxFPS: maxFPS))
    }

    private func scheduleTick(after interval: TimeInterval) {
        timer?.invalidate()
        let t = Timer(timeInterval: interval, target: self, selector: #selector(tick), userInfo: nil, repeats: false)
        t.tolerance = interval * 0.1
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func publishPreview(rate: Double) {
        let frames = shownMode == "nap" ? sprite.nap : shownMode == "turbo" ? sprite.turbo : sprite.run
        guard frames.indices.contains(shownFrame) else { return }
        runner.image = RunnerSprite.image(frames[shownFrame], height: 54, color: .paw, template: false, flip: settings.faceLeft)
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
        let follows = NSMenuItem(title: "Speed Follows", action: nil, keyEquivalent: "")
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
            let info = NSMenuItem(title: "\(snap.storageName): \(Format.storage(snap.storageUsed)) of \(Format.storage(snap.storageTotal)) used (\(Format.storage(snap.storageFree)) free)",
                                  action: nil, keyEquivalent: "")
            info.image = NSImage(systemSymbolName: "internaldrive", accessibilityDescription: "Storage")
            info.isEnabled = false
            menu.addItem(info)
        }
        if let b = snap.battery {
            let info = NSMenuItem(title: "Battery: \(Format.percent(b.charge)) · Health \(Format.percent(b.health)) (\(b.condition)) · \(b.cycleCount) cycles",
                                  action: nil, keyEquivalent: "")
            info.image = NSImage(systemSymbolName: b.isCharging ? "battery.100.bolt" : "battery.75", accessibilityDescription: "Battery")
            info.isEnabled = false
            menu.addItem(info)
        }
        if let t = snap.thermals, let cpu = t.cpu {
            var title = String(format: "Thermals: CPU %.0f °C", cpu)
            if let g = t.gpu { title += String(format: " · GPU %.0f °C", g) }
            if let fan = t.fans.first { title += fan < 50 ? " · Fan off" : " · Fan \(fan.formatted()) rpm" }
            let info = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            info.image = NSImage(systemSymbolName: "thermometer.medium", accessibilityDescription: "Thermals")
            info.isEnabled = false
            menu.addItem(info)
        }
        let label = NSMenuItem(title: "Show Value", action: #selector(toggleLabel), keyEquivalent: "")
        label.target = self
        label.state = settings.showLabel ? .on : .off
        menu.addItem(label)
        menu.addItem(.separator())
        let am = NSMenuItem(title: "Open Activity Monitor", action: #selector(activityMonitor), keyEquivalent: "")
        am.target = self
        menu.addItem(am)
        menu.addItem(NSMenuItem(title: "Quit Pawformance", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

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

    @objc private func activityMonitor() { Self.openActivityMonitor() }

    static func openActivityMonitor() {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.ActivityMonitor") {
            NSWorkspace.shared.openApplication(at: url, configuration: .init())
        }
    }
}
