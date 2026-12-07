import Foundation

/// 使用者可調整的設定，存在 UserDefaults。
/// 登入時自動開啟不在這裡：它的狀態以 SMAppService 為準，見 `LaunchAtLogin`。
final class AppSettings: ObservableObject {
    private enum Key {
        static let showsOnlyRunningApplications = "showsOnlyRunningApplications"
        static let itemSpacing = "itemSpacing"
        static let iconSize = "iconSize"
        static let showsRunningIndicator = "showsRunningIndicator"
        static let showsBrightnessControl = "showsBrightnessControl"
        static let showsVolumeControl = "showsVolumeControl"
        static let showsMuteControl = "showsMuteControl"
        static let showsClock = "showsClock"
        static let clockFormat = "clockFormat"
        static let widgetOrder = "widgetOrder"
        static let showsMenuBarIcon = "showsMenuBarIcon"
    }

    static let defaultClockFormat = "HH:mm"
    static let itemSpacingRange: ClosedRange<Double> = 0...24
    static let minimumIconSize: Double = 16
    /// Touch Bar 高 30pt；顯示執行中圓點時底部要留 4pt，圖示最大 26pt。
    static let maximumIconSizeWithIndicator: Double = 26
    static let maximumIconSizeWithoutIndicator: Double = 30
    static let defaultIconSize: Double = 24

    /// 依使用者設定的格式建立時間 formatter。星期與月份固定用英文（例如 Fri、Dec），不跟系統語系。
    static func makeClockFormatter(format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = format.isEmpty ? defaultClockFormat : format
        return formatter
    }

    private let defaults: UserDefaults

    @Published var showsOnlyRunningApplications: Bool {
        didSet {
            defaults.set(showsOnlyRunningApplications, forKey: Key.showsOnlyRunningApplications)
            clampIconSize()
        }
    }

    /// Touch Bar 上 app 圖示之間的間距（pt）。
    @Published var itemSpacing: Double {
        didSet { defaults.set(itemSpacing, forKey: Key.itemSpacing) }
    }

    /// 是否在 app 圖示下方畫執行中的圓點。實際是否顯示見 `displaysRunningIndicator`。
    @Published var showsRunningIndicator: Bool {
        didSet {
            defaults.set(showsRunningIndicator, forKey: Key.showsRunningIndicator)
            clampIconSize()
        }
    }

    /// Touch Bar 上 Dock 圖示的邊長（pt）。
    @Published var iconSize: Double {
        didSet { defaults.set(iconSize, forKey: Key.iconSize) }
    }

    @Published var showsBrightnessControl: Bool {
        didSet { defaults.set(showsBrightnessControl, forKey: Key.showsBrightnessControl) }
    }

    @Published var showsVolumeControl: Bool {
        didSet { defaults.set(showsVolumeControl, forKey: Key.showsVolumeControl) }
    }

    @Published var showsMuteControl: Bool {
        didSet { defaults.set(showsMuteControl, forKey: Key.showsMuteControl) }
    }

    @Published var showsClock: Bool {
        didSet { defaults.set(showsClock, forKey: Key.showsClock) }
    }

    /// 隱藏時，再次打開 Kamikaze 會顯示設定視窗，見 `AppDelegate.applicationShouldHandleReopen`。
    @Published var showsMenuBarIcon: Bool {
        didSet { defaults.set(showsMenuBarIcon, forKey: Key.showsMenuBarIcon) }
    }

    /// Touch Bar 項目由左到右的順序，包含關閉中的項目，重新打開時回到原位。
    @Published var widgetOrder: [TouchBarWidget] {
        didSet { defaults.set(widgetOrder.map(\.rawValue), forKey: Key.widgetOrder) }
    }

    /// DateFormatter 的 dateFormat，例如 `HH:mm`、`M/d (E) HH:mm`。
    @Published var clockFormat: String {
        didSet { defaults.set(clockFormat, forKey: Key.clockFormat) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Key.showsOnlyRunningApplications: false,
            Key.itemSpacing: 0.0,
            Key.iconSize: Self.defaultIconSize,
            Key.showsRunningIndicator: true,
            Key.showsBrightnessControl: false,
            Key.showsVolumeControl: false,
            Key.showsClock: false,
            Key.clockFormat: Self.defaultClockFormat,
            Key.showsMenuBarIcon: true,
        ])

        showsOnlyRunningApplications = defaults.bool(forKey: Key.showsOnlyRunningApplications)
        itemSpacing = defaults.double(forKey: Key.itemSpacing)
        showsRunningIndicator = defaults.bool(forKey: Key.showsRunningIndicator)
        iconSize = defaults.double(forKey: Key.iconSize)
        showsBrightnessControl = defaults.bool(forKey: Key.showsBrightnessControl)
        let showsVolumeControl = defaults.bool(forKey: Key.showsVolumeControl)
        self.showsVolumeControl = showsVolumeControl
        // 靜音原本跟著音量一起顯示；還沒設定過時沿用音量的開關，升級後畫面不變。
        showsMuteControl = defaults.object(forKey: Key.showsMuteControl) as? Bool ?? showsVolumeControl
        showsClock = defaults.bool(forKey: Key.showsClock)
        clockFormat = defaults.string(forKey: Key.clockFormat) ?? Self.defaultClockFormat
        showsMenuBarIcon = defaults.bool(forKey: Key.showsMenuBarIcon)
        widgetOrder = TouchBarWidget.order(from: defaults.stringArray(forKey: Key.widgetOrder) ?? [])
    }

    /// Dock 固定開啟，其他項目各自有開關。
    func isEnabled(_ widget: TouchBarWidget) -> Bool {
        switch widget {
        case .dock: true
        case .brightness: showsBrightnessControl
        case .volume: showsVolumeControl
        case .mute: showsMuteControl
        case .clock: showsClock
        }
    }

    func setEnabled(_ isEnabled: Bool, for widget: TouchBarWidget) {
        switch widget {
        case .dock: break
        case .brightness: showsBrightnessControl = isEnabled
        case .volume: showsVolumeControl = isEnabled
        case .mute: showsMuteControl = isEnabled
        case .clock: showsClock = isEnabled
        }
    }

    /// 只顯示執行中的 app 時每個圖示都會有圓點，沒有區分作用，所以不畫。
    var displaysRunningIndicator: Bool {
        showsRunningIndicator && !showsOnlyRunningApplications
    }

    /// 不畫圓點時圖示可以用滿 Touch Bar 的高度。
    var iconSizeRange: ClosedRange<Double> {
        let maximum = displaysRunningIndicator ? Self.maximumIconSizeWithIndicator : Self.maximumIconSizeWithoutIndicator
        return Self.minimumIconSize...maximum
    }

    /// 圓點重新出現時，把超出上限的圖示大小縮回來。
    private func clampIconSize() {
        let range = iconSizeRange
        if !range.contains(iconSize) {
            iconSize = min(max(iconSize, range.lowerBound), range.upperBound)
        }
    }
}
