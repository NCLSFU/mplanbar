import Foundation

/// 出厂默认配置。
///
/// 集中定义在一处，`AppSettings` 的兜底值、设置界面的「恢复默认」都引用这里。
/// 改这里的值 = 改变「全新安装」以及点击「恢复默认设置」后的初始状态，
/// 不会影响已经手动改过并保存了配置的用户。
enum AppDefaults {
    /// 自动刷新间隔（秒）
    static let refreshSeconds = 20

    /// 菜单栏显示样式：bar / bar_number / ring_only / ring / ring_value / text
    static let labelMode = "bar_number"

    /// 菜单栏每个环（图标）的配置：账户 + 余量项；数量上限
    static let menuBarSlots = [MenuBarSlot(id: "default", accountID: AccountProfile.defaultID, metricKey: "interval_min")]
    static let maxMenuBarSlots = 4

    /// 面板展示周期：模型名 → 要显示的周期（`QuotaPeriod.rawValue`）
    ///
    /// 视频默认只显示 5 小时窗口（本周额度对视频意义不大）；
    /// 未列出的模型（如未来新增）回退到 `defaultPeriods`。
    static let panelPeriods: [String: [String]] = [
        "general": ["interval", "weekly"],
        "video": ["interval"],
        "image": ["interval", "weekly"],
        "audio": ["interval", "weekly"]
    ]

    /// 未知模型的默认周期：两个周期都显示
    static let defaultPeriods = ["interval", "weekly"]

    /// 文字模板
    static let customTemplate = "G{通用·窗口}% V{视频·窗口}%"

    /// 低额度预警阈值（%）
    static let warnThreshold = 20

    /// mmx 路径覆盖（留空自动探测）
    static let mmxPathOverride = ""

    /// 开机自启
    static let launchAtLogin = false
}
