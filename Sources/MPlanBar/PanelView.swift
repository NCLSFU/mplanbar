import SwiftUI

/// 点击菜单栏图标弹出的面板
struct PanelView: View {
    @EnvironmentObject var service: QuotaService
    @EnvironmentObject var settings: AppSettings
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            accountSwitcher

            if let err = service.error {
                ErrorBanner(message: err)
            }

            if service.models.isEmpty {
                if service.error == nil {
                    EmptyStateView(isRefreshing: service.isRefreshing)
                }
            } else if visibleRows.isEmpty {
                EmptyStateView(isRefreshing: false, message: "没有可显示的额度周期")
            } else {
                SummaryCard(rows: visibleRows, warnAt: settings.warnThreshold)
                ForEach(service.models) { model in
                    let periods = visiblePeriods(for: model)
                    if !periods.isEmpty {
                        ModelCard(
                            model: model,
                            periods: periods,
                            warnAt: settings.warnThreshold
                        )
                    }
                }
            }

            Divider().overlay(.separator.opacity(0.6))

            footer
        }
        .padding(14)
        .frame(width: 328)
        .fixedSize(horizontal: false, vertical: true)
        .id(heightFingerprint)
        .background(WindowHeightSync())
        .task { await service.refresh() }
    }

    // MARK: - 头部

    /// 某个模型在面板里实际要显示的周期：设置里勾选的 ∩ 有真实数据的
    private func visiblePeriods(for model: ModelRemain) -> [QuotaPeriod] {
        settings.periods(for: model.modelName).filter { model.isAvailable($0) }
    }

    /// 面板里实际可见的「模型 × 周期」行，供最低余量汇总使用
    private var visibleRows: [VisibleRow] {
        service.models.flatMap { model in
            visiblePeriods(for: model).map { VisibleRow(model: model, period: $0) }
        }
    }

    /// 内容指纹：所有会影响面板高度的因素（模型列表 / 可见行 / 错误横幅）。
    /// MenuBarExtra 弹窗窗口高度「只增不减」，内容变矮后窗口会留下上下空白；
    /// 用 .id() 在高度因素变化时强制重建弹窗内容，迫使窗口按新内容重新量高。
    /// 注意不含 isRefreshing，否则每次刷新都会重建（且任务在外层不会重入）。
    private var heightFingerprint: String {
        let accountPart = "\(settings.accounts.count):\(settings.selectedAccountID):\(settings.selectedAccount.name)"
        let modelPart = service.models.map(\.modelName).joined(separator: ",")
        let rowPart = visibleRows.map(\.id).joined(separator: ",")
        return "acct=\(accountPart)|models=\(modelPart)|rows=\(rowPart)|err=\(service.error ?? "-")"
    }

    // MARK: - 账户切换（只有一个账户时不占空间）

    @ViewBuilder
    private var accountSwitcher: some View {
        if settings.accounts.count > 1 {
            HStack(spacing: 8) {
                Image(systemName: "person.2.fill")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 22, height: 22)
                    .background(
                        Color.accentColor.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                    )

                VStack(alignment: .leading, spacing: 0) {
                    Text("当前账户")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                    Text("菜单栏与面板")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.tertiary)
                }

                Spacer(minLength: 6)

                if service.isRefreshing {
                    ProgressView()
                        .controlSize(.mini)
                }

                // 用原生 Picker 保证选中项名称和下拉箭头完整显示（自定义 Menu label 会被系统简化）
                Picker("当前账户", selection: selectedAccountBinding) {
                    ForEach(settings.accounts) { account in
                        Text(account.name).tag(account.id)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .controlSize(.small)
                .frame(maxWidth: 165, alignment: .trailing)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.primary.opacity(0.045))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5)
            )
            .help("切换菜单栏和面板显示的账户")
        }
    }

    private var selectedAccountBinding: Binding<String> {
        Binding(
            get: { settings.selectedAccountID },
            set: { id in
                guard id != settings.selectedAccountID else { return }
                settings.selectAccount(id: id)
                Task { await service.refreshAccount(id) }
            }
        )
    }

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.accentColor, Color.accentColor.opacity(0.62)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "gauge.with.dots.needle.67percent")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 26, height: 26)
            .shadow(color: Color.accentColor.opacity(0.28), radius: 4, y: 2)

            VStack(alignment: .leading, spacing: 1) {
                Text("M Plan 套餐余量")
                    .font(.system(size: 13, weight: .semibold))
                Text(lastUpdatedText)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            RefreshButton(isRefreshing: service.isRefreshing) {
                Task { await service.refresh() }
            }
        }
    }

    // MARK: - 底部

    private var footer: some View {
        HStack(spacing: 8) {
            CapsuleActionButton(title: "设置", systemImage: "gearshape") {
                NSApp.activate(ignoringOtherApps: true)
                openSettings()
            }
            CapsuleActionButton(title: "退出", systemImage: "power") {
                NSApp.terminate(nil)
            }
            Spacer()
            Text("mmx quota")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.tertiary)
        }
    }

    private var lastUpdatedText: String {
        guard let date = service.lastUpdated else {
            return service.isRefreshing ? "正在获取…" : "尚未刷新"
        }
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return "更新于 \(f.string(from: date))"
    }
}

// MARK: - 刷新按钮

private struct RefreshButton: View {
    let isRefreshing: Bool
    let action: () -> Void

    var body: some View {
        if isRefreshing {
            ProgressView()
                .controlSize(.small)
                .frame(width: 26, height: 26)
        } else {
            Button(action: action) {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(CircleIconButtonStyle())
            .help("立即刷新")
        }
    }
}

// MARK: - 面板里实际可见的一行（模型 × 周期）

struct VisibleRow: Identifiable {
    let model: ModelRemain
    let period: QuotaPeriod

    var id: String { "\(model.modelName):\(period.rawValue)" }
    var percent: Int { model.remainingPercent(period) }
}

// MARK: - 总览卡片（最低余量）

private struct SummaryCard: View {
    let rows: [VisibleRow]
    var warnAt: Int = 20

    private var lowest: VisibleRow? {
        rows.min { $0.percent < $1.percent }
    }

    var body: some View {
        if let item = lowest {
            let color = QuotaStyle.color(for: item.percent, warnAt: warnAt)
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .stroke(.quaternary.opacity(0.9), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: CGFloat(max(0, min(100, item.percent))) / 100)
                        .stroke(
                            QuotaStyle.gradient(for: item.percent, warnAt: warnAt),
                            style: StrokeStyle(lineWidth: 6, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut(duration: 0.5), value: item.percent)
                    Text("\(item.percent)")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(color)
                }
                .frame(width: 54, height: 54)

                VStack(alignment: .leading, spacing: 3) {
                    Text("最低余量")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    Text("\(item.model.displayName) · \(item.period.title)")
                        .font(.system(size: 13, weight: .semibold))
                    HStack(spacing: 4) {
                        Circle()
                            .fill(color)
                            .frame(width: 5, height: 5)
                        Text(QuotaStyle.statusText(for: item.percent, warnAt: warnAt))
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(color)
                    }
                }

                Spacer()
            }
            .padding(12)
            .background(QuotaStyle.cardBackground())
        }
    }
}

// MARK: - 模型卡片

struct ModelCard: View {
    let model: ModelRemain
    /// 要显示的周期（已按设置与数据可用性过滤）
    var periods: [QuotaPeriod] = QuotaPeriod.allCases
    var warnAt: Int = 20

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: QuotaStyle.symbol(for: model.modelName))
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 20, height: 20)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        QuotaStyle.tint(for: model.modelName),
                                        QuotaStyle.tint(for: model.modelName).opacity(0.7)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )

                Text(model.displayName)
                    .font(.system(size: 13, weight: .semibold))

                if let boost = model.weeklyBoostPermille, boost > 1000 {
                    Text(String(format: "×%.1f", Double(boost) / 1000))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Color.accentColor.opacity(0.14), in: Capsule())
                }

                Spacer()
            }

            ForEach(periods) { period in
                MetricRow(
                    title: period.title,
                    percent: model.remainingPercent(period),
                    resetAt: model.endTime(period),
                    used: model.used(period),
                    total: model.total(period),
                    isExhausted: model.isExhausted(period),
                    warnAt: warnAt
                )
            }
        }
        .padding(12)
        .background(QuotaStyle.cardBackground())
    }
}

// MARK: - 单行指标（标题 + 百分比 + 进度条 + 重置时间）

struct MetricRow: View {
    let title: String
    let percent: Int
    let resetAt: Double?
    var used: Int?
    var total: Int?
    /// 接口状态为 2：额度已耗尽（窗口仍在计时）
    var isExhausted: Bool = false
    var warnAt: Int = 20

    private var color: Color { QuotaStyle.color(for: percent, warnAt: warnAt) }

    private var usageText: String? {
        guard let total, total > 0, let used else { return nil }
        return "已用 \(used)/\(total)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)

                if isExhausted {
                    Text("已用尽")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(QuotaStyle.critical)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(QuotaStyle.critical.opacity(0.14), in: Capsule())
                }

                if let usageText {
                    Text(usageText)
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                }

                Spacer()

                Text("\(percent)%")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(color)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.quaternary.opacity(0.85))
                    Capsule()
                        .fill(QuotaStyle.gradient(for: percent, warnAt: warnAt))
                        .frame(
                            width: max(6, geo.size.width * CGFloat(max(0, min(100, percent))) / 100)
                        )
                }
            }
            .frame(height: 6)
            .animation(.easeOut(duration: 0.45), value: percent)

            if let ms = resetAt {
                HStack(spacing: 3) {
                    Image(systemName: "clock")
                        .font(.system(size: 8.5))
                    Text("重置于 \(Self.formatReset(ms))")
                        .font(.system(size: 10))
                }
                .foregroundStyle(.tertiary)
            }
        }
    }

    private static func formatReset(_ ms: Double) -> String {
        let date = Date(timeIntervalSince1970: ms / 1000)
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        let now = Date()
        if Calendar.current.isDate(date, inSameDayAs: now) {
            f.dateFormat = "HH:mm"
            return "今天 \(f.string(from: date))"
        }
        f.dateFormat = "M/d HH:mm"
        return f.string(from: date)
    }
}

// MARK: - 错误提示

private struct ErrorBanner: View {
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .foregroundStyle(QuotaStyle.critical)
            Text(message)
                .font(.system(size: 11))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: QuotaStyle.innerRadius, style: .continuous)
                .fill(QuotaStyle.critical.opacity(0.12))
                .overlay(
                    RoundedRectangle(cornerRadius: QuotaStyle.innerRadius, style: .continuous)
                        .strokeBorder(QuotaStyle.critical.opacity(0.28), lineWidth: 0.5)
                )
        )
    }
}

// MARK: - 空状态

private struct EmptyStateView: View {
    let isRefreshing: Bool
    var message: String?

    var body: some View {
        VStack(spacing: 7) {
            if isRefreshing {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: message == nil ? "tray" : "eye.slash")
                    .font(.system(size: 20, weight: .light))
                    .foregroundStyle(.tertiary)
            }
            Text(isRefreshing ? "正在获取额度…" : (message ?? "暂无数据"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .background(QuotaStyle.cardBackground())
    }
}

// MARK: - 窗口高度同步

/// MenuBarExtra 弹窗窗口高度「只增不减」的系统怪癖：内容变矮后窗口不跟着缩，
/// 多出的空间变成面板上下空白。该 accessory view 作为面板内容的背景层，
/// 自身 bounds 始终等于 SwiftUI 内容真实尺寸；在 layout / 内容更新 / 窗口被外部改高时，
/// 用 setFrame 把窗口同步到内容高度（顶部锚定不动，符合弹窗挂在菜单栏下方的视觉预期）。
private struct WindowHeightSync: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { WindowHeightSyncView() }

    func updateNSView(_ view: NSView, context: Context) {
        (view as? WindowHeightSyncView)?.scheduleSync()
    }
}

private final class WindowHeightSyncView: NSView {
    private var resizeObserver: NSObjectProtocol?
    private var syncScheduled = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let resizeObserver {
            NotificationCenter.default.removeObserver(resizeObserver)
        }
        resizeObserver = nil
        guard let window else { return }
        // 系统或 MenuBarExtra 之后若又把窗口撑高，收到通知后重新收回到内容高度
        resizeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResizeNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            self?.scheduleSync()
        }
        scheduleSync()
    }

    deinit {
        if let resizeObserver {
            NotificationCenter.default.removeObserver(resizeObserver)
        }
    }

    override func layout() {
        super.layout()
        // SwiftUI 内容尺寸变化时背景层会被重新布局，这是最可靠的高度信号
        scheduleSync()
    }

    func scheduleSync() {
        guard !syncScheduled else { return }
        syncScheduled = true
        DispatchQueue.main.async { [weak self] in
            self?.syncScheduled = false
            self?.syncWindowSize()
        }
    }

    private func syncWindowSize() {
        guard let window else { return }
        let target = bounds.size
        guard target.width > 10, target.height > 10 else { return }
        var frame = window.frame
        guard abs(frame.size.width - target.width) > 0.5
                || abs(frame.size.height - target.height) > 0.5 else { return }
        frame.origin.y = frame.maxY - target.height   // 顶边固定，向下扩展/收缩
        frame.size = target
        window.setFrame(frame, display: true)
    }
}
