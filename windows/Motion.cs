using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Threading;

namespace Gimbal {
    /// <summary>How things move. Everything here stands still when Animations is off.</summary>
    static partial class Look {
        static readonly IEasingFunction Soft = Frozen(new QuinticEase { EasingMode = EasingMode.EaseOut });
        static readonly IEasingFunction Springy = Frozen(new BackEase { EasingMode = EasingMode.EaseOut, Amplitude = 0.55 });
        static readonly IEasingFunction Wobbly = Frozen(new ElasticEase { EasingMode = EasingMode.EaseOut, Oscillations = 2, Springiness = 5 });
        static IEasingFunction Frozen(EasingFunctionBase e) { e.Freeze(); return e; }

        /// <summary>The size and the place of an element that this file moves.</summary>
        static (ScaleTransform size, TranslateTransform place) Joints(FrameworkElement e) {
            if (e.RenderTransform is TransformGroup g && g.Children.Count == 2 && g.Children[0] is ScaleTransform s && g.Children[1] is TranslateTransform t && !g.IsFrozen) return (s, t);
            s = new ScaleTransform(1, 1);
            t = new TranslateTransform();
            e.RenderTransform = new TransformGroup { Children = { s, t } };
            e.RenderTransformOrigin = new Point(0.5, 0.5);
            return (s, t);
        }

        static DoubleAnimation Run(double? from, double to, double seconds, IEasingFunction ease, double delay = 0) =>
            new DoubleAnimation { From = from, To = to, Duration = TimeSpan.FromSeconds(seconds), EasingFunction = ease, BeginTime = TimeSpan.FromSeconds(delay) };

        static void Scale(FrameworkElement e, double? from, double to, double seconds, IEasingFunction ease, double delay = 0) {
            var a = Run(from, to, seconds, ease, delay);
            var (s, _) = Joints(e);
            s.BeginAnimation(ScaleTransform.ScaleXProperty, a);
            s.BeginAnimation(ScaleTransform.ScaleYProperty, a);
        }

        /// <summary>Comes up into its place. Give the next one a little more delay, and they follow each other.</summary>
        public static T Appear<T>(T e, double rise = 14, double delay = 0) where T : FrameworkElement {
            if (!Store.Now.Motion) return e;
            e.Opacity = 0;
            var fade = Run(0, 1, 0.26, Soft, delay);
            // Afterwards the element is its own again.
            fade.Completed += (s, x) => { e.BeginAnimation(UIElement.OpacityProperty, null); e.Opacity = 1; };
            e.BeginAnimation(UIElement.OpacityProperty, fade);
            if (rise != 0) {
                var (_, place) = Joints(e);
                place.Y = rise;
                place.BeginAnimation(TranslateTransform.YProperty, Run(rise, 0, 0.5, Soft, delay));
            }
            return e;
        }

        /// <summary>Slides in from the side, for the next step of a tutorial.</summary>
        public static T Slide<T>(T e, double from) where T : FrameworkElement {
            if (!Store.Now.Motion) return e;
            var (_, place) = Joints(e);
            place.BeginAnimation(TranslateTransform.XProperty, Run(from, 0, 0.42, Soft));
            Fade(e, 1, 0.2);
            return e;
        }

        /// <summary>A short push, as if you pressed something soft.</summary>
        public static void Bounce(FrameworkElement e, double from = 0.9) {
            if (Store.Now.Motion) Scale(e, from, 1, 0.55, Wobbly);
        }

        /// <summary>Pops up out of nothing.</summary>
        public static void Pop(FrameworkElement e, double delay = 0) {
            if (!Store.Now.Motion) return;
            var (s, _) = Joints(e);
            s.ScaleX = s.ScaleY = 0.6;
            Scale(e, 0.6, 1, 0.42, Springy, delay);
        }

        /// <summary>Comes a little closer under the pointer, and gives way when you press it.</summary>
        public static T Lift<T>(T e, double much = 1.035) where T : FrameworkElement {
            void To(double size, double seconds, IEasingFunction ease) { if (Store.Now.Motion) Scale(e, null, size, seconds, ease); }
            e.MouseEnter += (s, x) => To(much, 0.24, Springy);
            e.MouseLeave += (s, x) => To(1, 0.26, Soft);
            e.PreviewMouseLeftButtonDown += (s, x) => To(0.965, 0.09, Soft);
            e.PreviewMouseLeftButtonUp += (s, x) => To(e.IsMouseOver ? much : 1, 0.34, Springy);
            return e;
        }

        /// <summary>Hops twice, for an app that is starting.</summary>
        public static void Hop(FrameworkElement e, double high) {
            if (!Store.Now.Motion) return;
            var (_, place) = Joints(e);
            var a = new DoubleAnimationUsingKeyFrames();
            var up = new QuadraticEase { EasingMode = EasingMode.EaseOut };
            var down = new QuadraticEase { EasingMode = EasingMode.EaseIn };
            var t = 0.0;
            foreach (var h in new[] { 1.0, 0.45 }) {
                a.KeyFrames.Add(new EasingDoubleKeyFrame(-high * h, KeyTime.FromTimeSpan(TimeSpan.FromSeconds(t += 0.17 * Math.Sqrt(h))), up));
                a.KeyFrames.Add(new EasingDoubleKeyFrame(0, KeyTime.FromTimeSpan(TimeSpan.FromSeconds(t += 0.17 * Math.Sqrt(h))), down));
            }
            place.BeginAnimation(TranslateTransform.YProperty, a);
        }

        /// <summary>Glides to another width or height, and is free to change by itself afterwards.</summary>
        public static void Glide(FrameworkElement e, DependencyProperty side, double from, double to, double seconds = 0.4, Action done = null) {
            if (!Store.Now.Motion) { done?.Invoke(); return; }
            var a = Run(from, to, seconds, Soft);
            a.FillBehavior = FillBehavior.Stop;
            a.Completed += (s, x) => done?.Invoke();
            e.BeginAnimation(side, a);
        }
    }

    /// <summary>What is behind Gimbal's own window. It only moves while you look at that window.</summary>
    sealed class Backdrop : FrameworkElement {
        public static readonly (string id, string title)[] Kinds = {
            ("sea", "Dot Sea"), ("glow", "Glow"), ("aurora", "Aurora"), ("stars", "Stars"), ("orbits", "Orbits"), ("silk", "Silk"), ("embers", "Embers"), ("snow", "Snow"), ("warp", "Warp"), ("grid", "Neon Grid"), ("rain", "Dot Rain"), ("plain", "Plain"),
        };

        readonly DispatcherTimer clock;
        readonly string kind;
        readonly bool small;
        /// <summary>The moment that is drawn, in seconds.</summary>
        public double T = 6;
        DateTime before;

        public Backdrop(string kind, bool small = false) {
            this.kind = kind;
            this.small = small;
            IsHitTestVisible = false;
            ClipToBounds = true;
            // Twenty pictures a second is enough for something this slow, and it saves the battery.
            clock = new DispatcherTimer(DispatcherPriority.Background) { Interval = TimeSpan.FromMilliseconds(small ? 90 : 50) };
            clock.Tick += (s, e) => {
                var now = DateTime.UtcNow;
                T += Math.Min(0.2, (now - before).TotalSeconds);
                before = now;
                InvalidateVisual();
            };
            Loaded += (s, e) => { if (Window.GetWindow(this) is Window w) { w.Activated += Look_; w.Deactivated += Look_; w.StateChanged += Look_; } Look_(null, null); };
            Unloaded += (s, e) => { clock.Stop(); if (Window.GetWindow(this) is Window w) { w.Activated -= Look_; w.Deactivated -= Look_; w.StateChanged -= Look_; } };
            IsVisibleChanged += (s, e) => Look_(null, null);
        }

        void Look_(object sender, EventArgs e) {
            var w = Window.GetWindow(this);
            var go = IsVisible && w != null && w.IsActive && w.WindowState != WindowState.Minimized && Store.Now.Motion && Store.Now.BackMoves && kind != "plain" && kind != "glow" && !Store.ReadOnly;
            if (go == clock.IsEnabled) return;
            before = DateTime.UtcNow;
            if (go) clock.Start(); else clock.Stop();
        }

        static double Rnd(int n) { var v = Math.Sin(n * 127.1 + 311.7) * 43758.5453; return v - Math.Floor(v); }

        static Brush Ball(Color c, double strength) {
            var b = new RadialGradientBrush(Color.FromArgb((byte)(255 * strength), c.R, c.G, c.B), Color.FromArgb(0, c.R, c.G, c.B));
            b.Freeze();
            return b;
        }

        void Blob(DrawingContext d, Color c, double strength, double x, double y, double size) => d.DrawEllipse(Ball(c, strength), null, new Point(x, y), size / 2, size / 2);

        protected override void OnRender(DrawingContext d) {
            double w = ActualWidth, h = ActualHeight;
            if (w < 4 || h < 4) return;
            d.DrawRectangle(Look.B(Look.Ink), null, new Rect(0, 0, w, h));
            if (kind == "plain") return;
            Color hot = Look.Hot, warm = Look.Warm, sand = Look.Sand;
            Blob(d, hot, 0.26, w * 0.92, h * 0.05, w * 0.62);
            Blob(d, warm, 0.17, w * 0.18, h * 1.02, w * 0.7);
            // One size for the small samples and the whole window.
            var u = small ? 0.42 : 1;
            switch (kind) {
                case "glow": {
                    var gap = 20 * u;
                    var c = Look.B(Look.Dot, 0.5);
                    for (var x = gap / 2; x < w; x += gap) for (var y = gap / 2; y < h; y += gap) d.DrawEllipse(c, null, new Point(x, y), 0.95 * u, 0.95 * u);
                    break;
                }
                case "sea": {
                    var gap = 26 * u;
                    var shades = Enumerable.Range(0, 9).Select(i => Look.B(Look.Mix(Look.Dot, hot, i / 8.0), 0.22 + 0.5 * i / 8.0)).ToArray();
                    for (var x = gap / 2; x < w; x += gap) for (var y = gap / 2; y < h; y += gap) {
                        var v = 0.5 + 0.5 * Math.Sin(x / (74 * u) + T * 0.8 + Math.Sin(y / (90 * u) - T * 0.5) * 1.6);
                        v *= v;
                        d.DrawEllipse(shades[(int)(v * 8)], null, new Point(x, y - v * 4 * u), (0.8 + 1.9 * v) * u, (0.8 + 1.9 * v) * u);
                    }
                    break;
                }
                case "aurora":
                    for (var b = 0; b < 3; b++) {
                        var c = b == 0 ? hot : b == 1 ? warm : Look.Mix(hot, warm, 0.5);
                        for (var i = 0; i < 90; i++) {
                            var x = (i + 0.5) / 90;
                            var y = h * (0.26 + b * 0.17) + Math.Sin(x * 5 + T * 0.28 + b * 2) * h * 0.09 + Math.Sin(x * 11 - T * 0.2 + b) * h * 0.035;
                            var tall = h * (0.24 + 0.09 * Math.Sin(x * 9 + T * 0.4 + b * 1.7));
                            var a = 0.10 + 0.10 * Math.Sin(x * 17 + T * 0.6 + b * 3);
                            // Bright near the bottom, and gone at both ends, so no edge can be seen.
                            Color none = Color.FromArgb(0, c.R, c.G, c.B), full = Color.FromArgb((byte)(255 * Math.Max(0.02, a)), c.R, c.G, c.B);
                            var brush = new LinearGradientBrush(new GradientStopCollection { new GradientStop(none, 0), new GradientStop(full, 0.72), new GradientStop(none, 1) }, 90);
                            brush.Freeze();
                            d.DrawRectangle(brush, null, new Rect(w * i / 90, y - tall, w / 90 + 0.5, tall));
                        }
                    }
                    break;
                case "stars":
                    for (var i = 0; i < 150; i++) {
                        double far = 0.3 + 0.7 * Rnd(i * 3), x = (Rnd(i) * w + T * 5 * far * u) % w, y = Rnd(i + 500) * h;
                        var light = 0.25 + 0.6 * Math.Abs(Math.Sin(T * (0.3 + Rnd(i + 90)) + i));
                        d.DrawEllipse(Look.B(i % 7 == 0 ? warm : sand, light * far), null, new Point(x, y), 1.5 * far * u + 0.3, 1.5 * far * u + 0.3);
                    }
                    break;
                case "orbits": {
                    var mid = new Point(w * 0.72, h * 0.44);
                    for (var i = 0; i < 7; i++) {
                        double rx = (70 + i * 62) * u, ry = rx * 0.42, turn = -18 + i * 3;
                        d.PushTransform(new RotateTransform(turn, mid.X, mid.Y));
                        d.DrawEllipse(null, new Pen(Look.B(Look.Mix(hot, warm, i / 6.0), 0.24), 1), mid, rx, ry);
                        var a = T * (0.5 / (1 + i * 0.45)) + i * 1.9;
                        var p = new Point(mid.X + Math.Cos(a) * rx, mid.Y + Math.Sin(a) * ry);
                        d.DrawEllipse(Ball(hot, 0.5), null, p, 13 * u, 13 * u);
                        d.DrawEllipse(Look.B(i % 2 == 0 ? sand : warm), null, p, (2 + i * 0.35) * u, (2 + i * 0.35) * u);
                        d.Pop();
                    }
                    Blob(d, hot, 0.55, mid.X, mid.Y, 90 * u);
                    d.DrawEllipse(Look.B(sand), null, mid, 9 * u, 9 * u);
                    break;
                }
                case "silk":
                    for (var i = 0; i < 34; i++) {
                        var t = i / 33.0;
                        var g = new StreamGeometry();
                        using (var c = g.Open()) {
                            for (var k = 0; k <= 32; k++) {
                                var x = k / 32.0;
                                var y = h * (0.52 + Math.Sin(x * 4.2 + T * 0.32) * 0.17 + (t - 0.5) * (0.24 + 0.3 * Math.Sin(x * 3.1 - T * 0.24 + 1)));
                                if (k == 0) c.BeginFigure(new Point(0, y), false, false); else c.LineTo(new Point(x * w, y), true, true);
                            }
                        }
                        g.Freeze();
                        d.DrawGeometry(null, new Pen(Look.B(Look.Mix(hot, warm, t), 0.08 + 0.3 * Math.Sin(t * Math.PI)), 1), g);
                    }
                    break;
                case "embers":
                    for (var i = 0; i < 80; i++) {
                        double speed = 0.02 + 0.04 * Rnd(i + 20), life = (Rnd(i) + T * speed) % 1, x = Rnd(i + 200) * w + Math.Sin(T * 0.6 + i) * 18 * u, y = h * (1.05 - 1.1 * life);
                        var a = Math.Sin(life * Math.PI) * (0.35 + 0.6 * Rnd(i + 60));
                        var r = (1 + 2.3 * Rnd(i + 7)) * u;
                        if (i % 4 == 0) d.DrawEllipse(Ball(hot, a * 0.5), null, new Point(x, y), r * 6, r * 6);
                        d.DrawEllipse(Look.B(Look.Mix(hot, sand, Rnd(i + 3) * 0.6), a), null, new Point(x, y), r, r);
                    }
                    break;
                case "snow":
                    for (var i = 0; i < 110; i++) {
                        double far = 0.35 + 0.65 * Rnd(i + 11), y = (Rnd(i) * h + T * 22 * far * u) % (h + 10) - 5, x = (Rnd(i + 300) * w + Math.Sin(T * 0.5 + i) * 16 * u + w) % w;
                        d.DrawEllipse(Look.B(sand, 0.16 + 0.5 * far), null, new Point(x, y), 2.3 * far * u, 2.3 * far * u);
                    }
                    break;
                case "warp": {
                    double cx = w * 0.6, cy = h * 0.46, reach = Math.Sqrt(w * w + h * h) * 0.6;
                    for (var i = 0; i < 120; i++) {
                        double a = Rnd(i) * 6.283, z = (Rnd(i + 40) + T * 0.05) % 1, r = z * z * reach, len = 5 * u + r * 0.13;
                        Point p = new Point(cx + Math.Cos(a) * r, cy + Math.Sin(a) * r), q = new Point(cx + Math.Cos(a) * (r + len), cy + Math.Sin(a) * (r + len));
                        d.DrawLine(new Pen(Look.B(i % 3 == 0 ? hot : i % 3 == 1 ? warm : sand, Math.Min(0.75, z * 1.4)), (0.5 + z * 1.5) * u + 0.2) { EndLineCap = PenLineCap.Round, StartLineCap = PenLineCap.Round }, p, q);
                    }
                    Blob(d, hot, 0.3, cx, cy, 150 * u);
                    break;
                }
                case "grid": {
                    double floor = h * 0.62;
                    Blob(d, hot, 0.5, w * 0.6, floor, w * 0.5);
                    var pen = new Pen(Look.B(hot, 0.34), 1);
                    for (var i = -20; i <= 20; i++) d.DrawLine(pen, new Point(w * 0.6 + i * w * 0.03, floor), new Point(w * 0.6 + i * w * 0.17, h));
                    for (var i = 0; i < 12; i++) {
                        var t = (i + T * 0.25 % 1) / 12;
                        var y = floor + (h - floor) * Math.Pow(t, 2.2);
                        d.DrawLine(new Pen(Look.B(hot, 0.1 + 0.4 * t), 1), new Point(0, y), new Point(w, y));
                    }
                    d.DrawLine(new Pen(Look.B(warm, 0.7), 1.2), new Point(0, floor), new Point(w, floor));
                    break;
                }
                case "rain": {
                    var gap = 20 * u;
                    var rows = (int)(h / gap) + 1;
                    for (var c = 0; c * gap < w; c++) {
                        var head = (Rnd(c) * rows * 2 + T * (3 + 5 * Rnd(c + 50))) % (rows * 2);
                        for (var r = 0; r < rows; r++) {
                            var back = head - r;
                            var v = back >= 0 && back < 9 ? 1 - back / 9 : 0;
                            d.DrawEllipse(v > 0 ? Look.B(back < 1 ? sand : hot, 0.15 + 0.65 * v) : Look.B(Look.Dot, 0.3), null, new Point((c + 0.5) * gap, (r + 0.5) * gap), (0.9 + 0.9 * v) * u, (0.9 + 0.9 * v) * u);
                        }
                    }
                    break;
                }
            }
        }
    }
}
