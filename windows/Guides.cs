using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Threading;

namespace Gimbal {
    /// <summary>How one app works, step by step. guides/content.py holds the words and the moving pictures, for the Mac, Windows and GitHub.</summary>
    sealed class Guide {
        public sealed class Step { public string Title, Line; public double Seconds, Still; public List<Piece> Scene; }
        public string Id, Title, Line;
        public List<Step> Steps;
        public List<string> Tips;
        public List<(string ask, string line)> Help;

        static List<Guide> all;
        /// <summary>Read once, and only when somebody opens a tutorial.</summary>
        public static List<Guide> All => all ?? (all = Read());
        /// <summary>The tutorials use the Mac's name for the notch.</summary>
        public static Guide Of(string part) => All.FirstOrDefault(g => g.Id == (part == "notch" ? "island" : part));
        public PartInfo Part => PartInfo.All.FirstOrDefault(p => p.Id == (Id == "island" ? "notch" : Id));
        public string Name => Part?.Title ?? Title;

        static List<Guide> Read() {
            string text;
            using (var s = typeof(Guide).Assembly.GetManifestResourceStream("guides.json")) using (var r = new StreamReader(s)) text = r.ReadToEnd();
            bool Mine(Dictionary<string, object> d) => !d.TryGetValue("only", out var o) || (o as string ?? "win") == "win";
            IEnumerable<Dictionary<string, object>> List(object o) => ((object[])o).Cast<Dictionary<string, object>>().Where(Mine);
            // Some lines say something else on Windows.
            string Say(Dictionary<string, object> d) => (d.TryGetValue("win", out var w) ? w as string : null) ?? (string)d["line"];
            return List(Store.Json.DeserializeObject(text)).Select(g => new Guide {
                Id = (string)g["id"], Title = (string)g["title"], Line = Say(g),
                Steps = List(g["steps"]).Select(s => new Step { Title = (string)s["title"], Line = Say(s), Seconds = Piece.Of(s["s"]), Still = Piece.Of(s["still"]), Scene = List(s["scene"]).Select(p => new Piece(p)).ToList() }).ToList(),
                Tips = List(g["tips"]).Select(Say).ToList(),
                Help = List(g["help"]).Select(h => ((string)h["ask"], Say(h))).ToList(),
            }).ToList();
        }

        /// <summary>The tutorials name your own keys, not the ones Gimbal starts with.</summary>
        public static string Words(string text) {
            if (!text.Contains("{")) return text;
            var key = PadPart.KeysToHold.FirstOrDefault(k => k.id == Store.Now.Pad.Key).title ?? "Right Ctrl";
            return text.Replace("{key}", "the " + key + " key").Replace("{clip}", Keys.Pretty(Store.Now.Clips.Key)).Replace("{scan}", Keys.Pretty(Store.Now.Scan.Key));
        }

        public static bool Seen(string id) => Store.Now.SeenGuides.Contains(id == "notch" ? "island" : id);
        public static void Saw(string id) {
            if (id == "notch") id = "island";
            if (Store.Now.SeenGuides.Contains(id)) return;
            Store.Now.SeenGuides.Add(id);
            Store.Save();
        }
    }

    /// <summary>One box, text or path of a moving picture. A number can be a list of moments, and then it glides from one to the next.</summary>
    sealed class Piece {
        public readonly string Kind, Text, Side;
        public readonly double[] Points;
        public readonly double R, Z, Edge;
        public readonly bool Closed;
        readonly double[][] x, y, w, h, o, p;
        readonly (string name, double strength)? fill, line;

        public static double Of(object v) => Convert.ToDouble(v, System.Globalization.CultureInfo.InvariantCulture);

        public Piece(Dictionary<string, object> d) {
            object Get(string k) => d.TryGetValue(k, out var v) ? v : null;
            double[][] Num(string k) {
                var v = Get(k);
                if (v == null) return null;
                return v is object[] list ? list.Select(m => ((object[])m).Select(Of).ToArray()).ToArray() : new[] { new[] { 0, Of(v) } };
            }
            (string, double)? Paint(string k) {
                if (!(Get(k) is string v)) return null;
                var at = v.Split('/');
                return (at[0], at.Length > 1 ? double.Parse(at[1], System.Globalization.CultureInfo.InvariantCulture) : 1);
            }
            Kind = (string)d["k"]; Text = Get("win") as string ?? Get("t") as string; Side = Get("a") as string;
            x = Num("x"); y = Num("y"); w = Num("w"); h = Num("h"); o = Num("o"); p = Num("p");
            fill = Paint("f"); line = Paint("s");
            R = Get("r") == null ? 0 : Of(Get("r")); Z = Get("z") == null ? 11 : Of(Get("z")); Edge = Get("sw") == null ? 1 : Of(Get("sw"));
            Points = (Get("d") as object[])?.Select(Of).ToArray();
            Closed = Get("c") != null && Of(Get("c")) == 1;
        }

        static double At(double[][] m, double t, double empty) {
            if (m == null || m.Length == 0) return empty;
            if (t <= m[0][0]) return m[0][1];
            for (var i = 1; i < m.Length; i++) {
                if (t > m[i][0]) continue;
                if (m[i][0] <= m[i - 1][0]) return m[i][1];
                var q = (t - m[i - 1][0]) / (m[i][0] - m[i - 1][0]);
                return m[i - 1][1] + (m[i][1] - m[i - 1][1]) * q * q * (3 - 2 * q);
            }
            return m[m.Length - 1][1];
        }

        static readonly Dictionary<string, string> names = new Dictionary<string, string> {
            ["sand"] = "F3E9E1", ["muted"] = "A08F85", ["ink"] = "0E0B0A", ["panel"] = "181211", ["raised"] = "2A201C", ["line"] = "4A3A34",
            ["white"] = "FFFFFF", ["black"] = "000000", ["green"] = "2C8C6A", ["blue"] = "3A62C9", ["yellow"] = "F2B632",
        };
        public static Color Fixed(string name) => Look.Hex(names.TryGetValue(name, out var hex) ? hex : name);

        static Brush Brush((string name, double strength) c, Rect r) {
            if (c.name == "wall") {
                var g = new LinearGradientBrush { MappingMode = BrushMappingMode.Absolute, StartPoint = r.TopLeft, EndPoint = r.BottomRight };
                g.GradientStops.Add(new GradientStop(Look.Mix(Look.Warm, Fixed("ink"), 0.45), 0));
                g.GradientStops.Add(new GradientStop(Look.Mix(Look.Hot, Fixed("ink"), 0.62), 1));
                g.Freeze();
                return g;
            }
            return Look.B(c.name == "hot" ? Look.Hot : c.name == "warm" ? Look.Warm : Fixed(c.name), c.strength);
        }

        public void Draw(DrawingContext d, double t, double k, double dpi) {
            var seen = At(o, t, 1);
            if (seen <= 0.01) return;
            if (seen < 0.995) d.PushOpacity(seen);
            double px = At(x, t, 0) * k, py = At(y, t, 0) * k;
            if (Kind == "b") {
                double pw = At(w, t, 0) * k, ph = At(h, t, 0) * k;
                if (pw > 0.5 && ph > 0.5) {
                    var r = new Rect(px, py, pw, ph);
                    var round = Math.Min(R * k, Math.Min(pw, ph) / 2);
                    d.DrawRoundedRectangle(fill == null ? null : Brush(fill.Value, r), line == null ? null : new Pen(Brush(line.Value, r), Edge * k), r, round, round);
                }
            } else if (Kind == "t") {
                if (!string.IsNullOrEmpty(Text)) {
#pragma warning disable 618
                    var words = new FormattedText(Guide.Words(Text), System.Globalization.CultureInfo.InvariantCulture, FlowDirection.LeftToRight, new Typeface(Look.Letters, FontStyles.Normal, FontWeights.SemiBold, FontStretches.Normal), Z * k, fill == null ? Brushes.White : Brush(fill.Value, new Rect(0, 0, 1, 1)), dpi);
#pragma warning restore 618
                    d.DrawText(words, new Point(Side == "l" ? px : px - words.Width / 2, py - words.Height / 2));
                }
            } else if (Points != null && Points.Length > 3) {
                var pts = new List<Point>();
                for (var i = 0; i + 1 < Points.Length; i += 2) pts.Add(new Point(Points[i] * k + px, Points[i + 1] * k + py));
                if (fill != null) d.DrawGeometry(Brush(fill.Value, new Rect(0, 0, 1, 1)), null, Path(pts, Closed));
                var part = At(p, t, 1);
                if (line != null && part > 0) {
                    if (Closed) pts.Add(pts[0]);
                    d.DrawGeometry(null, new Pen(Brush(line.Value, new Rect(0, 0, 1, 1)), At(w, 0, 1) * k) { StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round, LineJoin = PenLineJoin.Round }, Path(part < 1 ? Cut(pts, part) : pts, false));
                }
            }
            if (seen < 0.995) d.Pop();
        }

        static Geometry Path(List<Point> pts, bool shut) {
            var g = new StreamGeometry();
            using (var c = g.Open()) { c.BeginFigure(pts[0], shut, shut); c.PolyLineTo(pts.Skip(1).ToList(), true, true); }
            g.Freeze();
            return g;
        }

        /// <summary>Only the first part of a line, for a drawing that is still being made.</summary>
        static List<Point> Cut(List<Point> pts, double part) {
            var total = 0.0;
            for (var i = 1; i < pts.Count; i++) total += (pts[i] - pts[i - 1]).Length;
            var left = total * part;
            var made = new List<Point> { pts[0] };
            for (var i = 1; i < pts.Count; i++) {
                var step = pts[i] - pts[i - 1];
                if (step.Length < left) { made.Add(pts[i]); left -= step.Length; continue; }
                if (step.Length > 0) made.Add(pts[i - 1] + step * (left / step.Length));
                break;
            }
            return made;
        }
    }

    /// <summary>The moving picture of one step. It only moves while you can see it.</summary>
    sealed class GuideStage : FrameworkElement {
        readonly Guide.Step step;
        readonly DispatcherTimer clock = new DispatcherTimer(DispatcherPriority.Render) { Interval = TimeSpan.FromMilliseconds(33) };
        DateTime start = DateTime.UtcNow;

        public GuideStage(Guide.Step step) {
            this.step = step;
            System.Windows.Automation.AutomationProperties.SetName(this, Guide.Words(step.Line));
            clock.Tick += (s, e) => { if (Window.GetWindow(this)?.WindowState != WindowState.Minimized) InvalidateVisual(); };
            Loaded += (s, e) => { start = DateTime.UtcNow; if (Store.Now.Motion && !Store.ReadOnly) clock.Start(); };
            Unloaded += (s, e) => clock.Stop();
        }

        protected override Size MeasureOverride(Size room) {
            var w = double.IsInfinity(room.Width) ? 400 : Math.Min(room.Width, 440);
            return new Size(w, w * 210 / 360);
        }

        protected override void OnRender(DrawingContext d) {
            var all = new Rect(0, 0, ActualWidth, ActualHeight);
            if (all.Width < 10) return;
            // The last moment stays a little longer before it begins again.
            var t = clock.IsEnabled ? Math.Min(1, (DateTime.UtcNow - start).TotalSeconds % (step.Seconds + 1) / step.Seconds) : step.Still;
            var shape = new RectangleGeometry(all, 14, 14);
            d.PushClip(shape);
            d.DrawRectangle(Look.B(Piece.Fixed("ink")), null, all);
            foreach (var p in step.Scene) p.Draw(d, t, all.Width / 360, VisualTreeHelper.GetDpi(this).PixelsPerDip);
            d.Pop();
            d.DrawRoundedRectangle(null, new Pen(Look.B(Colors.White, 0.12), 1), all, 14, 14);
        }
    }

    /// <summary>A whole tutorial: the picture beside its steps, with tips and answers below.</summary>
    sealed class GuideCard : ContentControl {
        readonly Guide guide;
        readonly bool whole;
        readonly Action done;
        int at;
        bool more;

        public GuideCard(Guide guide, bool whole, Action done) {
            this.guide = guide; this.whole = whole; this.done = done;
            Focusable = false;
            Build(0);
        }

        void Go(int to) { var way = Math.Sign(to - at); at = to; Build(way); }

        void Build(int way) {
            var stage = new GuideStage(guide.Steps[at]) { VerticalAlignment = VerticalAlignment.Top };
            if (way != 0) Look.Slide(stage, 26 * way);
            var list = new StackPanel();
            for (var i = 0; i < guide.Steps.Count; i++) {
                var n = i;
                var now = i == at;
                var ball = new Border { Width = 20, Height = 20, CornerRadius = new CornerRadius(10), VerticalAlignment = VerticalAlignment.Top, Background = now ? Look.B(Look.Hot) : i < at ? Look.B(Look.Hot, 0.3) : Look.B(Look.Veil, 0.1), Child = new TextBlock { Text = (i + 1).ToString(), FontSize = 11, FontWeight = FontWeights.Bold, Foreground = Look.B(now ? Look.OnHot : Look.Sand), HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center } };
                if (now && way != 0) Look.Pop(ball);
                var words = new StackPanel { Margin = new Thickness(10, 1, 0, 0) };
                words.Children.Add(Look.Text(guide.Steps[i].Title, 13, true, now ? Look.Sand : Look.Muted));
                if (now) { var t = Look.Quiet(Guide.Words(guide.Steps[i].Line), 12.5); t.Foreground = Look.B(Look.Sand, 0.86); t.Margin = new Thickness(0, 3, 0, 2); words.Children.Add(way == 0 ? t : Look.Appear(t, 6, 0.08)); }
                var line = new DockPanel();
                DockPanel.SetDock(ball, Dock.Left);
                line.Children.Add(ball);
                line.Children.Add(words);
                var b = new Button { Style = (Style)Application.Current.FindResource("Bare"), Padding = new Thickness(4, 4, 6, 4), HorizontalAlignment = HorizontalAlignment.Stretch, Content = line };
                System.Windows.Automation.AutomationProperties.SetName(b, guide.Steps[i].Title);
                b.Click += (s, e) => { if (n != at) Go(n); };
                list.Children.Add(b);
            }
            var last = at == guide.Steps.Count - 1;
            var row = Look.Line(8, at > 0 ? Look.Push("Back", () => Go(at - 1)) : null, Look.Push(last ? "Done" : "Next", () => { if (last) done(); else Go(at + 1); }, true),
                whole ? null : Look.Push(more ? "Fewer Tips" : "Tips And Help", () => { more = !more; Build(0); }));
            row.Margin = new Thickness(4, 12, 0, 0);
            list.Children.Add(row);
            var both = new Grid();
            both.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1.12, GridUnitType.Star) });
            both.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            both.Children.Add(stage);
            Grid.SetColumn(list, 1);
            list.Margin = new Thickness(16, 0, 0, 0);
            both.Children.Add(list);
            var head = Look.Ends(Look.Line(9, Look.Text(guide.Title, 16, true), Look.Quiet(at + 1 + " of " + guide.Steps.Count, 11.5).Middle()), whole ? null : Look.Push("Got It", done));
            var all = Look.Column(14, head, both);
            if (whole || more) all.Children.Add(Look.At(Extras(), 0, 18));
            Content = Look.Plate(all);
        }

        FrameworkElement Extras() {
            var g = new Grid();
            g.ColumnDefinitions.Add(new ColumnDefinition());
            g.ColumnDefinitions.Add(new ColumnDefinition());
            var tips = Look.Column(9, Look.Text("Good To Know", 13, true, Look.Hot));
            foreach (var t in guide.Tips) {
                var words = Look.Quiet(Guide.Words(t), 12.5);
                words.Foreground = Look.B(Look.Sand);
                var dot = new System.Windows.Shapes.Ellipse { Width = 5, Height = 5, Fill = Look.B(Look.Hot), VerticalAlignment = VerticalAlignment.Top, Margin = new Thickness(0, 7, 9, 0) };
                var line = new DockPanel { Margin = new Thickness(0, 9, 0, 0) };
                DockPanel.SetDock(dot, Dock.Left);
                line.Children.Add(dot);
                line.Children.Add(words);
                tips.Children.Add(line);
            }
            var help = Look.Column(9, Look.Text("If It Does Not Work", 13, true, Look.Hot));
            foreach (var (ask, line) in guide.Help) {
                var words = Look.Text(ask, 12.5, true);
                words.TextWrapping = TextWrapping.Wrap;
                help.Children.Add(Look.At(Look.Column(2, words, Look.Quiet(Guide.Words(line), 12.5)), 0, 9));
            }
            Grid.SetColumn(help, 1);
            help.Margin = new Thickness(26, 0, 0, 0);
            g.Children.Add(tips);
            g.Children.Add(help);
            return g;
        }
    }
}
