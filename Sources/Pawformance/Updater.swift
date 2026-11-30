import AppKit
#if canImport(Sparkle)
import Sparkle
#endif

/// In-app updates for the GitHub/Homebrew download, through Sparkle.
///
/// The Mac App Store build is compiled without Sparkle (see `Package.swift`): the App Store updates
/// it. Updates are also off when running outside an app bundle (`swift run`) or from a build made
/// without a Sparkle public key, so `isAvailable` is false there and no update UI is shown.
final class Updater: NSObject, ObservableObject {
    static let shared = Updater()

    let isAvailable: Bool

    #if canImport(Sparkle)
    private var controller: SPUStandardUpdaterController?
    #endif

    private override init() {
        let info = Bundle.main.infoDictionary ?? [:]
        let configured = Bundle.main.bundleURL.pathExtension == "app"
            && info["SUFeedURL"] != nil && info["SUPublicEDKey"] != nil
        #if canImport(Sparkle)
        isAvailable = configured
        super.init()
        if configured {
            controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: self)
        }
        #else
        isAvailable = false
        super.init()
        #endif
    }

    /// Checks now and shows the result, even "You're up to date".
    func checkForUpdates() {
        #if canImport(Sparkle)
        NSApp.activate(ignoringOtherApps: true)
        controller?.checkForUpdates(nil)
        #endif
    }

    /// Daily background checks (on by default).
    var automaticallyChecks: Bool {
        get {
            #if canImport(Sparkle)
            return controller?.updater.automaticallyChecksForUpdates ?? false
            #else
            return false
            #endif
        }
        set {
            #if canImport(Sparkle)
            objectWillChange.send()
            controller?.updater.automaticallyChecksForUpdates = newValue
            #endif
        }
    }
}

#if canImport(Sparkle)
extension Updater: SPUStandardUserDriverDelegate {
    // A menu bar app has no Dock icon or window to badge, so when a scheduled check finds an
    // update, let Sparkle show its window, and bring it to the front.
    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        true
    }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        if handleShowingUpdate { NSApp.activate(ignoringOtherApps: true) }
    }
}
#endif
