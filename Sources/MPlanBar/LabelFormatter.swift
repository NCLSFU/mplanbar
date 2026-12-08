import Foundation

/// 把数据渲染成菜单栏文本
enum LabelFormatter {
    /// 已知模型的展示名（即使当前数据里没有，也生成占位变量）
    private static let knownModels: [(name: String, display: String)] = [
        ("general", "通用"),
        ("video", "视频"),
        ("image", "图片"),
        ("audio", "语音")
    ]

    /// 旧版英文变量 → 中文变量
    private static let legacyMap: [(english: String, chinese: String)] = [
        ("{general_interval}", "{通用·窗口}"),
        ("{general_weekly}", "{通用·本周}"),
        ("{video_interval}", "{视频·窗口}"),
        ("{video_weekly}", "{视频·本周}"),
        ("{image_interval}", "{图片·窗口}"),
        ("{image_weekly}", "{图片·本周}"),
        ("{audio_interval}", "{语音·窗口}"),
        ("{audio_weekly}", "{语音·本周}"),
        ("{min}", "{最低}")
    ]

    /// 把模板里的旧英文变量替换成中文变量
    static func migrateToChinese(_ template: String) -> String {
        var out = template
        for item in legacyMap {
            out = out.replacingOccurrences(of: item.english, with: item.chinese)
        }
        return out
    }

    /// 可插入的变量列表（供设置界面生成按钮）
    static func variables(for models: [ModelRemain]) -> [(token: String, hint: String)] {
        var list: [(String, String)] = []
        for item in knownModels {
            let m = models.first { $0.modelName == item.name }
            let interval = m.map { "\($0.intervalRemainingPercent)%" } ?? "--"
            let weekly = m.map { "\($0.weeklyRemainingPercent)%" } ?? "--"
            list.append(("{\(item.display)·窗口}",
                         "\(item.display) · 5 小时窗口剩余（当前 \(interval)）"))
            list.append(("{\(item.display)·本周}",
                         "\(item.display) · 本周额度剩余（当前 \(weekly)）"))
        }
        let minText = minPercent(models).map { "\($0)%" } ?? "--"
        list.append(("{最低}", "所有额度中最低的一项（当前 \(minText)）"))
        return list
    }

    /// 渲染模板
    static func render(template: String, models: [ModelRemain]) -> String {
        var out = template
        var tokens: [String: String] = [:]

        let minToken = minPercent(models).map { "\($0)" } ?? "--"
        tokens["{最低}"] = minToken
        tokens["{min}"] = minToken

        for item in knownModels {
            let m = models.first { $0.modelName == item.name }
            let interval = m.map { "\($0.intervalRemainingPercent)" } ?? "--"
            let weekly = m.map { "\($0.weeklyRemainingPercent)" } ?? "--"
            tokens["{\(item.display)·窗口}"] = interval
            tokens["{\(item.display)·本周}"] = weekly
            tokens["{\(item.name)_interval}"] = interval
            tokens["{\(item.name)_weekly}"] = weekly
        }

        // 未在已知列表里的模型，按展示名 / 原始名都能引用
        for m in models where !knownModels.contains(where: { $0.name == m.modelName }) {
            tokens["{\(m.displayName)·窗口}"] = "\(m.intervalRemainingPercent)"
            tokens["{\(m.displayName)·本周}"] = "\(m.weeklyRemainingPercent)"
            tokens["{\(m.modelName)_interval}"] = "\(m.intervalRemainingPercent)"
            tokens["{\(m.modelName)_weekly}"] = "\(m.weeklyRemainingPercent)"
        }

        // 长变量优先替换，避免短变量截断长变量
        for key in tokens.keys.sorted(by: { $0.count > $1.count }) {
            out = out.replacingOccurrences(of: key, with: tokens[key] ?? "")
        }
        return out
    }

    static func minPercent(_ models: [ModelRemain]) -> Int? {
        let pcts = models.flatMap { [$0.intervalRemainingPercent, $0.weeklyRemainingPercent] }
        return pcts.min()
    }
}
