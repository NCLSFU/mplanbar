#!/usr/bin/env swift
// 生成 MPlanBar 应用图标（.iconset → 由 iconutil 转成 .icns）
//
// 用法：
//   swiftc -O Scripts/make_icon.swift -o /tmp/make_icon
//   /tmp/make_icon <输出目录> [wave|ring]
//
// 配色取自 MiniMax 官方品牌规范（minimax.io/brand-vi）的主渐变 #FF3763 → #FF7038，
// 图形元素呼应其 logo 的「高低不同的圆角竖条」波形语言（自行编排，非官方 logo 复刻）。
//
// 变体：
//   ring（默认）—— 白色环形进度（70%）+ 环内三根波形竖条
//   wave        —— 白色波形竖条 + 下方小字 mmx

import AppKit
import CoreGraphics
import CoreText
import Foundation
import ImageIO

// MARK: - 品牌色

enum Brand {
    static let pink = (r: 1.0, g: 0.216, b: 0.388)     // #FF3763
    static let orange = (r: 1.0, g: 0.439, b: 0.220)   // #FF7038
}

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [r, g, b, a])!
}

// MARK: - 几何

/// 超椭圆（n = 5），比普通圆角矩形更接近 macOS 图标的连续曲率
func squirclePath(in rect: CGRect, n: CGFloat = 5, steps: Int = 720) -> CGPath {
    let path = CGMutablePath()
    let a = rect.width / 2
    let b = rect.height / 2
    let cx = rect.midX
    let cy = rect.midY
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
        let ct = cos(t), st = sin(t)
        let x = cx + a * copysign(pow(abs(ct), 2 / n), ct)
        let y = cy + b * copysign(pow(abs(st), 2 / n), st)
        if i == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
    }
    path.closeSubpath()
    return path
}

/// 一组圆头竖条（波形）
func drawBars(
    ctx: CGContext,
    center: CGPoint,
    heights: [CGFloat],
    spacing: CGFloat,
    barWidth: CGFloat,
    alpha: CGFloat = 1
) {
    let count = CGFloat(heights.count)
    let firstX = center.x - spacing * (count - 1) / 2
    ctx.saveGState()
    ctx.setLineWidth(barWidth)
    ctx.setLineCap(.round)
    ctx.setStrokeColor(color(1, 1, 1, alpha))
    for (i, h) in heights.enumerated() {
        let x = firstX + spacing * CGFloat(i)
        ctx.move(to: CGPoint(x: x, y: center.y - h / 2))
        ctx.addLine(to: CGPoint(x: x, y: center.y + h / 2))
    }
    ctx.strokePath()
    ctx.restoreGState()
}

/// 居中绘制一行小字
func drawCenteredText(ctx: CGContext, _ text: String, centerY: CGFloat, size: CGFloat, kern: CGFloat = 0) {
    let base = NSFont.systemFont(ofSize: size, weight: .bold)
    let font: NSFont
    if let descriptor = base.fontDescriptor.withDesign(.rounded),
       let rounded = NSFont(descriptor: descriptor, size: size) {
        font = rounded
    } else {
        font = base
    }
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: CGColor.white,
        .kern: kern,
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs) as CFAttributedString)
    let bounds = CTLineGetBoundsWithOptions(line, .useOpticalBounds)
    ctx.saveGState()
    ctx.textPosition = CGPoint(x: 512 - bounds.width / 2 - bounds.origin.x, y: centerY - bounds.height / 2 - bounds.origin.y)
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

// MARK: - 绘制（在 1024 逻辑坐标系里作画）

enum Variant: String { case wave, ring }

func drawIcon(size: Int, variant: Variant) -> CGImage {
    let s = CGFloat(size) / 1024
    let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.scaleBy(x: s, y: s)
    ctx.setAllowsAntialiasing(true)
    ctx.interpolationQuality = .high

    // 底板：留出边距给投影
    let plate = CGRect(x: 92, y: 92, width: 840, height: 840)
    let platePath = squirclePath(in: plate)

    // 投影
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -16), blur: 30, color: color(0.40, 0.04, 0.12, 0.36))
    ctx.setFillColor(color(Brand.pink.r, Brand.pink.g, Brand.pink.b))
    ctx.addPath(platePath)
    ctx.fillPath()
    ctx.restoreGState()

    // 品牌主渐变（左上 → 右下）
    ctx.saveGState()
    ctx.addPath(platePath)
    ctx.clip()
    let bg = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [
            color(Brand.pink.r, Brand.pink.g, Brand.pink.b),
            color(1.0, 0.325, 0.300),
            color(Brand.orange.r, Brand.orange.g, Brand.orange.b),
        ] as CFArray,
        locations: [0.0, 0.5, 1.0]
    )!
    ctx.drawLinearGradient(
        bg,
        start: CGPoint(x: plate.minX, y: plate.maxY),
        end: CGPoint(x: plate.maxX, y: plate.minY),
        options: []
    )
    // 左上角提亮，增加通透感
    let glow = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [color(1, 1, 1, 0.24), color(1, 1, 1, 0.0)] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawRadialGradient(
        glow,
        startCenter: CGPoint(x: plate.minX + 80, y: plate.maxY - 60),
        startRadius: 0,
        endCenter: CGPoint(x: plate.minX + 80, y: plate.maxY - 60),
        endRadius: 640,
        options: []
    )
    // 底部压暗一点，让图形更稳
    let shade = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [color(0.45, 0.0, 0.08, 0.20), color(0.45, 0.0, 0.08, 0.0)] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawLinearGradient(shade, start: CGPoint(x: 0, y: plate.minY), end: CGPoint(x: 0, y: plate.midY), options: [])
    ctx.restoreGState()

    // 底板内描边
    ctx.saveGState()
    ctx.addPath(platePath)
    ctx.clip()
    ctx.addPath(platePath)
    ctx.setStrokeColor(color(1, 1, 1, 0.22))
    ctx.setLineWidth(6)
    ctx.strokePath()
    ctx.restoreGState()

    switch variant {
    case .wave:
        // 白色波形 + 下方 mmx 小字
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 18, color: color(0.45, 0.02, 0.10, 0.32))
        drawBars(
            ctx: ctx,
            center: CGPoint(x: 512, y: 628),
            heights: [170, 320, 420, 270, 150],
            spacing: 114,
            barWidth: 72
        )
        ctx.restoreGState()
        drawCenteredText(ctx: ctx, "mmx", centerY: 262, size: 168, kern: 4)

    case .ring:
        let center = CGPoint(x: 512, y: 512)
        let radius: CGFloat = 240
        let lineWidth: CGFloat = 84
        let start = CGFloat.pi / 2
        let sweep = 2 * CGFloat.pi * 0.70

        // 轨道
        ctx.saveGState()
        ctx.setLineWidth(lineWidth)
        ctx.setLineCap(.round)
        ctx.setStrokeColor(color(1, 1, 1, 0.28))
        ctx.addArc(center: center, radius: radius, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
        ctx.strokePath()
        ctx.restoreGState()

        // 进度弧
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 18, color: color(0.45, 0.02, 0.10, 0.34))
        ctx.setLineWidth(lineWidth)
        ctx.setLineCap(.round)
        ctx.setStrokeColor(color(1, 1, 1))
        ctx.addArc(center: center, radius: radius, startAngle: start, endAngle: start - sweep, clockwise: true)
        ctx.strokePath()
        ctx.restoreGState()

        // 环内波形
        drawBars(
            ctx: ctx,
            center: center,
            heights: [96, 176, 128],
            spacing: 84,
            barWidth: 44
        )
    }

    return ctx.makeImage()!
}

// MARK: - 输出

func writePNG(_ image: CGImage, to url: URL) {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else { return }
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
}

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
let variant = Variant(rawValue: CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "ring") ?? .ring
let iconset = URL(fileURLWithPath: outDir).appendingPathComponent("AppIcon.iconset")
try? FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

// iconset 规范命名：尺寸 + @2x
let specs: [(String, Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32),
    ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256),
    ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]
for (name, px) in specs {
    writePNG(drawIcon(size: px, variant: variant), to: iconset.appendingPathComponent("\(name).png"))
}

// 额外输出一张 1024 预览，方便肉眼检查
writePNG(
    drawIcon(size: 1024, variant: variant),
    to: URL(fileURLWithPath: outDir).appendingPathComponent("AppIcon-preview-\(variant.rawValue).png")
)

print("iconset 已生成（\(variant.rawValue)）：\(iconset.path)")
