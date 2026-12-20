import AppKit
import LatteUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        Task {
            await DisplayControlModel.shared.start()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        DisplayControlModel.shared.stop()
    }

    /// Opening Latte while it is running is how the menu bar item comes back
    /// when it is hidden while disconnected. There is no window to reopen.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        DisplayControlModel.shared.revealMenuBarItem()
        return false
    }
}
