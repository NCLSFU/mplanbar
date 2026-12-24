import Foundation
import Combine
import ServiceManagement

/// 全局设置（持久化到 UserDefaults）
@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    @Published var refreshSeconds: Int {
        didSet { UserDefaults.standard.set(refreshSeconds, forKey: "refreshSeconds") }
    }
    @Published var labelMode: String {
        didSet { UserDefaults.standard.set(labelMode, forKey: "labelMode") }
    }
    /// 菜单栏展示哪些余量项（可多选，key 见 MetricResolver.options）
    @Published var menuBarMetrics: [String] {
        didSet { UserDefaults.standard.set(menuBarMetrics, forKey: "menuBarMetrics") }
    }
    /// 面板里每个模型显示哪些周期（模型名 → QuotaPeriod.rawValue 列表）
    @Published var panelPeriods: [String: [String]] {
        didSet { UserDefaults.standard.set(panelPeriods, forKey: "panelPeriods") }
    }
    @Published var customTemplate: String {
        didSet { UserDefaults.standard.set(customTemplate, forKey: "customTemplate") }
    }
    @Published var warnThreshold: Int {
        didSet { UserDefaults.standard.set(warnThreshold, forKey: "warnThreshold") }
    }
    @Published var mmxPathOverride: String {
        didSet { UserDefaults.standard.set(mmxPathOverride, forKey: "mmxPathOverride") }
    }
    @Published var launchAtLogin: Bool {
        didSet { UserDefaults.standard.set(launchAtLogin, forKey: "launchAtLogin") }
    }

    /// 多账户列表。账户只存元数据，登录凭证始终由各自 mmx 配置目录保存。
    @Published var accounts: [AccountProfile] {
        didSet {
            if let data = try? JSONEncoder().encode(accounts) {
                UserDefaults.standard.set(data, forKey: Self.accountsKey)
            }
            // 选中的账户被移除时回退到默认账户
            if !accounts.contains(where: { $0.id == selectedAccountID }) {
                selectedAccountID = AccountProfile.defaultID
            }
        }
    }

    /// 当前菜单栏 / 面板 / 文字模板展示的账户
    @Published var selectedAccountID: String {
        didSet { UserDefaults.standard.set(selectedAccountID, forKey: "selectedAccountID") }
    }

    private static let accountsKey = "accounts.v1"

    private init() {
        let d = UserDefaults.standard
        d.register(defaults: [
            "refreshSeconds": AppDefaults.refreshSeconds,
            "labelMode": AppDefaults.labelMode,
            "menuBarMetrics": AppDefaults.menuBarMetrics,
            "panelPeriods": AppDefaults.panelPeriods,
            "customTemplate": AppDefaults.customTemplate,
            "warnThreshold": AppDefaults.warnThreshold,
            "mmxPathOverride": AppDefaults.mmxPathOverride,
            "launchAtLogin": AppDefaults.launchAtLogin,
        ])
        // 迁移旧版「分钟」设置
        if d.object(forKey: "refreshSeconds") == nil,
           let oldMinutes = d.object(forKey: "refreshMinutes") as? Int, oldMinutes > 0 {
            d.set(oldMinutes * 60, forKey: "refreshSeconds")
        }
        refreshSeconds = d.integer(forKey: "refreshSeconds")
        labelMode = Self.normalizeLabelMode(d.string(forKey: "labelMode"))

        // 展示内容：过滤掉已不认识的 key，保证至少一项
        let validKeys = Set(MetricResolver.options().map(\.key))
        let stored = (d.array(forKey: "menuBarMetrics") as? [String]) ?? AppDefaults.menuBarMetrics
        let cleaned = stored.filter { validKeys.contains($0) }
        menuBarMetrics = cleaned.isEmpty ? AppDefaults.menuBarMetrics : cleaned

        // 面板周期：过滤非法值、去重、按固定顺序排列；被清空的模型回退到默认值
        let storedPeriods = (d.dictionary(forKey: "panelPeriods") as? [String: [String]]) ?? [:]
        var normalized: [String: [String]] = [:]
        for (model, raw) in storedPeriods {
            let picked = QuotaPeriod.allCases
                .filter { raw.contains($0.rawValue) }
                .map(\.rawValue)
            normalized[model] = picked.isEmpty ? Self.fallbackPeriods(for: model) : picked
        }
        panelPeriods = normalized

        // 迁移旧版英文模板变量 → 中文变量，并写回
        let rawTemplate = d.string(forKey: "customTemplate") ?? AppDefaults.customTemplate
        let migrated = LabelFormatter.migrateToChinese(rawTemplate)
        if migrated != rawTemplate {
            d.set(migrated, forKey: "customTemplate")
        }
        customTemplate = migrated

        warnThreshold = d.integer(forKey: "warnThreshold")
        mmxPathOverride = d.string(forKey: "mmxPathOverride") ?? AppDefaults.mmxPathOverride
        launchAtLogin = d.bool(forKey: "launchAtLogin")

        // 多账户：首次启动只有默认账户，行为与旧版完全一致
        let decoded: [AccountProfile]
        if let data = d.data(forKey: Self.accountsKey),
           let stored = try? JSONDecoder().decode([AccountProfile].self, from: data) {
            decoded = stored
        } else {
            decoded = [.defaultAccount]
        }
        let normalizedAccounts = Self.normalizeAccounts(decoded)
        accounts = normalizedAccounts
        let storedSelection = d.string(forKey: "selectedAccountID") ?? AccountProfile.defaultID
        if normalizedAccounts.contains(where: { $0.id == storedSelection }) {
            selectedAccountID = storedSelection
        } else {
            selectedAccountID = AccountProfile.defaultID
            d.set(AccountProfile.defaultID, forKey: "selectedAccountID")
        }
    }

    /// 保证默认账户始终存在、自定义账户 ID 是合法 UUID 且不重复。
    private static func normalizeAccounts(_ raw: [AccountProfile]) -> [AccountProfile] {
        let storedDefault = raw.first(where: \.isDefault)
        let defaultName = storedDefault?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        var list: [AccountProfile] = [
            AccountProfile(
                id: AccountProfile.defaultID,
                name: defaultName.isEmpty ? AccountProfile.defaultAccount.name : defaultName,
                isolatedConfig: false
            )
        ]
        var seen: Set<String> = [AccountProfile.defaultID]
        for item in raw where !item.isDefault {
            guard let uuid = UUID(uuidString: item.id) else { continue }
            let id = uuid.uuidString.lowercased()
            guard seen.insert(id).inserted else { continue }
            let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            list.append(AccountProfile(
                id: id,
                name: name.isEmpty ? "未命名账户" : name,
                isolatedConfig: true
            ))
        }
        return list
    }

    /// 兼容历史版本的显示模式值
    private static func normalizeLabelMode(_ raw: String?) -> String {
        switch raw {
        case "bar", "bar_number", "ring", "ring_only", "ring_value", "text": return raw!
        case "icon": return "ring_only"
        case "template": return "text"
        default: return AppDefaults.labelMode
        }
    }

    /// 某个模型的默认周期（未知模型两个周期都显示）
    private static func fallbackPeriods(for model: String) -> [String] {
        AppDefaults.panelPeriods[model] ?? AppDefaults.defaultPeriods
    }

    // MARK: - 面板周期

    /// 某个模型当前勾选的周期（顺序固定：窗口 → 本周）
    func periods(for model: String) -> [QuotaPeriod] {
        let raw = panelPeriods[model] ?? Self.fallbackPeriods(for: model)
        return QuotaPeriod.allCases.filter { raw.contains($0.rawValue) }
    }

    /// 勾选 / 取消某个模型的某个周期。每个模型至少保留一个周期。
    func togglePanelPeriod(model: String, period: QuotaPeriod) {
        var current = periods(for: model)
        if let index = current.firstIndex(of: period) {
            guard current.count > 1 else { return }
            current.remove(at: index)
        } else {
            current = QuotaPeriod.allCases.filter { current.contains($0) || $0 == period }
        }
        var next = panelPeriods
        next[model] = current.map(\.rawValue)
        panelPeriods = next
    }

    // MARK: - 多账户

    var selectedAccount: AccountProfile {
        accounts.first(where: { $0.id == selectedAccountID }) ?? .defaultAccount
    }

    func account(withID id: String) -> AccountProfile? {
        accounts.first(where: { $0.id == id })
    }

    /// 下一个可用的默认名称（「账户 2」「账户 3」…）。
    func nextAccountName() -> String {
        let existing = Set(accounts.map(\.name))
        var index = accounts.count + 1
        while existing.contains("账户 \(index)") {
            index += 1
        }
        return "账户 \(index)"
    }

    /// 新增一个隔离账户并选中。配置目录立即以 0700 权限创建，登录由用户在终端完成。
    @discardableResult
    func addAccount(name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let account = AccountProfile(
            id: UUID().uuidString.lowercased(),
            name: trimmed.isEmpty ? nextAccountName() : trimmed,
            isolatedConfig: true
        )
        _ = try? AccountConfigStore.ensureDirectory(for: account)
        accounts.append(account)
        selectedAccountID = account.id
        return account.id
    }

    func renameAccount(id: String, name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = accounts.firstIndex(where: { $0.id == id }) else { return }
        var next = accounts
        next[index].name = trimmed
        accounts = next
    }

    /// 从列表移除账户（不负责删除目录，调用方可在确认后把目录移到废纸篓）。
    @discardableResult
    func removeAccount(id: String) -> AccountProfile? {
        guard id != AccountProfile.defaultID,
              let index = accounts.firstIndex(where: { $0.id == id }) else { return nil }
        let removed = accounts[index]
        accounts.remove(at: index)
        if selectedAccountID == id {
            selectedAccountID = AccountProfile.defaultID
        }
        return removed
    }

    func selectAccount(id: String) {
        guard accounts.contains(where: { $0.id == id }) else { return }
        selectedAccountID = id
    }

    /// 恢复默认设置。
    /// 保留 mmx 路径、开机自启、多账户与登录配置，避免误删用户环境里的设置。
    func resetToDefaults() {
        refreshSeconds = AppDefaults.refreshSeconds
        labelMode = AppDefaults.labelMode
        menuBarMetrics = AppDefaults.menuBarMetrics
        panelPeriods = AppDefaults.panelPeriods
        customTemplate = AppDefaults.customTemplate
        warnThreshold = AppDefaults.warnThreshold
    }

    /// 开机自启（SMAppService）
    func applyLaunchAtLogin(_ on: Bool) {
        launchAtLogin = on
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("MPlanBar: SMAppService 操作失败: \(error.localizedDescription)")
        }
    }
}
