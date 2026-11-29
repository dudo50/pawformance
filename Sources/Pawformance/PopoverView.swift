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

    enum Tab: String, CaseIterable { case stats = "Stats", pack = "Pack", settings = "Settings" }
    @State private var tab: Tab

    init(settings: AppSettings, monitor: SystemMonitor, runner: RunnerState,
         onQuit: @escaping () -> Void, onActivityMonitor: @escaping () -> Void, initialTab: Tab = .stats) {
        self.settings = settings
        self.monitor = monitor
        self.runner = runner
        self.onQuit = onQuit
        self.onActivityMonitor = onActivityMonitor
        _tab = State(initialValue: initialTab)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            Picker("", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            Group {
                switch tab {
                case .stats: StatsView(monitor: monitor)
                case .pack: PackView(settings: settings, runner: runner)
                case .settings: SettingsView(settings: settings, gpuAvailable: monitor.gpuAvailable)
                }
            }
            .frame(height: 372, alignment: .top) // same size for every tab, so the popover never jumps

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
            VStack(alignment: .leading, spacing: 3) {
                Text("Pawformance").font(.system(size: 17, weight: .bold, design: .rounded))
                Text(status).font(.callout).foregroundStyle(.secondary)
                Text(settings.species.blurb).font(.caption).foregroundStyle(.tertiary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    private var status: String {
        let s = monitor.snapshot
        if runner.napping { return "\(settings.species.name) is napping 💤" }
        return "\(settings.species.name) · \(settings.metric.title) \(s.label(settings.metric)) · \(String(format: "%.1f", runner.strideRate)) strides/s"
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
                       detail: "\(s.perCore.count) cores", history: monitor.history[.cpu] ?? [], tint: .paw) {
                CoreBars(values: s.perCore)
            }
            if let gpu = s.gpu {
                MetricCard(title: "GPU", icon: "display", value: Format.percent(gpu), detail: "utilization",
                           history: monitor.history[.gpu] ?? [], tint: .purple) { EmptyView() }
            }
            MetricCard(title: "Memory", icon: "memorychip", value: Format.percent(s.memory),
                       detail: "\(Format.bytes(s.memoryUsed)) of \(Format.bytes(s.memoryTotal))",
                       history: monitor.history[.memory] ?? [], tint: .blue) { EmptyView() }
            MetricCard(title: "Network", icon: "network", value: "↓ \(Format.rate(s.netDown))",
                       detail: "↑ \(Format.rate(s.netUp))", history: monitor.history[.network] ?? [], tint: .teal) { EmptyView() }
            if s.storageTotal > 0 {
                let low = s.storage > 0.9
                MetricCard(title: "Storage", icon: "internaldrive", value: "\(Format.percent(s.storage)) used",
                           detail: low ? "Low on space" : "\(Format.storage(s.storageFree)) free",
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
            HStack {
                Label(thermal, systemImage: "thermometer.medium")
                Spacer()
                Label("Up \(Format.uptime(ProcessInfo.processInfo.systemUptime))", systemImage: "clock")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
        }
    }

    private var thermal: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return "Thermals nominal"
        case .fair: return "Thermals fair"
        case .serious: return "Running hot"
        case .critical: return "Throttling"
        @unknown default: return "Thermals —"
        }
    }
}

struct MetricCard<Extra: View>: View {
    let title: String
    let icon: String
    let value: String
    let detail: String
    let history: [Double]
    let tint: Color
    var sparkHeight: CGFloat = 26
    var valueColor: Color? = nil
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
            }
            .frame(width: 96, alignment: .leading)
            VStack(spacing: 3) {
                Sparkline(values: history, tint: tint).frame(height: sparkHeight)
                extra()
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.045)))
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

    private static let thumbnails: [String: NSImage] = Dictionary(uniqueKeysWithValues: Species.all.map {
        ($0.id, RunnerSprite.image(RunnerSprite(species: $0).run[2], height: 40, color: .labelColor, template: true))
    })

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(Species.all) { s in
                    let selected = s.id == settings.speciesID
                    Button { settings.speciesID = s.id } label: {
                        VStack(spacing: 4) {
                            Image(nsImage: selected ? runner.image : (Self.thumbnails[s.id] ?? NSImage()))
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(height: 30)
                                .foregroundStyle(.primary)
                            Text(s.name).font(.caption).foregroundStyle(selected ? Color.paw : .secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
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
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "pawprint.fill").foregroundStyle(Color.paw)
                Text("Every animal is drawn from code, so it's crisp at any size. Want a penguin or a dino? Add one in ~30 lines and open a pull request.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Button("Contribute an animal →") {
                NSWorkspace.shared.open(AppInfo.repo.appendingPathComponent("blob/main/CONTRIBUTING.md"))
            }
            .buttonStyle(.link)
            .font(.caption)
        }
    }
}

// MARK: - Settings

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    let gpuAvailable: Bool
    @State private var launchAtLogin = LoginItem.isEnabled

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
            Toggle("Run to the left", isOn: $settings.faceLeft)
            Toggle("Launch at login", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { LoginItem.set($0) }
            Spacer(minLength: 0)
            Text("Pawformance \(AppInfo.version) · Low Power Mode and Reduce Motion are respected automatically.")
                .font(.caption2).foregroundStyle(.tertiary)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
    }

    private func row<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            content()
        }
    }
}
