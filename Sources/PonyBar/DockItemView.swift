import AppKit

/// Touch Bar 上一個 app 的格子：圖示加上執行中的小圓點。
final class DockItemView: NSScrubberItemView {
    static let identifier = NSUserInterfaceItemIdentifier("DockItemView")

    private let iconView = NSImageView()
    private let runningIndicator = NSView()
    private let activeBackground = NSView()
    private var iconSize: CGFloat = 24
    private var showsRunningIndicator = true

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)

        activeBackground.wantsLayer = true
        activeBackground.layer?.cornerRadius = 6
        activeBackground.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.15).cgColor

        iconView.imageScaling = .scaleProportionallyUpOrDown

        runningIndicator.wantsLayer = true
        runningIndicator.layer?.cornerRadius = 1.5
        runningIndicator.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.85).cgColor

        addSubview(activeBackground)
        addSubview(iconView)
        addSubview(runningIndicator)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        activeBackground.frame = bounds.insetBy(dx: 1, dy: 0)
        // 顯示圓點時底部 4pt 留給圓點，圖示在上方剩下的空間置中；不顯示時用滿整個高度。
        let indicatorAreaHeight: CGFloat = showsRunningIndicator ? 4 : 0
        let iconY = indicatorAreaHeight + (bounds.height - indicatorAreaHeight - iconSize) / 2
        iconView.frame = NSRect(x: (bounds.width - iconSize) / 2, y: iconY, width: iconSize, height: iconSize)
        runningIndicator.frame = NSRect(x: (bounds.width - 3) / 2, y: 0.5, width: 3, height: 3)
    }

    /// `showsRunningIndicator` 為 false 時不畫執行中的圓點，圖示也不必為圓點讓出底部空間。
    func configure(with item: DockItem, showsRunningIndicator: Bool, iconSize: CGFloat) {
        self.iconSize = iconSize
        self.showsRunningIndicator = showsRunningIndicator
        needsLayout = true
        let icon = NSWorkspace.shared.icon(forFile: item.url.path)
        icon.size = NSSize(width: 64, height: 64)
        iconView.image = icon
        runningIndicator.isHidden = !(showsRunningIndicator && item.isRunning)
        activeBackground.isHidden = !item.isActive
    }
}

/// 釘選區與執行中區之間的分隔線。
final class DockSeparatorView: NSScrubberItemView {
    static let identifier = NSUserInterfaceItemIdentifier("DockSeparatorView")

    private let line = NSView()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        line.wantsLayer = true
        line.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.35).cgColor
        addSubview(line)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        line.frame = NSRect(x: (bounds.width - 1) / 2, y: 5, width: 1, height: bounds.height - 10)
    }
}
