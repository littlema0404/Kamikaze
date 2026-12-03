import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private lazy var dockTouchBarController = DockTouchBarController(settings: settings)
    private lazy var settingsWindowController = SettingsWindowController(settings: settings)
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setUpStatusItem()
        dockTouchBarController.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        dockTouchBarController.stop()
    }

    private func setUpStatusItem() {
        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = .ponyBarTemplate

        let menu = NSMenu()
        menu.addItem(withTitle: "在 Touch Bar 顯示 Dock", action: #selector(showDock), keyEquivalent: "")
            .target = self
        menu.addItem(withTitle: "設定…", action: #selector(showSettings), keyEquivalent: ",")
            .target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "結束 PonyBar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu

        self.statusItem = statusItem
    }

    @objc private func showDock() {
        if !dockTouchBarController.present() {
            let alert = NSAlert()
            alert.messageText = "無法顯示在 Touch Bar"
            alert.informativeText = "這個 macOS 版本找不到 system modal touch bar 的 API。"
            alert.runModal()
        }
    }

    @objc private func showSettings() {
        settingsWindowController.show()
    }
}
