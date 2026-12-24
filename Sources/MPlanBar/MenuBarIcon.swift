import AppKit

/// 菜单栏图标：环形进度 / 胶囊进度条（参考 macOS 电量指示的视觉语言，但不做成电池造型）
enum MenuBarIcon {
    enum Style {
        /// 圆环
        case ring
        /// 圆环，中心内嵌余量数值
        case ringValue
        /// 横向胶囊进度条
        case bar
    }

    /// percent 为 nil 时只画轨道（灰色）
    /// warnAt：低于等于该值时变红（对应设置里的「低额度预警阈值」）
    static func make(style: Style, percent: Int?, warnAt: Int = 20) -> NSImage {
        switch style {
        case .ring: return makeRing(percent: percent, warnAt: warnAt)
        case .ringValue: return makeRingWithValue(percent: percent, warnAt: warnAt)
        case .bar: return makeBar(percent: percent, warnAt: warnAt)
        }
    }

    // MARK: - 环形

    private static func makeRing(percent: Int?, warnAt: Int) -> NSImage {
        let size: CGFloat = 18
        let lineWidth: CGFloat = 3.1
        let fraction: Double
        let color: NSColor

        if let p = percent {
            let clamped = Double(max(0, min(100, p)))
            fraction = clamped / 100
            color = semanticColor(for: Int(clamped), warnAt: warnAt)
        } else {
            fraction = 0
            color = .systemGray
        }

        let img = NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
            let center = CGPoint(x: size / 2, y: size / 2)
            let radius = (size - lineWidth) / 2 - 0.25

            // 底环（轨道）：跟随外观的浅灰，浅色/深色菜单栏下都清晰
            let track = NSBezierPath()
            track.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
            track.lineWidth = lineWidth
            track.lineCapStyle = .round
            NSColor.labelColor.withAlphaComponent(0.26).setStroke()
            track.stroke()

            // 进度弧：从顶部顺时针，圆头收边
            if fraction > 0.001 {
                let arc = NSBezierPath()
                arc.appendArc(
                    withCenter: center,
                    radius: radius,
                    startAngle: 90,
                    endAngle: 90 - 360 * fraction,
                    clockwise: true
                )
                arc.lineWidth = lineWidth
                arc.lineCapStyle = .round
                color.setStroke()
                arc.stroke()
            }
            return true
        }
        img.isTemplate = false
        return img
    }

    // MARK: - 环形（中心内嵌数值）

    private static func makeRingWithValue(percent: Int?, warnAt: Int) -> NSImage {
        let size: CGFloat = 20
        let lineWidth: CGFloat = 2.4
        let fraction: Double
        let color: NSColor

        if let p = percent {
            let clamped = Double(max(0, min(100, p)))
            fraction = clamped / 100
            color = semanticColor(for: Int(clamped), warnAt: warnAt)
        } else {
            fraction = 0
            color = .systemGray
        }

        let img = NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
            let center = CGPoint(x: size / 2, y: size / 2)
            let radius = (size - lineWidth) / 2 - 0.25

            let track = NSBezierPath()
            track.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
            track.lineWidth = lineWidth
            track.lineCapStyle = .round
            NSColor.labelColor.withAlphaComponent(0.26).setStroke()
            track.stroke()

            if fraction > 0.001 {
                let arc = NSBezierPath()
                arc.appendArc(
                    withCenter: center,
                    radius: radius,
                    startAngle: 90,
                    endAngle: 90 - 360 * fraction,
                    clockwise: true
                )
                arc.lineWidth = lineWidth
                arc.lineCapStyle = .round
                color.setStroke()
                arc.stroke()
            }

            if let p = percent {
                let clamped = max(0, min(100, p))
                // 环内空间很小：从 8.5pt 起按实际文字宽度自动缩小，保证 100 也能放进环内
                let maxTextWidth = size - (lineWidth + 1.6) * 2
                var fontSize: CGFloat = 8.5
                var text = valueText(clamped, fontSize: fontSize, color: color)
                while text.size().width > maxTextWidth, fontSize > 5.5 {
                    fontSize -= 0.5
                    text = valueText(clamped, fontSize: fontSize, color: color)
                }
                let textSize = text.size()
                text.draw(at: NSPoint(
                    x: (size - textSize.width) / 2,
                    y: (size - textSize.height) / 2
                ))
            }
            return true
        }
        img.isTemplate = false
        return img
    }

    private static func valueText(_ percent: Int, fontSize: CGFloat, color: NSColor) -> NSAttributedString {
        NSAttributedString(
            string: "\(percent)",
            attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .bold),
                .foregroundColor: color
            ]
        )
    }

    // MARK: - 胶囊进度条

    private static func makeBar(percent: Int?, warnAt: Int) -> NSImage {
        let width: CGFloat = 30
        let height: CGFloat = 12
        let inset: CGFloat = 2.0
        let fraction: Double
        let color: NSColor

        if let p = percent {
            let clamped = Double(max(0, min(100, p)))
            fraction = clamped / 100
            color = semanticColor(for: Int(clamped), warnAt: warnAt)
        } else {
            fraction = 0
            color = .systemGray
        }

        let img = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            let outer = NSRect(x: 0.6, y: 0.6, width: width - 1.2, height: height - 1.2)
            let outerRadius = outer.height / 2

            // 外轮廓：细描边胶囊
            let outline = NSBezierPath(roundedRect: outer, xRadius: outerRadius, yRadius: outerRadius)
            outline.lineWidth = 1.1
            NSColor.labelColor.withAlphaComponent(0.5).setStroke()
            outline.stroke()

            // 内轨道
            let inner = outer.insetBy(dx: inset, dy: inset)
            let innerRadius = inner.height / 2
            let trackPath = NSBezierPath(roundedRect: inner, xRadius: innerRadius, yRadius: innerRadius)
            NSColor.labelColor.withAlphaComponent(0.14).setFill()
            trackPath.fill()

            // 填充：按余量比例，最小留一个圆点，避免 1% 时完全看不见
            if fraction > 0.001 {
                let fillWidth = max(inner.height, inner.width * CGFloat(fraction))
                let fillRect = NSRect(
                    x: inner.minX,
                    y: inner.minY,
                    width: min(fillWidth, inner.width),
                    height: inner.height
                )
                let fillRadius = min(innerRadius, fillRect.width / 2)
                let fillPath = NSBezierPath(
                    roundedRect: fillRect,
                    xRadius: fillRadius,
                    yRadius: fillRadius
                )
                color.setFill()
                fillPath.fill()
            }
            return true
        }
        img.isTemplate = false
        return img
    }

    // MARK: - 语义色（与面板保持一致）

    static func semanticColor(for percent: Int, warnAt: Int) -> NSColor {
        if percent <= warnAt {
            return NSColor(red: 1.00, green: 0.33, blue: 0.30, alpha: 1)
        }
        if percent <= 50 {
            return NSColor(red: 1.00, green: 0.72, blue: 0.18, alpha: 1)
        }
        return NSColor(red: 0.20, green: 0.78, blue: 0.42, alpha: 1)
    }
}
