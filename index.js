// dsh-todesk：让 DSH 通过 ToDesk 客户端操控被控电脑
import { pathToFileURL } from 'node:url';
import { join } from 'node:path';
import * as T from './lib/todesk.js';

// defineTool 来自宿主自带的 @deepseek-ai/dsh-tools。bundle 目录不在宿主的模块解析链上，
// 因此先按包名解析，失败时回退到 DSH 安装目录里的同一份模块，确保与宿主共用同一个实例。
async function loadDefineTool() {
  try {
    const m = await import('@deepseek-ai/dsh-tools');
    if (typeof m.defineTool === 'function') return m.defineTool;
  } catch { /* 回退到安装目录 */ }
  const resources = process.resourcesPath;
  const candidates = [];
  if (resources) {
    candidates.push(join(resources, 'app.asar', 'dsh', 'node_modules', '@deepseek-ai', 'dsh-tools', 'lib', 'index.js'));
    candidates.push(join(resources, 'app.asar.unpacked', 'dsh', 'node_modules', '@deepseek-ai', 'dsh-tools', 'lib', 'index.js'));
  }
  for (const file of candidates) {
    try {
      const m = await import(pathToFileURL(file).href);
      if (typeof m.defineTool === 'function') return m.defineTool;
    } catch { /* 继续尝试下一个 */ }
  }
  return (def) => def;
}

const defineTool = await loadDefineTool();

export const name = 'dsh-todesk';
export const inject = ['tools'];

const text = (v) => [{ type: 'text', text: typeof v === 'string' ? v : JSON.stringify(v, null, 2) }];
const OBJ = { type: 'object', additionalProperties: true };

function asError(e) {
  return { ok: false, error: e instanceof Error ? e.message : String(e) };
}

export function apply(ctx, config = {}) {
  T.setPowershell(config.powershell);
  const connectUri = config.connectUri || '';

  ctx.effect(() => {
    const disposers = [];
    const reg = (def) => disposers.push(ctx.tools.register(defineTool(def)));

    reg({
      name: 'todesk_status',
      description: 'Inspect the local ToDesk client: running processes, this machine\'s device code, visible ToDesk windows, and the remote devices previously connected.',
      parameters: {},
      output: { schema: OBJ, render: (_a, v) => text(v) },
      async execute() {
        try {
          const [wins] = await Promise.all([T.todeskWindows()]);
          const visible = wins.filter((w) => w.visible);
          const session = visible[0] || null;
          return {
            ok: true,
            running: T.todeskProcesses().length > 0,
            processes: T.todeskProcesses(),
            localDeviceId: T.readClientId(),
            sessionWindow: session
              ? { hwnd: session.hwnd, title: session.title, width: session.width, height: session.height }
              : null,
            windows: wins.map((w) => ({ hwnd: w.hwnd, title: w.title, visible: w.visible, width: w.width, height: w.height })),
            devices: T.readDevices().slice(0, 20),
          };
        } catch (e) {
          return asError(e);
        }
      },
    });

    reg({
      name: 'todesk_devices',
      description: 'List remote devices from the ToDesk client\'s saved device list, with connection state and last-connect time.',
      parameters: {},
      output: { schema: OBJ, render: (_a, v) => text(v) },
      async execute() {
        try {
          const devices = T.readDevices();
          return { ok: true, count: devices.length, devices };
        } catch (e) {
          return asError(e);
        }
      },
    });

    reg({
      name: 'todesk_windows',
      description: 'List every ToDesk top-level window with its screen rectangle, largest first. Use it to choose an explicit hwnd when several sessions or panels are open.',
      parameters: {},
      output: { schema: OBJ, render: (_a, v) => text(v) },
      async execute() {
        try {
          const wins = await T.todeskWindows();
          return { ok: true, windows: wins.map((w) => ({ hwnd: w.hwnd, title: w.title, visible: w.visible, left: w.left, top: w.top, width: w.width, height: w.height })) };
        } catch (e) {
          return asError(e);
        }
      },
    });

    reg({
      name: 'todesk_screenshot',
      description: 'Capture the remote session picture and save it as a PNG. Returns the saved path plus the picture rectangle on screen; click/tap coordinates you pass later are measured from this picture\'s top-left corner, so read the image and pick coordinates directly off it.',
      parameters: {
        hwnd: { type: 'number', description: 'Session window handle from todesk_windows. Omit to use the largest visible ToDesk window.' },
        cropTop: { type: 'number', description: 'Pixels to cut from the top of the client area, e.g. to remove the floating ToDesk toolbar.' },
        cropLeft: { type: 'number', description: 'Pixels to cut from the left edge.' },
        cropRight: { type: 'number', description: 'Pixels to cut from the right edge.' },
        cropBottom: { type: 'number', description: 'Pixels to cut from the bottom edge.' },
      },
      output: {
        schema: OBJ,
        render: (_a, v) => text(v.ok
          ? `远端画面已保存：${v.path}\n画面矩形：left=${v.frame.left} top=${v.frame.top} ${v.width}x${v.height}\n\n用 read_image 打开该文件查看远端桌面。后续 todesk_click / todesk_drag 的坐标以这张截图为基准（左上角 = 0,0）。`
          : v),
      },
      async execute(args) {
        try {
          const r = await T.capture({
            hwnd: args.hwnd,
            cropTop: args.cropTop || 0,
            cropLeft: args.cropLeft || 0,
            cropRight: args.cropRight || 0,
            cropBottom: args.cropBottom || 0,
          });
          return {
            ok: true,
            path: r.path,
            width: r.width,
            height: r.height,
            frame: { left: r.x, top: r.y, width: r.width, height: r.height },
            hwnd: r.hwnd,
            title: r.title,
            foreground: r.foreground,
            crop: r.crop,
          };
        } catch (e) {
          return asError(e);
        }
      },
    });

    reg({
      name: 'todesk_click',
      description: 'Click at a coordinate measured from the remote picture (the image returned by todesk_screenshot). Brings the session window to the front, then sends the click so ToDesk forwards it to the remote computer.',
      parameters: {
        x: { type: 'number', required: true, description: 'X in picture pixels (0 = left edge of the captured image).' },
        y: { type: 'number', required: true, description: 'Y in picture pixels (0 = top edge of the captured image).' },
        button: { type: 'string', description: 'Mouse button: left (default), right, or middle.' },
        clicks: { type: 'number', description: 'Click count, 1 by default; 2 double-clicks.' },
        hwnd: { type: 'number', description: 'Session window handle; omit for the largest visible ToDesk window.' },
        cropTop: { type: 'number', description: 'Same top crop used by the screenshot you measured from.' },
        cropLeft: { type: 'number', description: 'Same left crop used by the screenshot you measured from.' },
      },
      output: { schema: OBJ, render: (_a, v) => text(v) },
      async execute(args) {
        try {
          return { ok: true, ...(await T.click({ hwnd: args.hwnd, x: args.x, y: args.y, button: args.button || 'left', clicks: args.clicks || 1, crop: { top: args.cropTop || 0, left: args.cropLeft || 0 } })) };
        } catch (e) {
          return asError(e);
        }
      },
    });

    reg({
      name: 'todesk_move',
      description: 'Move the remote pointer to a picture coordinate without clicking, e.g. to reveal a hover menu.',
      parameters: {
        x: { type: 'number', required: true, description: 'X in picture pixels.' },
        y: { type: 'number', required: true, description: 'Y in picture pixels.' },
        hwnd: { type: 'number', description: 'Session window handle; omit for the largest visible ToDesk window.' },
        cropTop: { type: 'number', description: 'Same top crop used by the screenshot you measured from.' },
        cropLeft: { type: 'number', description: 'Same left crop used by the screenshot you measured from.' },
      },
      output: { schema: OBJ, render: (_a, v) => text(v) },
      async execute(args) {
        try {
          return { ok: true, ...(await T.move({ hwnd: args.hwnd, x: args.x, y: args.y, crop: { top: args.cropTop || 0, left: args.cropLeft || 0 } })) };
        } catch (e) {
          return asError(e);
        }
      },
    });

    reg({
      name: 'todesk_drag',
      description: 'Press the left button at one picture coordinate, move to another, and release — for selecting text, moving windows, or dragging files on the remote desktop.',
      parameters: {
        x: { type: 'number', required: true, description: 'Start X in picture pixels.' },
        y: { type: 'number', required: true, description: 'Start Y in picture pixels.' },
        x2: { type: 'number', required: true, description: 'End X in picture pixels.' },
        y2: { type: 'number', required: true, description: 'End Y in picture pixels.' },
        durationMs: { type: 'number', description: 'Drag duration in milliseconds, 400 by default.' },
        hwnd: { type: 'number', description: 'Session window handle; omit for the largest visible ToDesk window.' },
        cropTop: { type: 'number', description: 'Same top crop used by the screenshot you measured from.' },
        cropLeft: { type: 'number', description: 'Same left crop used by the screenshot you measured from.' },
      },
      output: { schema: OBJ, render: (_a, v) => text(v) },
      async execute(args) {
        try {
          return { ok: true, ...(await T.drag({ hwnd: args.hwnd, x: args.x, y: args.y, x2: args.x2, y2: args.y2, durationMs: args.durationMs || 400, crop: { top: args.cropTop || 0, left: args.cropLeft || 0 } })) };
        } catch (e) {
          return asError(e);
        }
      },
    });

    reg({
      name: 'todesk_scroll',
      description: 'Scroll the remote view at a picture coordinate. Positive delta scrolls up, negative scrolls down; one wheel notch is 120.',
      parameters: {
        x: { type: 'number', required: true, description: 'X in picture pixels to scroll at.' },
        y: { type: 'number', required: true, description: 'Y in picture pixels to scroll at.' },
        delta: { type: 'number', description: 'Wheel delta; 120 = one notch up, -120 = one notch down.' },
        hwnd: { type: 'number', description: 'Session window handle; omit for the largest visible ToDesk window.' },
        cropTop: { type: 'number', description: 'Same top crop used by the screenshot you measured from.' },
        cropLeft: { type: 'number', description: 'Same left crop used by the screenshot you measured from.' },
      },
      output: { schema: OBJ, render: (_a, v) => text(v) },
      async execute(args) {
        try {
          return { ok: true, ...(await T.scroll({ hwnd: args.hwnd, x: args.x, y: args.y, delta: args.delta ?? -120, crop: { top: args.cropTop || 0, left: args.cropLeft || 0 } })) };
        } catch (e) {
          return asError(e);
        }
      },
    });

    reg({
      name: 'todesk_type',
      description: 'Type text into the remote computer as real keystrokes, including Chinese characters. Focus the target field first with todesk_click.',
      parameters: {
        text: { type: 'string', required: true, description: 'Text to type. Unicode is supported, so Chinese, emoji and symbols arrive as typed characters.' },
        hwnd: { type: 'number', description: 'Session window handle; omit for the largest visible ToDesk window.' },
      },
      output: { schema: OBJ, render: (_a, v) => text(v) },
      async execute(args) {
        try {
          return { ok: true, ...(await T.typeText({ hwnd: args.hwnd, text: args.text })) };
        } catch (e) {
          return asError(e);
        }
      },
    });

    reg({
      name: 'todesk_key',
      description: 'Send a key or key combination to the remote computer, e.g. "enter", "ctrl+c", "alt+tab", "win+r", "ctrl+shift+esc".',
      parameters: {
        keys: { type: 'string', required: true, description: 'Key combination such as "ctrl+alt+delete" or a single key such as "enter", "esc", "f5".' },
        hwnd: { type: 'number', description: 'Session window handle; omit for the largest visible ToDesk window.' },
      },
      output: { schema: OBJ, render: (_a, v) => text(v) },
      async execute(args) {
        try {
          return { ok: true, ...(await T.sendKeys({ hwnd: args.hwnd, keys: args.keys })) };
        } catch (e) {
          return asError(e);
        }
      },
    });

    reg({
      name: 'todesk_clipboard',
      description: 'Read or write the local clipboard. ToDesk syncs the clipboard with the remote computer, so this is the fast path for long text: set it here, then press ctrl+v on the remote side.',
      parameters: {
        action: { type: 'string', required: true, description: '"get" to read the current clipboard text, "set" to replace it.' },
        text: { type: 'string', description: 'Text to place on the clipboard when action is "set".' },
      },
      output: { schema: OBJ, render: (_a, v) => text(v) },
      async execute(args) {
        try {
          if (args.action === 'set') {
            const r = await T.clipboardWrite(args.text ?? '');
            return { ok: true, ...r };
          }
          const r = await T.clipboardRead();
          return { ok: true, text: r.text ?? '' };
        } catch (e) {
          return asError(e);
        }
      },
    });

    reg({
      name: 'todesk_connect',
      description: 'Start a remote-control connection to a device by opening the ToDesk client\'s todesk:// link. Check the result with todesk_status afterwards; if no session window appears, the client may need the code typed manually.',
      parameters: {
        deviceId: { type: 'string', required: true, description: 'Target ToDesk device code, e.g. "702749424".' },
        password: { type: 'string', description: 'Temporary or fixed access password for the target device, when it requires one.' },
      },
      output: { schema: OBJ, render: (_a, v) => text(v) },
      async execute(args) {
        try {
          const uri = await T.connect(args.deviceId, args.password, connectUri);
          return { ok: true, uri, note: '已通过 todesk:// 协议发起连接。请用 todesk_status 或 todesk_screenshot 确认会话是否建立。' };
        } catch (e) {
          return asError(e);
        }
      },
    });

    reg({
      name: 'todesk_disconnect',
      description: 'End the remote-control session by closing its ToDesk session window.',
      parameters: {
        hwnd: { type: 'number', description: 'Session window handle; omit for the largest visible ToDesk window.' },
      },
      output: { schema: OBJ, render: (_a, v) => text(v) },
      async execute(args) {
        try {
          return { ok: true, ...(await T.disconnect(args.hwnd)) };
        } catch (e) {
          return asError(e);
        }
      },
    });

    return () => {
      for (const d of disposers.splice(0)) {
        try { d(); } catch { /* 忽略单个卸载失败 */ }
      }
    };
  });
}
