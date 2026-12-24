using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;
using Path = System.IO.Path;

namespace Gimbal {
    /// <summary>What Claude Code used on this PC. Reads numbers, times and chat names from its own files, never what was said, and sends nothing anywhere.</summary>
    static class AI {
        public sealed class Limit { public string Id; public double Percent; public DateTime? Reset; }
        public sealed class Chat { public string Name; public string State; public long Tokens; public DateTime Last; }
        public sealed class Usage {
            public List<Limit> Limits = new List<Limit>();
            public long Five, Today, Week, Life;
            public List<Chat> Chats = new List<Chat>();
            public Limit FiveHours => Limits.FirstOrDefault(l => l.Id == "five");
            public Limit WholeWeek => Limits.FirstOrDefault(l => l.Id == "week");
        }
        sealed class Said { public DateTime At; public long Tokens; public string Chat; }

        public static Usage Now;
        public static bool Looked;
        public static event Action Changed;
        static readonly Dictionary<string, long> read = new Dictionary<string, long>();
        static readonly Dictionary<string, Said> said = new Dictionary<string, Said>();
        static readonly Dictionary<string, string> names = new Dictionary<string, string>();
        static List<Limit> limits = new List<Limit>();
        static DateTime asked = DateTime.MinValue;
        static bool busy;

        static string Base => Environment.GetEnvironmentVariable("CLAUDE_CONFIG_DIR") ?? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".claude");

        public static void Look() {
            if (busy) return;
            busy = true;
            Task.Run(() => {
                Usage u = null;
                try {
                    var home = Path.Combine(Base, "projects");
                    if (Directory.Exists(home)) {
                        foreach (var f in Directory.EnumerateFiles(home, "*.jsonl", SearchOption.AllDirectories)) Count(f);
                        if ((DateTime.Now - asked).TotalMinutes > 4) Ask();
                        u = Sum(DateTime.UtcNow, Running());
                    }
                } catch (Exception e) { Log.Say("AI usage: " + e.Message); }
                Ui.Do(() => { busy = false; Looked = true; if (u != null) Now = u; Changed?.Invoke(); });
            });
        }

        static readonly Regex title = new Regex("^\\{\"type\":\"custom-title\",\"customTitle\":\"((?:[^\"\\\\]|\\\\.)*)\"", RegexOptions.Compiled);
        static readonly Regex message = new Regex("\"id\":\"(msg_[A-Za-z0-9_]+)\"", RegexOptions.Compiled);
        static readonly Regex chat = new Regex("\"sessionId\":\"([^\"]+)\"", RegexOptions.Compiled);
        static readonly Regex number = new Regex("\"(?:input_tokens|cache_creation_input_tokens|output_tokens)\":(\\d+)", RegexOptions.Compiled);

        static void Count(string file) {
            read.TryGetValue(file, out var from);
            using (var s = new FileStream(file, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete)) {
                if (from > s.Length) from = 0;
                if (from == s.Length) return;
                s.Position = from;
                var all = new MemoryStream();
                var part = new byte[1 << 16];
                int n;
                while ((n = s.Read(part, 0, part.Length)) > 0) {
                    var start = 0;
                    for (var i = 0; i < n; i++) {
                        if (part[i] != 10) continue;
                        all.Write(part, start, i - start);
                        from += all.Length + 1;
                        Line(Encoding.UTF8.GetString(all.GetBuffer(), 0, (int)all.Length));
                        all.SetLength(0);
                        start = i + 1;
                    }
                    all.Write(part, start, n - start);
                }
            }
            read[file] = from;
        }

        public static void Line(string line) {
            if (line.StartsWith("{\"type\":\"custom-title\"")) {
                Match t = title.Match(line), c = chat.Match(line);
                if (t.Success && c.Success) names[c.Groups[1].Value] = Regex.Unescape(t.Groups[1].Value);
                return;
            }
            if (line.IndexOf("\"type\":\"assistant\"", StringComparison.Ordinal) < 0) return;
            int u = line.IndexOf("\"usage\":{", StringComparison.Ordinal), w = line.LastIndexOf("\"timestamp\":\"", StringComparison.Ordinal);
            var id = message.Match(line);
            if (u < 0 || w < 0 || !id.Success) return;
            // Each kind of token counts once: the details further on in the line repeat the same numbers.
            var seen = new HashSet<string>();
            long tokens = 0;
            foreach (Match m in number.Matches(line.Substring(u, Math.Min(700, line.Length - u)))) if (seen.Add(m.Value.Split(':')[0])) tokens += long.Parse(m.Groups[1].Value);
            if (!DateTime.TryParse(line.Substring(w + 13, Math.Min(24, line.Length - w - 13)).TrimEnd('"', ',', '}'), CultureInfo.InvariantCulture, DateTimeStyles.AdjustToUniversal | DateTimeStyles.AssumeUniversal, out var at)) return;
            var where = chat.Matches(line).Cast<Match>().LastOrDefault()?.Groups[1].Value ?? "-";
            // A chat that was continued elsewhere repeats its messages: they count once.
            if (said.TryGetValue(id.Groups[1].Value, out var old)) { old.Tokens = Math.Max(old.Tokens, tokens); return; }
            said[id.Groups[1].Value] = new Said { At = at, Tokens = tokens, Chat = where };
        }

        public static void Forget() { said.Clear(); names.Clear(); read.Clear(); limits = new List<Limit>(); }

        public static Usage Sum(DateTime utc, Dictionary<string, string> running) {
            var u = new Usage { Limits = limits.Select(l => new Limit { Id = l.Id, Reset = l.Reset, Percent = l.Reset != null && l.Reset <= utc ? 0 : l.Percent }).ToList() };
            DateTime five = u.FiveHours?.Reset > utc ? u.FiveHours.Reset.Value.AddHours(-5) : utc.AddHours(-5), week = u.WholeWeek?.Reset > utc ? u.WholeWeek.Reset.Value.AddDays(-7) : utc.AddDays(-7), today = utc.ToLocalTime().Date.ToUniversalTime();
            var chats = new Dictionary<string, Chat>();
            foreach (var s in said.Values) {
                u.Life += s.Tokens;
                if (s.At >= five) u.Five += s.Tokens;
                if (s.At >= today) u.Today += s.Tokens;
                if (s.At >= week) u.Week += s.Tokens;
                if (!chats.TryGetValue(s.Chat, out var c)) chats[s.Chat] = c = new Chat { State = "off", Name = names.TryGetValue(s.Chat, out var n) ? n : "Chat" };
                c.Tokens += s.Tokens;
                if (s.At > c.Last) c.Last = s.At;
            }
            foreach (var r in running) {
                if (!chats.TryGetValue(r.Key, out var c)) chats[r.Key] = c = new Chat { Name = names.TryGetValue(r.Key, out var n) ? n : "Chat" };
                c.State = r.Value;
            }
            u.Chats = chats.Values.OrderBy(c => c.State == "busy" ? 0 : c.State == "idle" ? 1 : 2).ThenByDescending(c => c.Last).Take(20).ToList();
            return u;
        }

        static Dictionary<string, string> Running() {
            var list = new Dictionary<string, string>();
            var place = Path.Combine(Base, "sessions");
            if (!Directory.Exists(place)) return list;
            foreach (var f in Directory.GetFiles(place, "*.json")) {
                try {
                    var s = File.ReadAllText(f);
                    var pid = Regex.Match(s, "\"pid\":\\s*(\\d+)");
                    var id = Regex.Match(s, "\"sessionId\":\\s*\"([^\"]+)\"");
                    if (!pid.Success || !id.Success) continue;
                    using (Process.GetProcessById(int.Parse(pid.Groups[1].Value))) { }
                    list[id.Groups[1].Value] = Regex.IsMatch(s, "\"status\":\\s*\"busy\"") ? "busy" : "idle";
                    var name = Regex.Match(s, "\"name\":\\s*\"((?:[^\"\\\\]|\\\\.)*)\"");
                    if (name.Success) names[id.Groups[1].Value] = Regex.Unescape(name.Groups[1].Value);
                } catch { }
            }
            return list;
        }

        static string Tool() {
            string home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), app = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
            var places = (Environment.GetEnvironmentVariable("PATH") ?? "").Split(';').Where(p => p.Trim() != "").Concat(new[] { Path.Combine(home, ".local", "bin") });
            foreach (var p in places) try { var f = Path.Combine(p.Trim().Trim('"'), "claude.exe"); if (File.Exists(f)) return f; } catch { }
            try {
                var own = Path.Combine(app, "Claude", "claude-code");
                return Directory.Exists(own) ? Directory.GetFiles(own, "claude.exe", SearchOption.AllDirectories).OrderByDescending(File.GetLastWriteTimeUtc).FirstOrDefault() : null;
            } catch { return null; }
        }

        /// <summary>Claude Code's own /usage command. It costs no tokens.</summary>
        static void Ask() {
            asked = DateTime.Now;
            var tool = Tool();
            if (tool == null) return;
            var place = Path.Combine(Store.Folder, "ai");
            Directory.CreateDirectory(place);
            using (var p = Process.Start(new ProcessStartInfo(tool, "-p /usage --output-format json --no-session-persistence --strict-mcp-config --setting-sources \"\"") {
                UseShellExecute = false, RedirectStandardOutput = true, RedirectStandardInput = true, CreateNoWindow = true, WorkingDirectory = place, StandardOutputEncoding = Encoding.UTF8,
            })) {
                p.StandardInput.Close();
                var text = p.StandardOutput.ReadToEndAsync();
                if (!p.WaitForExit(45000)) { try { p.Kill(); } catch { } return; }
                var got = Limits(text.Result, DateTime.Now);
                if (got.Count > 0) limits = got;
            }
        }

        public static List<Limit> Limits(string text, DateTime now) {
            var list = new List<Limit>();
            foreach (Match m in Regex.Matches((text ?? "").Replace("\\n", "\n"), "Current (session|week)(?: \\(([^)]*)\\))?: (\\d+)% used([^\\n]*)")) {
                var which = m.Groups[2].Value;
                var r = Regex.Match(m.Groups[4].Value, "resets (?:([A-Z][a-z]{2}) (\\d+)(?:, \\d{4})?(?:,| at) )?(\\d+)(?::(\\d\\d))?\\s*([ap]m)");
                DateTime? reset = null;
                if (r.Success) {
                    var hour = int.Parse(r.Groups[3].Value) % 12 + (r.Groups[5].Value == "pm" ? 12 : 0);
                    var minute = r.Groups[4].Success ? int.Parse(r.Groups[4].Value) : 0;
                    if (r.Groups[1].Success) {
                        var month = "JanFebMarAprMayJunJulAugSepOctNovDec".IndexOf(r.Groups[1].Value, StringComparison.Ordinal) / 3 + 1;
                        var t = new DateTime(now.Year, month, int.Parse(r.Groups[2].Value), hour, minute, 0);
                        reset = t < now.AddDays(-30) ? t.AddYears(1) : t;
                    } else { var t = now.Date.AddHours(hour).AddMinutes(minute); reset = t < now ? t.AddDays(1) : t; }
                    reset = DateTime.SpecifyKind(reset.Value, DateTimeKind.Local).ToUniversalTime();
                }
                list.Add(new Limit { Id = m.Groups[1].Value == "session" ? "five" : which == "" || which == "all models" ? "week" : "week:" + which, Percent = double.Parse(m.Groups[3].Value), Reset = reset });
            }
            return list;
        }

        public static string Short(long n) => n >= 1_000_000 ? (n / 1e6).ToString("0.0", CultureInfo.InvariantCulture) + "M" : n >= 1000 ? n / 1000 + "K" : n.ToString();
        public static string Wait(TimeSpan t) { var m = (int)Math.Ceiling(t.TotalMinutes); return m <= 0 ? "Now" : m < 60 ? m + "m" : m < 1440 ? m / 60 + "h " + m % 60 + "m" : m / 1440 + "d " + m % 1440 / 60 + "h"; }

        public static Usage Demo() {
            var n = DateTime.UtcNow;
            return new Usage {
                Limits = new List<Limit> { new Limit { Id = "five", Percent = 38, Reset = n.AddMinutes(157) }, new Limit { Id = "week", Percent = 61, Reset = n.AddHours(52) } }, Five = 412_000, Today = 1_900_000, Week = 14_300_000, Life = 96_200_000,
                Chats = new List<Chat> { new Chat { Name = "Rocket Website", State = "busy", Tokens = 2_100_000 }, new Chat { Name = "Fix The Printer Script", State = "busy", Tokens = 640_000 }, new Chat { Name = "Homework Planner", State = "idle", Tokens = 1_200_000 }, new Chat { Name = "Python Questions", State = "off", Tokens = 88_000 }, new Chat { Name = "Garden Lights", State = "off", Tokens = 230_000 } },
            };
        }
    }

    sealed class AICard : Card {
        protected override double Pace => 60;
        int beat;
        protected override void Wake() { AI.Changed += Fill; AI.Look(); }
        protected override void Sleep() => AI.Changed -= Fill;
        protected override UIElement Build() => new Grid();
        protected override void Tick() { if (IsLoaded && ++beat % 3 == 0) AI.Look(); Fill(); }

        void Fill() {
            var u = AI.Now;
            if (u == null) {
                Content = Tall(Head("\uE945", "AI Usage"), Look.At(Look.Quiet(AI.Looked ? "Claude Code was not found on this PC." : "Counting\u2026", 11), 0, 7));
                return;
            }
            int busy = u.Chats.Count(c => c.State == "busy"), open = u.Chats.Count(c => c.State != "off");
            var head = Head("\uE945", "AI Usage", Look.Text(busy > 0 ? busy + " Busy" + (Small ? "" : ", " + open + " Open") : Small ? "" : open + " Open", 11, false, Look.Muted));
            if (Small) { Content = Tall(head, Low(Look.Column(6, Bar("5 Hours", u.FiveHours), Bar("Week", u.WholeWeek)))); return; }
            var numbers = new[] { ("5 Hours", u.Five), ("Today", u.Today), ("Week", u.Week), ("Lifetime", u.Life) };
            if (Size == "medium") {
                var side = Look.Column(4, numbers.Select(n => (UIElement)Look.Ends(Look.Text(n.Item1, 11, false, Look.Muted), Look.Text(AI.Short(n.Item2), 11.5, true), 4)).ToArray());
                side.Width = 96;
                Content = Tall(head, Look.At(Look.Ends(Look.Column(6, Bar("5 Hour Limit", u.FiveHours), Bar("Weekly Limit", u.WholeWeek)), side, 14), 0, 6));
                return;
            }
            var row = new System.Windows.Controls.Primitives.UniformGrid { Rows = 1 };
            foreach (var n in numbers) row.Children.Add(Look.Column(0, Look.Text(AI.Short(n.Item2), 16, true), Look.Text(n.Item1, 10.5, false, Look.Muted)));
            var chats = Look.Column(6, u.Chats.Take(5).Select(c => (UIElement)Look.Ends(
                Look.Line(8, new Ellipse { Width = 6, Height = 6, VerticalAlignment = VerticalAlignment.Center, Fill = c.State == "busy" ? Look.B(Look.Hot) : c.State == "idle" ? Look.B(Look.Sand, 0.6) : Look.B(Colors.White, 0.15) }, Look.Text(c.Name, 12, true)),
                Look.Text(AI.Short(c.Tokens), 11, false, Look.Muted), 6)).ToArray());
            Content = Tall(head, Look.At(Look.Column(10, Bar("5 Hour Limit", u.FiveHours), Bar("Weekly Limit", u.WholeWeek), row, chats), 0, 9));
        }

        UIElement Bar(string name, AI.Limit l) {
            string when;
            if (l == null) when = "Not Known Yet";
            else if (l.Reset == null || l.Reset <= DateTime.UtcNow) when = "Starts With Your Next Message";
            else {
                var at = l.Reset.Value.ToLocalTime();
                var wait = AI.Wait(l.Reset.Value - DateTime.UtcNow);
                when = Small ? "Resets In " + wait : "Resets " + (at.Date == DateTime.Today ? "" : at.ToString("ddd ", CultureInfo.InvariantCulture)) + Clock(at) + ", In " + wait;
            }
            var n = Look.Text(l == null ? "\u2013" : Math.Round(l.Percent) + "%", 12.5, true);
            n.SetResourceReference(TextBlock.ForegroundProperty, "Hot");
            return Look.Column(2, Look.Ends(Look.Text(name, Small ? 11 : 12, true), n, 4), new DotBar((l?.Percent ?? 0) / 100, Small ? 18 : 26), Look.Text(when, Small ? 9.5 : 10.5, false, Look.Muted));
        }
    }
}
