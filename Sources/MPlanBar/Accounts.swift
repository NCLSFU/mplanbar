import AppKit
import Foundation

/// 一个可独立登录的 mmx 账户。
///
/// - `default` 账户不设置 `MMX_CONFIG_DIR`，完全沿用本机原有的 `~/.mmx` 登录。
/// - 其余账户各自使用 `~/.mplanbar/mmx-configs/<id>/config.json`，互不覆盖。
struct AccountProfile: Codable, Identifiable, Equatable, Hashable {
    static let defaultID = "default"

    let id: String
    var name: String
    /// 是否使用独立 `MMX_CONFIG_DIR`。默认账户永远为 false。
    var isolatedConfig: Bool

    static let defaultAccount = AccountProfile(
        id: defaultID,
        name: "默认账户",
        isolatedConfig: false
    )

    var isDefault: Bool { id == Self.defaultID }
}

/// 账户独立配置目录与登录命令的生成、检查。
enum AccountConfigStore {
    static let rootURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".mplanbar", isDirectory: true)
        .appendingPathComponent("mmx-configs", isDirectory: true)

    static let defaultConfigURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".mmx", isDirectory: true)
        .appendingPathComponent("config.json")

    /// 默认账户返回 nil（沿用 ~/.mmx）；隔离账户返回自己的目录。
    static func directoryURL(for account: AccountProfile) -> URL? {
        guard account.isolatedConfig, !account.isDefault else { return nil }
        return rootURL.appendingPathComponent(account.id, isDirectory: true)
    }

    static func configFileURL(for account: AccountProfile) -> URL {
        directoryURL(for: account)?.appendingPathComponent("config.json") ?? defaultConfigURL
    }

    /// 创建隔离目录并收紧权限。默认账户不创建任何目录。
    @discardableResult
    static func ensureDirectory(for account: AccountProfile) throws -> URL? {
        guard let url = directoryURL(for: account) else { return nil }
        let fm = FileManager.default
        try fm.createDirectory(
            at: url,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: rootURL.deletingLastPathComponent().path)
        try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: rootURL.path)
        try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        return url
    }

    /// 只检查标准配置文件是否存在，不读取、不解析其中的凭证。
    static func hasLoginConfig(for account: AccountProfile) -> Bool {
        FileManager.default.fileExists(atPath: configFileURL(for: account).path)
    }

    /// 把账户自己的配置目录移到废纸篓；返回废纸篓中的新位置。
    @discardableResult
    static func trashDirectory(for account: AccountProfile) throws -> URL? {
        guard let url = directoryURL(for: account),
              FileManager.default.fileExists(atPath: url.path) else { return nil }
        var resulting: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &resulting)
        return resulting as URL?
    }

    /// 传给终端执行的登录命令。显式带 MMX_CONFIG_DIR，避免登录到默认账户。
    static func loginCommand(for account: AccountProfile, mmxPath: String?) -> String {
        let executable: String
        if let path = mmxPath, !path.isEmpty {
            executable = shellQuote(path)
        } else {
            executable = "mmx"
        }
        let login = "\(executable) auth login"
        if let dir = directoryURL(for: account) {
            return "MMX_CONFIG_DIR=\(shellQuote(dir.path)) \(login)"
        }
        return login
    }

    static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    /// 供界面展示的短路径。
    static func displayDirectory(for account: AccountProfile) -> String {
        let path = configFileURL(for: account).deletingLastPathComponent().path
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path == home { return "~" }
        if path.hasPrefix(home + "/") {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}

/// 把登录命令送进系统终端。命令本身由应用根据账户路径生成，不包含 API Key。
@MainActor
enum TerminalLauncher {
    static func runInTerminal(command: String) {
        let escaped = command
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let script = """
        tell application "Terminal"
            activate
            do script "\(escaped)"
        end tell
        """
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]
        do {
            try process.run()
        } catch {
            NSLog("MPlanBar: 无法打开终端: \(error.localizedDescription)")
        }
    }
}
