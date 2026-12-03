import AppKit

/// Touch Bar 上的一個 Dock 項目。
struct DockItem: Equatable {
    let url: URL
    let bundleIdentifier: String?
    let name: String
    let isPinned: Bool
    var isRunning: Bool
    var isActive: Bool
}

/// Touch Bar 上依序排列的格子：app，或釘選區與執行中區之間的分隔線。
enum DockEntry: Equatable {
    case app(DockItem)
    case separator
}

/// 讀取 Dock 的釘選 app 與目前執行中的 app，組成與 Dock 相同順序的列表。
enum DockItemProvider {
    private static let dockDomain = "com.apple.dock" as CFString
    private static let finderURL = URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app")

    /// `showsOnlyRunningApplications` 為 true 時拿掉沒在執行的釘選 app，也不放分隔線。
    static func currentEntries(showsOnlyRunningApplications: Bool) -> [DockEntry] {
        let runningApplications = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleURL != nil }
        let frontmostApplication = NSWorkspace.shared.frontmostApplication

        // Dock 最左邊固定是 Finder，persistent-apps 裡不會有它。
        let pinnedItems = ([pinnedItem(url: finderURL, label: "Finder", bundleIdentifier: "com.apple.finder")]
            + pinnedApplications())
            .map { item -> DockItem in
                let runningApplication = runningApplications.first { matches(item, $0) }
                var updatedItem = item
                updatedItem.isRunning = runningApplication != nil
                updatedItem.isActive = runningApplication != nil && runningApplication == frontmostApplication
                return updatedItem
            }

        let unpinnedRunningItems = runningApplications
            .filter { runningApplication in
                runningApplication.bundleIdentifier != Bundle.main.bundleIdentifier
                    && !pinnedItems.contains { matches($0, runningApplication) }
            }
            .compactMap { runningApplication -> DockItem? in
                guard let url = runningApplication.bundleURL else { return nil }
                return DockItem(
                    url: url,
                    bundleIdentifier: runningApplication.bundleIdentifier,
                    name: runningApplication.localizedName ?? url.deletingPathExtension().lastPathComponent,
                    isPinned: false,
                    isRunning: true,
                    isActive: runningApplication == frontmostApplication
                )
            }

        if showsOnlyRunningApplications {
            return (pinnedItems.filter(\.isRunning) + unpinnedRunningItems).map(DockEntry.app)
        }

        var entries = pinnedItems.map(DockEntry.app)
        if !unpinnedRunningItems.isEmpty {
            entries.append(.separator)
            entries.append(contentsOf: unpinnedRunningItems.map(DockEntry.app))
        }
        return entries
    }

    /// 找到 Dock 項目對應的執行中 app。
    static func runningApplication(for item: DockItem) -> NSRunningApplication? {
        NSWorkspace.shared.runningApplications.first { matches(item, $0) }
    }

    private static func pinnedApplications() -> [DockItem] {
        CFPreferencesAppSynchronize(dockDomain)
        guard let tiles = CFPreferencesCopyAppValue("persistent-apps" as CFString, dockDomain) as? [[String: Any]] else {
            return []
        }

        return tiles.compactMap { tile in
            guard
                let tileData = tile["tile-data"] as? [String: Any],
                let fileData = tileData["file-data"] as? [String: Any],
                let urlString = fileData["_CFURLString"] as? String
            else {
                // spacer-tile 等沒有檔案的格子
                return nil
            }

            // _CFURLStringType 15 是 file:// URL，0 是 POSIX 路徑。
            let url = URL(string: urlString).flatMap { $0.isFileURL ? $0 : nil } ?? URL(fileURLWithPath: urlString)
            return pinnedItem(
                url: url,
                label: tileData["file-label"] as? String,
                bundleIdentifier: tileData["bundle-identifier"] as? String
            )
        }
    }

    private static func pinnedItem(url: URL, label: String?, bundleIdentifier: String?) -> DockItem {
        DockItem(
            url: url,
            bundleIdentifier: bundleIdentifier ?? Bundle(url: url)?.bundleIdentifier,
            name: label ?? url.deletingPathExtension().lastPathComponent,
            isPinned: true,
            isRunning: false,
            isActive: false
        )
    }

    private static func matches(_ item: DockItem, _ runningApplication: NSRunningApplication) -> Bool {
        if let bundleIdentifier = item.bundleIdentifier, let runningIdentifier = runningApplication.bundleIdentifier {
            return bundleIdentifier == runningIdentifier
        }
        return runningApplication.bundleURL?.standardizedFileURL.path == item.url.standardizedFileURL.path
    }
}
