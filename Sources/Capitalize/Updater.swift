import Foundation
import Sparkle

/// Automatic updates via Sparkle. The feed is the `appcast.xml` attached to the
/// latest GitHub release (see SUFeedURL in Info.plist).
final class Updater: NSObject, ObservableObject {
    private lazy var controller = SPUStandardUpdaterController(
        startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)

    func start() {
        _ = controller
    }

    var automaticallyChecks: Bool {
        get { controller.updater.automaticallyChecksForUpdates }
        set {
            objectWillChange.send()
            controller.updater.automaticallyChecksForUpdates = newValue
        }
    }

    var canCheck: Bool { controller.updater.canCheckForUpdates }

    @objc func checkForUpdates() {
        controller.checkForUpdates(nil)
    }
}
