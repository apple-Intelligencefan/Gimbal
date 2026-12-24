using System;
using System.Collections.Generic;
using System.Linq;

namespace Gimbal {
    /// <summary>Compares one stroke with the shapes you taught Gimbal. The direction matters, the place and size do not.</summary>
    public static class Recognizer {
        const int Count = 48;

        public sealed class Prepared { public Pt[] Points, Headings; public double Length; public bool Closed; }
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

        static List<Pt> Resample(IList<Pt> pts) {
            double gap = Length(pts) / (Count - 1), carried = 0;
            var list = new List<Pt> { pts[0] };
            var before = pts[0];
            for (var i = 1; i < pts.Count && list.Count < Count;) {
                var d = Far(pts[i], before);
                if (d > 0 && carried + d >= gap) {
                    var t = (gap - carried) / d;
                    before = new Pt(before.X + t * (pts[i].X - before.X), before.Y + t * (pts[i].Y - before.Y));
                    list.Add(before);
                    carried = 0;
                } else { carried += d; before = pts[i]; i++; }
            }
            while (list.Count < Count) list.Add(pts[pts.Count - 1]);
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
            double w = pts.Max(p => p.X) - pts.Min(p => p.X), h = pts.Max(p => p.Y) - pts.Min(p => p.Y), size = Math.Max(w, h);
            if (size < 0.001) return null;
            double cx = pts.Average(p => p.X), cy = pts.Average(p => p.Y);
            var norm = pts.Select(p => new Pt((p.X - cx) / size, (p.Y - cy) / size)).ToArray();
            var closed = Far(norm[0], norm[Count - 1]) < 0.3 && Math.Min(w, h) / size > 0.45;
            var ways = norm.Select((_, i) => {
                var a = closed ? norm[(i - 3 + Count) % Count] : norm[Math.Max(0, i - 3)];
                var b = closed ? norm[(i + 3) % Count] : norm[Math.Min(Count - 1, i + 3)];
                var d = Math.Max(Far(a, b), 1e-6);
                return new Pt((b.X - a.X) / d, (b.Y - a.Y) / d);
            }).ToArray();
            return new Prepared { Points = norm, Headings = ways, Length = Length(norm), Closed = closed };
        }

        static Pt[] Turn(Pt[] p, double a) => a == 0 ? p : p.Select(q => new Pt(q.X * Math.Cos(a) - q.Y * Math.Sin(a), q.X * Math.Sin(a) + q.Y * Math.Cos(a))).ToArray();

        /// <summary>1 is the same stroke, 0 is nothing like it.</summary>
        public static double Score(Prepared a, Prepared b) {
            if (a.Closed != b.Closed) return 0;
            var ratio = Math.Min(a.Length, b.Length) / Math.Max(a.Length, b.Length);
            if (ratio < (Math.Min(a.Length, b.Length) < 1.3 ? 0.92 : 0.68)) return 0;
            var best = double.PositiveInfinity;
            for (var degrees = -14; degrees <= 14; degrees += 7) {
                Pt[] turned = Turn(a.Points, degrees * Math.PI / 180), ways = Turn(a.Headings, degrees * Math.PI / 180);
                if (!a.Closed) { best = Math.Min(best, Apart(turned, ways, b, 0, best)); continue; }
                // A closed shape may start anywhere and go either way round.
                Pt[] back = turned.Reverse().ToArray(), backWays = ways.Reverse().Select(p => new Pt(-p.X, -p.Y)).ToArray();
                for (var shift = 0; shift < Count; shift += 2) {
                    best = Math.Min(best, Apart(turned, ways, b, shift, best));
                    best = Math.Min(best, Apart(back, backWays, b, shift, best));
                }
            }
            return Math.Max(0, 1 - best / (0.32 + 0.10 * Math.Min(b.Length, 4)));
        }

        static double Apart(Pt[] pts, Pt[] ways, Prepared b, int shift, double limit) {
            double stop = limit * Count, sum = 0;
            for (var i = 0; i < Count; i++) {
                var k = (i + shift) % Count;
                sum += Far(pts[k], b.Points[i]) + 0.16 * (1 - (ways[k].X * b.Headings[i].X + ways[k].Y * b.Headings[i].Y));
                if (sum > stop) return double.PositiveInfinity;
            }
            return sum / Count;
        }

        public static PadShape Match(IList<Pt> stroke, List<Template> templates, double strictness) {
            var mine = Prepare(stroke);
            if (mine == null) return null;
            var ranked = templates.Where(t => t.Strokes.Count > 0).Select(t => new { t.Shape, Score = t.Strokes.Max(s => Score(mine, s)) }).OrderByDescending(r => r.Score).ToList();
            if (ranked.Count == 0 || ranked[0].Score < 0.70 + 0.16 * strictness) return null;
            // When two shapes are nearly as likely, do nothing instead of guessing.
            return ranked.Count > 1 && ranked[0].Score - ranked[1].Score < 0.03 + 0.05 * strictness ? null : ranked[0].Shape;
        }

        /// <summary>The shape a new drawing looks too much like, if there is one.</summary>
        public static PadShape Clash(IList<Pt> stroke, IEnumerable<PadShape> shapes) {
            var mine = Prepare(stroke);
            return mine == null ? null : Templates(shapes).FirstOrDefault(t => t.Strokes.Any(s => Score(mine, s) > 0.72))?.Shape;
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
