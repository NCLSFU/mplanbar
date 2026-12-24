import SwiftUI

@main
struct MPlanBarApp: App {
    @StateObject private var service = QuotaService()
    @StateObject private var settings = AppSettings.shared

    var body: some Scene {
        MenuBarExtra {
            PanelView()
                .environmentObject(service)
                .environmentObject(settings)
        } label: {
            StatusBarLabelView(service: service, settings: settings)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environmentObject(service)
                .environmentObject(settings)
        }
    }
}

/// 菜单栏标签视图：进度条 / 进度条+数字 / 环形 / 环形+数字 / 文字模板
/// 展示内容由设置里的「展示内容」多选项决定，可并排显示多项
struct StatusBarLabelView: View {
    @ObservedObject var service: QuotaService
    @ObservedObject var settings: AppSettings

    private var metrics: [MenuBarMetric] {
        MetricResolver.resolve(keys: settings.menuBarMetrics, models: service.models)
    }

    private var isWarning: Bool {
        (LabelFormatter.minPercent(service.models) ?? 100) <= settings.warnThreshold
    }

    var body: some View {
        // 整张标签合成一张图片；.id() 让内容变化时强制重建，
        // 否则状态栏项不会按新宽度重新布局（多选后会只显示一个图标）。
        Image(nsImage: labelImage)
            .id(labelKey)
            .help(tooltipText)
    }

    /// 悬停详情：说明每个图标对应哪个账户、哪个模型、5 小时窗口还是本周
    private var tooltipText: String {
        var lines = ["账户：\(settings.selectedAccount.name)"]
        if settings.labelMode == "text" {
            let text = LabelFormatter.render(
                template: settings.customTemplate,
                models: service.models
            )
            lines.append("文字模板：\(text)")
            return lines.joined(separator: "\n")
        }
        for metric in metrics {
            let value = metric.percent.map { "\($0)%" } ?? "暂无数据"
            lines.append("• \(metric.detail)：\(value)")
        }
        if let error = service.error {
            lines.append("⚠️ \(error)")
        }
        return lines.joined(separator: "\n")
    }

    private var labelImage: NSImage {
        switch settings.labelMode {
        case "bar":
            return MenuBarLabelRenderer.icons(
                style: .bar, showNumbers: false, metrics: metrics, warnAt: settings.warnThreshold
            )
        case "bar_number":
            return MenuBarLabelRenderer.icons(
                style: .bar, showNumbers: true, metrics: metrics, warnAt: settings.warnThreshold
            )
        case "ring_only":
            return MenuBarLabelRenderer.icons(
                style: .ring, showNumbers: false, metrics: metrics, warnAt: settings.warnThreshold
            )
        case "ring":
            return MenuBarLabelRenderer.icons(
                style: .ring, showNumbers: true, metrics: metrics, warnAt: settings.warnThreshold
            )
        case "ring_value":
            return MenuBarLabelRenderer.icons(
                style: .ringValue, showNumbers: false, metrics: metrics, warnAt: settings.warnThreshold
            )
        default:
            return MenuBarLabelRenderer.text(
                LabelFormatter.render(template: settings.customTemplate, models: service.models),
                isWarning: isWarning
            )
        }
    }

    /// 内容指纹：任何会影响渲染结果的设置或数据变化都会改变它
    private var labelKey: String {
        let metricPart = metrics
            .map { "\($0.key)=\($0.percent.map(String.init) ?? "nil")" }
            .joined(separator: ",")
        let textPart = settings.labelMode == "text"
            ? LabelFormatter.render(template: settings.customTemplate, models: service.models)
            : ""
        return "\(settings.labelMode)|\(settings.warnThreshold)|\(metricPart)|\(isWarning)|\(textPart)|\(tooltipText)"
    }
}
