import Foundation

/// 使用者可調整的設定，存在 UserDefaults。
/// 登入時自動開啟不在這裡：它的狀態以 SMAppService 為準，見 `LaunchAtLogin`。
final class AppSettings: ObservableObject {
    private enum Key {
        static let showsOnlyRunningApplications = "showsOnlyRunningApplications"
        static let itemSpacing = "itemSpacing"
        static let iconSize = "iconSize"
        static let showsBrightnessControl = "showsBrightnessControl"
        static let showsVolumeControl = "showsVolumeControl"
        static let showsClock = "showsClock"
        static let clockFormat = "clockFormat"
    }

    static let defaultClockFormat = "HH:mm"
    static let itemSpacingRange: ClosedRange<Double> = 0...24
    /// Touch Bar 高 30pt，底部留 4pt 給執行中圓點，圖示最大 26pt。
    static let iconSizeRange: ClosedRange<Double> = 16...26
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
        didSet { defaults.set(showsOnlyRunningApplications, forKey: Key.showsOnlyRunningApplications) }
    }

    /// Touch Bar 上 app 圖示之間的間距（pt）。
    @Published var itemSpacing: Double {
        didSet { defaults.set(itemSpacing, forKey: Key.itemSpacing) }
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
            Key.showsBrightnessControl: false,
            Key.showsVolumeControl: false,
            Key.showsClock: false,
            Key.clockFormat: Self.defaultClockFormat,
        ])

        showsOnlyRunningApplications = defaults.bool(forKey: Key.showsOnlyRunningApplications)
        itemSpacing = defaults.double(forKey: Key.itemSpacing)
        iconSize = defaults.double(forKey: Key.iconSize)
        showsBrightnessControl = defaults.bool(forKey: Key.showsBrightnessControl)
        showsVolumeControl = defaults.bool(forKey: Key.showsVolumeControl)
        showsClock = defaults.bool(forKey: Key.showsClock)
        clockFormat = defaults.string(forKey: Key.clockFormat) ?? Self.defaultClockFormat
    }
}
