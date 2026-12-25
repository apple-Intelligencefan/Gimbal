using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using Path = System.IO.Path;

namespace Gimbal {
    /// <summary>Color Scan: hold something up to the webcam, and its color and code are yours.</summary>
    sealed class ScanPart : IPart {
        int key;
        string combo;
        public void Start() => Apply();
        public void Apply() {
            var want = Store.Now.Scan.Key;
            if (combo == want) return;
            Hub.Forget(key);
            combo = want;
            key = Hub.Listen(want, Show);
        }
        public void Stop() { Hub.Forget(key); key = 0; combo = null; ScanWindow.Shut(); }
        public static void Show() => ScanWindow.Open();

        public static readonly (string id, string title)[] Sites = { ("colorhexa", "ColorHexa"), ("coolors", "Coolors") };
        public static string Link(string hex) => (Store.Now.Scan.Site == "coolors" ? "https://coolors.co/" : "https://www.colorhexa.com/") + hex.ToLowerInvariant();

        /// <summary>The newest first, every color once.</summary>
        public static void Remember(string hex, string instead = null) {
            var past = Store.Now.Scan.Past;
            var at = instead == null ? -1 : past.IndexOf(instead);
            past.RemoveAll(p => p == hex || p == instead);
            past.Insert(Math.Max(0, Math.Min(at, past.Count)), hex);
            if (past.Count > 60) past.RemoveRange(60, past.Count - 60);
            Store.Save(false);
        }

        /// <summary>Night light makes the whole screen orange. That does not hurt the code, only what you see.</summary>
        public static bool NightLight {
            get {
                try {
                    const string where = @"Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current\default$windows.data.bluelightreduction.bluelightreductionstate\windows.data.bluelightreduction.bluelightreductionstate";
                    using (var k = Microsoft.Win32.Registry.CurrentUser.OpenSubKey(where)) return k?.GetValue("Data") is byte[] d && d.Length > 18 && d[18] == 0x15;
                } catch { return false; }
            }
        }
    }

    /// <summary>A white screen, because that is the lamp. Afterwards it is nothing but your color.</summary>
    sealed class ScanWindow : Window {
        enum Stage { Aiming, Pouring, Result, Denied, Missing }
        static ScanWindow open;
        static readonly Color Dark = Look.Hex("29201B");

        readonly Grid root = new Grid { Background = Brushes.White };
        readonly bool pretend;
        readonly DateTime since = DateTime.Now;
        Webcam cam;
        Watcher watcher = new Watcher();
        Stage stage = Stage.Aiming;
        Tint tint;
        string entry, instead;
        bool exact = true, leaving, bare;
        double? light;
        // The pieces of the scan screen that change while it looks.
        AimRing ring;
        TextBlock title, line;
        Button rough;

        public static void Open() {
            if (open != null) { if (open.stage != Stage.Aiming) open.Aim(); open.Activate(); return; }
            open = new ScanWindow();
            open.Show();
            open.Activate();
        }
        public static void Shut() => open?.Close();

        public ScanWindow(bool pretend = false) {
            this.pretend = pretend;
            Title = "Color Scan";
            WindowStyle = WindowStyle.None;
            ResizeMode = ResizeMode.NoResize;
            ShowInTaskbar = false;
            Topmost = true;
            Background = Brushes.White;
            UseLayoutRounding = true;
            WindowStartupLocation = WindowStartupLocation.Manual;
            Content = root;
            if (pretend) return;
            Left = 0; Top = 0; Width = SystemParameters.PrimaryScreenWidth; Height = SystemParameters.PrimaryScreenHeight;
            PreviewKeyDown += Key;
            Loaded += (s, e) => { WindowState = WindowState.Maximized; Aim(); Bright(); };
            // A bright white screen may not stay on top of something else.
            Deactivated += (s, e) => { if (!leaving && stage == Stage.Aiming && (DateTime.Now - since).TotalSeconds > 2) Close(); else Topmost = false; };
            Activated += (s, e) => Topmost = true;
            Closing += (s, e) => leaving = true;
            Closed += (s, e) => { open = null; cam?.Stop(); cam = null; if (light is double old) Light.Set(old); };
        }

        /// <summary>As bright as it goes, and afterwards the way you had it.</summary>
        void Bright() {
            if (!Store.Now.Scan.FullLight) return;
            Task.Run(() => {
                var now = Light.Level;
                if (now != null) Ui.Do(() => { if (leaving) return; light = now; Light.Set(1); });
            });
        }

        // ---- Looking

        void Aim(string replace = null) {
            instead = replace;
            stage = Stage.Aiming;
            bare = false;
            watcher = new Watcher();
            DrawAim();
            if (pretend) return;
            cam?.Stop();
            cam = new Webcam { Seen = See, Failed = no => { if (leaving) return; stage = no ? Stage.Denied : Stage.Missing; DrawTrouble(); } };
            cam.Start();
        }

        void See(Shot shot) {
            if (stage != Stage.Aiming) return;
            var now = watcher.Look(shot);
            Say();
            if (now != Watcher.Is.Found) return;
            cam?.Stop();
            cam = null;
            exact = watcher.Exact;
            var hex = watcher.Color.Hex;
            ScanPart.Remember(hex, instead);
            if (Store.Now.Scan.CopyAtOnce) Copy("#" + hex);
            Flow(hex);
        }

        static void Copy(string text) { try { Clipboard.SetText(text); } catch (Exception e) { Log.Say("Color code: " + e.Message); } }

        void Say() {
            ring.Set(watcher.Live, watcher.Part);
            var (a, b) = Words(watcher.Now);
            title.Text = a;
            line.Text = b;
            rough.Visibility = watcher.Rough ? Visibility.Collapsed : Visibility.Visible;
        }

        static (string, string) Words(Watcher.Is now) {
            switch (now) {
                case Watcher.Is.Room: return ("One Moment", "Keep the space in front of the camera free.");
                case Watcher.Is.TakeAway: return ("Take It Away For A Moment", "The next scan starts when it is gone.");
                case Watcher.Is.TooClose: return ("A Little Further Away", "Against the lens it is dark.");
                case Watcher.Is.NoPaper: return ("Put White Paper Behind It", "The camera measures the color against the white around it. A normal sheet of paper is perfect.");
                case Watcher.Is.Glare: return ("Too Much Light On The Paper", "Tilt it a little, or hold it further away.");
                case Watcher.Is.Holding: return ("Hold It Still", "Almost there.");
                default: return ("Hold It Up On White Paper", "Lay the thing on a white sheet and hold both in front of the webcam, so that you see white all around it.");
            }
        }

        void DrawAim() {
            Clear(Colors.White);
            ring = new AimRing { Width = 232, Height = 232 };
            title = Look.Text("", 32, true, Dark);
            line = Look.Text("", 16, false, Dark, 0.68);
            line.TextWrapping = TextWrapping.Wrap;
            line.TextAlignment = TextAlignment.Center;
            line.MaxWidth = 640;
            var top = Look.Column(0, Center(ring), Look.At(Center(title), 0, 24), Look.At(Center(line), 0, 8));
            top.VerticalAlignment = VerticalAlignment.Top;
            top.Margin = new Thickness(30, 54, 30, 0);
            rough = Ink("Scan Without Paper", "", () => { watcher.Rough = true; watcher.Again(); Say(); }, Dark);
            rough.ToolTip = "Quicker, but the camera only guesses then.";
            var foot = Look.Column(0, Center(History(Dark)), Look.At(Center(Look.Line(10, rough, Ink("Close", "\uE711", Close, Dark))), 0, 22));
            foot.VerticalAlignment = VerticalAlignment.Bottom;
            foot.Margin = new Thickness(30, 0, 30, 34);
            root.Children.Add(Waves());
            root.Children.Add(top);
            root.Children.Add(foot);
            Say();
            Look.Appear(top, -20);
        }

        /// <summary>Quiet waves out of the webcam, so that you see where to hold it. Grey, because color would be light on the paper.</summary>
        FrameworkElement Waves() {
            var all = new Canvas { IsHitTestVisible = false, ClipToBounds = true };
            var moves = Store.Now.Motion && !pretend;
            const int many = 4;
            for (var i = 0; i < many; i++) {
                var still = 170 + i * 170.0;
                var round = new EllipseGeometry(new Point(0, 0), still, still);
                var wave = new System.Windows.Shapes.Path { Data = round, Stroke = Look.B(Dark), StrokeThickness = 2, Opacity = 0.11 - i * 0.025, IsHitTestVisible = false };
                all.Children.Add(wave);
                if (!moves) continue;
                // They follow each other, and are gone before they reach the buttons.
                var time = TimeSpan.FromSeconds(6);
                var late = TimeSpan.FromSeconds(-6.0 * i / many);
                var grow = new DoubleAnimation(60, 760, time) { BeginTime = late, RepeatBehavior = RepeatBehavior.Forever };
                Timeline.SetDesiredFrameRate(grow, 30);
                var fade = new DoubleAnimation(0.13, 0, time) { BeginTime = late, RepeatBehavior = RepeatBehavior.Forever };
                Timeline.SetDesiredFrameRate(fade, 30);
                round.BeginAnimation(EllipseGeometry.RadiusXProperty, grow);
                round.BeginAnimation(EllipseGeometry.RadiusYProperty, grow);
                wave.BeginAnimation(OpacityProperty, fade);
            }
            all.SizeChanged += (s, e) => { foreach (UIElement one in all.Children) Canvas.SetLeft(one, e.NewSize.Width / 2); };
            return all;
        }

        void DrawTrouble() {
            var no = stage == Stage.Denied;
            Clear(Colors.White);
            var words = Look.Text(no ? "Windows does not let desktop apps use the camera. Switch it on under Privacy, Camera, and scan again." : "Connect a webcam, or close the app that is using it, and try again.", 16, false, Dark, 0.7);
            words.TextWrapping = TextWrapping.Wrap;
            words.TextAlignment = TextAlignment.Center;
            words.MaxWidth = 560;
            var all = Look.Column(14, Look.Glyph(no ? "\uE72E" : "\uE722", 44, Dark), Center(Look.Text(no ? "The Camera Is Off" : "No Camera", 30, true, Dark)), Center(words),
                Center(Look.Line(10, no ? Ink("Open The Setting", "\uE713", () => { Actions.Open("ms-settings:privacy-webcam"); Close(); }, Dark, true) : null, Ink("Try Again", "\uE72C", () => Aim(instead), Dark, !no), Ink("Close", "\uE711", Close, Dark))));
            all.VerticalAlignment = VerticalAlignment.Center;
            root.Children.Add(all);
        }

        // ---- The color

        /// <summary>Runs over the whole screen, from the camera down.</summary>
        void Flow(string hex) {
            tint = Tint.Read(hex) ?? new Tint();
            entry = hex;
            stage = Stage.Pouring;
            if (!Store.Now.Motion || pretend) { DrawResult(); return; }
            double w = Math.Max(1, root.ActualWidth), h = Math.Max(1, root.ActualHeight), far = Math.Sqrt(w * w / 4 + h * h) + 20;
            var drop = new EllipseGeometry(new Point(w / 2, 0), 0, 0);
            var flood = new System.Windows.Shapes.Path { Data = drop, Fill = Paint(tint), IsHitTestVisible = false };
            // A lighter edge runs ahead of the color.
            var foam = new EllipseGeometry(new Point(w / 2, 0), 0, 0);
            root.Children.Add(new System.Windows.Shapes.Path { Data = foam, Fill = Paint(tint), Opacity = 0.35, IsHitTestVisible = false });
            root.Children.Add(flood);
            var early = new DoubleAnimation(0, far, TimeSpan.FromSeconds(0.78)) { EasingFunction = new CubicEase { EasingMode = EasingMode.EaseInOut } };
            foam.BeginAnimation(EllipseGeometry.RadiusXProperty, early);
            foam.BeginAnimation(EllipseGeometry.RadiusYProperty, early);
            var run = new DoubleAnimation(0, far, TimeSpan.FromSeconds(0.95)) { EasingFunction = new CubicEase { EasingMode = EasingMode.EaseInOut } };
            run.Completed += (s, e) => { if (stage == Stage.Pouring) DrawResult(); };
            drop.BeginAnimation(EllipseGeometry.RadiusXProperty, run);
            drop.BeginAnimation(EllipseGeometry.RadiusYProperty, new DoubleAnimation(0, far, run.Duration) { EasingFunction = run.EasingFunction });
        }

        static SolidColorBrush Paint(Tint t) => Look.B((Color)ColorConverter.ConvertFromString("#" + t.Hex));

        void DrawResult() {
            stage = Stage.Result;
            Clear((Color)ColorConverter.ConvertFromString("#" + tint.Hex));
            var ink = tint.WantsWhite ? Colors.White : Look.Hex("140F0D");
            var code = "#" + tint.Hex;
            var name = Look.Text(exact ? tint.Name : "Around " + tint.Name, 22, true, ink, 0.76);
            var big = new TextBlock { Text = code, FontSize = 92, FontWeight = FontWeights.SemiBold, FontFamily = new FontFamily("Cascadia Mono, Consolas"), Foreground = Look.B(ink) };
            AutomationProperties.SetName(big, code);
            var said = Look.Text(Store.Now.Scan.CopyAtOnce && !pretend ? code + " is copied." : "", 14, false, ink, 0.7);
            void Put(string what) { Copy(what); said.Text = what + " is copied."; }
            var codes = Look.Line(10, new[] { code, tint.Rgb, tint.Hsl }.Select(c => (UIElement)Ink(c, "\uE8C8", () => Put(c), ink)).ToArray());
            var note = !exact ? "Without white paper the camera only guesses. Scan it again on a white sheet for the real color." : ScanPart.NightLight ? "Night light is on, so your screen shows it more orange. The code is right." : "";
            var middle = Look.Column(0, Center(name), Look.At(Center(big), 0, 10), Look.At(Center(codes), 0, 22), Look.At(Center(said), 0, 14), note == "" ? null : Look.At(Center(Look.Text(note, 14, false, ink, 0.78)), 0, 10));
            middle.VerticalAlignment = VerticalAlignment.Center;
            middle.Margin = new Thickness(0, 0, 0, 90);
            var past = History(ink);
            var foot = Look.Column(0, Center(past), Look.At(Center(Look.Line(10,
                    Ink("Not Right, Scan Again", "\uE72C", () => Aim(entry), ink, true), Ink("New Color", "\uE710", () => Aim(), ink),
                    Ink("Wallpaper", "\uE91B", () => said.Text = Hang(), ink), Ink("Save As A4", "\uE74E", () => said.Text = Sheet(), ink), Ink("Copy Link", "\uE71B", () => Put(ScanPart.Link(tint.Hex)), ink), Ink("Close", "\uE711", Close, ink))), 0, 20),
                Look.At(Center(Look.Text("Click the color, or press Space, to see nothing else.", 12, false, ink, 0.55)), 0, 16));
            foot.VerticalAlignment = VerticalAlignment.Bottom;
            foot.Margin = new Thickness(20, 0, 20, 26);
            var all = new Grid();
            all.Children.Add(middle);
            all.Children.Add(foot);
            root.Children.Add(all);
            Look.Appear(middle, -24);
            Look.Appear(foot, 20, 0.1);
        }

        UIElement History(Color ink) {
            var line = Look.Line(12);
            foreach (var hex in Store.Now.Scan.Past.Take(12)) {
                if (!(Tint.Read(hex) is Tint old)) continue;
                var dot = new Ellipse { Width = 42, Height = 42, Fill = Paint(old), Stroke = Look.B(ink, 0.35), StrokeThickness = 1.5 };
                var word = Look.Text(hex, 11, true, ink, 0.8);
                word.FontFamily = new FontFamily("Cascadia Mono, Consolas");
                var b = new Button { Content = Look.Column(5, Center(dot), Center(word)), Style = (Style)Application.Current.FindResource("Base"), Background = Brushes.Transparent, BorderBrush = Brushes.Transparent, Padding = new Thickness(4), ToolTip = old.Name };
                AutomationProperties.SetName(b, old.Name + ", " + hex);
                b.Click += (s, e) => { cam?.Stop(); cam = null; exact = true; Flow(hex); };
                line.Children.Add(b);
            }
            return line;
        }

        static T Center<T>(T e) where T : UIElement { if (e is FrameworkElement f) f.HorizontalAlignment = HorizontalAlignment.Center; return e; }

        static Button Ink(string text, string glyph, Action press, Color ink, bool strong = false) {
            var row = Look.Line(7);
            if (glyph != "") row.Children.Add(Look.Glyph(glyph, 13, ink));
            var words = Look.Text(text, 13.5, true, ink);
            if (glyph != "") words.Margin = new Thickness(8, 0, 0, 0);
            row.Children.Add(words);
            var b = new Button { Content = row, Style = (Style)Application.Current.FindResource("Base"), Background = Look.B(ink, strong ? 0.18 : 0.09), BorderBrush = Look.B(ink, strong ? 0.5 : 0.24), Padding = new Thickness(16, 9, 16, 9) };
            AutomationProperties.SetName(b, text);
            b.Click += (s, e) => { e.Handled = true; press(); };
            return Look.Lift(b, 1.03);
        }

        void Clear(Color back) {
            root.Children.Clear();
            root.Background = Look.B(back);
            root.MouseLeftButtonUp -= Bare;
            if (stage == Stage.Result) root.MouseLeftButtonUp += Bare;
        }

        /// <summary>Nothing but the color.</summary>
        void Bare(object s, RoutedEventArgs e) {
            bare = !bare;
            foreach (UIElement one in root.Children) Look.Fade(one, bare ? 0 : 1, 0.18);
        }

        void Key(object s, KeyEventArgs e) {
            e.Handled = true;
            if (e.Key == System.Windows.Input.Key.Escape) Close();
            else if (stage == Stage.Result && e.Key == System.Windows.Input.Key.Space) Bare(s, e);
            else if (stage == Stage.Result && e.Key == System.Windows.Input.Key.Enter) Aim();
            else if (stage == Stage.Result && e.Key == System.Windows.Input.Key.C && Keyboard.Modifiers == ModifierKeys.Control) Copy("#" + tint.Hex);
            else e.Handled = false;
        }

        // ---- What you do with it

        static BitmapSource Draw(int w, int h, Action<DrawingContext> paint) {
            var v = new DrawingVisual();
            using (var c = v.RenderOpen()) paint(c);
            var b = new RenderTargetBitmap(w, h, 96, 96, PixelFormats.Pbgra32);
            b.Render(v);
            return b;
        }

        static void Write(string file, BitmapSource picture) {
            var p = new PngBitmapEncoder();
            p.Frames.Add(BitmapFrame.Create(picture));
            using (var f = File.Create(file)) p.Save(f);
        }

        /// <summary>An A4 sheet, sharp enough to print.</summary>
        internal static BitmapSource A4(Tint t) => Draw(2480, 3508, c => {
            c.DrawRectangle(Brushes.White, null, new Rect(0, 0, 2480, 3508));
            c.DrawRectangle(Paint(t), null, new Rect(160, 160, 2160, 2700));
            FormattedText T(string s, double size, bool bold) => new FormattedText(s, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, new Typeface(Look.Letters, FontStyles.Normal, bold ? FontWeights.SemiBold : FontWeights.Normal, FontStretches.Normal), size, Look.B(Look.Hex("140F0D")), 1);
            c.DrawText(T("#" + t.Hex, 170, true), new Point(160, 2930));
            c.DrawText(T(t.Name + "   \u00B7   " + t.Rgb + "   \u00B7   " + t.Hsl, 58, false), new Point(166, 3180));
        });

        string Sheet() {
            try {
                var folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Downloads");
                if (!Directory.Exists(folder)) folder = Environment.GetFolderPath(Environment.SpecialFolder.MyPictures);
                var name = "Color " + tint.Hex + " A4";
                var file = Path.Combine(folder, name + ".png");
                for (var n = 2; File.Exists(file); n++) file = Path.Combine(folder, name + " " + n + ".png");
                Write(file, A4(tint));
                return Path.GetFileName(file) + " is in " + Path.GetFileName(folder) + ".";
            } catch (Exception e) { Log.Say("Color sheet: " + e.Message); return "It could not be saved."; }
        }

        string Hang() {
            try {
                var b = System.Windows.Forms.Screen.PrimaryScreen.Bounds;
                Directory.CreateDirectory(Store.Folder);
                foreach (var old in Directory.GetFiles(Store.Folder, "color-*.png")) try { File.Delete(old); } catch { }
                var file = Path.Combine(Store.Folder, "color-" + tint.Hex + "-" + DateTime.Now.Ticks + ".png");
                int w = Math.Max(800, b.Width), h = Math.Max(600, b.Height);
                Write(file, Draw(w, h, c => c.DrawRectangle(Paint(tint), null, new Rect(0, 0, w, h))));
                return Native.SystemParametersInfo(0x14, 0, file, 3) ? "It is on your desktop." : "Windows did not take the wallpaper.";
            } catch (Exception e) { Log.Say("Color wallpaper: " + e.Message); return "The wallpaper could not be changed."; }
        }

        // ---- Pictures of it, without a camera

        public FrameworkElement Show(string what) {
            exact = true;
            if (what == "result") { tint = Tint.Read("E0452B").Value; entry = tint.Hex; DrawResult(); }
            else if (what == "denied") { stage = Stage.Denied; DrawTrouble(); }
            else {
                Aim();
                ring.Set(Tint.Read("E0452B").Value, what == "hold" ? 0.62 : 0);
                var (a, b) = Words(what == "hold" ? Watcher.Is.Holding : what == "paper" ? Watcher.Is.NoPaper : Watcher.Is.Waiting);
                title.Text = a;
                line.Text = b;
            }
            Content = null;
            return root;
        }
    }

    /// <summary>What the camera sees now, and one dot for every picture it was still.</summary>
    sealed class AimRing : FrameworkElement {
        Tint live = new Tint(1, 1, 1);
        double part;
        public void Set(Tint now, double p) {
            if (Math.Abs(p - part) < 0.001 && now.Away(live) < 0.6) return;
            live = now;
            part = p;
            InvalidateVisual();
        }
        protected override void OnRender(DrawingContext c) {
            double w = ActualWidth, h = ActualHeight, r = w / 2 - 8;
            c.DrawEllipse(Look.B((Color)ColorConverter.ConvertFromString("#" + live.Hex)), new Pen(Look.B(Look.Hex("29201B"), 0.18), 1.5), new Point(w / 2, h / 2), w * 0.38, w * 0.38);
            for (var i = 0; i < 48; i++) {
                var a = i / 48.0 * 2 * Math.PI - Math.PI / 2;
                var on = i / 48.0 < part;
                c.DrawEllipse(on ? Look.B(Look.Hot) : Look.B(Look.Hex("29201B"), 0.22), null, new Point(w / 2 + Math.Cos(a) * r, h / 2 + Math.Sin(a) * r), on ? 5 : 2.5, on ? 5 : 2.5);
            }
        }
    }
}
