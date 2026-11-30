import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings.shared
    private let monitor = SystemMonitor()
    private var controller: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor.start()
        controller = StatusItemController(settings: settings, monitor: monitor)
        _ = Updater.shared // starts Sparkle's daily update checks (GitHub/Homebrew build only)
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
    }
}

enum AppInfo {
    static let name = "Pawformance"
    static let repo = URL(string: "https://github.com/dudo50/pawformance")!
    static let website = URL(string: "https://dudo50.github.io/pawformance/")!
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? ProcessInfo.processInfo.environment["PAWFORMANCE_VERSION"] ?? "dev"
    }
}
