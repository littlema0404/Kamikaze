import AppKit

/// 包裝讓 Touch Bar 在任何 app 前景時都能顯示的 private API。
///
/// 公開的 NSTouchBar 只在自己的 app 是 first responder 時出現，
/// 要像 Dock 一樣常駐就得用 system modal touch bar 與 Control Strip 的 private API。
/// 這些 API 隨時可能在新版 macOS 消失，所以全部用 runtime 查找，找不到就回傳 false。
enum SystemTouchBar {
    private static let dfrFoundation = dlopen(
        "/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation",
        RTLD_NOW
    )

    /// 在 Control Strip（Touch Bar 右側）顯示或隱藏 system tray item。
    static func setControlStripPresence(_ isPresent: Bool, for identifier: NSTouchBarItem.Identifier) {
        typealias Function = @convention(c) (CFString, Bool) -> Void
        guard let symbol = dfrSymbol("DFRElementSetControlStripPresenceForIdentifier") else { return }
        unsafeBitCast(symbol, to: Function.self)(identifier.rawValue as CFString, isPresent)
    }

    /// system modal touch bar 顯示時，左側是否要有關閉（X）按鈕。
    static func setShowsCloseBoxWhenFrontmost(_ showsCloseBox: Bool) {
        typealias Function = @convention(c) (Bool) -> Void
        guard let symbol = dfrSymbol("DFRSystemModalShowsCloseBoxWhenFrontMost") else { return }
        unsafeBitCast(symbol, to: Function.self)(showsCloseBox)
    }

    static func addSystemTrayItem(_ item: NSTouchBarItem) {
        callClassMethod(on: NSTouchBarItem.self, selectorName: "addSystemTrayItem:", argument: item)
    }

    static func removeSystemTrayItem(_ item: NSTouchBarItem) {
        callClassMethod(on: NSTouchBarItem.self, selectorName: "removeSystemTrayItem:", argument: item)
    }

    /// 以 system modal 方式顯示 touch bar；`coversControlStrip` 為 true 時占滿整條 Touch Bar。
    @discardableResult
    static func present(
        _ touchBar: NSTouchBar,
        trayIdentifier: NSTouchBarItem.Identifier,
        coversControlStrip: Bool
    ) -> Bool {
        let touchBarClass: AnyClass = NSTouchBar.self
        let identifier = trayIdentifier.rawValue as NSString

        let placementSelector = NSSelectorFromString("presentSystemModalTouchBar:placement:systemTrayItemIdentifier:")
        if let method = class_getClassMethod(touchBarClass, placementSelector) {
            typealias Function = @convention(c) (AnyObject, Selector, NSTouchBar, Int, NSString) -> Void
            let placement = coversControlStrip ? 1 : 0
            unsafeBitCast(method_getImplementation(method), to: Function.self)(
                touchBarClass, placementSelector, touchBar, placement, identifier
            )
            return true
        }

        for selectorName in [
            "presentSystemModalTouchBar:systemTrayItemIdentifier:",
            "presentSystemModalFunctionBar:systemTrayItemIdentifier:",
        ] {
            let selector = NSSelectorFromString(selectorName)
            if let method = class_getClassMethod(touchBarClass, selector) {
                typealias Function = @convention(c) (AnyObject, Selector, NSTouchBar, NSString) -> Void
                unsafeBitCast(method_getImplementation(method), to: Function.self)(
                    touchBarClass, selector, touchBar, identifier
                )
                return true
            }
        }
        return false
    }

    static func dismiss(_ touchBar: NSTouchBar) {
        for selectorName in ["dismissSystemModalTouchBar:", "dismissSystemModalFunctionBar:"] {
            if callClassMethod(on: NSTouchBar.self, selectorName: selectorName, argument: touchBar) {
                return
            }
        }
    }

    private static func dfrSymbol(_ name: String) -> UnsafeMutableRawPointer? {
        guard let dfrFoundation else { return nil }
        return dlsym(dfrFoundation, name)
    }

    @discardableResult
    private static func callClassMethod(on targetClass: AnyClass, selectorName: String, argument: AnyObject) -> Bool {
        let selector = NSSelectorFromString(selectorName)
        guard let method = class_getClassMethod(targetClass, selector) else { return false }
        typealias Function = @convention(c) (AnyObject, Selector, AnyObject) -> Void
        unsafeBitCast(method_getImplementation(method), to: Function.self)(targetClass, selector, argument)
        return true
    }
}
