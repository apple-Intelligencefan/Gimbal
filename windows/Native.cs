using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;

namespace Gimbal {
    /// <summary>The parts of Windows that .NET has no names for.</summary>
    static class Native {
        [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
        [StructLayout(LayoutKind.Sequential)] public struct RECT {
            public int Left, Top, Right, Bottom;
            public int Width => Right - Left;
            public int Height => Bottom - Top;
        }
        [StructLayout(LayoutKind.Sequential)] public struct KBDLLHOOKSTRUCT { public uint vkCode, scanCode, flags, time; public IntPtr dwExtraInfo; }
        [StructLayout(LayoutKind.Sequential)] public struct MSLLHOOKSTRUCT { public POINT pt; public uint mouseData, flags, time; public IntPtr dwExtraInfo; }
        [StructLayout(LayoutKind.Sequential)] public struct KEYBDINPUT { public ushort wVk, wScan; public uint dwFlags, time; public IntPtr dwExtraInfo; }
        [StructLayout(LayoutKind.Sequential)] public struct MOUSEINPUT { public int dx, dy; public uint mouseData, dwFlags, time; public IntPtr dwExtraInfo; }
        [StructLayout(LayoutKind.Explicit)] public struct INPUTUNION { [FieldOffset(0)] public MOUSEINPUT mi; [FieldOffset(0)] public KEYBDINPUT ki; }
        [StructLayout(LayoutKind.Sequential)] public struct INPUT { public uint type; public INPUTUNION u; }
        [StructLayout(LayoutKind.Sequential)] public struct RAWINPUTDEVICE { public ushort usUsagePage, usUsage; public uint dwFlags; public IntPtr hwndTarget; }
        [StructLayout(LayoutKind.Sequential)] public struct RAWINPUTDEVICELIST { public IntPtr hDevice; public uint dwType; }
        [StructLayout(LayoutKind.Sequential)] public struct RAWINPUTHEADER { public uint dwType, dwSize; public IntPtr hDevice, wParam; }
        [StructLayout(LayoutKind.Sequential)] public struct MONITORINFO { public int cbSize; public RECT rcMonitor, rcWork; public uint dwFlags; }
        [StructLayout(LayoutKind.Sequential)] public struct WINDOWPLACEMENT { public int length, flags, showCmd; public POINT min, max; public RECT normal; }
        [StructLayout(LayoutKind.Sequential)] public struct APPBARDATA { public int cbSize; public IntPtr hWnd; public uint uCallbackMessage, uEdge; public RECT rc; public IntPtr lParam; }
        [StructLayout(LayoutKind.Sequential)] public struct MEMORYSTATUSEX {
            public uint dwLength, dwMemoryLoad; public ulong ullTotalPhys, ullAvailPhys, ullTotalPageFile, ullAvailPageFile, ullTotalVirtual, ullAvailVirtual, ullAvailExtendedVirtual;
        }

        public delegate IntPtr HookProc(int code, IntPtr wParam, IntPtr lParam);
        public delegate bool EnumProc(IntPtr window, IntPtr data);
        public delegate void WinEventProc(IntPtr hook, uint what, IntPtr window, int obj, int child, uint thread, uint time);

        [DllImport("user32", SetLastError = true)] public static extern IntPtr SetWindowsHookEx(int id, HookProc proc, IntPtr module, uint thread);
        [DllImport("user32")] public static extern bool UnhookWindowsHookEx(IntPtr hook);
        [DllImport("user32")] public static extern IntPtr CallNextHookEx(IntPtr hook, int code, IntPtr wParam, IntPtr lParam);
        [DllImport("kernel32", CharSet = CharSet.Unicode)] public static extern IntPtr GetModuleHandle(string name);
        [DllImport("user32", SetLastError = true)] public static extern uint SendInput(uint count, INPUT[] inputs, int size);
        [DllImport("user32")] public static extern short GetAsyncKeyState(int key);
        [DllImport("user32")] public static extern short GetKeyState(int key);
        [DllImport("user32", SetLastError = true)] public static extern bool RegisterRawInputDevices(RAWINPUTDEVICE[] devices, uint count, uint size);
        [DllImport("user32")] public static extern uint GetRawInputData(IntPtr raw, uint command, IntPtr data, ref uint size, uint header);
        [DllImport("user32")] public static extern uint GetRawInputDeviceList([Out] RAWINPUTDEVICELIST[] list, ref uint count, uint size);
        [DllImport("user32", CharSet = CharSet.Unicode)] public static extern uint GetRawInputDeviceInfo(IntPtr device, uint command, IntPtr data, ref uint size);
        [DllImport("hid")] public static extern int HidP_GetCaps(IntPtr preparsed, byte[] caps);
        [DllImport("hid")] public static extern int HidP_GetValueCaps(int type, byte[] caps, ref ushort length, IntPtr preparsed);
        [DllImport("hid")] public static extern int HidP_GetUsageValue(int type, ushort page, ushort link, ushort usage, out uint value, IntPtr preparsed, byte[] report, uint length);
        [DllImport("hid")] public static extern int HidP_GetUsages(int type, ushort page, ushort link, [Out] ushort[] usages, ref uint count, IntPtr preparsed, byte[] report, uint length);
        [DllImport("user32")] public static extern bool GetCursorPos(out POINT p);
        [DllImport("user32")] public static extern bool SetCursorPos(int x, int y);
        [DllImport("user32")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32")] public static extern bool SetForegroundWindow(IntPtr window);
        [DllImport("user32")] public static extern IntPtr GetShellWindow();
        [DllImport("user32")] public static extern IntPtr GetDesktopWindow();
        [DllImport("user32")] public static extern uint GetWindowThreadProcessId(IntPtr window, out uint process);
        [DllImport("user32")] public static extern bool GetWindowRect(IntPtr window, out RECT rect);
        [DllImport("user32", SetLastError = true)] public static extern bool SetWindowPos(IntPtr window, IntPtr after, int x, int y, int w, int h, uint flags);
        [DllImport("user32")] public static extern bool ShowWindow(IntPtr window, int how);
        [DllImport("user32")] public static extern bool ShowWindowAsync(IntPtr window, int how);
        [DllImport("user32")] public static extern bool IsWindowVisible(IntPtr window);
        [DllImport("user32")] public static extern bool IsWindow(IntPtr window);
        [DllImport("user32")] public static extern bool IsIconic(IntPtr window);
        [DllImport("user32")] public static extern bool IsZoomed(IntPtr window);
        [DllImport("user32")] public static extern bool EnumWindows(EnumProc proc, IntPtr data);
        [DllImport("user32", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr window, StringBuilder text, int max);
        [DllImport("user32", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr window, StringBuilder text, int max);
        [DllImport("user32")] public static extern IntPtr GetWindow(IntPtr window, uint how);
        [DllImport("user32", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string cls, string name);
        [DllImport("user32", CharSet = CharSet.Unicode)] public static extern IntPtr SendMessage(IntPtr window, uint message, IntPtr w, IntPtr l);
        [DllImport("user32", CharSet = CharSet.Unicode)] public static extern bool PostMessage(IntPtr window, uint message, IntPtr w, IntPtr l);
        [DllImport("user32", EntryPoint = "GetWindowLongPtrW")] static extern IntPtr GetLong64(IntPtr window, int index);
        [DllImport("user32", EntryPoint = "GetWindowLongW")] static extern int GetLong32(IntPtr window, int index);
        [DllImport("user32", EntryPoint = "SetWindowLongPtrW")] static extern IntPtr SetLong64(IntPtr window, int index, IntPtr value);
        [DllImport("user32", EntryPoint = "SetWindowLongW")] static extern int SetLong32(IntPtr window, int index, int value);
        [DllImport("user32")] public static extern IntPtr MonitorFromWindow(IntPtr window, uint how);
        [DllImport("user32", CharSet = CharSet.Unicode)] public static extern bool GetMonitorInfo(IntPtr monitor, ref MONITORINFO info);
        [DllImport("user32", SetLastError = true)] public static extern bool RegisterHotKey(IntPtr window, int id, uint modifiers, uint key);
        [DllImport("user32")] public static extern bool UnregisterHotKey(IntPtr window, int id);
        [DllImport("user32")] public static extern bool AddClipboardFormatListener(IntPtr window);
        [DllImport("user32")] public static extern bool RemoveClipboardFormatListener(IntPtr window);
        [DllImport("user32")] public static extern IntPtr GetClipboardOwner();
        [DllImport("user32")] public static extern bool LockWorkStation();
        [DllImport("user32", CharSet = CharSet.Unicode, SetLastError = true)] public static extern bool SystemParametersInfo(uint action, uint param, string text, uint flags);
        [DllImport("user32")] public static extern IntPtr SetWinEventHook(uint first, uint last, IntPtr module, WinEventProc proc, uint process, uint thread, uint flags);
        [DllImport("user32")] public static extern bool UnhookWinEvent(IntPtr hook);
        [DllImport("user32")] public static extern bool DestroyIcon(IntPtr icon);
        [DllImport("shell32")] public static extern IntPtr SHAppBarMessage(uint message, ref APPBARDATA data);
        [DllImport("dwmapi")] public static extern int DwmSetWindowAttribute(IntPtr window, int attribute, ref int value, int size);
        [DllImport("dwmapi")] public static extern int DwmGetWindowAttribute(IntPtr window, int attribute, out RECT value, int size);
        [DllImport("dwmapi", EntryPoint = "DwmGetWindowAttribute")] public static extern int DwmGetWindowInt(IntPtr window, int attribute, out int value, int size);
        [DllImport("kernel32")] public static extern bool GlobalMemoryStatusEx(ref MEMORYSTATUSEX status);
        [DllImport("kernel32")] public static extern bool GetSystemTimes(out long idle, out long kernel, out long user);
        [DllImport("kernel32")] public static extern uint SetThreadExecutionState(uint flags);
        [DllImport("kernel32")] public static extern bool SetProcessWorkingSetSize(IntPtr process, IntPtr min, IntPtr max);
        [DllImport("kernel32", SetLastError = true)] public static extern IntPtr OpenProcess(uint access, bool inherit, uint id);
        [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] public static extern bool QueryFullProcessImageName(IntPtr process, uint flags, StringBuilder text, ref uint size);
        [DllImport("kernel32")] public static extern bool CloseHandle(IntPtr handle);

        public static long Style(IntPtr w, int index) => IntPtr.Size == 8 ? GetLong64(w, index).ToInt64() : GetLong32(w, index);
        public static void Style(IntPtr w, int index, long value) { if (IntPtr.Size == 8) SetLong64(w, index, new IntPtr(value)); else SetLong32(w, index, (int)value); }

        public static string Title(IntPtr window) { var s = new StringBuilder(300); GetWindowText(window, s, 300); return s.ToString(); }
        public static string Class(IntPtr window) { var s = new StringBuilder(200); GetClassName(window, s, 200); return s.ToString(); }

        /// <summary>The program a window belongs to, or "" when Windows does not say.</summary>
        public static string Program(IntPtr window) {
            GetWindowThreadProcessId(window, out var id);
            if (id == 0) return "";
            var p = OpenProcess(0x1000, false, id);
            if (p == IntPtr.Zero) return "";
            try {
                var s = new StringBuilder(1024);
                uint n = 1024;
                return QueryFullProcessImageName(p, 0, s, ref n) ? s.ToString() : "";
            } finally { CloseHandle(p); }
        }

        /// <summary>The windows a person would call a window: visible, with a name, not a helper.</summary>
        static readonly uint Me = (uint)Process.GetCurrentProcess().Id;
        public static List<IntPtr> Windows() {
            var list = new List<IntPtr>();
            var shell = GetShellWindow();
            var me = Me;
            EnumWindows((w, _) => {
                if (w == shell || !IsWindowVisible(w)) return true;
                GetWindowThreadProcessId(w, out var owner);
                if (owner == me) return true;
                var ex = Style(w, -20);
                if ((ex & 0x80) != 0 && (ex & 0x40000) == 0) return true;
                if (GetWindow(w, 4) != IntPtr.Zero && (ex & 0x40000) == 0) return true;
                if (DwmGetWindowInt(w, 14, out var cloaked, 4) == 0 && cloaked != 0) return true;
                if (Title(w) == "") return true;
                list.Add(w);
                return true;
            }, IntPtr.Zero);
            return list;
        }

        /// <summary>A window that never takes the focus and does not show up in Alt Tab.</summary>
        public static void Quiet(IntPtr window, bool clickThrough) {
            var ex = Style(window, -20) | 0x80 | 0x08000000;
            if (clickThrough) ex |= 0x20;
            Style(window, -20, ex);
        }

        public static void Dark(IntPtr window) {
            int on = Look.Light ? 0 : 1;
            DwmSetWindowAttribute(window, 20, ref on, 4);
            int color = Look.Ink.R | Look.Ink.G << 8 | Look.Ink.B << 16;
            DwmSetWindowAttribute(window, 35, ref color, 4);
        }
    }

    /// <summary>Presses keys. Marked, so Gimbal's own key watcher leaves them alone.</summary>
    static class Keys {
        public static readonly IntPtr Mark = new IntPtr(0x61B4);
        static readonly Dictionary<string, int> names = new Dictionary<string, int> {
            ["ctrl"] = 0x11, ["shift"] = 0x10, ["alt"] = 0x12, ["win"] = 0x5B,
            ["enter"] = 0x0D, ["esc"] = 0x1B, ["tab"] = 0x09, ["space"] = 0x20, ["back"] = 0x08, ["delete"] = 0x2E, ["insert"] = 0x2D,
            ["left"] = 0x25, ["up"] = 0x26, ["right"] = 0x27, ["down"] = 0x28, ["home"] = 0x24, ["end"] = 0x23, ["pageup"] = 0x21, ["pagedown"] = 0x22,
            ["print"] = 0x2C, ["."] = 0xBE, [","] = 0xBC, ["+"] = 0xBB, ["="] = 0xBB, ["-"] = 0xBD, ["/"] = 0xBF, ["`"] = 0xC0, [";"] = 0xBA, ["["] = 0xDB, ["]"] = 0xDD, ["\\"] = 0xDC, ["'"] = 0xDE,
            ["next"] = 0xB0, ["previous"] = 0xB1, ["stop"] = 0xB2, ["play"] = 0xB3, ["mute"] = 0xAD, ["quieter"] = 0xAE, ["louder"] = 0xAF,
        };

        /// <summary>The key codes of "ctrl+shift+v", or null when it makes no sense.</summary>
        public static List<int> Codes(string combo) {
            if (string.IsNullOrWhiteSpace(combo)) return null;
            var list = new List<int>();
            var text = combo.Trim().ToLowerInvariant();
            var parts = text.EndsWith("++") ? new List<string>(text.Substring(0, text.Length - 2).Split('+')) { "+" } : new List<string>(text.Split('+'));
            foreach (var raw in parts) {
                var p = raw.Trim();
                if (names.TryGetValue(p, out var code)) list.Add(code);
                else if (p.Length == 1 && (p[0] >= 'a' && p[0] <= 'z' || p[0] >= '0' && p[0] <= '9')) list.Add(char.ToUpperInvariant(p[0]));
                else if (p.Length <= 3 && p.StartsWith("f") && int.TryParse(p.Substring(1), out var f) && f >= 1 && f <= 24) list.Add(0x6F + f);
                else return null;
            }
            return list.Count == 0 ? null : list;
        }

        /// <summary>The word for a key code, or null when a shortcut cannot use it.</summary>
        public static string Name(int code) {
            if (code >= 0x41 && code <= 0x5A || code >= 0x30 && code <= 0x39) return ((char)code).ToString().ToLowerInvariant();
            if (code >= 0x70 && code <= 0x87) return "f" + (code - 0x6F);
            foreach (var n in names) if (n.Value == code && n.Key != "ctrl" && n.Key != "shift" && n.Key != "alt" && n.Key != "win") return n.Key == "+" ? "=" : n.Key;
            return null;
        }

        public static string Pretty(string combo) {
            if (string.IsNullOrEmpty(combo)) return "None";
            var words = combo.Split('+');
            for (var i = 0; i < words.Length; i++) words[i] = words[i].Length == 0 ? "+" : char.ToUpperInvariant(words[i][0]) + words[i].Substring(1);
            return string.Join(" + ", words);
        }

        static bool Extended(int vk) => vk >= 0x21 && vk <= 0x28 || vk == 0x2D || vk == 0x2E || vk == 0x5B || vk == 0x5C || vk == 0xA3 || vk == 0xA5 || vk >= 0xAD && vk <= 0xB3;

        static Native.INPUT Key(int vk, bool up) => new Native.INPUT {
            type = 1, u = new Native.INPUTUNION { ki = new Native.KEYBDINPUT { wVk = (ushort)vk, dwFlags = (up ? 2u : 0u) | (Extended(vk) ? 1u : 0u), dwExtraInfo = Mark } },
        };

        static void Send(List<Native.INPUT> list) {
            if (list.Count > 0) Native.SendInput((uint)list.Count, list.ToArray(), Marshal.SizeOf(typeof(Native.INPUT)));
        }

        static readonly int[] sides = { 0xA0, 0xA1, 0xA2, 0xA3, 0xA4, 0xA5, 0x5B, 0x5C };

        /// <summary>Keys that are held for the pad are let go first and pressed again after, so Right Ctrl does not turn Alt Left into something else.</summary>
        public static void Press(string combo) {
            var codes = Codes(combo);
            if (codes == null) return;
            Around(list => {
                foreach (var c in codes) list.Add(Key(c, false));
                for (var i = codes.Count - 1; i >= 0; i--) list.Add(Key(codes[i], true));
            });
        }

        public static void Type(string text) {
            Around(list => {
                foreach (var c in text) {
                    if (c == '\r') continue;
                    if (c == '\n') { list.Add(Key(0x0D, false)); list.Add(Key(0x0D, true)); continue; }
                    foreach (var up in new[] { 0u, 2u })
                        list.Add(new Native.INPUT { type = 1, u = new Native.INPUTUNION { ki = new Native.KEYBDINPUT { wScan = c, dwFlags = 4 | up, dwExtraInfo = Mark } } });
                }
            });
        }

        static void Around(Action<List<Native.INPUT>> fill) {
            var list = new List<Native.INPUT>();
            var held = new List<int>();
            foreach (var s in sides) if ((Native.GetAsyncKeyState(s) & 0x8000) != 0) held.Add(s);
            // Letting Alt or Windows go by itself would open a menu. An unused key in between stops that.
            if (held.Exists(h => h >= 0xA4)) { list.Add(Key(0xE8, false)); list.Add(Key(0xE8, true)); }
            foreach (var h in held) list.Add(Key(h, true));
            fill(list);
            foreach (var h in held) list.Add(Key(h, false));
            if (held.Exists(h => h >= 0xA4)) { list.Add(Key(0xE8, false)); list.Add(Key(0xE8, true)); }
            Send(list);
        }

        public static void Down(int vk) => Send(new List<Native.INPUT> { Key(vk, false) });
        public static void Up(int vk) => Send(new List<Native.INPUT> { Key(vk, true) });

        public static void Scroll(int amount) => Send(new List<Native.INPUT> {
            new Native.INPUT { type = 0, u = new Native.INPUTUNION { mi = new Native.MOUSEINPUT { mouseData = unchecked((uint)amount), dwFlags = 0x0800, dwExtraInfo = Mark } } },
        });
    }
}
