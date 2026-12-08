import Foundation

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
}
