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

    /// 所有可选内容（顺序即菜单栏里的显示顺序）
    static func options() -> [(key: String, title: String, hint: String)] {
        var list: [(key: String, title: String, hint: String)] = [
            ("min", "最低余量", "所有额度中最低的一项"),
            ("interval_min", "窗口 · 最低", "各模型 5 小时窗口剩余中的最低值"),
            ("weekly_min", "本周 · 最低", "各模型本周额度剩余中的最低值")
        ]
        for item in knownModels {
            list.append((
                "model:\(item.name):interval",
                "\(item.display) · 窗口",
                "\(item.display)的 5 小时窗口剩余"
            ))
            list.append((
                "model:\(item.name):weekly",
                "\(item.display) · 本周",
                "\(item.display)的本周额度剩余"
            ))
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
