// ToDesk 远程控制：核心逻辑（窗口发现、截图、坐标映射、输入注入、设备信息）
import { spawn, execFileSync } from 'node:child_process';
import { readFileSync, readdirSync, mkdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { homedir } from 'node:os';

const HERE = dirname(fileURLToPath(import.meta.url));
export const HELPER = join(HERE, 'win32-helper.ps1');

const TODESK_DIR = 'C:\\Program Files\\ToDesk';
const LOCAL_APPDATA = join(process.env.LOCALAPPDATA || join(homedir(), 'AppData', 'Local'), 'ToDesk');
const SESSION_CLASS = 'H-SMILE-FRAME';

let psOverride = null;
export function setPowershell(exe) { if (exe) psOverride = exe; }
function powershell() { return psOverride || process.env.DSH_TODESK_PWSH || 'powershell.exe'; }

export function shotsDir() {
  const dir = process.env.DSH_TODESK_SHOTS || join(homedir(), '.dsh', 'todesk-shots');
  mkdirSync(dir, { recursive: true });
  return dir;
}

// 调用 Win32 辅助脚本，返回其最后一行 JSON
export function runHelper(action, params = {}, { timeout = 60000 } = {}) {
  const args = ['-NoProfile', '-NonInteractive', '-STA', '-ExecutionPolicy', 'Bypass', '-File', HELPER, '-Action', action];
  for (const [k, v] of Object.entries(params)) {
    if (v === undefined || v === null) continue;
    args.push(`-${k}`, String(v));
  }
  return new Promise((resolve, reject) => {
    let settled = false;
    let ps;
    const done = (fn, val) => { if (settled) return; settled = true; clearTimeout(timer); fn(val); };
    try {
      ps = spawn(powershell(), args, { windowsHide: true });
    } catch (e) {
      return reject(e);
    }
    let out = '';
    let err = '';
    const timer = setTimeout(() => {
      try { ps.kill(); } catch { /* ignore */ }
      done(reject, new Error(`helper ${action} 超时（${timeout}ms）`));
    }, timeout);
    ps.stdout.setEncoding('utf8');
    ps.stderr.setEncoding('utf8');
    ps.stdout.on('data', (d) => { out += d; });
    ps.stderr.on('data', (d) => { err += d; });
    ps.on('error', (e) => done(reject, e));
    ps.on('close', (code) => {
      const lines = out.split(/\r?\n/).map((s) => s.trim()).filter(Boolean);
      for (let i = lines.length - 1; i >= 0; i--) {
        if (lines[i].startsWith('{')) {
          try { return done(resolve, JSON.parse(lines[i])); } catch { /* 继续向上找 */ }
        }
      }
      done(reject, new Error(`helper ${action} 失败（exit ${code}）：${(err || out).slice(-1200)}`));
    });
  });
}

function normalizeWindow(w) {
  const [l, t, ww, hh] = String(w.rect || '0,0,0,0').split(',').map(Number);
  return { ...w, left: l, top: t, width: ww, height: hh, area: Math.max(0, ww) * Math.max(0, hh) };
}

// 所有 ToDesk 顶层窗口（H-SMILE-FRAME），按面积降序
export async function todeskWindows() {
  const r = await runHelper('findwindow', { Class: SESSION_CLASS });
  return (r.windows || []).map(normalizeWindow).sort((a, b) => b.area - a.area);
}

// 选定会话窗口：显式 hwnd 优先，否则取面积最大的可见窗口
export async function pickSession(hwnd) {
  const wins = await todeskWindows();
  const visible = wins.filter((w) => w.visible);
  if (hwnd) {
    const hit = visible.find((w) => Number(w.hwnd) === Number(hwnd));
    if (hit) return hit;
    const any = wins.find((w) => Number(w.hwnd) === Number(hwnd));
    if (any) return any;
  }
  return visible[0] || wins[0] || null;
}

export async function windowInfo(hwnd) {
  return runHelper('windowinfo', { Hwnd: hwnd });
}

// 截取会话画面，返回截图矩形（frame）供坐标换算
export async function capture({ hwnd, cropTop = 0, cropLeft = 0, cropRight = 0, cropBottom = 0 } = {}) {
  const win = await pickSession(hwnd);
  if (!win) throw new Error('未找到 ToDesk 会话窗口：请确认 ToDesk 已连接并显示远控画面。');
  const out = join(shotsDir(), `todesk-${win.hwnd}-${Date.now()}.png`);
  const r = await runHelper('capture', {
    Hwnd: win.hwnd, Out: out,
    CropTop: cropTop, CropLeft: cropLeft, CropRight: cropRight, CropBottom: cropBottom,
  }, { timeout: 90000 });
  if (!r.ok) throw new Error(r.error || '截图失败');
  return {
    ...r,
    hwnd: win.hwnd,
    title: win.title,
    crop: { top: cropTop, left: cropLeft, right: cropRight, bottom: cropBottom },
  };
}

// 画面坐标 -> 屏幕坐标 -> 点击
export async function click({ hwnd, x, y, button = 'left', clicks = 1, crop } = {}) {
  const win = await pickSession(hwnd);
  if (!win) throw new Error('未找到 ToDesk 会话窗口');
  const info = await windowInfo(win.hwnd);
  const top = crop?.top || 0;
  const left = crop?.left || 0;
  const screenX = info.client.left + left + Math.round(x);
  const screenY = info.client.top + top + Math.round(y);
  await runHelper('click', { Hwnd: win.hwnd, X: screenX, Y: screenY, Button: button, Clicks: clicks });
  return { hwnd: win.hwnd, screenX, screenY, x, y, button, clicks };
}

export async function move({ hwnd, x, y, crop }) {
  const win = await pickSession(hwnd);
  if (!win) throw new Error('未找到 ToDesk 会话窗口');
  const info = await windowInfo(win.hwnd);
  const screenX = info.client.left + (crop?.left || 0) + Math.round(x);
  const screenY = info.client.top + (crop?.top || 0) + Math.round(y);
  await runHelper('move', { Hwnd: win.hwnd, X: screenX, Y: screenY });
  return { hwnd: win.hwnd, screenX, screenY };
}

export async function drag({ hwnd, x, y, x2, y2, durationMs = 400, crop } = {}) {
  const win = await pickSession(hwnd);
  if (!win) throw new Error('未找到 ToDesk 会话窗口');
  const info = await windowInfo(win.hwnd);
  const left = info.client.left + (crop?.left || 0);
  const top = info.client.top + (crop?.top || 0);
  await runHelper('drag', { Hwnd: win.hwnd, X: left + Math.round(x), Y: top + Math.round(y), X2: left + Math.round(x2), Y2: top + Math.round(y2), Duration: durationMs });
  return { hwnd: win.hwnd, from: { x, y }, to: { x: x2, y: y2 } };
}

export async function scroll({ hwnd, x, y, delta = -120, crop } = {}) {
  const win = await pickSession(hwnd);
  if (!win) throw new Error('未找到 ToDesk 会话窗口');
  const info = await windowInfo(win.hwnd);
  const screenX = info.client.left + (crop?.left || 0) + Math.round(x);
  const screenY = info.client.top + (crop?.top || 0) + Math.round(y);
  await runHelper('scroll', { Hwnd: win.hwnd, X: screenX, Y: screenY, Delta: delta });
  return { hwnd: win.hwnd, screenX, screenY, delta };
}

export async function typeText({ hwnd, text } = {}) {
  const win = await pickSession(hwnd);
  if (!win) throw new Error('未找到 ToDesk 会话窗口');
  const r = await runHelper('type', { Hwnd: win.hwnd, Text: text }, { timeout: 180000 });
  return { ...r, hwnd: win.hwnd };
}

export async function sendKeys({ hwnd, keys } = {}) {
  const win = await pickSession(hwnd);
  if (!win) throw new Error('未找到 ToDesk 会话窗口');
  const r = await runHelper('key', { Hwnd: win.hwnd, Keys: keys });
  return { ...r, hwnd: win.hwnd };
}

export async function clipboardRead() {
  return runHelper('clipboard', { ClipAction: 'get' });
}

export async function clipboardWrite(text) {
  return runHelper('clipboard', { ClipAction: 'set', Text: text });
}

export function todeskProcesses() {
  try {
    const out = execFileSync('tasklist', ['/FI', 'IMAGENAME eq ToDesk.exe', '/FO', 'CSV', '/NH'], { encoding: 'utf8', windowsHide: true });
    return out.split(/\r?\n/).filter((l) => /ToDesk\.exe/i.test(l)).map((l) => {
      const cols = l.split('","').map((s) => s.replace(/^"|"$/g, ''));
      return { pid: Number(cols[1]) || null, memory: cols[4] || null };
    });
  } catch {
    return [];
  }
}

export function readClientId() {
  try {
    const ini = readFileSync(join(TODESK_DIR, 'config.ini'), 'utf8');
    const m = ini.match(/^clientId=(\d+)/m);
    return m ? m[1] : null;
  } catch {
    return null;
  }
}

export function readDevices() {
  const out = [];
  let files = [];
  try {
    files = readdirSync(LOCAL_APPDATA).filter((f) => /^devlist_.*\.json$/i.test(f));
  } catch {
    return out;
  }
  for (const f of files) {
    try {
      const j = JSON.parse(readFileSync(join(LOCAL_APPDATA, f), 'utf8'));
      for (const d of j.DeviceInfo || []) {
        out.push({
          deviceId: String(d.UserId ?? ''),
          name: d.UserName || '',
          connected: d.IsConnected === 1,
          recentConnectTime: d.RecentConnectTime || 0,
        });
      }
    } catch { /* 跳过坏文件 */ }
  }
  const seen = new Set();
  return out.filter((d) => {
    if (!d.deviceId || seen.has(d.deviceId)) return false;
    seen.add(d.deviceId);
    return true;
  });
}

// 通过 todesk:// 协议发起连接（模板可配置）
export async function connect(deviceId, password, uriTemplate) {
  const tpl = uriTemplate || 'todesk://connect?device_id={id}&password={password}';
  let uri = tpl.replace('{id}', encodeURIComponent(deviceId));
  if (password) {
    uri = uri.replace('{password}', encodeURIComponent(password));
  } else {
    uri = uri.replace(/[?&]password=\{password\}/, '');
  }
  const ps = spawn('cmd.exe', ['/c', 'start', '', uri], { windowsHide: true, detached: true, stdio: 'ignore' });
  ps.unref();
  return uri;
}

export async function disconnect(hwnd) {
  const win = await pickSession(hwnd);
  if (!win) throw new Error('未找到 ToDesk 会话窗口');
  return runHelper('close', { Hwnd: win.hwnd });
}
