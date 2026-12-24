using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace Gimbal {
    struct Finger { public int Id; public double X, Y; }

    /// <summary>Reads where the fingers are on a precision touchpad. Listens only while the pad is open.</summary>
    sealed class TouchReader {
        const uint Hid = 2, Preparsed = 0x20000005, InfoSize = 0x2000000b;

        /// <summary>How one kind of touchpad writes down its fingers.</summary>
        sealed class Shape {
            public IntPtr Data;
            public List<ushort> Links = new List<ushort>();
            public double MinX, MaxX, MinY, MaxY, Wide = 1.6;
        }

        readonly IntPtr window;
        readonly Dictionary<IntPtr, Shape> known = new Dictionary<IntPtr, Shape>();
        readonly List<Finger> gathered = new List<Finger>();
        int expected;
        public bool On { get; private set; }
        public double Aspect { get; private set; } = 1.6;
        /// <summary>The fingers of one moment. The y axis points up.</summary>
        public Action<List<Finger>> Frame;

        public TouchReader(IntPtr window) { this.window = window; }

        public static bool Present {
            get {
                uint n = 0, size = (uint)Marshal.SizeOf(typeof(Native.RAWINPUTDEVICELIST));
                Native.GetRawInputDeviceList(null, ref n, size);
                if (n == 0) return false;
                var list = new Native.RAWINPUTDEVICELIST[n];
                if (Native.GetRawInputDeviceList(list, ref n, size) == uint.MaxValue) return false;
                foreach (var d in list) {
                    if (d.dwType != Hid) continue;
                    // RID_DEVICE_INFO for a HID: size, type, vendor, product, version, usage page, usage.
                    uint bytes = 32;
                    var p = Marshal.AllocHGlobal(32);
                    try {
                        Marshal.WriteInt32(p, 32);
                        if ((int)Native.GetRawInputDeviceInfo(d.hDevice, InfoSize, p, ref bytes) > 0 && Marshal.ReadInt16(p, 20) == 0x0D && Marshal.ReadInt16(p, 22) == 0x05) return true;
                    } finally { Marshal.FreeHGlobal(p); }
                }
                return false;
            }
        }

        public void Start() {
            if (On) return;
            On = Native.RegisterRawInputDevices(new[] { new Native.RAWINPUTDEVICE { usUsagePage = 0x0D, usUsage = 0x05, dwFlags = 0x100, hwndTarget = window } }, 1, (uint)Marshal.SizeOf(typeof(Native.RAWINPUTDEVICE)));
            gathered.Clear();
            expected = 0;
        }

        public void Stop() {
            if (!On) return;
            On = false;
            Native.RegisterRawInputDevices(new[] { new Native.RAWINPUTDEVICE { usUsagePage = 0x0D, usUsage = 0x05, dwFlags = 1, hwndTarget = IntPtr.Zero } }, 1, (uint)Marshal.SizeOf(typeof(Native.RAWINPUTDEVICE)));
        }

        /// <summary>One WM_INPUT message that belongs to a touchpad.</summary>
        public void Read(IntPtr header, byte[] all, int from) {
            var h = Marshal.PtrToStructure<Native.RAWINPUTHEADER>(header);
            if (h.dwType != Hid || all.Length < from + 8) return;
            var shape = Known(h.hDevice);
            if (shape == null) return;
            int size = BitConverter.ToInt32(all, from), count = BitConverter.ToInt32(all, from + 4);
            for (var i = 0; i < count && size > 0 && from + 8 + (i + 1) * size <= all.Length; i++) {
                var report = new byte[size];
                Buffer.BlockCopy(all, from + 8 + i * size, report, 0, size);
                Report(shape, report);
            }
        }

        void Report(Shape s, byte[] report) {
            uint length = (uint)report.Length;
            if (Native.HidP_GetUsageValue(0, 0x0D, 0, 0x54, out var total, s.Data, report, length) != 0x110000) return;
            // With many fingers a touchpad spreads them over a few reports. Only the first one says how many there are.
            if (total > 0) { gathered.Clear(); expected = (int)total; }
            var usages = new ushort[16];
            foreach (var link in s.Links) {
                if (gathered.Count >= expected && expected > 0) break;
                if (Native.HidP_GetUsageValue(0, 0x0D, link, 0x51, out var id, s.Data, report, length) != 0x110000) continue;
                if (Native.HidP_GetUsageValue(0, 1, link, 0x30, out var x, s.Data, report, length) != 0x110000) continue;
                if (Native.HidP_GetUsageValue(0, 1, link, 0x31, out var y, s.Data, report, length) != 0x110000) continue;
                uint n = 16;
                var touching = false;
                if (Native.HidP_GetUsages(0, 0x0D, link, usages, ref n, s.Data, report, length) == 0x110000)
                    for (var k = 0; k < n && k < usages.Length; k++) if (usages[k] == 0x42) touching = true;
                gathered.Add(new Finger { Id = touching ? (int)id : -1, X = (x - s.MinX) / (s.MaxX - s.MinX), Y = 1 - (y - s.MinY) / (s.MaxY - s.MinY) });
            }
            if (gathered.Count < expected) return;
            Aspect = s.Wide;
            Frame?.Invoke(gathered.FindAll(f => f.Id >= 0));
            gathered.Clear();
            expected = 0;
        }

        Shape Known(IntPtr device) {
            if (known.TryGetValue(device, out var old)) return old;
            Shape s = null;
            uint size = 0;
            Native.GetRawInputDeviceInfo(device, Preparsed, IntPtr.Zero, ref size);
            if (size > 0) {
                var data = Marshal.AllocHGlobal((int)size);
                if ((int)Native.GetRawInputDeviceInfo(device, Preparsed, data, ref size) > 0) s = Study(data);
                if (s == null) Marshal.FreeHGlobal(data);
            }
            return known[device] = s;
        }

        static Shape Study(IntPtr data) {
            var caps = new byte[64];
            if (Native.HidP_GetCaps(data, caps) != 0x110000) return null;
            var n = BitConverter.ToUInt16(caps, 48);
            if (n == 0) return null;
            var values = new byte[n * 72];
            if (Native.HidP_GetValueCaps(0, values, ref n, data) != 0x110000) return null;
            return Study(values, n, data);
        }

        /// <summary>Finds the fields for the place of each finger. Every one is 72 bytes, see HIDP_VALUE_CAPS.</summary>
        static Shape Study(byte[] v, int n, IntPtr data) {
            var s = new Shape { Data = data };
            double wide = 0, high = 0;
            for (var i = 0; i < n; i++) {
                var o = i * 72;
                int page = BitConverter.ToUInt16(v, o), usage = BitConverter.ToUInt16(v, o + 56);
                var link = BitConverter.ToUInt16(v, o + 6);
                double low = BitConverter.ToInt32(v, o + 40), top = BitConverter.ToInt32(v, o + 44), real = BitConverter.ToInt32(v, o + 52) - BitConverter.ToInt32(v, o + 48);
                if (page != 1 || link == 0 || top <= low) continue;
                if (usage == 0x30) { s.MinX = low; s.MaxX = top; wide = real; if (!s.Links.Contains(link)) s.Links.Add(link); }
                if (usage == 0x31) { s.MinY = low; s.MaxY = top; high = real; }
            }
            if (s.Links.Count == 0 || s.MaxX <= s.MinX || s.MaxY <= s.MinY) return null;
            s.Wide = wide > 0 && high > 0 ? wide / high : (s.MaxX - s.MinX) / (s.MaxY - s.MinY);
            if (s.Wide < 0.8 || s.Wide > 3.5) s.Wide = 1.6;
            return s;
        }

        /// <summary>For the check: a made up description goes in, the found places come out.</summary>
        public static (int fingers, double maxX, double maxY, double wide) Try(byte[] v, int n) {
            var s = Study(v, n, IntPtr.Zero);
            return s == null ? (0, 0, 0, 0) : (s.Links.Count, s.MaxX, s.MaxY, s.Wide);
        }
    }
}
