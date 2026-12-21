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

/// 接口返回的周期状态（`current_interval_status` / `current_weekly_status`）
///
/// 语义来自实测抓包（CC Switch #8123）与 mmx CLI 源码：
/// - 1：额度正常
/// - 2：额度已耗尽，窗口仍在计时，remaining_percent 为 0
/// - 3：套餐无此限额 / 无限（remaining_percent 恒为 100）
enum QuotaStatus: Int {
    case active = 1
    case exhausted = 2
    case inactive = 3
}

/// 单个账户最近一次查询的运行时状态（不持久化）
struct AccountQuotaState: Identifiable {
    var id: String { accountID }

    let accountID: String
    var models: [ModelRemain] = []
    var error: String?
    var lastUpdated: Date?
    var isRefreshing = false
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
    var intervalStatus: Int?
    var weeklyTotal: Int?
    var weeklyUsed: Int?
    var weeklyRemainingPercent: Int
    var weeklyEndTime: Double?
    var weeklyBoostPermille: Int?
    var weeklyStatus: Int?

    enum CodingKeys: String, CodingKey {
        case modelName = "model_name"
        case intervalTotal = "current_interval_total_count"
        case intervalUsed = "current_interval_usage_count"
        case intervalRemainingPercent = "current_interval_remaining_percent"
        case intervalEndTime = "end_time"
        case intervalStatus = "current_interval_status"
        case weeklyTotal = "current_weekly_total_count"
        case weeklyUsed = "current_weekly_usage_count"
        case weeklyRemainingPercent = "current_weekly_remaining_percent"
        case weeklyEndTime = "weekly_end_time"
        case weeklyBoostPermille = "weekly_boost_permille"
        case weeklyStatus = "current_weekly_status"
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

    /// 接口返回的周期状态码
    func status(_ period: QuotaPeriod) -> QuotaStatus? {
        let raw = period == .weekly ? weeklyStatus : intervalStatus
        return raw.flatMap(QuotaStatus.init(rawValue:))
    }

    /// 该周期在当前套餐里是否存在限额。
    ///
    /// 判定依据是接口的 `current_*_status`：
    /// - 1 = 额度正常；2 = **额度已耗尽（窗口仍在计时，remaining_percent = 0）** → 都要显示
    /// - 3 = 套餐无此限额 / 无限 → 不显示
    ///
    /// 早期版本曾用「total / used / percent 全为 0」来猜「无额度」，那是错的：
    /// 通用模型按 token 计费、不走次数制，用尽时 total / used 同样是 0，
    /// 会把真实的「已用完」误判成「没有这项额度」。现仅在接口没给 status 时才退回该启发式。
    func isAvailable(_ period: QuotaPeriod) -> Bool {
        if let status = status(period) {
            return status != .inactive
        }
        return (total(period) ?? 0) > 0
            || (used(period) ?? 0) > 0
            || remainingPercent(period) > 0
    }

    /// 该周期额度是否已耗尽（status = 2）
    func isExhausted(_ period: QuotaPeriod) -> Bool {
        status(period) == .exhausted
    }
}
