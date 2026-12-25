# 架构说明 · Architecture

## 简体中文

`dsh-todesk` 由 `index.js`（DSH 工具注册与参数 schema）、`lib/todesk.js`（窗口发现、截图、坐标映射、输入与设备读取）和 `lib/win32-helper.ps1`（Win32 操作辅助）组成。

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

### 关键设计

- **坐标以截图为准**：`todesk_screenshot` 返回画面矩形，所有后续坐标都相对截图左上角；截图与操作传同一个 `cropTop` 等裁剪参数即可保持对齐。
- **不依赖私有 IPC**：ToDesk 界面为 Sciter 自绘，没有可枚举控件；插件通过普通 Win32 窗口截图与前台输入驱动已打开的远控会话窗口，不接入 `todesk-mcp.exe` 的私有通道。
- **会话窗口前置**：每次输入前按窗口句柄把会话窗口切到前台，避免输入落到本机其他窗口。
- **可选 PowerShell 覆盖**：`lib/todesk.js` 支持 `DSH_TODESK_PWSH` 与配置项 `powershell` 覆盖 PowerShell 可执行文件，截图目录可用 `DSH_TODESK_SHOTS` 覆盖。
- **连接 URI 模板**：`config.connectUri` 可覆盖默认 `todesk://connect?device_id={id}&password={password}`，密码只在调用时拼入 URI，不落盘。

## English

`dsh-todesk` consists of `index.js` (DSH tool registration and parameter schemas), `lib/todesk.js` (window discovery, capture, coordinate mapping, input and device reading) and `lib/win32-helper.ps1` (Win32 helper).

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

Key decisions: screenshot-origin coordinates (the returned frame + matching crop parameters keep clicks aligned); no private IPC — ToDesk's Sciter UI exposes no enumerable controls, so the plugin drives an already-open session window with plain Win32 capture and foreground input; the session window is brought to the foreground before every input; `DSH_TODESK_PWSH` / config `powershell` and `DSH_TODESK_SHOTS` override the runtime and screenshot directory; and `config.connectUri` overrides the default `todesk://connect?device_id={id}&password={password}` template with the password passed only at call time.
