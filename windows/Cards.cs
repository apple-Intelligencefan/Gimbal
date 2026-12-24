using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Shapes;
using System.Windows.Threading;

namespace Gimbal {
    /// <summary>One live widget. The Dock, the notch and the desktop all draw from this list.</summary>
    sealed class Gadget {
        public string Id, Title, Glyph, Group, Line, Best;
        public Func<Card> Make;
        static Gadget G(string id, string title, string glyph, string group, string line, Func<Card> make, string best = "small") => new Gadget { Id = id, Title = title, Glyph = glyph, Group = group, Line = line, Make = make, Best = best };

        public static readonly Gadget[] All = {
            G("clock", "Clock", "\uE823", "Time And Calendar", "The time on a dial.", () => new ClockCard()),
            G("digital", "Digital Clock", "\uE121", "Time And Calendar", "The time in dots, with the date.", () => new DigitalCard(), "medium"),
            G("words", "Word Clock", "\uE8D2", "Time And Calendar", "The time, written out.", () => new WordsCard()),
            G("worldClock", "World Clocks", "\uE909", "Time And Calendar", "The time in three other places.", () => new WorldCard()),
            G("calendar", "Month", "\uE787", "Time And Calendar", "This month at a glance.", () => new MonthCard()),
            G("countdown", "Countdown", "\uE7C1", "Time And Calendar", "Days until the date that matters.", () => new CountdownCard()),
            G("progress", "Progress", "\uE9D2", "Time And Calendar", "How far through the day, week, month and year it is.", () => new ProgressCard()),
            G("yearDots", "Year In Dots", "\uE80A", "Time And Calendar", "One dot for every day of the year.", () => new YearCard(), "large"),
            G("moon", "Moon", "\uE708", "Time And Calendar", "Tonight's moon and the next full one.", () => new MoonCard()),
            G("timer", "Timer", "\uE916", "Focus", "Count down. Scroll on it to set it.", () => new TimerCard()),
            G("pomodoro", "Focus Rounds", "\uE7BE", "Focus", "25 minutes of work, 5 minutes of rest.", () => new RoundsCard()),
            G("stopwatch", "Stopwatch", "\uE917", "Focus", "Start, stop and start again.", () => new WatchCard()),
            G("todo", "To-Do", "\uE762", "Focus", "A short list you tick off.", () => new TodoCard(), "medium"),
            G("note", "Note", "\uE70B", "Focus", "One quick note.", () => new NoteCard(), "medium"),
            G("counter", "Counter", "\uE8EF", "Focus", "Click to count up.", () => new CounterCard()),
            G("breathe", "Breathe", "\uE95E", "Focus", "Four seconds in, four seconds out.", () => new BreatheCard()),
            G("music", "Now Playing", "\uE8D6", "Music", "Whatever plays, with controls and jumps.", () => new MusicCard(), "medium"),
            G("sound", "Sound", "\uE767", "Your PC", "Scroll on it for volume.", () => new SoundCard()),
            G("battery", "Battery", "\uE83F", "Your PC", "Charge and time left.", () => new BatteryCard()),
            G("activity", "Activity", "\uE950", "Your PC", "Processor and memory.", () => new ActivityCard()),
            G("network", "Network", "\uE968", "Your PC", "Download and upload speed.", () => new NetworkCard()),
            G("storage", "Storage", "\uEDA2", "Your PC", "Free space on your PC.", () => new StorageCard()),
            G("keepAwake", "Keep Awake", "\uEC32", "Your PC", "Your PC stays awake as long as you say.", () => new AwakeCard()),
            G("lock", "Lock And Sleep", "\uE72E", "Your PC", "One click locks your PC.", () => new LockCard()),
            G("calculator", "Calculator", "\uE8EF", "Tools", "Type a sum.", () => new SumCard()),
            G("generator", "Generator", "\uE8B1", "Tools", "Passwords, dice and lucky numbers.", () => new LuckCard()),
            G("ping", "Ping", "\uEC05", "Developer", "How fast a server answers.", () => new PingCard()),
            G("stamp", "Timestamp", "\uE8EC", "Developer", "Now, the way computers write it.", () => new StampCard()),
            G("claude", "AI Usage", "\uE945", "Developer", "Your Claude limits, tokens and running chats.", () => new AICard(), "large"),
        };
        public static Gadget Find(string id) => All.FirstOrDefault(g => g.Id == id);
    }

    /// <summary>What every widget shares. Its clock only runs while it is on the screen.</summary>
    abstract class Card : ContentControl {
        public string Size = "small";
        protected virtual double Pace => 0;
        DispatcherTimer timer;
        protected bool Small => Size == "small";
        protected static Choices Choose => Store.Now.Choices;

        protected Card() {
            Focusable = false;
            Loaded += (s, e) => { Wake(); if (Pace > 0) timer = Ui.Every(Pace, Tick); };
            Unloaded += (s, e) => { timer?.Stop(); timer = null; Sleep(); };
        }

        public Card As(string size) {
            Size = size;
            Width = size == "small" ? 136 : 316;
            Height = size == "large" ? 316 : 136;
            Content = Build();
            Tick();
            return this;
        }

        protected abstract UIElement Build();
        protected virtual void Tick() { }
        protected virtual void Wake() { }
        protected virtual void Sleep() { }

        protected Grid Head(string glyph, string title, UIElement end = null) => Look.Ends(Look.Line(6, Look.Glyph(glyph, 12), Look.Text(title, 11.5, true, Look.Muted)), end, 6);

        /// <summary>A head on top, the rest below.</summary>
        protected static DockPanel Tall(UIElement head, UIElement rest) {
            var p = new DockPanel { LastChildFill = true };
            DockPanel.SetDock(head, System.Windows.Controls.Dock.Top);
            p.Children.Add(head);
            p.Children.Add(rest);
            return p;
        }

        protected static TextBlock Big(string s, double size, bool hot = false) {
            var t = Look.Text(s, size, true);
            if (hot) t.SetResourceReference(TextBlock.ForegroundProperty, "Hot");
            return t;
        }

        protected static T Mid<T>(T e) where T : FrameworkElement { e.HorizontalAlignment = HorizontalAlignment.Center; e.VerticalAlignment = VerticalAlignment.Center; return e; }
        protected static T Low<T>(T e) where T : FrameworkElement { e.VerticalAlignment = VerticalAlignment.Bottom; return e; }
        public static string Clock(DateTime t) => t.ToString(Store.Now.Choices.LongTime ? "HH:mm" : "h:mm tt", CultureInfo.InvariantCulture);
        public static string Span(double seconds) { var t = TimeSpan.FromSeconds(Math.Max(0, Math.Ceiling(seconds))); return t.TotalHours >= 1 ? t.ToString(@"h\:mm\:ss") : t.ToString(@"m\:ss"); }
    }

    /// <summary>Draws with a function instead of a class of its own.</summary>
    sealed class Drawn : FrameworkElement {
        readonly Action<DrawingContext, double, double> draw;
        public Drawn(Action<DrawingContext, double, double> draw) { this.draw = draw; }
        protected override void OnRender(DrawingContext d) => draw(d, ActualWidth, ActualHeight);

        /// <summary>A ring of dots that fills up.</summary>
        public static Drawn Ring(Func<double> value, int n = 30) => new Drawn((d, w, h) => {
            double r = Math.Min(w, h) / 2 - 4;
            for (var i = 0; i < n; i++) {
                var a = i * 2 * Math.PI / n - Math.PI / 2;
                var on = value() * n > i;
                d.DrawEllipse(on ? Look.B(Look.Meter((double)i / n)) : Look.B(Look.Dot), null, new Point(w / 2 + r * Math.Cos(a), h / 2 + r * Math.Sin(a)), on ? 2.5 : 1.7, on ? 2.5 : 1.7);
            }
        });
    }

    static class DotLetters {
        static readonly Dictionary<char, string> font = new Dictionary<char, string> {
            ['0'] = "01110100011001110101110011000101110", ['1'] = "00100011000010000100001000010001110", ['2'] = "01110100010000100010001000100011111", ['3'] = "11111000100010000010000011000101110",
            ['4'] = "00010001100101010010111110001000010", ['5'] = "11111100001111000001000011000101110", ['6'] = "00110010001000011110100011000101110", ['7'] = "11111000010001000100010000100001000",
            ['8'] = "01110100011000101110100011000101110", ['9'] = "01110100011000101111000010001001100", [' '] = "00000000000000000000000000000000000",
        };
        /// <summary>Numbers of 5 by 7 dots. A colon is one column wide.</summary>
        public static void Draw(DrawingContext d, string s, Rect r, bool warm = false) {
            var columns = s.Sum(c => c == ':' ? 1 : 5) + s.Length - 1;
            double gap = Math.Min(r.Width / columns, r.Height / 7), x = r.X + (r.Width - gap * columns) / 2, y = r.Y + (r.Height - gap * 7) / 2;
            var at = 0;
            foreach (var c in s) {
                var wide = c == ':' ? 1 : 5;
                var bits = c == ':' ? "0010100" : font.TryGetValue(c, out var f) ? f : font[' '];
                for (var i = 0; i < bits.Length; i++) {
                    var on = bits[i] == '1';
                    var p = new Point(x + gap * (at + i % wide + 0.5), y + gap * (i / wide + 0.5));
                    d.DrawEllipse(on ? Look.B(warm ? Look.Hot : Look.Sand) : Look.B(Look.Dot, 0.6), null, p, gap * (on ? 0.4 : 0.26), gap * (on ? 0.4 : 0.26));
                }
                at += wide + 1;
            }
        }
    }

    // ---- Time

    sealed class ClockCard : Card {
        Drawn face;
        protected override double Pace => 1;
        protected override UIElement Build() => face = new Drawn((d, w, h) => {
            double r = Math.Min(w, h) / 2 - 3;
            var c = new Point(w / 2, h / 2);
            Point On(double part, double far) => new Point(c.X + r * far * Math.Sin(part * 2 * Math.PI), c.Y - r * far * Math.Cos(part * 2 * Math.PI));
            for (var i = 0; i < 60; i++) d.DrawEllipse(i % 5 == 0 ? Look.B(Look.Sand) : Look.B(Look.Dot), null, On(i / 60.0, 1), i % 5 == 0 ? 2.3 : 1.2, i % 5 == 0 ? 2.3 : 1.2);
            var t = DateTime.Now;
            Pen P(Color k, double size) => new Pen(Look.B(k), size) { StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round };
            d.DrawLine(P(Look.Sand, 5), c, On((t.Hour % 12 + t.Minute / 60.0) / 12, 0.5));
            d.DrawLine(P(Look.Sand, 3.5), c, On((t.Minute + t.Second / 60.0) / 60, 0.76));
            d.DrawLine(P(Look.Hot, 1.6), On(t.Second / 60.0 + 0.5, 0.14), On(t.Second / 60.0, 0.86));
            d.DrawEllipse(Look.B(Look.Hot), null, c, 4, 4);
        });
        protected override void Tick() => face?.InvalidateVisual();
    }

    sealed class DigitalCard : Card {
        Drawn face; TextBlock day; string shown;
        protected override double Pace => 1;
        protected override UIElement Build() {
            face = new Drawn((d, w, h) => DotLetters.Draw(d, DateTime.Now.ToString(Choose.LongTime ? "HH:mm" : "h:mm", CultureInfo.InvariantCulture), new Rect(0, 0, w, h)));
            day = Look.Text("", Small ? 11.5 : 14, true);
            var p = new DockPanel();
            DockPanel.SetDock(day, System.Windows.Controls.Dock.Bottom);
            p.Children.Add(Look.At(day, 0, 8));
            p.Children.Add(face);
            return p;
        }
        protected override void Tick() {
            var now = DateTime.Now.ToString("HH:mm", CultureInfo.InvariantCulture);
            if (now == shown || day == null) return;
            shown = now;
            day.Text = DateTime.Now.ToString(Small ? "ddd d MMM" : "dddd, MMMM d", CultureInfo.InvariantCulture);
            face.InvalidateVisual();
        }
    }

    sealed class WordsCard : Card {
        TextBlock t;
        protected override double Pace => 5;
        protected override UIElement Build() { t = Big("", Small ? 17 : 24); t.TextWrapping = TextWrapping.Wrap; t.VerticalAlignment = VerticalAlignment.Center; return t; }
        protected override void Tick() => t.Text = Say(DateTime.Now);
        static readonly string[] hours = { "twelve", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven" };
        public static string Say(DateTime t) {
            var five = (t.Minute + 2) / 5;
            var hour = hours[(t.Hour + (five > 6 ? 1 : 0)) % 12];
            switch (five) {
                case 0: return "It is " + hour + " o'clock.";
                case 12: return "It is " + hour + " o'clock.";
                case 3: return "It is quarter past " + hour + ".";
                case 6: return "It is half past " + hour + ".";
                case 9: return "It is quarter to " + hour + ".";
                default: var n = five > 6 ? 12 - five : five; return "It is " + new[] { "", "five", "ten", "", "twenty", "twenty-five" }[n] + (five > 6 ? " to " : " past ") + hour + ".";
            }
        }
    }

    sealed class WorldCard : Card {
        StackPanel list;
        protected override double Pace => 5;
        protected override UIElement Build() => Tall(Head("\uE909", "World Clocks"), Look.At(list = new StackPanel(), 0, 7));
        protected override void Tick() {
            list.Children.Clear();
            foreach (var id in Choose.Clocks.Take(3)) {
                try {
                    var z = TimeZoneInfo.FindSystemTimeZoneById(id);
                    list.Children.Add(Look.At(Look.Ends(Look.Text(City(z), 12), Look.Text(Clock(TimeZoneInfo.ConvertTime(DateTime.Now, z)), 13, true), 4), 0, 0, 0, 6));
                } catch { }
            }
        }
        static readonly Dictionary<string, string> cities = new Dictionary<string, string> {
            ["Pacific Standard Time"] = "Los Angeles", ["Central Standard Time"] = "Chicago", ["Eastern Standard Time"] = "New York", ["Tokyo Standard Time"] = "Tokyo", ["GMT Standard Time"] = "London",
            ["W. Europe Standard Time"] = "Amsterdam", ["Romance Standard Time"] = "Paris", ["China Standard Time"] = "Beijing", ["AUS Eastern Standard Time"] = "Sydney", ["India Standard Time"] = "Delhi", ["UTC"] = "UTC",
        };
        public static string City(TimeZoneInfo z) => cities.TryGetValue(z.Id, out var c) ? c : z.Id.Replace(" Standard Time", "");
    }

    sealed class MonthCard : Card {
        DateTime shown;
        protected override double Pace => 60;
        protected override UIElement Build() {
            var now = shown = DateTime.Today;
            var g = new Grid();
            for (var i = 0; i < 7; i++) g.ColumnDefinitions.Add(new ColumnDefinition());
            var first = new DateTime(now.Year, now.Month, 1);
            int skip = ((int)first.DayOfWeek + 6) % 7, days = DateTime.DaysInMonth(now.Year, now.Month);
            for (var i = 0; i <= (skip + days + 6) / 7; i++) g.RowDefinitions.Add(new RowDefinition());
            double size = Size == "large" ? 14 : Small ? 8.5 : 9.5;
            void Put(UIElement e, int row, int col) { Grid.SetRow(e, row); Grid.SetColumn(e, col); g.Children.Add(e); }
            for (var i = 0; i < 7; i++) Put(Mid(Look.Text("MTWTFSS".Substring(i, 1), size, false, Look.Muted)), 0, i);
            for (var d = 1; d <= days; d++) {
                var today = d == now.Day;
                var t = Mid(Look.Text(d.ToString(), size, true, today ? Look.Ink : Look.Sand));
                if (today) Put(Mid(new Ellipse { Width = size * 1.9, Height = size * 1.9, Fill = Look.B(Look.Hot) }), 1 + (skip + d - 1) / 7, (skip + d - 1) % 7);
                Put(t, 1 + (skip + d - 1) / 7, (skip + d - 1) % 7);
            }
            var name = Big(now.ToString("MMMM", CultureInfo.InvariantCulture), Size == "large" ? 19 : 12, true);
            return Tall(name, g);
        }
        protected override void Tick() { if (DateTime.Today != shown) Content = Build(); }
    }

    sealed class CountdownCard : Card {
        Drawn n; TextBlock t; string days = "";
        protected override double Pace => 60;
        protected override UIElement Build() {
            n = new Drawn((d, w, h) => DotLetters.Draw(d, days, new Rect(0, 4, Math.Min(w, 24 * Math.Max(1, days.Length) * h / 60), h - 8), true));
            t = Look.Text("", 12.5, true);
            var p = new DockPanel();
            DockPanel.SetDock(t, System.Windows.Controls.Dock.Bottom);
            p.Children.Add(t);
            p.Children.Add(n);
            return Tall(Head("\uE7C1", "Countdown"), p);
        }
        protected override void Tick() {
            var next = Choose.Dates.Select(d => (d.Name, ok: DateTime.TryParseExact(d.Day, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var at), at)).Where(d => d.ok && d.at >= DateTime.Today).OrderBy(d => d.at).FirstOrDefault();
            days = next.Name == null ? "0" : ((int)(next.at - DateTime.Today).TotalDays).ToString();
            t.Text = next.Name == null ? "Pick A Date In Settings" : (days == "1" ? "Day Until " : "Days Until ") + next.Name;
            n.InvalidateVisual();
        }
    }

    sealed class ProgressCard : Card {
        readonly List<(DotBar bar, TextBlock text)> rows = new List<(DotBar, TextBlock)>();
        protected override double Pace => 30;
        protected override UIElement Build() {
            rows.Clear();
            var p = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            foreach (var name in new[] { "Day", "Week", "Month", "Year" }) {
                var bar = new DotBar(0, Small ? 18 : 36);
                var text = Look.Text("", 11, true);
                rows.Add((bar, text));
                p.Children.Add(Look.At(Look.Column(2, Look.Ends(Look.Text(name, 11, false, Look.Muted), text), bar), 0, 3, 0, 3));
            }
            return p;
        }
        protected override void Tick() {
            var v = Parts(DateTime.Now);
            for (var i = 0; i < rows.Count; i++) { rows[i].bar.Value = v[i]; rows[i].text.Text = Math.Floor(v[i] * 100) + "%"; }
        }
        public static double[] Parts(DateTime t) => new[] {
            t.TimeOfDay.TotalDays, (((int)t.DayOfWeek + 6) % 7 + t.TimeOfDay.TotalDays) / 7, (t.Day - 1 + t.TimeOfDay.TotalDays) / DateTime.DaysInMonth(t.Year, t.Month),
            (t.DayOfYear - 1 + t.TimeOfDay.TotalDays) / (DateTime.IsLeapYear(t.Year) ? 366 : 365),
        };
    }

    sealed class YearCard : Card {
        protected override double Pace => 60;
        Drawn dots; TextBlock t;
        protected override UIElement Build() {
            dots = new Drawn((d, w, h) => {
                int all = DateTime.IsLeapYear(DateTime.Now.Year) ? 366 : 365, today = DateTime.Now.DayOfYear, columns = Math.Max(10, (int)Math.Ceiling(Math.Sqrt(all * w / Math.Max(1, h)))), rows = (all + columns - 1) / columns;
                double gap = Math.Min(w / columns, h / rows);
                for (var i = 0; i < all; i++) d.DrawEllipse(i + 1 == today ? Look.B(Look.Hot) : i < today ? Look.B(Look.Sand, 0.8) : Look.B(Look.Dot), null, new Point(gap * (i % columns + 0.5), gap * (i / columns + 0.5)), gap * (i + 1 == today ? 0.45 : 0.32), gap * (i + 1 == today ? 0.45 : 0.32));
            });
            t = Look.Text("", 11.5, true);
            var p = new DockPanel();
            DockPanel.SetDock(t, System.Windows.Controls.Dock.Bottom);
            p.Children.Add(Look.At(t, 0, 5));
            p.Children.Add(dots);
            return p;
        }
        protected override void Tick() { t.Text = "Day " + DateTime.Now.DayOfYear; dots.InvalidateVisual(); }
    }

    sealed class MoonCard : Card {
        protected override double Pace => 1800;
        /// <summary>0 is new, a half is full.</summary>
        public static double Phase(DateTime utc) { var p = (utc - new DateTime(2000, 1, 6, 18, 14, 0, DateTimeKind.Utc)).TotalDays / 29.530588853; return p - Math.Floor(p); }
        public static string Name(double p) => p < 0.03 || p >= 0.97 ? "New Moon" : p < 0.22 ? "Waxing Crescent" : p < 0.28 ? "First Quarter" : p < 0.47 ? "Waxing Gibbous" : p < 0.53 ? "Full Moon" : p < 0.72 ? "Waning Gibbous" : p < 0.78 ? "Last Quarter" : "Waning Crescent";
        protected override UIElement Build() {
            var p = Phase(DateTime.UtcNow);
            var moon = new Drawn((d, w, h) => {
                const int n = 19;
                double size = Math.Min(w, h), gap = size / n;
                for (var y = 0; y < n; y++) for (var x = 0; x < n; x++) {
                    double u = (x + 0.5) / n * 2 - 1, v = (y + 0.5) / n * 2 - 1;
                    if (u * u + v * v > 1) continue;
                    var limb = Math.Sqrt(1 - v * v) * Math.Cos(p * 2 * Math.PI);
                    var lit = p < 0.5 ? u > limb : u < -limb;
                    d.DrawEllipse(lit ? Look.B(Look.Sand, 0.7 + 0.3 * (1 - u * u)) : Look.B(Look.Dot, 0.7), null, new Point((w - size) / 2 + gap * (x + 0.5), (h - size) / 2 + gap * (y + 0.5)), gap * (lit ? 0.42 : 0.24), gap * (lit ? 0.42 : 0.24));
                }
            });
            var left = (p < 0.5 ? 0.5 - p : 1.5 - p) * 29.53;
            var words = Look.Column(1, Mid(Look.Text(Name(p), 12.5, true)), Mid(Look.Text(left < 1 ? "Full Tonight" : "Full In " + Math.Round(left) + " Days", 11, false, Look.Muted)));
            var panel = new DockPanel();
            DockPanel.SetDock(words, Small ? System.Windows.Controls.Dock.Bottom : System.Windows.Controls.Dock.Right);
            words.VerticalAlignment = VerticalAlignment.Center;
            panel.Children.Add(Small ? Look.At(words, 0, 5) : Look.At(words, 14, 0, 20));
            panel.Children.Add(moon);
            return panel;
        }
        protected override void Tick() { if (IsLoaded) Content = Build(); }
    }

    // ---- Focus

    /// <summary>One timer for every place that shows it.</summary>
    static class Clockwork {
        public static DateTime? End;
        public static double Left = -1, Whole = 600;
        public static bool Running => End != null;
        public static double Now => End != null ? Math.Max(0, (End.Value - DateTime.UtcNow).TotalSeconds) : Left >= 0 ? Left : Store.Now.Choices.TimerMinutes * 60;
        static DispatcherTimer bell;
        public static bool Rest;
        public static int Round = 1;
        public static bool Rounds;

        public static void Start(double seconds, bool rounds = false) {
            Rounds = rounds;
            Whole = Left >= 0 && !rounds ? Whole : seconds;
            End = DateTime.UtcNow.AddSeconds(seconds);
            bell?.Stop();
            bell = Ui.After(seconds, Ring);
        }
        public static void Pause() { Left = Now; End = null; bell?.Stop(); }
        public static void Clear() { End = null; Left = -1; bell?.Stop(); }
        public static void Toggle() { if (Running) Pause(); else Start(Now); }
        static void Ring() {
            Clear();
            System.Media.SystemSounds.Exclamation.Play();
            if (!Rounds) { Hub.Tell("Time Is Up", "Your timer is done."); return; }
            Rest = !Rest;
            if (!Rest) Round++;
            Hub.Tell(Rest ? "Take A Break" : "Back To Work", Rest ? Store.Now.Choices.RestMinutes + " minutes of rest." : "Round " + Round + " starts now.");
            Start((Rest ? Store.Now.Choices.RestMinutes : Store.Now.Choices.FocusMinutes) * 60, true);
        }
    }

    class TimerCard : Card {
        protected TextBlock time, line; Drawn ring; Button go;
        protected override double Pace => 0.5;
        protected virtual bool Rounds => false;
        protected override UIElement Build() {
            ring = Drawn.Ring(() => Mine && Clockwork.Whole > 0 ? Clockwork.Now / Clockwork.Whole : 0, 34);
            time = Mid(Big("", 21));
            line = Mid(Look.Text("", 10.5, false, Look.Muted));
            var face = new Grid();
            face.Children.Add(ring);
            face.Children.Add(Mid(Look.Column(0, time, line)));
            var b = new Button { Content = face, Style = (Style)FindResource("Bare"), HorizontalContentAlignment = HorizontalAlignment.Stretch };
            System.Windows.Automation.AutomationProperties.SetName(b, "Start Or Pause");
            b.Click += (s, e) => { Press(); Tick(); };
            go = b;
            MouseWheel += (s, e) => { if (!Rounds && !Clockwork.Running) { e.Handled = true; Clockwork.Left = -1; Choose.TimerMinutes = Math.Min(180, Math.Max(1, Choose.TimerMinutes + (e.Delta > 0 ? 1 : -1))); Store.Save(false); Tick(); } };
            if (Small) return b;
            var quick = Look.Line(6, new[] { 5, 10, 25, 45 }.Select(m => (UIElement)Look.Push(m.ToString(), () => { Clockwork.Clear(); Choose.TimerMinutes = m; Store.Save(false); Tick(); })).ToArray());
            var g = new Grid();
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(116) });
            g.ColumnDefinitions.Add(new ColumnDefinition());
            b.Height = 112;
            g.Children.Add(b);
            var side = Look.Column(10, Rounds ? Look.Quiet(Gadget.Find("pomodoro").Line) : (UIElement)quick, Look.Line(6, Look.Round("\uE768", "Start Or Pause", () => { Press(); Tick(); }, 34), Look.Round("\uE711", "Clear", () => { Clockwork.Clear(); Tick(); }, 34)));
            side.VerticalAlignment = VerticalAlignment.Center;
            Grid.SetColumn(side, 1);
            g.Children.Add(Look.At(side, 16));
            return g;
        }
        protected bool Mine => Clockwork.Rounds == Rounds || !Clockwork.Running && !Rounds;
        protected virtual void Press() { if (Clockwork.Running && !Mine) Clockwork.Clear(); Clockwork.Rounds = Rounds; Clockwork.Toggle(); }
        protected override void Tick() {
            time.Text = Span(Mine ? Clockwork.Now : Idle);
            line.Text = Mine && Clockwork.Running ? "" : "Click To Start";
            ring.InvalidateVisual();
        }
        protected virtual double Idle => Choose.TimerMinutes * 60;
    }

    sealed class RoundsCard : TimerCard {
        protected override bool Rounds => true;
        protected override double Idle => Choose.FocusMinutes * 60;
        protected override void Press() {
            if (Clockwork.Running && Mine) { Clockwork.Clear(); return; }
            Clockwork.Clear(); Clockwork.Rest = false; Clockwork.Round = 1;
            Clockwork.Start(Choose.FocusMinutes * 60, true);
        }
        protected override void Tick() {
            base.Tick();
            if (!Clockwork.Running || !Mine) time.Text = Span(Idle);
            else line.Text = Clockwork.Rest ? "Rest" : "Round " + Clockwork.Round;
        }
    }

    sealed class WatchCard : Card {
        static DateTime? from; static double kept;
        TextBlock t; Button go;
        protected override double Pace => 0.1;
        static double Now => kept + (from != null ? (DateTime.UtcNow - from.Value).TotalSeconds : 0);
        protected override UIElement Build() {
            t = Big("", Small ? 24 : 34);
            t.VerticalAlignment = VerticalAlignment.Center;
            var p = new DockPanel();
            var keys = Look.Line(6, go = Look.Round("\uE768", "Start Or Stop", () => { if (from == null) from = DateTime.UtcNow; else { kept = Now; from = null; } }), Look.Round("\uE72C", "Back To Zero", () => { kept = 0; from = from == null ? (DateTime?)null : DateTime.UtcNow; Tick(); }));
            DockPanel.SetDock(keys, System.Windows.Controls.Dock.Bottom);
            p.Children.Add(keys);
            p.Children.Add(t);
            return Tall(Head("\uE917", "Stopwatch"), p);
        }
        protected override void Tick() { var s = TimeSpan.FromSeconds(Now); var x = s.TotalHours >= 1 ? s.ToString(@"h\:mm\:ss") : s.ToString(@"m\:ss\.f"); if (t.Text != x) t.Text = x; }
    }

    sealed class TodoCard : Card {
        StackPanel list; TextBlock left;
        protected override UIElement Build() {
            list = new StackPanel();
            var box = Look.Field("Add Something", "", x => { }, double.NaN, "Add Something");
            box.KeyDown += (s, e) => { if (e.Key == Key.Enter && box.Text.Trim() != "") { Choose.Todo.Add(new TodoItem { Text = box.Text.Trim() }); box.Text = ""; Store.Save(false); Fill(); } };
            Typing.Allow(box);
            var p = new DockPanel();
            DockPanel.SetDock(box, System.Windows.Controls.Dock.Bottom);
            p.Children.Add(box);
            p.Children.Add(new ScrollViewer { Content = Look.At(list, 0, 5, 0, 5), VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
            left = Look.Text("", 11.5, true);
            var all = Tall(Head("\uE762", "To-Do", left), p);
            Fill();
            return all;
        }
        void Fill() {
            list.Children.Clear();
            left.Text = Choose.Todo.Count(t => !t.Done).ToString();
            foreach (var item in Choose.Todo.ToList()) {
                var line = Look.Line(8, Look.Glyph(item.Done ? "\uE73E" : "\uEA3A", 12), Look.Text(item.Text, 12.5, false, item.Done ? Look.Muted : Look.Sand));
                var b = new Button { Content = line, Style = (Style)FindResource("Bare"), Padding = new Thickness(4, 3, 4, 3) };
                b.Click += (s, e) => { if (item.Done) Choose.Todo.Remove(item); else item.Done = true; Store.Save(false); Fill(); };
                b.ToolTip = item.Done ? "Click To Remove" : "Click When Done";
                list.Children.Add(b);
            }
        }
    }

    sealed class NoteCard : Card {
        protected override UIElement Build() {
            var box = Look.Field("Note", Choose.Note, x => { Choose.Note = x; Store.Save(false); }, double.NaN, "Write Something");
            box.AcceptsReturn = true;
            box.TextWrapping = TextWrapping.Wrap;
            box.VerticalAlignment = VerticalAlignment.Stretch;
            Typing.Allow(box);
            return Tall(Look.At(Head("\uE70B", "Note"), 0, 0, 0, 7), box);
        }
    }

    /// <summary>Floating windows do not take the focus, except while you type in one.</summary>
    static class Typing {
        public static void Allow(TextBox box) {
            box.PreviewMouseLeftButtonDown += (s, e) => { if (Window.GetWindow(box) is Floating w) { w.MayType(true); box.Focus(); } };
            box.LostKeyboardFocus += (s, e) => { if (Window.GetWindow(box) is Floating w) w.MayType(false); };
        }
    }

    sealed class CounterCard : Card {
        TextBlock n;
        protected override UIElement Build() {
            n = Mid(Big(Choose.Counter.ToString(), 38));
            void Add(int by) { Choose.Counter = by == 0 ? 0 : Choose.Counter + by; n.Text = Choose.Counter.ToString(); Store.Save(false); }
            var b = new Button { Content = n, Style = (Style)FindResource("Bare") };
            b.Click += (s, e) => Add(1);
            var keys = Look.Line(6, Look.Round("\uE738", "One Less", () => Add(-1), 28), Look.Round("\uE72C", "Back To Zero", () => Add(0), 28));
            keys.HorizontalAlignment = HorizontalAlignment.Center;
            var p = new DockPanel();
            DockPanel.SetDock(keys, System.Windows.Controls.Dock.Bottom);
            p.Children.Add(keys);
            p.Children.Add(b);
            return p;
        }
    }

    sealed class BreatheCard : Card {
        Drawn face; TextBlock word; DateTime? from;
        protected override double Pace => 0.05;
        protected override UIElement Build() {
            word = Mid(Look.Text("Click To Start", 12, true));
            face = new Drawn((d, w, h) => {
                var part = from == null ? 0 : (DateTime.UtcNow - from.Value).TotalSeconds % 8 / 8;
                var open = 0.5 - 0.5 * Math.Cos(part * 2 * Math.PI);
                for (var ring = 0; ring < 4; ring++) for (var i = 0; i < 18; i++) {
                    double a = i * Math.PI / 9 + ring * 0.17, r = (Math.Min(w, h) / 2 - 4) * (0.42 + 0.58 * open) * (1 - ring * 0.2);
                    d.DrawEllipse(Look.B(Look.Meter(1 - ring / 4.0), 0.9 - ring * 0.18), null, new Point(w / 2 + r * Math.Cos(a), h / 2 + r * Math.Sin(a)), 2.4, 2.4);
                }
            });
            var g = new Grid();
            g.Children.Add(face);
            g.Children.Add(word);
            var b = new Button { Content = g, Style = (Style)FindResource("Bare") };
            b.Click += (s, e) => from = from == null ? DateTime.UtcNow : (DateTime?)null;
            return b;
        }
        protected override void Tick() {
            if (from == null) { if (word.VerticalAlignment != VerticalAlignment.Bottom) { word.Text = "Click To Start"; word.VerticalAlignment = VerticalAlignment.Bottom; face.InvalidateVisual(); } return; }
            var s = (DateTime.UtcNow - from.Value).TotalSeconds;
            if (s > 64) { from = null; return; }
            word.VerticalAlignment = VerticalAlignment.Center;
            word.Text = s % 8 < 4 ? "In" : "Out";
            face.InvalidateVisual();
        }
    }

    // ---- Music

    sealed class MusicCard : Card {
        Image cover; TextBlock title, artist, at, left; Drawn line; Button play;
        protected override double Pace => 1;
        protected override void Wake() { Music.Changed += Fill; Music.Look(); }
        protected override void Sleep() => Music.Changed -= Fill;
        int beat;
        double drawn = -1;

        protected override UIElement Build() {
            title = Look.Text("", 13.5, true);
            artist = Look.Text("", 11.5, false, Look.Muted);
            at = Look.Text("", 10, false, Look.Muted);
            left = Look.Text("", 10, false, Look.Muted);
            line = new Drawn((d, w, h) => {
                d.DrawRectangle(Brushes.Transparent, null, new Rect(0, 0, w, h));
                var part = Music.Playing?.Part ?? 0;
                var n = Math.Max(8, (int)(w / 7));
                for (var i = 0; i < n; i++) d.DrawEllipse(part * n > i ? Look.B(Look.Meter((double)i / n)) : Look.B(Look.Dot), null, new Point(w * (i + 0.5) / n, h / 2), 2.2, 2.2);
            }) { Height = 14, Cursor = Cursors.Hand, ToolTip = "Click To Go There" };
            line.MouseLeftButtonDown += (s, e) => { e.Handled = true; Music.GoTo(e.GetPosition(line).X / Math.Max(1, line.ActualWidth)); };
            cover = new Image { Width = 54, Height = 54, Stretch = Stretch.UniformToFill };
            var art = new Border { Width = 54, Height = 54, CornerRadius = new CornerRadius(10), Background = Look.B(Colors.White, 0.08), Child = cover, Clip = new RectangleGeometry(new Rect(0, 0, 54, 54), 10, 10) };
            play = Look.Round("\uE768", "Play Or Pause", () => Music.Press("play"), Small ? 28 : 36, 14);
            var skip = Choose.SkipSeconds;
            var keys = Small
                ? Look.Line(3, Look.Round("\uE892", "Previous", () => Music.Press("previous"), 28, 11), play, Look.Round("\uE893", "Next", () => Music.Press("next"), 28, 11))
                : Look.Line(5, Look.Round("\uE892", "Previous", () => Music.Press("previous"), 30, 12), Look.Round("\uE7A7", "Back " + skip + " Seconds", () => Music.Skip(-skip), 30, 13), play,
                    Look.Round("\uE7A6", "Forward " + skip + " Seconds", () => Music.Skip(skip), 30, 13), Look.Round("\uE893", "Next", () => Music.Press("next"), 30, 12));
            foreach (FrameworkElement k in keys.Children) k.VerticalAlignment = VerticalAlignment.Center;
            keys.HorizontalAlignment = HorizontalAlignment.Center;
            if (Small) return Look.Column(3, title, artist, line, Look.At(keys, 0, 4));
            var words = Look.Column(1, title, artist);
            words.VerticalAlignment = VerticalAlignment.Center;
            var top = new Grid();
            top.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            top.ColumnDefinitions.Add(new ColumnDefinition());
            top.Children.Add(art);
            Grid.SetColumn(words, 1);
            top.Children.Add(Look.At(words, 12));
            return Look.Column(4, top, Look.At(line, 0, 2), Look.Ends(at, left), Look.At(keys, 0, -8));
        }

        protected override void Tick() {
            // Windows says it when a new song starts late or not at all, so ask now and then.
            if (IsLoaded && ++beat % 3 == 0) Music.Look();
            Fill();
        }

        void Fill() {
            if (title == null) return;
            var t = Music.Playing;
            title.Text = t == null || t.Title == "" ? "Nothing Playing" : t.Title;
            artist.Text = t == null ? "Start A Song Or Video" : t.Artist;
            at.Text = t == null || t.Length <= 0 ? "" : Span(Math.Floor(t.Now));
            left.Text = t == null || t.Length <= 0 ? "" : "-" + Span(t.Length - t.Now);
            if (cover.Source != t?.Cover) cover.Source = t?.Cover;
            ((TextBlock)play.Content).Text = t != null && t.Playing ? "\uE769" : "\uE768";
            var part = t?.Part ?? 0;
            if (Math.Abs(part - drawn) < 0.002) return;
            drawn = part;
            line.InvalidateVisual();
        }
    }

    // ---- Your PC

    abstract class PulseCard : Card {
        protected override void Wake() { Pulse.Beat += Tick; Pulse.Watch(true); }
        protected override void Sleep() { Pulse.Beat -= Tick; Pulse.Watch(false); }
    }

    sealed class SoundCard : Card {
        Drawn ring; TextBlock n; double level;
        protected override double Pace => 1.5;
        protected override UIElement Build() {
            ring = Drawn.Ring(() => level);
            n = Mid(Big("", 21));
            var g = new Grid { Background = Brushes.Transparent };
            g.Children.Add(ring);
            g.Children.Add(Mid(Look.Column(0, Look.Glyph("\uE767", 15), n)));
            MouseWheel += (s, e) => { e.Handled = true; Sound.Level = (Sound.Level ?? 0) + (e.Delta > 0 ? 0.04 : -0.04); Tick(); };
            var b = new Button { Content = g, Style = (Style)FindResource("Bare"), ToolTip = "Click To Mute, Scroll For Volume" };
            System.Windows.Automation.AutomationProperties.SetName(b, "Mute");
            b.Click += (s, e) => { Sound.Muted = !Sound.Muted; Tick(); };
            return b;
        }
        protected override void Tick() { var both = Sound.Both; var mute = both?.muted ?? false; level = mute ? 0 : both?.level ?? 0; n.Text = mute ? "Muted" : Math.Round(level * 100) + "%"; ring.InvalidateVisual(); }
    }

    sealed class BatteryCard : PulseCard {
        Drawn ring; TextBlock n, line;
        protected override UIElement Build() {
            ring = Drawn.Ring(() => Math.Max(0, Pulse.BatteryLevel));
            n = Mid(Big("", 22));
            line = Mid(Look.Text("", 10.5, false, Look.Muted));
            var g = new Grid();
            g.Children.Add(ring);
            g.Children.Add(Mid(Look.Column(0, n, line)));
            return g;
        }
        protected override void Tick() {
            var has = Pulse.BatteryLevel >= 0;
            n.Text = has ? Math.Round(Pulse.BatteryLevel * 100) + "%" : "Plugged In";
            n.FontSize = has ? 22 : 14;
            line.Text = !has ? "No Battery" : Pulse.Charging ? "Charging" : Pulse.BatteryMinutes > 0 ? Pulse.BatteryMinutes / 60 + "h " + Pulse.BatteryMinutes % 60 + "m Left" : "On Battery";
            ring.InvalidateVisual();
        }
    }

    sealed class ActivityCard : PulseCard {
        DotGraph graph; TextBlock cpu, mem; DotBar bar;
        protected override UIElement Build() {
            cpu = Look.Text("", 12, true); mem = Look.Text("", 12, true);
            bar = new DotBar(0, Small ? 18 : 40);
            var low = Look.Column(3, Look.Ends(Look.Text("Memory", 11, false, Look.Muted), mem), bar);
            var p = new DockPanel();
            DockPanel.SetDock(low, System.Windows.Controls.Dock.Bottom);
            p.Children.Add(low);
            p.Children.Add(Look.At(graph = new DotGraph(), 0, 5, 0, 5));
            return Tall(Look.Ends(Look.Text("Processor", 11, false, Look.Muted), cpu), p);
        }
        protected override void Tick() { cpu.Text = Math.Round(Pulse.Cpu * 100) + "%"; mem.Text = Math.Round(Pulse.Memory * 100) + "%"; bar.Value = Pulse.Memory; graph.Show(Pulse.CpuPast, 1); }
    }

    sealed class NetworkCard : PulseCard {
        DotGraph graph; TextBlock down, up;
        protected override UIElement Build() {
            down = Look.Text("", 12, true); up = Look.Text("", 12, true);
            var rows = Look.Column(2, Look.Ends(Look.Glyph("\uE896", 11), down), Look.Ends(Look.Glyph("\uE898", 11), up));
            foreach (Grid g in rows.Children) ((FrameworkElement)g.Children[0]).HorizontalAlignment = HorizontalAlignment.Left;
            return Tall(rows, Look.At(graph = new DotGraph(), 0, 8));
        }
        protected override void Tick() { down.Text = Pulse.Bytes(Pulse.Down) + "/s"; up.Text = Pulse.Bytes(Pulse.Up) + "/s"; graph.Show(Pulse.DownPast, Math.Max(50_000, Pulse.DownPast.DefaultIfEmpty(0).Max())); }
    }

    sealed class StorageCard : PulseCard {
        TextBlock n, line; DotBar bar;
        protected override UIElement Build() => Tall(Head("\uEDA2", "Storage"), Low(Look.Column(4, n = Big("", 20), line = Look.Text("", 11, false, Look.Muted), bar = new DotBar(0, Small ? 18 : 40))));
        protected override void Tick() { n.Text = Pulse.Bytes(Pulse.DiskFree); line.Text = "Free Of " + Pulse.Bytes(Pulse.DiskAll); bar.Value = Pulse.DiskAll > 0 ? 1 - Pulse.DiskFree / Pulse.DiskAll : 0; }
    }

    sealed class AwakeCard : Card {
        static DateTime? until; static bool on;
        TextBlock line; Button cup;
        protected override double Pace => 20;
        static void Set(bool yes, double minutes) {
            on = yes;
            until = yes && minutes > 0 ? DateTime.Now.AddMinutes(minutes) : (DateTime?)null;
            // Keeps the screen and the PC awake. Windows forgets it by itself when Gimbal stops.
            Native.SetThreadExecutionState(yes ? 0x80000003 : 0x80000000);
        }
        protected override UIElement Build() {
            line = Look.Text("", 11.5, true);
            var keys = Look.Line(4, Look.Push("1h", () => { Set(true, 60); Tick(); }), Look.Push(on ? "Off" : "On", () => { Set(!on, 0); Content = Build(); Tick(); }));
            return Tall(Head("\uEC32", "Keep Awake"), Low(Look.Column(9, line, keys)));
        }
        protected override void Tick() {
            if (on && until != null && DateTime.Now >= until) { Set(false, 0); Content = Build(); }
            line.Text = !on ? "Sleeps As Usual" : until == null ? "Awake" : "Until " + Clock(until.Value);
        }
    }

    sealed class LockCard : Card {
        protected override UIElement Build() => Mid(Look.Column(9,
            Mid(Look.Push("Lock", () => Actions.Run(new PadAction("lockScreen")), true, "\uE72E")),
            Mid(Look.Push("Screen Off", () => Actions.Run(new PadAction("sleepDisplay")), false, "\uE708"))));
    }

    // ---- Tools

    /// <summary>A small calculator: + - * / ^ % and brackets.</summary>
    static class Sums {
        public static double? Work(string text) {
            var s = (text ?? "").Replace("×", "*").Replace("x", "*").Replace("÷", "/").Replace(",", ".").Replace(" ", "");
            if (s == "" || s.Length > 200) return null;
            var at = 0;
            try {
                var v = Plus(s, ref at, 0);
                return at == s.Length && !double.IsNaN(v) && !double.IsInfinity(v) ? v : (double?)null;
            } catch (FormatException) { return null; }
        }
        static double Plus(string s, ref int i, int deep) {
            if (deep > 40) throw new FormatException();
            var v = Times(s, ref i, deep);
            while (i < s.Length && (s[i] == '+' || s[i] == '-')) { var o = s[i++]; var r = Times(s, ref i, deep); v = o == '+' ? v + r : v - r; }
            return v;
        }
        static double Times(string s, ref int i, int deep) {
            var v = Power(s, ref i, deep);
            while (i < s.Length && (s[i] == '*' || s[i] == '/')) { var o = s[i++]; var r = Power(s, ref i, deep); v = o == '*' ? v * r : v / r; }
            return v;
        }
        static double Power(string s, ref int i, int deep) {
            if (i < s.Length && s[i] == '-') { i++; return -Power(s, ref i, deep + 1); }
            var v = One(s, ref i, deep);
            if (i < s.Length && s[i] == '^') { i++; return Math.Pow(v, Power(s, ref i, deep + 1)); }
            return v;
        }
        static double One(string s, ref int i, int deep) {
            double v;
            if (i < s.Length && s[i] == '(') {
                i++;
                v = Plus(s, ref i, deep + 1);
                if (i >= s.Length || s[i++] != ')') throw new FormatException();
            } else {
                var from = i;
                while (i < s.Length && (char.IsDigit(s[i]) || s[i] == '.')) i++;
                v = double.Parse(s.Substring(from, i - from), NumberStyles.AllowDecimalPoint, CultureInfo.InvariantCulture);
            }
            while (i < s.Length && s[i] == '%') { i++; v /= 100; }
            return v;
        }
    }

    sealed class SumCard : Card {
        protected override UIElement Build() {
            var answer = Big("=", 22, true);
            string now = null;
            var box = Look.Field("Sum", "", x => { var v = Sums.Work(x); now = v?.ToString("G12", CultureInfo.InvariantCulture); answer.Text = "= " + now; }, double.NaN, "12 × 4.5");
            Typing.Allow(box);
            var copy = Look.Round("\uE8C8", "Copy The Answer", () => { if (now != null) ClipPart.Copy(now); }, 28, 12);
            return Tall(Look.At(Head("\uE8EF", "Calculator"), 0, 0, 0, 7), Look.Column(8, box, Look.Ends(answer, copy)));
        }
    }

    sealed class LuckCard : Card {
        static readonly System.Security.Cryptography.RandomNumberGenerator dice = System.Security.Cryptography.RandomNumberGenerator.Create();
        /// <summary>A number from 0 up to n, every one as likely.</summary>
        public static int Next(int n) {
            var b = new byte[4];
            uint limit = uint.MaxValue - uint.MaxValue % (uint)n, v;
            do { dice.GetBytes(b); v = BitConverter.ToUInt32(b, 0); } while (v >= limit);
            return (int)(v % (uint)n);
        }
        public static string Password(int length = 18) { const string all = "abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789-_!?"; return new string(Enumerable.Range(0, length).Select(_ => all[Next(all.Length)]).ToArray()); }
        protected override UIElement Build() {
            var t = Big("?", 24);
            var keys = Look.Line(4,
                Look.Round("\uE8D7", "Password, Copied", () => { var p = Password(); t.FontSize = 11.5; t.Text = p; ClipPart.Copy(p, true); }, 30, 13),
                Look.Round("\uF158", "Dice", () => { t.FontSize = 24; t.Text = (Next(6) + 1).ToString(); }, 30, 13),
                Look.Round("\uE8AB", "Heads Or Tails", () => { t.FontSize = 20; t.Text = Next(2) == 0 ? "Heads" : "Tails"; }, 30, 13));
            return Tall(Head("\uE8B1", "Generator"), Low(Look.Column(9, t, keys)));
        }
    }

    sealed class PingCard : Card {
        TextBlock n; DotGraph graph; readonly List<double> past = new List<double>(); bool busy;
        protected override double Pace => 5;
        protected override void Wake() => Ask();
        protected override UIElement Build() => Tall(Look.Column(3, Head("\uEC05", "Ping"), n = Big("\u2013", 20)), Look.At(graph = new DotGraph(), 0, 5));
        protected override void Tick() { if (IsLoaded) Ask(); }
        async void Ask() {
            if (busy) return;
            busy = true;
            try {
                using (var p = new System.Net.NetworkInformation.Ping()) {
                    var r = await p.SendPingAsync(Choose.PingHost, 2000);
                    var ok = r.Status == System.Net.NetworkInformation.IPStatus.Success;
                    n.Text = ok ? r.RoundtripTime + " ms" : "No Answer";
                    past.Add(ok ? Math.Max(1, r.RoundtripTime) : 0);
                }
            } catch { n.Text = "No Answer"; past.Add(0); }
            busy = false;
            if (past.Count > 60) past.RemoveAt(0);
            graph.Show(past, Math.Max(40, past.Max()));
        }
    }

    sealed class StampCard : Card {
        TextBlock n, iso;
        protected override double Pace => 1;
        protected override UIElement Build() {
            var b = new Button { Style = (Style)FindResource("Bare"), ToolTip = "Copy", Content = Look.Column(5, n = Big("", 18), iso = Look.Quiet("", 10.5)) };
            b.Click += (s, e) => ClipPart.Copy(n.Text);
            return Tall(Head("\uE8EC", "Timestamp"), Low(b));
        }
        protected override void Tick() { n.Text = DateTimeOffset.UtcNow.ToUnixTimeSeconds().ToString(); iso.Text = DateTime.UtcNow.ToString("yyyy-MM-ddTHH:mm:ssZ"); }
    }
}
