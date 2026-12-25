# 常见问题 · FAQ

## 简体中文

**Q：提示“未找到 ToDesk 会话窗口”？**
A：先确认 ToDesk 已登录、已连接远端，并且远控窗口处于打开状态（不要最小化到托盘）。用 `todesk_windows` 查看所有 `H-SMILE-FRAME` 窗口，必要时给 `todesk_screenshot` 传明确 `hwnd`。

**Q：截出来的画面是黑的？**
A：受控端开启了「隐私屏」，这是预期行为。关闭隐私屏后重新截图。

**Q：点击位置总差一点？**
A：截图顶部可能混入 ToDesk 浮动工具条。给截图和后续所有操作传同一个 `cropTop`（如 30），坐标就会对齐；坐标始终相对截图左上角。

**Q：中文输入进不去或断断续续？**
A：逐字符注入可能被远端输入法缓冲。成句中文或长文本请用 `todesk_clipboard` 写入，再 `todesk_key` 发送 `ctrl+v`。

**Q：`todesk_connect` 没反应？**
A：`todesk://` 协议的参数格式随 ToDesk 版本变化，插件未做端到端验证。无反应时手动连接，或在主界面用 `todesk_screenshot` + `todesk_click` 完成连接。

**Q：可以和本机手动操作同时进行吗？**
A：不建议。操作会抢占本机前台焦点，插件每次输入前都会把会话窗口切回前台，会和你的手动操作互相干扰。

## English

**Q: “ToDesk session window not found”.**
A: Confirm ToDesk is signed in and connected, and the session window is open (not minimized to tray). Use `todesk_windows` to list all `H-SMILE-FRAME` windows and pass an explicit `hwnd` to `todesk_screenshot` when needed.

**Q: The captured picture is black.**
A: Privacy Screen is enabled on the remote side — expected behavior. Turn it off and capture again.

**Q: Clicks are slightly off target.**
A: A floating ToDesk toolbar may be included at the top of the capture. Pass the same `cropTop` (e.g. 30) to the screenshot and to every later action; coordinates are always relative to the screenshot's top-left corner.

**Q: Chinese text does not arrive, or arrives intermittently.**
A: Per-character injection can be buffered by the remote IME. For sentences or long text, write with `todesk_clipboard` and send `ctrl+v` via `todesk_key`.

**Q: `todesk_connect` does nothing.**
A: The `todesk://` parameter format varies between ToDesk versions and is not verified end to end. Connect manually, or use `todesk_screenshot` + `todesk_click` on the main window.

**Q: Can I use the computer manually at the same time?**
A: Not recommended. Actions take the local foreground and the plugin brings the session window back to the front before every input, so manual work and automation interfere with each other.
