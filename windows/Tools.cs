using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

namespace Gimbal {
    // ---- Windows into place

    sealed class Snap : IPart {
        public static readonly (string id, string title)[] Places = {
            ("left", "Left Half"), ("right", "Right Half"), ("top", "Top Half"), ("bottom", "Bottom Half"), ("fill", "Fill Screen"), ("center", "Center"),
            ("topLeft", "Top Left"), ("topRight", "Top Right"), ("bottomLeft", "Bottom Left"), ("bottomRight", "Bottom Right"),
            ("third1", "Left Third"), ("third2", "Middle Third"), ("third3", "Right Third"), ("back", "Put It Back"),
        };
        public static Dictionary<string, string> Standard() => new Dictionary<string, string> {
            ["left"] = "ctrl+alt+left", ["right"] = "ctrl+alt+right", ["top"] = "ctrl+alt+up", ["bottom"] = "ctrl+alt+down", ["fill"] = "ctrl+alt+enter", ["center"] = "ctrl+alt+c",
            ["topLeft"] = "ctrl+alt+u", ["topRight"] = "ctrl+alt+i", ["bottomLeft"] = "ctrl+alt+j", ["bottomRight"] = "ctrl+alt+k",
            ["third1"] = "ctrl+alt+1", ["third2"] = "ctrl+alt+2", ["third3"] = "ctrl+alt+3", ["back"] = "ctrl+alt+back",
        };

        readonly List<int> keys = new List<int>();
        /// <summary>Shortcuts that another app already has.</summary>
        public static readonly HashSet<string> Taken = new HashSet<string>();
        static readonly Dictionary<IntPtr, Native.RECT> before = new Dictionary<IntPtr, Native.RECT>();
        string now;

        public void Start() => Apply();
        public void Apply() {
            var all = string.Join("|", Store.Now.Snap.Keys.Select(k => k.Key + k.Value));
            if (all == now) return;
            now = all;
            Forget();
            foreach (var k in Store.Now.Snap.Keys) {
                if (string.IsNullOrEmpty(k.Value)) continue;
                var place = k.Key;
                var id = Hub.Listen(k.Value, () => Move(place));
                if (id == 0) Taken.Add(place); else keys.Add(id);
            }
        }
        void Forget() { foreach (var k in keys) Hub.Forget(k); keys.Clear(); Taken.Clear(); }
        public void Stop() => Forget();

        /// <summary>Where a window goes, in a work area with a gap around it.</summary>
        public static Native.RECT Place(string id, Native.RECT a, Native.RECT now, int gap) {
            int w = a.Width, h = a.Height;
            double x = 0, y = 0, ww = 1, hh = 1;
            switch (id) {
                case "left": ww = 0.5; break;
                case "right": x = ww = 0.5; break;
                case "top": hh = 0.5; break;
                case "bottom": y = hh = 0.5; break;
                case "topLeft": ww = hh = 0.5; break;
                case "topRight": x = ww = hh = 0.5; break;
                case "bottomLeft": y = ww = hh = 0.5; break;
                case "bottomRight": x = y = ww = hh = 0.5; break;
                case "third1": ww = 1 / 3.0; break;
                case "third2": x = ww = 1 / 3.0; break;
                case "third3": x = 2 / 3.0; ww = 1 / 3.0; break;
                case "center":
                    int cw = Math.Min(now.Width, w - 2 * gap), ch = Math.Min(now.Height, h - 2 * gap);
                    return new Native.RECT { Left = a.Left + (w - cw) / 2, Top = a.Top + (h - ch) / 2, Right = a.Left + (w - cw) / 2 + cw, Bottom = a.Top + (h - ch) / 2 + ch };
            }
            // The gap between two windows is as wide as the one along the edge.
            int l = a.Left + (int)Math.Round(w * x) + (x > 0 ? gap / 2 : gap), t = a.Top + (int)Math.Round(h * y) + (y > 0 ? gap / 2 : gap);
            int r = a.Left + (int)Math.Round(w * (x + ww)) - (x + ww < 0.999 ? gap - gap / 2 : gap), b = a.Top + (int)Math.Round(h * (y + hh)) - (y + hh < 0.999 ? gap - gap / 2 : gap);
            return new Native.RECT { Left = l, Top = t, Right = r, Bottom = b };
        }

        public static void Move(string id) {
            var w = Native.GetForegroundWindow();
            if (w == IntPtr.Zero || w == Native.GetShellWindow() || !Native.Windows().Contains(w)) return;
            if (!Native.GetWindowRect(w, out var now)) return;
            if (id == "back") { if (before.TryGetValue(w, out var old)) { before.Remove(w); Glide(w, now, old); } return; }
            if (!before.ContainsKey(w)) { if (before.Count > 60) before.Clear(); before[w] = now; }
            if (Native.IsZoomed(w)) { Native.ShowWindow(w, 9); Native.GetWindowRect(w, out now); }
            var m = new Native.MONITORINFO { cbSize = Marshal.SizeOf(typeof(Native.MONITORINFO)) };
            Native.GetMonitorInfo(Native.MonitorFromWindow(w, 2), ref m);
            var to = Place(id, m.rcWork, now, (int)Store.Now.Snap.Gap);
            // Windows draws an invisible edge around a window. Leave it out, so the gaps are real.
            if (Native.DwmGetWindowAttribute(w, 9, out var seen, 16) == 0 && seen.Width > 0) {
                to.Left -= seen.Left - now.Left; to.Top -= seen.Top - now.Top; to.Right += now.Right - seen.Right; to.Bottom += now.Bottom - seen.Bottom;
            }
            Glide(w, now, to);
        }

        static DispatcherTimer glide;
        static void Glide(IntPtr w, Native.RECT from, Native.RECT to) {
            glide?.Stop();
            void Put(Native.RECT r) => Native.SetWindowPos(w, IntPtr.Zero, r.Left, r.Top, r.Width, r.Height, 0x4014);
            if (!Store.Now.Snap.Glide || !Store.Now.Motion) { Put(to); return; }
            var start = DateTime.UtcNow;
            glide = new DispatcherTimer(DispatcherPriority.Render) { Interval = TimeSpan.FromMilliseconds(8) };
            var mine = glide;
            glide.Tick += (s, e) => {
                var t = Math.Min(1, (DateTime.UtcNow - start).TotalSeconds / 0.17);
                var k = 1 - Math.Pow(1 - t, 3);
                int M(int a, int b) => (int)Math.Round(a + (b - a) * k);
                Put(new Native.RECT { Left = M(from.Left, to.Left), Top = M(from.Top, to.Top), Right = M(from.Right, to.Right), Bottom = M(from.Bottom, to.Bottom) });
                if (t >= 1) mine.Stop();
            };
            glide.Start();
        }
    }

    // ---- Clipboard

    sealed class Clip {
        public string Text, From = "";
        public byte[] Picture;
        public bool Pin;
        public DateTime At = DateTime.Now;
        BitmapSource small;
        public BitmapSource Small() {
            if (small != null || Picture == null) return small;
            var b = new BitmapImage();
            b.BeginInit(); b.CacheOption = BitmapCacheOption.OnLoad; b.DecodePixelHeight = 96; b.StreamSource = new MemoryStream(Picture); b.EndInit(); b.Freeze();
            return small = b;
        }
    }

    sealed class ClipPart : IPart {
        public static readonly List<Clip> All = new List<Clip>();
        static HwndSource ears;
        static ClipWindow window;
        static bool mine;
        static ClipPart live;
        int key;
        string combo;
        static string Disk => Path.Combine(Store.Folder, "clipboard.json");

        public void Start() {
            live = this;
            Load();
            ears = new HwndSource(new HwndSourceParameters("Gimbal clipboard") { ParentWindow = new IntPtr(-3), WindowStyle = 0 });
            ears.AddHook((IntPtr h, int m, IntPtr w, IntPtr l, ref bool done) => { if (m == 0x031D) Ui.After(0.05, Take); return IntPtr.Zero; });
            Native.AddClipboardFormatListener(ears.Handle);
            Apply();
        }
        public void Apply() {
            if (combo != Store.Now.Clips.Key) { Hub.Forget(key); combo = Store.Now.Clips.Key; key = Hub.Listen(combo, () => Show()); }
            Trim();
            if (!Store.Now.Clips.OnDisk) try { File.Delete(Disk); } catch { }
        }
        public void Stop() {
            Hub.Forget(key);
            if (ears != null) { Native.RemoveClipboardFormatListener(ears.Handle); ears.Dispose(); ears = null; }
            window?.Close();
            All.Clear();
            live = null;
        }

        static void Trim() {
            var keep = Math.Max(10, Store.Now.Clips.Keep);
            while (All.Count > keep) { var i = All.FindLastIndex(c => !c.Pin); if (i < 0) break; All.RemoveAt(i); }
            // Pictures are big. Only the newest thirty stay.
            foreach (var c in All.Where(c => c.Picture != null && !c.Pin).Skip(30).ToList()) All.Remove(c);
        }

        static void Take() {
            if (mine) { mine = false; return; }
            try {
                var data = Clipboard.GetDataObject();
                // Password managers mark what nobody may keep.
                if (data == null || data.GetDataPresent("ExcludeClipboardContentFromMonitorProcessing") || data.GetDataPresent("Clipboard Viewer Ignore")) return;
                if (data.GetDataPresent("CanIncludeInClipboardHistory") && data.GetData("CanIncludeInClipboardHistory") is MemoryStream may && may.Length > 0 && may.ReadByte() == 0) return;
                var from = Path.GetFileNameWithoutExtension(Native.Program(Native.GetClipboardOwner()));
                if (Store.Now.Clips.QuietApps.Any(q => q.Equals(from, StringComparison.OrdinalIgnoreCase))) return;
                Clip c = null;
                if (Clipboard.ContainsText()) { var t = Clipboard.GetText(); if (t.Trim() != "" && t.Length < 1_000_000) c = new Clip { Text = t, From = from }; }
                else if (Store.Now.Clips.Pictures && Clipboard.ContainsImage()) {
                    var p = new PngBitmapEncoder();
                    p.Frames.Add(BitmapFrame.Create(Clipboard.GetImage()));
                    var s = new MemoryStream();
                    p.Save(s);
                    if (s.Length < 12_000_000) c = new Clip { Picture = s.ToArray(), From = from };
                }
                if (c != null) Keep(c);
            } catch (Exception e) { Log.Say("Clipboard: " + e.Message); }
        }

        public static void Keep(Clip c) {
            var same = All.FirstOrDefault(o => o.Text != null ? o.Text == c.Text : c.Picture != null && o.Picture != null && o.Picture.SequenceEqual(c.Picture));
            if (same != null) { All.Remove(same); c.Pin = same.Pin; }
            All.Insert(0, c);
            Trim();
            Save();
            window?.Fill();
        }

        public static void Copy(string text, bool secret = false) {
            mine = secret;
            try { Clipboard.SetDataObject(text, true); } catch (Exception e) { mine = false; Log.Say("Copy: " + e.Message); }
        }

        public static void Show() {
            if (live == null) return;
            if (window != null) { window.Close(); return; }
            window = new ClipWindow(Native.GetForegroundWindow());
            window.Closed += (s, e) => window = null;
            window.Show();
            window.Activate();
        }

        public static void Paste(Clip c, IntPtr to, bool press) {
            try {
                mine = true;
                if (c.Text != null) Clipboard.SetDataObject(c.Text, true); else { var b = BitmapFrame.Create(new MemoryStream(c.Picture), BitmapCreateOptions.None, BitmapCacheOption.OnLoad); Clipboard.SetImage(b); }
                All.Remove(c); All.Insert(0, c);
                if (!press) return;
                Native.SetForegroundWindow(to);
                Ui.After(0.12, () => Keys.Press("ctrl+v"));
            } catch (Exception e) { mine = false; Log.Say("Paste: " + e.Message); }
        }

        // Kept on disk only when you ask for it, locked with your own Windows account.
        public sealed class Row { public string T; public bool P; public string F; }
        public static void Save() {
            if (!Store.Now.Clips.OnDisk || Store.ReadOnly) return;
            try {
                var plain = Encoding.UTF8.GetBytes(Store.Json.Serialize(All.Where(c => c.Text != null).Select(c => new Row { T = c.Text, P = c.Pin, F = c.From }).ToList()));
                var box = Lock.Close(plain);
                if (box == null) { Log.Say("Clipboard on disk: Windows could not lock it, so nothing was written."); return; }
                File.WriteAllBytes(Disk, box);
            } catch (Exception e) { Log.Say("Clipboard on disk: " + e.Message); }
        }
        static void Load() {
            if (!Store.Now.Clips.OnDisk || !File.Exists(Disk) || All.Count > 0) return;
            try {
                var plain = Lock.Open(File.ReadAllBytes(Disk));
                if (plain == null) { Log.Say("Clipboard on disk: Windows could not open it."); return; }
                foreach (var r in Store.Json.Deserialize<List<Row>>(Encoding.UTF8.GetString(plain))) All.Add(new Clip { Text = r.T, Pin = r.P, From = r.F ?? "" }); } catch (Exception e) { Log.Say("Clipboard on disk: " + e.Message); }
        }
    }

    /// <summary>Windows' own way to lock data to one account.</summary>
    static class Lock {
        [StructLayout(LayoutKind.Sequential)] struct Blob { public int Size; public IntPtr Data; }
        [DllImport("crypt32", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool CryptProtectData(ref Blob i, string name, IntPtr salt, IntPtr a, IntPtr b, int flags, out Blob o);
        [DllImport("crypt32", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool CryptUnprotectData(ref Blob i, IntPtr name, IntPtr salt, IntPtr a, IntPtr b, int flags, out Blob o);
        [DllImport("kernel32")] static extern IntPtr LocalFree(IntPtr p);
        /// <summary>Nothing when Windows cannot do it, such as with a file that is broken or came from another PC.</summary>
        static byte[] Work(byte[] data, bool close) {
            var i = new Blob { Size = data.Length, Data = Marshal.AllocHGlobal(Math.Max(1, data.Length)) };
            try {
                Marshal.Copy(data, 0, i.Data, data.Length);
                Blob o;
                if (!(close ? CryptProtectData(ref i, "Gimbal", IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, 1, out o) : CryptUnprotectData(ref i, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, 1, out o))) return null;
                var r = new byte[o.Size];
                Marshal.Copy(o.Data, r, 0, o.Size);
                LocalFree(o.Data);
                return r;
            } finally { Marshal.FreeHGlobal(i.Data); }
        }
        public static byte[] Close(byte[] d) => Work(d, true);
        public static byte[] Open(byte[] d) => Work(d, false);
    }

    sealed class ClipWindow : Floating {
        readonly IntPtr back;
        readonly StackPanel list = new StackPanel();
        readonly TextBox find;
        readonly ScrollViewer scroll;
        List<Clip> shown = new List<Clip>();
        int at;
        bool leaving;

        public ClipWindow(IntPtr backTo) : base(false, true) {
            back = backTo;
            ShowActivated = true;
            var a = SystemParameters.WorkArea;
            Width = 500; Height = 540;
            Left = a.Left + (a.Width - Width) / 2; Top = a.Top + (a.Height - Height) / 2.4;
            find = Look.Field("Search", "", t => { at = 0; Fill(); }, double.NaN, "Search What You Copied");
            scroll = new ScrollViewer { Content = list, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Margin = new Thickness(0, 10, 0, 8) };
            var p = new DockPanel();
            var foot = Look.Quiet("Enter Pastes   \u00B7   Ctrl P Pins   \u00B7   Del Removes   \u00B7   Esc Closes", 11);
            DockPanel.SetDock(find, System.Windows.Controls.Dock.Top);
            DockPanel.SetDock(foot, System.Windows.Controls.Dock.Bottom);
            p.Children.Add(find); p.Children.Add(foot); p.Children.Add(scroll);
            Content = new Border { Padding = new Thickness(20), Child = Glass.Lift(new Glass(p, 24, 16, 0.97)) };
            PreviewKeyDown += Key;
            Deactivated += (s, e) => { if (!leaving) { leaving = true; Close(); } };
            Closing += (s, e) => leaving = true;
            Loaded += (s, e) => { MayType(true); find.Focus(); };
            Fill();
        }

        public void Fill() {
            var word = find?.Text.Trim() ?? "";
            shown = ClipPart.All.Where(c => word == "" || c.Text != null && c.Text.IndexOf(word, StringComparison.CurrentCultureIgnoreCase) >= 0 || c.From.IndexOf(word, StringComparison.CurrentCultureIgnoreCase) >= 0).OrderByDescending(c => c.Pin).Take(60).ToList();
            at = Math.Max(0, Math.Min(at, shown.Count - 1));
            list.Children.Clear();
            if (shown.Count == 0) list.Children.Add(Look.At(Look.Quiet(word == "" ? "Copy something and it shows up here." : "Nothing Found"), 8, 12));
            for (var i = 0; i < shown.Count; i++) {
                var c = shown[i];
                var n = i;
                UIElement what;
                if (c.Text != null) { var one = string.Join(" ", c.Text.Split(new[] { '\r', '\n', '\t' }, StringSplitOptions.RemoveEmptyEntries)); what = Look.Text(one.Length > 200 ? one.Substring(0, 200) : one, 13); } else what = new Image { Source = c.Small(), Height = 54, HorizontalAlignment = HorizontalAlignment.Left };
                var row = new Border { CornerRadius = new CornerRadius(10), Padding = new Thickness(11, 8, 11, 8), Background = i == at ? Look.B(Look.Hot, 0.24) : Brushes.Transparent, Cursor = Cursors.Hand, Child = Look.Ends(what, Look.Line(6, c.Pin ? Look.Glyph("\uE718", 11) : null, Look.Text(c.From, 10.5, false, Look.Muted))) };
                row.MouseLeftButtonUp += (s, e) => { at = n; Use(); };
                list.Children.Add(row);
            }
        }

        void Use() {
            if (at >= shown.Count) return;
            var c = shown[at];
            Close();
            ClipPart.Paste(c, back, true);
        }

        void Key(object s, KeyEventArgs e) {
            e.Handled = true;
            if (e.Key == System.Windows.Input.Key.Escape) Close();
            else if (e.Key == System.Windows.Input.Key.Enter) Use();
            else if (e.Key == System.Windows.Input.Key.Down) { at = Math.Min(shown.Count - 1, at + 1); Fill(); Bring(); }
            else if (e.Key == System.Windows.Input.Key.Up) { at = Math.Max(0, at - 1); Fill(); Bring(); }
            else if (e.Key == System.Windows.Input.Key.P && Keyboard.Modifiers == ModifierKeys.Control && at < shown.Count) { shown[at].Pin = !shown[at].Pin; ClipPart.Save(); Fill(); }
            else if (e.Key == System.Windows.Input.Key.Delete && find.Text == "" && at < shown.Count) { ClipPart.All.Remove(shown[at]); ClipPart.Save(); Fill(); }
            else e.Handled = false;
        }
        void Bring() { if (at >= 0 && at < list.Children.Count) ((FrameworkElement)list.Children[at]).BringIntoView(); }
    }

    // ---- Wallpapers

    sealed class WallPart : IPart {
        DispatcherTimer day;
        public void Start() => Apply();
        public void Apply() {
            var w = Store.Now.Wall;
            if (w.Daily && day == null) { day = Ui.Every(900, Turn); Ui.After(3, Turn); }
            if (!w.Daily && day != null) { day.Stop(); day = null; }
        }
        public void Stop() { day?.Stop(); day = null; }

        void Turn() {
            var w = Store.Now.Wall;
            var today = DateTime.Today.ToString("yyyy-MM-dd");
            if (w.LastDay == today) return;
            w.LastDay = today;
            var n = (DateTime.Today - new DateTime(2026, 1, 1)).Days;
            Set(Walls.Styles[Math.Abs(n) % Walls.Styles.Length].id, Walls.Colors[Math.Abs(n * 3) % Walls.Colors.Length].id);
        }

        public static void Set(string style, string theme) {
            var w = Store.Now.Wall;
            w.Style = style; w.Theme = theme;
            Store.Save(false);
            var b = System.Windows.Forms.Screen.PrimaryScreen.Bounds;
            try {
                Directory.CreateDirectory(Store.Folder);
                // A new name each time, or Windows keeps showing the old picture.
                foreach (var old in Directory.GetFiles(Store.Folder, "wallpaper-*.png")) try { File.Delete(old); } catch { }
                var file = Path.Combine(Store.Folder, "wallpaper-" + DateTime.Now.Ticks + ".png");
                using (var f = File.Create(file)) { var p = new PngBitmapEncoder(); p.Frames.Add(BitmapFrame.Create(Walls.Paint(style, theme, Math.Max(800, b.Width), Math.Max(600, b.Height)))); p.Save(f); }
                if (!Native.SystemParametersInfo(0x14, 0, file, 3)) Log.Say("Windows did not take the wallpaper.");
            } catch (Exception e) { Log.Say("Wallpaper: " + e.Message); }
        }
    }

    /// <summary>Ten ways to paint in eight colors.</summary>
    static class Walls {
        public static readonly (string id, string title)[] Styles = { ("dunes", "Dunes"), ("peaks", "Peaks"), ("waves", "Waves"), ("orbits", "Orbits"), ("dots", "Dot Field"), ("rings", "Rings"), ("aurora", "Aurora"), ("stripes", "Stripes"), ("planet", "Planet"), ("rocket", "Launch") };
        public static readonly (string id, string title, string dark, string mid, string bright)[] Colors = {
            ("ember", "Ember", "140A08", "7E2A1E", "E5402B"), ("copper", "Copper", "130C08", "6E4028", "D98A5B"), ("dusk", "Dusk", "120B1A", "6B2E5C", "E8776B"), ("polar", "Polar", "070C16", "24437E", "7CC4F2"),
            ("moss", "Moss", "0A0F08", "39592A", "BFE070"), ("violet", "Violet", "0E0A18", "4B3590", "B79BF5"), ("graphite", "Graphite", "0B0A0A", "3C3835", "C9C2BA"), ("sand", "Sand", "1A1310", "8D6A50", "F0CDA6"),
        };

        public static BitmapSource Paint(string style, string theme, int w, int h) {
            var c = Colors.FirstOrDefault(x => x.id == theme);
            if (c.id == null) c = Colors[0];
            Color dark = Look.Hex(c.dark), mid = Look.Hex(c.mid), bright = Look.Hex(c.bright);
            Color At(double t) => t < 0.5 ? Look.Mix(dark, mid, t * 2) : Look.Mix(mid, bright, t * 2 - 1);
            var r = new Random(style.Sum(x => x) * 31 + theme.Sum(x => x));
            var v = new DrawingVisual();
            using (var d = v.RenderOpen()) {
                var sky = new LinearGradientBrush { StartPoint = new Point(0.5, 0), EndPoint = new Point(0.5, 1) };
                sky.GradientStops.Add(new GradientStop(dark, 0));
                sky.GradientStops.Add(new GradientStop(At(0.16), 0.45));
                sky.GradientStops.Add(new GradientStop(At(style == "dunes" || style == "peaks" ? 0.72 : 0.3), 1));
                d.DrawRectangle(sky, null, new Rect(0, 0, w, h));
                double u = h / 1000.0;
                void Stars(int n, double low) { for (var i = 0; i < n; i++) { var s = (0.5 + r.NextDouble() * 1.3) * u; d.DrawEllipse(Look.B(Look.Sand, 0.15 + r.NextDouble() * 0.6), null, new Point(r.NextDouble() * w, r.NextDouble() * h * low), s, s); } }
                // A soft line of hills. More roughness makes it a mountain.
                void Hill(double y, double high, double rough, Color k) {
                    double a = r.NextDouble() * 9, b = r.NextDouble() * 9, e = r.NextDouble() * 9;
                    var g = new StreamGeometry();
                    using (var x = g.Open()) {
                        x.BeginFigure(new Point(0, h), true, true);
                        for (var i = 0; i <= 240; i++) {
                            double p = i / 240.0 * w / h;
                            var n = Math.Sin(p * 2.1 + a) * 0.6 + Math.Sin(p * 4.7 + b) * 0.28 + rough * (Math.Abs(Math.Sin(p * 6.3 + e)) * 0.7 + Math.Abs(Math.Sin(p * 15.1 + a)) * 0.26 + Math.Abs(Math.Sin(p * 37 + b)) * 0.1);
                            x.LineTo(new Point(i / 240.0 * w, (y - n * high) * h), true, false);
                        }
                        x.LineTo(new Point(w, h), true, false);
                    }
                    d.DrawGeometry(Look.B(k), null, g);
                }
                switch (style) {
                    case "dunes": case "peaks":
                        Stars(190, 0.6);
                        d.DrawEllipse(Look.B(Look.Sand, 0.9), null, new Point(w * 0.7, h * 0.36), 34 * u, 34 * u);
                        for (var i = 0; i < 6; i++) Hill(0.52 + i * 0.085, style == "peaks" ? 0.13 : 0.06, style == "peaks" ? 1 : 0, At(0.72 - i * 0.135));
                        break;
                    case "waves":
                        for (var i = 0; i < 46; i++) {
                            var g = new StreamGeometry();
                            using (var x = g.Open()) for (var k = 0; k <= 200; k++) {
                                double p = k / 200.0, y = 0.18 + i * 0.0155 + 0.1 * Math.Sin(p * 5 + i * 0.09) * Math.Sin(p * Math.PI) + 0.03 * Math.Sin(p * 13 - i * 0.14);
                                if (k == 0) x.BeginFigure(new Point(0, y * h), false, false); else x.LineTo(new Point(p * w, y * h), true, true);
                            }
                            d.DrawGeometry(null, new Pen(Look.B(At(0.25 + 0.75 * Math.Sin(i / 45.0 * Math.PI)), 0.75), 2.2 * u), g);
                        }
                        break;
                    case "orbits": case "rings":
                        Stars(120, 1);
                        var o = new Point(w * 0.62, h * 0.54);
                        for (var i = 1; i <= 13; i++) {
                            double q = i * 58 * u, flat = style == "orbits" ? 0.42 : 1;
                            var n = Math.Max(24, i * 22);
                            for (var k = 0; k < n; k++) { var a = k * 2 * Math.PI / n + i; var on = (k + i * 7) % n < n * (0.2 + 0.5 * ((i * 37 % 10) / 10.0)); d.DrawEllipse(on ? Look.B(At(1 - i / 17.0)) : Look.B(Look.Dot, 0.5), null, new Point(o.X + q * Math.Cos(a), o.Y + q * flat * Math.Sin(a)), (on ? 3.4 : 1.9) * u, (on ? 3.4 : 1.9) * u); }
                        }
                        d.DrawEllipse(Look.B(Look.Sand), null, o, 20 * u, 20 * u);
                        break;
                    case "dots":
                        for (double y = 20 * u; y < h; y += 26 * u) for (double x = 20 * u; x < w; x += 26 * u) {
                            double p = x / h, q = y / h, s = 0.5 + 0.5 * Math.Sin(p * 4.4 + Math.Sin(q * 5.2) * 1.4 + q * 2);
                            d.DrawEllipse(Look.B(At(0.25 + 0.75 * s), 0.3 + 0.7 * s), null, new Point(x, y), (1.6 + 7.5 * s * s) * u, (1.6 + 7.5 * s * s) * u);
                        }
                        break;
                    case "aurora":
                        Stars(230, 0.8);
                        for (var i = 0; i < 230; i++) {
                            double p = i / 229.0, top = h * (0.2 + 0.09 * Math.Sin(p * 7) + 0.05 * Math.Sin(p * 19)), low = h * (0.62 + 0.09 * Math.Sin(p * 5 + 1));
                            var b = new LinearGradientBrush(Color.FromArgb(0, bright.R, bright.G, bright.B), Color.FromArgb((byte)(120 + 80 * Math.Sin(p * 33)), bright.R, bright.G, bright.B), 90);
                            b.GradientStops.Add(new GradientStop(Color.FromArgb(0, mid.R, mid.G, mid.B), 1));
                            b.GradientStops[1].Offset = 0.7;
                            d.DrawRectangle(b, null, new Rect(p * w, top, w / 180.0, low - top));
                        }
                        Hill(0.86, 0.05, 0.6, dark);
                        break;
                    case "stripes":
                        d.PushTransform(new RotateTransform(-28, w / 2.0, h / 2.0));
                        for (var i = -12; i < 34; i++) d.DrawRoundedRectangle(Look.B(At(0.1 + 0.9 * ((i * 53 % 17 + 17) % 17) / 17.0), 0.85), null, new Rect(-w * 0.3 + r.NextDouble() * w * 0.5, i * 46 * u, w * (0.5 + r.NextDouble() * 0.7), 32 * u), 16 * u, 16 * u);
                        d.Pop();
                        break;
                    case "planet":
                        Stars(260, 1);
                        var z = new Point(w * 0.5, h * 1.34);
                        var ball = new RadialGradientBrush { GradientOrigin = new Point(0.5, 0.05), Center = new Point(0.5, 0.35) };
                        ball.GradientStops.Add(new GradientStop(bright, 0));
                        ball.GradientStops.Add(new GradientStop(mid, 0.4));
                        ball.GradientStops.Add(new GradientStop(dark, 1));
                        for (var i = 5; i > 0; i--) d.DrawEllipse(Look.B(bright, 0.05), null, z, h * 0.8 + i * 16 * u, h * 0.8 + i * 16 * u);
                        d.DrawEllipse(ball, null, z, h * 0.8, h * 0.8);
                        break;
                    default:
                        // A long exposure of a rocket: one bright arc of dots.
                        Stars(220, 0.75);
                        for (var i = 0; i < 170; i++) { double p = i / 169.0, x = w * (0.16 + 0.62 * p), y = h * (0.84 - 0.68 * Math.Sin(p * Math.PI / 2)); d.DrawEllipse(Look.B(At(0.45 + 0.55 * p), 0.4 + 0.6 * p), null, new Point(x, y), (2 + 6 * p * p) * u, (2 + 6 * p * p) * u); }
                        d.DrawEllipse(Look.B(Look.Sand), null, new Point(w * 0.78, h * 0.16), 10 * u, 10 * u);
                        Hill(0.86, 0.02, 0.25, dark);
                        break;
                }
            }
            var t = new RenderTargetBitmap(w, h, 96, 96, PixelFormats.Pbgra32);
            t.Render(v);
            t.Freeze();
            return t;
        }
    }
}
