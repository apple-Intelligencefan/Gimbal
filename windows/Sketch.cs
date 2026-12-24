using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Media;

namespace Gimbal {
    /// <summary>The pen that the newer wallpapers are drawn with. The same small set of tools exists in the design page and on
    /// the Mac, so one drawing looks the same everywhere.</summary>
    sealed partial class Sketch {
        /// <summary>A color of the palette.</summary>
        public readonly struct Ink {
            readonly double r, g, b;
            public Ink(double r, double g, double b) { this.r = r; this.g = g; this.b = b; }
            public Ink(string hex) { var c = Look.Hex(hex); r = c.R; g = c.G; b = c.B; }
            public Ink to(Ink o, double t) => new Ink(r + (o.r - r) * t, g + (o.g - g) * t, b + (o.b - b) * t);
            public Color at(double a) {
                byte One(double v) => (byte)Math.Round(Math.Min(255, Math.Max(0, v)));
                return Color.FromArgb(One(a * 255), One(r), One(g), One(b));
            }
        }

        readonly DrawingContext d;
        readonly double W, H, u, seed;
        readonly bool dark;
        readonly Ink top, mid, glow, near, acc, sun, white = new Ink("FFFFFF"), black = new Ink("000000");
        uint state;
        // Every push remembers how much has to come off again.
        readonly Stack<int> depth = new Stack<int>();
        readonly List<Action<StreamGeometryContext>> path = new List<Action<StreamGeometryContext>>();
        readonly List<Point> points = new List<Point>();
        bool open, closed;
        StreamGeometry made;

        public Sketch(DrawingContext context, Walls.Palette p, int motif, int palette, int number, double w, double h) {
            d = context; W = w; H = h; u = h / 100; seed = number; dark = p.Dark;
            top = new Ink(p.Top); mid = new Ink(p.Mid); glow = new Ink(p.Glow); near = new Ink(p.Near); acc = new Ink(p.Accent);
            sun = dark ? acc.to(white, 0.55) : glow.to(white, 0.75);
            state = unchecked((uint)(number * 7919 + palette * 131 + motif * 17 + 1));
        }

        // ---- Numbers

        double r() {
            unchecked {
                state += 0x6D2B79F5;
                var t = state;
                t = (t ^ (t >> 15)) * (t | 1);
                t ^= t + (t ^ (t >> 7)) * (t | 61);
                return (t ^ (t >> 14)) / 4294967296.0;
            }
        }
        static void each(double count, Action<double> act) { for (double i = 0; i < count; i++) act(i); }
        double hash(double x, double y) { var v = Math.Sin(x * 12.9898 + y * 78.233 + seed * 3.7) * 43758.5453; return v - Math.Floor(v); }
        static double mod(double a, double b) => a - b * Math.Floor(a / b);
        static double sin(double x) => Math.Sin(x);
        static double cos(double x) => Math.Cos(x);
        static double pow(double x, double y) => Math.Pow(x, y);
        static double sqrt(double x) => Math.Sqrt(x);
        static double abs(double x) => Math.Abs(x);
        static double exp(double x) => Math.Exp(x);
        static double floor(double x) => Math.Floor(x);
        static double min(double a, double b) => Math.Min(a, b);
        static double max(double a, double b) => Math.Max(a, b);

        Func<double, double> waves(int count, double rough) {
            var list = new (double f, double shift, double size)[count];
            for (var i = 0; i < count; i++) { var f = 0.6 + Math.Pow(1.85, i) * (0.8 + r() * 0.5); list[i] = (f, r() * 6.283185, Math.Pow(rough, i)); }
            var total = list.Sum(w => w.size);
            return x => { var sum = 0.0; foreach (var w in list) sum += Math.Sin(x * w.f * 6.283185 + w.shift) * w.size; return sum / total; };
        }
        static Func<double, double> sharp(Func<double, double> f, double much) => x => -Math.Abs(f(x)) * much + 0.4;

        // ---- Light

        static Brush Straight(double x0, double y0, double x1, double y1, params (double o, Color c)[] stops) {
            var b = new LinearGradientBrush { MappingMode = BrushMappingMode.Absolute, StartPoint = new Point(x0, y0), EndPoint = new Point(x1, y1) };
            foreach (var s in stops) b.GradientStops.Add(new GradientStop(s.c, s.o));
            b.Freeze();
            return b;
        }
        static Brush Round(double x, double y, double radius, Color a, double o, Color b, Color c) {
            var l = new RadialGradientBrush { MappingMode = BrushMappingMode.Absolute, Center = new Point(x, y), GradientOrigin = new Point(x, y), RadiusX = radius, RadiusY = radius };
            l.GradientStops.Add(new GradientStop(a, 0)); l.GradientStops.Add(new GradientStop(b, o)); l.GradientStops.Add(new GradientStop(c, 1));
            l.Freeze();
            return l;
        }
        static Brush Flat(Color c) { var b = new SolidColorBrush(c); b.Freeze(); return b; }
        static System.Windows.Media.Pen Stroke(double wide, Color c) {
            var p = new System.Windows.Media.Pen(Flat(c), wide) { StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round, LineJoin = PenLineJoin.Round };
            p.Freeze();
            return p;
        }

        Rect All => new Rect(0, 0, W, H);
        void cover2(double x0, double y0, double x1, double y1, Color a, Color b) => d.DrawRectangle(Straight(x0, y0, x1, y1, (0, a), (1, b)), null, All);
        void cover3(double x0, double y0, double x1, double y1, Color a, double o, Color b, Color c) => d.DrawRectangle(Straight(x0, y0, x1, y1, (0, a), (o, b), (1, c)), null, All);
        void shine(double x, double y, double radius, Color a, double o, Color b, Color c) { if (radius > 0) d.DrawEllipse(Round(x, y, radius, a, o, b, c), null, new Point(x, y), radius, radius); }
        void sky(double horizon) {
            var low = mid.to(glow, 0.8).at(1);
            d.DrawRectangle(Straight(0, 0, 0, H, (0, top.at(1)), (horizon * 0.62, mid.at(1)), (horizon, low), (1, low)), null, All);
        }
        /// <summary>Light that adds up does not exist in WPF. The drawings are made so they look right without it.</summary>
        static void add(bool on) { }

        // ---- Shapes

        void dot(double x, double y, double radius, Color c) => oval(x, y, radius, radius, 0, c);
        void oval(double x, double y, double rx, double ry, double turn, Color c) { if (rx > 0 && ry > 0) d.DrawEllipse(Flat(c), null, new Point(x, y), rx, ry); }
        void ring(double x, double y, double radius, double wide, Color c) => d.DrawEllipse(null, Stroke(wide, c), new Point(x, y), radius, radius);
        void box(double x, double y, double w, double h, double radius, Color c) { if (w > 0 && h > 0) d.DrawRoundedRectangle(Flat(c), null, new Rect(x, y, w, h), radius, radius); }
        void outline(double x, double y, double w, double h, double radius, double wide, Color c) { if (w > 0 && h > 0) d.DrawRoundedRectangle(null, Stroke(wide, c), new Rect(x, y, w, h), radius, radius); }
        void stars(double count, double low, double strength) {
            var c = dark ? white : acc;
            each(count, i => { double x = r() * W, y = Math.Pow(r(), 1.4) * low, size = (0.05 + r() * r() * 0.22) * u; dot(x, y, size, c.at(strength * (0.25 + r() * 0.75))); });
        }

        // ---- A path of your own

        void start() { path.Clear(); points.Clear(); open = closed = false; made = null; }
        void go(double x, double y) { var p = new Point(x, y); points.Add(p); path.Add(g => g.BeginFigure(p, true, closed)); open = true; made = null; }
        void on(double x, double y) {
            if (!open) { go(x, y); return; }
            var p = new Point(x, y);
            points.Add(p); path.Add(g => g.LineTo(p, true, true)); made = null;
        }
        void curve(double cx, double cy, double x, double y) { Point a = new Point(cx, cy), b = new Point(x, y); path.Add(g => g.QuadraticBezierTo(a, b, true, true)); made = null; }
        void shut() { closed = true; made = null; }
        void circle(double x, double y, double radius) { start(); arc(x, y, radius, 0, 6.283185, 128); shut(); }
        void arc(double x, double y, double radius, double from, double to, double steps = 32) => each(steps + 1, i => { var a = from + (to - from) * i / steps; on(x + Math.Cos(a) * radius, y + Math.Sin(a) * radius); });

        StreamGeometry Shape() {
            if (made != null) return made;
            made = new StreamGeometry { FillRule = FillRule.Nonzero };
            using (var g = made.Open()) foreach (var step in path) step(g);
            made.Freeze();
            return made;
        }
        void fill(Color c) => d.DrawGeometry(Flat(c), null, Shape());
        void fillBlend(double x0, double y0, double x1, double y1, Color a, Color b) => d.DrawGeometry(Straight(x0, y0, x1, y1, (0, a), (1, b)), null, Shape());
        void fillShine(double x, double y, double radius, Color a, double o, Color b, Color c) => d.DrawGeometry(Round(x, y, radius, a, o, b, c), null, Shape());
        void fillShineLine(double x0, double y0, double x1, double y1, Color a, double o, Color b, Color c) => d.DrawGeometry(Straight(x0, y0, x1, y1, (0, a), (o, b), (1, c)), null, Shape());
        /// <summary>A piece of glass with a bright edge, around the middle.</summary>
        void pane(double w, double h, double radius, Color a, Color b, Color c, double rim) {
            var edge = new System.Windows.Media.Pen(Straight(-w / 2, -h / 2, w / 2, h / 2, (0, white.at(0.75)), (0.5, white.at(0.06)), (1, white.at(0.4))), rim);
            d.DrawRoundedRectangle(Straight(-w / 2, -h / 2, w / 2, h / 2, (0, a), (0.45, b), (1, c)), edge, new Rect(-w / 2, -h / 2, w, h), radius, radius);
        }
        void line(double wide, Color c) => d.DrawGeometry(null, Stroke(wide, c), Shape());
        /// <summary>From the line you drew down to y, so a line in front hides the one behind it.</summary>
        void fillDown(double y, Color c) {
            if (points.Count == 0) return;
            var g = new StreamGeometry();
            using (var x = g.Open()) {
                x.BeginFigure(points[0], true, true);
                x.PolyLineTo(points.Skip(1).ToList(), false, false);
                x.LineTo(new Point(points.Last().X, y), false, false);
                x.LineTo(new Point(points[0].X, y), false, false);
            }
            g.Freeze();
            d.DrawGeometry(Flat(c), null, g);
        }
        void hill(double y, double size, Func<double, double> f) { start(); go(0, H); each(361, i => on(W * i / 360, y + f(i / 360) * size)); on(W, H); shut(); }
        void crest(double y, double size, Func<double, double> f) { start(); each(361, i => on(W * i / 360, y + f(i / 360) * size)); }

        // ---- Turning

        void push(double x, double y, double turn) {
            var m = Matrix.Identity;
            m.Rotate(turn * 180 / Math.PI);
            m.Translate(x, y);
            d.PushTransform(new MatrixTransform(m));
            depth.Push(1);
        }
        void pop() { for (var n = depth.Pop(); n > 0; n--) d.Pop(); }
        void clip() { d.PushClip(Shape()); depth.Push(depth.Pop() + 1); }
    }
}
