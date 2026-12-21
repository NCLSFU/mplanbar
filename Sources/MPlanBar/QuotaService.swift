import Foundation
import Combine

/// 负责按账户调用 mmx quota、并定时刷新所有账户
@MainActor
final class QuotaService: ObservableObject {
    /// 每个账户独立的额度、错误与更新时间
    @Published private(set) var states: [String: AccountQuotaState]
    @Published var currentMMXPath: String?

    private var timer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private let settings = AppSettings.shared
    /// 账户 ID → 正在执行的那次刷新令牌；删除账户或重新刷新后旧结果会被丢弃
    private var activeTokens: [String: UUID] = [:]

    init() {
        var initial: [String: AccountQuotaState] = [:]
        for account in settings.accounts {
            initial[account.id] = AccountQuotaState(accountID: account.id)
        }
        states = initial

        // 监听刷新间隔变化，自动重启定时器
        settings.$refreshSeconds
            .removeDuplicates()
            .sink { [weak self] seconds in
                self?.startTimer(intervalSeconds: seconds)
            }
            .store(in: &cancellables)

        // 账户列表增删时同步状态；新增账户立即发起一次查询
        settings.$accounts
            .map { $0.map(\.id) }
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] ids in
                self?.reconcileAccounts(ids)
            }
            .store(in: &cancellables)

        startTimer(intervalSeconds: settings.refreshSeconds)
        Task { await refresh() }
    }

    // MARK: - 当前选中账户的兼容读取口

    /// 当前菜单栏 / 面板 / 设置页展示的账户状态
    var selectedState: AccountQuotaState {
        state(for: settings.selectedAccountID)
    }

    var models: [ModelRemain] { selectedState.models }
    var lastUpdated: Date? { selectedState.lastUpdated }
    var error: String? { selectedState.error }
    var isRefreshing: Bool { selectedState.isRefreshing }

    func state(for accountID: String) -> AccountQuotaState {
        states[accountID] ?? AccountQuotaState(accountID: accountID)
    }

    // MARK: - 定时与账户同步

    func startTimer(intervalSeconds: Int) {
        timer?.invalidate()
        timer = nil
        guard intervalSeconds > 0 else { return }
        let t = Timer(timeInterval: TimeInterval(intervalSeconds), repeats: true) { [weak self] _ in
            Task { await self?.refresh() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func reconcileAccounts(_ ids: [String]) {
        let valid = Set(ids)
        let previous = Set(states.keys)

        for id in previous where !valid.contains(id) {
            activeTokens[id] = nil
            states[id] = nil
        }
        for id in ids where states[id] == nil {
            states[id] = AccountQuotaState(accountID: id)
        }
        for id in ids where !previous.contains(id) {
            Task { await refreshAccount(id) }
        }
    }

    // MARK: - 刷新入口

    /// 刷新所有启用账户（当前为全部账户），最多同时运行 2 个 mmx 子进程
    func refresh() async {
        let mmxPath = MMXLocator.locate(override: settings.mmxPathOverride)
        currentMMXPath = mmxPath

        guard let mmxPath else {
            let message = "未找到 mmx 可执行文件，请在设置中手动指定路径"
            for account in settings.accounts {
                var failed = state(for: account.id)
                failed.isRefreshing = false
                failed.error = message
                states[account.id] = failed
            }
            return
        }

        let ids = settings.accounts.map(\.id)
        let batchSize = 2
        for start in stride(from: 0, to: ids.count, by: batchSize) {
            let end = min(start + batchSize, ids.count)
            let batch = Array(ids[start..<end])
            await withTaskGroup(of: Void.self) { group in
                for id in batch {
                    group.addTask { @MainActor [weak self] in
                        guard let self else { return }
                        await self.refreshAccount(id, resolvedMMXPath: mmxPath)
                    }
                }
            }
        }
    }

    /// 立即刷新单个账户；同一账户已有刷新在途时直接复用等待，不重复创建子进程
    func refreshAccount(_ id: String, resolvedMMXPath: String? = nil) async {
        guard let account = settings.account(withID: id) else { return }
        guard activeTokens[id] == nil else { return }

        let mmxPath = resolvedMMXPath ?? MMXLocator.locate(override: settings.mmxPathOverride)
        currentMMXPath = mmxPath
        guard let mmxPath else {
            var failed = state(for: id)
            failed.error = "未找到 mmx 可执行文件，请在设置中手动指定路径"
            states[id] = failed
            return
        }

        let token = UUID()
        activeTokens[id] = token

        var running = state(for: id)
        running.isRefreshing = true
        states[id] = running

        let configDirectoryPath: String?
        do {
            configDirectoryPath = try AccountConfigStore.ensureDirectory(for: account)?.path
        } catch {
            guard activeTokens[id] == token else { return }
            activeTokens[id] = nil
            var failed = state(for: id)
            failed.isRefreshing = false
            failed.error = "无法创建账户配置目录：\(error.localizedDescription)"
            states[id] = failed
            return
        }

        let result = await Self.fetch(
            mmxPath: mmxPath,
            configDirectoryPath: configDirectoryPath
        )

        // 账户在刷新期间被删除，或已有新的刷新：丢弃这次结果
        guard activeTokens[id] == token, settings.account(withID: id) != nil else { return }
        activeTokens[id] = nil

        var updated = state(for: id)
        updated.isRefreshing = false
        switch result {
        case .success(let list):
            updated.models = list
            updated.error = nil
            updated.lastUpdated = Date()
        case .failure(let message):
            // 保留上一次成功的额度，仅标记错误，避免单账户波动清空已有数据
            updated.error = message
        }
        states[id] = updated
    }

    // MARK: - mmx 查询与解析

    private enum FetchResult {
        case success([ModelRemain])
        case failure(String)
    }

    private struct MMXErrorEnvelope: Decodable {
        struct Body: Decodable {
            var code: Int?
            var message: String?
        }
        var error: Body?
    }

    private enum MMXCommandError: LocalizedError {
        case launch(String)
        case failed(exitCode: Int32, output: String)

        var errorDescription: String? {
            switch self {
            case .launch(let message):
                return "无法启动 mmx：\(message)"
            case .failed(let exitCode, let output):
                return "mmx 退出码 \(exitCode)\(output.isEmpty ? "" : "：" + output.prefix(200))"
            }
        }
    }

    private nonisolated static func fetch(
        mmxPath: String,
        configDirectoryPath: String?
    ) async -> FetchResult {
        var extraEnvironment: [String: String] = [:]
        if let configDirectoryPath {
            extraEnvironment["MMX_CONFIG_DIR"] = configDirectoryPath
        }

        do {
            let out = try await runProcess(
                path: mmxPath,
                args: ["quota", "--output", "json", "--non-interactive"],
                extraEnvironment: extraEnvironment
            )
            guard let data = out.data(using: .utf8) else {
                return .failure("mmx 输出无法解析")
            }

            // 按量付费返回余额结构，不能误报成未登录或空套餐
            if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                if object["authenticated"] as? Bool == false {
                    return .failure("该账户尚未登录，请在设置中点击“终端登录”，登录完成后重试。")
                }
                if object["available_amount"] != nil || object["cash_balance"] != nil {
                    return .failure("该账户返回的是按量付费余额，不是 Token Plan 额度；本测试版仅展示 Token Plan。")
                }
            }

            let resp = try JSONDecoder().decode(QuotaResponse.self, from: data)
            if let code = resp.baseResp?.statusCode, code != 0 {
                let msg = resp.baseResp?.statusMsg ?? "未知错误，可能需要重新登录"
                return .failure("mmx 返回错误(\(code))：\(msg)")
            }
            let list = resp.modelRemains ?? []
            if list.isEmpty {
                return .failure("mmx 未返回任何 Token Plan 额度数据，可能尚未登录或该账户不是 Token Plan。")
            }
            return .success(list)
        } catch let error as MMXCommandError {
            if case .failed(_, let output) = error {
                let parsed = parseMMXError(output)
                if parsed.code == 3 || parsed.message.localizedCaseInsensitiveContains("No credentials") {
                    return .failure("该账户尚未登录，请在设置中点击“终端登录”，登录完成后重试。")
                }
                if !parsed.message.isEmpty {
                    return .failure("查询失败：\(parsed.message)")
                }
            }
            return .failure(error.localizedDescription)
        } catch {
            return .failure("刷新失败：\(error.localizedDescription)")
        }
    }

    private nonisolated static func parseMMXError(_ raw: String) -> (code: Int?, message: String) {
        if let data = raw.data(using: .utf8),
           let envelope = try? JSONDecoder().decode(MMXErrorEnvelope.self, from: data),
           let body = envelope.error {
            return (body.code, body.message ?? "")
        }
        let compact = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return (nil, String(compact.prefix(200)))
    }

    /// 运行外部进程。mmx 是 node 脚本（#!/usr/bin/env node），
    /// GUI 应用环境下 PATH 极简，必须把 mmx 所在目录（内含 node）注入 PATH。
    /// 隔离账户额外注入 MMX_CONFIG_DIR；默认账户完全不设置该变量。
    private nonisolated static func runProcess(
        path: String,
        args: [String],
        extraEnvironment: [String: String] = [:]
    ) async throws -> String {
        try await Task.detached(priority: .utility) {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: path)
            proc.arguments = args

            let outPipe = Pipe()
            let errPipe = Pipe()
            proc.standardOutput = outPipe
            proc.standardError = errPipe

            let binDir = (path as NSString).deletingLastPathComponent
            var extra: [String] = []
            if let home = ProcessInfo.processInfo.environment["HOME"] {
                extra += ["\(home)/.local/bin", "\(home)/bin"]
            }
            let searchPath = ([binDir, "/opt/homebrew/bin", "/usr/local/bin"] + extra
                + ["/usr/bin", "/bin", "/usr/sbin", "/sbin"])
                .joined(separator: ":")
            var environment = [
                "PATH": searchPath,
                "HOME": ProcessInfo.processInfo.environment["HOME"] ?? ""
            ]
            for (key, value) in extraEnvironment {
                environment[key] = value
            }
            proc.environment = environment

            do {
                try proc.run()
            } catch {
                throw MMXCommandError.launch(error.localizedDescription)
            }
            let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()

            let stdout = String(data: outData, encoding: .utf8) ?? ""
            let stderr = String(data: errData, encoding: .utf8) ?? ""

            guard proc.terminationStatus == 0 else {
                throw MMXCommandError.failed(
                    exitCode: proc.terminationStatus,
                    output: stderr.isEmpty ? stdout : stderr
                )
            }
            return stdout
        }.value
    }
}
