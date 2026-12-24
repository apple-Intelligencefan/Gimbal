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
            var body = Glass.Lift(new Glass(p, 24, 16, 0.97));
            Content = new Border { Padding = new Thickness(20), Child = body };
            Look.Appear(body, 18);
            Look.Pop(body);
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
                if (fresh && i < 10) Look.Appear(row, 12, 0.05 + i * 0.025);
                list.Children.Add(row);
            }
            fresh = false;
        }
        /// <summary>Only the first time the rows come in one by one.</summary>
        bool fresh = true;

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
            Set(Walls.Styles[Math.Abs(n * 7) % Walls.Styles.Length].id, Walls.Colors[Math.Abs(n * 5) % Walls.Colors.Length].Id);
        }

        public static void Set(string style, string theme, int number = 1) {
            var w = Store.Now.Wall;
            w.Style = style; w.Theme = theme; w.Number = number;
            Store.Save(false);
            var b = System.Windows.Forms.Screen.PrimaryScreen.Bounds;
            try {
                Directory.CreateDirectory(Store.Folder);
                // A new name each time, or Windows keeps showing the old picture.
                foreach (var old in Directory.GetFiles(Store.Folder, "wallpaper-*.png")) try { File.Delete(old); } catch { }
                var file = Path.Combine(Store.Folder, "wallpaper-" + DateTime.Now.Ticks + ".png");
                int wide = Math.Max(800, b.Width), high = Math.Max(600, b.Height);
                var t = new System.Threading.Thread(() => {
                    try {
                        using (var f = File.Create(file)) { var p = new PngBitmapEncoder(); p.Frames.Add(BitmapFrame.Create(Walls.Paint(style, theme, wide, high, number))); p.Save(f); }
                        if (!Native.SystemParametersInfo(0x14, 0, file, 3)) Log.Say("Windows did not take the wallpaper.");
                    } catch (Exception e) { Log.Say("Wallpaper: " + e.Message); }
                    Dispatcher.CurrentDispatcher.InvokeShutdown();
                }) { IsBackground = true, Name = "Wallpaper" };
                t.SetApartmentState(System.Threading.ApartmentState.STA);
                t.Start();
            } catch (Exception e) { Log.Say("Wallpaper: " + e.Message); }
        }
    }

    /// <summary>Thirty drawings in twenty-four colors, and every drawing can fall out in endless ways.</summary>
    static class Walls {
        public sealed class Palette {
            public readonly string Id, Title, Top, Mid, Glow, Near, Accent;
            public readonly bool Dark;
            public Palette(string title, bool dark, string top, string mid, string glow, string near, string accent) { Id = title.ToLowerInvariant().Replace(" ", ""); Title = title; Dark = dark; Top = top; Mid = mid; Glow = glow; Near = near; Accent = accent; }
        }
        public static readonly (string id, string title)[] Styles = Sketch.Motifs.Select(m => (m.ToLowerInvariant().Replace(" ", ""), m)).ToArray();
        public static readonly Palette[] Colors = {
            new Palette("Ember", true, "120908", "4A1812", "E5402B", "0A0504", "F0A06A"),
            new Palette("Copper", true, "15100D", "4E2C1C", "D98A5B", "0C0705", "F6D3B0"),
            new Palette("Red Planet", true, "1C0906", "6E2614", "E98B52", "140503", "FFD9A8"),
            new Palette("Polar", true, "04070F", "0F2747", "4F9AD6", "02040A", "BFE6FF"),
            new Palette("Violet", true, "0E081E", "3C2068", "D67BB4", "080412", "FBD0E6"),
            new Palette("Lime", true, "060D08", "153421", "86BF62", "030704", "E4F7B8"),
            new Palette("Midnight", true, "050713", "131B40", "5B6FCB", "03040B", "D3DAFF"),
            new Palette("Graphite", true, "0A0A0B", "26272B", "8D9096", "050506", "F2F2F2"),
            new Palette("Dawn", false, "F1CDB4", "F4AE84", "FFF0D6", "8E4630", "E5402B"),
            new Palette("Sand", false, "EBD9C1", "DDB78B", "FFF4E0", "85593A", "D98A5B"),
            new Palette("Frost", false, "C9DEEC", "A3C6DD", "FFFFFF", "476E8C", "5FA9DB"),
            new Palette("Blossom", false, "F1D3DE", "E5A9C1", "FFF1F5", "824660", "D67BB4"),
            new Palette("Meadow", false, "DDEACA", "B1CD8E", "FCFFF0", "4B6A35", "86BF62"),
            new Palette("Lagoon", false, "C5E6E6", "7FC4C6", "F8FFFF", "28646A", "3FA8AC"),
            new Palette("Haze", false, "DEDEE3", "B9BBC4", "FFFFFF", "5F626C", "8D9096"),
            new Palette("Abyss", true, "04100F", "0C3A3C", "3FB8AF", "020807", "C9FFF2"),
            new Palette("Rose Gold", true, "150C0D", "53282F", "E39A8C", "0B0506", "FFE1D2"),
            new Palette("Neon", true, "0B0620", "3A1470", "FF4FA3", "060312", "5DE8FF"),
            new Palette("Gold", true, "100C05", "453414", "E9B44C", "080602", "FFEFC2"),
            new Palette("Crimson", true, "12050A", "5A0F26", "F0325A", "090206", "FFC2B8"),
            new Palette("Mint", false, "CDEBDD", "93D2B7", "F5FFF9", "2F6B55", "2FA57C"),
            new Palette("Peach", false, "FBDCCB", "F6B596", "FFF6EC", "96503A", "F0705A"),
            new Palette("Lilac", false, "DCD3F0", "B7A5E0", "FAF6FF", "56427F", "8E6AD8"),
            new Palette("Sunlight", false, "F8E8BC", "F0CE76", "FFFDF0", "8A6420", "E89A1E"),
        };
        /// <summary>What earlier versions called them.</summary>
        static readonly Dictionary<string, string> before = new Dictionary<string, string> { ["peaks"] = "ridges", ["waves"] = "silk", ["orbits"] = "ringed", ["dots"] = "dotmatrix", ["rings"] = "agate", ["stripes"] = "glass", ["planet"] = "orbit", ["rocket"] = "launch", ["dusk"] = "violet", ["moss"] = "lime" };
        public static string Known(string id) => id != null && before.TryGetValue(id, out var now) ? now : id;

        // ---- Small pictures, drawn one after another on a thread of their own, so the window never waits for them.
        static readonly Dictionary<string, BitmapSource> small = new Dictionary<string, BitmapSource>();
        static readonly Queue<(string key, string style, string theme, int number, Action<BitmapSource> done)> line = new Queue<(string, string, string, int, Action<BitmapSource>)>();
        static bool busy;
        public static void Forget() { lock (line) line.Clear(); }
        public static void Preview(string style, string theme, int number, Action<BitmapSource> done) {
            var key = style + "-" + theme + "-" + number;
            BitmapSource known;
            lock (small) small.TryGetValue(key, out known);
            if (known != null) { done(known); return; }
            lock (line) {
                line.Enqueue((key, style, theme, number, done));
                if (busy) return;
                busy = true;
            }
            var ui = Dispatcher.CurrentDispatcher;
            var t = new System.Threading.Thread(() => {
                while (true) {
                    (string key, string style, string theme, int number, Action<BitmapSource> done) one;
                    lock (line) { if (line.Count == 0) { busy = false; break; } one = line.Dequeue(); }
                    try {
                        var made = Paint(one.style, one.theme, 384, 216, one.number);
                        lock (small) { if (small.Count > 240) small.Clear(); small[one.key] = made; }
                        ui.BeginInvoke(new Action(() => one.done(made)));
                    } catch (Exception e) { Log.Say("Wallpaper preview: " + e.Message); }
                }
                Dispatcher.CurrentDispatcher.InvokeShutdown();
            }) { IsBackground = true, Priority = System.Threading.ThreadPriority.BelowNormal, Name = "Wallpapers" };
            t.SetApartmentState(System.Threading.ApartmentState.STA);
            t.Start();
        }

        public static BitmapSource Paint(string style, string theme, int w, int h, int number = 1) {
            style = Known(style); theme = Known(theme);
            var s = Math.Max(0, Array.FindIndex(Styles, x => x.id == style));
            var c = Math.Max(0, Array.FindIndex(Colors, x => x.Id == theme));
            var v = new DrawingVisual();
            using (var d = v.RenderOpen()) {
                d.PushClip(new RectangleGeometry(new Rect(0, 0, w, h)));
                new Sketch(d, Colors[c], s, c, number, w, h).Draw(Styles[s].title);
                d.Pop();
            }
            var t = new RenderTargetBitmap(w, h, 96, 96, PixelFormats.Pbgra32);
            t.Render(v);
            t.Freeze();
            return t;
        }
    }
}
