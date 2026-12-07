import AppKit

extension NSImage {
    /// 選單列與 Control Strip 用的 K 字 template image（由 scripts/generate-assets.swift 產生）。
    /// 直接執行 SwiftPM binary 時沒有 app bundle 的 Resources，改用 SF Symbol。
    static var kamikazeTemplate: NSImage {
        let image = NSImage(named: "MenuBarIcon")
            ?? NSImage(systemSymbolName: "dock.rectangle", accessibilityDescription: "Kamikaze")!
        image.isTemplate = true
        image.accessibilityDescription = "Kamikaze"
        return image
    }
}
