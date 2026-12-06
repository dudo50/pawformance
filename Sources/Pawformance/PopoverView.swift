import AppKit
import PawKit
import SwiftUI

extension Color {
    static let paw = Color(nsColor: .paw)
}

struct PopoverView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var monitor: SystemMonitor
    @ObservedObject var runner: RunnerState
    var onQuit: () -> Void
    var onActivityMonitor: () -> Void
    var onTrick: (Species.Trick?) -> Void

    enum Tab: String, CaseIterable {
        case stats = "Stats", pack = "Pack", settings = "Settings"
        var title: String {
            switch self {
            case .stats: return String(localized: "Stats")
            case .pack: return String(localized: "Pack", comment: "Tab with the animal picker")
            case .settings: return String(localized: "Settings")
            }
        }
    }
    @State private var tab: Tab

    init(settings: AppSettings, monitor: SystemMonitor, runner: RunnerState,
         onQuit: @escaping () -> Void, onActivityMonitor: @escaping () -> Void, onTrick: @escaping (Species.Trick?) -> Void = { _ in },
         initialTab: Tab = .stats) {
        self.settings = settings
        self.monitor = monitor
        self.runner = runner
        self.onQuit = onQuit
        self.onActivityMonitor = onActivityMonitor
        self.onTrick = onTrick
        _tab = State(initialValue: initialTab)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            Picker("", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            Group {
                switch tab {
                case .stats: StatsView(monitor: monitor)
                case .pack: PackView(settings: settings, runner: runner, onTrick: onTrick)
                case .settings: SettingsView(settings: settings, gpuAvailable: monitor.gpuAvailable, onTrick: onTrick)
                }
            }
            .frame(height: monitor.hasBattery ? 452 : 400, alignment: .top) // same size for every tab, so the popover never jumps

            Divider()
            footer
        }
        .padding(14)
        .frame(width: 340)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(nsImage: runner.image)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: 92, height: 54)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.paw.opacity(0.1)))
                .contentShape(Rectangle())
                .onTapGesture { onTrick(nil) }
                .help("Click me for a trick!")
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: "Pawformance").font(.system(size: 17, weight: .bold, design: .rounded))
                Text(status).font(.callout).foregroundStyle(.secondary)
                Text(settings.species.blurb).font(.caption).foregroundStyle(.tertiary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    private var status: String {
        let s = monitor.snapshot
        if runner.napping { return String(localized: "\(settings.species.name) is napping 💤") }
        let rate = String(localized: "\(String(format: "%.1f", runner.strideRate)) strides/s")
        return "\(settings.species.name) · \(settings.metric.title) \(s.label(settings.metric)) · \(rate)"
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Button { onActivityMonitor() } label: { Label("Activity Monitor", systemImage: "waveform.path.ecg") }
            Spacer()
            Button { NSWorkspace.shared.open(AppInfo.repo) } label: { Label("Star", systemImage: "star") }
                .help("Like Pawformance? A GitHub star helps others find it.")
            Button { onQuit() } label: { Text("Quit") }
                .keyboardShortcut("q")
        }
        .buttonStyle(.borderless)
        .font(.callout)
    }
}

// MARK: - Stats

struct StatsView: View {
    @ObservedObject var monitor: SystemMonitor

    var body: some View {
        let s = monitor.snapshot
        VStack(spacing: 6) {
            MetricCard(title: "CPU", icon: "cpu", value: Format.percent(s.cpu),
                       detail: String(localized: "\(s.perCore.count) cores"), history: monitor.history[.cpu] ?? [], tint: .paw) {
                CoreBars(values: s.perCore)
            }
            if let gpu = s.gpu {
                MetricCard(title: "GPU", icon: "display", value: Format.percent(gpu), detail: String(localized: "utilization"),
                           history: monitor.history[.gpu] ?? [], tint: .purple) { EmptyView() }
            }
            MetricCard(title: "Memory", icon: "memorychip", value: Format.percent(s.memory),
                       detail: String(localized: "\(Format.gigabytes(s.memoryUsed)) of \(Format.bytes(s.memoryTotal))"),
                       history: monitor.history[.memory] ?? [], tint: .blue, detailOnOneLine: true) { EmptyView() }
            MetricCard(title: "Network", icon: "network", value: "↓ \(Format.rate(s.netDown))",
                       detail: "↑ \(Format.rate(s.netUp))", history: monitor.history[.network] ?? [], tint: .teal) { EmptyView() }
            if s.storageTotal > 0 {
                let low = s.storage > 0.9
                MetricCard(title: "Storage", icon: "internaldrive", value: String(localized: "\(Format.percent(s.storage)) used"),
                           detail: low ? String(localized: "Low on space") : String(localized: "\(Format.storage(s.storageFree)) free"),
                           history: monitor.history[.disk] ?? [], tint: low ? .red : .orange, sparkHeight: 16,
                           valueColor: low ? .red : nil) {
                    VStack(spacing: 3) {
                        CapacityBar(fraction: s.storage, tint: low ? .red : .orange)
                        HStack(spacing: 4) {
                            Text("of \(Format.storage(s.storageTotal))")
                            Spacer(minLength: 4)
                            Text("R \(Format.rate(s.diskRead, compact: true))  W \(Format.rate(s.diskWrite, compact: true))")
                        }
                        .font(.caption2).foregroundStyle(.secondary).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
                .help("\(s.storageName): \(Format.storage(s.storageUsed)) of \(Format.storage(s.storageTotal)) used. The graph shows disk read + write activity.")
            }
            if let b = s.battery { BatteryCard(battery: b) }
            ThermalsCard(reading: s.thermals, history: monitor.thermalHistory)
            HStack {
                let cores = String(localized: "\(ProcessInfo.processInfo.activeProcessorCount) cores")
                let ram = String(localized: "\(Format.bytes(ProcessInfo.processInfo.physicalMemory)) RAM")
                Label { Text(verbatim: "\(cores) · \(ram)") } icon: { Image(systemName: "macbook") }
                Spacer()
                Label("Up \(Format.uptime(ProcessInfo.processInfo.systemUptime))", systemImage: "clock")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
        }
    }
}

/// CPU temperature with history, thermal pressure, GPU/SSD temperatures and fans.
struct ThermalsCard: View {
    let reading: ThermalReading?
    let history: [Double]

    var body: some View {
        let state = ProcessInfo.processInfo.thermalState
        MetricCard(title: "Thermals", icon: "thermometer.medium",
                   value: reading?.cpu.map { "CPU " + Self.celsius($0) } ?? pressure(state),
                   detail: reading?.cpu == nil ? Self.noSensors : pressure(state),
                   history: history, tint: tint(state), sparkHeight: 18,
                   valueColor: state == .serious || state == .critical ? .red : nil) {
            if !extras.isEmpty {
                Text(extras)
                    .font(.caption2).foregroundStyle(.secondary).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.6) // room for longer words, e.g. "Ventilátor 1 850 ot./min"
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .help(help(state))
    }

    static func celsius(_ t: Double) -> String { String(format: "%.0f °C", t) }

    #if APPSTORE
    // App Store builds read macOS's thermal pressure only (the sandbox can't reach the sensors).
    static var noSensors: String { String(localized: "Thermal pressure") }
    static var noSensorsHelp: String { String(localized: "macOS reports how hard it is working to stay cool.") }
    #else
    static var noSensors: String { String(localized: "Sensors unavailable") }
    static var noSensorsHelp: String { String(localized: "Temperature sensors aren't readable on this Mac.") }
    #endif

    private var extras: String {
        guard let r = reading else { return "" }
        var parts: [String] = []
        if let g = r.gpu { parts.append("GPU \(Self.celsius(g))") }
        if let d = r.ssd { parts.append("SSD \(Self.celsius(d))") }
        if !r.fans.isEmpty {
            let rpm = r.fans.map { $0 < 50 ? String(localized: "off", comment: "A fan that isn't spinning") : String(localized: "\($0.formatted()) rpm") }
                .joined(separator: " / ")
            parts.append(r.fans.count == 1 ? String(localized: "Fan \(rpm)") : String(localized: "Fans \(rpm)"))
        }
        return parts.joined(separator: " · ")
    }

    private func pressure(_ s: ProcessInfo.ThermalState) -> String {
        switch s {
        case .nominal: return String(localized: "No throttling")
        case .fair: return String(localized: "Warm")
        case .serious: return String(localized: "Hot · throttling")
        case .critical: return String(localized: "Critical")
        @unknown default: return "—"
        }
    }

    private func tint(_ s: ProcessInfo.ThermalState) -> Color {
        switch s {
        case .nominal: return .pink
        case .fair: return .orange
        default: return .red
        }
    }

    private func help(_ s: ProcessInfo.ThermalState) -> String {
        let pressureLine = String(localized: "Thermal pressure: \(pressure(s)).")
        guard let r = reading else { return "\(pressureLine) \(Self.noSensorsHelp)" }
        var lines = [pressureLine]
        if let c = r.cpu, let m = r.cpuMax {
            lines.append(String(localized: "CPU average \(Self.celsius(c)), hottest sensor \(Self.celsius(m))."))
        }
        if let b = r.battery { lines.append(String(localized: "Battery \(Self.celsius(b)).")) }
        for (i, rpm) in r.fans.enumerated() {
            if i < r.fanMax.count && r.fanMax[i] > 0 {
                lines.append(String(localized: "Fan \(i + 1): \(rpm.formatted()) rpm of \(r.fanMax[i].formatted()) max."))
            } else {
                lines.append(String(localized: "Fan \(i + 1): \(rpm.formatted()) rpm."))
            }
        }
        return lines.joined(separator: " ")
    }
}

struct MetricCard<Extra: View>: View {
    let title: LocalizedStringKey
    let icon: String
    let value: String
    let detail: String
    let history: [Double]
    let tint: Color
    var sparkHeight: CGFloat = 26
    var showSparkline = true
    var valueColor: Color? = nil
    /// Keeps a figure like "248.48 von 256 GB" on one line, shrinking it slightly rather than wrapping.
    var detailOnOneLine = false
    @ViewBuilder var extra: () -> Extra

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                Text(value).font(.system(.body, design: .rounded).weight(.semibold)).monospacedDigit()
                    .foregroundStyle(valueColor ?? .primary)
                Text(detail).font(.caption2).foregroundStyle(.tertiary).monospacedDigit()
                    .lineLimit(detailOnOneLine ? 1 : nil).minimumScaleFactor(detailOnOneLine ? 0.85 : 1)
            }
            .frame(width: 96, alignment: .leading)
            VStack(spacing: 3) {
                if showSparkline { Sparkline(values: history, tint: tint).frame(height: sparkHeight) }
                extra()
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.045)))
    }
}

/// An ⓘ that shows `content` in a popover while hovered (or when clicked).
///
/// The popover stays open while the pointer is over the ⓘ *or* over the popover itself, with a
/// short grace period for crossing the gap, so links and buttons inside it can be clicked.
struct InfoHover<Content: View>: View {
    let label: LocalizedStringKey
    @ViewBuilder var content: () -> Content
    @State private var overIcon = false
    @State private var overCard = false
    @State private var pinned = false
    @State private var shown = false
    @State private var pendingClose: DispatchWorkItem?

    private func refresh() {
        pendingClose?.cancel()
        if overIcon || overCard || pinned {
            shown = true
            return
        }
        let close = DispatchWorkItem { if !overIcon && !overCard && !pinned { shown = false } }
        pendingClose = close
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: close)
    }

    private func dismiss() {
        pendingClose?.cancel()
        pinned = false; overCard = false; shown = false
    }

    var body: some View {
        Image(systemName: "info.circle")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(shown ? Color.paw : .secondary)
            .contentShape(Rectangle())
            .onHover { inside in overIcon = inside; refresh() }
            .onTapGesture { pinned.toggle(); refresh() }
            .popover(isPresented: Binding(get: { shown }, set: { if !$0 { dismiss() } }), arrowEdge: .bottom) {
                content()
                    .padding(14)
                    .frame(width: 280, alignment: .leading)
                    .contentShape(Rectangle())
                    .onHover { inside in overCard = inside; refresh() }
                    .environment(\.dismissInfo, DismissInfo(action: dismiss))
            }
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { pinned.toggle(); refresh() }
    }
}

/// Lets content inside an `InfoHover` close it (after a button does its thing).
struct DismissInfo {
    var action: () -> Void = {}
    func callAsFunction() { action() }
}

private struct DismissInfoKey: EnvironmentKey { static let defaultValue = DismissInfo() }

extension EnvironmentValues {
    var dismissInfo: DismissInfo {
        get { self[DismissInfoKey.self] }
        set { self[DismissInfoKey.self] = newValue }
    }
}

/// What "Tricks & quirks" means for the current animal.
struct TricksInfo: View {
    let species: Species
    var onTrick: (Species.Trick?) -> Void
    @Environment(\.dismissInfo) private var dismissInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Every minute or two, while it runs, your pet does something quirky all by itself.")
                .font(.callout).fixedSize(horizontal: false, vertical: true)
            Text("What exactly? That's the surprise. Each animal has its own.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button("Can't wait? Click for a trick") { dismissInfo(); onTrick(nil) }
                .buttonStyle(.link).font(.caption)
            Text("Turn this off to stop the surprises. Clicking your pet still works.")
                .font(.caption).foregroundStyle(.tertiary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A coral switch, label on the left, switch aligned right. Looks the same whether or not the
/// window is active, so screenshots match what people see.
struct BrandSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.label
            Spacer(minLength: 8)
            ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                Capsule()
                    .fill(configuration.isOn ? Color.paw : Color.primary.opacity(0.16))
                    .frame(width: 30, height: 17)
                Circle()
                    .fill(.white)
                    .shadow(color: .black.opacity(0.25), radius: 0.8, y: 0.5)
                    .frame(width: 14, height: 14)
                    .padding(1.5)
            }
            .animation(.easeOut(duration: 0.15), value: configuration.isOn)
        }
        .contentShape(Rectangle())
        .onTapGesture { configuration.isOn.toggle() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
        .accessibilityAction { configuration.isOn.toggle() }
    }
}

/// Charge, time left, and battery health (Apple's "Maximum Capacity" and condition).
struct BatteryCard: View {
    let battery: BatteryStatus

    var body: some View {
        let b = battery
        let serviceSoon = b.condition != "Normal"
        let health = b.healthIsEstimate ? String(localized: "\(Format.percent(b.health)) est.", comment: "Estimated battery health") : Format.percent(b.health)
        let worn = b.health < 0.8
        MetricCard(title: "Battery", icon: symbol, value: Format.percent(b.charge), detail: status,
                   history: [], tint: chargeTint, showSparkline: false) {
            VStack(spacing: 3) {
                HStack(spacing: 4) {
                    Text("Health")
                    Spacer(minLength: 4)
                    Text(verbatim: "\(health) · \(Self.conditionText(b.condition))")
                        .foregroundStyle(serviceSoon ? .red : worn ? .orange : .secondary)
                }
                CapacityBar(fraction: b.health, tint: serviceSoon ? .red : worn ? .orange : .green)
                HStack(spacing: 4) {
                    Text(verbatim: b.designCycles.map { String(localized: "\(b.cycleCount)/\($0) cycles") }
                        ?? String(localized: "\(b.cycleCount) cycles"))
                    Spacer(minLength: 4)
                    Text(extras)
                }
            }
            .font(.caption2).foregroundStyle(.secondary).monospacedDigit()
            .lineLimit(1).minimumScaleFactor(0.8)
        }
        .help(help)
    }

    private var status: String {
        let b = battery
        if b.fullyCharged || (b.onPower && b.charge >= 0.995) { return String(localized: "Fully charged") }
        if b.isCharging {
            return b.minutesRemaining.map { String(localized: "\(Format.duration(minutes: $0)) to full") } ?? String(localized: "Charging")
        }
        if b.onPower { return String(localized: "On power adapter") }
        return b.minutesRemaining.map { String(localized: "\(Format.duration(minutes: $0)) left") } ?? String(localized: "Estimating…")
    }

    private var extras: String {
        var parts: [String] = []
        if let t = battery.temperature { parts.append(String(format: "%.0f °C", t)) }
        if let w = battery.watts, abs(w) >= 0.1 { parts.append(String(format: "%.1f W", abs(w))) }
        return parts.joined(separator: " · ")
    }

    private var chargeTint: Color {
        if battery.isCharging || battery.onPower { return .green }
        return battery.charge <= 0.1 ? .red : battery.charge <= 0.2 ? .orange : .green
    }

    private var symbol: String {
        if battery.isCharging { return "battery.100.bolt" }
        switch battery.charge {
        case ..<0.13: return "battery.0"
        case ..<0.38: return "battery.25"
        case ..<0.63: return "battery.50"
        case ..<0.88: return "battery.75"
        default: return "battery.100"
        }
    }

    private var help: String {
        let b = battery
        let health = Format.percent(b.health)
        var lines = [b.healthIsEstimate
            ? String(localized: "Maximum capacity \(health) of new (estimated: \(b.fullChargeCapacity) of \(b.designCapacity) mAh).")
            : String(localized: "Maximum capacity \(health) of new.")]
        lines.append(String(localized: "Condition: \(Self.conditionText(b.condition))."))
        lines.append(String(localized: "\(b.cycleCount) charge cycles."))
        if let w = b.watts, abs(w) >= 0.1 {
            let watts = String(format: "%.1f", abs(w))
            lines.append(w > 0 ? String(localized: "Charging at \(watts) W.") : String(localized: "Using \(watts) W."))
        }
        return lines.joined(separator: " ")
    }

    /// macOS reports the condition in English; translate the ones it uses.
    static func conditionText(_ condition: String) -> String {
        switch condition {
        case "Normal": return String(localized: "Normal", comment: "Battery condition")
        case "Service Recommended": return String(localized: "Service Recommended")
        case "Replace Soon": return String(localized: "Replace Soon")
        case "Replace Now": return String(localized: "Replace Now")
        case "Service Battery": return String(localized: "Service Battery")
        default: return condition
        }
    }
}

/// A storage bar like the one in System Settings → Storage.
struct CapacityBar: View {
    let fraction: Double
    let tint: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.1))
                Capsule()
                    .fill(LinearGradient(colors: [tint.opacity(0.75), tint], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(6, geo.size.width * CGFloat(max(0, min(1, fraction)))))
            }
        }
        .frame(height: 7)
    }
}

struct Sparkline: View {
    let values: [Double]
    let tint: Color

    var body: some View {
        GeometryReader { geo in
            let n = max(SystemMonitor.historyLength - 1, 1)
            let pts = values.enumerated().map { i, v in
                CGPoint(x: geo.size.width * CGFloat(i + SystemMonitor.historyLength - values.count) / CGFloat(n),
                        y: geo.size.height * (1 - CGFloat(max(0, min(1, v)))))
            }
            ZStack {
                if let first = pts.first, let last = pts.last {
                    Path { p in
                        p.move(to: CGPoint(x: first.x, y: geo.size.height))
                        pts.forEach { p.addLine(to: $0) }
                        p.addLine(to: CGPoint(x: last.x, y: geo.size.height))
                        p.closeSubpath()
                    }
                    .fill(LinearGradient(colors: [tint.opacity(0.35), tint.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                    Path { p in p.addLines(pts) }
                        .stroke(tint, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                }
            }
        }
    }
}

struct CoreBars: View {
    let values: [Double]
    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(Array(values.enumerated()), id: \.offset) { _, v in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.paw.opacity(0.25 + 0.75 * v))
                    .frame(height: max(2, 10 * v))
                    .frame(maxHeight: 10, alignment: .bottom)
            }
        }
        .frame(height: 10)
    }
}

// MARK: - Pack

struct PackView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var runner: RunnerState
    var onTrick: (Species.Trick?) -> Void = { _ in }

    private static let thumbnails: [String: NSImage] = Dictionary(uniqueKeysWithValues: Species.all.map {
        ($0.id, RunnerSprite.bitmapImage(RunnerSprite.standing($0), height: 40, color: .black, template: true))
    })

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(Species.all) { s in
                    let selected = s.id == settings.speciesID
                    Button { settings.speciesID = s.id } label: {
                        VStack(spacing: 4) {
                            Image(nsImage: selected ? runner.image : (Self.thumbnails[s.id] ?? NSImage()))
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(height: 46)
                                .foregroundStyle(.primary)
                            Text(s.name).font(.caption).foregroundStyle(selected ? Color.paw : .secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 10)
                            .fill(selected ? Color.paw.opacity(0.14) : Color.primary.opacity(0.045)))
                        .overlay(RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(selected ? Color.paw.opacity(0.7) : .clear, lineWidth: 1.5))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(s.blurb)
                }
            }
            Button { NSWorkspace.shared.open(AppInfo.repo.appendingPathComponent("blob/main/CONTRIBUTING.md")) } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus").font(.system(size: 12, weight: .semibold))
                    Text("Add yours").font(.caption)
                }
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .overlay(RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color.secondary.opacity(0.45), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3])))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Design a new runner in about 30 lines of Swift and open a pull request.")
        }
    }
}

// MARK: - Settings

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    let gpuAvailable: Bool
    var onTrick: (Species.Trick?) -> Void = { _ in }
    @State private var launchAtLogin = LoginItem.isEnabled
    @ObservedObject private var updater = Updater.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            row("Speed follows") {
                Picker("", selection: $settings.metric) {
                    ForEach(Metric.allCases.filter { $0 != .gpu || gpuAvailable }) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden()
            }
            row("Pace") {
                Picker("", selection: $settings.pace) {
                    ForEach(Pace.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden()
            }
            row("Energy") {
                Picker("", selection: $settings.energy) {
                    ForEach(EnergyMode.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden()
            }
            Divider().padding(.vertical, 2)
            Toggle("Show value in menu bar", isOn: $settings.showLabel)
            Toggle("Nap when idle 💤", isOn: $settings.napWhenIdle)
            Toggle("Heat colors (green → orange → red)", isOn: $settings.heatColors)
            Toggle(isOn: $settings.quirks) {
                HStack(spacing: 5) {
                    Text("Tricks & quirks")
                    InfoHover(label: "About tricks and quirks") { TricksInfo(species: settings.species, onTrick: onTrick) }
                }
            }
            Toggle("Run to the left", isOn: $settings.faceLeft)
            Toggle("Launch at login", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { LoginItem.set($0) }
            if updater.isAvailable {
                Toggle("Check for updates automatically",
                       isOn: Binding(get: { updater.automaticallyChecks }, set: { updater.automaticallyChecks = $0 }))
            }
            Spacer(minLength: 0)
            Text("Pawformance \(AppInfo.version) · Low Power Mode and Reduce Motion are respected automatically.")
                .font(.caption2).foregroundStyle(.tertiary)
        }
        .toggleStyle(BrandSwitchStyle())
        .controlSize(.small)
    }

    private func row<Content: View>(_ title: LocalizedStringKey, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            content()
        }
    }
}
