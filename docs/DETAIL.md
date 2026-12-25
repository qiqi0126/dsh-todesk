# ToDesk 远程控制

通过 ToDesk 客户端操控被控电脑。DSH 截取远端会话画面，再按画面坐标点击、输入、拖拽、滚动，操作经 ToDesk 转发到对方机器。

## 提供的能力

- **看清画面**：`todesk_screenshot` 把远控窗口的画面截成 PNG，并给出画面矩形。
- **完整输入**：`todesk_click`、`todesk_move`、`todesk_drag`、`todesk_scroll`、`todesk_type`、`todesk_key`。
- **文本与中文**：`todesk_type` 逐字符注入；长文本或成句中文走 `todesk_clipboard` 写入后，在远端 `ctrl+v`，更稳定。
- **会话管理**：`todesk_status`、`todesk_devices`、`todesk_windows`、`todesk_connect`、`todesk_disconnect`。

## 使用约定

所有坐标都以 `todesk_screenshot` 返回的那张截图为基准，左上角是 `(0, 0)`。插件负责把画面坐标换算成屏幕坐标，并在每次操作前把会话窗口切到前台。

截图与后续操作使用同一个 `cropTop`（例如裁掉顶部浮动工具条）时，坐标始终对齐。

## 限制

- ToDesk 界面为自绘，无法按控件定位，只能按像素坐标操作。
- 操作会占用本机前台焦点，不适合与本机手动操作并行。
- 会话窗口被最小化时无法操作，请保持其打开。
- 受控端开启隐私屏时画面为黑屏，属预期行为。
- 中文逐字符注入可能被目标端输入法缓冲，成句输入建议改用剪贴板粘贴。
- `todesk_connect` 使用 `todesk://` 协议，参数格式随 ToDesk 版本变化，未做端到端验证；无反应时改为手动连接。
- ToDesk 自带的 `todesk-mcp.exe` 走私有 IPC，外部进程无法接入，本插件不依赖它。
