import Foundation

/// 菜单栏里可展示的单个余量项
struct MenuBarMetric: Identifiable, Equatable {
    let key: String
    let title: String
    let percent: Int?

    var id: String { key }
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

    /// 按勾选项解析出要显示的指标（顺序跟随 options）
    static func resolve(keys: [String], models: [ModelRemain]) -> [MenuBarMetric] {
        let selected = keys.isEmpty ? AppDefaults.menuBarMetrics : keys
        return options()
            .filter { selected.contains($0.key) }
            .map { MenuBarMetric(key: $0.key, title: $0.title, percent: percent(for: $0.key, models: models)) }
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
