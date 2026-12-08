import Foundation

/// 在系统中定位 mmx 可执行文件
enum MMXLocator {
    /// 探测顺序：
    /// 1. 用户在设置中手动指定的路径
    /// 2. 常见安装位置（brew / 用户 bin）
    /// 3. 常见 Node 版本管理器（nvm / asdf 等）的全局 bin
    /// 4. 应用自带的 Node 运行时目录（形如 `~/.<app>/binaries/node/versions/<版本>/bin`）
    /// 5. PATH 环境变量
    static func locate(override: String?) -> String? {
        let fm = FileManager.default

        if let o = override?.trimmingCharacters(in: .whitespacesAndNewlines), !o.isEmpty {
            if fm.isExecutableFile(atPath: o) { return o }
        }

        let common: [String] = [
            "/opt/homebrew/bin/mmx",
            "/usr/local/bin/mmx",
            NSString(string: "~/.local/bin/mmx").expandingTildeInPath,
            NSString(string: "~/bin/mmx").expandingTildeInPath,
            NSString(string: "~/.volta/bin/mmx").expandingTildeInPath,
            NSString(string: "~/.npm-global/bin/mmx").expandingTildeInPath,
        ]
        for c in common where fm.isExecutableFile(atPath: c) {
            return c
        }

        // 版本化目录：<root>/<版本>/bin/mmx，取版本号最大的
        let versionRoots: [String] = [
            "~/.nvm/versions/node",
            "~/.asdf/installs/nodejs",
            "~/.fnm/node-versions",
        ].map { NSString(string: $0).expandingTildeInPath }
        for root in versionRoots {
            if let hit = newestBinary(in: root, fm: fm) { return hit }
        }

        // 应用自带的 Node 运行时：扫描 ~/.<app>/binaries/node/versions
        let home = NSString(string: "~").expandingTildeInPath
        if let dotDirs = try? fm.contentsOfDirectory(atPath: home) {
            for dir in dotDirs.sorted() where dir.hasPrefix(".") {
                let root = "\(home)/\(dir)/binaries/node/versions"
                if let hit = newestBinary(in: root, fm: fm) { return hit }
            }
        }

        if let pathEnv = ProcessInfo.processInfo.environment["PATH"] {
            for dir in pathEnv.split(separator: ":") {
                let p = "\(dir)/mmx"
                if fm.isExecutableFile(atPath: p) { return p }
            }
        }
        return nil
    }

    /// 在 `<root>/<版本>/bin/mmx` 里找可执行文件，版本号大的优先
    private static func newestBinary(in root: String, fm: FileManager) -> String? {
        guard let entries = try? fm.contentsOfDirectory(atPath: root) else { return nil }
        let sorted = entries
            .filter { $0 != "current" && !$0.hasPrefix(".") }
            .sorted { $0.compare($1, options: .numeric) == .orderedAscending }
            .reversed()
        for entry in sorted {
            // fnm 的目录结构多一层 installation
            for candidate in ["\(root)/\(entry)/bin/mmx", "\(root)/\(entry)/installation/bin/mmx"] {
                if fm.isExecutableFile(atPath: candidate) { return candidate }
            }
        }
        return nil
    }
}
