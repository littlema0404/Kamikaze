import AppKit
import Combine

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private lazy var dockTouchBarController = DockTouchBarController(settings: settings)
    private lazy var settingsWindowController = SettingsWindowController(settings: settings)
    private var statusItem: NSStatusItem?
    private var menuBarIconSubscription: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setUpStatusItem()
        dockTouchBarController.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        dockTouchBarController.stop()
    }

    /// 已在執行時再次打開 Kamikaze（Finder、Launchpad、Spotlight）就顯示設定視窗。
    /// 隱藏選單列圖示後，這是回到設定的入口。
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settingsWindowController.show()
        return false
    }

    private func setUpStatusItem() {
        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = .kamikazeTemplate

        let menu = NSMenu()
        menu.addItem(withTitle: String(localized: "Settings…"), action: #selector(showSettings), keyEquivalent: ",")
            .target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Quit Kamikaze"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu

        menuBarIconSubscription = settings.$showsMenuBarIcon.sink { isVisible in
            statusItem.isVisible = isVisible
        }

        self.statusItem = statusItem
    }

    @objc private func showSettings() {
        settingsWindowController.show()
    }
}
