import SwiftUI

/// 设置窗口
struct SettingsView: View {
    @EnvironmentObject var service: QuotaService
    @EnvironmentObject var settings: AppSettings

    private let styleOptions: [(id: String, title: String, subtitle: String)] = [
        ("bar", "进度条", "像系统电量一样，一眼看出余量"),
        ("bar_number", "进度条 + 数字", "进度条右侧附带百分比"),
        ("ring_only", "环形进度", "更紧凑的圆环"),
        ("ring", "环形 + 数字", "圆环右侧附带百分比"),
        ("text", "文字模板", "自定义任意文本与变量")
    ]

    private let presets: [(name: String, template: String, hint: String)] = [
        ("默认", AppDefaults.customTemplate, "默认模板：字母前缀 + 各模型 5 小时窗口剩余%"),
        ("中文全称", "通用{通用·窗口}% 视频{视频·窗口}%", "每个模型名 + 5 小时窗口剩余%"),
        ("仅最低", "剩 {最低}%", "只显示所有额度中最低的一项"),
        ("本周", "周 {通用·本周}%/{视频·本周}%", "通用周% / 视频周%"),
        ("窗口+周", "通用{通用·窗口}/{通用·本周}%", "通用：窗口% / 周%")
    ]

    var body: some View {
        Form {
            // 1. 长什么样
            Section("菜单栏样式") {
                VStack(spacing: 6) {
                    ForEach(styleOptions, id: \.id) { option in
                        LabelStyleRow(
                            title: option.title,
                            subtitle: option.subtitle,
                            isSelected: settings.labelMode == option.id,
                            action: { settings.labelMode = option.id }
                        ) {
                            labelPreview(option.id)
                        }
                    }
                }
                .padding(.vertical, 2)
            }

            // 2. 显示哪些数据（图标模式选指标 / 文字模式写模板）
            Section("菜单栏展示内容") {
                if settings.labelMode == "text" {
                    templateEditor
                } else {
                    metricPicker
                }
            }

            // 3. 面板（点开菜单栏图标后的窗口）里每个模型显示哪些周期
            Section("面板展示周期") {
                panelPeriodBlock
            }

            // 4. 预警
            Section("低额度预警") {
                thresholdBlock
            }

            // 5. 数据刷新
            Section("刷新") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("自动刷新间隔：\(Self.formatSeconds(settings.refreshSeconds))")
                        .font(.subheadline)
                    Slider(
                        value: Binding(
                            get: { Double(settings.refreshSeconds) },
                            set: { settings.refreshSeconds = Int($0) }
                        ),
                        in: 10...3600,
                        step: 10
                    )
                    HStack {
                        Text("10 秒")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                        Spacer()
                        Text("60 分钟")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }

                    HStack(spacing: 6) {
                        ForEach([30, 60, 300, 900, 1800], id: \.self) { seconds in
                            Button(Self.formatSeconds(seconds)) {
                                settings.refreshSeconds = seconds
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }

                Text("每次打开菜单面板时也会自动刷新一次。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // 6. 数据来源
            Section("mmx 命令") {
                TextField("自定义 mmx 路径（留空自动探测）", text: $settings.mmxPathOverride)
                    .textFieldStyle(.roundedBorder)
                Text("自动探测顺序：常见安装位置（/opt/homebrew/bin → /usr/local/bin → ~/.local/bin → ~/bin）→ Node 版本管理器（nvm / asdf / fnm / volta）→ 应用自带 Node 运行时 → PATH。留空即自动探测。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let p = service.currentMMXPath {
                    Text("当前使用：\(p)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }

            // 7. 系统相关
            Section("通用") {
                Toggle("开机自动启动", isOn: launchBinding)

                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("恢复默认设置")
                        Text("把菜单栏样式、展示内容、面板周期、文字模板、刷新间隔与预警阈值恢复为默认值；mmx 路径与开机自启保持不变。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Button("恢复默认") {
                        settings.resetToDefaults()
                    }
                    .controlSize(.small)
                }
                .padding(.top, 2)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 820)
    }

    // MARK: - 菜单栏样式预览（与真实菜单栏一致）

    @ViewBuilder
    private func labelPreview(_ mode: String) -> some View {
        switch mode {
        case "bar":
            iconRow(.bar)
        case "bar_number":
            labeledRow(.bar)
        case "ring_only":
            iconRow(.ring)
        case "ring":
            labeledRow(.ring)
        default:
            Text(rendered)
                .font(.system(size: 11.5, weight: .medium))
                .monospacedDigit()
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: 150)
        }
    }

    private func iconRow(_ style: MenuBarIcon.Style) -> some View {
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

    private func labeledRow(_ style: MenuBarIcon.Style) -> some View {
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

    // MARK: - 展示内容（可多选）

    private var metricPicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Text("展示内容")
                    .font(.system(size: 12, weight: .semibold))
                Text("可多选，最多 \(Self.maxMetrics) 项，多项时并排显示")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                Spacer()
                if settings.menuBarMetrics != AppDefaults.menuBarMetrics {
                    Button("恢复默认") {
                        settings.menuBarMetrics = AppDefaults.menuBarMetrics
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(Color.accentColor)
                }
            }

            Text("5 小时窗口：每 5 小时重置一次　本周额度：每周重置一次　「最低」：自动取所选范围内余量最少的一项")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            // 第一组：汇总（跨模型 / 跨周期自动取最低）
            VStack(alignment: .leading, spacing: 6) {
                groupTitle("汇总", "不指定模型，自动取余量最少的一项")
                FlowLayout(spacing: 6) {
                    ForEach(MetricResolver.summaryOptions) { option in
                        metricChip(option)
                    }
                }
            }

            Divider()

            // 第二组：单个模型 × 周期 矩阵
            VStack(alignment: .leading, spacing: 6) {
                groupTitle("单个模型", "精确到某个模型的某个周期，括号内为当前余量")
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 7) {
                    GridRow {
                        Text("模型")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .frame(width: 92, alignment: .leading)
                        ForEach(QuotaPeriod.allCases) { period in
                            Text(period.title)
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                                .frame(width: 96, alignment: .leading)
                        }
                    }

                    Divider()
                        .gridCellUnsizedAxes(.horizontal)

                    ForEach(modelOptions, id: \.name) { item in
                        GridRow {
                            modelLabel(name: item.name, display: item.display)
                                .frame(width: 92, alignment: .leading)

                            ForEach(QuotaPeriod.allCases) { period in
                                metricCheckCell(model: item.name, display: item.display, period: period)
                                    .frame(width: 96, alignment: .leading)
                            }
                        }
                    }
                }
            }

            if settings.menuBarMetrics.count >= Self.maxMetrics {
                Text("已选 \(settings.menuBarMetrics.count) 项（上限），菜单栏会并排显示 \(settings.menuBarMetrics.count) 个图标。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else if settings.menuBarMetrics.count > 1 {
                Text("已选 \(settings.menuBarMetrics.count) 项，菜单栏会并排显示 \(settings.menuBarMetrics.count) 个图标。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(11)
        .background(QuotaStyle.cardBackground(radius: QuotaStyle.innerRadius))
    }

    private func groupTitle(_ title: String, _ subtitle: String) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }

    private func modelLabel(name: String, display: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: QuotaStyle.symbol(for: name))
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 16, height: 16)
                .background(
                    RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                        .fill(QuotaStyle.tint(for: name))
                )
            Text(display)
                .font(.system(size: 12, weight: .medium))
        }
    }

    /// 汇总项的小胶囊
    private func metricChip(_ option: MetricResolver.MetricOption) -> some View {
        let isOn = settings.menuBarMetrics.contains(option.key)
        let isLocked = !isOn && settings.menuBarMetrics.count >= Self.maxMetrics
        let value = MetricResolver.percent(for: option.key, models: service.models)

        return Button {
            toggleMetric(option.key)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 10.5, weight: .semibold))
                Text(option.title)
                    .font(.system(size: 11, weight: isOn ? .semibold : .regular))
                if let value {
                    Text("\(value)%")
                        .font(.system(size: 10.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(
                            isOn
                            ? QuotaStyle.color(for: value, warnAt: settings.warnThreshold)
                            : Color.secondary.opacity(0.7)
                        )
                }
            }
            .foregroundStyle(isOn ? Color.accentColor : Color.secondary)
            .opacity(isLocked ? 0.45 : 1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(
                    isOn ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.05)
                )
            )
            .overlay(
                Capsule().strokeBorder(
                    isOn ? Color.accentColor.opacity(0.45) : Color.primary.opacity(0.12),
                    lineWidth: 0.5
                )
            )
        }
        .buttonStyle(.plain)
        .disabled(isLocked)
        .help(option.hint)
    }

    /// 单个模型 × 周期的勾选格（带当前余量）
    private func metricCheckCell(model: String, display: String, period: QuotaPeriod) -> some View {
        let key = MetricResolver.modelMetricKey(model: model, period: period)
        let isOn = settings.menuBarMetrics.contains(key)
        let isLocked = !isOn && settings.menuBarMetrics.count >= Self.maxMetrics
        let current = service.models.first { $0.modelName == model }
        let available = current?.isAvailable(period) ?? true
        let value = current?.remainingPercent(period)

        return Button {
            toggleMetric(key)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: isOn ? "checkmark.square.fill" : "square")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(isOn ? Color.accentColor : Color.secondary)

                if let value, available {
                    Text("\(value)%")
                        .font(.system(size: 11, weight: isOn ? .semibold : .regular))
                        .monospacedDigit()
                        .foregroundStyle(
                            isOn
                            ? QuotaStyle.color(for: value, warnAt: settings.warnThreshold)
                            : Color.secondary
                        )
                    if current?.isExhausted(period) == true {
                        Text("已用尽")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(QuotaStyle.critical)
                    }
                } else {
                    Text(available ? "暂无数据" : "无此限额")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.tertiary)
                }
            }
            .opacity(isLocked ? 0.45 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isLocked)
        .help("\(display) · \(period.title)")
    }

    /// 最多同时展示的项数，避免菜单栏被撑得过宽
    private static let maxMetrics = 4

    private func toggleMetric(_ key: String) {
        var list = settings.menuBarMetrics
        if let index = list.firstIndex(of: key) {
            // 至少保留一项
            if list.count > 1 {
                list.remove(at: index)
            }
        } else {
            guard list.count < Self.maxMetrics else { return }
            list.append(key)
        }
        settings.menuBarMetrics = list
    }

    // MARK: - 文本模板编辑器

    private var templateEditor: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("文本模板")
                .font(.system(size: 12, weight: .semibold))

            TextField(
                "",
                text: $settings.customTemplate,
                prompt: Text("例如：\(AppDefaults.customTemplate)")
            )
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 12, design: .monospaced))
            .multilineTextAlignment(.leading)
            .labelsHidden()
            .frame(maxWidth: .infinity)

            HStack(spacing: 8) {
                Text("实际效果")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(rendered)
                    .font(.system(size: 11.5, weight: .medium))
                    .monospacedDigit()
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(.regularMaterial))
                    .overlay(Capsule().strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
                Spacer()
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("预设")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                FlowLayout(spacing: 6) {
                    ForEach(presets, id: \.name) { preset in
                        Button {
                            settings.customTemplate = preset.template
                        } label: {
                            Text(preset.name)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3.5)
                                .background(Capsule().fill(Color.primary.opacity(0.07)))
                                .overlay(Capsule().strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.5))
                        }
                        .buttonStyle(.plain)
                        .help(preset.hint)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("点击插入变量")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                FlowLayout(spacing: 6) {
                    ForEach(LabelFormatter.variables(for: service.models), id: \.token) { item in
                        Button {
                            settings.customTemplate += item.token
                        } label: {
                            Text(item.token)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(Color.accentColor)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(Capsule().fill(Color.accentColor.opacity(0.10)))
                                .overlay(Capsule().strokeBorder(Color.accentColor.opacity(0.30), lineWidth: 0.5))
                        }
                        .buttonStyle(.plain)
                        .help(item.hint)
                    }
                }
            }
        }
        .padding(11)
        .background(QuotaStyle.cardBackground(radius: QuotaStyle.innerRadius))
    }

    // MARK: - 面板展示周期（按模型勾选）

    private var panelPeriodBlock: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text("点击菜单栏图标后，面板里每个模型显示哪些周期。每个模型至少保留一项。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if settings.panelPeriods != AppDefaults.panelPeriods {
                    Button("恢复默认") {
                        settings.panelPeriods = AppDefaults.panelPeriods
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(Color.accentColor)
                }
            }

            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 7) {
                GridRow {
                    Text("模型")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .frame(width: 92, alignment: .leading)
                    ForEach(QuotaPeriod.allCases) { period in
                        Text(period.title)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .frame(width: 108, alignment: .leading)
                    }
                }

                Divider()
                    .gridCellUnsizedAxes(.horizontal)

                ForEach(modelOptions, id: \.name) { item in
                    GridRow {
                        modelLabel(name: item.name, display: item.display)
                            .frame(width: 92, alignment: .leading)

                        ForEach(QuotaPeriod.allCases) { period in
                            periodCell(model: item.name, display: item.display, period: period)
                                .frame(width: 108, alignment: .leading)
                        }
                    }
                }
            }

            if !noDataNotes.isEmpty {
                Text(noDataNotes.joined(separator: "；") + "——当前套餐不含该周期限额，面板会自动跳过。")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// 设置里要列出的模型：已知 4 个 + 数据里出现的未知模型
    private var modelOptions: [(name: String, display: String)] {
        MetricResolver.modelOptions(including: service.models)
    }

    /// 当前套餐里「无此限额」的周期说明
    private var noDataNotes: [String] {
        service.models.flatMap { m in
            QuotaPeriod.allCases
                .filter { !m.isAvailable($0) }
                .map { "\(m.displayName) · \($0.title)" }
        }
    }

    private func periodCell(model: String, display: String, period: QuotaPeriod) -> some View {
        let selected = settings.periods(for: model)
        let isOn = selected.contains(period)
        // 最后一个周期不允许取消
        let isLocked = isOn && selected.count <= 1
        let current = service.models.first { $0.modelName == model }
        let available = current?.isAvailable(period) ?? true
        let exhausted = current?.isExhausted(period) ?? false

        return Button {
            settings.togglePanelPeriod(model: model, period: period)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: isOn ? "checkmark.square.fill" : "square")
                    .font(.system(size: 12, weight: .semibold))
                Text(period.shortTitle)
                    .font(.system(size: 11.5, weight: isOn ? .semibold : .regular))
                if !available {
                    Text("无此限额")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.tertiary)
                } else if exhausted {
                    Text("已用尽")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(QuotaStyle.critical)
                }
            }
            .foregroundStyle(isOn ? Color.accentColor : Color.secondary)
            .opacity(isLocked ? 0.6 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isLocked)
        .help(isLocked
              ? "\(display)至少要保留一个周期"
              : "\(display) · \(period.title)")
    }

    // MARK: - 预警阈值

    private var thresholdBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Stepper(value: $settings.warnThreshold, in: 0...90, step: 5) {
                Text("低额度预警阈值：\(settings.warnThreshold)%")
            }
            Text("余量低于阈值时：进度条 / 圆环变红、文字模式前加 ⚠️。")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 14) {
                legendDot(color: QuotaStyle.healthy, text: "充足 >50%")
                legendDot(color: QuotaStyle.warning, text: "偏低 21–50%")
                legendDot(color: QuotaStyle.critical, text: "紧张 ≤\(settings.warnThreshold)%")
            }
            .padding(.top, 2)
        }
    }

    // MARK: - 辅助

    private var launchBinding: Binding<Bool> {
        Binding(
            get: { settings.launchAtLogin },
            set: { settings.applyLaunchAtLogin($0) }
        )
    }

    private var metrics: [MenuBarMetric] {
        MetricResolver.resolve(keys: settings.menuBarMetrics, models: service.models)
    }

    private var rendered: String {
        LabelFormatter.render(template: settings.customTemplate, models: service.models)
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(text)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private static func formatSeconds(_ s: Int) -> String {
        if s < 60 { return "\(s) 秒" }
        let m = s / 60
        let r = s % 60
        return r == 0 ? "\(m) 分钟" : "\(m) 分钟 \(r) 秒"
    }
}

// MARK: - 菜单栏样式选择行

private struct LabelStyleRow<Preview: View>: View {
    let title: String
    let subtitle: String
    let isSelected: Bool
    let action: () -> Void
    private let preview: () -> Preview

    init(
        title: String,
        subtitle: String,
        isSelected: Bool,
        action: @escaping () -> Void,
        @ViewBuilder preview: @escaping () -> Preview
    ) {
        self.title = title
        self.subtitle = subtitle
        self.isSelected = isSelected
        self.action = action
        self.preview = preview
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 10) {
                    // 模拟菜单栏的预览胶囊（独占一行，多项也不会被挤换行）
                    HStack(spacing: 5) {
                        preview()
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .frame(minWidth: 78, minHeight: 26, alignment: .leading)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(.regularMaterial))
                    .overlay(Capsule().strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))

                    Spacer(minLength: 0)

                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 15))
                        .foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(0.4))
                }

                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.10) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(
                        isSelected ? Color.accentColor.opacity(0.55) : Color.primary.opacity(0.10),
                        lineWidth: isSelected ? 1 : 0.5
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 简易流式布局（自动换行的小组件容器）

struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 400
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            sub.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
