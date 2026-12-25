# Security Policy · 安全策略

## 支持范围 / Supported versions

| 版本 / Version | 支持 / Supported |
| --- | --- |
| 1.0.0（最新 / latest） | ✅ |
| 更早版本 / Older versions | ❌ |

## 安全模型 / Security model

插件只通过本机已登录的 ToDesk 客户端与前台远控窗口工作，不读取或保存 ToDesk 密码，不接入私有 IPC；`todesk_clipboard` 会读写本机剪贴板（ToDesk 会同步到远端），敏感内容请勿在远控期间留在剪贴板。`todesk_connect` 会拼接 `todesk://` URI，密码只作为 URL 参数即时传递，不写入磁盘。

The plugin works only through the locally signed-in ToDesk client and the foreground session window; it does not read or store ToDesk passwords and does not use private IPC. `todesk_clipboard` reads and writes the local clipboard (which ToDesk syncs to the remote side), so avoid leaving secrets there during a session. `todesk_connect` builds a `todesk://` URI and passes the password only as a URL parameter at call time; nothing is written to disk.

## 报告漏洞 / Reporting a vulnerability

请使用 GitHub 的私密漏洞报告渠道（Security → Report a vulnerability），不要为安全问题开公开 Issue，也不要在 Issue 中粘贴真实凭据、主机地址、会话 ID 或日志。

Please use GitHub private vulnerability reporting (Security → Report a vulnerability). Do not open a public issue for security problems and never paste real credentials, host addresses, session IDs or logs into an issue.

请尽量包含：受影响版本、复现步骤、影响范围、最小化脱敏后的证据，以及你希望的修复方向。

Include the affected version, reproduction steps, impact, minimized redacted evidence and any suggested fix.

## 不在范围内的内容 / Out of scope

- 需要本机已被入侵、管理员权限已丢失或恶意插件已安装才能触发的场景 / Scenarios that require an already-compromised machine, admin access or a malicious plugin
- 社会工程、物理访问或第三方软件（DSH、ToDesk、SSH 服务器、pnpm 等）自身漏洞 / Social engineering, physical access or vulnerabilities in third-party software
- 未按 README 提示配置导致的误操作 / Misuse caused by ignoring README guidance
