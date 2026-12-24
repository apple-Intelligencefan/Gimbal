using System;
using System.Collections.Generic;
using System.Linq;

namespace Gimbal {
    /// <summary>Compares one stroke with the shapes you taught Gimbal. The direction matters, the place and size do not. A bit crooked, oval or not quite closed is fine.</summary>
    public static class Recognizer {
        const int Count = 48;

        /// <summary>One way to look at a stroke: in the middle, one unit big. Thin says how squeezed it was, 1 is not at all.</summary>
        public sealed class Form { public Pt[] Points, Headings; public double Length, Thin = 1; }

        /// <summary>Even is the same stroke without being squeezed. Loop is the part that goes round, with the last gap closed, so an oval is a circle too.</summary>
        public sealed class Prepared { public Form Plain, Even, Loop; public bool Closed; }
        public sealed class Template { public PadShape Shape; public List<Prepared> Strokes; }

        public static List<Template> Templates(IEnumerable<PadShape> shapes) => shapes.Where(s => s.On)
            .Select(s => new Template { Shape = s, Strokes = s.Samples.Select(Unpack).Select(Prepare).Where(p => p != null).ToList() }).ToList();

        public static List<Pt> Unpack(double[] flat) {
            var list = new List<Pt>();
            for (var i = 0; flat != null && i + 1 < flat.Length; i += 2) list.Add(new Pt(flat[i], flat[i + 1]));
            return list;
        }

        public static double[] Pack(IList<Pt> points) => points.SelectMany(p => new[] { Math.Round(p.X, 4), Math.Round(p.Y, 4) }).ToArray();

        static double Far(Pt a, Pt b) => Math.Sqrt((a.X - b.X) * (a.X - b.X) + (a.Y - b.Y) * (a.Y - b.Y));

        public static double Length(IList<Pt> p) {
            double sum = 0;
            for (var i = 1; i < p.Count; i++) sum += Far(p[i], p[i - 1]);
            return sum;
        }

        static List<Pt> Resample(IList<Pt> pts, int count = Count) {
            double gap = Length(pts) / (count - 1), carried = 0;
            var list = new List<Pt> { pts[0] };
            var before = pts[0];
            for (var i = 1; i < pts.Count && list.Count < count;) {
                var d = Far(pts[i], before);
                if (d > 0 && carried + d >= gap) {
                    var t = (gap - carried) / d;
                    before = new Pt(before.X + t * (pts[i].X - before.X), before.Y + t * (pts[i].Y - before.Y));
                    list.Add(before);
                    carried = 0;
                } else { carried += d; before = pts[i]; i++; }
            }
            while (list.Count < count) list.Add(pts[pts.Count - 1]);
            return list;
        }

        /// <summary>Takes the trembling out. The first and last point stay where they are.</summary>
        static Pt[] Calm(List<Pt> pts) => pts.Select((_, i) => {
            var reach = Math.Min(2, Math.Min(i, pts.Count - 1 - i));
            double x = 0, y = 0;
            for (var k = i - reach; k <= i + reach; k++) { x += pts[k].X; y += pts[k].Y; }
            return new Pt(x / (2 * reach + 1), y / (2 * reach + 1));
        }).ToArray();

        public static Prepared Prepare(IList<Pt> raw) {
            if (raw.Count < 4 || Length(raw) < 0.01) return null;
            var pts = Calm(Resample(raw));
            var size = Box(pts);
            if (Math.Max(size.X, size.Y) < 0.001) return null;
            var plain = Shape(pts, false);
            var round = Loop(pts);
            var made = new Prepared { Plain = plain, Even = Even(pts, false), Loop = round == null ? null : Even(round, true) };
            made.Closed = made.Loop != null && Far(plain.Points[0], plain.Points[Count - 1]) < 0.3;
            return made;
        }

        static Pt Box(IList<Pt> p) => new Pt(p.Max(q => q.X) - p.Min(q => q.X), p.Max(q => q.Y) - p.Min(q => q.Y));

        static Form Shape(IList<Pt> pts, bool closed, double thin = 1) {
            var box = Box(pts);
            double size = Math.Max(Math.Max(box.X, box.Y), 1e-6), cx = pts.Average(p => p.X), cy = pts.Average(p => p.Y);
            var norm = pts.Select(p => new Pt((p.X - cx) / size, (p.Y - cy) / size)).ToArray();
            // Which way the finger goes at every point, measured over a few points.
            var ways = norm.Select((_, i) => {
                var a = closed ? norm[(i - 3 + Count) % Count] : norm[Math.Max(0, i - 3)];
                var b = closed ? norm[(i + 3) % Count] : norm[Math.Min(Count - 1, i + 3)];
                var d = Math.Max(Far(a, b), 1e-6);
                return new Pt((b.X - a.X) / d, (b.Y - a.Y) / d);
            }).ToArray();
            return new Form { Points = norm, Headings = ways, Length = Length(norm) + (closed ? Far(norm[0], norm[Count - 1]) : 0), Thin = thin };
        }

        /// <summary>Makes an oval round and a squeezed shape as wide as it is high, without turning it.
        /// Not for lines: stretched far enough, everything looks like something.</summary>
        static Form Even(IList<Pt> pts, bool closed) {
            double cx = pts.Average(p => p.X), cy = pts.Average(p => p.Y), xx = 0, yy = 0, xy = 0;
            foreach (var p in pts) { double x = p.X - cx, y = p.Y - cy; xx += x * x; yy += y * y; xy += x * y; }
            double half = (xx + yy) / 2, reach = Math.Sqrt((xx - yy) * (xx - yy) / 4 + xy * xy);
            var thin = Math.Sqrt(Math.Max(half - reach, 0) / Math.Max(half + reach, 1e-9));
            if (thin < 0.25) return null;
            double angle = 0.5 * Math.Atan2(2 * xy, xx - yy), k = Math.Cos(angle), s = Math.Sin(angle), more = 1 / thin - 1;
            return Shape(pts.Select(p => {
                double x = p.X - cx, y = p.Y - cy, across = (y * k - x * s) * more;
                return new Pt(x - s * across, y + k * across);
            }).ToList(), closed, thin);
        }

        /// <summary>The part of a stroke that goes round, without the tail of a finger that went too far. Nobody ends exactly where they began.</summary>
        static List<Pt> Loop(Pt[] pts) {
            var box = Box(pts);
            var size = Math.Max(box.X, box.Y);
            if (Math.Min(box.X, box.Y) / size < 0.28) return null;
            int tail = (int)(Count * 0.22), from = 0, to = Count - 1;
            var best = double.PositiveInfinity;
            for (var i = 0; i <= tail; i++)
                for (var j = Count - 1 - tail + i; j < Count; j++) {
                    var far = Far(pts[i], pts[j]) / size + 0.02 * (i + Count - 1 - j);
                    if (far < best) { best = far; from = i; to = j; }
                }
            if (Far(pts[from], pts[to]) / size > 0.65) return null;
            return Resample(pts.Skip(from).Take(to - from + 1).Concat(new[] { pts[from] }).ToList(), Count + 1).Take(Count).ToList();
        }

        static Pt[] Turn(Pt[] p, double a) => a == 0 ? p : p.Select(q => new Pt(q.X * Math.Cos(a) - q.Y * Math.Sin(a), q.X * Math.Sin(a) + q.Y * Math.Cos(a))).ToArray();

        /// <summary>1 is the same stroke, 0 is nothing like it. b is the shape, a is what was drawn.</summary>
        public static double Score(Prepared a, Prepared b) {
            // Squeezed another way costs a little.
            double Odd(Form x, Form y) => 0.06 * Math.Abs(Math.Log(x.Thin / y.Thin));
            if (b.Closed) return a.Loop == null ? 0 : Math.Max(0, Compare(a.Loop, b.Loop, true) - Odd(a.Loop, b.Loop));
            var plain = Compare(a.Plain, b.Plain, false);
            return a.Even == null || b.Even == null ? plain : Math.Max(plain, Compare(a.Even, b.Even, false) - Odd(a.Even, b.Even));
        }

        static double Compare(Form a, Form b, bool closed) {
            // A straight line has to be really straight. A long, winding shape gets more room.
            var ratio = Math.Min(a.Length, b.Length) / Math.Max(a.Length, b.Length);
            if (ratio < (b.Length < 1.1 ? 0.92 : 0.6)) return 0;
            var best = double.PositiveInfinity;
            for (var degrees = -14; degrees <= 14; degrees += 7) {
                Pt[] turned = Turn(a.Points, degrees * Math.PI / 180), ways = Turn(a.Headings, degrees * Math.PI / 180);
                if (!closed) { best = Math.Min(best, Bend(turned, ways, b)); continue; }
                // A closed shape may start anywhere and go either way round.
                Pt[] back = turned.Reverse().ToArray(), backWays = ways.Reverse().Select(p => new Pt(-p.X, -p.Y)).ToArray();
                for (var shift = 0; shift < Count; shift += 2) {
                    best = Math.Min(best, Apart(turned, ways, b, shift, best));
                    best = Math.Min(best, Apart(back, backWays, b, shift, best));
                }
            }
            return Math.Max(0, 1 - best / (0.32 + 0.10 * Math.Min(b.Length, 4)));
        }

        static double Cost(Pt p, Pt u, Pt q, Pt v) => Far(p, q) + 0.16 * (1 - (u.X * v.X + u.Y * v.Y));

        static double Apart(Pt[] pts, Pt[] ways, Form b, int shift, double limit) {
            double stop = limit * Count, sum = 0;
            for (var i = 0; i < Count; i++) {
                var k = (i + shift) % Count;
                sum += Cost(pts[k], ways[k], b.Points[i], b.Headings[i]);
                if (sum > stop) return double.PositiveInfinity;
            }
            return sum / Count;
        }

        /// <summary>The same, but a corner may come a bit earlier or later than in the shape.</summary>
        static double Bend(Pt[] pts, Pt[] ways, Form b) {
            const int room = 6;
            double[] before = Enumerable.Repeat(double.PositiveInfinity, Count).ToArray(), now = new double[Count];
            for (var i = 0; i < Count; i++) {
                for (var k = 0; k < Count; k++) now[k] = double.PositiveInfinity;
                for (var k = Math.Max(0, i - room); k <= Math.Min(Count - 1, i + room); k++) {
                    var far = Cost(pts[k], ways[k], b.Points[i], b.Headings[i]);
                    if (i == 0 && k == 0) { now[0] = 2 * far; continue; }
                    var least = double.PositiveInfinity;
                    if (i > 0) least = before[k] + far;
                    if (i > 0 && k > 0) least = Math.Min(least, before[k - 1] + 2 * far);
                    if (k > 0) least = Math.Min(least, now[k - 1] + far);
                    now[k] = least;
                }
                var swap = before; before = now; now = swap;
            }
            return before[Count - 1] / (2 * Count);
        }

        public static PadShape Match(IList<Pt> stroke, List<Template> templates, double strictness) {
            var mine = Prepare(stroke);
            if (mine == null) return null;
            var ranked = templates.Where(t => t.Strokes.Count > 0).Select(t => new { t.Shape, Score = t.Strokes.Max(s => Score(mine, s)) }).OrderByDescending(r => r.Score).ToList();
            if (ranked.Count == 0 || ranked[0].Score < 0.75 + 0.16 * strictness) return null;
            // When two shapes are nearly as likely, do nothing instead of guessing.
            return ranked.Count > 1 && ranked[0].Score - ranked[1].Score < 0.03 + 0.05 * strictness ? null : ranked[0].Shape;
        }

        /// <summary>The shape a new drawing looks too much like, if there is one.</summary>
        public static PadShape Clash(IList<Pt> stroke, IEnumerable<PadShape> shapes) {
            var mine = Prepare(stroke);
            return mine == null ? null : Templates(shapes).FirstOrDefault(t => t.Strokes.Any(s => Score(mine, s) > 0.80))?.Shape;
        }
    }

    /// <summary>Shapes that work before you have drawn any.</summary>
    public static class Starter {
        static double[] Path(params double[] c) {
            var list = new List<Pt>();
            for (var i = 2; i < c.Length; i += 2)
                for (var s = 0; s < 12; s++) list.Add(new Pt(c[i - 2] + (c[i] - c[i - 2]) * s / 12, c[i - 1] + (c[i + 1] - c[i - 1]) * s / 12));
            list.Add(new Pt(c[c.Length - 2], c[c.Length - 1]));
            return Recognizer.Pack(list);
        }

        static PadShape Make(string name, string action, double[] sample) => new PadShape { Name = name, Action = new PadAction(action), Samples = new List<double[]> { sample } };

        public static List<PadShape> Shapes() => new List<PadShape> {
            Make("Circle", "lastApp", Recognizer.Pack(Enumerable.Range(0, 41).Select(i => new Pt(0.5 + 0.4 * Math.Cos(i / 40.0 * 2 * Math.PI + Math.PI / 2), 0.5 + 0.4 * Math.Sin(i / 40.0 * 2 * Math.PI + Math.PI / 2))).ToList())),
            Make("Line Up", "taskView", Path(0.5, 0.1, 0.5, 0.9)),
            Make("Line Down", "showDesktop", Path(0.5, 0.9, 0.5, 0.1)),
            Make("Line Left", "back", Path(0.9, 0.5, 0.1, 0.5)),
            Make("Line Right", "forward", Path(0.1, 0.5, 0.9, 0.5)),
            Make("Check", "save", Path(0.1, 0.45, 0.35, 0.15, 0.9, 0.9)),
            Make("Peak", "shotArea", Path(0.1, 0.1, 0.5, 0.9, 0.9, 0.1)),
            Make("Corner", "lockScreen", Path(0.2, 0.9, 0.2, 0.1, 0.8, 0.1)),
            Make("Zigzag", "undo", Path(0.1, 0.9, 0.9, 0.9, 0.1, 0.1, 0.9, 0.1)),
        };
    }
}
