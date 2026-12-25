# 测试说明 · Testing

## 简体中文

| 检查项 | 方式 / 命令 | 结果 |
| --- | --- | --- |
| JavaScript 语法 | `node --check index.js`、`node --check lib/todesk.js` | 通过 |
| PowerShell 语法 | `Parser::ParseFile` 解析 `lib/win32-helper.ps1` | 0 错误 |
| 真机远控（原开发记录） | ToDesk 5.2.2 + Windows 11 实况远控 | 截图与画面矩形、左键关闭远端菜单、右键弹出桌面菜单、`win`/`esc` 快捷键、文本输入均验证通过 |
| 真机远控（本次发布） | — | 未重新执行（需要已登录并打开的 ToDesk 远控会话） |

发布前验证为静态语法与解析检查；真机表现依赖本机已登录的 ToDesk 客户端、会话窗口保持打开且受控端未开启隐私屏。`todesk_connect` 的 `todesk://` 参数格式未做端到端连通验证，这是已知边界。

## English

| Check | How / command | Result |
| --- | --- | --- |
| JavaScript syntax | `node --check index.js`, `node --check lib/todesk.js` | passed |
| PowerShell syntax | `Parser::ParseFile` on `lib/win32-helper.ps1` | 0 errors |
| Live remote session (original record) | ToDesk 5.2.2 + Windows 11 | screenshot and frame, left-click closing remote menus, right-click desktop menu, `win`/`esc` shortcuts and text input verified |
| Live remote session (this release) | — | not re-run (requires a signed-in ToDesk session window) |

Pre-release verification was static syntax/parse checking. Live behavior depends on a signed-in ToDesk client, an open session window and no privacy screen on the remote side. The `todesk://` parameter format used by `todesk_connect` has not been verified end to end — a known limitation.
