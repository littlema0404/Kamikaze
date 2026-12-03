#!/usr/bin/env swift
// 產生 PonyBar 的視覺素材（方案 D：馬蹄鐵 Dock）。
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
    static let iconBackground = color(0x0F6E56)
    static let heroBackground = color(0x04342C)
    static let heroHorseshoe = color(0x5DCAA5)
    static let heroTagline = color(0x9FE1CB)
    static let blue = color(0x378ADD)
    static let amber = color(0xEF9F27)
    static let red = color(0xE24B4A)
    static let purple = color(0x7F77DD)
    static let pink = color(0xD4537E)
    static let green = color(0x1D9E75)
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

/// 開口朝上的馬蹄鐵：左右兩條直線往下，底部是半圓。
func horseshoePath(left: CGFloat, right: CGFloat, top: CGFloat, arcCenterY: CGFloat, lineWidth: CGFloat) -> NSBezierPath {
    let radius = (right - left) / 2
    let path = NSBezierPath()
    path.move(to: NSPoint(x: left, y: top))
    path.line(to: NSPoint(x: left, y: arcCenterY))
    // y 軸朝下時，角度從 180° 遞減到 0° 會經過 90°（正下方）。
    path.appendArc(
        withCenter: NSPoint(x: left + radius, y: arcCenterY),
        radius: radius,
        startAngle: 180,
        endAngle: 0,
        clockwise: true
    )
    path.line(to: NSPoint(x: right, y: top))
    path.lineWidth = lineWidth
    path.lineCapStyle = .round
    path.lineJoinStyle = .round
    return path
}

func fillCircle(x: CGFloat, y: CGFloat, radius: CGFloat, color: NSColor) {
    color.setFill()
    NSBezierPath(ovalIn: NSRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)).fill()
}

// MARK: - App icon

/// 依 Apple macOS icon 版型：1024 畫布中，圖示主體是 824×824、圓角約 185 的圓角方形，四周留陰影空間。
func drawAppIcon() {
    let bodyRect = NSRect(x: 100, y: 100, width: 824, height: 824)
    Palette.iconBackground.setFill()
    NSBezierPath(roundedRect: bodyRect, xRadius: 185, yRadius: 185).fill()

    // 以下沿用設計稿的 96 單位座標，對應到主體區（設計稿主體是 4...92）。
    let scale: CGFloat = 824 / 88
    let transform = NSAffineTransform()
    transform.translateX(by: 100 - 4 * scale, yBy: 100 - 4 * scale)
    transform.scale(by: scale)
    transform.concat()

    NSColor.white.setStroke()
    horseshoePath(left: 30, right: 66, top: 24, arcCenterY: 50, lineWidth: 11).stroke()

    let nailRadius: CGFloat = 2.4
    fillCircle(x: 30, y: 31, radius: nailRadius, color: Palette.blue)
    fillCircle(x: 30, y: 45, radius: nailRadius, color: Palette.amber)
    fillCircle(x: 38, y: 63, radius: nailRadius, color: Palette.red)
    fillCircle(x: 66, y: 31, radius: nailRadius, color: Palette.purple)
    fillCircle(x: 66, y: 45, radius: nailRadius, color: Palette.pink)
    fillCircle(x: 58, y: 63, radius: nailRadius, color: Palette.green)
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
    NSColor.black.setStroke()
    horseshoePath(left: 4.5, right: 13.5, top: 3, arcCenterY: 9, lineWidth: 2.4).stroke()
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
    Palette.heroBackground.setFill()
    NSBezierPath(roundedRect: canvas, xRadius: 10, yRadius: 10).fill()

    Palette.heroHorseshoe.setStroke()
    horseshoePath(left: 44, right: 104, top: 26, arcCenterY: 62, lineWidth: 16).stroke()

    let nailRadius: CGFloat = 3.2
    fillCircle(x: 44, y: 36, radius: nailRadius, color: Palette.blue)
    fillCircle(x: 44, y: 56, radius: nailRadius, color: Palette.amber)
    fillCircle(x: 56, y: 82, radius: nailRadius, color: Palette.red)
    fillCircle(x: 104, y: 36, radius: nailRadius, color: Palette.purple)
    fillCircle(x: 104, y: 56, radius: nailRadius, color: Palette.pink)
    fillCircle(x: 92, y: 82, radius: nailRadius, color: .white)

    let title = NSAttributedString(string: "PonyBar", attributes: [
        .font: NSFont.systemFont(ofSize: 26, weight: .semibold),
        .foregroundColor: NSColor.white,
    ])
    title.draw(at: NSPoint(x: 140, y: 36))

    let tagline = NSAttributedString(string: "A lucky little Dock for your Touch Bar", attributes: [
        .font: NSFont.systemFont(ofSize: 11, weight: .regular),
        .foregroundColor: Palette.heroTagline,
    ])
    tagline.draw(at: NSPoint(x: 141, y: 72))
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
