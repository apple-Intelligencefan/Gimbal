using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using System.Windows.Threading;

namespace Gimbal {
    /// <summary>The one window: all apps, and a tab for each app you added.</summary>
    sealed class Launcher : Window {
        readonly StackPanel side = new StackPanel();
        readonly Border page = new Border();
        readonly ScrollViewer scroll = new ScrollViewer { VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Padding = new Thickness(28, 26, 28, 28) };
        string now = "apps", drawn = "";
        string PageKey => now + Store.Now.LookKey() + string.Join(",", Store.Now.Added);

        public Launcher() {
            Title = "Gimbal";
            Width = 1040; Height = 720; MinWidth = 860; MinHeight = 560;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;
            Background = Look.B(Look.Ink);
            Icon = BitmapFrame.Create(About.Icon());
            SourceInitialized += (s, e) => Native.Dark(new System.Windows.Interop.WindowInteropHelper(this).Handle);
            var root = new Grid();
            root.Children.Add(new DotFloor());
            var g = new Grid();
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(214) });
            g.ColumnDefinitions.Add(new ColumnDefinition());
            var left = new Border { Background = Look.B(Look.Panel, 0.86), BorderBrush = Look.B(Look.Veil, 0.07), BorderThickness = new Thickness(0, 0, 1, 0), Padding = new Thickness(12, 20, 12, 12), Child = new ScrollViewer { Content = side, VerticalScrollBarVisibility = ScrollBarVisibility.Hidden } };
            Grid.SetColumn(scroll, 1);
            scroll.Content = page;
            g.Children.Add(left);
            g.Children.Add(scroll);
            root.Children.Add(g);
            Content = root;
            Action changed = () => { if (drawn != PageKey) Draw(); else DrawSide(); };
            Store.Changed += changed;
            Closed += (s, e) => Store.Changed -= changed;
            if (!Store.Now.Welcomed) now = "welcome";
            Draw();
        }

        public void Open(string where) { now = where; scroll.ScrollToTop(); Draw(); }

        void Draw() {
            if (PartInfo.All.Any(p => p.Id == now) && !Store.Now.Added.Contains(now)) now = "apps";
            drawn = PageKey;
            Background = Look.B(Look.Ink);
            DrawSide();
            FrameworkElement p;
            switch (now) {
                case "welcome": p = Welcome(); break;
                case "apps": p = Apps(); break;
                case "look": p = LookPage(); break;
                case "test": p = TestPage(); break;
                case "about": p = AboutPage(); break;
                case "news": p = NewsPage(); break;
                case "feedback": p = FeedbackPage(); break;
                default: p = AppPage(PartInfo.Of(now)); break;
            }
            p.MaxWidth = 860;
            p.HorizontalAlignment = HorizontalAlignment.Stretch;
            page.Child = p;
            if (Store.Now.Motion) { p.Opacity = 0; Look.Fade(p, 1, 0.16); }
        }

        void DrawSide() {
            side.Children.Clear();
            var name = Look.Line(10, new Image { Source = BitmapFrame.Create(About.Icon()), Width = 28, Height = 28 }, Look.Text("Gimbal", 17, true));
            foreach (FrameworkElement e in name.Children) e.VerticalAlignment = VerticalAlignment.Center;
            side.Children.Add(Look.At(name, 6, 0, 0, 14));
            void Row(string id, string title, string glyph, bool? lit = null) {
                var on = now == id;
                var icon = Look.Glyph(glyph, 14, on ? Look.OnHot : Look.Hot);
                icon.Width = 24;
                UIElement dot = lit == null ? null : new Ellipse { Width = 7, Height = 7, Fill = lit.Value ? Look.B(on ? Look.OnHot : Look.Hot) : Look.B(Look.Veil, 0.16), VerticalAlignment = VerticalAlignment.Center };
                var b = new Button { Style = (Style)Application.Current.FindResource("Side"), Content = Look.Ends(Look.Line(7, icon, Look.Text(title, 13, true, on ? Look.OnHot : Look.Sand)), dot), Background = on ? Look.B(Look.Hot) : Brushes.Transparent, HorizontalContentAlignment = HorizontalAlignment.Stretch, Margin = new Thickness(0, 0, 0, 2) };
                System.Windows.Automation.AutomationProperties.SetName(b, title);
                b.Click += (s, e) => Open(id);
                side.Children.Add(b);
            }
            Row("apps", "All Apps", "\uE71D");
            if (Store.Now.Added.Count > 0) side.Children.Add(Look.At(Look.Quiet("Your Apps", 11), 8, 12, 0, 5));
            foreach (var p in PartInfo.All.Where(p => Store.Now.Added.Contains(p.Id))) Row(p.Id, p.Title, p.Glyph, Store.Now.IsOn(p.Id));
            side.Children.Add(Look.At(Look.Quiet("Gimbal", 11), 8, 12, 0, 5));
            Row("look", "Look", "\uE790");
            Row("news", "What's New", "\uE789", WhatsNew.Unseen ? true : (bool?)null);
            Row("feedback", "Feedback", "\uE939");
            Row("test", "Test", "\uE9D5");
            Row("about", "About", "\uE946");
        }

        static StackPanel Page(string title, string line, params UIElement[] parts) {
            var head = Look.Column(3, Look.Text(title, 26, true), Look.Quiet(line, 13));
            var all = new List<UIElement> { head };
            all.AddRange(parts.Where(p => p != null));
            return Look.Column(16, all.ToArray());
        }

        // ---- Apps

        FrameworkElement Welcome() {
            var go = Look.Push("Choose Your Apps", () => { Store.Now.Welcomed = true; Store.Save(); Open("apps"); }, true);
            go.HorizontalAlignment = HorizontalAlignment.Left;
            var art = new Image { Source = BitmapFrame.Create(About.Icon()), Width = 116, Height = 116, HorizontalAlignment = HorizontalAlignment.Left };
            return Look.At(Look.Column(18, art, Look.Text("Welcome To Gimbal", 34, true), Look.Quiet("Seven small apps in one. Add the ones you like, and each gets its own tab here. What you do not add uses nothing.", 15), go), 20, 70);
        }

        FrameworkElement Apps() {
            var grid = new Look.Tiles(240) { Margin = new Thickness(-7, 0, -7, 0) };
            foreach (var p in PartInfo.All) {
                var id = p.Id;
                var added = Store.Now.Added.Contains(id);
                var icon = new Border { Width = 46, Height = 46, CornerRadius = new CornerRadius(13), HorizontalAlignment = HorizontalAlignment.Left, Background = added ? Look.B(Look.Hot) : Look.B(Look.Raised), Child = Look.Glyph(p.Glyph, 20, added ? Look.OnHot : Look.Warm) };
                ((FrameworkElement)icon.Child).HorizontalAlignment = HorizontalAlignment.Center;
                ((FrameworkElement)icon.Child).VerticalAlignment = VerticalAlignment.Center;
                var line = Look.Quiet(p.Line, 12);
                line.Height = 64;
                var press = added ? Look.Push("Open", () => Open(id)) : Look.Push("Add", () => { Hub.Switch(id, true); Open(id); }, true);
                press.HorizontalAlignment = HorizontalAlignment.Left;
                var card = Look.Plate(Look.Column(9, icon, Look.Text(p.Title, 16, true), line, press));
                card.Margin = new Thickness(7);
                grid.Children.Add(card);
            }
            if (WhatsNew.Unseen) {
                // On top of the first page after an update. It covers nothing, and one click puts it away.
                var got = Look.Push("Got It", () => { WhatsNew.Saw(); Open("apps"); }, true);
                return Page("Apps", "Add an app and it gets its own tab. What you do not add uses nothing.",
                    Look.Plate(Look.Column(14, Look.Ends(Look.Text("New In " + About.Version, 16, true).Middle(), got), WhatsNew.List())), grid);
            }
            return Page("Apps", "Add an app and it gets its own tab. What you do not add uses nothing.", grid);
        }

        FrameworkElement AppPage(PartInfo p) {
            var more = Look.Push("Remove", () => { Hub.Remove(p.Id); Open("apps"); });
            more.ToolTip = "Its settings stay for when you add it again.";
            var toggle = Look.Switch(p.Title, Store.Now.IsOn(p.Id), on => Hub.Switch(p.Id, on));
            toggle.VerticalAlignment = VerticalAlignment.Center;
            var head = Look.Ends(Look.Column(3, Look.Text(p.Title, 26, true), Look.Quiet(p.Line, 13)), Look.Line(14, more, toggle), 20);
            var all = new List<UIElement> { head };
            switch (p.Id) {
                case "trackpad": all.AddRange(PadPages()); break;
                case "dock": all.AddRange(DockPages()); break;
                case "notch": all.AddRange(NotchPages()); break;
                case "widgets": all.AddRange(WidgetPages()); break;
                case "windows": all.AddRange(SnapPages()); break;
                case "clipboard": all.AddRange(ClipPages()); break;
                default: all.AddRange(WallPages()); break;
            }
            return Look.Column(16, all.ToArray());
        }

        // ---- The pages of each app

        static FrameworkElement ActionPick(string name, PadAction a, double width = 200) {
            var box = new StackPanel { Width = width };
            var field = Look.Field(name + " Value", a.Value, t => { a.Value = t; Store.Save(); }, width, "ctrl+shift+t, a path or a text");
            field.Margin = new Thickness(0, 5, 0, 0);
            bool Wants(string k) => k == "keystroke" || k == "open" || k == "typeText";
            field.Visibility = Wants(a.Kind) ? Visibility.Visible : Visibility.Collapsed;
            box.Children.Add(Look.Pick(name, Actions.All.Select(i => (i.Id, i.Title)), a.Kind, k => { a.Kind = k; field.Visibility = Wants(k) ? Visibility.Visible : Visibility.Collapsed; Store.Save(); }, width));
            box.Children.Add(field);
            return box;
        }

        static void Do(Action a) { a(); Store.Save(); }

        IEnumerable<UIElement> PadPages() {
            var s = Store.Now.Pad;
            var hint = PadPart.HasTouchpad ? "Gimbal sees your trackpad. Hold the key, and the pad opens." : "No precision trackpad here, so the pad works with your mouse: hold the key and move.";
            yield return Look.Plate(Look.Line(12, Look.Glyph("\uE946", 16, Look.Warm), Look.Quiet(hint, 13)));
            yield return Look.Section("The Key",
                Look.Row("Hold This Key", "Tap it twice to keep the pad open.", Look.Pick("Key", PadPart.KeysToHold.Select(k => (k.id, k.title)), s.Key, k => Do(() => s.Key = k))),
                Look.SwitchRow("Freeze The Pointer", "The pointer stays where it is while the pad is open.", s.Freeze, v => Do(() => s.Freeze = v)),
                Look.SwitchRow("Tap Twice To Lock", "The pad stays open until you tap the key again.", s.Latch, v => Do(() => s.Latch = v)),
                Look.Row("Works With", "The trackpad, or the mouse on a PC without one.", Look.Pick("Works With", new[] { ("auto", "What Is There"), ("touchpad", "Trackpad"), ("mouse", "Mouse") }, s.Input, v => Do(() => s.Input = v))),
                Look.SliderRow("Wait", "So a normal press of the key does nothing.", s.Delay, 0, 0.5, v => v.ToString("0.00") + " s", v => Do(() => s.Delay = v)));
            FrameworkElement Slider(string title, SliderSlot slot) => Look.Row(title, "Slide along this edge.", Look.Pick(title, new[] { ("off", "Off") }.Concat(Sliders.All.Where(x => x.id != "off").Select(x => (x.id, x.title))), slot.Kind, k => Do(() => slot.Kind = k)));
            yield return Look.Section("Edges", Slider("Left Edge", s.Left), Slider("Right Edge", s.Right), Slider("Bottom Edge", s.Bottom),
                Look.SliderRow("Edge Width", "How wide the edges are.", s.Edge, 0.06, 0.3, v => Math.Round(v * 100) + "%", v => Do(() => s.Edge = v)));
            var buttons = new List<UIElement>();
            for (var i = 0; i < s.Row1.Count; i++) {
                var b = s.Row1[i];
                buttons.Add(Look.Row("Button " + (i + 1), "Tap, and hold.", Look.Line(8, ActionPick("Tap " + (i + 1), b.Tap, 172), ActionPick("Hold " + (i + 1), b.Hold, 172))));
            }
            var few = Look.Push("One Less", () => { if (s.Row1.Count > 1) { s.Row1.RemoveAt(s.Row1.Count - 1); Store.Save(); Draw(); } });
            var extra = Look.Push("One More", () => { if (s.Row1.Count < 6) { s.Row1.Add(new PadButton()); Store.Save(); Draw(); } });
            buttons.Add(Look.Line(8, few, extra));
            yield return Look.Section("Buttons At The Top", buttons.ToArray());
            var shapes = new List<UIElement>();
            foreach (var one in s.Drawn.ToList()) {
                var shape = one;
                var away = Look.Round("\uE74D", "Remove " + shape.Name, () => { s.Drawn.Remove(shape); Store.Save(); Draw(); }, 28, 12);
                shapes.Add(Look.Row(shape.Name, shape.Samples.Count == 1 ? "One drawing" : shape.Samples.Count + " drawings", Look.Line(8, new ShapeView(shape) { Width = 44, Height = 34 }, ActionPick(shape.Name, shape.Action, 172), Look.Switch(shape.Name, shape.On, v => Do(() => shape.On = v)), away)));
            }
            shapes.Add(new DrawBox(s, Draw));
            shapes.Add(Look.SwitchRow("Run On Release", "A drawing waits until you let go of the key. Tap once to take it back.", s.OnRelease, v => Do(() => s.OnRelease = v)));
            shapes.Add(Look.SwitchRow("Closest Drawing Wins", "Off does nothing when a drawing is not clear.", s.Closest, v => Do(() => s.Closest = v)));
            shapes.Add(Look.SwitchRow("Turn Into The Clean Drawing", "Off keeps the line you drew yourself.", s.Clean, v => Do(() => s.Clean = v)));
            yield return Ready(s);
            yield return Look.Section("Shapes You Draw", shapes.ToArray());
            yield return Look.Section("On Your Screen",
                Look.SwitchRow("Show The Pad", "A small picture of the pad while you hold the key.", s.Display, v => Do(() => s.Display = v)),
                Look.SwitchRow("Draw A Trail", "Your drawing glows on the pad.", s.Trail, v => Do(() => s.Trail = v)),
                Look.SwitchRow("Sounds", "A soft tick when something happens.", s.Sounds, v => Do(() => s.Sounds = v)),
                Look.Row("Place", "Where the pad shows up.", Look.Pick("Place", new[] { ("bottom", "Bottom"), ("center", "Center"), ("top", "Top"), ("pointer", "At The Pointer") }, s.Place, v => Do(() => s.Place = v))),
                Look.SliderRow("Size", "", s.Scale, 0.7, 1.6, v => Math.Round(v * 100) + "%", v => Do(() => s.Scale = v)));
            yield return ListOf("Quiet In These Apps", "In these the key does nothing special, for example in a game.", s.QuietApps, "App Name");
        }

        /// <summary>Letters and figures to pick from, with an app that starts with that letter.</summary>
        FrameworkElement Ready(PadSettings s) {
            var action = new PadAction("open");
            string chosen = null;
            var below = new Border { Margin = new Thickness(0, 10, 0, 0), Child = Look.Quiet("Click a drawing, and say what it opens.", 12) };
            var tiles = new WrapPanel();
            Button last = null;
            foreach (var one in Library.All) {
                var name = one.name;
                var b = new Button { Style = (Style)Application.Current.FindResource("Bare"), Padding = new Thickness(6), Width = 66, Content = Look.Column(3, new ShapeView(Library.Shape(name, null)) { Width = 44, Height = 38 }, new TextBlock { Text = name, FontSize = 10.5, Foreground = Look.B(Look.Muted), HorizontalAlignment = HorizontalAlignment.Center }) };
                System.Windows.Automation.AutomationProperties.SetName(b, name);
                b.Click += (o, e) => {
                    if (last != null) last.Background = Brushes.Transparent;
                    last = b;
                    b.Background = Look.B(Look.Hot, 0.25);
                    chosen = name;
                    var apps = name.Length == 1 ? StartApps.With(name) : new List<string>();
                    action = new PadAction("open", apps.FirstOrDefault() ?? "");
                    var add = Look.Push("Add " + name, () => {
                        if (action.Empty || action.Kind == "open" && action.Value.Trim() == "") return;
                        var shape = Library.Shape(name, action);
                        // Two drawings that look the same would get in each other's way, so the older one rests.
                        var twin = Recognizer.Clash(Recognizer.Unpack(shape.Samples[0]), s.Drawn.Where(x => x.On));
                        if (twin != null) twin.On = false;
                        s.Drawn.Add(shape);
                        Store.Save();
                        Draw();
                    }, true);
                    FrameworkElement pick = null;
                    if (apps.Count > 0) pick = Look.Pick("Apps With " + name, apps.Select(p => (p, System.IO.Path.GetFileNameWithoutExtension(p))), apps[0], p => { action.Kind = "open"; action.Value = p; below.Child = null; Show_(); }, 190);
                    void Show_() {
                        foreach (var x in new FrameworkElement[] { pick, add }) (x?.Parent as Panel)?.Children.Remove(x);
                        below.Child = Look.Line(8, pick, ActionPick("What " + name + " Does", action, 210), add);
                    }
                    Show_();
                };
                tiles.Children.Add(b);
            }
            return Look.Section("Ready-Made Drawings", tiles, below);
        }

        FrameworkElement ListOf(string title, string line, List<string> list, string hint) {
            var rows = new List<UIElement> { Look.Quiet(line, 12) };
            foreach (var one in list.ToList()) { var name = one; rows.Add(Look.At(Look.Ends(Look.Text(name, 13, true).Middle(), Look.Round("\uE711", "Remove " + name, () => { list.Remove(name); Store.Save(); Draw(); }, 26, 11)), 0, 7)); }
            var typed = "";
            rows.Add(Look.At(Look.Line(8, Look.Field(title, "", t => typed = t, 220, hint), Look.Push("Add", () => { if (typed.Trim() != "" && !list.Contains(typed.Trim())) { list.Add(typed.Trim()); Store.Save(); Draw(); } })), 0, 12));
            return Look.Section(title, rows.ToArray());
        }

        IEnumerable<UIElement> DockPages() {
            var d = Store.Now.Dock;
            yield return Look.Section("The Dock",
                Look.SliderRow("Size", "It gets smaller by itself when it does not fit.", d.Size, 28, 96, v => Math.Round(v).ToString(), v => Do(() => d.Size = Math.Round(v))),
                Look.SwitchRow("Grow Under The Pointer", "Icons near the pointer get bigger.", d.Grow, v => Do(() => d.Grow = v)),
                Look.SwitchRow("Names", "Shows the name above an icon.", d.Names, v => Do(() => d.Names = v)),
                Look.SwitchRow("Open Apps", "Also shows apps that are open and not in your list.", d.OpenApps, v => Do(() => d.OpenApps = v)),
                Look.Row("Hide", "", Look.Pick("Hide", new[] { ("smart", "When A Window Is In The Way"), ("always", "Always"), ("never", "Never") }, d.Hiding, v => Do(() => d.Hiding = v), 230)),
                Look.SwitchRow("Hide The Windows Taskbar", "It comes back when you point at its edge, and when you switch this off.", d.HideTaskbar, v => Do(() => d.HideTaskbar = v)));
            var rows = new List<UIElement>();
            var apps = d.Apps.Count > 0 ? d.Apps : DockPart.Standard();
            foreach (var one in apps.ToList()) {
                var path = one;
                void Move(int by) { if (d.Apps.Count == 0) d.Apps.AddRange(apps); var i = d.Apps.IndexOf(path); var to = i + by; if (i < 0 || to < 0 || to >= d.Apps.Count) return; d.Apps.RemoveAt(i); d.Apps.Insert(to, path); Store.Save(); Draw(); }
                var name = System.IO.Path.GetFileNameWithoutExtension(path);
                rows.Add(Look.At(Look.Ends(Look.Line(10, new Image { Source = AppIcon.Of(path), Width = 24, Height = 24 }, Look.Text(name, 13, true).Middle()), Look.Line(4, Look.Round("\uE70E", "Up " + name, () => Move(-1), 26, 10), Look.Round("\uE70D", "Down " + name, () => Move(1), 26, 10), Look.Round("\uE711", "Remove " + name, () => { if (d.Apps.Count == 0) d.Apps.AddRange(apps); d.Apps.Remove(path); Store.Save(); Draw(); }, 26, 10))), 0, rows.Count == 0 ? 0 : 7));
            }
            var more = Look.Push("Add An App", () => {
                var o = new Microsoft.Win32.OpenFileDialog { Filter = "Apps|*.lnk;*.exe|Everything|*.*", DereferenceLinks = false, InitialDirectory = Environment.GetFolderPath(Environment.SpecialFolder.CommonPrograms) };
                if (o.ShowDialog(this) != true) return;
                if (d.Apps.Count == 0) d.Apps.AddRange(apps);
                if (!d.Apps.Contains(o.FileName)) d.Apps.Add(o.FileName);
                Store.Save(); Draw();
            });
            more.HorizontalAlignment = HorizontalAlignment.Left;
            rows.Add(Look.At(more, 0, 12));
            yield return Look.Section("Apps", rows.ToArray());
            yield return Chooser("Widgets In The Dock", d.Gadgets);
        }

        FrameworkElement Chooser(string title, List<string> chosen) {
            var wrap = new WrapPanel();
            foreach (var one in Gadget.All) {
                var g = one;
                Button b = null;
                b = Look.Push(g.Title, () => { if (!chosen.Remove(g.Id)) chosen.Add(g.Id); Paint(); Store.Save(); }, false, g.Glyph);
                b.Margin = new Thickness(0, 0, 7, 7);
                void Paint() { b.Background = chosen.Contains(g.Id) ? Look.B(Look.Hot, 0.85) : Look.B(Look.Veil, 0.08); }
                Paint();
                wrap.Children.Add(b);
            }
            return Look.Section(title, wrap);
        }

        IEnumerable<UIElement> NotchPages() {
            var n = Store.Now.Notch;
            yield return Look.Section("The Notch",
                Look.SwitchRow("Open On Hover", "Rest the pointer on it. Off means you click.", n.Hover, v => Do(() => n.Hover = v)),
                Look.SwitchRow("Show What Plays", "The closed notch shows the song.", n.Live, v => Do(() => n.Live = v)),
                Look.SwitchRow("Volume", "Shows the volume when it changes.", n.Volume, v => Do(() => n.Volume = v)),
                Look.SwitchRow("Caps Lock", "Shows when Caps Lock goes on or off.", n.Caps, v => Do(() => n.Caps = v)),
                Look.SwitchRow("Charger", "Shows when you plug the charger in or out.", n.Power, v => Do(() => n.Power = v)),
                Look.SliderRow("Width", "", n.Width, 120, 420, v => Math.Round(v).ToString(), v => Do(() => n.Width = Math.Round(v))));
            yield return Chooser("What It Opens", n.Tabs);
        }

        IEnumerable<UIElement> WidgetPages() {
            yield return Look.Section("Your Desktop", new DesktopMap());
            foreach (var group in Gadget.All.GroupBy(g => g.Group)) {
                var wrap = new Look.Tiles(180) { Margin = new Thickness(0, 0, -10, -10) };
                foreach (var one in group) {
                    var g = one;
                    var add = Look.Push("Add", () => { var p = WidgetPart.Free(g.Best); Store.Now.Widgets.Add(new Placed(g.Id, g.Best, p.X, p.Y)); Store.Save(); }, true);
                    add.HorizontalAlignment = HorizontalAlignment.Left;
                    var line = Look.Quiet(g.Line, 11.5);
                    line.Height = 34;
                    var card = new Border { Margin = new Thickness(0, 0, 10, 10), Padding = new Thickness(13), CornerRadius = new CornerRadius(14), Background = Look.B(Look.Veil, 0.05), Child = Look.Column(7, Look.Line(8, Look.Glyph(g.Glyph, 15, Look.Hot), Look.Text(g.Title, 13, true)), line, add) };
                    wrap.Children.Add(card);
                }
                yield return Look.Section(group.Key, wrap);
            }
            yield return ChoicePages();
        }

        FrameworkElement ChoicePages() {
            var c = Store.Now.Choices;
            var date = c.Dates.FirstOrDefault() ?? new DateMark { Name = "New Year", Day = "2027-01-01" };
            if (c.Dates.Count == 0) c.Dates.Add(date);
            var zones = TimeZoneInfo.GetSystemTimeZones().Select(z => (z.Id, z.DisplayName)).ToList();
            while (c.Clocks.Count < 3) c.Clocks.Add("UTC");
            return Look.Section("What They Show",
                Look.SwitchRow("24-Hour Clock", "", c.LongTime, v => Do(() => c.LongTime = v)),
                Look.Row("Countdown", "A name and a day, such as 2027-01-01.", Look.Line(8, Look.Field("Countdown Name", date.Name, t => Do(() => date.Name = t), 130), Look.Field("Countdown Day", date.Day, t => { if (DateTime.TryParse(t, System.Globalization.CultureInfo.InvariantCulture, System.Globalization.DateTimeStyles.None, out _)) Do(() => date.Day = t); }, 110))),
                Look.Row("World Clock 1", "", Look.Pick("World Clock 1", zones, c.Clocks[0], v => Do(() => c.Clocks[0] = v), 260)),
                Look.Row("World Clock 2", "", Look.Pick("World Clock 2", zones, c.Clocks[1], v => Do(() => c.Clocks[1] = v), 260)),
                Look.Row("World Clock 3", "", Look.Pick("World Clock 3", zones, c.Clocks[2], v => Do(() => c.Clocks[2] = v), 260)),
                Look.Row("Jump In Music", "How far back and forward goes.", Look.Pick("Jump In Music", new[] { ("5", "5 Seconds"), ("10", "10 Seconds"), ("15", "15 Seconds"), ("30", "30 Seconds") }, c.SkipSeconds.ToString(), v => Do(() => c.SkipSeconds = int.Parse(v)))),
                Look.SliderRow("Focus", "", c.FocusMinutes, 5, 90, v => Math.Round(v) + " min", v => Do(() => c.FocusMinutes = (int)Math.Round(v))),
                Look.SliderRow("Rest", "", c.RestMinutes, 1, 30, v => Math.Round(v) + " min", v => Do(() => c.RestMinutes = (int)Math.Round(v))));
        }

        IEnumerable<UIElement> SnapPages() {
            var s = Store.Now.Snap;
            yield return Look.Section("Windows",
                Look.SwitchRow("Glide", "Windows move to their place instead of jumping.", s.Glide, v => Do(() => s.Glide = v)),
                Look.SliderRow("Gap", "The room between windows.", s.Gap, 0, 40, v => Math.Round(v) + " px", v => Do(() => s.Gap = Math.Round(v))));
            yield return Look.Section("Shortcuts", Snap.Places.Select(p => {
                s.Keys.TryGetValue(p.id, out var combo);
                return (UIElement)Look.Row(p.title, Snap.Taken.Contains(p.id) ? "Another app already uses this shortcut." : "", new KeyBox(p.title, combo, k => Do(() => s.Keys[p.id] = k)));
            }).ToArray());
        }

        IEnumerable<UIElement> ClipPages() {
            var c = Store.Now.Clips;
            yield return Look.Section("Clipboard",
                Look.Row("Shortcut", "Opens everything you copied.", new KeyBox("Shortcut", c.Key, k => Do(() => c.Key = k))),
                Look.SliderRow("Remember", "How many things. Pinned ones always stay.", c.Keep, 20, 1000, v => (Math.Round(v / 10) * 10).ToString(), v => Do(() => c.Keep = (int)Math.Round(v / 10) * 10)),
                Look.SwitchRow("Pictures", "Also remembers pictures you copy.", c.Pictures, v => Do(() => c.Pictures = v)),
                Look.SwitchRow("Keep After A Restart", "Texts are saved on this PC, locked with your Windows account.", c.OnDisk, v => { Do(() => c.OnDisk = v); ClipPart.Save(); }),
                Look.At(Look.Line(8, Look.Push("Open It", ClipPart.Show, true), Look.Push("Forget Everything", () => { ClipPart.All.RemoveAll(x => !x.Pin); ClipPart.Save(); })), 0, 10));
            yield return ListOf("Never From These Apps", "Password managers also mark what nobody may keep, and Gimbal listens to that.", c.QuietApps, "App Name");
        }

        IEnumerable<UIElement> WallPages() {
            var w = Store.Now.Wall;
            yield return Look.Section("Every Day", Look.SwitchRow("A New One Every Day", "Gimbal chooses.", w.Daily, v => Do(() => w.Daily = v)));
            var colors = new WrapPanel();
            var grid = new Look.Tiles(210) { Margin = new Thickness(-6, 4, -6, 0) };
            var theme = w.Theme;
            void Fill() {
                grid.Children.Clear();
                foreach (var one in Walls.Styles) {
                    var style = one;
                    var shot = new Image { Source = Walls.Paint(style.id, theme, 384, 216), Stretch = Stretch.Uniform };
                    shot.SizeChanged += (s, e) => shot.Clip = new RectangleGeometry(new Rect(e.NewSize), 12, 12);
                    var b = new Button { Style = (Style)Application.Current.FindResource("Bare"), Padding = new Thickness(6), Content = Look.Column(5, shot, Look.Text(style.title, 12, true)) };
                    System.Windows.Automation.AutomationProperties.SetName(b, style.title);
                    b.Click += (s, e) => WallPart.Set(style.id, theme);
                    grid.Children.Add(b);
                }
            }
            foreach (var one in Walls.Colors) { var c = one; var b = Look.Push(c.title, () => { theme = c.id; Fill(); }); b.Margin = new Thickness(0, 0, 7, 7); b.BorderBrush = Look.B(Look.Hex(c.bright)); b.BorderThickness = new Thickness(1.4); colors.Children.Add(b); }
            Fill();
            yield return Look.Section("Click One To Use It", colors, grid);
        }

        // ---- Look, test, about

        FrameworkElement LookPage() {
            var c = Store.Now;
            var row = new WrapPanel();
            foreach (var t in Look.Themes) {
                var id = t.Key;
                var dot = new Ellipse { Width = 34, Height = 34, Fill = new LinearGradientBrush(Look.Hex(t.Value.Item1), Look.Hex(t.Value.Item2), 45), Stroke = c.Theme == id ? Look.B(Look.Sand) : null, StrokeThickness = 2.5 };
                var b = new Button { Style = (Style)Application.Current.FindResource("Bare"), Padding = new Thickness(8), Content = Look.Column(5, dot, Look.Text(char.ToUpper(id[0]) + id.Substring(1), 11.5, true)) };
                b.Click += (s, e) => Do(() => c.Theme = id);
                row.Children.Add(b);
            }
            return Page("Look", "One color and one kind of glass for everything.",
                Look.Section("Color", row, Look.Row("Your Own Color", "Six letters and numbers, such as E5402B.", Look.Field("Your Own Color", c.CustomHex, t => { t = t.Trim().TrimStart('#'); if (t.Length == 6 && t.All(Uri.IsHexDigit)) Do(() => { c.CustomHex = t.ToUpperInvariant(); c.Theme = "custom"; }); }, 110))),
                Look.Section("Light Or Dark",
                    Look.Row("Gimbal Is", "Like Windows changes together with your PC.", Look.Pick("Light Or Dark", new[] { ("dark", "Dark"), ("light", "Light"), ("system", "Like Windows"), ("color", "A Color") }, c.Skin, v => Do(() => c.Skin = v))),
                    Look.Row("That Color", "Six letters and numbers, such as 143B4A.", Look.Field("That Color", c.SkinHex, t => { t = t.Trim().TrimStart('#'); if (t.Length == 6 && t.All(Uri.IsHexDigit)) Do(() => { c.SkinHex = t.ToUpperInvariant(); c.Skin = "color"; }); }, 110))),
                Look.Section("Music App", Look.Row("Play, Next And Skip Are For", "Whatever Plays follows the app that makes sound.", Look.Pick("Music App", Music.Players.Select(p => (p.id, p.title)), c.Player, v => Do(() => c.Player = v)))),
                Look.Section("Glass", Look.SliderRow("Darkness", "Lower lets more of your screen through.", c.Glass, 0.4, 1, v => Math.Round(v * 100) + "%", v => Do(() => c.Glass = v)), Look.SwitchRow("Dots", "The floor of dots behind everything.", c.Dots, v => Do(() => c.Dots = v)), Look.SwitchRow("Animations", "Everything glides instead of jumping.", c.Motion, v => Do(() => c.Motion = v))));
        }

        FrameworkElement NewsPage() {
            if (WhatsNew.Unseen) Ui.After(0.1, WhatsNew.Saw);
            return Page("What's New", "Everything that changed, version by version.", WhatsNew.All.Select((r, i) => (UIElement)Look.Section("Version " + r.version + ", " + r.day, WhatsNew.List(i))).ToArray());
        }

        FrameworkElement FeedbackPage() {
            string kind = "Idea", title = "";
            var details = true;
            var text = new TextBox { AcceptsReturn = true, TextWrapping = TextWrapping.Wrap, Height = 150, VerticalContentAlignment = VerticalAlignment.Top, Tag = "Tell More" };
            System.Windows.Automation.AutomationProperties.SetName(text, "Tell More");
            var said = Look.Quiet("", 12);
            var send = Look.Push("Send On GitHub", () => {
                if (title.Trim() == "") { said.Text = "Write a few words at the top first."; return; }
                Actions.Open(Feedback.Link(kind, title.Trim(), text.Text, details ? Feedback.Details : ""));
                said.Text = "One more click on the page that opened.";
            }, true);
            return Page("Feedback", "An idea, a problem, or something you like. The maker of Gimbal reads all of it.",
                Look.Section("Your Words",
                    Look.Line(10, Look.Pick("Kind", new[] { ("Idea", "Idea"), ("Problem", "Problem"), ("Compliment", "Compliment") }, kind, v => kind = v, 140), Look.Field("In A Few Words", "", t => title = t, 360, "In A Few Words")),
                    Look.At(text, 0, 12, 0, 6),
                    Look.SwitchRow("Add My Version", Feedback.Details, true, v => details = v)),
                Look.Line(10, send, Look.Push("Read All Feedback", () => Actions.Open(Feedback.Folder)), said.Middle()),
                Look.Quiet("A page on GitHub opens with your words in it. You need a free GitHub account, and nothing is sent before you press Create there. Everyone can read it, so leave out private things.", 12));
        }

        FrameworkElement TestPage() {
            var rows = new List<UIElement>();
            void Try(string title, string line, Func<string> look) {
                var said = Look.Quiet("", 12);
                rows.Add(Look.Row(title, line, Look.Line(10, said, Look.Push("Try", () => { string r; try { r = look(); } catch (Exception e) { r = e.Message; } said.Text = r; }))));
            }
            Try("Trackpad", "Is there one that Gimbal can read?", () => PadPart.HasTouchpad ? "Yes, a precision trackpad" : "No, so the mouse is used");
            Try("The Key", "Hold your key and let go, then press Try.", () => PadPart.Opened > 0 ? "Opened " + PadPart.Opened + " times" : "Not opened yet");
            Try("Volume", "Shows the volume of this PC.", () => Sound.Level == null ? "No sound device" : Math.Round(Sound.Level.Value * 100) + "%");
            Try("Music", "Play a song first.", () => { Music.Look(); return Music.Playing == null ? "Nothing is playing" : Music.Playing.Title; });
            Try("Brightness", "Only screens that are part of a laptop can do this.", () => Light.Level == null ? "Not on this screen" : Math.Round(Light.Level.Value * 100) + "%");
            Try("AI Usage", "Reads how much Claude Code used on this PC.", () => { if (AI.Now == null) { AI.Look(); return "Looking, press again in a moment"; } return AI.Short(AI.Now.Week) + " tokens this week"; });
            foreach (var p in PartInfo.All.Where(p => Store.Now.IsOn(p.Id))) rows.Add(Look.Row(p.Title, "This app is on.", Look.Glyph("\uE73E", 16, Look.Hot)));
            return Page("Test", "See if everything works on this PC.", Look.Section("On This PC", rows.ToArray()));
        }

        FrameworkElement AboutPage() {
            var c = Store.Now;
            var said = Look.Quiet(Updater.State, 12);
            Action news = () => said.Text = Updater.State;
            Updater.News += news;
            said.Unloaded += (s, e) => Updater.News -= news;
            var me = Look.Line(16, new Image { Source = BitmapFrame.Create(About.Icon()), Width = 64, Height = 64 }, Look.Column(3, Look.Text("Gimbal " + About.Version, 20, true), Look.Quiet("Free and open, with the MIT license.", 12.5)));
            return Page("About", "", Look.Plate(me),
                Look.Section("Updates",
                    Look.SwitchRow("Update By Itself", "Gimbal gets a new version from GitHub and checks that it arrived whole.", c.AutoUpdate, v => Do(() => c.AutoUpdate = v)),
                    Look.SwitchRow("Update Notifications", "Tells you when a new version is on its way, and when it is there.", c.UpdateNotes, v => Do(() => c.UpdateNotes = v)),
                    Look.Row("Check Now", "", Look.Line(10, said, Look.Push("Look For Updates", () => Updater.Look(true))))),
                Look.Section("Gimbal",
                    Look.SwitchRow("Start With Windows", "Without opening this window.", c.StartWithWindows, v => { Do(() => c.StartWithWindows = v); Setup.StartWithWindows(v); }),
                    Look.Line(8, About.Page == "" ? null : Look.Push("Page On GitHub", () => Actions.Open(About.Page)), Look.Push("Show The Log", () => { if (File.Exists(Log.Place)) Process.Start("notepad.exe", "\"" + Log.Place + "\""); }), Look.Push("Quit Gimbal", Hub.Quit))));
        }
    }

    /// <summary>Click, then press the keys you want.</summary>
    sealed class KeyBox : Button {
        bool waits;
        string combo;
        readonly Action<string> set;
        public KeyBox(string name, string combo, Action<string> set) {
            this.combo = combo ?? ""; this.set = set;
            Style = (Style)Application.Current.FindResource("Pill");
            MinWidth = 150;
            System.Windows.Automation.AutomationProperties.SetName(this, "Shortcut For " + name);
            ToolTip = "Click, then press the keys. Backspace alone clears it.";
            Click += (s, e) => { waits = true; Say(); };
            LostKeyboardFocus += (s, e) => { waits = false; Say(); };
            Say();
        }
        void Say() => Content = Look.Text(waits ? "Press The Keys" : combo == "" ? "None" : Keys.Pretty(combo), 12.5, true);

        protected override void OnPreviewKeyDown(KeyEventArgs e) {
            if (!waits) { base.OnPreviewKeyDown(e); return; }
            e.Handled = true;
            var key = e.Key == Key.System ? e.SystemKey : e.Key;
            if (key == Key.Escape) { waits = false; Say(); return; }
            if (key == Key.LeftCtrl || key == Key.RightCtrl || key == Key.LeftAlt || key == Key.RightAlt || key == Key.LeftShift || key == Key.RightShift || key == Key.LWin || key == Key.RWin) return;
            var mods = Keyboard.Modifiers;
            if (key == Key.Back && mods == ModifierKeys.None) { combo = ""; waits = false; set(""); Say(); return; }
            var name = Keys.Name(KeyInterop.VirtualKeyFromKey(key));
            if (name == null || (mods & (ModifierKeys.Control | ModifierKeys.Alt | ModifierKeys.Windows)) == 0 && !(key >= Key.F1 && key <= Key.F24)) return;
            combo = ((mods & ModifierKeys.Control) != 0 ? "ctrl+" : "") + ((mods & ModifierKeys.Alt) != 0 ? "alt+" : "") + ((mods & ModifierKeys.Shift) != 0 ? "shift+" : "") + ((mods & ModifierKeys.Windows) != 0 ? "win+" : "") + name;
            waits = false;
            set(combo);
            Say();
        }
    }

    /// <summary>A small picture of a shape.</summary>
    sealed class ShapeView : FrameworkElement {
        readonly PadShape shape;
        public ShapeView(PadShape s) { shape = s; }
        protected override void OnRender(DrawingContext d) {
            if (shape.Samples.Count > 0) Paint(d, Recognizer.Unpack(shape.Samples[0]), new Rect(4, 4, ActualWidth - 8, ActualHeight - 8), 2.4);
        }
        public static void Paint(DrawingContext d, IList<Pt> p, Rect r, double thick) {
            if (p.Count < 2) return;
            double x0 = p.Min(q => q.X), x1 = p.Max(q => q.X), y0 = p.Min(q => q.Y), y1 = p.Max(q => q.Y);
            var k = Math.Min(r.Width / Math.Max(0.001, x1 - x0), r.Height / Math.Max(0.001, y1 - y0));
            Point At(Pt q) => new Point(r.X + r.Width / 2 + (q.X - (x0 + x1) / 2) * k, r.Y + r.Height / 2 - (q.Y - (y0 + y1) / 2) * k);
            var pen = new Pen(Look.B(Look.Hot), thick) { StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round, LineJoin = PenLineJoin.Round };
            var g = new StreamGeometry();
            using (var c = g.Open()) { c.BeginFigure(At(p[0]), false, false); c.PolyLineTo(p.Skip(1).Select(At).ToList(), true, true); }
            d.DrawGeometry(null, pen, g);
            d.DrawEllipse(Look.B(Look.Sand), null, At(p[0]), thick * 1.1, thick * 1.1);
        }
    }

    /// <summary>Draw a new shape with the mouse, up to three times.</summary>
    sealed class DrawBox : Border {
        readonly List<Pt> stroke = new List<Pt>();
        readonly List<double[]> samples = new List<double[]>();
        readonly Canvas paper = new Canvas { Height = 170, Background = Look.B(Colors.Black, 0.25), Cursor = Cursors.Pen, ClipToBounds = true };
        readonly Polyline line = new Polyline { Stroke = Look.B(Look.Hot), StrokeThickness = 4, StrokeLineJoin = PenLineJoin.Round, StrokeStartLineCap = PenLineCap.Round, StrokeEndLineCap = PenLineCap.Round };
        readonly TextBlock said = Look.Quiet("Draw a new shape here with your mouse or trackpad. Three times works best.", 12);

        public DrawBox(PadSettings s, Action redraw) {
            var name = "My Shape";
            paper.Children.Add(line);
            paper.MouseLeftButtonDown += (o, e) => { paper.CaptureMouse(); stroke.Clear(); line.Points.Clear(); Add(e.GetPosition(paper)); };
            paper.MouseMove += (o, e) => { if (paper.IsMouseCaptured) Add(e.GetPosition(paper)); };
            paper.MouseLeftButtonUp += (o, e) => {
                paper.ReleaseMouseCapture();
                if (stroke.Count < 6 || Recognizer.Length(stroke) < 0.15) { said.Text = "That was very small. Draw it bigger."; return; }
                var clash = samples.Count == 0 ? Recognizer.Clash(stroke, s.Drawn) : null;
                samples.Add(Recognizer.Pack(stroke));
                said.Text = clash != null ? "This looks a lot like " + clash.Name + ". Gimbal may mix them up." : samples.Count < 3 ? "Good. Draw it " + (3 - samples.Count) + " more times, or press Save." : "Perfect. Press Save.";
            };
            var save = Look.Push("Save Shape", () => {
                if (samples.Count == 0) { said.Text = "Draw something first."; return; }
                s.Drawn.Add(new PadShape { Name = name.Trim() == "" ? "My Shape" : name.Trim(), Samples = samples.Take(3).ToList() });
                Store.Save();
                redraw();
            }, true);
            Child = Look.Column(9, new Border { CornerRadius = new CornerRadius(14), ClipToBounds = true, Child = paper }, said, Look.Line(8, Look.Field("Name Of The Shape", name, t => name = t, 180), save));
        }
        void Add(Point p) { line.Points.Add(p); stroke.Add(new Pt(p.X / Math.Max(1, paper.ActualWidth), 1 - p.Y / Math.Max(1, paper.ActualHeight))); }
    }
}
