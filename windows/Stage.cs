using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using System.Windows.Threading;
using Path = System.IO.Path;

namespace Gimbal {
    // ---- Desktop widgets

    sealed class WidgetPart : IPart {
        readonly Dictionary<Placed, WidgetWindow> shown = new Dictionary<Placed, WidgetWindow>();
        string look = "";

        public void Start() => Apply();

        public void Apply() {
            var c = Store.Now;
            // Another color or glass means drawing them again. Moving one does not.
            var now = c.LookKey() + c.Glass + c.Dots + c.Choices.LongTime + c.Choices.SkipSeconds + string.Join(",", c.Choices.Clocks) + string.Join(",", c.Choices.Dates.Select(d => d.Name + d.Day));
            foreach (var p in shown.Keys.Where(p => now != look || !c.Widgets.Contains(p) || !shown[p].Fits).ToList()) { shown[p].Close(); shown.Remove(p); }
            look = now;
            foreach (var p in c.Widgets) {
                if (shown.TryGetValue(p, out var old)) { old.Go(); continue; }
                if (Gadget.Find(p.Gadget) == null) continue;
                var w = new WidgetWindow(p);
                shown[p] = w;
                w.Show();
            }
        }

        public void Stop() { foreach (var w in shown.Values) w.Close(); shown.Clear(); }

        /// <summary>The first free place on the screen for one more.</summary>
        public static Point Free(string size) {
            var a = SystemParameters.WorkArea;
            double w = size == "small" ? 164 : 344, h = size == "large" ? 344 : 164;
            for (var x = 40.0; x + w < a.Width; x += 180) for (var y = 40.0; y + h < a.Height; y += 180) {
                var r = new Rect(x, y, w, h);
                if (!Store.Now.Widgets.Any(p => new Rect(p.X, p.Y, p.Size == "small" ? 164 : 344, p.Size == "large" ? 344 : 164).IntersectsWith(r))) return new Point(x, y);
            }
            return new Point(40, 40);
        }
    }

    sealed class WidgetWindow : Floating {
        readonly Placed place;
        static readonly IntPtr Bottom = new IntPtr(1);
        readonly string made;
        static int born;
        /// <summary>Another gadget or size means another window.</summary>
        public bool Fits => made == place.Gadget + place.Size;
        public void Go() {
            var a = SystemParameters.WorkArea;
            Left = a.Left + Math.Max(0, Math.Min(place.X, a.Width - 150)) - 14;
            Top = a.Top + Math.Max(0, Math.Min(place.Y, a.Height - 100)) - 14;
        }

        public WidgetWindow(Placed p) : base(false, false) {
            place = p;
            made = p.Gadget + p.Size;
            var a = SystemParameters.WorkArea;
            var card = Gadget.Find(p.Gadget).Make().As(p.Size);
            var body = Glass.Lift(new Glass(card, 24));
            Content = new Border { Padding = new Thickness(14), Child = body };
            SizeToContent = SizeToContent.WidthAndHeight;
            Look.Appear(body, 14, 0.05 * (born++ % 8));
            Look.Pop(body, 0.05 * (born % 8));
            // A widget that would be off the screen comes back to its edge.
            Left = a.Left + Math.Max(0, Math.Min(p.X, a.Width - 150)) - 14;
            Top = a.Top + Math.Max(0, Math.Min(p.Y, a.Height - 100)) - 14;
            var menu = new ContextMenu();
            foreach (var size in new[] { "small", "medium", "large" }) {
                var s = size;
                var i = new MenuItem { Header = char.ToUpper(s[0]) + s.Substring(1), IsChecked = p.Size == s };
                i.Click += (o, e) => { Store.Now.Widgets.Remove(p); Store.Now.Widgets.Add(new Placed(p.Gadget, s, p.X, p.Y)); Store.Save(); };
                menu.Items.Add(i);
            }
            menu.Items.Add(new Separator());
            var gone = new MenuItem { Header = "Remove" };
            gone.Click += (o, e) => { Store.Now.Widgets.Remove(p); Store.Save(); };
            menu.Items.Add(gone);
            ContextMenu = menu;
        }

        protected override void OnMouseLeftButtonDown(MouseButtonEventArgs e) {
            base.OnMouseLeftButtonDown(e);
            if (e.ButtonState != MouseButtonState.Pressed) return;
            var held = (Content as Border)?.Child as FrameworkElement;
            if (held != null && Store.Now.Motion) Look.Bounce(held, 1.03);
            DragMove();
            var a = SystemParameters.WorkArea;
            // Lines up with the others on a fine grid.
            double Snap(double v) => Math.Round((v + 14) / 20) * 20;
            place.X = Snap(Left - a.Left); place.Y = Snap(Top - a.Top);
            double x = a.Left + place.X - 14, y = a.Top + place.Y - 14;
            // Glides to its place on the grid.
            Look.Glide(this, LeftProperty, Left, x, 0.22); Look.Glide(this, TopProperty, Top, y, 0.22);
            Left = x; Top = y;
            Store.Save(false);
            Sink();
        }

        void Sink() => Native.SetWindowPos(Handle, Bottom, 0, 0, 0, 0, 0x13);

        protected override void OnSourceInitialized(EventArgs e) {
            base.OnSourceInitialized(e);
            Sink();
            HwndSource.FromHwnd(Handle)?.AddHook((IntPtr h, int m, IntPtr w, IntPtr l, ref bool done) => {
                // WM_WINDOWPOSCHANGING: whatever happens, stay under the other windows.
                if (m == 0x46) { Marshal.WriteIntPtr(l, IntPtr.Size, Bottom); var at = 2 * IntPtr.Size + 16; Marshal.WriteInt32(l, at, Marshal.ReadInt32(l, at) & ~4); }
                return IntPtr.Zero;
            });
        }
    }

    // ---- Notch

    sealed class NotchPart : IPart {
        NotchWindow window;
        string look = "";
        public void Start() => Apply();
        public void Apply() {
            var c = Store.Now;
            var now = c.LookKey() + c.Glass + c.Dots + c.Notch.Width + string.Join(",", c.Notch.Tabs) + c.Choices.LongTime + c.Choices.SkipSeconds + c.Notch.Hover + c.Notch.Live;
            if (now == look && window != null) return;
            look = now;
            window?.Close();
            window = new NotchWindow();
            window.Show();
        }
        public void Stop() { window?.Close(); window = null; }
    }

    sealed class NotchWindow : Floating {
        readonly Border holder = new Border { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Top };
        readonly DispatcherTimer watch;
        DispatcherTimer closing, signOff;
        bool open, sign, caps, power;
        double volume = -1; bool muted;
        static string tab;
        TextBlock left, right;

        public NotchWindow() : base(false, true) {
            var a = SystemParameters.WorkArea;
            Width = 420; Height = 470;
            Left = a.Left + (a.Width - Width) / 2;
            Top = a.Top;
            Content = holder;
            caps = (Native.GetKeyState(0x14) & 1) != 0;
            power = System.Windows.Forms.SystemInformation.PowerStatus.PowerLineStatus == System.Windows.Forms.PowerLineStatus.Online;
            holder.MouseEnter += (s, e) => { closing?.Stop(); if (Store.Now.Notch.Hover && !open) closing = Ui.After(0.12, () => { if (holder.IsMouseOver) Open(); }); };
            holder.MouseLeave += (s, e) => { closing?.Stop(); if (open) closing = Ui.After(0.35, () => { if (!holder.IsMouseOver && !IsActive) Shut(); }); };
            holder.MouseLeftButtonUp += (s, e) => { if (!open) Open(); };
            Deactivated += (s, e) => { if (open && !holder.IsMouseOver) Shut(); };
            watch = Ui.Every(0.5, Watch);
            Music.Changed += Line;
            Closed += (s, e) => { watch.Stop(); Music.Changed -= Line; };
            Shut();
        }

        public void Shut() {
            open = sign = false;
            left = Look.Text("", 11.5, true);
            right = Look.Text("", 11.5, true);
            left.VerticalAlignment = right.VerticalAlignment = VerticalAlignment.Center;
            var g = Look.Ends(left, right, 8);
            Put(new Glass(g, 15, 0, 0.96) { Width = Store.Now.Notch.Width, Height = 30, Cursor = Cursors.Hand });
            g.Margin = new Thickness(13, 0, 13, 0);
            Line();
        }

        Glass shown;
        FrameworkElement Hang(Glass g) {
            shown = g;
            var e = Glass.Lift(g);
            e.Margin = new Thickness(10, 5, 10, 26);
            holder.Child = e;
            return e;
        }

        void Put(Glass g) {
            double wide = shown?.ActualWidth ?? 0, high = shown?.ActualHeight ?? 0;
            var e = Hang(g);
            if (!Store.Now.Motion || wide < 1) return;
            // One drop that changes its size: it starts as big as the one before and swings into place.
            e.UpdateLayout();
            holder.UpdateLayout();
            if (g.ActualWidth < 1 || g.ActualHeight < 1) return;
            var grow = new ScaleTransform(wide / g.ActualWidth, high / g.ActualHeight);
            e.RenderTransformOrigin = new Point(0.5, 0);
            e.RenderTransform = grow;
            var bigger = g.ActualHeight > high;
            var ease = new BackEase { Amplitude = bigger ? 0.42 : 0.25, EasingMode = EasingMode.EaseOut };
            var time = TimeSpan.FromSeconds(bigger ? 0.44 : 0.3);
            grow.BeginAnimation(ScaleTransform.ScaleXProperty, new DoubleAnimation(1, time) { EasingFunction = ease });
            grow.BeginAnimation(ScaleTransform.ScaleYProperty, new DoubleAnimation(1, time) { EasingFunction = ease });
            // What is inside comes in a moment later, so it is never stretched on the way.
            if (g.Child is FrameworkElement inside) Look.Appear(inside, bigger ? 8 : 0, 0.06);
        }

        /// <summary>What the closed pill says: a running timer first, then the music, then the time.</summary>
        void Line() {
            if (open || sign || left == null) return;
            var t = Store.Now.Notch.Live ? Music.Playing : null;
            left.Text = Clockwork.Running ? "Timer" : t != null && t.Playing ? t.Title : DateTime.Now.ToString("ddd d MMM", System.Globalization.CultureInfo.InvariantCulture);
            right.Text = Clockwork.Running ? Card.Span(Clockwork.Now) : Card.Clock(DateTime.Now);
        }

        int beat;
        void Watch() {
            var s = Store.Now.Notch;
            if (Store.Now.Notch.Live && ++beat % 20 == 0) Music.Look();
            var c = (Native.GetKeyState(0x14) & 1) != 0;
            if (c != caps) { caps = c; if (s.Caps) Sign("\uE84B", c ? "Caps Lock On" : "Caps Lock Off", null); }
            var p = System.Windows.Forms.SystemInformation.PowerStatus;
            var plugged = p.PowerLineStatus == System.Windows.Forms.PowerLineStatus.Online;
            if (plugged != power) { power = plugged; if (s.Power) Sign(plugged ? "\uE83E" : "\uE83F", plugged ? "Charging" : "On Battery", p.BatteryLifePercent <= 1 ? p.BatteryLifePercent : (double?)null); }
            if (s.Volume) {
                var both = Sound.Both;
                double v = Math.Round(both?.level ?? 0, 2);
                var m = both?.muted ?? false;
                if (volume >= 0 && (Math.Abs(v - volume) > 0.004 || m != muted)) Sign(m ? "\uE74F" : "\uE767", m ? "Muted" : Math.Round(v * 100) + "%", m ? 0 : v);
                volume = v; muted = m;
            }
            Line();
        }

        /// <summary>A short message in the pill, such as the volume.</summary>
        public void Sign(string glyph, string text, double? level) {
            if (open) return;
            sign = true;
            var row = level == null ? Look.Ends(Look.Line(9, Look.Glyph(glyph, 13), Look.Text(text, 12, true)), null) : Look.Ends(Look.Line(9, Look.Glyph(glyph, 13), new DotBar(level.Value, 20) { Width = 150, VerticalAlignment = VerticalAlignment.Center }), Look.Text(text, 12, true));
            row.Margin = new Thickness(14, 0, 14, 0);
            row.VerticalAlignment = VerticalAlignment.Center;
            var g = new Glass(row, 17, 0, 0.96) { Width = 260, Height = 34 };
            // The next step of the same change replaces the picture without moving.
            if (shown != null && shown.Width == 260) Hang(g); else Put(g);
            signOff?.Stop();
            signOff = Ui.After(1.4, () => { if (sign && !open) Shut(); });
        }

        public void Open() {
            open = true; sign = false;
            var tabs = Store.Now.Notch.Tabs.Select(Gadget.Find).Where(g => g != null).ToList();
            if (tabs.Count == 0) { Shut(); return; }
            var now = tabs.FirstOrDefault(g => g.Id == tab) ?? tabs[0];
            var at = tabs.IndexOf(now);
            var body = new Border { Width = 316, MinHeight = 136 };
            var bar = new WrapPanel { HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 0, 0, 10) };
            void Pick(Gadget g) {
                tab = g.Id;
                var from = body.Child == null ? 0 : Math.Sign(tabs.IndexOf(g) - at);
                at = tabs.IndexOf(g);
                var card = g.Make().As(g.Best == "large" ? "large" : "medium");
                body.Child = card;
                if (from != 0) Look.Slide(card, 34 * from);
                foreach (Button b in bar.Children) { var on = (string)b.Tag == g.Id; if (on && b.Opacity < 1 && from != 0) Look.Bounce(b, 0.8); b.Opacity = on ? 1 : 0.5; }
            }
            foreach (var g in tabs) { var mine = g; var b = Look.Round(g.Glyph, g.Title, () => Pick(mine), 30, 13); b.Tag = g.Id; b.Margin = new Thickness(3, 0, 3, 3); bar.Children.Add(b); }
            Pick(now);
            var all = new StackPanel();
            all.Children.Add(bar);
            all.Children.Add(body);
            Put(new Glass(all, 26, 15, 0.97));
        }
    }

    // ---- Dock

    sealed class DockPart : IPart {
        DockWindow window;
        string look = "";
        static bool hidTaskbar;

        public void Start() => Apply();
        public void Apply() {
            var c = Store.Now;
            var d = c.Dock;
            var now = c.LookKey() + c.Glass + c.Dots + d.Size + d.Grow + d.Hiding + d.OpenApps + d.Names + string.Join("|", d.Apps) + string.Join("|", d.Gadgets) + c.Choices.LongTime;
            if (d.HideTaskbar != hidTaskbar) Taskbar(d.HideTaskbar);
            if (now == look && window != null) return;
            look = now;
            window?.Close();
            window = new DockWindow();
            window.Show();
        }
        public void Stop() { window?.Close(); window = null; GiveTaskbarBack(); }

        /// <summary>The Windows taskbar hides itself until you point at it, the way its own setting does.</summary>
        static void Taskbar(bool hide) {
            var data = new Native.APPBARDATA { cbSize = Marshal.SizeOf(typeof(Native.APPBARDATA)), hWnd = Native.FindWindow("Shell_TrayWnd", null) };
            var was = Path.Combine(Store.Folder, "taskbar");
            if (hide) {
                var state = Native.SHAppBarMessage(4, ref data).ToInt32();
                // Remember how it was, also when Gimbal stops in an unexpected way.
                if (!File.Exists(was)) { Directory.CreateDirectory(Store.Folder); File.WriteAllText(was, state.ToString()); }
                data.lParam = new IntPtr(1);
            } else {
                data.lParam = new IntPtr(File.Exists(was) && int.TryParse(File.ReadAllText(was), out var old) ? old : 2);
                try { File.Delete(was); } catch { }
            }
            Native.SHAppBarMessage(10, ref data);
            hidTaskbar = hide;
        }
        public static void GiveTaskbarBack() { if (hidTaskbar || File.Exists(Path.Combine(Store.Folder, "taskbar"))) Taskbar(false); }

        /// <summary>The apps for a Dock that nobody filled yet: what is pinned to the taskbar, or a few that every PC has.</summary>
        public static List<string> Standard() {
            var list = new List<string>();
            try {
                var pinned = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), @"Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar");
                if (Directory.Exists(pinned)) list.AddRange(Directory.GetFiles(pinned, "*.lnk"));
            } catch { }
            if (list.Count == 0) list.AddRange(new[] { Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "explorer.exe"), Path.Combine(Environment.SystemDirectory, "notepad.exe"), Path.Combine(Environment.SystemDirectory, "mspaint.exe"), Path.Combine(Environment.SystemDirectory, "calc.exe") }.Where(File.Exists));
            return list;
        }
    }

    /// <summary>The picture and the target of an app.</summary>
    static class AppIcon {
        static readonly Dictionary<string, ImageSource> kept = new Dictionary<string, ImageSource>(StringComparer.OrdinalIgnoreCase);

        [ComImport, Guid("bcc18b79-ba16-442f-80c4-8a59c30c463b"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IFactory { [PreserveSig] int GetImage(System.Drawing.Size size, int flags, out IntPtr bitmap); }
        [DllImport("shell32", CharSet = CharSet.Unicode, PreserveSig = false)] static extern void SHCreateItemFromParsingName(string path, IntPtr context, ref Guid id, [MarshalAs(UnmanagedType.Interface)] out IFactory item);
        [DllImport("gdi32")] static extern bool DeleteObject(IntPtr o);

        public static ImageSource Of(string path) {
            if (kept.TryGetValue(path, out var old)) return old;
            ImageSource s = null;
            try {
                var id = typeof(IFactory).GUID;
                SHCreateItemFromParsingName(path, IntPtr.Zero, ref id, out var item);
                if (item.GetImage(new System.Drawing.Size(96, 96), 4, out var bitmap) == 0 && bitmap != IntPtr.Zero) {
                    s = Imaging.CreateBitmapSourceFromHBitmap(bitmap, IntPtr.Zero, Int32Rect.Empty, BitmapSizeOptions.FromEmptyOptions());
                    s.Freeze();
                    DeleteObject(bitmap);
                }
                Marshal.ReleaseComObject(item);
            } catch { }
            return kept[path] = s;
        }

        static readonly Dictionary<string, string> targets = new Dictionary<string, string>();
        public static string Target(string path) {
            if (!path.EndsWith(".lnk", StringComparison.OrdinalIgnoreCase)) return path;
            if (targets.TryGetValue(path, out var t)) return t;
            try {
                dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
                t = shell.CreateShortcut(path).TargetPath;
            } catch { t = path; }
            return targets[path] = string.IsNullOrEmpty(t) ? path : t;
        }
    }

    sealed class DockWindow : Floating {
        readonly StackPanel row = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Bottom };
        readonly Border plate = new Border { VerticalAlignment = VerticalAlignment.Bottom, HorizontalAlignment = HorizontalAlignment.Center };
        readonly DispatcherTimer watch;
        readonly List<Tile> tiles = new List<Tile>();
        readonly System.Windows.Controls.Primitives.Popup name = new System.Windows.Controls.Primitives.Popup { AllowsTransparency = true, Placement = System.Windows.Controls.Primitives.PlacementMode.Top, IsHitTestVisible = false };
        double size;
        bool hidden;
        string shown = "";
        static readonly DockSettings Off = new DockSettings();
        static DockSettings Set => Store.Now?.Dock ?? Off;

        sealed class Tile {
            public Grid View; public Image Picture; public Ellipse Dot; public string Path, Program, Name; public IntPtr Window; public bool Kept;
        }

        public DockWindow() : base(false, true) {
            var a = SystemParameters.WorkArea;
            Width = a.Width; Height = Set.Size * 1.75 + 60;
            Left = a.Left; Top = a.Bottom - Height;
            Content = plate;
            plate.Child = Glass.Lift(new Glass(row, 20, 7));
            plate.Margin = new Thickness(0, 0, 0, 8);
            Fill();
            plate.MouseMove += (s, e) => Swell(e.GetPosition(row).X);
            plate.MouseLeave += (s, e) => { Swell(null); name.IsOpen = false; };
            watch = Ui.Every(1, Watch);
            Closed += (s, e) => { watch.Stop(); name.IsOpen = false; };
        }

        public void Fill() {
            row.Children.Clear();
            tiles.Clear();
            var apps = Set.Apps.Count > 0 ? Set.Apps : DockPart.Standard();
            var gadgets = Set.Gadgets.Select(Gadget.Find).Where(g => g != null).ToList();
            var open = Set.OpenApps && !Store.ReadOnly ? Native.Windows().Select(w => (window: w, program: Native.Program(w))).Where(w => w.program != "").GroupBy(w => w.program.ToLowerInvariant()).Select(g => g.First()).ToList() : new List<(IntPtr window, string program)>();
            // Everything has to fit on the screen.
            var room = SystemParameters.WorkArea.Width - 80;
            var count = apps.Count + open.Count + gadgets.Count * 2.6 + 1;
            size = Math.Max(24, Math.Min(Set.Size, room / count - 8));
            foreach (var p in apps) Add(p, true, IntPtr.Zero);
            var known = tiles.Select(t => t.Program).ToList();
            var extra = open.Where(o => !known.Any(k => k.Equals(o.program, StringComparison.OrdinalIgnoreCase)) && !o.program.EndsWith("ApplicationFrameHost.exe", StringComparison.OrdinalIgnoreCase)).ToList();
            if (extra.Count > 0) Line();
            foreach (var o in extra) Add(o.program, false, o.window);
            if (gadgets.Count > 0) Line();
            foreach (var g in gadgets) Mini(g);
            Marks(open);
        }

        void Line() => row.Children.Add(new Rectangle { Width = 1, Height = size * 0.7, Fill = Look.B(Look.Veil, 0.14), Margin = new Thickness(7, 0, 7, 6), VerticalAlignment = VerticalAlignment.Bottom });

        void Add(string path, bool kept, IntPtr window) {
            var t = new Tile { Path = path, Kept = kept, Window = window, Program = AppIcon.Target(path), Name = System.IO.Path.GetFileNameWithoutExtension(path) };
            t.Picture = new Image { Source = AppIcon.Of(path), Width = size, Height = size, VerticalAlignment = VerticalAlignment.Bottom, Margin = new Thickness(0, 0, 0, 8) };
            RenderOptions.SetBitmapScalingMode(t.Picture, BitmapScalingMode.HighQuality);
            t.Dot = new Ellipse { Width = 4, Height = 4, Fill = Look.B(Look.Hot), VerticalAlignment = VerticalAlignment.Bottom, Opacity = 0, Margin = new Thickness(0, 0, 0, 1) };
            t.View = new Grid { Background = Brushes.Transparent, Margin = new Thickness(4, 0, 4, 0), Cursor = Cursors.Hand };
            t.View.Children.Add(t.Picture);
            t.View.Children.Add(t.Dot);
            var b = new Button { Content = t.View, Style = (Style)FindResource("Bare"), Padding = new Thickness(0), VerticalAlignment = VerticalAlignment.Bottom, Focusable = false };
            System.Windows.Automation.AutomationProperties.SetName(b, t.Name);
            b.Click += (s, e) => Press(t);
            b.MouseEnter += (s, e) => {
                if (!Set.Names) return;
                var tag = new Glass(Look.Text(t.Name, 12, true), 9, 7, 0.97);
                name.Child = tag;
                Look.Appear(tag, 5);
                name.PlacementTarget = t.View; name.IsOpen = true;
                name.HorizontalOffset = 0; name.VerticalOffset = -6;
            };
            tiles.Add(t);
            row.Children.Add(b);
        }

        void Press(Tile t) {
            name.IsOpen = false;
            var open = Native.Windows().FirstOrDefault(w => Native.Program(w).Equals(t.Program, StringComparison.OrdinalIgnoreCase));
            if (open == IntPtr.Zero) { Look.Hop(t.Picture, size * 0.45); Actions.Open(t.Path); return; }
            Look.Bounce(t.Picture, 0.88);
            if (open == last && !Native.IsIconic(open)) { Native.ShowWindowAsync(open, 6); return; }
            if (Native.IsIconic(open)) Native.ShowWindowAsync(open, 9);
            Native.SetForegroundWindow(open);
        }

        void Mini(Gadget g) {
            var glyph = Look.Glyph(g.Glyph, size * 0.3);
            var text = Look.Text("", Math.Max(10, size * 0.26), true);
            text.MaxWidth = size * 2.2;
            var v = Look.Line(7, glyph, text);
            foreach (FrameworkElement e in v.Children) e.VerticalAlignment = VerticalAlignment.Center;
            var holder = new Border { Height = size, Padding = new Thickness(size * 0.2, 0, size * 0.24, 0), CornerRadius = new CornerRadius(size * 0.26), Background = Look.B(Look.Veil, 0.07), Child = v, Margin = new Thickness(4, 0, 4, 8) };
            var b = new Button { Content = holder, Style = (Style)FindResource("Bare"), Padding = new Thickness(0), VerticalAlignment = VerticalAlignment.Bottom, Focusable = false };
            System.Windows.Automation.AutomationProperties.SetName(b, g.Title);
            var card = new System.Windows.Controls.Primitives.Popup { AllowsTransparency = true, PlacementTarget = holder, Placement = System.Windows.Controls.Primitives.PlacementMode.Top, StaysOpen = false, VerticalOffset = -8, PopupAnimation = System.Windows.Controls.Primitives.PopupAnimation.Fade };
            b.Click += (s, e) => { var made = Glass.Lift(new Glass(g.Make().As(g.Best), 22, 14, 0.97)); card.Child = new Border { Padding = new Thickness(14), Child = made }; card.IsOpen = true; Look.Appear(made, 16); Look.Pop(made); };
            card.Closed += (s, e) => card.Child = null;
            void Say() => text.Text = Glance.Of(g.Id);
            Say();
            Action tick = Say;
            b.Loaded += (s, e) => { minis += tick; if (Glance.NeedsPulse(g.Id)) Pulse.Watch(true); };
            b.Unloaded += (s, e) => { minis -= tick; if (Glance.NeedsPulse(g.Id)) Pulse.Watch(false); };
            row.Children.Add(b);
        }
        event Action minis;

        /// <summary>Icons near the pointer grow, the ones further away grow less.</summary>
        static readonly IEasingFunction settle = new BackEase { Amplitude = 0.5, EasingMode = EasingMode.EaseOut };
        void Swell(double? x) {
            if (!Set.Grow) return;
            foreach (var t in tiles) {
                var to = size;
                if (x != null) {
                    var at = t.View.TranslatePoint(new Point(t.View.ActualWidth / 2, 0), row).X;
                    var near = Math.Max(0, 1 - Math.Abs(at - x.Value) / (size * 2.3));
                    to = size * (1 + 0.55 * near * near * (3 - 2 * near));
                }
                if (Store.Now.Motion) {
                    var a = new DoubleAnimation(to, TimeSpan.FromSeconds(x == null ? 0.34 : 0.09)) { EasingFunction = x == null ? settle : null };
                    t.Picture.BeginAnimation(WidthProperty, a);
                    t.Picture.BeginAnimation(HeightProperty, a);
                } else { t.Picture.Width = to; t.Picture.Height = to; }
            }
        }

        void Marks(List<(IntPtr window, string program)> open) { foreach (var t in tiles) t.Dot.Opacity = open.Any(o => o.program.Equals(t.Program, StringComparison.OrdinalIgnoreCase)) ? 1 : 0; }

        IntPtr last;
        int beat;
        void Watch() {
            minis?.Invoke();
            if (Set.Gadgets.Contains("music") && ++beat % 5 == 0) Music.Look();
            var front = Native.GetForegroundWindow();
            if (front != Handle && front != IntPtr.Zero) last = front;
            var windows = Native.Windows();
            var open = windows.Select(w => (window: w, program: Native.Program(w))).ToList();
            var now = string.Join("|", open.Select(o => o.program.ToLowerInvariant()).Distinct().OrderBy(p => p));
            if (now != shown && !plate.IsMouseOver) { shown = now; if (Set.OpenApps) Fill(); else Marks(open); }
            Hide(ShouldHide(windows, front));
        }

        bool ShouldHide(List<IntPtr> windows, IntPtr front) {
            if (Set.Hiding == "never") return Full(front);
            if (plate.IsMouseOver || name.IsOpen) return false;
            Native.GetCursorPos(out var p);
            var s = PresentationSource.FromVisual(this)?.CompositionTarget?.TransformToDevice ?? Matrix.Identity;
            double bottom = (Top + Height) * s.M22, middle = (Left + Width / 2) * s.M11, half = plate.ActualWidth * s.M11 / 2;
            if (p.Y >= bottom - 3 && Math.Abs(p.X - middle) < half + 60 && !Full(front)) return false;
            if (!hidden && p.Y > bottom - plate.ActualHeight * s.M22 - 24 && Math.Abs(p.X - middle) < half) return false;
            if (Set.Hiding == "always") return true;
            var area = new Rect(middle - half, bottom - plate.ActualHeight * s.M22 - 8, half * 2, plate.ActualHeight * s.M22);
            return windows.Any(w => !Native.IsIconic(w) && Native.GetWindowRect(w, out var r) && r.Width > 60 && r.Height > 60 && new Rect(r.Left, r.Top, r.Width, r.Height).IntersectsWith(area));
        }

        static bool Full(IntPtr w) {
            if (w == IntPtr.Zero || w == Native.GetShellWindow() || Native.Class(w) == "WorkerW") return false;
            var m = new Native.MONITORINFO { cbSize = Marshal.SizeOf(typeof(Native.MONITORINFO)) };
            return Native.GetWindowRect(w, out var r) && Native.GetMonitorInfo(Native.MonitorFromWindow(w, 2), ref m) && r.Left <= m.rcMonitor.Left && r.Top <= m.rcMonitor.Top && r.Right >= m.rcMonitor.Right && r.Bottom >= m.rcMonitor.Bottom && !Native.IsZoomed(w);
        }

        void Hide(bool yes) {
            if (yes == hidden) return;
            hidden = yes;
            var move = plate.RenderTransform as TranslateTransform;
            if (move == null) plate.RenderTransform = move = new TranslateTransform();
            var to = yes ? plate.ActualHeight + 30 : 0;
            if (Store.Now.Motion) move.BeginAnimation(TranslateTransform.YProperty, new DoubleAnimation(to, TimeSpan.FromSeconds(yes ? 0.26 : 0.42)) { EasingFunction = yes ? new CubicEase { EasingMode = EasingMode.EaseIn } : (IEasingFunction)new BackEase { Amplitude = 0.35, EasingMode = EasingMode.EaseOut } }); else move.Y = to;
        }
    }

    /// <summary>A widget in one or two words, for the Dock.</summary>
    static class Glance {
        public static bool NeedsPulse(string id) => id == "battery" || id == "activity" || id == "network" || id == "storage";
        public static string Of(string id) {
            switch (id) {
                case "music": var t = Music.Playing; return t == null || t.Title == "" ? "Nothing Playing" : t.Title;
                case "battery": return Pulse.BatteryLevel < 0 ? "Plugged In" : Math.Round(Pulse.BatteryLevel * 100) + "%";
                case "clock": case "digital": case "words": return Card.Clock(DateTime.Now);
                case "calendar": return DateTime.Now.ToString("ddd d MMM", System.Globalization.CultureInfo.InvariantCulture);
                case "timer": case "pomodoro": return Card.Span(Clockwork.Now);
                case "activity": return Math.Round(Pulse.Cpu * 100) + "%";
                case "network": return Pulse.Bytes(Pulse.Down) + "/s";
                case "storage": return Pulse.Bytes(Pulse.DiskFree);
                case "sound": return Math.Round((Sound.Level ?? 0) * 100) + "%";
                case "todo": var n = Store.Now.Choices.Todo.Count(x => !x.Done); return n == 0 ? "All Done" : n + " To Do";
                case "counter": return Store.Now.Choices.Counter.ToString();
                case "claude": if (AI.Now == null) { if (!AI.Looked) AI.Look(); return "AI"; } return AI.Now.FiveHours != null ? Math.Round(AI.Now.FiveHours.Percent) + "%" : AI.Short(AI.Now.Today);
                default: return Gadget.Find(id)?.Title ?? "";
            }
        }
    }
}
