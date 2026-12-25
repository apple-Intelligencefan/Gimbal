using System;
using System.Collections.Generic;
using System.Linq;

namespace Gimbal {
    /// <summary>A color the way a screen shows it: red, green and blue from 0 to 1 in sRGB.</summary>
    public struct Tint {
        public double R, G, B;
        public Tint(double r, double g, double b) { R = Keep(r); G = Keep(g); B = Keep(b); }
        static double Keep(double v) => double.IsNaN(v) ? 0 : Math.Min(1, Math.Max(0, v));

        public static Tint? Read(string hex) {
            var s = (hex ?? "").Trim().TrimStart('#');
            if (s.Length != 6 || !int.TryParse(s, System.Globalization.NumberStyles.AllowHexSpecifier, null, out var v)) return null;
            return new Tint(((v >> 16) & 255) / 255.0, ((v >> 8) & 255) / 255.0, (v & 255) / 255.0);
        }

        static int Byte(double v) => (int)Math.Round(Keep(v) * 255, MidpointRounding.AwayFromZero);
        /// <summary>Six signs, without the #.</summary>
        public string Hex => Byte(R).ToString("X2") + Byte(G).ToString("X2") + Byte(B).ToString("X2");
        public string Rgb => $"rgb({Byte(R)}, {Byte(G)}, {Byte(B)})";
        public string Hsl {
            get {
                double top = Math.Max(R, Math.Max(G, B)), low = Math.Min(R, Math.Min(G, B)), d = top - low, l = (top + low) / 2, h = 0;
                if (d > 0) h = top == R ? (G - B) / d : top == G ? 2 + (B - R) / d : 4 + (R - G) / d;
                if (h < 0) h += 6;
                var s = d <= 0 ? 0 : d / (1 - Math.Abs(2 * l - 1));
                return $"hsl({(int)Math.Round(h * 60) % 360}, {Math.Round(s * 100)}%, {Math.Round(l * 100)}%)";
            }
        }

        /// <summary>Light adds up in these figures, and not in the ones of the screen.</summary>
        public static double Linear(double v) => v <= 0.04045 ? v / 12.92 : Math.Pow((v + 0.055) / 1.055, 2.4);
        public static double Screen(double v) => v <= 0.0031308 ? v * 12.92 : 1.055 * Math.Pow(v, 1 / 2.4) - 0.055;
        public double Shine => 0.2126 * Linear(R) + 0.7152 * Linear(G) + 0.0722 * Linear(B);

        /// <summary>How light it looks, from 0 to 100, and how far it is from gray in two directions.</summary>
        public (double l, double a, double b) Lab {
            get {
                double r = Linear(R), g = Linear(G), b = Linear(B);
                double F(double t) => t > 0.008856 ? Math.Pow(t, 1.0 / 3) : 7.787 * t + 16.0 / 116;
                double x = F((0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.9505), y = F(0.2126 * r + 0.7152 * g + 0.0722 * b), z = F((0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.089);
                return (116 * y - 16, 500 * (x - y), 200 * (y - z));
            }
        }

        /// <summary>Under 2 nobody sees the difference, over 10 everybody does.</summary>
        public double Away(Tint o) {
            var p = Lab;
            var q = o.Lab;
            return Math.Sqrt((p.l - q.l) * (p.l - q.l) + (p.a - q.a) * (p.a - q.a) + (p.b - q.b) * (p.b - q.b));
        }

        public bool WantsWhite => Lab.l < 62;

        /// <summary>One color out of a few, in light and not in screen figures.</summary>
        public static Tint Blend(IEnumerable<Tint> some) {
            var all = some.ToList();
            if (all.Count == 0) return new Tint();
            return new Tint(Screen(all.Average(t => Linear(t.R))), Screen(all.Average(t => Linear(t.G))), Screen(all.Average(t => Linear(t.B))));
        }

        /// <summary>The middle value of every channel, so a glare, a seam or a finger does not count.</summary>
        public static Tint Middle(IEnumerable<Tint> some) {
            var all = some.ToList();
            double M(Func<Tint, double> f) => all.Select(f).OrderBy(v => v).ElementAt(all.Count / 2);
            return new Tint(M(t => t.R), M(t => t.G), M(t => t.B));
        }

        /// <summary>The nearest name people use for it.</summary>
        public string Name { get { var me = this; return names.OrderBy(n => n.tint.Away(me)).First().name; } }

        static readonly (string name, Tint tint)[] names = new[] {
            "White FFFFFF", "Cream FFF4D6", "Ivory F4EEDF", "Light Gray D0D0D0", "Gray 8C8C8C", "Dark Gray 4A4A4A", "Black 0B0B0B",
            "Red E0231C", "Dark Red 8A1512", "Coral FF6F55", "Salmon F9A08B", "Orange FF8A1E", "Amber FFB81C", "Peach FFCBA4",
            "Yellow FFE11A", "Lemon FFF27A", "Gold C79A2B", "Mustard B98A17", "Olive 6F7220", "Lime A6DB2A", "Light Green 9BE29B",
            "Green 26A53A", "Dark Green 14542A", "Mint A9EBD0", "Teal 14807E", "Turquoise 2CCFC4", "Cyan 25C8F2", "Sky Blue 7DBEF2",
            "Blue 1F5FE0", "Dark Blue 15306E", "Navy 0F1C40", "Indigo 3F35A6", "Lavender C5B5F2", "Purple 7D35C2", "Dark Purple 3F1A5E",
            "Magenta D32BB5", "Pink FF8AC0", "Light Pink FFCFE0", "Hot Pink FF2F86", "Wine 6B1631", "Brown 744524", "Dark Brown 3C2415",
            "Tan CDA277", "Copper BC6A3C", "Beige E5D3B3",
        }.Select(s => (s.Substring(0, s.Length - 7), Read(s.Substring(s.Length - 6)).Value)).ToArray();
    }

    /// <summary>One camera picture as 16 by 12 colors. The rest of the picture is never looked at, and nothing is kept.</summary>
    public sealed class Shot {
        public const int Wide = 16, High = 12;
        /// <summary>Paper sends back a little less than all light.</summary>
        public const double PaperWhite = 0.86;
        public readonly Tint[] Cells = new Tint[Wide * High];
        public Tint Middle { get; private set; }
        /// <summary>How much the pieces in the middle differ. A sheet of paper is even, a face is not.</summary>
        public double Spread { get; private set; }

        static readonly int[] inner = Enumerable.Range(0, Wide * High).Where(i => i % Wide >= 6 && i % Wide <= 9 && i / Wide >= 4 && i / Wide <= 7).ToArray();
        static readonly int[] outer = Enumerable.Range(0, Wide * High).Where(i => i % Wide <= 3 || i % Wide >= 12 || i / Wide <= 1 || i / Wide >= 10).ToArray();

        public Shot(Func<int, int, Tint> cell) {
            for (var i = 0; i < Cells.Length; i++) Cells[i] = cell(i % Wide, i / Wide);
            var mid = inner.Select(i => Cells[i]).ToList();
            var m = Tint.Middle(mid);
            Middle = m;
            // The worst fifth may be anything.
            Spread = mid.Select(t => t.Away(m)).OrderBy(d => d).ElementAt(mid.Count * 4 / 5);
        }

        /// <summary>Out of a picture with four bytes per dot: blue, green, red and nothing.</summary>
        public static Shot Read(byte[] dots, int width, int height) => new Shot((c, r) => {
            int blue = 0, green = 0, red = 0;
            for (var y = 0; y < 5; y++)
                for (var x = 0; x < 5; x++) {
                    var at = (((r * 5 + y) * 2 + 1) * height / (High * 10) * width + ((c * 5 + x) * 2 + 1) * width / (Wide * 10)) * 4;
                    blue += dots[at]; green += dots[at + 1]; red += dots[at + 2];
                }
            return new Tint(red / 6375.0, green / 6375.0, blue / 6375.0);
        });

        /// <summary>White paper around the thing in the middle. It has to be new: a white wall that was already there has another light on it.</summary>
        public Tint? Paper(Shot room, out bool glare) {
            glare = false;
            var bright = outer.OrderByDescending(i => Cells[i].Shine).Take(outer.Length * 3 / 10).Select(i => Cells[i]);
            var white = Tint.Middle(bright);
            var (l, a, b) = white.Lab;
            // Every camera gives white its own shade, so it only has to be light and not clearly colorful.
            if (l < 45 || Math.Sqrt(a * a + b * b) > 30) return null;
            var like = outer.Where(i => Cells[i].Away(white) < 9).ToList();
            if (like.Count < outer.Length * 35 / 100) return null;
            if (room != null && like.Count(i => room.Cells[i].Away(Cells[i]) > 6) < like.Count * 6 / 10) return null;
            var paper = Tint.Middle(like.Select(i => Cells[i]));
            // A channel that is full tells nothing anymore.
            if (Math.Max(paper.R, Math.Max(paper.G, paper.B)) > 0.985) { glare = true; return null; }
            return paper;
        }

        /// <summary>Both get the same light and the same moods of the camera, so what is left is the color itself.</summary>
        public static Tint Against(Tint thing, Tint paper) {
            double One(double t, double p) => Tint.Screen(Math.Min(1, Tint.Linear(t) / Math.Max(0.01, Tint.Linear(p)) * PaperWhite));
            return new Tint(One(thing.R, paper.R), One(thing.G, paper.G), One(thing.B, paper.B));
        }
    }

    /// <summary>Looks at one picture after the other, and says when you hold something still in front of the camera.</summary>
    public sealed class Watcher {
        public enum Is { Room, Waiting, TakeAway, TooClose, NoPaper, Glare, Holding, Found }
        public Is Now { get; private set; } = Is.Room;
        /// <summary>From 0 to 1, how long it has been still.</summary>
        public double Part { get; private set; }
        public Tint Color { get; private set; }
        /// <summary>Measured against white paper. Without it, a camera only guesses.</summary>
        public bool Exact { get; private set; }
        public Tint Live { get; private set; } = new Tint(1, 1, 1);
        /// <summary>Without paper is fine too.</summary>
        public bool Rough;
        const int Needs = 14;

        List<Shot> room = new List<Shot>();
        readonly List<Tint> held = new List<Tint>();
        bool knows, exact;
        Tint? gone;
        int seen, away, missed;

        public Is Look(Shot s) {
            seen++;
            Live = s.Middle;
            // The first pictures of a camera are still getting used to the light.
            if (seen <= 8) return Now;
            if (!knows) {
                room = room.Skip(Math.Max(0, room.Count - 5)).Concat(new[] { s }).ToList();
                var light = room.Select(r => r.Middle.Lab.l).ToList();
                knows = room.Count == 6 && (light.Max() - light.Min() < 2.5 || seen >= 48);
                return Now = knows ? Is.Waiting : Is.Room;
            }
            var paper = s.Paper(room[room.Count - 1], out var glare);
            var good = paper != null;
            var tint = good ? Shot.Against(s.Middle, paper.Value) : s.Middle;
            Live = tint;
            var same = !good && !glare && room.All(r => r.Middle.Away(s.Middle) < 9 && Math.Abs(r.Spread - s.Spread) < 6);
            if (gone != null) {
                var other = same || s.Spread > 9 || gone.Value.Away(tint) > 7;
                away = other ? away + 1 : 0;
                // The camera drifts, so the same thing slowly gets another color. Only a jump is something new.
                if (!other) gone = tint;
                if (away < 5) return Now = Is.TakeAway;
                gone = null;
            }
            if (glare) return Stop(Is.Glare);
            if (!good && s.Middle.Lab.l < 7 && s.Spread < 6) return Stop(Is.TooClose);
            if (same || s.Spread >= 9) return Stop(Is.Waiting);
            if (!good && !Rough) {
                // A finger over the paper for a moment is no reason to start again.
                if (held.Count > 0 && ++missed <= 3) return Now;
                return Stop(Is.NoPaper);
            }
            missed = 0;
            if (held.Count > 0 && (exact != good || held[held.Count - 1].Away(tint) > 5)) held.Clear();
            exact = good;
            held.Add(tint);
            // Only the paper, and nothing on it yet. White is a color too, but it takes a little longer.
            var needs = good && tint.Away(Blank) < 4 ? Needs * 3 : Needs;
            Part = Math.Min(1, held.Count / (double)needs);
            if (held.Count < needs) return Now = Is.Holding;
            Color = Tint.Blend(held.Skip(held.Count - Needs / 2 - 1));
            Exact = good;
            return Now = Is.Found;
        }

        static readonly Tint Blank = new Tint(Tint.Screen(Shot.PaperWhite), Tint.Screen(Shot.PaperWhite), Tint.Screen(Shot.PaperWhite));

        Is Stop(Is why) { held.Clear(); missed = 0; Part = 0; return Now = why; }

        /// <summary>Ready for the next one. The room is still the same.</summary>
        public void Again(Tint? after = null) {
            held.Clear();
            gone = after;
            away = 0;
            Part = 0;
            Now = !knows ? Is.Room : after == null ? Is.Waiting : Is.TakeAway;
        }
    }
}
