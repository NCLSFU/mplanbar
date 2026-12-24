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
        MetricResolver.resolve(
            slots: settings.menuBarSlots,
            accounts: settings.accounts,
            states: service.states
        )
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

    /// 悬停详情：逐环显示所属账户、模型与周期（5 小时窗口 / 本周额度）和余量
    private var tooltipText: String {
        if settings.labelMode == "text" {
            let text = LabelFormatter.render(
                template: settings.customTemplate,
                models: service.models
            )
            return "账户：\(settings.selectedAccount.name)\n文字模板：\(text)"
        }
        var lines: [String] = []
        for (index, metric) in metrics.enumerated() {
            let prefix = metrics.count > 1 ? "\(index + 1). " : ""
            let value = metric.percent.map { "\($0)%" } ?? "暂无数据"
            lines.append("\(prefix)\(metric.accountName) · \(metric.detail)：\(value)")
        }
        var seenErrors: Set<String> = []
        for metric in metrics {
            if let error = metric.error, seenErrors.insert(error).inserted {
                lines.append("⚠️ \(metric.accountName)：\(error)")
            }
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
            .map { "\($0.slotID):\($0.accountID):\($0.key)=\($0.percent.map(String.init) ?? "nil")" }
            .joined(separator: ",")
        let textPart = settings.labelMode == "text"
            ? LabelFormatter.render(template: settings.customTemplate, models: service.models)
            : ""
        return "\(settings.labelMode)|\(settings.warnThreshold)|\(metricPart)|\(isWarning)|\(textPart)|\(tooltipText)"
    }
}
