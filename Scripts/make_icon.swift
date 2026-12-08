#!/usr/bin/env swift
// 生成 MPlanBar 应用图标（.iconset → 由 iconutil 转成 .icns）
//
// 用法：swiftc -O Scripts/make_icon.swift -o /tmp/make_icon && /tmp/make_icon <输出目录>
//
// 设计：macOS 风格超椭圆底板 + 蓝紫渐变 + 白色环形进度（圆头线端），
// 与菜单栏的环形 / 进度条样式呼应。所有尺寸从同一套矢量绘制，缩放无损。

import CoreGraphics
import Foundation
import ImageIO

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

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [r, g, b, a])!
}

// MARK: - 绘制（在 1024 逻辑坐标系里作画）

func drawIcon(size: Int) -> CGImage {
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
    ctx.setShadow(offset: CGSize(width: 0, height: -16), blur: 30, color: color(0.05, 0.06, 0.20, 0.34))
    ctx.setFillColor(color(0.25, 0.26, 0.86))
    ctx.addPath(platePath)
    ctx.fillPath()
    ctx.restoreGState()

    // 背景渐变
    ctx.saveGState()
    ctx.addPath(platePath)
    ctx.clip()
    let bg = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [color(0.43, 0.62, 1.00), color(0.36, 0.38, 0.94), color(0.24, 0.22, 0.80)] as CFArray,
        locations: [0.0, 0.55, 1.0]
    )!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: plate.maxY), end: CGPoint(x: 0, y: plate.minY), options: [])
    // 右上角提亮，让底板更有体积感
    let glow = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [color(1, 1, 1, 0.26), color(1, 1, 1, 0.0)] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawRadialGradient(
        glow,
        startCenter: CGPoint(x: plate.maxX - 60, y: plate.maxY - 40),
        startRadius: 0,
        endCenter: CGPoint(x: plate.maxX - 60, y: plate.maxY - 40),
        endRadius: 620,
        options: []
    )
    // 顶部高光
    let sheen = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [color(1, 1, 1, 0.20), color(1, 1, 1, 0.0)] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawLinearGradient(sheen, start: CGPoint(x: 0, y: plate.maxY), end: CGPoint(x: 0, y: plate.midY + 60), options: [])
    ctx.restoreGState()

    // 底板内描边
    ctx.saveGState()
    ctx.addPath(platePath)
    ctx.clip()
    ctx.addPath(platePath)
    ctx.setStrokeColor(color(1, 1, 1, 0.20))
    ctx.setLineWidth(6)
    ctx.strokePath()
    ctx.restoreGState()

    // 环形进度：12 点钟方向起，顺时针 70%
    let center = CGPoint(x: 512, y: 512)
    let radius: CGFloat = 232
    let lineWidth: CGFloat = 86
    let start = CGFloat.pi / 2
    let sweep = 2 * CGFloat.pi * 0.70

    // 轨道
    ctx.saveGState()
    ctx.setLineWidth(lineWidth)
    ctx.setLineCap(.round)
    ctx.setStrokeColor(color(1, 1, 1, 0.26))
    ctx.addArc(center: center, radius: radius, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
    ctx.strokePath()
    ctx.restoreGState()

    // 进度弧（带柔和投影）
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 18, color: color(0.05, 0.05, 0.30, 0.35))
    ctx.setLineWidth(lineWidth)
    ctx.setLineCap(.round)
    ctx.setStrokeColor(color(1, 1, 1))
    ctx.addArc(center: center, radius: radius, startAngle: start, endAngle: start - sweep, clockwise: true)
    ctx.strokePath()
    ctx.restoreGState()

    return ctx.makeImage()!
}

// MARK: - 输出

func writePNG(_ image: CGImage, to url: URL) {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else { return }
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
}

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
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
    writePNG(drawIcon(size: px), to: iconset.appendingPathComponent("\(name).png"))
}

// 额外输出一张 1024 预览，方便肉眼检查
writePNG(drawIcon(size: 1024), to: URL(fileURLWithPath: outDir).appendingPathComponent("AppIcon-preview.png"))

print("iconset 已生成：\(iconset.path)")
