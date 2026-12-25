using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;

namespace Gimbal {
    /// <summary>What changed in every version.</summary>
    static class WhatsNew {
        public static readonly (string version, string day, (string glyph, string title, string line)[] items)[] All = {
            ("1.4.3", "25 December 2026", new[] {
                ("\uE8FB", "Small Repairs", "The Mac version got quicker. Nothing changed for Windows."),
            }),
            ("1.4.2", "25 December 2026", new[] {
                ("\uE8D7", "A New License", "Gimbal stays free to use. Changing it or publishing copies is not allowed. The rules are on its GitHub page."),
            }),
            ("1.4.1", "25 December 2026", new[] {
                ("\uE790", "Color Scan", "A new app for Windows. Hold something up to your webcam on white paper, and its color fills your screen. The code is on your clipboard at once."),
                ("\uE7C3", "White Paper Behind It", "The color is measured against the white around it, so the light in your room and the moods of the webcam hardly matter."),
            }),
            ("1.4.0", "25 December 2026", new[] {
                ("\uE7BE", "Tutorials", "Every app shows you how it works, one step at a time with a moving picture. Press How It Works in its tab."),
                ("\uE91B", "720 Wallpapers", "Thirty drawings, from a night city to a galaxy, in 24 colors. And Draw New Ones never runs out."),
                ("\uE790", "It All Moves", "Twelve backgrounds for this window, and smoother animations everywhere."),
                ("\uE76D", "Draw To Open", "Draw a C and an app opens. 36 drawings are ready, the closest one wins, and it runs when you let go of the key."),
                ("\uE80A", "Arrange Your Desktop", "Drag the widgets around on a small map, change their size, or turn one into another."),
                ("\uE8D6", "Your Music App", "Choose Spotify, Apple Music or another app for play and skip."),
                ("\uE793", "Light, Dark Or A Color", "For everything in Gimbal, or just like Windows itself."),
                ("\uE789", "What's New", "This list, and one quiet notification when a new version is there."),
                ("\uE939", "Feedback", "Tell what you think, right from this window."),
            }),
            ("1.3", "24 December 2026", new[] {
                ("\uE7A6", "Skip In A Song", "5 or 10 seconds back or ahead."),
                ("\uE9D9", "AI Usage", "Your Claude limits, tokens and running chats in a widget."),
                ("\uEA3A", "Circles Work", "Drawings show live under your finger, and a crooked circle is a circle too."),
            }),
        };

        public static bool Unseen => Store.Now.Welcomed && Store.Now.SeenNews != About.Version;
        public static void Saw() { if (Store.Now.SeenNews == About.Version) return; Store.Now.SeenNews = About.Version; Store.Save(); }

        /// <summary>One notification after an update, and never after the first installation.</summary>
        public static void Tell() {
            if (!Unseen || !Store.Now.UpdateNotes) return;
            Hub.Tell("Gimbal " + About.Version + " Is Ready", "New: " + string.Join(", ", All[0].items.Take(3).Select(i => i.title)) + ". Click to see everything.", "news");
        }

        public static FrameworkElement List(int version = 0, int most = 99) {
            var tiles = new Look.Tiles(300) { Margin = new Thickness(0, 0, -14, 0) };
            foreach (var i in All[version].items.Take(most)) {
                var g = new Grid { Margin = new Thickness(0, 0, 14, 14) };
                g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(34) });
                g.ColumnDefinitions.Add(new ColumnDefinition());
                var icon = Look.Glyph(i.glyph, 17);
                icon.VerticalAlignment = VerticalAlignment.Top;
                icon.HorizontalAlignment = HorizontalAlignment.Left;
                g.Children.Add(icon);
                var words = Look.Column(2, Look.Text(i.title, 13.5, true), Look.Quiet(i.line, 12));
                Grid.SetColumn(words, 1);
                g.Children.Add(words);
                tiles.Children.Add(g);
            }
            return tiles;
        }
    }

    /// <summary>Feedback goes to a page on GitHub that you still have to send yourself.</summary>
    static class Feedback {
        public const string Repo = "apple-Intelligencefan/Gimbal";
        public const string Folder = "https://github.com/" + Repo + "/tree/feedback/feedback";
        public static string Details => "Gimbal " + About.Version + ", Windows " + Environment.OSVersion.Version;

        public static string Link(string kind, string title, string text, string details) {
            title = title.Length > 120 ? title.Substring(0, 120) : title;
            text = text.Length > 4000 ? text.Substring(0, 4000) : text;
            return "https://github.com/" + Repo + "/issues/new?title=" + Uri.EscapeDataString(kind + ": " + title) + "&body=" + Uri.EscapeDataString(text + (details == "" ? "" : "\n\n---\n" + details));
        }
    }

    /// <summary>Your screen in small. Drag a widget to its place, click it to change it.</summary>
    sealed class DesktopMap : Border {
        readonly Canvas map = new Canvas { ClipToBounds = true };
        readonly Border tools = new Border { MinHeight = 38, Margin = new Thickness(0, 12, 0, 0) };
        readonly double scale;
        Placed chosen;

        public static Size Of(string size) => new Size(size == "small" ? 164 : 344, size == "large" ? 344 : 164);

        /// <summary>On the grid, and never off the screen.</summary>
        public static Point Settle(double x, double y, string size, Size screen) {
            var s = Of(size);
            return new Point(Math.Max(0, Math.Min(Math.Round(x / 20) * 20, screen.Width - s.Width)), Math.Max(0, Math.Min(Math.Round(y / 20) * 20, screen.Height - s.Height)));
        }

        public DesktopMap() {
            var a = SystemParameters.WorkArea;
            scale = 600 / Math.Max(600, a.Width);
            map.Width = a.Width * scale; map.Height = a.Height * scale;
            map.Background = new LinearGradientBrush(Look.Mix(Look.Warm, Look.Ink, 0.55), Look.Mix(Look.Hot, Look.Ink, 0.72), 45);
            map.Clip = new RectangleGeometry(new Rect(0, 0, map.Width, map.Height), 11, 11);
            map.MouseLeftButtonDown += (s, e) => { chosen = null; Paint(); };
            var frame = new Border { CornerRadius = new CornerRadius(12), BorderBrush = Look.B(Look.Veil, 0.2), BorderThickness = new Thickness(1), Child = map, HorizontalAlignment = HorizontalAlignment.Center };
            var all = new StackPanel();
            all.Children.Add(frame);
            all.Children.Add(tools);
            Child = all;
            Paint();
        }

        void Paint() {
            map.Children.Clear();
            foreach (var one in Store.Now.Widgets) {
                var p = one;
                var g = Gadget.Find(p.Gadget);
                if (g == null) continue;
                var size = Of(p.Size);
                var words = Look.Column(3, Look.Glyph(g.Glyph, 16));
                if (size.Height * scale > 44) words.Children.Add(Look.At(Look.Text(g.Title, 10, true), 0, 3));
                foreach (FrameworkElement w in words.Children) w.HorizontalAlignment = HorizontalAlignment.Center;
                words.VerticalAlignment = VerticalAlignment.Center;
                var t = new Border { Width = size.Width * scale, Height = size.Height * scale, CornerRadius = new CornerRadius(24 * scale + 2), Background = Look.B(Look.Panel, 0.9), Child = words, Cursor = Cursors.Hand, BorderThickness = new Thickness(p == chosen ? 2 : 1), BorderBrush = p == chosen ? Look.B(Look.Hot) : Look.B(Look.Veil, 0.25) };
                System.Windows.Automation.AutomationProperties.SetName(t, g.Title);
                Canvas.SetLeft(t, p.X * scale);
                Canvas.SetTop(t, p.Y * scale);
                Point grab = new Point();
                var moved = false;
                t.MouseLeftButtonDown += (s, e) => { e.Handled = true; grab = e.GetPosition(t); moved = false; t.CaptureMouse(); };
                t.MouseMove += (s, e) => {
                    if (!t.IsMouseCaptured) return;
                    var at = e.GetPosition(map);
                    if (!moved && (e.GetPosition(t) - grab).Length < 3) return;
                    moved = true;
                    Canvas.SetLeft(t, at.X - grab.X);
                    Canvas.SetTop(t, at.Y - grab.Y);
                };
                t.MouseLeftButtonUp += (s, e) => {
                    if (!t.IsMouseCaptured) return;
                    t.ReleaseMouseCapture();
                    chosen = p;
                    if (moved) { Put(p, Canvas.GetLeft(t) / scale, Canvas.GetTop(t) / scale); Store.Save(); }
                    Paint();
                };
                map.Children.Add(t);
            }
            Tools();
        }

        static void Put(Placed p, double x, double y) {
            var to = Settle(x, y, p.Size, SystemParameters.WorkArea.Size);
            p.X = to.X; p.Y = to.Y;
        }

        void Tools() {
            var p = chosen;
            if (p == null || !Store.Now.Widgets.Contains(p)) {
                var line = Look.Quiet(Store.Now.Widgets.Count == 0 ? "No widgets yet. Add some below." : "Drag a widget to its place. Click one to change it.", 12.5);
                line.HorizontalAlignment = HorizontalAlignment.Center;
                tools.Child = line;
                return;
            }
            var row = Look.Line(8,
                Look.Pick("Widget", Gadget.All.Select(g => (g.Id, g.Title)), p.Gadget, v => { p.Gadget = v; Store.Save(); Paint(); }, 190),
                Look.Pick("Size", new[] { ("small", "Small"), ("medium", "Medium"), ("large", "Large") }, p.Size, v => { p.Size = v; Put(p, p.X, p.Y); Store.Save(); Paint(); }, 120),
                Look.Push("Remove", () => { Store.Now.Widgets.Remove(p); chosen = null; Store.Save(); Paint(); }));
            row.HorizontalAlignment = HorizontalAlignment.Center;
            tools.Child = row;
        }
    }
}

namespace Gimbal {
    /// <summary>The apps in the Start menu, for a letter that opens one.</summary>
    static class StartApps {
        static List<string> all;
        public static List<string> With(string letter) {
            if (all == null) {
                all = new List<string>();
                foreach (var place in new[] { Environment.SpecialFolder.CommonPrograms, Environment.SpecialFolder.Programs })
                    try { all.AddRange(System.IO.Directory.EnumerateFiles(Environment.GetFolderPath(place), "*.lnk", System.IO.SearchOption.AllDirectories)); } catch (Exception e) { Log.Say("Start menu: " + e.Message); }
            }
            string Name(string p) => System.IO.Path.GetFileNameWithoutExtension(p);
            return all.Where(p => Name(p).StartsWith(letter, StringComparison.OrdinalIgnoreCase) && Name(p).IndexOf("uninstall", StringComparison.OrdinalIgnoreCase) < 0)
                .GroupBy(Name).Select(g => g.First()).OrderBy(p => Name(p) == "Claude" ? 0 : 1).ThenBy(Name).Take(30).ToList();
        }
    }
}
