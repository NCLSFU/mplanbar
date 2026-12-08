import Foundation
import Combine

/// 负责调用 mmx quota 并定时刷新
@MainActor
final class QuotaService: ObservableObject {
    @Published var models: [ModelRemain] = []
    @Published var lastUpdated: Date?
    @Published var error: String?
    @Published var currentMMXPath: String?
    @Published var isRefreshing = false

    private var timer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private let settings = AppSettings.shared

    init() {
        // 监听刷新间隔变化，自动重启定时器
        settings.$refreshSeconds
            .removeDuplicates()
            .sink { [weak self] seconds in
                self?.startTimer(intervalSeconds: seconds)
            }
            .store(in: &cancellables)

        startTimer(intervalSeconds: settings.refreshSeconds)
        Task { await refresh() }
    }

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

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        let mmxPath = MMXLocator.locate(override: settings.mmxPathOverride)
        currentMMXPath = mmxPath
        guard let mmxPath else {
            error = "未找到 mmx 可执行文件，请在设置中手动指定路径"
            return
        }

        do {
            let out = try await Self.runProcess(path: mmxPath, args: ["quota"])
            guard let data = out.data(using: .utf8) else {
                error = "mmx 输出无法解析"
                return
            }
            let resp = try JSONDecoder().decode(QuotaResponse.self, from: data)
            if let code = resp.baseResp?.statusCode, code != 0 {
                error = "mmx 返回错误(\(code))：\(resp.baseResp?.statusMsg ?? "未知错误，可能需要重新登录")"
                return
            }
            let list = resp.modelRemains ?? []
            if list.isEmpty {
                error = "mmx 未返回任何套餐数据，可能未登录（终端执行 mmx auth login）"
            } else {
                models = list
                error = nil
                lastUpdated = Date()
            }
        } catch {
            self.error = "刷新失败：\(error.localizedDescription)"
        }
    }

    /// 运行外部进程。mmx 是 node 脚本（#!/usr/bin/env node），
    /// GUI 应用环境下 PATH 极简，必须把 mmx 所在目录（内含 node）注入 PATH。
    private nonisolated static func runProcess(path: String, args: [String]) async throws -> String {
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
            proc.environment = ["PATH": searchPath, "HOME": ProcessInfo.processInfo.environment["HOME"] ?? ""]

            try proc.run()
            let data = outPipe.fileHandleForReading.readDataToEndOfFile()
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()

            guard proc.terminationStatus == 0 else {
                let msg = String(data: errData, encoding: .utf8) ?? ""
                throw NSError(
                    domain: "mmx",
                    code: Int(proc.terminationStatus),
                    userInfo: [NSLocalizedDescriptionKey: "退出码 \(proc.terminationStatus)\(msg.isEmpty ? "" : "：" + msg.prefix(200))"]
                )
            }
            return String(data: data, encoding: .utf8) ?? ""
        }.value
    }
}
