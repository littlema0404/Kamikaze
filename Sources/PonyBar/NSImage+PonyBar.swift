import AppKit

extension NSImage {
    /// 選單列與 Control Strip 用的馬蹄鐵 template image（由 scripts/generate-assets.swift 產生）。
    /// 直接執行 SwiftPM binary 時沒有 app bundle 的 Resources，改用 SF Symbol。
    static var ponyBarTemplate: NSImage {
        let image = NSImage(named: "MenuBarIcon")
            ?? NSImage(systemSymbolName: "dock.rectangle", accessibilityDescription: "PonyBar")!
        image.isTemplate = true
        image.accessibilityDescription = "PonyBar"
        return image
    }
}
