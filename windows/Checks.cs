using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace Gimbal {
    /// <summary>Gimbal.exe --check file.txt: tries the logic and writes down what went wrong.</summary>
    static class Checks {
        static readonly StringBuilder said = new StringBuilder();
        static int good, bad;

        static void Expect(bool ok, string what) {
            if (ok) good++; else { bad++; said.AppendLine("  WRONG: " + what); }
        }

        static void Try(string name, Action a) {
            try { a(); } catch (Exception e) { bad++; said.AppendLine("  STOPPED in " + name + ": " + e); }
        }

        public static int Run(string path) {
            Try("settings", Settings);
            Try("shapes", Shapes);
            Try("letters", Letters);
            Try("new pages", Fresh);
            Try("pad", Pad);
            Try("keys", ShortCuts);
            Try("updates", Updates);
            Try("windows", Windows_);
            Try("walls", Walls_);
            Try("clipboard", Clips);
            Try("color scan", Scans);
            Try("tutorials", Guides_);
            Try("backgrounds", Backs_);
            Try("widgets", Widgets);
            Try("pages", Pages);
            var line = good + " of " + (good + bad) + " checks passed";
            said.AppendLine("  " + line);
            if (path != null) File.WriteAllText(path, said.ToString());
            return bad == 0 ? 0 : 1;
        }

        static void Settings() {
            var c = new Config();
            c.Added.Add("dock"); c.On.Add("dock"); c.Pad.Edge = 0.2; c.Choices.Note = "Hé \"you\"\n2";
            c.Pad.Row1[0].Tap = new PadAction("typeText", "a+b");
            var back = Store.Read(Store.Json.Serialize(c));
            Expect(back.IsOn("dock") && back.Pad.Edge == 0.2 && back.Choices.Note == c.Choices.Note && back.Pad.Row1[0].Tap.Value == "a+b" && back.Pad.Row1.Count == 3, "settings survive a round trip");
            Expect(back.Pad.Drawn.Count == c.Pad.Drawn.Count && back.Pad.Drawn[0].Samples[0].Length == c.Pad.Drawn[0].Samples[0].Length, "drawings survive a round trip");
            Expect(back.Dock.Gadgets.Count == 3 && back.Notch.Tabs.Count == c.Notch.Tabs.Count, "lists do not grow each time they are read");
            Expect(Store.Read("{}").Pad.Key == "rightCtrl" && Store.Read("{\"Pad\":null,\"Added\":[\"nonsense\"],\"On\":[\"dock\"]}").On.Count == 0, "a half file gives something usable");
            Expect(Store.Read("{\"Dock\":{\"Size\":9000}}").Dock.Size == 96, "sizes stay between their limits");
            Expect(!new Config().On.Any() && !new Config().Added.Any(), "a fresh Gimbal has everything off");
        }

        /// <summary>A webcam with moods: its white balance and brightness keep moving, and its colors lean over.</summary>
        sealed class FakeCam {
            readonly Random r;
            public double Time, Curve = 2.4, Red = 1, Green = 1, Blue = 1, Shine = 1;
            public FakeCam(int seed) { r = new Random(seed); }
            double Out(double light, double gain) { var v = Math.Min(1, light * gain * Shine); return (Curve == 0 ? Tint.Screen(v) : Math.Pow(v, 1 / Curve)) + (r.NextDouble() - 0.5) * 0.012; }
            public Tint See(Tint thing, double light) => new Tint(Out(Tint.Linear(thing.R) * light, Red), Out(Tint.Linear(thing.G) * light, Green), Out(Tint.Linear(thing.B) * light, Blue));
            public void Drift() { Time += 0.066; Red = 0.92 + 0.22 * Math.Sin(Time / 2.1); Blue = 1.08 + 0.25 * Math.Cos(Time / 1.7); Shine = 0.86 + 0.12 * Math.Sin(Time / 1.3); }
        }

        static void Scans() {
            var copper = Tint.Read("#D98A5B").Value;
            Expect(copper.Hex == "D98A5B" && Tint.Read("12345") == null && Tint.Read("GGGGGG") == null && Tint.Read(null) == null, "reads and writes a color code");
            Expect(copper.Rgb == "rgb(217, 138, 91)" && Tint.Read("FF0000").Value.Hsl == "hsl(0, 100%, 50%)" && Tint.Read("808080").Value.Hsl == "hsl(0, 0%, 50%)", "writes the other codes");
            Expect(Tint.Read("E0231C").Value.Name == "Red" && Tint.Read("1F5FE0").Value.Name == "Blue" && Tint.Read("15306E").Value.WantsWhite && !Tint.Read("FFE11A").Value.WantsWhite, "knows the names of colors");
            var roomRandom = new Random(3);
            var room = Enumerable.Range(0, Shot.Wide * Shot.High).Select(i => new Tint(0.15 + roomRandom.NextDouble() * 0.4, 0.15 + roomRandom.NextDouble() * 0.35, 0.12 + roomRandom.NextDouble() * 0.3)).ToArray();
            Shot Room(FakeCam cam) { cam.Drift(); return new Shot((c, r) => cam.See(room[r * Shot.Wide + c], 0.5)); }
            var paper = Tint.Read("F0F0F0").Value;
            // The thing in the middle, a hand below it, and paper around it that gets a little less light to the sides.
            Shot Held(FakeCam cam, Tint thing, bool sheet) { cam.Drift(); return new Shot((c, r) => c >= 5 && c <= 10 && r >= 3 && r <= 8 ? cam.See(thing, 0.8) : c >= 6 && c <= 9 && r > 8 ? cam.See(Tint.Read("C08060").Value, 0.7) : sheet ? cam.See(paper, 0.8 - Math.Abs(c - 7.5) * 0.008) : cam.See(room[r * Shot.Wide + c], 0.5)); }
            double worst = 0, sum = 0, before = 0;
            var tried = 0;
            foreach (var hex in new[] { "C8281E", "F2B632", "2C8C6A", "3A62C9", "8E3FA8", "D98A5B", "222222", "808080", "E8B7C8", "14542A" })
                foreach (var curve in new[] { 0, 2.2 }) {
                    var cam = new FakeCam(tried + 1) { Curve = curve };
                    var eye = new Watcher();
                    for (var i = 0; i < 60; i++) eye.Look(Room(cam));
                    var state = eye.Now;
                    Shot last = null;
                    for (var i = 0; i < 80 && state != Watcher.Is.Found; i++) state = eye.Look(last = Held(cam, Tint.Read(hex).Value, true));
                    Expect(state == Watcher.Is.Found && eye.Exact, hex + " is found on white paper");
                    var off = eye.Color.Away(Tint.Read(hex).Value);
                    worst = Math.Max(worst, off); sum += off; before += last.Middle.Away(Tint.Read(hex).Value); tried++;
                }
            Expect(sum / tried < 3.5 && worst < 9, $"a camera with moods still gives the right color ({sum / tried:0.0} off, worst {worst:0.0}, without paper {before / tried:0.0})");
            Expect(before / tried > 2 * sum / tried, "white paper makes it better");
            var one = new FakeCam(9);
            var watch = new Watcher();
            for (var i = 0; i < 60; i++) watch.Look(Room(one));
            Expect(watch.Now == Watcher.Is.Waiting, "a room is no color");
            Watcher.Is now = watch.Now;
            for (var i = 0; i < 30; i++) now = watch.Look(Held(one, copper, false));
            Expect(now == Watcher.Is.NoPaper, "asks for white paper");
            watch.Rough = true;
            for (var i = 0; i < 80 && now != Watcher.Is.Found; i++) now = watch.Look(Held(one, copper, false));
            Expect(now == Watcher.Is.Found && !watch.Exact, "and scans without it when you want that, but says so");
            watch.Again(watch.Color);
            for (var i = 0; i < 30; i++) now = watch.Look(Held(one, copper, false));
            Expect(now == Watcher.Is.TakeAway, "the same scan does not count twice");
            var dots = new byte[640 * 480 * 4];
            for (var i = 0; i < 640 * 480; i++) { dots[i * 4] = 40; dots[i * 4 + 1] = 90; dots[i * 4 + 2] = (byte)(i % 640 < 320 ? 200 : 100); }
            var read = Shot.Read(dots, 640, 480);
            Expect(read.Cells[0].Hex == "C85A28" && read.Cells[Shot.Wide - 1].Hex == "645A28" && read.Cells[Shot.Wide * Shot.High - 1].Hex == "645A28", "reads the dots of a picture");
            var kept = Store.Now.Scan.Past;
            Store.Now.Scan.Past = new List<string>();
            foreach (var hex in new[] { "C8281E", "3A62C9", "C8281E" }) ScanPart.Remember(hex);
            var list = string.Join(" ", Store.Now.Scan.Past);
            ScanPart.Remember("2C8C6A", "3A62C9");
            Expect(list == "C8281E 3A62C9" && string.Join(" ", Store.Now.Scan.Past) == "C8281E 2C8C6A", "a color is in the history once, and a better scan takes its place");
            for (var i = 0; i < 90; i++) ScanPart.Remember(i.ToString("X6"));
            Expect(Store.Now.Scan.Past.Count == 60, "the history has an end");
            Store.Now.Scan.Past = kept;
            Expect(ScanPart.Link("AB12CD") == "https://www.colorhexa.com/ab12cd", "links to a page of the color");
        }

        static void Letters() {
            var letters = Library.All.Where(a => a.name.Length == 1).Select(a => Library.Shape(a.name, new PadAction("search"))).ToList();
            Expect(letters.Count == 26 && Library.All.Select(a => a.name).Distinct().Count() == Library.All.Length, "every letter is there");
            var templates = Recognizer.Templates(letters);
            var random = new Random(8);
            double Roll(double a, double b) => a + (b - a) * random.NextDouble();
            int right = 0, all = 0;
            foreach (var one in letters) for (var n = 0; n < 12; n++) {
                double turn = Roll(-0.14, 0.14), big = Roll(0.4, 1), wide = Roll(0.8, 1.25);
                var line = Recognizer.Unpack(one.Samples[0]).Select(q => {
                    double x = (q.X - 0.5) * wide * big, y = (q.Y - 0.5) * big;
                    return new Pt(0.5 + x * Math.Cos(turn) - y * Math.Sin(turn) + Roll(-0.006, 0.006), 0.5 + x * Math.Sin(turn) + y * Math.Cos(turn) + Roll(-0.006, 0.006));
                }).ToList();
                all++;
                if (Recognizer.Match(line, templates, 0.5, true)?.Name == one.Name) right++;
            }
            Expect(right > all * 0.95, "reads drawn letters, " + right + " of " + all);
            var pair = Recognizer.Pair(Recognizer.Unpack(letters[2].Samples[0]), Recognizer.Unpack(letters[14].Samples[0]));
            Expect(pair.from.Count == pair.to.Count && pair.from.Count > 20, "one drawing can turn into another");
        }

        static void Fresh() {
            Expect(WhatsNew.All[0].version == About.Version, "this version has its news");
            Expect(Feedback.Link("Idea", "More & more + #1", "a=b\n&title=x", "Gimbal 1").StartsWith("https://github.com/apple-Intelligencefan/Gimbal/issues/new?title=Idea%3A%20More%20%26%20more%20%2B%20%231&body=a%3Db%0A%26title%3Dx"), "feedback arrives the way you wrote it");
            var end = DesktopMap.Settle(5000, -40, "small", new Size(1440, 860));
            Expect(end.X == 1440 - 164 && end.Y == 0, "a widget stays on the screen");
            Expect(DesktopMap.Settle(131, 149, "small", new Size(1440, 860)) == new Point(140, 140), "a widget lines up");
            Expect(Music.Mine("spotify", "SpotifyAB.SpotifyMusic_zpdn!Spotify") && Music.Mine("applemusic", "AppleInc.AppleMusicWin") && !Music.Mine("spotify", "Chrome"), "finds the app you chose");
            var c = Store.Now;
            foreach (var skin in new[] { "light", "color", "system", "dark" }) { c.Skin = skin; Look.Use(c); Expect(Math.Abs(Look.Bright(Look.Sand) - Look.Bright(Look.Ink)) > 0.35, "letters can be read in " + skin); }
        }

        static void Shapes() {
            var templates = Recognizer.Templates(Starter.Shapes());
            var random = new Random(4);
            int right = 0, all = 0;
            foreach (var s in Starter.Shapes()) {
                for (var i = 0; i < 25; i++) {
                    var turn = (random.NextDouble() - 0.5) * 0.3;
                    double sx = 0.5 + random.NextDouble() * 0.6, sy = sx * (0.88 + random.NextDouble() * 0.24);
                    var p = Recognizer.Unpack(s.Samples[0]).Select(q => {
                        double x = (q.X - 0.5) * sx + (random.NextDouble() - 0.5) * 0.02, y = (q.Y - 0.5) * sy + (random.NextDouble() - 0.5) * 0.02;
                        return new Pt(0.5 + x * Math.Cos(turn) - y * Math.Sin(turn), 0.5 + x * Math.Sin(turn) + y * Math.Cos(turn));
                    }).ToList();
                    all++;
                    if (Recognizer.Match(p, templates, 0.5)?.Name == s.Name) right++;
                }
            }
            said.AppendLine("  " + right + " of " + all + " sloppy shapes recognized");
            // Circles the way a finger makes them: oval, crooked, from anywhere, not quite closed or too far.
            double Roll(double a, double b) => a + (b - a) * random.NextDouble();
            int round = 0, other = 0;
            for (var n = 0; n < 200; n++) {
                double turns = Roll(0.86, 1.18) * (n % 2 == 0 ? 1 : -1), start = Roll(0, 6.28), flat = Roll(0.6, 1), tilt = Roll(0, 3.14), grow = Roll(-0.16, 0.16), size = Roll(0.15, 0.4);
                var steps = (int)Roll(24, 100);
                var hit = Recognizer.Match(Enumerable.Range(0, steps + 1).Select(i => {
                    double part = (double)i / steps, angle = start + part * turns * 2 * Math.PI, far = size * (1 + grow * (part - 0.5)), x = far * Math.Cos(angle), y = far * Math.Sin(angle) * flat;
                    return new Pt(x * Math.Cos(tilt) - y * Math.Sin(tilt) + Roll(-0.002, 0.002), x * Math.Sin(tilt) + y * Math.Cos(tilt) + Roll(-0.002, 0.002));
                }).ToList(), templates, 0.5);
                if (hit?.Name == "Circle") round++; else if (hit != null) other++;
            }
            said.AppendLine("  " + round + " of 200 circles like a finger makes them");
            Expect(round >= 184 && other <= 2, "recognizes a circle that is not perfect (" + round + ", " + other + " wrong)");
            Expect(right >= all * 0.97, "recognizes sloppy shapes");
            var noise = Enumerable.Range(0, 60).Select(i => new Pt(random.NextDouble(), random.NextDouble())).ToList();
            Expect(Recognizer.Match(noise, templates, 0.5) == null, "scribbles are nothing");
            Expect(Recognizer.Match(new List<Pt> { new Pt(0.5, 0.5) }, templates, 0.5) == null, "one point is nothing");
        }

        static void Pad() {
            var set = new PadSettings();
            var e = new PadEngine(set);
            Expect(e.ZoneAt(new Pt(0.02, 0.5)) == Zone.Left && e.ZoneAt(new Pt(0.98, 0.5)) == Zone.Right && e.ZoneAt(new Pt(0.5, 0.03)) == Zone.Bottom && e.ZoneAt(new Pt(0.5, 0.95)) == Zone.Buttons, "knows the edges");
            set.Left.Kind = "off";
            Expect(e.ZoneAt(new Pt(0.02, 0.5)) != Zone.Left, "an edge that is off is no edge");
            foreach (var a in Actions.All) Expect(a.Title != "" && a.Glyph != "", a.Id + " has a name and a picture");
            Expect(Actions.All.Select(a => a.Id).Distinct().Count() == Actions.All.Length, "every action has its own name");
            foreach (var s in Starter.Shapes()) Expect(Actions.Of(s.Action.Kind).Id == s.Action.Kind, s.Name + " does something that exists");
            // A drawing waits for the key, and a tap takes it back.
            var done = new List<string>();
            Actions.Instead = a => done.Add(a.Kind);
            var pad = new PadEngine(new PadSettings());
            string formed = null;
            pad.Form = (line, shape) => formed = shape.Name;
            void Draw(params double[] c) { for (var i = 0; i <= 20; i++) pad.Frame(new List<Finger> { new Finger { Id = 1, X = c[0] + (c[2] - c[0]) * i / 20, Y = c[1] + (c[3] - c[1]) * i / 20 } }); pad.Frame(new List<Finger>()); }
            Draw(0.5, 0.35, 0.5, 0.65);
            Expect(formed == "Line Up" && pad.Ready != null && done.Count == 0, "a drawing waits for the key");
            pad.Release();
            Expect(done.SequenceEqual(new[] { "taskView" }) && pad.Ready == null, "letting go runs it once");
            Draw(0.3, 0.5, 0.7, 0.5);
            Draw(0.5, 0.5, 0.5, 0.5);
            pad.Release();
            Expect(done.Count == 1, "a tap takes it back");
            pad.Set.OnRelease = false;
            Draw(0.3, 0.5, 0.7, 0.5);
            Expect(done.Count == 2 && done[1] == "forward", "or it runs at once, when you want that");
            Actions.Instead = null;
            foreach (var b in set.Row1) Expect(Actions.Of(b.Tap.Kind).Id == b.Tap.Kind && Actions.Of(b.Hold.Kind).Id == b.Hold.Kind, "buttons do something that exists");
        }

        static void ShortCuts() {
            Expect(Keys.Codes("ctrl+shift+v").SequenceEqual(new[] { 0x11, 0x10, 0x56 }), "reads a shortcut");
            Expect(Keys.Codes("win+F12").SequenceEqual(new[] { 0x5B, 0x7B }) && Keys.Codes("ctrl++").SequenceEqual(new[] { 0x11, 0xBB }), "reads F12 and plus");
            Expect(Keys.Codes("banana") == null && Keys.Codes("") == null, "nonsense is no shortcut");
            foreach (var p in Snap.Standard()) Expect(p.Value == "" || Keys.Codes(p.Value) != null, p.Key + " has a real shortcut");
            foreach (var n in new[] { 0x41, 0x35, 0x70, 0x25, 0x20, 0xBC }) Expect(Keys.Codes(Keys.Name(n)).Single() == n, "names key " + n);
            Expect(Snap.Standard().Values.Where(v => v != "").Distinct().Count() == Snap.Standard().Values.Count(v => v != ""), "no shortcut twice");
        }

        static void Updates() {
            var sum = new string('a', 64);
            var r = Updater.Read("version=1.4.0\r\nsha256=" + sum + "\r\nnotes=New\r\n");
            Expect(r?.version == "1.4.0" && r?.sha == sum && r?.notes == "New", "reads the list");
            Expect(Updater.Read("version=1.4.0") == null && Updater.Read("<html>") == null && Updater.Read("version=1.4.0;x\nsha256=" + sum) == null && Updater.Read(null) == null, "refuses an odd list");
            Expect(Updater.Newer("1.10.0", "1.9.9") && !Updater.Newer("1.2.0", "1.2.0") && !Updater.Newer("1.1.9", "1.2.0"), "knows what is newer");
            var f = Path.GetTempFileName();
            File.WriteAllText(f, "abc");
            Expect(Updater.Hash(f) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", "counts the SHA-256");
            File.Delete(f);
        }

        static void Windows_() {
            var area = new Native.RECT { Left = 100, Top = 0, Right = 1100, Bottom = 800 };
            var now = new Native.RECT { Left = 200, Top = 100, Right = 600, Bottom = 400 };
            foreach (var p in Snap.Places.Where(p => p.id != "back")) {
                var r = Snap.Place(p.id, area, now, 8);
                Expect(r.Left >= area.Left + 4 && r.Top >= 4 && r.Right <= area.Right - 4 && r.Bottom <= area.Bottom - 4 && r.Width > 100 && r.Height > 100, p.title + " stays on the screen");
            }
            Native.RECT left = Snap.Place("left", area, now, 8), right = Snap.Place("right", area, now, 8);
            Expect(left.Left == 108 && right.Left - left.Right == 8 && right.Right == 1092, "the gap is the same everywhere: " + (right.Left - left.Right));
        }

        static void Guides_() {
            foreach (var p in PartInfo.All) {
                var g = Guide.Of(p.Id);
                Expect(g != null && g.Steps.Count >= 3 && g.Tips.Count > 0 && g.Help.Count > 0, p.Title + " has a tutorial");
            }
            Expect(Guide.All.Any(g => g.Id == "start") && Guide.All.All(g => g.Id == "start" || g.Part != null), "only tutorials of apps that Windows has");
            foreach (var g in Guide.All) foreach (var s in g.Steps) {
                var pen = new DrawingVisual();
                using (var d = pen.RenderOpen()) foreach (var t in new[] { 0, 0.3, 0.77, 1 }) foreach (var one in s.Scene) one.Draw(d, t, 1, 1);
                Expect(!pen.ContentBounds.IsEmpty && !Guide.Words(s.Line).Contains("{") && s.Seconds > 1, g.Name + ", " + s.Title);
                foreach (var word in new[] { "\u2318", "\u2325", "Finder", "macOS", "your Mac", "System Settings" }) Expect(!s.Line.Contains(word) && !s.Scene.Any(x => (x.Text ?? "").Contains(word)), g.Name + " says nothing about a Mac: " + s.Title);
            }
            foreach (var g in Guide.All) foreach (var line in g.Tips.Concat(g.Help.Select(h => h.line))) Expect(!line.Contains("\u2318") && !line.Contains("macOS") && !line.Contains("your Mac"), g.Name + ": " + line);
        }

        static void Backs_() {
            foreach (var b in Backdrop.Kinds) {
                var e = new Backdrop(b.id);
                var a = Dots(Pictures.Draw(e, 200, 130));
                var again = new Backdrop(b.id) { T = 9.5 };
                Expect(a.Distinct().Count() > (b.id == "plain" ? 0 : 8), b.title + " is a background");
                Expect(b.id == "plain" || b.id == "glow" || !a.SequenceEqual(Dots(Pictures.Draw(again, 200, 130))), b.title + " moves");
            }
        }

        static void Walls_() {
            foreach (var s in Walls.Styles) {
                var a = Dots(Walls.Paint(s.id, Walls.Colors[0].Id, 160, 100));
                Expect(a.Distinct().Count() > 12, s.title + " is a picture");
                Expect(a.SequenceEqual(Dots(Walls.Paint(s.id, Walls.Colors[0].Id, 160, 100))), s.title + " is the same every time");
            }
            Expect(Walls.Styles.Length * Walls.Colors.Length == 720, "720 wallpapers");
            Expect(Walls.Styles.Select(s => s.id).Distinct().Count() == 30 && Walls.Colors.Select(c => c.Id).Distinct().Count() == 24, "every drawing and every color has its own name");
            foreach (var old in new[] { "peaks", "waves", "orbits", "dots", "rings", "stripes", "planet", "rocket", "aurora", "dunes" }) Expect(Walls.Styles.Any(s => s.id == Walls.Known(old)), "the old drawing " + old + " still exists");
            foreach (var old in new[] { "ember", "copper", "polar", "violet", "graphite", "sand", "dusk", "moss" }) Expect(Walls.Colors.Any(c => c.Id == Walls.Known(old)), "the old color " + old + " still exists");
            Expect(!Dots(Walls.Paint("city", "neon", 160, 100, 1)).SequenceEqual(Dots(Walls.Paint("city", "neon", 160, 100, 2))), "another number is another drawing");
        }

        static byte[] Dots(BitmapSource s) {
            var c = new FormatConvertedBitmap(s, PixelFormats.Bgr32, null, 0);
            var b = new byte[c.PixelWidth * c.PixelHeight * 4];
            c.CopyPixels(b, c.PixelWidth * 4, 0);
            return b;
        }

        static void Clips() {
            var secret = Encoding.UTF8.GetBytes("one two");
            var box = Lock.Close(secret);
            Expect(box != null && !box.SequenceEqual(secret) && Lock.Open(box).SequenceEqual(secret), "locks and opens");
            Expect(Lock.Open(new byte[] { 1, 2, 3 }) == null, "a broken file opens as nothing");
        }

        static void Widgets() {
            Expect(Gadget.All.Select(g => g.Id).Distinct().Count() == Gadget.All.Length, "every widget has its own name");
            foreach (var g in Gadget.All) Try(g.Title, () => { Pictures.Draw(Pictures.Widget(g, "small"), 170, 170); Expect(true, ""); });
            foreach (var t in Store.Now.Notch.Tabs.Concat(Store.Now.Dock.Gadgets)) Expect(Gadget.Find(t) != null, t + " exists");
        }

        static void Pages() {
            foreach (var p in PartInfo.All) Store.Now.Added.Add(p.Id);
            var w = new Launcher();
            foreach (var id in PartInfo.All.Select(p => p.Id).Concat(new[] { "welcome", "apps", "look", "test", "about" })) Try("page " + id, () => { w.Open(id); Pictures.Draw((FrameworkElement)w.Content, 1040, 720, true); Expect(true, ""); });
            w.Content = null;
            w.Close();
            Store.Now = new Config();
        }
    }

    /// <summary>Gimbal.exe --pictures folder: draws every screen with made-up contents, so changes can be looked at.</summary>
    static class Pictures {
        public static BitmapSource Draw(FrameworkElement e, double w, double h, bool only = false) {
            var size = new Size(w, h);
            e.Measure(size);
            e.Arrange(new Rect(size));
            e.UpdateLayout();
            // Lets everything that waits for a quiet moment finish first.
            Ui.Line.Invoke(() => { }, System.Windows.Threading.DispatcherPriority.ApplicationIdle);
            if (only) return null;
            var b = new RenderTargetBitmap((int)(w * 1.5), (int)(h * 1.5), 144, 144, PixelFormats.Pbgra32);
            b.Render(e);
            return b;
        }

        public static FrameworkElement Widget(Gadget g, string size) {
            return new Glass(g.Make().As(size), 24, 16);
        }

        static void Save(string dir, string name, FrameworkElement e, double w, double h) {
            try {
                var back = new Grid { Width = w, Height = h, Background = Look.B(Look.Ink) };
                var old = e.Parent as ContentControl;
                if (old != null) old.Content = null;
                back.Children.Add(e);
                var p = new PngBitmapEncoder();
                p.Frames.Add(BitmapFrame.Create(Draw(back, w, h)));
                using (var f = File.Create(Path.Combine(dir, name + ".png"))) p.Save(f);
                back.Children.Clear();
            } catch (Exception x) { File.AppendAllText(Path.Combine(dir, "trouble.txt"), name + ": " + x + "\r\n"); }
        }

        public static int Run(string dir) {
            Directory.CreateDirectory(dir);
            Store.Now.Motion = false;
            Store.Now.Choices.Todo = new List<TodoItem> { new TodoItem { Text = "Print the topper", Done = true }, new TodoItem { Text = "Pack for the trip" }, new TodoItem { Text = "Call Sam" } };
            Store.Now.Choices.Note = "Launch window opens at 21:40.";
            // Made-up numbers, never those of this PC.
            AI.Now = AI.Demo();
            Music.Pretend(new Music.Track { Title = "Night Launch", Artist = "The Example Band", Playing = true, MaySeek = true, Length = 214, At = 82 });
            Pulse.Cpu = 0.34; Pulse.Memory = 0.58; Pulse.Down = 4.2e6; Pulse.Up = 3.1e5; Pulse.BatteryLevel = 0.76; Pulse.DiskFree = 312e9; Pulse.DiskAll = 1e12;
            for (var i = 0; i < 80; i++) { Pulse.CpuPast.Add(0.3 + 0.22 * Math.Sin(i / 5.0) + 0.1 * Math.Sin(i / 1.7)); Pulse.DownPast.Add(2.5e6 + 2.2e6 * Math.Sin(i / 7.0)); }
            foreach (var id in new[] { "trackpad", "dock", "notch", "widgets" }) { Store.Now.Added.Add(id); Store.Now.On.Add(id); }
            var first = new Launcher();
            first.Open("apps");
            Save(dir, "page-first", (FrameworkElement)first.Content, 1180, 800);
            first.Close();
            Store.Now.Added.Clear(); Store.Now.On.Clear();
            foreach (var p in PartInfo.All) { Store.Now.Added.Add(p.Id); Store.Now.On.Add(p.Id); }
            foreach (var id in new[] { "apps", "welcome", "trackpad", "dock", "notch", "widgets", "windows", "clipboard", "wallpapers", "colors", "look", "test", "about", "news", "feedback", "guides" }) {
                var w = new Launcher();
                w.Open(id);
                Save(dir, "page-" + id, (FrameworkElement)w.Content, 1040, id == "trackpad" ? 1500 : 760);
                w.Close();
            }
            foreach (var id in new[] { "start", "trackpad", "island", "clipboard" }) { var w = new Launcher(); w.Read(id); Save(dir, "guide-" + id, (FrameworkElement)w.Content, 1040, 760); w.Close(); }
            foreach (var one in Backdrop.Kinds) { Store.Now.Back = one.id; var w = new Launcher(); w.Open("about"); Save(dir, "back-" + one.id, (FrameworkElement)w.Content, 1040, 700); w.Close(); }
            Store.Now.Back = "sea";
            Store.Now.Welcomed = true;
            Store.Now.SeenNews = "";
            foreach (var skin in new[] { "light", "color" }) {
                Store.Now.Skin = skin;
                Look.Use(Store.Now);
                foreach (var id in new[] { "apps", "widgets" }) { var w = new Launcher(); w.Open(id); Save(dir, "page-" + id + "-" + skin, (FrameworkElement)w.Content, 1040, 900); w.Close(); }
            }
            Store.Now.Skin = "dark";
            Look.Use(Store.Now);
            foreach (var what in new[] { "aim", "paper", "hold", "result", "denied" }) { var w = new ScanWindow(true); Save(dir, "scan-" + what, w.Show(what), 1440, 900); w.Close(); }
            var s = new SetupWindow();
            s.Show_.Time = 7.3;
            Save(dir, "setup", (FrameworkElement)s.Content, 620, 620);
            s.Close();
            var wall = new WrapPanel { Width = 1000 };
            foreach (var g in Gadget.All) { var e = Widget(g, "small"); e.Width = e.Height = 170; e.Margin = new Thickness(12); wall.Children.Add(e); }
            Save(dir, "widgets-small", wall, 1000, 1200);
            var wide = new WrapPanel { Width = 1160 };
            foreach (var g in Gadget.All) { var e = Widget(g, "medium"); e.Width = 356; e.Height = 170; e.Margin = new Thickness(12); wide.Children.Add(e); }
            Save(dir, "widgets-medium", wide, 1160, 2100);
            var tall = new WrapPanel { Width = 1160 };
            foreach (var g in Gadget.All.Where(g => g.Best == "large" || g.Id == "claude" || g.Id == "calendar" || g.Id == "activity")) { var e = Widget(g, "large"); e.Width = e.Height = 350; e.Margin = new Thickness(12); tall.Children.Add(e); }
            Save(dir, "widgets-large", tall, 1160, 760);
            var pad = new PadEngine(Store.Now.Pad);
            Save(dir, "pad", new PadView(pad) { Width = 420, Height = 262 }, 460, 300);
            var drawn = new PadView(pad) { Width = 420, Height = 262 };
            drawn.Form(Library.Points("a 0.5 0.5 0.13 0.2 58 300"), Library.Shape("C", new PadAction("search")));
            Save(dir, "pad-drawn", drawn, 460, 300);
            var walls = new WrapPanel { Width = 1000 };
            foreach (var one in Walls.Styles) walls.Children.Add(new Image { Source = Walls.Paint(one.id, Walls.Colors[(walls.Children.Count * 7) % Walls.Colors.Length].Id, 480, 270), Width = 240, Height = 135, Margin = new Thickness(5) });
            Save(dir, "wallpapers", walls, 1000, 1180);
            return File.Exists(Path.Combine(dir, "trouble.txt")) ? 1 : 0;
        }
    }
}
