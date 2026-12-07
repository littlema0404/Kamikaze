import CoreGraphics
import Foundation

/// 讀寫內建螢幕亮度。
///
/// 公開 API 沒有能調內建螢幕亮度的方法，這裡用系統亮度鍵背後的 DisplayServices private framework。
enum DisplayBrightness {
    private typealias GetBrightnessFunction = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrightnessFunction = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private static let displayServices = dlopen(
        "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices",
        RTLD_NOW
    )

    private static let getBrightnessFunction: GetBrightnessFunction? = displayServices
        .flatMap { dlsym($0, "DisplayServicesGetBrightness") }
        .map { unsafeBitCast($0, to: GetBrightnessFunction.self) }

    private static let setBrightnessFunction: SetBrightnessFunction? = displayServices
        .flatMap { dlsym($0, "DisplayServicesSetBrightness") }
        .map { unsafeBitCast($0, to: SetBrightnessFunction.self) }

    static var isAvailable: Bool {
        getBrightnessFunction != nil && setBrightnessFunction != nil && builtInDisplayID != nil
    }

    /// 0...1；讀不到時回傳 nil。
    static var brightness: Float? {
        guard let getBrightnessFunction, let builtInDisplayID else { return nil }
        var brightness: Float = 0
        return getBrightnessFunction(builtInDisplayID, &brightness) == 0 ? brightness : nil
    }

    static func setBrightness(_ brightness: Float) {
        guard let setBrightnessFunction, let builtInDisplayID else { return }
        _ = setBrightnessFunction(builtInDisplayID, min(max(brightness, 0), 1))
    }

    private static var builtInDisplayID: CGDirectDisplayID? {
        var displayCount: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &displayCount) == .success, displayCount > 0 else { return nil }
        var displayIDs = [CGDirectDisplayID](repeating: 0, count: Int(displayCount))
        guard CGGetOnlineDisplayList(displayCount, &displayIDs, &displayCount) == .success else { return nil }
        return displayIDs.first { CGDisplayIsBuiltin($0) != 0 }
    }
}
