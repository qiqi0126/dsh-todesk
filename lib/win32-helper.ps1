param(
  [Parameter(Mandatory=$true)]
  [ValidateSet('windowinfo','listwindows','capture','click','move','drag','scroll','type','key','clipboard','foreground','screensize','findwindow','close')]
  [string]$Action,
  [long]$Hwnd = 0,
  [int]$X = 0,
  [int]$Y = 0,
  [int]$X2 = 0,
  [int]$Y2 = 0,
  [string]$Text = '',
  [string]$Keys = '',
  [string]$Button = 'left',
  [int]$Delta = 0,
  [int]$Duration = 0,
  [int]$Clicks = 1,
  [string]$Out = '',
  [string]$Class = '',
  [string]$Title = '',
  [int]$CropTop = 0,
  [int]$CropLeft = 0,
  [int]$CropRight = 0,
  [int]$CropBottom = 0,
  [string]$ClipAction = 'get'
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
try { $OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
Add-Type -AssemblyName System.Drawing, System.Windows.Forms

$cs = @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Text;

public class TodeskWin
{
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr p);
    public delegate bool EnumProc(IntPtr h, IntPtr p);
    [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int m);
    [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int m);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern int GetSystemMetrics(int i);
    [DllImport("user32.dll")] public static extern uint SendInput(uint n, INPUT[] p, int cb);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
    [DllImport("user32.dll")] public static extern IntPtr GetDC(IntPtr h);
    [DllImport("user32.dll")] public static extern int ReleaseDC(IntPtr h, IntPtr dc);
    [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
    [DllImport("shcore.dll")] public static extern int GetDpiForMonitor(IntPtr m, int t, out uint x, out uint y);
    [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);
    [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr h);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] public static extern void SwitchToThisWindow(IntPtr h, bool altTab);
    [DllImport("user32.dll")] public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern uint MapVirtualKey(uint uCode, uint uMapType);

    public struct RECT { public int Left, Top, Right, Bottom; }
    public struct POINT { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)]
    public struct MOUSEINPUT { public int dx, dy, mouseData, dwFlags, time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Sequential)]
    public struct KEYBDINPUT { public short wVk, wScan; public int dwFlags, time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Sequential)]
    public struct HARDWAREINPUT { public int uMsg, wParamL, wParamH; }
    [StructLayout(LayoutKind.Explicit)]
    public struct InputUnion { [FieldOffset(0)] public MOUSEINPUT mi; [FieldOffset(0)] public KEYBDINPUT ki; [FieldOffset(0)] public HARDWAREINPUT hi; }
    [StructLayout(LayoutKind.Sequential)]
    public struct INPUT { public int type; public InputUnion U; }

    const int SM_XVIRTUALSCREEN = 76, SM_YVIRTUALSCREEN = 77, SM_CXVIRTUALSCREEN = 78, SM_CYVIRTUALSCREEN = 79;
    const int INPUT_MOUSE = 0, INPUT_KEYBOARD = 1;
    const uint MOUSEEVENTF_MOVE = 0x0001, MOUSEEVENTF_LEFTDOWN = 0x0002, MOUSEEVENTF_LEFTUP = 0x0004;
    const uint MOUSEEVENTF_RIGHTDOWN = 0x0008, MOUSEEVENTF_RIGHTUP = 0x0010;
    const uint MOUSEEVENTF_MIDDLEDOWN = 0x0020, MOUSEEVENTF_MIDDLEUP = 0x0040;
    const uint MOUSEEVENTF_WHEEL = 0x0800, MOUSEEVENTF_ABSOLUTE = 0x8000, MOUSEEVENTF_VIRTUALDESK = 0x4000;
    const uint KEYEVENTF_KEYUP = 0x0002, KEYEVENTF_UNICODE = 0x0004, KEYEVENTF_SCANCODE = 0x0008, KEYEVENTF_EXTENDEDKEY = 0x0001;

    static string JsonEscape(string s)
    {
        if (s == null) return "";
        var sb = new StringBuilder();
        foreach (char c in s)
        {
            if (c == '"') sb.Append("\\\"");
            else if (c == '\\') sb.Append("\\\\");
            else if (c == '\n') sb.Append("\\n");
            else if (c == '\r') sb.Append("\\r");
            else if (c == '\t') sb.Append("\\t");
            else if (c < ' ') sb.Append("\\u" + ((int)c).ToString("x4"));
            else sb.Append(c);
        }
        return sb.ToString();
    }

    public static List<string> List()
    {
        var list = new List<string>();
        EnumWindows((h, p) =>
        {
            uint pid;
            GetWindowThreadProcessId(h, out pid);
            var cn = new StringBuilder(256); GetClassName(h, cn, 256);
            var tt = new StringBuilder(512); GetWindowText(h, tt, 512);
            RECT r; GetWindowRect(h, out r);
            list.Add(h.ToInt64() + "|" + pid + "|" + IsWindowVisible(h) + "|" + cn.ToString() + "|" + tt.ToString() + "|" + r.Left + "," + r.Top + "," + (r.Right - r.Left) + "," + (r.Bottom - r.Top));
            return true;
        }, IntPtr.Zero);
        return list;
    }

    public static string WindowInfo(long h)
    {
        IntPtr hw = new IntPtr(h);
        if (!IsWindow(hw)) return "{\"ok\":false,\"error\":\"invalid window handle\"}";
        RECT wr; GetWindowRect(hw, out wr);
        RECT cr; GetClientRect(hw, out cr);
        POINT pt = new POINT(); ClientToScreen(hw, ref pt);
        var cn = new StringBuilder(256); GetClassName(hw, cn, 256);
        var tt = new StringBuilder(512); GetWindowText(hw, tt, 512);
        uint pid; GetWindowThreadProcessId(hw, out pid);
        POINT cur; GetCursorPos(out cur);
        return "{\"ok\":true,\"hwnd\":" + h +
            ",\"class\":\"" + JsonEscape(cn.ToString()) + "\"" +
            ",\"title\":\"" + JsonEscape(tt.ToString()) + "\"" +
            ",\"pid\":" + pid +
            ",\"visible\":" + (IsWindowVisible(hw) ? "true" : "false") +
            ",\"window\":{\"left\":" + wr.Left + ",\"top\":" + wr.Top + ",\"width\":" + (wr.Right - wr.Left) + ",\"height\":" + (wr.Bottom - wr.Top) + "}" +
            ",\"client\":{\"left\":" + pt.X + ",\"top\":" + pt.Y + ",\"width\":" + cr.Right + ",\"height\":" + cr.Bottom + "}" +
            ",\"cursor\":{\"x\":" + cur.X + ",\"y\":" + cur.Y + "}" +
            ",\"foreground\":" + (GetForegroundWindow() == hw ? "true" : "false") + "}";
    }

    public static bool BringToFront(long h)
    {
        IntPtr hw = new IntPtr(h);
        if (!IsWindow(hw)) return false;
        if (IsIconic(hw)) ShowWindow(hw, 9); // SW_RESTORE
        if (GetForegroundWindow() == hw) return true;

        // Send ALT once to release the Windows foreground lock.
        keybd_event(0x12, 0, 0, UIntPtr.Zero);
        keybd_event(0x12, 0, 2, UIntPtr.Zero);

        IntPtr fg = GetForegroundWindow();
        uint pid;
        uint fgTid = GetWindowThreadProcessId(fg, out pid);
        uint myTid = GetCurrentThreadId();
        bool attached = AttachThreadInput(myTid, fgTid, true);
        BringWindowToTop(hw);
        SetForegroundWindow(hw);
        SetFocus(hw);
        if (attached) AttachThreadInput(myTid, fgTid, false);
        System.Threading.Thread.Sleep(120);
        if (GetForegroundWindow() != hw)
        {
            SwitchToThisWindow(hw, true);
            System.Threading.Thread.Sleep(150);
        }
        return GetForegroundWindow() == hw;
    }

    public static bool IsForeground(long h)
    {
        return GetForegroundWindow() == new IntPtr(h);
    }

    // PrintWindow fallback: render window content when it is occluded.
    public static string CapturePrint(long h, string path)
    {
        IntPtr hw = new IntPtr(h);
        RECT cr; GetClientRect(hw, out cr);
        int w = cr.Right, hh = cr.Bottom;
        if (w <= 0 || hh <= 0) return null;
        var bmp = new Bitmap(w, hh, PixelFormat.Format32bppArgb);
        using (var g = Graphics.FromImage(bmp))
        {
            IntPtr hdc = g.GetHdc();
            PrintWindow(hw, hdc, 2); // PW_RENDERFULLCONTENT
            g.ReleaseHdc(hdc);
        }
        bmp.Save(path, ImageFormat.Png);
        // Count non-black pixels to detect an invalid render.
        long nonBlack = 0, total = 0;
        for (int y = 0; y < hh; y += 7)
        {
            for (int x = 0; x < w; x += 7)
            {
                Color c = bmp.GetPixel(x, y);
                total++;
                if (c.R > 8 || c.G > 8 || c.B > 8) nonBlack++;
            }
        }
        bmp.Dispose();
        double ratio = total == 0 ? 0 : (double)nonBlack / total;
        return "{\"path\":\"" + JsonEscape(path) + "\",\"width\":" + w + ",\"height\":" + hh + ",\"nonBlackRatio\":" + ratio.ToString("0.###") + "}";
    }

    public static string ScreensSize()
    {
        return "{\"ok\":true,\"virtual\":{\"x\":" + GetSystemMetrics(SM_XVIRTUALSCREEN) + ",\"y\":" + GetSystemMetrics(SM_YVIRTUALSCREEN) +
            ",\"width\":" + GetSystemMetrics(SM_CXVIRTUALSCREEN) + ",\"height\":" + GetSystemMetrics(SM_CYVIRTUALSCREEN) + "}}";
    }

    public static string Capture(long h, string path, int cropTop, int cropLeft, int cropRight, int cropBottom)
    {
        IntPtr hw = new IntPtr(h);
        if (!IsWindow(hw)) return "{\"ok\":false,\"error\":\"invalid window handle\"}";
        RECT cr; GetClientRect(hw, out cr);
        POINT pt = new POINT(); ClientToScreen(hw, ref pt);
        int cx = pt.X, cy = pt.Y, cw = cr.Right, ch = cr.Bottom;
        if (cw <= 0 || ch <= 0) return "{\"ok\":false,\"error\":\"window has no client area\"}";

        bool fg = BringToFront(h);
        System.Threading.Thread.Sleep(220);

        int x = cx + cropLeft, y = cy + cropTop;
        int w = cw - cropLeft - cropRight, hh = ch - cropTop - cropBottom;
        if (w <= 0 || hh <= 0) return "{\"ok\":false,\"error\":\"crop exceeds client area\"}";

        string mode = "screen";
        var bmp = new Bitmap(w, hh, PixelFormat.Format32bppArgb);
        using (var g = Graphics.FromImage(bmp))
        {
            g.CopyFromScreen(x, y, 0, 0, new Size(w, hh), CopyPixelOperation.SourceCopy);
        }
        if (!fg)
        {
            // Foreground failed: render the window itself instead of the screen region.
            var full = new Bitmap(cw, ch, PixelFormat.Format32bppArgb);
            using (var g2 = Graphics.FromImage(full))
            {
                IntPtr hdc = g2.GetHdc();
                PrintWindow(hw, hdc, 2);
                g2.ReleaseHdc(hdc);
            }
            bmp.Dispose();
            bmp = new Bitmap(w, hh, PixelFormat.Format32bppArgb);
            using (var g3 = Graphics.FromImage(bmp))
            {
                g3.DrawImage(full, new Rectangle(0, 0, w, hh), new Rectangle(cropLeft, cropTop, w, hh), GraphicsUnit.Pixel);
            }
            full.Dispose();
            mode = "printwindow";
        }
        bmp.Save(path, ImageFormat.Png);
        bmp.Dispose();
        return "{\"ok\":true,\"path\":\"" + JsonEscape(path) + "\",\"x\":" + x + ",\"y\":" + y + ",\"width\":" + w + ",\"height\":" + hh +
            ",\"clientX\":" + cx + ",\"clientY\":" + cy + ",\"clientWidth\":" + cw + ",\"clientHeight\":" + ch +
            ",\"foreground\":" + (fg ? "true" : "false") + ",\"mode\":\"" + mode + "\"}";
    }

    public static void ClipSet(string text)
    {
        System.Windows.Forms.Clipboard.SetText(text);
    }

    public static string ClipGet()
    {
        if (!System.Windows.Forms.Clipboard.ContainsText()) return "";
        return System.Windows.Forms.Clipboard.GetText();
    }

    static void MoveCursor(int x, int y)
    {
        int vx = GetSystemMetrics(SM_XVIRTUALSCREEN), vy = GetSystemMetrics(SM_YVIRTUALSCREEN);
        int vw = GetSystemMetrics(SM_CXVIRTUALSCREEN), vh = GetSystemMetrics(SM_CYVIRTUALSCREEN);
        if (vw <= 1) vw = 2;
        if (vh <= 1) vh = 2;
        int nx = (int)Math.Round((x - vx) * 65535.0 / (vw - 1));
        int ny = (int)Math.Round((y - vy) * 65535.0 / (vh - 1));
        INPUT[] a = new INPUT[1];
        a[0].type = INPUT_MOUSE;
        a[0].U.mi.dx = nx; a[0].U.mi.dy = ny;
        a[0].U.mi.dwFlags = (int)(MOUSEEVENTF_MOVE | MOUSEEVENTF_ABSOLUTE | MOUSEEVENTF_VIRTUALDESK);
        SendInput(1, a, Marshal.SizeOf(typeof(INPUT)));
    }

    // 按下/抬起事件必须自带绝对坐标，只靠先前的 MOVE 事件在部分环境下不会生效
    static void MouseButtonAt(int x, int y, string button, bool down)
    {
        int vx = GetSystemMetrics(SM_XVIRTUALSCREEN), vy = GetSystemMetrics(SM_YVIRTUALSCREEN);
        int vw = GetSystemMetrics(SM_CXVIRTUALSCREEN), vh = GetSystemMetrics(SM_CYVIRTUALSCREEN);
        if (vw <= 1) vw = 2;
        if (vh <= 1) vh = 2;
        int nx = (int)Math.Round((x - vx) * 65535.0 / (vw - 1));
        int ny = (int)Math.Round((y - vy) * 65535.0 / (vh - 1));
        uint f = 0;
        switch (button)
        {
            case "right": f = down ? MOUSEEVENTF_RIGHTDOWN : MOUSEEVENTF_RIGHTUP; break;
            case "middle": f = down ? MOUSEEVENTF_MIDDLEDOWN : MOUSEEVENTF_MIDDLEUP; break;
            default: f = down ? MOUSEEVENTF_LEFTDOWN : MOUSEEVENTF_LEFTUP; break;
        }
        INPUT[] a = new INPUT[1];
        a[0].type = INPUT_MOUSE;
        a[0].U.mi.dx = nx;
        a[0].U.mi.dy = ny;
        a[0].U.mi.dwFlags = (int)(f | MOUSEEVENTF_ABSOLUTE | MOUSEEVENTF_VIRTUALDESK);
        SendInput(1, a, Marshal.SizeOf(typeof(INPUT)));
    }

    public static void Click(int x, int y, string button, int clicks)
    {
        MoveCursor(x, y);
        System.Threading.Thread.Sleep(90);
        for (int i = 0; i < Math.Max(1, clicks); i++)
        {
            MouseButtonAt(x, y, button, true);
            System.Threading.Thread.Sleep(90);
            MouseButtonAt(x, y, button, false);
            System.Threading.Thread.Sleep(90);
        }
    }

    public static void Move(int x, int y) { MoveCursor(x, y); }

    public static void Drag(int x, int y, int x2, int y2, int durationMs)
    {
        MoveCursor(x, y);
        System.Threading.Thread.Sleep(80);
        MouseButtonAt(x, y, "left", true);
        int steps = Math.Max(8, Math.Min(60, durationMs / 12));
        for (int i = 1; i <= steps; i++)
        {
            int cx = x + (int)((x2 - x) * (double)i / steps);
            int cy = y + (int)((y2 - y) * (double)i / steps);
            MoveCursor(cx, cy);
            System.Threading.Thread.Sleep(Math.Max(1, durationMs / steps));
        }
        System.Threading.Thread.Sleep(80);
        MouseButtonAt(x2, y2, "left", false);
    }

    public static void Scroll(int x, int y, int delta)
    {
        MoveCursor(x, y);
        System.Threading.Thread.Sleep(40);
        INPUT[] a = new INPUT[1];
        a[0].type = INPUT_MOUSE;
        a[0].U.mi.mouseData = delta;
        a[0].U.mi.dwFlags = (int)MOUSEEVENTF_WHEEL;
        SendInput(1, a, Marshal.SizeOf(typeof(INPUT)));
    }

    static short VkFor(string k)
    {
        k = k.ToLowerInvariant();
        if (k.Length == 1)
        {
            char c = k[0];
            if (c >= 'a' && c <= 'z') return (short)(0x41 + (c - 'a'));
            if (c >= '0' && c <= '9') return (short)(0x30 + (c - '0'));
            switch (c)
            {
                case ',': return 0xBC; case '.': return 0xBE; case '/': return 0xBF;
                case ';': return 0xBA; case '\'': return 0xDE; case '[': return 0xDB;
                case ']': return 0xDD; case '\\': return 0xDC; case '-': return 0xBD;
                case '=': return 0xBB; case '`': return 0xC0; case ' ': return 0x20;
            }
        }
        switch (k)
        {
            case "enter": return 0x0D; case "tab": return 0x09; case "esc": case "escape": return 0x1B;
            case "space": return 0x20; case "backspace": case "back": return 0x08; case "delete": case "del": return 0x2E;
            case "insert": return 0x2D; case "home": return 0x24; case "end": return 0x23;
            case "pageup": case "pgup": return 0x21; case "pagedown": case "pgdn": return 0x22;
            case "up": return 0x26; case "down": return 0x28; case "left": return 0x25; case "right": return 0x27;
            case "ctrl": case "control": return 0x11; case "shift": return 0x10; case "alt": return 0x12;
            case "win": case "lwin": case "meta": return 0x5B; case "capslock": return 0x14;
            case "printscreen": return 0x2C; case "pause": return 0x13; case "menu": case "apps": return 0x5D;
            case "f1": return 0x70; case "f2": return 0x71; case "f3": return 0x72; case "f4": return 0x73;
            case "f5": return 0x74; case "f6": return 0x75; case "f7": return 0x76; case "f8": return 0x77;
            case "f9": return 0x78; case "f10": return 0x79; case "f11": return 0x7A; case "f12": return 0x7B;
            case "numlock": return 0x90; case "scrolllock": return 0x91;
        }
        return 0;
    }

    // 扩展键（Win、方向键、编辑键、小键盘等）必须带 EXTENDEDKEY 标志，否则远控端收到的是普通键
    static bool IsExtended(short vk)
    {
        switch (vk)
        {
            case 0x5B: case 0x5C: case 0x2D: case 0x2E: case 0x24: case 0x23:
            case 0x21: case 0x22: case 0x25: case 0x26: case 0x27: case 0x28:
            case 0x90: case 0x6F: case 0x2C: case 0xA3: case 0xA5:
                return true;
            default:
                return false;
        }
    }

    // 以扫描码发送按键：依赖原始输入的远控客户端只认真实扫描码，纯虚拟键码会被忽略
    static void KeyInput(short vk, bool up)
    {
        INPUT[] a = new INPUT[1];
        a[0].type = INPUT_KEYBOARD;
        a[0].U.ki.wVk = 0;
        a[0].U.ki.wScan = (short)MapVirtualKey((uint)vk, 0);
        int flags = up ? (int)(KEYEVENTF_SCANCODE | KEYEVENTF_KEYUP) : (int)KEYEVENTF_SCANCODE;
        if (IsExtended(vk)) flags |= (int)KEYEVENTF_EXTENDEDKEY;
        a[0].U.ki.dwFlags = flags;
        SendInput(1, a, Marshal.SizeOf(typeof(INPUT)));
    }

    public static string SendKeyCombo(string combo)
    {
        var parts = combo.Split('+');
        var vks = new List<short>();
        foreach (var raw in parts)
        {
            var k = raw.Trim();
            if (k.Length == 0) continue;
            var vk = VkFor(k);
            if (vk == 0) return "{\"ok\":false,\"error\":\"unknown key: " + JsonEscape(k) + "\"}";
            vks.Add(vk);
        }
        if (vks.Count == 0) return "{\"ok\":false,\"error\":\"empty key combo\"}";
        foreach (var vk in vks) { KeyInput(vk, false); System.Threading.Thread.Sleep(15); }
        for (int j = vks.Count - 1; j >= 0; j--) { KeyInput(vks[j], true); System.Threading.Thread.Sleep(15); }
        return "{\"ok\":true}";
    }

    public static void SendUnicodeText(string text)
    {
        foreach (char c in text)
        {
            INPUT[] down = new INPUT[1];
            down[0].type = INPUT_KEYBOARD;
            down[0].U.ki.wVk = 0;
            down[0].U.ki.wScan = (short)c;
            down[0].U.ki.dwFlags = (int)KEYEVENTF_UNICODE;
            SendInput(1, down, Marshal.SizeOf(typeof(INPUT)));
            INPUT[] up = new INPUT[1];
            up[0].type = INPUT_KEYBOARD;
            up[0].U.ki.wVk = 0;
            up[0].U.ki.wScan = (short)c;
            up[0].U.ki.dwFlags = (int)(KEYEVENTF_UNICODE | KEYEVENTF_KEYUP);
            SendInput(1, up, Marshal.SizeOf(typeof(INPUT)));
            System.Threading.Thread.Sleep(8);
        }
    }
}
'@

Add-Type -TypeDefinition $cs -ReferencedAssemblies 'System.Drawing','System.Windows.Forms' -ErrorAction Stop

function Write-Json($obj) {
  $json = $obj | ConvertTo-Json -Compress -Depth 6
  [Console]::Out.WriteLine($json)
}

try {
  if ($Hwnd -ne 0 -and @('click','move','drag','scroll','type','key') -contains $Action) {
    [TodeskWin]::BringToFront($Hwnd) | Out-Null
    Start-Sleep -Milliseconds 150
  }
  switch ($Action) {
    'listwindows' {
      $rows = [TodeskWin]::List() | ForEach-Object {
        $f = $_ -split '\|', 6
        [pscustomobject]@{ hwnd = [long]$f[0]; pid = [int]$f[1]; visible = ($f[2] -eq 'True'); class = $f[3]; title = $f[4]; rect = $f[5] }
      }
      Write-Json @{ ok = $true; windows = @($rows) }
    }
    'findwindow' {
      $rows = [TodeskWin]::List() | ForEach-Object {
        $f = $_ -split '\|', 6
        if (($Class -eq '' -or $f[3] -like "*$Class*") -and ($Title -eq '' -or $f[4] -like "*$Title*")) {
          [pscustomobject]@{ hwnd = [long]$f[0]; pid = [int]$f[1]; visible = ($f[2] -eq 'True'); class = $f[3]; title = $f[4]; rect = $f[5] }
        }
      }
      Write-Json @{ ok = $true; windows = @($rows) }
    }
    'windowinfo' {
      [Console]::Out.WriteLine([TodeskWin]::WindowInfo($Hwnd))
    }
    'foreground' {
      [TodeskWin]::BringToFront($Hwnd); Start-Sleep -Milliseconds 150
      [Console]::Out.WriteLine([TodeskWin]::WindowInfo($Hwnd))
    }
    'screensize' {
      [Console]::Out.WriteLine([TodeskWin]::ScreensSize())
    }
    'capture' {
      if ($Out -eq '') { throw '-Out is required for capture' }
      $dir = Split-Path -Parent $Out
      if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
      [Console]::Out.WriteLine([TodeskWin]::Capture($Hwnd, $Out, $CropTop, $CropLeft, $CropRight, $CropBottom))
    }
    'click' {
      [TodeskWin]::Click($X, $Y, $Button, $Clicks)
      Write-Json @{ ok = $true; x = $X; y = $Y; button = $Button }
    }
    'move' {
      [TodeskWin]::Move($X, $Y)
      Write-Json @{ ok = $true; x = $X; y = $Y }
    }
    'drag' {
      [TodeskWin]::Drag($X, $Y, $X2, $Y2, $Duration)
      Write-Json @{ ok = $true; from = @{ x = $X; y = $Y }; to = @{ x = $X2; y = $Y2 } }
    }
    'scroll' {
      $d = $Delta
      if ($d -eq 0) { $d = 120 }
      [TodeskWin]::Scroll($X, $Y, $d)
      Write-Json @{ ok = $true; delta = $d }
    }
    'type' {
      [TodeskWin]::SendUnicodeText($Text)
      Write-Json @{ ok = $true; length = $Text.Length }
    }
    'key' {
      [Console]::Out.WriteLine([TodeskWin]::SendKeyCombo($Keys))
    }
    'clipboard' {
      if ($ClipAction -eq 'set') { [TodeskWin]::ClipSet($Text); Write-Json @{ ok = $true; length = $Text.Length } }
      else { $v = [TodeskWin]::ClipGet(); Write-Json @{ ok = $true; text = $v } }
    }
    'close' {
      $sent = [TodeskWin]::PostMessage([IntPtr]$Hwnd, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero)
      Write-Json @{ ok = [bool]$sent; hwnd = $Hwnd }
    }
    default { throw "unknown action: $Action" }
  }
} catch {
  [Console]::Out.WriteLine((ConvertTo-Json -Compress -Depth 4 @{ ok = $false; error = $_.Exception.Message }))
  exit 1
}
