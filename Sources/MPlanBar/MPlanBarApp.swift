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
        switch settings.labelMode {
        case "bar":
            icons(.bar)
        case "bar_number":
            labeled(.bar)
        case "ring_only":
            icons(.ring)
        case "ring":
            labeled(.ring)
        default:
            warningText(LabelFormatter.render(template: settings.customTemplate, models: service.models))
        }
    }

    /// 只显示图标，多项时并排
    private func icons(_ style: MenuBarIcon.Style) -> some View {
        HStack(spacing: 4) {
            ForEach(metrics) { metric in
                Image(nsImage: MenuBarIcon.make(
                    style: style,
                    percent: metric.percent,
                    warnAt: settings.warnThreshold
                ))
            }
        }
    }

    /// 图标 + 数字，多项时每项各自带数字
    private func labeled(_ style: MenuBarIcon.Style) -> some View {
        HStack(spacing: 7) {
            ForEach(metrics) { metric in
                HStack(spacing: 4) {
                    Image(nsImage: MenuBarIcon.make(
                        style: style,
                        percent: metric.percent,
                        warnAt: settings.warnThreshold
                    ))
                    if let p = metric.percent {
                        Text("\(p)%")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(QuotaStyle.color(for: p, warnAt: settings.warnThreshold))
                    }
                }
            }
        }
    }

    private func warningText(_ s: String) -> some View {
        Text(isWarning ? "⚠️ " + s : s)
            .font(.system(size: 11.5, weight: .medium))
            .monospacedDigit()
    }
}
