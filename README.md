# MPlanBar

macOS 菜单栏应用：调用 [MiniMax CLI（mmx）](https://github.com/MiniMax-AI/cli) 的 `mmx quota`，在菜单栏实时显示 M Plan 套餐余量。

## 功能

- **菜单栏样式**（6 种，设置里带实时预览）
  - 进度条 / 进度条 + 数字：胶囊进度条，参考系统电量指示的视觉语言
  - 环形进度 / 环形 + 数字
  - 环形内数值：外圈环形进度，环内嵌小号百分比数字（多项时并排）
  - 文字模板：自定义任意文本 + 变量
- **每环独立配置**：菜单栏可并排显示 1–4 个环 / 图标；每个环分别选择所属账户和具体余量项（所有额度 · 最低、5 小时窗口 · 最低、本周额度 · 最低，或某个模型的窗口 / 本周额度）
- **鼠标悬停详情**：鼠标移到菜单栏图标上，逐环显示所属账户、模型与周期（5 小时窗口 / 本周额度）和余量；某账户出错时单独提示
- **弹出面板**：各模型 5 小时窗口 / 本周额度进度条、已用 / 总量、重置时间、Boost 倍率、立即刷新
- **低额度预警**：余量低于阈值（默认 20%，可调）时进度条 / 圆环变红，文字模式前缀 ⚠️
- **多账户（方式一：每账户独立 `MMX_CONFIG_DIR`）**：每个账户使用独立的 `MMX_CONFIG_DIR`，设置页添加/重命名/删除账户并复制或执行终端登录命令；面板顶部切换当前账户，各账户额度、错误与更新时间完全隔离
- **设置**：多账户管理、刷新间隔、菜单栏样式、每环配置（环数量与各环账户 / 余量）、文字模板、预警阈值、mmx 路径覆盖、开机自启、一键恢复默认
- **模板变量**（中文）：`{通用·窗口}` `{通用·本周}` `{视频·窗口}` `{视频·本周}` `{图片·窗口}` `{语音·本周}` `{最低}`，例如 `通用{通用·窗口}% 视频{视频·窗口}%`
- 自动探测 mmx 位置：常见安装位置（`/opt/homebrew/bin` → `/usr/local/bin` → `~/.local/bin` → `~/bin`）→ Node 版本管理器（nvm / asdf / fnm / volta）→ 应用自带 Node 运行时 → `PATH`

## 安装

```bash
# Homebrew
brew install --cask NCLSFU/tap/mplanbar

# 或脚本安装（不依赖 Homebrew）
curl -fsSL https://raw.githubusercontent.com/NCLSFU/homebrew-tap/main/install.sh | bash
```

Homebrew 7 若提示 untrusted tap，先执行 `brew trust --cask nclsfu/tap/mplanbar`。

升级到最新版：

```bash
brew update && brew upgrade --cask NCLSFU/tap/mplanbar
```

## 前置条件

- macOS 14+（Apple Silicon）
- 已安装并登录 mmx：终端执行 `mmx auth login`

## 多账户

1. 打开“设置 → 套餐账户”，点“添加账户”。
2. 点“在终端中登录”（或复制登录命令到终端执行）。OAuth 或 API Key 登录都在 mmx 自己的交互流程里完成，应用不读取、不保存 Key。
3. 登录完成后点“测试连接”。点开菜单栏面板顶部的账户选择器即可切换；菜单栏图标、文字模板和面板都展示当前选中账户。
4. 删除自定义账户时会先确认，并把该账户的独立配置目录移到废纸篓。

配置目录：

- 默认账户：沿用原有 `~/.mmx` 登录，不设置 `MMX_CONFIG_DIR`。
- 自定义账户：`~/.mplanbar/mmx-configs/<账户 UUID>/config.json`，目录权限 0700，由 mmx 自己写入登录凭证。
- 面板本次仅展示当前选中的账户，不跨账户合并百分比；按量付费 Key 的余额结构会被识别并提示“不是 Token Plan”。

## 从源码构建

```bash
./Scripts/build_app.sh   # 产出 dist/MPlanBar.app 与 dist/MPlanBar-2.0.0.zip
```

要求：Xcode Command Line Tools（`swiftc`），不需要完整 Xcode。

安装：把 `dist/MPlanBar.app` 拖到 `/Applications`。因为是 ad-hoc 签名，首次打开若被 Gatekeeper 拦下，执行：

```bash
xattr -dr com.apple.quarantine /Applications/MPlanBar.app
```

## 目录结构

```
mplanbar/
├── Package.swift            # Swift Package（可执行目标 MPlanBar）
├── Sources/MPlanBar/
│   ├── MPlanBarApp.swift    # App 入口 + MenuBarExtra + 菜单栏标签
│   ├── PanelView.swift      # 弹出面板（总览卡、模型卡片、进度条）
│   ├── SettingsView.swift   # 设置窗口
│   ├── QuotaService.swift   # 按账户调用 mmx quota、定时刷新、JSON 解析
│   ├── Accounts.swift       # 账户模型、独立配置目录、登录命令、终端启动
│   ├── AccountSettingsView.swift # 设置页的多账户管理区
│   ├── AppSettings.swift    # 设置持久化（UserDefaults / SMAppService）
│   ├── AppDefaults.swift    # 出厂默认配置（改默认值只动这里）
│   ├── MMXLocator.swift     # mmx 可执行文件探测
│   ├── MetricResolver.swift # 「展示内容」选项解析
│   ├── MenuBarIcon.swift    # 菜单栏进度条 / 圆环图标绘制
│   ├── LabelFormatter.swift # 文字模板渲染与变量
│   ├── Theme.swift          # 统一配色与组件样式
│   └── Models.swift         # quota JSON 数据模型
├── Resources/AppIcon.icns   # 应用图标（由 make_icon.swift 生成）
└── Scripts/
    ├── build_app.sh         # 构建 .app + zip
    └── make_icon.swift      # 矢量绘制应用图标，输出 .iconset
```

## 说明

- 应用不收集、不上传任何数据；界面设置与账户元数据存在本机 `UserDefaults`（域 `com.mplanbar.app`），登录凭证只由 mmx 保存在各自配置目录。
- 额度数据完全来自本机 `mmx quota` 的输出。
