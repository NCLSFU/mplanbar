import Foundation

/// 额度周期：5 小时窗口 / 本周
enum QuotaPeriod: String, CaseIterable, Identifiable {
    case interval
    case weekly

    var id: String { rawValue }

    /// 面板里的完整标题
    var title: String {
        switch self {
        case .interval: return "5 小时窗口"
        case .weekly: return "本周额度"
        }
    }

    /// 设置里的紧凑标题
    var shortTitle: String {
        switch self {
        case .interval: return "窗口"
        case .weekly: return "本周"
        }
    }
}

/// mmx quota 返回的数据模型
struct QuotaResponse: Codable {
    var modelRemains: [ModelRemain]?
    var baseResp: BaseResp?

    enum CodingKeys: String, CodingKey {
        case modelRemains = "model_remains"
        case baseResp = "base_resp"
    }
}

struct BaseResp: Codable {
    var statusCode: Int?
    var statusMsg: String?

    enum CodingKeys: String, CodingKey {
        case statusCode = "status_code"
        case statusMsg = "status_msg"
    }
}

struct ModelRemain: Codable, Identifiable {
    var id: String { modelName }

    var modelName: String
    var intervalTotal: Int?
    var intervalUsed: Int?
    var intervalRemainingPercent: Int
    var intervalEndTime: Double?
    var weeklyTotal: Int?
    var weeklyUsed: Int?
    var weeklyRemainingPercent: Int
    var weeklyEndTime: Double?
    var weeklyBoostPermille: Int?

    enum CodingKeys: String, CodingKey {
        case modelName = "model_name"
        case intervalTotal = "current_interval_total_count"
        case intervalUsed = "current_interval_usage_count"
        case intervalRemainingPercent = "current_interval_remaining_percent"
        case intervalEndTime = "end_time"
        case weeklyTotal = "current_weekly_total_count"
        case weeklyUsed = "current_weekly_usage_count"
        case weeklyRemainingPercent = "current_weekly_remaining_percent"
        case weeklyEndTime = "weekly_end_time"
        case weeklyBoostPermille = "weekly_boost_permille"
    }

    /// 面板里展示的友好名称
    var displayName: String {
        switch modelName {
        case "general": return "通用对话"
        case "video": return "视频生成"
        case "image": return "图片生成"
        case "audio": return "语音"
        default: return modelName
        }
    }

    // MARK: - 按周期取值

    func remainingPercent(_ period: QuotaPeriod) -> Int {
        period == .weekly ? weeklyRemainingPercent : intervalRemainingPercent
    }

    func used(_ period: QuotaPeriod) -> Int? {
        period == .weekly ? weeklyUsed : intervalUsed
    }

    func total(_ period: QuotaPeriod) -> Int? {
        period == .weekly ? weeklyTotal : intervalTotal
    }

    func endTime(_ period: QuotaPeriod) -> Double? {
        period == .weekly ? weeklyEndTime : intervalEndTime
    }

    /// 该周期是否有真实额度数据。
    ///
    /// mmx 对「套餐里根本没有该周期额度」的情况会返回 total / used 均为 0 且百分比为 0
    /// （例如 general 的 5 小时窗口）。此时若照常显示会得到一个误导性的 0%，
    /// 还会把「最低余量」拉成 0 并触发误报警，所以统一视为「无数据」。
    ///
    /// 注意：weekly 可能 total / used 都为 0 但百分比有意义（如 general 的 86%），
    /// 因此不能只看 total，只有三者全为 0 才判定为无数据。
    func hasData(_ period: QuotaPeriod) -> Bool {
        (total(period) ?? 0) > 0
            || (used(period) ?? 0) > 0
            || remainingPercent(period) > 0
    }
}
