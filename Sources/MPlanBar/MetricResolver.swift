import Foundation

/// 菜单栏里一个环（图标）的配置：来自哪个账户的哪个余量项
struct MenuBarSlot: Codable, Identifiable, Equatable {
    var id: String
    var accountID: String
    var metricKey: String

    init(id: String = UUID().uuidString.lowercased(), accountID: String, metricKey: String) {
        self.id = id
        self.accountID = accountID
        self.metricKey = metricKey
    }
}

/// 菜单栏里可展示的单个余量项（已解析出账户、数值与详情）
struct MenuBarMetric: Identifiable, Equatable {
    let slotID: String
    let key: String
    let title: String
    let percent: Int?
    /// 悬停提示里说明该项具体对应哪个模型、哪个周期（汇总项会带出实际来源）
    var detail: String = ""
    var accountID: String = AccountProfile.defaultID
    var accountName: String = ""
    var error: String?

    var id: String { slotID }
}

/// 解析「菜单栏展示内容」选项：支持汇总项与单个模型的单项额度
enum MetricResolver {
    /// 一个可勾选的展示项
    struct MetricOption: Identifiable, Equatable {
        let key: String
        let title: String
        let hint: String

        var id: String { key }
    }

    /// 已知模型（即使当前数据里没有，也保留选项，方便提前勾选）
    static let knownModels: [(name: String, display: String)] = [
        ("general", "通用"),
        ("video", "视频"),
        ("image", "图片"),
        ("audio", "语音")
    ]

    /// 设置界面里要列出的模型：已知模型 + 数据里出现的未知模型
    static func modelOptions(including models: [ModelRemain]) -> [(name: String, display: String)] {
        var list = knownModels
        for m in models where !knownModels.contains(where: { $0.name == m.modelName }) {
            list.append((m.modelName, m.displayName))
        }
        return list
    }

    /// 汇总项：跨模型 / 跨周期自动取余量最低的一项
    static let summaryOptions: [MetricOption] = [
        MetricOption(key: "min", title: "所有额度 · 最低", hint: "所有模型、所有周期里余量最低的一项"),
        MetricOption(key: "interval_min", title: "5 小时窗口 · 最低", hint: "各模型 5 小时窗口剩余中的最低值"),
        MetricOption(key: "weekly_min", title: "本周额度 · 最低", hint: "各模型本周额度剩余中的最低值")
    ]

    /// 单个模型 × 周期 的展示项 key
    static func modelMetricKey(model: String, period: QuotaPeriod) -> String {
        "model:\(model):\(period.rawValue)"
    }

    /// 所有可选内容（顺序即菜单栏里的显示顺序）
    static func options() -> [(key: String, title: String, hint: String)] {
        var list = summaryOptions.map { (key: $0.key, title: $0.title, hint: $0.hint) }
        for item in knownModels {
            for period in QuotaPeriod.allCases {
                list.append((
                    modelMetricKey(model: item.name, period: period),
                    "\(item.display) · \(period.shortTitle)",
                    "\(item.display)的\(period.title)剩余"
                ))
            }
        }
        return list
    }

    /// 按每个环的配置（账户 + 余量项）解析出要显示的指标
    static func resolve(
        slots: [MenuBarSlot],
        accounts: [AccountProfile],
        states: [String: AccountQuotaState]
    ) -> [MenuBarMetric] {
        slots.map { slot in
            let state = states[slot.accountID] ?? AccountQuotaState(accountID: slot.accountID)
            let accountName = accounts.first(where: { $0.id == slot.accountID })?.name ?? "未知账户"
            let itemTitle = title(for: slot.metricKey)
            return MenuBarMetric(
                slotID: slot.id,
                key: slot.metricKey,
                title: itemTitle,
                percent: percent(for: slot.metricKey, models: state.models),
                detail: sourceDetail(forKey: slot.metricKey, title: itemTitle, models: state.models),
                accountID: slot.accountID,
                accountName: accountName,
                error: state.error
            )
        }
    }

    /// 展示项 key 对应的标题（找不到时退回 key 本身）
    static func title(for key: String) -> String {
        options().first(where: { $0.key == key })?.title ?? key
    }

    /// 某个展示项的来源说明：明确到模型与周期（5 小时窗口 / 本周额度），供悬停提示使用
    static func sourceDetail(forKey key: String, title: String, models: [ModelRemain]) -> String {
        switch key {
        case "min", "interval_min", "weekly_min":
            guard let candidate = lowestCandidate(forKey: key, models: models) else { return title }
            switch key {
            case "min":
                return "\(title)（\(candidate.model.displayName) · \(candidate.period.title)）"
            case "interval_min":
                return "\(title)（\(candidate.model.displayName) · 5 小时窗口）"
            default:
                return "\(title)（\(candidate.model.displayName) · 本周额度）"
            }
        default:
            let parts = key.split(separator: ":")
            guard parts.count == 3, parts[0] == "model",
                  let period = QuotaPeriod(rawValue: String(parts[2])) else {
                return title
            }
            let name = displayName(for: String(parts[1]), models: models)
            return "\(name) · \(period.title)"
        }
    }

    /// 汇总项实际来自哪一项（最低余量的模型 × 周期）
    private static func lowestCandidate(
        forKey key: String,
        models: [ModelRemain]
    ) -> (model: ModelRemain, period: QuotaPeriod)? {
        let periods: [QuotaPeriod]
        switch key {
        case "min": periods = QuotaPeriod.allCases
        case "interval_min": periods = [.interval]
        case "weekly_min": periods = [.weekly]
        default: return nil
        }
        var best: (model: ModelRemain, period: QuotaPeriod)?
        for model in models {
            for period in periods where model.isAvailable(period) {
                if let current = best {
                    if model.remainingPercent(period) < current.model.remainingPercent(current.period) {
                        best = (model, period)
                    }
                } else {
                    best = (model, period)
                }
            }
        }
        return best
    }

    private static func displayName(for modelName: String, models: [ModelRemain]) -> String {
        if let model = models.first(where: { $0.modelName == modelName }) {
            return model.displayName
        }
        if let known = knownModels.first(where: { $0.name == modelName }) {
            return known.display
        }
        return modelName
    }

    /// 某个 key 对应的百分比；数据缺失或套餐不含该周期限额（status = 3）时返回 nil（图标显示空轨道）
    static func percent(for key: String, models: [ModelRemain]) -> Int? {
        switch key {
        case "min":
            return LabelFormatter.minPercent(models)
        case "interval_min":
            return models.filter { $0.isAvailable(.interval) }.map(\.intervalRemainingPercent).min()
        case "weekly_min":
            return models.filter { $0.isAvailable(.weekly) }.map(\.weeklyRemainingPercent).min()
        default:
            let parts = key.split(separator: ":")
            guard parts.count == 3, parts[0] == "model",
                  let m = models.first(where: { $0.modelName == String(parts[1]) }),
                  let period = QuotaPeriod(rawValue: String(parts[2])) else {
                return nil
            }
            guard m.isAvailable(period) else { return nil }
            return m.remainingPercent(period)
        }
    }
}
