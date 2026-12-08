import Foundation

/// 出厂默认配置。
///
/// 集中定义在一处，`AppSettings` 的兜底值、设置界面的「恢复默认」都引用这里。
/// 改这里的值 = 改变「全新安装」以及点击「恢复默认设置」后的初始状态，
/// 不会影响已经手动改过并保存了配置的用户。
enum AppDefaults {
    /// 自动刷新间隔（秒）
    static let refreshSeconds = 20

    /// 菜单栏显示样式：bar / bar_number / ring_only / ring / text
    static let labelMode = "bar_number"

    /// 菜单栏展示内容（可多选，key 见 `MetricResolver.options()`）
    static let menuBarMetrics = ["interval_min"]

    /// 文字模板
    static let customTemplate = "G{通用·窗口}% V{视频·窗口}%"

    /// 低额度预警阈值（%）
    static let warnThreshold = 20

    /// mmx 路径覆盖（留空自动探测）
    static let mmxPathOverride = ""

    /// 开机自启
    static let launchAtLogin = false
}
