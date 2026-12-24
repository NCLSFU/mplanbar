import AppKit

/// 把菜单栏要显示的内容合成成**一张** NSImage。
///
/// 之前是在 `MenuBarExtra` 的 label 里用 HStack 拼多个 Image / Text，
/// 实测多选后状态栏仍然只显示一个图标：macOS 状态栏项的宽度不会随 label
/// 内容变化重新测量，而且 label 视图在设置变更时经常不重建，多出来的图标被裁掉。
///
/// 统一渲染成单张图片后，宽度由图片尺寸决定；调用方再用 `.id(...)`
/// 在内容变化时强制重建 label，状态栏项就会按新宽度重新布局。
enum MenuBarLabelRenderer {
    private static let height: CGFloat = 18
    private static let iconSpacing: CGFloat = 4
    private static let itemSpacing: CGFloat = 7

    /// 进度图标（可带百分比数字），多项并排
    static func icons(
        style: MenuBarIcon.Style,
        showNumbers: Bool,
        metrics: [MenuBarMetric],
        warnAt: Int
    ) -> NSImage {
        // ringValue 的数值画在圆环内部，尺寸略大以容纳 1~3 位数字
        let isInlineValue = style == .ringValue
        let iconSize: NSSize
        if isInlineValue {
            iconSize = NSSize(width: 20, height: 20)
        } else if style == .ring {
            iconSize = NSSize(width: 18, height: 18)
        } else {
            iconSize = NSSize(width: 30, height: 12)
        }
        let canvasHeight: CGFloat = isInlineValue ? 20 : height
        // 内嵌模式下数值已经由图标绘制，不再在右侧附加百分比
        let drawsNumberBeside = showNumbers && !isInlineValue

        let font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)

        // 先量出每项宽度，再决定整张图尺寸
        var numbers: [NSAttributedString] = []
        var widths: [CGFloat] = []
        for metric in metrics {
            var width = iconSize.width
            if drawsNumberBeside, let percent = metric.percent {
                let attributed = NSAttributedString(
                    string: "\(percent)%",
                    attributes: [
                        .font: font,
                        .foregroundColor: MenuBarIcon.semanticColor(for: percent, warnAt: warnAt)
                    ]
                )
                numbers.append(attributed)
                width += iconSpacing + ceil(attributed.size().width)
            } else {
                numbers.append(NSAttributedString(string: ""))
            }
            widths.append(width)
        }

        let totalWidth = widths.reduce(0, +)
            + itemSpacing * CGFloat(max(0, metrics.count - 1))
        let size = NSSize(width: max(1, ceil(totalWidth)), height: canvasHeight)

        let image = NSImage(size: size, flipped: false) { _ in
            var x: CGFloat = 0
            for (index, metric) in metrics.enumerated() {
                let icon = MenuBarIcon.make(style: style, percent: metric.percent, warnAt: warnAt)
                icon.draw(
                    in: NSRect(
                        x: x,
                        y: (canvasHeight - iconSize.height) / 2,
                        width: iconSize.width,
                        height: iconSize.height
                    )
                )
                x += iconSize.width

                let number = numbers[index]
                if number.length > 0 {
                    x += iconSpacing
                    let textSize = number.size()
                    number.draw(at: NSPoint(x: x, y: (canvasHeight - textSize.height) / 2))
                    x += ceil(textSize.width)
                }

                if index < metrics.count - 1 {
                    x += itemSpacing
                }
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    /// 文字模板模式
    static func text(_ string: String, isWarning: Bool) -> NSImage {
        let attributed = NSAttributedString(
            string: (isWarning ? "⚠️ " : "") + string,
            attributes: [
                .font: NSFont.systemFont(ofSize: 11.5, weight: .medium),
                .foregroundColor: NSColor.labelColor
            ]
        )
        let textSize = attributed.size()
        let size = NSSize(width: max(1, ceil(textSize.width) + 1), height: height)

        let image = NSImage(size: size, flipped: false) { _ in
            attributed.draw(at: NSPoint(x: 0, y: (height - textSize.height) / 2))
            return true
        }
        image.isTemplate = false
        return image
    }
}
