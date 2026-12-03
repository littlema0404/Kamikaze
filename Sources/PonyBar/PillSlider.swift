import AppKit

/// Touch Bar 上的膠囊填色 slider：填色長度代表目前的值，左側圖示、右側百分比都畫在膠囊裡，沒有圓鈕，整條都能拖。
///
/// Touch Bar 的觸控不會變成滑鼠事件，所以直接處理 direct touch：手指碰到哪裡，值就跳到哪裡。
final class PillSlider: NSControl {
    private static let height: CGFloat = 26
    private static let trackColor = NSColor(white: 0.23, alpha: 1)
    private static let fillColor = NSColor(white: 0.9, alpha: 1)
    private static let iconPointSize: CGFloat = 13
    private static let horizontalInset: CGFloat = 10
    /// 拖動時的最小單位（5%）。
    private static let step: Double = 0.05

    private let width: CGFloat

    /// 0...1
    var value: Double = 0 {
        didSet {
            value = min(max(value, 0), 1)
            if value != oldValue {
                needsDisplay = true
            }
        }
    }

    /// 膠囊左側的 SF Symbol，例如音量大小改變時換成不同聲波數的喇叭。
    var symbolName: String {
        didSet {
            if symbolName != oldValue {
                needsDisplay = true
            }
        }
    }

    init(symbolName: String, width: CGFloat, target: AnyObject, action: Selector) {
        self.symbolName = symbolName
        self.width = width
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: Self.height))
        self.target = target
        self.action = action
        allowedTouchTypes = [.direct]
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: width, height: Self.height)
    }

    // MARK: - 繪製

    override func draw(_ dirtyRect: NSRect) {
        let pillRect = NSRect(
            x: 0,
            y: (bounds.height - Self.height) / 2,
            width: bounds.width,
            height: Self.height
        )
        let pillPath = NSBezierPath(roundedRect: pillRect, xRadius: Self.height / 2, yRadius: Self.height / 2)

        Self.trackColor.setFill()
        pillPath.fill()

        let fillWidth = pillRect.width * value
        NSGraphicsContext.saveGraphicsState()
        pillPath.addClip()
        Self.fillColor.setFill()
        NSRect(x: pillRect.minX, y: pillRect.minY, width: fillWidth, height: pillRect.height).fill()
        NSGraphicsContext.restoreGraphicsState()

        drawIcon(in: pillRect, fillWidth: fillWidth)
        drawPercentage(in: pillRect, fillWidth: fillWidth)
    }

    /// 文字或圖示落在填色區時用深色，否則用淺色，兩種底色上都看得清楚。
    private func foregroundColor(forContentEndingAt maxX: CGFloat, fillWidth: CGFloat) -> NSColor {
        fillWidth >= maxX ? NSColor(white: 0.11, alpha: 1) : NSColor(white: 0.68, alpha: 1)
    }

    private func drawIcon(in pillRect: NSRect, fillWidth: CGFloat) {
        let baseImage = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)
        let iconMaxX = pillRect.minX + Self.horizontalInset + Self.iconPointSize
        let configuration = NSImage.SymbolConfiguration(pointSize: Self.iconPointSize, weight: .semibold)
            .applying(.init(paletteColors: [foregroundColor(forContentEndingAt: iconMaxX, fillWidth: fillWidth)]))
        guard let image = baseImage?.withSymbolConfiguration(configuration) else { return }

        let iconRect = NSRect(
            x: pillRect.minX + Self.horizontalInset,
            y: pillRect.midY - image.size.height / 2,
            width: image.size.width,
            height: image.size.height
        )
        image.draw(in: iconRect)
    }

    private func drawPercentage(in pillRect: NSRect, fillWidth: CGFloat) {
        let text = "\(Int((value * 100).rounded()))%"
        let textMaxX = pillRect.maxX - Self.horizontalInset
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium),
            .foregroundColor: foregroundColor(forContentEndingAt: textMaxX, fillWidth: fillWidth),
        ]
        let size = text.size(withAttributes: attributes)
        text.draw(
            at: NSPoint(x: textMaxX - size.width, y: pillRect.midY - size.height / 2),
            withAttributes: attributes
        )
    }

    // MARK: - 觸控

    override func touchesBegan(with event: NSEvent) {
        updateValue(with: event, phase: .began)
    }

    override func touchesMoved(with event: NSEvent) {
        updateValue(with: event, phase: .moved)
    }

    private func updateValue(with event: NSEvent, phase: NSTouch.Phase) {
        guard let touch = event.touches(matching: phase, in: self).first, bounds.width > 0 else { return }
        let rawValue = Double(touch.location(in: self).x / bounds.width)
        let steppedValue = (rawValue / Self.step).rounded() * Self.step
        // 手指在同一格內移動不重複設定系統亮度或音量。
        if steppedValue != value {
            value = steppedValue
            sendAction(action, to: target)
        }
    }
}
