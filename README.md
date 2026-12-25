# ToDesk 远程控制 · DSH ToDesk

<p align="center">
  <img src="https://cdn.jsdelivr.net/gh/qiqi0126/dsh-todesk@main/assets/icon.png" alt="DSH ToDesk icon" width="180" height="180">
</p>

<p align="center">
  <strong>让 DeepSeek Harness 通过 ToDesk 操控远控会话 —— 看远端画面、点击拖拽、输入中文、发送快捷键、同步剪贴板。</strong><br>
  <strong>Let DeepSeek Harness drive a ToDesk remote-control session — see the remote screen, click and drag, type Chinese, send shortcuts and sync the clipboard.</strong>
</p>

<p align="center">
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-2563EB.svg"></a>
  <a href="CHANGELOG.md"><img alt="DSH Plugin v1.0.0" src="https://img.shields.io/badge/dsh%20plugin-v1.0.0-7C3AED.svg"></a>
  <a href="docs/ARCHITECTURE.md"><img alt="Platform" src="https://img.shields.io/badge/platform-Windows%2010%2F11-0078D6.svg"></a>
  <a href="docs/ARCHITECTURE.md"><img alt="Runtime" src="https://img.shields.io/badge/runtime-Node.js%2022%2B-5391FE.svg"></a>
  <a href="docs/ARCHITECTURE.md"><img alt="Backend" src="https://img.shields.io/badge/backend-PowerShell%205.1%20%2B%20Win32-512BD4.svg"></a>
  <a href="#文档索引"><img alt="Docs" src="https://img.shields.io/badge/docs-bilingual%20%E4%B8%AD%2FEN-10B981.svg"></a>
</p>

<p align="center">
  <a href="#简体中文">简体中文</a> · <a href="#english">English</a> · <a href="docs/DETAIL.md">中文详解 DETAIL.md</a> · <a href="docs/FAQ.md">常见问题 FAQ</a>
</p>

---

## 简体中文

### 项目简介

**ToDesk 远程控制（dsh-todesk）** 让 DeepSeek Harness（DSH）直接操作 ToDesk 正在远控的那台电脑：截取远控窗口画面、点击、右键、拖拽、滚轮、输入文字、发送快捷键、同步剪贴板，以及查询状态、窗口、设备和发起 / 结束会话。

- **13 个 `todesk_*` 工具**：状态、设备、窗口、截图、点击、移动、拖拽、滚轮、文本、快捷键、剪贴板、连接与断开。
- **以截图为准的坐标体系**：`todesk_screenshot` 返回 PNG 路径与画面矩形 `frame`；所有点击 / 拖拽 / 移动 / 滚轮坐标都相对截图左上角 `(0,0)`，插件自动换算为屏幕坐标，并在每次输入前把会话窗口切到前台。
- **不接入私有 IPC**：ToDesk 界面为 Sciter 自绘，没有可枚举控件；插件用普通 Win32 窗口截图与前台输入驱动已打开的远控会话窗口，不依赖 `todesk-mcp.exe` 的私有通道。
- **中文输入更稳**：逐字符注入可能被远端输入法缓冲，长文本与成句中文建议用 `todesk_clipboard` 写入后 `todesk_key` 发 `ctrl+v`。
- **纯本地运行**：不读取或保存 ToDesk 密码，不向第三方上传任何画面、剪贴板或设备信息。

> 版本：**1.0.0** · 许可证：**MIT** · 平台：**Windows 10 / 11** · 运行时：Node.js `^22.19.0 || >=24`（建议）· 辅助后端：Windows PowerShell 5.1 + Win32 P/Invoke · 实测环境：ToDesk 5.2.2 + Windows 11

### 核心特性

| 工具 | 作用 | 关键参数 / 说明 |
| --- | --- | --- |
| **`todesk_status`** | 进程、本机设备码、可见窗口、会话窗口与历史设备 | 返回 `running`、`processes`、`localDeviceId`、`sessionWindow`、`windows`、`devices` |
| **`todesk_devices`** | 已保存的远端设备与连接状态 | 读取 `%LOCALAPPDATA%\\ToDesk\\devlist_*.json` |
| **`todesk_windows`** | 所有 ToDesk 顶层窗口及屏幕矩形 | 类名 `H-SMILE-FRAME`，按面积从大到小 |
| **`todesk_screenshot`** | 截取远端画面，返回 PNG 路径与画面矩形 | `hwnd`、`cropTop`、`cropLeft`、`cropRight`、`cropBottom` |
| **`todesk_click`** | 按截图坐标点击 | `x` `y`、`button`（left / right / middle）、`clicks`、`crop` |
| **`todesk_move`** | 移动远端指针（悬停出菜单） | `x` `y`、`crop` |
| **`todesk_drag`** | 按住拖动（选文字、拖文件、移动窗口） | `x` `y` `x2` `y2`、`durationMs`、`crop` |
| **`todesk_scroll`** | 在指定位置滚动 | `x` `y`、`delta`、`crop` |
| **`todesk_type`** | 逐字符输入文本 | `text`；支持中文，但长文本建议走剪贴板 |
| **`todesk_key`** | 按键与组合键 | `keys`，如 `enter`、`esc`、`ctrl+c`、`alt+tab`、`win` |
| **`todesk_clipboard`** | 读写本机剪贴板（ToDesk 会同步到远端） | `get` / `set` |
| **`todesk_connect`** | 用 `todesk://` 协议发起连接 | `deviceId`、可选 `password`、可选自定义 `uriTemplate` |
| **`todesk_disconnect`** | 关闭会话窗口，结束远控 | `hwnd`（可省略，默认最大可见会话窗口） |

| 机制 | 说明 |
| --- | --- |
| **窗口发现** | `tasklist` 检查 `ToDesk.exe` + Win32 `EnumWindows` 按类名 `H-SMILE-FRAME` 找会话窗口；显式 `hwnd` 优先，否则选面积最大的可见窗口。 |
| **坐标换算** | `client.left + crop.left + x`、`client.top + crop.top + y` 映射到屏幕；每次输入前把会话窗口切到前台。 |
| **截图裁剪** | 截图与后续操作传同一个 `cropTop`（如 30）即可对齐画面；`DSH_TODESK_SHOTS` 可覆盖截图输出目录。 |
| **设备与状态** | 从 `C:\\Program Files\\ToDesk\\config.ini` 读取 `clientId`；从 `%LOCALAPPDATA%\\ToDesk\\devlist_*.json` 读取已保存设备。 |
| **可覆盖运行时** | 配置项 `powershell` 或环境变量 `DSH_TODESK_PWSH` 覆盖 `powershell.exe`；`config.connectUri` 覆盖默认 `todesk://` 模板。 |

### 实测验证摘要

2026-12-25 发布前执行的检查：

- **JavaScript 语法**：`index.js` 与 `lib/todesk.js` 通过 `node --check`。
- **PowerShell 语法**：`lib/win32-helper.ps1` 通过 PowerShell AST 解析，**0 错误**。
- **原始开发记录（ToDesk 5.2.2 + Windows 11 实况远控）**：截图与画面矩形回传正常；左键点击可关闭远端菜单、右键可弹出远端桌面右键菜单；`win`、`esc` 等按键送达远端并生效；文本输入可进入远端输入框。
- **本次发布**：未重新执行真实远控会话（需要已登录并打开的 ToDesk 远控窗口），仅做静态语法与解析检查。

完整记录见 [docs/TESTING.md](docs/TESTING.md)。

### 系统要求 / Requirements

- **操作系统**：Windows 10 / Windows 11（ToDesk 客户端运行在本机）
- **ToDesk 客户端**：已安装并登录，且**远控会话窗口处于打开状态**（不要最小化到托盘）
- **受控端**：未开启「隐私屏」（否则截到黑屏是预期行为）
- **运行时**：DeepSeek Harness（Node.js `^22.19.0 || >=24` 建议）；Windows PowerShell 5.1（系统自带）
- **前台焦点**：插件每次输入前会把会话窗口切到前台，运行期间不要同时手动操作本机
- **网络**：由 ToDesk 客户端自行负责，插件不直接联网

> 仅支持 Windows；macOS / Linux 不在支持范围。没有打开远控会话窗口时，截图与输入工具会返回明确的「未找到 ToDesk 会话窗口」错误。

### 安装与启用

#### 方式 A：从源码加入 DSH profile

```powershell
dsh plugin --profile desktop add "<插件绝对路径>\dsh-todesk"
```

然后**重启 DeepSeek Harness**，新会话中即可看到 13 个 `todesk_*` 工具。

#### 方式 B：从 Release 下载完整包

从 [Releases](https://github.com/qiqi0126/dsh-todesk/releases/latest) 下载 `dsh-todesk-v1.0.0.zip` 与 `SHA256SUMS-dsh-todesk.txt`，解压到任意目录后执行 `dsh plugin --profile desktop add "<解压目录>"`。

#### 方式 C：可选配置

`cordis.patch.yml` 默认 `config: {}`；可在 profile 配置中按需覆盖：

| 配置键 | 默认 | 说明 |
| --- | --- | --- |
| `powershell` | `powershell.exe` | 指定辅助脚本使用的 PowerShell 可执行文件（也可用环境变量 `DSH_TODESK_PWSH`） |
| `connectUri` | `todesk://connect?device_id={id}&password={password}` | `todesk_connect` 使用的 URI 模板；`{id}` 与 `{password}` 会被 URL 编码替换 |

环境变量：`DSH_TODESK_SHOTS` 指定截图输出目录（默认 `~/.dsh/todesk-shots`）。

### 快速开始

#### 典型流程

1. `todesk_status` —— 确认 `running: true` 且 `sessionWindow` 非空。
2. `todesk_screenshot` —— 拿到 PNG 路径与 `frame`，用 `read_image` 打开查看远端桌面。
3. 看图定位：`todesk_click` 点开目标，`todesk_type` 或 `todesk_clipboard` + `todesk_key("ctrl+v")` 输入，`todesk_key` 发快捷键。
4. 每步之后重新 `todesk_screenshot` 确认结果。

#### 调用示例（坐标相对截图左上角）

```text
todesk_screenshot { "cropTop": 30 }                  → { path, frame, width, height }
todesk_click      { "x": 420, "y": 260, "crop": { "top": 30 } }
todesk_type       { "text": "hello" }
todesk_key        { "keys": "ctrl+v" }
```

若截图顶部混入了 ToDesk 浮动工具条，给截图和后续点击传同一个 `cropTop`（如 30），两边就对齐。

#### 长文本与中文

长文本与成句中文优先走剪贴板：先 `todesk_clipboard` 写入，再 `todesk_key` 发 `ctrl+v`。注意 `todesk_clipboard` 读写的是本机剪贴板，ToDesk 会将其同步到远端；敏感内容请勿在远控期间留在剪贴板。

### 命令速览

本插件没有独立 CLI；以下为 13 个模型工具与开发检查命令：

| 分类 | 工具 / 命令 | 作用 |
| --- | --- | --- |
| 状态 | `todesk_status` / `todesk_devices` / `todesk_windows` | 进程、设备码、会话窗口、历史设备、全部 ToDesk 窗口 |
| 观察 | `todesk_screenshot` | 截取远控画面为 PNG，返回画面矩形 |
| 鼠标 | `todesk_click` / `todesk_move` / `todesk_drag` / `todesk_scroll` | 按截图坐标左 / 右 / 中键点击、移动、拖拽、滚轮 |
| 键盘 | `todesk_type` / `todesk_key` | 逐字符输入文本 / 单键与组合键 |
| 剪贴板 | `todesk_clipboard` | 读取或写入本机剪贴板 |
| 会话 | `todesk_connect` / `todesk_disconnect` | 通过 `todesk://` 发起连接 / 关闭会话窗口 |
| 检查 | `node --check index.js`、`node --check lib/todesk.js` | JavaScript 语法检查 |

### 架构总览

```text
DSH 工具调用（todesk_*）
      │
      ▼
index.js ── 工具定义（13 个）与参数校验
      │
      ▼
lib/todesk.js
  ├─ 窗口发现：tasklist + Win32 EnumWindows（类名 H-SMILE-FRAME）
  ├─ 会话选择：显式 hwnd > 最大可见会话窗口
  ├─ 截图：win32-helper.ps1 capture → PNG 路径 + 画面矩形 frame
  ├─ 坐标换算：画面坐标 (x, y) + frame 偏移 + crop → 屏幕坐标
  ├─ 输入：click / move / drag / scroll / type / key（先切前台）
  ├─ 剪贴板：读写本机剪贴板（ToDesk 同步到远端）
  └─ 设备：读取 ToDesk config.ini 的 clientId 与 devlist_*.json 的已保存设备
      │
      ▼
lib/win32-helper.ps1（Windows PowerShell 5.1 + Win32 P/Invoke）
```

- **`index.js`**：注册 13 个工具；尽量从宿主 `@deepseek-ai/dsh-tools` 加载 `defineTool`，失败时回退到 DSH 安装目录内的同一份模块，找不到则退化为恒等函数。
- **`lib/todesk.js`**：窗口发现、截图、坐标映射、输入注入、剪贴板与设备读取；`runHelper()` 以子进程调用 `win32-helper.ps1` 并解析最后一行 JSON。
- **`lib/win32-helper.ps1`**：Win32 操作辅助（查找窗口、窗口信息、截图、点击、移动、拖拽、滚轮、文本、按键、剪贴板、关闭窗口）。
- 详细设计与边界见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)，原始中文详解见 [docs/DETAIL.md](docs/DETAIL.md)。

### 安全与可靠性

- **只通过本机 ToDesk 客户端**：不读取或保存 ToDesk 密码，不接入 ToDesk 私有 IPC，不依赖 `todesk-mcp.exe`；所有操作走已登录的远控会话窗口。
- **不落盘凭据**：`todesk_connect` 的密码只作为 `todesk://` URI 的临时参数传入，由 ToDesk 处理，不写入磁盘或日志。
- **剪贴板边界**：`todesk_clipboard` 会读写本机剪贴板，内容会被 ToDesk 同步到远端；使用后建议清空敏感文本。
- **明确失败而不是猜测**：未找到会话窗口、截图失败、helper 超时都会返回错误；`todesk_windows` 可辅助选择明确 `hwnd`。
- **本地操作**：截图只保存在本机 `~/.dsh/todesk-shots`（或 `DSH_TODESK_SHOTS`），插件不发起遥测或上传。
- **已知边界**：`todesk_connect` 的 URI 参数格式随 ToDesk 版本变化，未做端到端验证；无反应时手动连接或走界面操作。

### 目录结构

```text
dsh-todesk/
├── index.js                   # DSH 插件入口：13 个工具定义与参数 schema
├── lib/
│   ├── todesk.js              # 窗口发现、截图、坐标映射、输入、剪贴板与设备读取
│   └── win32-helper.ps1       # Windows PowerShell 5.1 + Win32 辅助脚本
├── locale/                    # en.json / zh.json 插件菜单文案
├── docs/
│   ├── DETAIL.md              # 原始中文详解（也作为插件详情页正文）
│   ├── ARCHITECTURE.md        # 架构与设计（中英双语）
│   ├── TESTING.md             # 测试与验证记录（中英双语）
│   └── FAQ.md                 # 常见问题（中英双语）
├── assets/icon.png            # 512×512 项目图标
├── icon.svg                   # DSH 插件图标
├── cordis.patch.yml           # bundle 注册配置（空配置）
├── package.json               # 元数据、导出与 DSH bundle 声明
├── README.md                  # 本文件（中英双语）
├── CHANGELOG.md / CONTRIBUTING.md / SECURITY.md / AGENTS.md
├── LICENSE                    # MIT License
└── .github/                   # CI 工作流、Issue 与 PR 模板
```

### 文档索引

| 文档 | 内容 | 语言 |
| --- | --- | --- |
| [docs/DETAIL.md](docs/DETAIL.md) | 中文详解：能力、坐标约定、限制（同时作为插件详情页正文） | 简体中文 |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | 工具层、`todesk.js`、Win32 辅助与坐标映射 | 中英双语 |
| [docs/TESTING.md](docs/TESTING.md) | 静态检查、原开发记录与真机测试边界 | 中英双语 |
| [docs/FAQ.md](docs/FAQ.md) | 找不到窗口、黑屏、坐标偏差、中文输入与连接失败 | 中英双语 |
| [CHANGELOG.md](CHANGELOG.md) | 版本记录与验证结果 | 中英双语 |
| [CONTRIBUTING.md](CONTRIBUTING.md) | 贡献流程与规范 | 中英双语 |
| [SECURITY.md](SECURITY.md) | 安全模型、剪贴板/凭据边界与报告方式 | 中英双语 |
| [AGENTS.md](AGENTS.md) | 面向 AI 编程代理的仓库约定 | 中英双语 |
| [LICENSE](LICENSE) | MIT License | English |

### 开发与测试

```powershell
# JavaScript 语法检查
node --check index.js
node --check lib/todesk.js

# PowerShell 语法解析（0 错误）
$tokens = $null; $errors = $null
[void][System.Management.Automation.Language.Parser]::ParseFile((Resolve-Path 'lib\win32-helper.ps1'), [ref]$tokens, [ref]$errors)
$errors.Count
```

- **CI**：`.github/workflows/ci.yml` 在 `windows-latest` 上执行 `node --check index.js`、`node --check lib/todesk.js`，并解析 `lib/win32-helper.ps1`。
- **调试辅助**：`DSH_TODESK_SHOTS` 指定截图目录；`DSH_TODESK_PWSH` 指定 PowerShell 可执行文件；`todesk_windows` 列出所有会话窗口及其屏幕矩形。
- **修改约定**：改工具参数或返回字段时同步更新 `index.js`、README 与 `docs/`；保持 Windows PowerShell 5.1 兼容；中英文文档保持同步。

### 已知限制与注意事项

- **必须已打开远控会话窗口**：ToDesk 未连接、未登录或会话窗口被最小化到托盘时，无法截图或输入；先手动连接并打开会话窗口。
- **隐私屏黑屏**：受控端开启「隐私屏」时截到黑屏属于预期行为，需要关闭隐私屏。
- **自绘界面只能按坐标操作**：ToDesk 界面为 Sciter 自绘，没有可枚举的 UI 控件；所有定位依赖截图 + 坐标。
- **抢占本机前台焦点**：每次输入前都会把会话窗口切到前台，不适合与本机手动操作并行。
- **中文逐字输入可能被缓冲**：成句中文或长文本请用剪贴板 + `ctrl+v`。
- **`todesk_connect` 未做端到端验证**：`todesk://` 参数格式随 ToDesk 版本变化；无反应时手动连接或走界面操作。
- **设备码与设备列表只读**：本机 `clientId` 与已保存设备来自 ToDesk 本地文件；插件不会修改 ToDesk 配置或设备列表。
- **仅 Windows**：依赖 Win32 窗口类名 `H-SMILE-FRAME` 与 Windows PowerShell 5.1，不适用于 macOS / Linux。

### 贡献与反馈

欢迎提交 Issue 与 Pull Request。提交前请阅读 [CONTRIBUTING.md](CONTRIBUTING.md)、[SECURITY.md](SECURITY.md) 与 [AGENTS.md](AGENTS.md)，保持中英文档同步，并附上 Windows 版本、ToDesk 版本、复现步骤与脱敏后的错误输出。请勿在 Issue 中粘贴远端画面截图、设备码、密码或剪贴板内容。安全问题请通过 GitHub 私密漏洞报告渠道反馈。

### 许可证

本项目采用 [MIT License](LICENSE) 开源。Copyright © 2026 qiqi0126。

### 免责声明

本插件会通过 ToDesk 远控会话向被控电脑发送真实的鼠标、键盘与剪贴板输入，并可能关闭会话窗口，具有真实远程操作能力。使用者应确保自己有权操作目标电脑与 ToDesk 会话，遵守当地法律与目标电脑的授权约定，并对操作结果负责。作者不对因误操作、焦点被抢占、远端隐私屏、网络中断、ToDesk 版本变化、数据丢失或任何其他原因造成的损失承担责任。请先在测试环境验证，并仅在获得明确授权的远控会话中使用。

---

## English

### Overview

**DSH ToDesk (`dsh-todesk`)** lets DeepSeek Harness (DSH) directly operate the remote computer on the other side of a ToDesk session: capture the session picture, click, right-click, drag, scroll, type text, send shortcuts, sync the clipboard, and inspect status, windows, devices and connect/disconnect.

- **Thirteen `todesk_*` tools**: status, devices, windows, screenshot, click, move, drag, scroll, type, key, clipboard, connect and disconnect.
- **Screenshot-origin coordinates**: `todesk_screenshot` returns a PNG path and the picture rectangle `frame`; every click / drag / move / scroll coordinate is relative to the screenshot's top-left `(0,0)`, mapped automatically to screen coordinates, with the session window brought to the foreground before each input.
- **No private IPC**: ToDesk's UI is custom-drawn with Sciter and exposes no enumerable controls; the plugin drives an already-open session window with plain Win32 capture and foreground input, with no dependency on `todesk-mcp.exe`.
- **Sturdier Chinese input**: per-character injection can be buffered by the remote IME — for long or sentence-level text, write with `todesk_clipboard` and send `ctrl+v` via `todesk_key`.
- **Fully local**: never reads or stores ToDesk passwords and uploads no screenshots, clipboard text or device data.

> Version: **1.0.0** · License: **MIT** · Platform: **Windows 10 / 11** · Runtime: Node.js `^22.19.0 || >=24` (recommended) · Helper backend: Windows PowerShell 5.1 + Win32 P/Invoke · Tested on: ToDesk 5.2.2 + Windows 11

### Key Features

| Tool | Purpose | Key parameters / notes |
| --- | --- | --- |
| **`todesk_status`** | Processes, local device id, visible windows, session window and saved devices | Returns `running`, `processes`, `localDeviceId`, `sessionWindow`, `windows`, `devices` |
| **`todesk_devices`** | Saved remote devices and connection state | Reads `%LOCALAPPDATA%\\ToDesk\\devlist_*.json` |
| **`todesk_windows`** | All ToDesk top-level windows and screen rectangles | Window class `H-SMILE-FRAME`, largest first |
| **`todesk_screenshot`** | Capture the remote picture; returns PNG path and picture rectangle | `hwnd`, `cropTop`, `cropLeft`, `cropRight`, `cropBottom` |
| **`todesk_click`** | Click at screenshot coordinates | `x` `y`, `button` (left / right / middle), `clicks`, `crop` |
| **`todesk_move`** | Move the remote pointer (hover menus) | `x` `y`, `crop` |
| **`todesk_drag`** | Press and drag (select text, drag files, move windows) | `x` `y` `x2` `y2`, `durationMs`, `crop` |
| **`todesk_scroll`** | Scroll at a position | `x` `y`, `delta`, `crop` |
| **`todesk_type`** | Type text character by character | `text`; Chinese supported, but prefer clipboard for long text |
| **`todesk_key`** | Keys and combos | `keys`, e.g. `enter`, `esc`, `ctrl+c`, `alt+tab`, `win` |
| **`todesk_clipboard`** | Read/write local clipboard (ToDesk syncs it remotely) | `get` / `set` |
| **`todesk_connect`** | Connect via the `todesk://` protocol | `deviceId`, optional `password`, optional `uriTemplate` |
| **`todesk_disconnect`** | Close the session window and end the session | `hwnd` (optional; defaults to largest visible session window) |

| Mechanism | Details |
| --- | --- |
| **Window discovery** | `tasklist` checks `ToDesk.exe` and Win32 `EnumWindows` finds session windows by class `H-SMILE-FRAME`; an explicit `hwnd` wins, otherwise the largest visible window is used. |
| **Coordinate mapping** | `client.left + crop.left + x`, `client.top + crop.top + y` map to screen coordinates; the session window is brought to the foreground before each input. |
| **Capture cropping** | Pass the same `cropTop` (e.g. 30) to the screenshot and later actions; `DSH_TODESK_SHOTS` overrides the screenshot directory. |
| **Device and state** | Reads `clientId` from `C:\\Program Files\\ToDesk\\config.ini` and saved devices from `%LOCALAPPDATA%\\ToDesk\\devlist_*.json`. |
| **Overridable runtime** | Config `powershell` or env `DSH_TODESK_PWSH` overrides `powershell.exe`; config `connectUri` overrides the default `todesk://` template. |

### Verified Test Summary

Checks run before publication on 2026-12-25:

- **JavaScript syntax**: `index.js` and `lib/todesk.js` pass `node --check`.
- **PowerShell syntax**: `lib/win32-helper.ps1` parses with **0 PowerShell AST errors**.
- **Original development record (ToDesk 5.2.2 + Windows 11 live session)**: screenshot and picture rectangle returned correctly; left-click closed remote menus, right-click opened the remote desktop context menu; `win`, `esc` and other keys arrived remotely; text input entered remote fields.
- **This release**: no live remote session was re-run (it requires a signed-in ToDesk session window); only static syntax/parse checks were performed.

Full record in [docs/TESTING.md](docs/TESTING.md).

### 系统要求 / Requirements

- **OS**: Windows 10 / Windows 11 (ToDesk client runs locally)
- **ToDesk client**: installed and signed in, with the **remote session window open** (not minimized to tray)
- **Remote side**: Privacy Screen turned off (otherwise a black capture is expected)
- **Runtime**: DeepSeek Harness (Node.js `^22.19.0 || >=24` recommended); Windows PowerShell 5.1 (built in)
- **Foreground**: the plugin brings the session window to the front before each input; do not use the local machine manually at the same time
- **Network**: handled by the ToDesk client; the plugin itself makes no direct network calls

> Windows only; macOS / Linux are out of scope. Without an open session window, capture and input tools return an explicit “ToDesk session window not found” error.

### Installation

#### Option A — Add from source to a DSH profile

```powershell
dsh plugin --profile desktop add "<absolute-path>\dsh-todesk"
```

Then **restart DeepSeek Harness**; the 13 `todesk_*` tools appear in the next session.

#### Option B — Download the release package

Download `dsh-todesk-v1.0.0.zip` and `SHA256SUMS-dsh-todesk.txt` from [Releases](https://github.com/qiqi0126/dsh-todesk/releases/latest), extract anywhere and run `dsh plugin --profile desktop add "<extracted-dir>"`.

#### Option C — Optional configuration

`cordis.patch.yml` defaults to `config: {}`; override in profile config as needed:

| Key | Default | Notes |
| --- | --- | --- |
| `powershell` | `powershell.exe` | PowerShell executable for the helper script (env `DSH_TODESK_PWSH` also works) |
| `connectUri` | `todesk://connect?device_id={id}&password={password}` | URI template for `todesk_connect`; `{id}` and `{password}` are URL-encoded |

Environment variable: `DSH_TODESK_SHOTS` sets the screenshot output directory (default `~/.dsh/todesk-shots`).

### Quick Start

#### Typical flow

1. `todesk_status` — confirm `running: true` and a non-null `sessionWindow`.
2. `todesk_screenshot` — get the PNG path and `frame`; open it with `read_image` to inspect the remote desktop.
3. Act on what you see: `todesk_click` to open targets, `todesk_type` or `todesk_clipboard` + `todesk_key("ctrl+v")` to type, `todesk_key` for shortcuts.
4. Re-run `todesk_screenshot` after each step to confirm the result.

#### Call example (coordinates relative to the screenshot's top-left)

```text
todesk_screenshot { "cropTop": 30 }                  → { path, frame, width, height }
todesk_click      { "x": 420, "y": 260, "crop": { "top": 30 } }
todesk_type       { "text": "hello" }
todesk_key        { "keys": "ctrl+v" }
```

If the ToDesk floating toolbar appears at the top of the capture, pass the same `cropTop` (e.g. 30) to the screenshot and later clicks so both stay aligned.

#### Long text and Chinese

For long or sentence-level Chinese text, prefer the clipboard: write with `todesk_clipboard`, then send `ctrl+v` with `todesk_key`. Note that `todesk_clipboard` reads and writes the local clipboard, which ToDesk syncs to the remote side — do not leave secrets there during a session.

### Command Overview

The plugin has no standalone CLI; these are the 13 model tools plus development checks:

| Category | Tool / command | Purpose |
| --- | --- | --- |
| State | `todesk_status` / `todesk_devices` / `todesk_windows` | Processes, device id, session window, saved devices, all ToDesk windows |
| Observe | `todesk_screenshot` | Capture the remote picture as PNG and return its rectangle |
| Mouse | `todesk_click` / `todesk_move` / `todesk_drag` / `todesk_scroll` | Left / right / middle click, move, drag and scroll at screenshot coordinates |
| Keyboard | `todesk_type` / `todesk_key` | Type text character by character / send keys and combos |
| Clipboard | `todesk_clipboard` | Read or write the local clipboard |
| Session | `todesk_connect` / `todesk_disconnect` | Start a connection via `todesk://` / close the session window |
| Check | `node --check index.js`, `node --check lib/todesk.js` | JavaScript syntax checks |

### Architecture Overview

```text
DSH tool calls (todesk_*)
      │
      ▼
index.js ── 13 tool definitions and argument validation
      │
      ▼
lib/todesk.js
  ├─ window discovery: tasklist + Win32 EnumWindows (class H-SMILE-FRAME)
  ├─ session pick: explicit hwnd > largest visible session window
  ├─ capture: win32-helper.ps1 capture → PNG path + picture rectangle frame
  ├─ coordinate mapping: picture (x, y) + frame offset + crop → screen coordinates
  ├─ input: click / move / drag / scroll / type / key (foreground first)
  ├─ clipboard: read/write local clipboard (ToDesk syncs it to the remote side)
  └─ devices: ToDesk config.ini clientId and saved devices from devlist_*.json
      │
      ▼
lib/win32-helper.ps1 (Windows PowerShell 5.1 + Win32 P/Invoke)
```

- **`index.js`**: registers all 13 tools; tries to load `defineTool` from the host `@deepseek-ai/dsh-tools`, falls back to the same module inside the DSH install directory, and finally to an identity function.
- **`lib/todesk.js`**: window discovery, capture, coordinate mapping, input injection, clipboard and device reading; `runHelper()` invokes `win32-helper.ps1` as a child process and parses the last JSON line.
- **`lib/win32-helper.ps1`**: Win32 helper (find window, window info, capture, click, move, drag, scroll, text, key, clipboard, close window).
- See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for design and boundaries, and [docs/DETAIL.md](docs/DETAIL.md) for the original Chinese deep-dive.

### Security & Reliability

- **Through the local ToDesk client only**: never reads or stores ToDesk passwords, does not use private ToDesk IPC and does not depend on `todesk-mcp.exe`; everything goes through the signed-in session window.
- **No credential persistence**: the `todesk_connect` password is passed only as a temporary `todesk://` URI parameter handled by ToDesk — nothing is written to disk or logs.
- **Clipboard boundary**: `todesk_clipboard` reads and writes the local clipboard, which ToDesk syncs to the remote side; clear sensitive text after use.
- **Fails loudly instead of guessing**: missing session windows, capture failures and helper timeouts return errors; `todesk_windows` helps choose an explicit `hwnd`.
- **Local operation**: screenshots stay in local `~/.dsh/todesk-shots` (or `DSH_TODESK_SHOTS`); no telemetry or uploads.
- **Known boundary**: the `todesk://` parameter format used by `todesk_connect` varies between ToDesk versions and is not verified end to end; connect manually or use the UI when it does nothing.

### Repository Layout

```text
dsh-todesk/
├── index.js                   # DSH plugin entry: 13 tool definitions and schemas
├── lib/
│   ├── todesk.js              # window discovery, capture, coordinates, input, clipboard, devices
│   └── win32-helper.ps1       # Windows PowerShell 5.1 + Win32 helper
├── locale/                    # en.json / zh.json menu strings
├── docs/
│   ├── DETAIL.md              # original Chinese deep-dive (also the plugin detail page)
│   ├── ARCHITECTURE.md        # architecture and design (bilingual)
│   ├── TESTING.md             # tests and verification record (bilingual)
│   └── FAQ.md                 # FAQ (bilingual)
├── assets/icon.png            # 512×512 project icon
├── icon.svg                   # DSH plugin icon
├── cordis.patch.yml           # bundle registration (empty config)
├── package.json               # metadata, exports and DSH bundle declaration
├── README.md                  # This file (bilingual)
├── CHANGELOG.md / CONTRIBUTING.md / SECURITY.md / AGENTS.md
├── LICENSE                    # MIT License
└── .github/                   # CI workflow, issue and PR templates
```

### Documentation Index

| Document | Contents | Language |
| --- | --- | --- |
| [docs/DETAIL.md](docs/DETAIL.md) | Chinese deep-dive: capabilities, coordinate convention, limits (also plugin detail page) | 简体中文 |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Tool layer, `todesk.js`, Win32 helper and coordinate mapping | 中文 + English |
| [docs/TESTING.md](docs/TESTING.md) | Static checks, original record and live-test boundary | 中文 + English |
| [docs/FAQ.md](docs/FAQ.md) | Missing window, black screen, offset clicks, Chinese input and failed connect | 中文 + English |
| [CHANGELOG.md](CHANGELOG.md) | Version history and verification results | 中文 + English |
| [CONTRIBUTING.md](CONTRIBUTING.md) | Contribution flow and conventions | 中文 + English |
| [SECURITY.md](SECURITY.md) | Security model, clipboard/credential boundaries and reporting | 中文 + English |
| [AGENTS.md](AGENTS.md) | Repository conventions for AI coding agents | 中文 + English |
| [LICENSE](LICENSE) | MIT License | English |

### Development & Testing

```powershell
# JavaScript syntax checks
node --check index.js
node --check lib/todesk.js

# PowerShell syntax parse (expect 0 errors)
$tokens = $null; $errors = $null
[void][System.Management.Automation.Language.Parser]::ParseFile((Resolve-Path 'lib\win32-helper.ps1'), [ref]$tokens, [ref]$errors)
$errors.Count
```

- **CI**: `.github/workflows/ci.yml` runs on `windows-latest`, executing `node --check index.js`, `node --check lib/todesk.js` and parsing `lib/win32-helper.ps1`.
- **Debug helpers**: `DSH_TODESK_SHOTS` sets the screenshot directory; `DSH_TODESK_PWSH` sets the PowerShell executable; `todesk_windows` lists all session windows and their screen rectangles.
- **Editing conventions**: when changing tool arguments or result fields, update `index.js`, README and `docs/` together; keep Windows PowerShell 5.1 compatibility; keep Chinese and English docs in sync.

### Known Limitations

- **An open session window is required**: if ToDesk is not connected or signed in, or the session window is minimized to tray, capture and input fail; connect manually and open the session window first.
- **Privacy Screen gives black captures**: when Privacy Screen is enabled on the remote side, a black capture is expected; turn it off.
- **Custom-drawn UI is coordinate-only**: ToDesk's Sciter UI exposes no enumerable UI controls; all targeting relies on screenshots + coordinates.
- **Takes local foreground**: the session window is brought to the front before each input, so it does not mix well with manual local work.
- **Per-character Chinese input may be buffered**: use clipboard + `ctrl+v` for sentences or long text.
- **`todesk_connect` is not verified end to end**: the `todesk://` parameter format varies between ToDesk versions; connect manually or use the UI if it does nothing.
- **Device id and device list are read-only**: local `clientId` and saved devices come from ToDesk local files; the plugin never edits ToDesk config or device lists.
- **Windows only**: relies on the Win32 window class `H-SMILE-FRAME` and Windows PowerShell 5.1; not available on macOS / Linux.

### Contributing & Feedback

Issues and Pull Requests are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md), [SECURITY.md](SECURITY.md) and [AGENTS.md](AGENTS.md) first, keep Chinese and English docs in sync, and include Windows version, ToDesk version, reproduction steps and redacted error output. Never paste remote screenshots, device ids, passwords or clipboard contents into an issue. Report security issues through GitHub private vulnerability reporting.

### License

Released under the [MIT License](LICENSE). Copyright © 2026 qiqi0126.

### Disclaimer

This plugin sends real mouse, keyboard and clipboard input to the remote computer through a ToDesk session and may close the session window — it has real remote-control capability. Users must ensure they are authorized to operate the target computer and ToDesk session, comply with applicable law and authorization agreements, and are responsible for the results. The authors accept no liability for loss caused by misuse, stolen focus, remote Privacy Screen, network interruption, ToDesk version changes, data loss or any other cause. Validate in a test environment first and use it only in explicitly authorized sessions.

---

## 更多项目 · More Projects

**qiqi0126** 持续发布 DeepSeek Harness 插件、Windows 桌面自动化、Agent 技能与独立游戏。浏览全部项目与中英双语介绍：[github.com/qiqi0126](https://github.com/qiqi0126)

**qiqi0126** keeps shipping DeepSeek Harness plugins, Windows desktop automation, agent skills and indie games. Browse every project with bilingual docs at [github.com/qiqi0126](https://github.com/qiqi0126).
