/// Touch Bar 上可以排順序、開關的項目。
enum TouchBarWidget: String, CaseIterable, Identifiable {
    case dock
    case brightness
    case volume
    case mute
    case clock

    /// 第一次使用、或之後新增項目時的預設順序。
    static let defaultOrder: [TouchBarWidget] = [.dock, .brightness, .volume, .mute, .clock]

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dock: "Dock"
        case .brightness: String(localized: "Brightness")
        case .volume: String(localized: "Volume")
        case .mute: String(localized: "Mute")
        case .clock: String(localized: "Clock")
        }
    }

    var symbolName: String {
        switch self {
        case .dock: "dock.rectangle"
        case .brightness: "sun.max.fill"
        case .volume: "speaker.wave.2.fill"
        case .mute: "speaker.slash.fill"
        case .clock: "clock"
        }
    }

    /// 依儲存的值還原順序：略過認不得的值、去掉重複，沒出現的項目依預設順序補在最後。
    /// 之後新增項目時，舊設定不必轉換。
    static func order(from rawValues: [String]) -> [TouchBarWidget] {
        var order: [TouchBarWidget] = []
        for widget in rawValues.compactMap(TouchBarWidget.init(rawValue:)) where !order.contains(widget) {
            order.append(widget)
        }
        for widget in defaultOrder where !order.contains(widget) {
            order.append(widget)
        }
        return order
    }
}
