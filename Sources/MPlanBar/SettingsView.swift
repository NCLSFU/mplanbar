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
        ("ring_value", "环形内数值", "外圈环形进度，环内嵌小号百分比"),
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
            // 0. 多账户（测试分支：方式一，每账户独立 MMX_CONFIG_DIR）
            Section("套餐账户（多账户测试）") {
                AccountSettingsSection()
            }

            // 1. 长什么样
            Section("菜单栏样式") {
                GeometryReader { geo in
                    let cardWidth = max(0, (geo.size.width - Self.styleCardSpacing) / 2)
                    VStack(alignment: .leading, spacing: Self.styleCardSpacing) {
                        ForEach(styleOptionRows.indices, id: \.self) { rowIndex in
                            HStack(alignment: .top, spacing: Self.styleCardSpacing) {
                                ForEach(styleOptionRows[rowIndex], id: \.id) { option in
                                    LabelStyleCard(
                                        title: option.title,
                                        subtitle: option.subtitle,
                                        isSelected: settings.labelMode == option.id,
                                        action: { settings.labelMode = option.id }
                                    ) {
                                        labelPreview(option.id)
                                    }
                                    .frame(width: cardWidth, height: Self.styleCardHeight, alignment: .topLeading)
                                }
                                if styleOptionRows[rowIndex].count == 1 {
                                    Color.clear.frame(width: cardWidth, height: Self.styleCardHeight)
                                }
                            }
                        }
                    }
                }
                .frame(height: styleGridHeight)
                .padding(.vertical, 2)
            }

            // 2. 显示哪些数据（图标模式选指标 / 文字模式写模板）
            Section("菜单栏展示内容") {
                if settings.labelMode == "text" {
                    templateEditor
                } else {
                    slotEditor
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
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("自动刷新间隔")
                            .font(.system(size: 12, weight: .semibold))
                        Spacer(minLength: 0)
                        Text(Self.formatSeconds(settings.refreshSeconds))
                            .font(.system(size: 11.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Color.accentColor)
                    }
                    // 自定义滑块：系统 Slider 在 Form 里会被挤到右侧半宽
                    RefreshSlider(seconds: $settings.refreshSeconds, range: 10...3600, step: 10)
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

                    Text("每次打开菜单面板时也会自动刷新一次。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(12)
                .background(QuotaStyle.cardBackground(radius: QuotaStyle.innerRadius))
            }

            // 6. 数据来源
            Section("mmx 命令") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("自定义 mmx 路径")
                            .font(.system(size: 12, weight: .semibold))
                        Text("留空自动探测")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    TextField("留空自动探测", text: $settings.mmxPathOverride)
                        .textFieldStyle(.roundedBorder)
                        .labelsHidden()
                        .font(.system(size: 11.5, design: .monospaced))
                        .frame(maxWidth: .infinity)
                    Text("自动探测顺序：常见安装位置（/opt/homebrew/bin → /usr/local/bin → ~/.local/bin → ~/bin）→ Node 版本管理器（nvm / asdf / fnm / volta）→ 应用自带 Node 运行时 → PATH。留空即自动探测。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let p = service.currentMMXPath {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text("当前使用")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                            Text(p)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                                .truncationMode(.middle)
                                .textSelection(.enabled)
                        }
                    }
                }
                .padding(12)
                .background(QuotaStyle.cardBackground(radius: QuotaStyle.innerRadius))
            }

            // 7. 系统相关
            Section("通用") {
                Toggle("开机自动启动", isOn: launchBinding)

                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("恢复默认设置")
                        Text("把菜单栏样式、展示内容、面板周期、文字模板、刷新间隔与预警阈值恢复为默认值；多账户、mmx 路径与开机自启保持不变。")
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
        .contentMargins(.horizontal, 20, for: .scrollContent)
        .frame(width: 600, height: 780)
    }

    /// 两列网格的固定度量：等宽卡片按可用宽度均分，避免不同预览宽度把列撑成不等宽
    private static let styleCardSpacing: CGFloat = 10
    private static let styleCardHeight: CGFloat = 94

    private var styleGridHeight: CGFloat {
        let rows = styleOptionRows.count
        return CGFloat(rows) * Self.styleCardHeight + CGFloat(max(0, rows - 1)) * Self.styleCardSpacing
    }

    /// 两列网格：每行 2 个样式卡片，最后一行不足 2 个时用空白占位保持等宽
    private var styleOptionRows: [[(id: String, title: String, subtitle: String)]] {
        stride(from: 0, to: styleOptions.count, by: 2).map { start in
            Array(styleOptions[start..<min(start + 2, styleOptions.count)])
        }
    }

    // MARK: - 菜单栏样式预览（与真实菜单栏用同一个渲染器）

    @ViewBuilder
    private func labelPreview(_ mode: String) -> some View {
        Image(nsImage: previewImage(mode))
    }

    private func previewImage(_ mode: String) -> NSImage {
        switch mode {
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
            return MenuBarLabelRenderer.text(rendered, isWarning: false)
        }
    }

    // MARK: - 菜单栏每环配置

    private var slotEditor: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("环 / 图标数量")
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                Spacer(minLength: 6)
                Text("\(settings.menuBarSlots.count) 个")
                    .font(.system(size: 11.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 34, alignment: .trailing)
                Stepper("环数量", value: slotCountBinding, in: 1...AppDefaults.maxMenuBarSlots)
                    .labelsHidden()
                    .fixedSize()
            }

            Text("可并排显示 1–\(AppDefaults.maxMenuBarSlots) 个；每个环分别选择所属账户和余量项。5 小时窗口每 5 小时重置，本周额度每周重置。")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 7) {
                ForEach(Array(settings.menuBarSlots.enumerated()), id: \.element.id) { index, slot in
                    slotRow(index: index, slot: slot)
                }
            }

            if !settings.isDefaultMenuBarSlots {
                HStack {
                    Spacer()
                    Button("恢复默认") {
                        settings.menuBarSlots = AppDefaults.menuBarSlots
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(Color.accentColor)
                }
            }
        }
        .padding(12)
        .background(QuotaStyle.cardBackground(radius: QuotaStyle.innerRadius))
    }

    private var slotCountBinding: Binding<Int> {
        Binding(
            get: { settings.menuBarSlots.count },
            set: { settings.setMenuBarSlotCount($0) }
        )
    }

    private func slotRow(index: Int, slot: MenuBarSlot) -> some View {
        let state = service.state(for: slot.accountID)
        let percent = MetricResolver.percent(for: slot.metricKey, models: state.models)

        return HStack(spacing: 7) {
            Text("第 \(index + 1) 个")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 40, alignment: .leading)

            Picker("账户", selection: Binding(
                get: { slot.accountID },
                set: { settings.updateMenuBarSlot(id: slot.id, accountID: $0) }
            )) {
                ForEach(settings.accounts) { account in
                    Text(account.name).tag(account.id)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: 116, alignment: .leading)
            .help("第 \(index + 1) 个环使用哪个账户")

            Picker("余量", selection: Binding(
                get: { slot.metricKey },
                set: { settings.updateMenuBarSlot(id: slot.id, metricKey: $0) }
            )) {
                Section("汇总") {
                    ForEach(MetricResolver.summaryOptions) { option in
                        Text(option.title).tag(option.key)
                    }
                }
                ForEach(MetricResolver.modelOptions(including: state.models), id: \.name) { item in
                    Section(item.display) {
                        ForEach(QuotaPeriod.allCases) { period in
                            Text(period.title)
                                .tag(MetricResolver.modelMetricKey(model: item.name, period: period))
                        }
                    }
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: 188, alignment: .leading)
            .help("第 \(index + 1) 个环显示哪个余量")

            Spacer(minLength: 2)

            if let percent {
                Text("\(percent)%")
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(QuotaStyle.color(for: percent, warnAt: settings.warnThreshold))
            } else {
                Text(state.error == nil ? "暂无数据" : "未登录")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .help(state.error ?? "该余量项暂无数据")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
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
        .padding(12)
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
                        .frame(width: 116, alignment: .leading)
                    ForEach(QuotaPeriod.allCases) { period in
                        Text(period.title)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .frame(width: 148, alignment: .leading)
                    }
                }

                Divider()
                    .gridCellUnsizedAxes(.horizontal)

                ForEach(modelOptions, id: \.name) { item in
                    GridRow {
                        modelLabel(name: item.name, display: item.display)
                            .frame(width: 116, alignment: .leading)

                        ForEach(QuotaPeriod.allCases) { period in
                            periodCell(model: item.name, display: item.display, period: period)
                                .frame(width: 148, alignment: .leading)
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
        MetricResolver.resolve(
            slots: settings.menuBarSlots,
            accounts: settings.accounts,
            states: service.states
        )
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

// MARK: - 菜单栏样式选择卡片（两列网格）

private struct LabelStyleCard<Preview: View>: View {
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
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 6) {
                    // 模拟菜单栏的预览胶囊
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

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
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
        .help(subtitle)
    }
}

// MARK: - 刷新间隔滑块

/// 轻量自定义滑块：绕过 macOS Form 把 Slider 放进右半列的问题，视觉与卡片风格一致。
private struct RefreshSlider: View {
    @Binding var seconds: Int
    let range: ClosedRange<Double>
    let step: Double

    private let knobSize: CGFloat = 16

    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width)
            let ratio = ratioFor(seconds)
            let travel = max(0, width - knobSize)
            let knobX = travel * ratio
            let fillWidth = max(knobSize / 2, knobSize / 2 + travel * ratio)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.12))
                    .frame(height: 4)
                Capsule()
                    .fill(Color.accentColor)
                    .frame(width: fillWidth, height: 4)
                Circle()
                    .fill(.white)
                    .frame(width: knobSize, height: knobSize)
                    .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
                    .overlay(
                        Circle().strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.5)
                    )
                    .offset(x: knobX)
            }
            .frame(height: 20, alignment: .leading)
            .frame(height: 20)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let ratio = min(max(0, value.location.x / width), 1)
                        let raw = range.lowerBound + Double(ratio) * (range.upperBound - range.lowerBound)
                        let stepped = (raw / step).rounded() * step
                        let clamped = min(max(range.lowerBound, stepped), range.upperBound)
                        let next = Int(clamped)
                        if next != seconds { seconds = next }
                    }
            )
        }
        .frame(height: 20)
    }

    private func ratioFor(_ value: Int) -> CGFloat {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return CGFloat(min(max(Double(value), range.lowerBound), range.upperBound) - range.lowerBound) / CGFloat(span)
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
