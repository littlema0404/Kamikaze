#!/usr/bin/env swift
// 產生 Kamikaze 的視覺素材（K2：直條加兩個四分之一圓、彼此留縫拼成的 K）。
//
//   swift scripts/generate-assets.swift
//
// 輸出：
//   Resources/AppIcon.icns          app icon
//   Resources/MenuBarIcon.png(@2x)  選單列與 Control Strip 用的 template image
//   docs/hero.png                   README 主視覺
//
// 所有圖形都用和設計稿相同的座標（y 軸朝下）描述，再依輸出尺寸縮放。

import AppKit

let rootURL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let resourcesURL = rootURL.appendingPathComponent("Resources")
let docsURL = rootURL.appendingPathComponent("docs")

// MARK: - 色票

func color(_ hex: UInt32) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: 1
    )
}

enum Palette {
    static let background = color(0x1C1613)
    static let iceBlue = color(0x4E97BD)
    static let cream = color(0xEEDFC4)
}

// MARK: - 繪圖工具

/// 建立 pixelWidth × pixelHeight 的點陣圖，並把座標系設成「設計稿單位、y 軸朝下」。
func render(
    pixelWidth: Int,
    pixelHeight: Int,
    designWidth: CGFloat,
    designHeight: CGFloat,
    draw: () -> Void
) -> NSBitmapImageRep {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelWidth,
        pixelsHigh: pixelHeight,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    let cgContext = context.cgContext
    cgContext.translateBy(x: 0, y: CGFloat(pixelHeight))
    cgContext.scaleBy(x: CGFloat(pixelWidth) / designWidth, y: -CGFloat(pixelHeight) / designHeight)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: cgContext, flipped: true)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return bitmap
}

func writePNG(_ bitmap: NSBitmapImageRep, to url: URL) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try bitmap.representation(using: .png, properties: [:])!.write(to: url)
}

// MARK: - K 字

/// K 由三塊組成：左邊直條、右上實心四分之一圓、右下一束同心弧線，三塊之間留縫。
struct KGeometry {
    var bar: NSRect
    /// 上臂四分之一圓的圓心在左上角，往右下長出去。
    var armCenter: NSPoint
    var armRadius: CGFloat
    /// 下臂弧線的圓心在左下角，從正上方掃到正右方。
    var arcCenter: NSPoint
    var arcRadii: [CGFloat]
    var arcLineWidth: CGFloat

    /// 設計稿 96 單位座標裡的 K，app icon 與主視覺共用。
    static let design = KGeometry(
        bar: NSRect(x: 28, y: 20, width: 10, height: 56),
        armCenter: NSPoint(x: 42, y: 20),
        armRadius: 26,
        arcCenter: NSPoint(x: 42, y: 76),
        arcRadii: [26, 20, 14, 8],
        arcLineWidth: 2.4
    )

    /// 18pt 選單列版本：弧線只留兩道、線條加粗，縮小後才不會糊成一片。
    static let menuBar = KGeometry(
        bar: NSRect(x: 3.5, y: 2, width: 2.4, height: 14),
        armCenter: NSPoint(x: 7, y: 2),
        armRadius: 6,
        arcCenter: NSPoint(x: 7, y: 16),
        arcRadii: [6.5, 3.5],
        arcLineWidth: 1.1
    )

    /// 整個 K 的外框（弧線已轉成可填色的輪廓），填色或漸層都用這條路徑裁切。
    var outline: CGPath {
        let path = CGMutablePath()
        path.addRect(bar)

        // y 軸朝下時，角度遞增會往畫面下方轉，所以 0° 到 90° 是從右邊掃到下面。
        let arm = NSBezierPath()
        arm.move(to: armCenter)
        arm.line(to: NSPoint(x: armCenter.x + armRadius, y: armCenter.y))
        arm.appendArc(withCenter: armCenter, radius: armRadius, startAngle: 0, endAngle: 90, clockwise: false)
        arm.close()
        path.addPath(arm.cgPath)

        for radius in arcRadii {
            let arc = NSBezierPath()
            arc.appendArc(withCenter: arcCenter, radius: radius, startAngle: 270, endAngle: 360, clockwise: false)
            path.addPath(arc.cgPath.copy(strokingWithWidth: arcLineWidth, lineCap: .butt, lineJoin: .miter, miterLimit: 10))
        }
        return path
    }
}

/// 用冰藍到奶油的漸層畫 K，漸層從左下往右上，三塊共用同一道漸層所以顏色連續。
func drawGradientK(_ geometry: KGeometry, from start: NSPoint, to end: NSPoint) {
    let context = NSGraphicsContext.current!.cgContext
    let gradient = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
        colors: [Palette.iceBlue.cgColor, Palette.cream.cgColor] as CFArray,
        locations: [0, 1]
    )!
    context.saveGState()
    context.addPath(geometry.outline)
    context.clip()
    context.drawLinearGradient(gradient, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    context.restoreGState()
}

// MARK: - App icon

/// 依 Apple macOS icon 版型：1024 畫布中，圖示主體是 824×824、圓角約 185 的圓角方形，四周留陰影空間。
func drawAppIcon() {
    let bodyRect = NSRect(x: 100, y: 100, width: 824, height: 824)
    Palette.background.setFill()
    NSBezierPath(roundedRect: bodyRect, xRadius: 185, yRadius: 185).fill()

    // 以下沿用設計稿的 96 單位座標，對應到主體區（設計稿主體是 4...92）。
    let scale: CGFloat = 824 / 88
    let transform = NSAffineTransform()
    transform.translateX(by: 100 - 4 * scale, yBy: 100 - 4 * scale)
    transform.scale(by: scale)
    transform.concat()

    drawGradientK(.design, from: NSPoint(x: 26, y: 80), to: NSPoint(x: 82, y: 16))
}

func generateAppIcon() throws {
    let iconsetURL = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
    try? FileManager.default.removeItem(at: iconsetURL)
    try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

    for points in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let pixels = points * scale
            let bitmap = render(pixelWidth: pixels, pixelHeight: pixels, designWidth: 1024, designHeight: 1024, draw: drawAppIcon)
            let suffix = scale == 1 ? "" : "@2x"
            try writePNG(bitmap, to: iconsetURL.appendingPathComponent("icon_\(points)x\(points)\(suffix).png"))
        }
    }

    let iconutil = Process()
    iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    iconutil.arguments = ["-c", "icns", iconsetURL.path, "-o", resourcesURL.appendingPathComponent("AppIcon.icns").path]
    try iconutil.run()
    iconutil.waitUntilExit()
    precondition(iconutil.terminationStatus == 0, "iconutil failed")
    try FileManager.default.removeItem(at: iconsetURL)
}

// MARK: - 選單列 icon

/// 18×18 pt 的 template image：只有 alpha 有意義，系統會依選單列深淺自動上色。
func drawMenuBarIcon() {
    let context = NSGraphicsContext.current!.cgContext
    context.addPath(KGeometry.menuBar.outline)
    context.setFillColor(NSColor.black.cgColor)
    context.fillPath()
}

func generateMenuBarIcon() throws {
    for scale in [1, 2] {
        let pixels = 18 * scale
        let bitmap = render(pixelWidth: pixels, pixelHeight: pixels, designWidth: 18, designHeight: 18, draw: drawMenuBarIcon)
        let suffix = scale == 1 ? "" : "@2x"
        try writePNG(bitmap, to: resourcesURL.appendingPathComponent("MenuBarIcon\(suffix).png"))
    }
}

// MARK: - README 主視覺

func drawHero() {
    let canvas = NSRect(x: 0, y: 0, width: 400, height: 130)
    Palette.background.setFill()
    NSBezierPath(roundedRect: canvas, xRadius: 10, yRadius: 10).fill()

    // K 在設計稿座標佔 x 28...68、y 20...76，放大 1.6 倍後左上角對齊 (40, 20)。
    NSGraphicsContext.saveGraphicsState()
    let scale: CGFloat = 1.6
    let transform = NSAffineTransform()
    transform.translateX(by: 40 - 28 * scale, yBy: 20 - 20 * scale)
    transform.scale(by: scale)
    transform.concat()
    drawGradientK(.design, from: NSPoint(x: 26, y: 80), to: NSPoint(x: 82, y: 16))
    NSGraphicsContext.restoreGraphicsState()

    let serifDescriptor = NSFont.systemFont(ofSize: 34, weight: .medium).fontDescriptor.withDesign(.serif)!
    let title = NSAttributedString(string: "kamikaze", attributes: [
        .font: NSFont(descriptor: serifDescriptor, size: 34)!,
        .foregroundColor: Palette.cream,
    ])
    title.draw(at: NSPoint(x: 140, y: 30))

    let tagline = NSAttributedString(string: "DOCK // TOUCH BAR", attributes: [
        .font: NSFont.systemFont(ofSize: 10, weight: .medium),
        .foregroundColor: Palette.iceBlue,
        .kern: 3,
    ])
    tagline.draw(at: NSPoint(x: 142, y: 80))
}

func generateHero() throws {
    let bitmap = render(pixelWidth: 1600, pixelHeight: 520, designWidth: 400, designHeight: 130, draw: drawHero)
    try writePNG(bitmap, to: docsURL.appendingPathComponent("hero.png"))
}

// MARK: - 執行

try generateAppIcon()
try generateMenuBarIcon()
try generateHero()
print("Generated assets in \(resourcesURL.path) and \(docsURL.path)")
