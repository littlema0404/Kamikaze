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
        static let showsClock = "showsClock"
        static let clockFormat = "clockFormat"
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

    @Published var showsClock: Bool {
        didSet { defaults.set(showsClock, forKey: Key.showsClock) }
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
        ])

        showsOnlyRunningApplications = defaults.bool(forKey: Key.showsOnlyRunningApplications)
        itemSpacing = defaults.double(forKey: Key.itemSpacing)
        showsRunningIndicator = defaults.bool(forKey: Key.showsRunningIndicator)
        iconSize = defaults.double(forKey: Key.iconSize)
        showsBrightnessControl = defaults.bool(forKey: Key.showsBrightnessControl)
        showsVolumeControl = defaults.bool(forKey: Key.showsVolumeControl)
        showsClock = defaults.bool(forKey: Key.showsClock)
        clockFormat = defaults.string(forKey: Key.clockFormat) ?? Self.defaultClockFormat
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
