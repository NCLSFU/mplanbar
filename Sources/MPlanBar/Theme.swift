import SwiftUI

/// 统一的视觉规范：配色、图标、卡片材质
enum QuotaStyle {
    // MARK: - 语义色

    /// 余量健康（> 50%）
    static let healthy = Color(red: 0.20, green: 0.78, blue: 0.42)
    /// 余量偏低（21% ~ 50%）
    static let warning = Color(red: 1.00, green: 0.72, blue: 0.18)
    /// 余量紧张（<= 20%）
    static let critical = Color(red: 1.00, green: 0.33, blue: 0.30)

    static func color(for percent: Int, warnAt: Int = 20) -> Color {
        if percent <= warnAt { return critical }
        if percent <= 50 { return warning }
        return healthy
    }

    /// 进度条渐变：左浅右深，带一点通透感
    static func gradient(for percent: Int, warnAt: Int = 20) -> LinearGradient {
        let c = color(for: percent, warnAt: warnAt)
        return LinearGradient(
            colors: [c.opacity(0.72), c],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    static func statusText(for percent: Int, warnAt: Int = 20) -> String {
        if percent <= warnAt { return "额度紧张" }
        if percent <= 50 { return "注意余量" }
        return "余量充足"
    }

    // MARK: - 图标

    static func symbol(for modelName: String) -> String {
        switch modelName {
        case "general": return "bubble.left.and.bubble.right.fill"
        case "video": return "film.fill"
        case "image": return "photo.fill"
        case "audio": return "waveform"
        default: return "cube.fill"
        }
    }

    /// 每个模型一个柔和的品牌色，用于图标底色
    static func tint(for modelName: String) -> Color {
        switch modelName {
        case "general": return Color(red: 0.36, green: 0.56, blue: 1.00)
        case "video": return Color(red: 0.69, green: 0.45, blue: 1.00)
        case "image": return Color(red: 1.00, green: 0.47, blue: 0.55)
        case "audio": return Color(red: 0.24, green: 0.78, blue: 0.86)
        default: return Color.secondary
        }
    }

    // MARK: - 形状

    static let cardRadius: CGFloat = 11
    static let innerRadius: CGFloat = 8

    /// 卡片背景：浅色磨砂 + 细描边
    static func cardBackground(radius: CGFloat = cardRadius) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(.quaternary.opacity(0.32))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(.separator.opacity(0.55), lineWidth: 0.5)
            )
    }
}

/// 带图标的小胶囊按钮（面板底部用）
struct CapsuleActionButton: View {
    let title: String
    let systemImage: String
    var role: ButtonRole?
    let action: () -> Void

    var body: some View {
        Button(role: role, action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.system(size: 10, weight: .semibold))
                Text(title)
                    .font(.system(size: 11, weight: .medium))
            }
        }
        .buttonStyle(CapsuleButtonStyle())
    }
}

/// 胶囊按钮样式：静态磨砂底 + 按下反馈（不依赖 @State，兼容纯 CLT 工具链）
struct CapsuleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(configuration.isPressed ? .primary : .secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule().fill(.quaternary.opacity(configuration.isPressed ? 0.95 : 0.45))
            )
            .overlay(Capsule().strokeBorder(.separator.opacity(0.5), lineWidth: 0.5))
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// 圆形图标按钮样式（刷新按钮用）
struct CircleIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(configuration.isPressed ? .primary : .secondary)
            .frame(width: 26, height: 26)
            .background(
                Circle().fill(.quaternary.opacity(configuration.isPressed ? 0.95 : 0.5))
            )
            .overlay(Circle().strokeBorder(.separator.opacity(0.5), lineWidth: 0.5))
            .contentShape(Circle())
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}
