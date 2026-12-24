import AppKit
import SwiftUI

/// 设置页里的「套餐账户」管理区（方式一：每账户独立 MMX_CONFIG_DIR）。
struct AccountSettingsSection: View {
    @EnvironmentObject var service: QuotaService
    @EnvironmentObject var settings: AppSettings

    // 纯 CLT 工具链没有 SwiftUI 的 @State 宏插件，改用 ObservableObject 承载局部 UI 状态。
    @StateObject private var ui = AccountSettingsUIModel()

    private var showAddAlert: Bool {
        get { ui.showAddAlert }
        nonmutating set { ui.showAddAlert = newValue }
    }
    private var addName: String {
        get { ui.addName }
        nonmutating set { ui.addName = newValue }
    }
    private var renameTargetID: String? {
        get { ui.renameTargetID }
        nonmutating set { ui.renameTargetID = newValue }
    }
    private var renameName: String {
        get { ui.renameName }
        nonmutating set { ui.renameName = newValue }
    }
    private var deleteTarget: AccountProfile? {
        get { ui.deleteTarget }
        nonmutating set { ui.deleteTarget = newValue }
    }
    private var actionNotice: String? {
        get { ui.actionNotice }
        nonmutating set { ui.actionNotice = newValue }
    }

    private var selectedAccount: AccountProfile { settings.selectedAccount }
    private var selectedState: AccountQuotaState { service.state(for: selectedAccount.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if ui.isManaging {
                managementHeader
                accountList
                selectedAccountCard
            } else {
                accountSummary
            }
        }
        .alert("添加账户", isPresented: $ui.showAddAlert) {
            TextField("账户名称", text: $ui.addName)
            Button("取消", role: .cancel) { addName = "" }
            Button("添加") {
                settings.addAccount(name: addName)
                addName = ""
                ui.isManaging = true
            }
        } message: {
            Text("会创建独立的 MMX 配置目录并自动选中；下一步按提示在终端完成登录。")
        }
        .alert("重命名账户", isPresented: renamePresented, presenting: renameTargetAccount) { account in
            TextField("账户名称", text: $ui.renameName)
            Button("取消", role: .cancel) {
                ui.renameName = ""
            }
            Button("保存") {
                settings.renameAccount(id: account.id, name: ui.renameName)
                ui.renameName = ""
            }
        } message: { account in
            Text(account.isDefault
                 ? "默认账户只修改显示名称，仍沿用 ~/.mmx 登录，不影响凭证与额度。"
                 : "只修改显示名称，不影响配置目录和登录状态。")
        }
        .alert("删除账户？", isPresented: deletePresented, presenting: deleteTarget) { account in
            Button("取消", role: .cancel) { deleteTarget = nil }
            Button("删除", role: .destructive) {
                deleteAccount(account)
                deleteTarget = nil
            }
        } message: { account in
            Text("将移除「\(account.name)」，并把它的独立配置目录移到废纸篓。此操作可在废纸篓中恢复。")
        }
        .onChange(of: settings.selectedAccountID) { _, _ in
            actionNotice = nil
        }
    }

    // MARK: - 摘要 / 管理模式切换

    /// 默认只展示账户胶囊摘要；进入“管理”后才展开完整列表与登录配置
    private var accountSummary: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Text("共 \(settings.accounts.count) 个账户，各自独立登录、互不影响。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Button {
                    addName = settings.nextAccountName()
                    showAddAlert = true
                } label: {
                    Label("添加账户", systemImage: "plus")
                }
                .controlSize(.small)
                Button {
                    ui.isManaging = true
                } label: {
                    Label("管理", systemImage: "slider.horizontal.3")
                }
                .controlSize(.small)
                .help("管理账户登录、重命名、删除与刷新")
            }

            HStack(spacing: 8) {
                ForEach(settings.accounts) { account in
                    accountChip(account)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.vertical, 2)
    }

    private var managementHeader: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("每个账户使用独立的 MMX 配置目录，登录和额度互不影响。")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button {
                addName = settings.nextAccountName()
                showAddAlert = true
            } label: {
                Label("添加账户", systemImage: "plus")
            }
            .controlSize(.small)
            Button {
                ui.isManaging = false
            } label: {
                Label("完成", systemImage: "checkmark")
            }
            .controlSize(.small)
        }
    }

    private func accountChip(_ account: AccountProfile) -> some View {
        let isSelected = account.id == settings.selectedAccountID
        let state = service.state(for: account.id)
        let status = statusInfo(for: state)

        return Button {
            select(account)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(0.55))
                Text(account.name)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                    .lineLimit(1)
                if account.isDefault {
                    Text("默认")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Color.primary.opacity(0.07), in: Capsule())
                }
                Circle()
                    .fill(status.color)
                    .frame(width: 5, height: 5)
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(
                Capsule().fill(isSelected ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.045))
            )
            .overlay(
                Capsule().strokeBorder(
                    isSelected ? Color.accentColor.opacity(0.45) : Color.primary.opacity(0.08),
                    lineWidth: 0.5
                )
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(state.error.map { "\(account.name)：\($0)" } ?? "切换到「\(account.name)」并刷新额度")
    }

    // MARK: - 账户列表

    private var accountList: some View {
        VStack(spacing: 0) {
            ForEach(Array(settings.accounts.enumerated()), id: \.element.id) { index, account in
                accountRow(account)
                if index < settings.accounts.count - 1 {
                    Divider().opacity(0.6).padding(.leading, 34)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.09), lineWidth: 0.5)
        )
    }

    private func accountRow(_ account: AccountProfile) -> some View {
        let isSelected = account.id == settings.selectedAccountID
        let state = service.state(for: account.id)
        let status = statusInfo(for: state)

        return HStack(spacing: 9) {
            Button {
                select(account)
            } label: {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(0.65))
                    .frame(width: 16, height: 16)
            }
            .buttonStyle(.plain)
            .help("设为当前展示账户")

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(account.name)
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)
                    if account.isDefault {
                        Text("默认")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.primary.opacity(0.08), in: Capsule())
                    }
                }
                Text(account.isDefault
                     ? "沿用 ~/.mmx 登录"
                     : AccountConfigStore.displayDirectory(for: account))
                    .font(.system(size: 10, design: account.isDefault ? .default : .monospaced))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 6)

            if state.isRefreshing {
                ProgressView().controlSize(.mini)
            } else {
                HStack(spacing: 4) {
                    Circle()
                        .fill(status.color)
                        .frame(width: 5, height: 5)
                    Text(status.text)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(status.color)
                }
            }

            if let error = state.error {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 10.5))
                    .foregroundStyle(QuotaStyle.critical)
                    .help(error)
            }

            Button {
                Task { await service.refreshAccount(account.id) }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11, weight: .medium))
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .disabled(state.isRefreshing)
            .help("刷新「\(account.name)」的额度")

            Menu {
                Button {
                    copyLoginCommand(for: account)
                } label: {
                    Label("复制登录命令", systemImage: "doc.on.doc")
                }
                Button {
                    openTerminalLogin(for: account)
                } label: {
                    Label("在终端中登录", systemImage: "terminal")
                }
                Button {
                    Task { await service.refreshAccount(account.id) }
                } label: {
                    Label("测试连接", systemImage: "arrow.clockwise")
                }
                Divider()
                Button {
                    renameName = account.name
                    renameTargetID = account.id
                } label: {
                    Label("重命名", systemImage: "pencil")
                }
                if !account.isDefault {
                    Divider()
                    Button(role: .destructive) {
                        deleteTarget = account
                    } label: {
                        Label("删除账户…", systemImage: "trash")
                    }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("更多操作")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(isSelected ? Color.accentColor.opacity(0.075) : Color.clear)
    }

    // MARK: - 当前选中账户：登录命令与状态

    private var selectedAccountCard: some View {
        let account = selectedAccount
        let state = selectedState
        let command = loginCommand(for: account)
        let hasConfig = AccountConfigStore.hasLoginConfig(for: account)

        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text("\(account.name) · 登录配置")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                HStack(spacing: 4) {
                    Circle()
                        .fill(hasConfig ? QuotaStyle.healthy : Color.secondary.opacity(0.5))
                        .frame(width: 5, height: 5)
                    Text(hasConfig ? "已发现配置文件" : "尚未发现配置文件")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                .help("只检查 config.json 是否存在；登录是否有效以“测试连接”结果为准。")
            }

            HStack(spacing: 4) {
                Text("配置目录")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                Text(AccountConfigStore.displayDirectory(for: account))
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            HStack(alignment: .top, spacing: 6) {
                Text(command)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Button {
                    copyLoginCommand(for: account)
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
                .help("复制登录命令")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.primary.opacity(0.045))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
            )

            HStack(spacing: 8) {
                Button {
                    openTerminalLogin(for: account)
                } label: {
                    Label("在终端中登录", systemImage: "terminal")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button {
                    copyLoginCommand(for: account)
                } label: {
                    Label("复制命令", systemImage: "doc.on.doc")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    Task { await service.refreshAccount(account.id) }
                } label: {
                    Label(state.isRefreshing ? "测试中…" : "测试连接", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(state.isRefreshing)

                Spacer()
            }

            Text("登录在系统终端里完成，OAuth 或 API Key 均可；本应用不读取、不保存 Key。")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)

            if let error = state.error {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10.5))
                        .foregroundStyle(QuotaStyle.critical)
                    Text(error)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(QuotaStyle.critical.opacity(0.10))
                )
            }

            if let actionNotice {
                Text(actionNotice)
                    .font(.caption2)
                    .foregroundStyle(Color.accentColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 4)
        .padding(.horizontal, 2)
        .padding(.bottom, 2)
    }

    // MARK: - 状态与操作

    private struct StatusInfo {
        let text: String
        let color: Color
    }

    private func statusInfo(for state: AccountQuotaState) -> StatusInfo {
        if state.isRefreshing { return StatusInfo(text: "刷新中", color: .secondary) }
        if state.error != nil {
            return StatusInfo(
                text: state.models.isEmpty ? "未连接" : "刷新异常",
                color: QuotaStyle.critical
            )
        }
        if state.lastUpdated != nil {
            return StatusInfo(text: "正常", color: QuotaStyle.healthy)
        }
        return StatusInfo(text: "待刷新", color: .secondary)
    }

    private func loginCommand(for account: AccountProfile) -> String {
        AccountConfigStore.loginCommand(for: account, mmxPath: service.currentMMXPath)
    }

    private func select(_ account: AccountProfile) {
        settings.selectAccount(id: account.id)
        Task { await service.refreshAccount(account.id) }
    }

    private func copyLoginCommand(for account: AccountProfile) {
        let command = loginCommand(for: account)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
        actionNotice = "已复制「\(account.name)」的登录命令，可粘贴到终端执行。"
    }

    private func openTerminalLogin(for account: AccountProfile) {
        do {
            _ = try AccountConfigStore.ensureDirectory(for: account)
        } catch {
            actionNotice = "无法创建配置目录：\(error.localizedDescription)"
            return
        }
        let command = loginCommand(for: account)
        TerminalLauncher.runInTerminal(command: command)
        actionNotice = "已在终端中打开「\(account.name)」的登录流程；完成后点“测试连接”。若终端没有自动执行，请粘贴已复制的命令。"
    }

    private func deleteAccount(_ account: AccountProfile) {
        guard let removed = settings.removeAccount(id: account.id) else { return }
        do {
            if let trashed = try AccountConfigStore.trashDirectory(for: removed) {
                actionNotice = "已移除「\(removed.name)」，配置目录已移到废纸篓：\(trashed.path)"
            } else {
                actionNotice = "已移除「\(removed.name)」。"
            }
        } catch {
            actionNotice = "已从列表移除「\(removed.name)」，但配置目录移到废纸篓失败：\(error.localizedDescription)"
        }
    }

    /// 弹窗展示时把账户对象一并传入；即使 dismiss 先清空 renameTargetID，保存动作仍持有正确账户
    private var renameTargetAccount: AccountProfile? {
        guard let id = renameTargetID else { return nil }
        return settings.account(withID: id)
    }

    private var renamePresented: Binding<Bool> {
        Binding(
            get: { renameTargetID != nil },
            set: { presented in
                if !presented {
                    renameTargetID = nil
                }
            }
        )
    }

    private var deletePresented: Binding<Bool> {
        Binding(
            get: { deleteTarget != nil },
            set: { presented in
                if !presented { deleteTarget = nil }
            }
        )
    }
}

/// 账户设置区的本地 UI 状态（不持久化）。
@MainActor
final class AccountSettingsUIModel: ObservableObject {
    @Published var showAddAlert = false
    @Published var addName = ""
    @Published var renameTargetID: String?
    @Published var renameName = ""
    @Published var deleteTarget: AccountProfile?
    @Published var actionNotice: String?
    @Published var isManaging = false
}
