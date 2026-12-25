# Changelog · 更新日志

All notable changes to **ToDesk Remote Control** are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/).

本项目的重要变更均记录于此，格式参考 Keep a Changelog 与语义化版本。

## [1.0.0] — 2026-12-25

### Added / 新增

- 13 个 `todesk_*` 工具：`todesk_status`、`todesk_devices`、`todesk_windows`、`todesk_screenshot`、`todesk_click`、`todesk_move`、`todesk_drag`、`todesk_scroll`、`todesk_type`、`todesk_key`、`todesk_clipboard`、`todesk_connect`、`todesk_disconnect`。
- 以截图左上角为原点的坐标体系：`todesk_screenshot` 返回画面矩形，后续坐标自动换算为屏幕坐标，并在每次操作前把 ToDesk 会话窗口切到前台。
- 支持 `cropTop/cropLeft/cropRight/cropBottom` 裁掉顶部浮动工具条；长文本与中文建议走剪贴板 + `ctrl+v`。
- 配套 Win32 辅助脚本 `lib/win32-helper.ps1`，无需 ToDesk 私有 IPC 或 `todesk-mcp.exe`。

- Thirteen `todesk_*` tools: `todesk_status`, `todesk_devices`, `todesk_windows`, `todesk_screenshot`, `todesk_click`, `todesk_move`, `todesk_drag`, `todesk_scroll`, `todesk_type`, `todesk_key`, `todesk_clipboard`, `todesk_connect`, `todesk_disconnect`.
- Screenshot-origin coordinate system: `todesk_screenshot` returns the picture rectangle, later coordinates are mapped to screen coordinates, and the ToDesk session window is brought to the foreground before each action.
- `cropTop/cropLeft/cropRight/cropBottom` remove floating toolbars; long or Chinese text is best sent through clipboard + `ctrl+v`.
- Bundled Win32 helper `lib/win32-helper.ps1`; no ToDesk private IPC or `todesk-mcp.exe` dependency.

### Verified / 验证

- `index.js` 与 `lib/todesk.js` 通过 `node --check`。
- `lib/win32-helper.ps1` 通过 PowerShell AST 解析，0 错误。
- 原始开发记录：在 ToDesk 5.2.2 + Windows 11 实况远控中验证截图、左/右键点击、`win`/`esc` 快捷键与文本输入。本次发布未重新执行真实远控会话。

### Documentation / 文档

- 统一为 `local-desktop-control` 风格的中英双语 README 与配套文档；README 图片使用 jsDelivr CDN 地址，避免 `raw.githubusercontent.com` 不可达导致裂图。
- Bilingual README unified with the `local-desktop-control` template; README images use jsDelivr CDN URLs so they load even when `raw.githubusercontent.com` is unreachable.
- Public release sanitized: personal paths, real server credentials, private session logs and backups removed.
