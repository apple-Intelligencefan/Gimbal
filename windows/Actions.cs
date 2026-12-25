using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;

namespace Gimbal {
    /// <summary>Everything a button, a shape or a slider can do.</summary>
    static class Actions {
        public sealed class Info {
            public string Id, Title, Glyph, Group, Combo;
            public double Seconds;
            public bool NeedsValue => Group == "Your Own";
        }

        static Info I(string id, string title, string glyph, string group, string combo = null, double seconds = 0) => new Info { Id = id, Title = title, Glyph = glyph, Group = group, Combo = combo, Seconds = seconds };

        public static readonly Info[] All = {
            I("none", "Nothing", "\uE894", "Basic"),
            I("playPause", "Play Or Pause", "\uE768", "Music And Sound", "play"),
            I("nextTrack", "Next Track", "\uE893", "Music And Sound", "next"),
            I("previousTrack", "Previous Track", "\uE892", "Music And Sound", "previous"),
            I("skipBack5", "Back 5 Seconds", "\uE7A7", "Music And Sound", null, -5),
            I("skipBack10", "Back 10 Seconds", "\uE7A7", "Music And Sound", null, -10),
            I("skipAhead5", "Forward 5 Seconds", "\uE7A6", "Music And Sound", null, 5),
            I("skipAhead10", "Forward 10 Seconds", "\uE7A6", "Music And Sound", null, 10),
            I("mute", "Mute", "\uE74F", "Music And Sound", "mute"),
            I("volumeUp", "Volume Up", "\uE995", "Music And Sound", "louder"),
            I("volumeDown", "Volume Down", "\uE993", "Music And Sound", "quieter"),
            I("brighter", "Brighter", "\uE706", "Screen"),
            I("dimmer", "Dimmer", "\uEC8A", "Screen"),
            I("sleepDisplay", "Sleep Display", "\uE708", "Screen"),
            I("lockScreen", "Lock Screen", "\uE72E", "Screen"),
            I("shotScreen", "Screenshot", "\uE722", "Screen", "win+print"),
            I("shotArea", "Screenshot Area", "\uE7A8", "Screen", "win+shift+s"),
            I("taskView", "Task View", "\uE7C4", "Your PC", "win+tab"),
            I("showDesktop", "Show Desktop", "\uE8FC", "Your PC", "win+d"),
            I("search", "Search", "\uE721", "Your PC", "win+s"),
            I("quickSettings", "Quick Settings", "\uE713", "Your PC", "win+a"),
            I("emoji", "Emoji Picker", "\uE76E", "Your PC", "win+."),
            I("clipboard", "Clipboard", "\uE77F", "Your PC"),
            I("colorScan", "Scan A Color", "\uE790", "Your PC"),
            I("launcher", "Open Gimbal", "\uE80F", "Your PC"),
            I("copy", "Copy", "\uE8C8", "Editing", "ctrl+c"),
            I("paste", "Paste", "\uE77F", "Editing", "ctrl+v"),
            I("cut", "Cut", "\uE8C6", "Editing", "ctrl+x"),
            I("undo", "Undo", "\uE7A7", "Editing", "ctrl+z"),
            I("redo", "Redo", "\uE7A6", "Editing", "ctrl+y"),
            I("selectAll", "Select All", "\uE8B3", "Editing", "ctrl+a"),
            I("find", "Find", "\uE721", "Editing", "ctrl+f"),
            I("save", "Save", "\uE74E", "Editing", "ctrl+s"),
            I("newTab", "New Tab", "\uE710", "Tabs And Windows", "ctrl+t"),
            I("closeTab", "Close Tab", "\uE711", "Tabs And Windows", "ctrl+w"),
            I("reopenTab", "Reopen Tab", "\uE7A7", "Tabs And Windows", "ctrl+shift+t"),
            I("nextTab", "Next Tab", "\uE76C", "Tabs And Windows", "ctrl+tab"),
            I("previousTab", "Previous Tab", "\uE76B", "Tabs And Windows", "ctrl+shift+tab"),
            I("back", "Back", "\uE72B", "Tabs And Windows", "alt+left"),
            I("forward", "Forward", "\uE72A", "Tabs And Windows", "alt+right"),
            I("reload", "Reload", "\uE72C", "Tabs And Windows", "ctrl+r"),
            I("minimize", "Minimize", "\uE921", "Tabs And Windows"),
            I("fullScreen", "Full Screen", "\uE740", "Tabs And Windows", "f11"),
            I("lastApp", "Last App", "\uE8AB", "Tabs And Windows", "alt+tab"),
            I("snapLeft", "Left Half", "\uE90C", "Arrange Windows"),
            I("snapRight", "Right Half", "\uE90D", "Arrange Windows"),
            I("snapFill", "Fill Screen", "\uE922", "Arrange Windows"),
            I("snapCenter", "Center", "\uE73F", "Arrange Windows"),
            I("keystroke", "Keyboard Shortcut", "\uE765", "Your Own"),
            I("open", "Open App, File Or Link", "\uE8A7", "Your Own"),
            I("typeText", "Type Text", "\uE8D2", "Your Own"),
        };

        public static Info Of(string id) => All.FirstOrDefault(a => a.Id == id) ?? All[0];

        public static string Title(PadAction a) {
            var i = Of(a?.Kind);
            if (!i.NeedsValue || string.IsNullOrEmpty(a.Value)) return i.Title;
            if (i.Id == "keystroke") return Keys.Pretty(a.Value);
            if (i.Id == "typeText") return a.Value.Length > 18 ? a.Value.Substring(0, 18) : a.Value;
            try { return a.Value.Contains("://") ? new Uri(a.Value).Host : Path.GetFileNameWithoutExtension(a.Value); } catch { return a.Value; }
        }

        /// <summary>A test counts instead of doing.</summary>
        public static Action<PadAction> Instead;

        public static void Run(PadAction a) {
            if (a == null || a.Empty) return;
            if (Instead != null) { Instead(a); return; }
            var i = Of(a.Kind);
            try {
                if (i.Seconds != 0) { Music.Skip(i.Seconds); return; }
                if (i.Id == "playPause" || i.Id == "nextTrack" || i.Id == "previousTrack") { Music.Do(i.Combo); return; }
                if (i.Combo != null) { Keys.Press(i.Combo); return; }
                switch (i.Id) {
                    case "brighter": Light.Step(0.1); break;
                    case "dimmer": Light.Step(-0.1); break;
                    case "sleepDisplay": Native.PostMessage(new IntPtr(0xFFFF), 0x0112, new IntPtr(0xF170), new IntPtr(2)); break;
                    case "lockScreen": Native.LockWorkStation(); break;
                    case "clipboard": ClipPart.Show(); break;
                    case "colorScan": ScanPart.Show(); break;
                    case "launcher": Hub.ShowLauncher(); break;
                    case "minimize": Native.ShowWindowAsync(Native.GetForegroundWindow(), 6); break;
                    case "snapLeft": Snap.Move("left"); break;
                    case "snapRight": Snap.Move("right"); break;
                    case "snapFill": Snap.Move("fill"); break;
                    case "snapCenter": Snap.Move("center"); break;
                    case "keystroke": Keys.Press(a.Value); break;
                    case "typeText": Keys.Type(a.Value); break;
                    case "open": Open(a.Value); break;
                }
            } catch (Exception e) { Log.Say(i.Title + ": " + e.Message); }
        }

        public static void Open(string what) {
            if (string.IsNullOrWhiteSpace(what)) return;
            try { Process.Start(new ProcessStartInfo(what) { UseShellExecute = true })?.Dispose(); } catch (Exception e) { Log.Say("Open: " + e.Message); }
        }
    }

    /// <summary>What a slider can move.</summary>
    static class Sliders {
        public static readonly (string id, string title, string glyph, double step)[] All = {
            ("off", "Off", "\uE894", 0), ("volume", "Volume", "\uE767", 0), ("brightness", "Brightness", "\uE706", 0), ("scroll", "Scroll", "\uE8CB", 0),
            ("zoom", "Zoom", "\uE8A3", 0.06), ("apps", "Switch Apps", "\uE8AB", 0.08), ("tabs", "Switch Tabs", "\uE7C4", 0.08), ("desktops", "Switch Desktops", "\uE7F4", 0.17),
            ("undo", "Undo And Redo", "\uE7A7", 0.07), ("seek", "Skip In Music Or Video", "\uE7A6", 0.05), ("custom", "Two Actions Of Your Own", "\uE713", 0.07),
        };
        public static (string id, string title, string glyph, double step) Of(string id) => All.FirstOrDefault(s => s.id == id) is var f && f.id != null ? f : All[0];
    }

    /// <summary>Turns the travel of one finger into a level or into steps.</summary>
    sealed class SliderDriver {
        public readonly SliderSlot Slot;
        public double? Level { get; private set; }
        public int Steps { get; private set; }
        public bool Moved { get; private set; }
        /// <summary>A test counts instead of doing.</summary>
        public static bool Dry;
        double travel, total, wheel;
        int notch;
        bool switching;

        public SliderDriver(SliderSlot slot, double? pretend = null) {
            Slot = slot;
            Level = pretend ?? (Dry ? (slot.Kind == "volume" || slot.Kind == "brightness" ? 0.5 : (double?)null) : slot.Kind == "volume" ? Sound.Level : slot.Kind == "brightness" ? Light.Level : null);
            notch = (int)Math.Round((Level ?? 0) * 16);
        }

        /// <summary>delta is a part of the pad, up and right are positive. True when it moved a notch.</summary>
        public bool Move(double delta) {
            var d = (Slot.Flip ? -delta : delta) * Slot.Speed;
            total += Math.Abs(d);
            // A resting finger trembles a little. That is not sliding.
            if (!Moved) { if (total <= 0.012) return false; Moved = true; }
            if (Level != null) {
                var next = Math.Min(1, Math.Max(0, Level.Value + d * 1.15));
                if (next == Level.Value) return false;
                Level = next;
                if (!Dry) { if (Slot.Kind == "volume") Sound.Level = next; else Light.Set(next); }
                var at = (int)Math.Round(next * 16);
                var tick = at != notch;
                notch = at;
                return tick;
            }
            if (Slot.Kind == "scroll") {
                wheel += d * 2400;
                var whole = (int)wheel;
                if (whole != 0) { wheel -= whole; if (!Dry) Keys.Scroll(whole); }
                return false;
            }
            var size = Sliders.Of(Slot.Kind).step;
            if (size <= 0) size = 0.05;
            travel += d;
            var ticked = false;
            while (Math.Abs(travel) >= size) {
                var up = travel > 0;
                travel -= up ? size : -size;
                Step(up);
                ticked = true;
            }
            return ticked;
        }

        void Step(bool up) {
            Steps += up ? 1 : -1;
            if (Dry) return;
            switch (Slot.Kind) {
                case "volume": Keys.Press(up ? "louder" : "quieter"); break;
                case "brightness": Light.Step(up ? 0.06 : -0.06); break;
                case "zoom": Keys.Press(up ? "ctrl+=" : "ctrl+-"); break;
                case "tabs": Keys.Press(up ? "ctrl+tab" : "ctrl+shift+tab"); break;
                case "desktops": Keys.Press(up ? "ctrl+win+right" : "ctrl+win+left"); break;
                case "undo": Keys.Press(up ? "ctrl+y" : "ctrl+z"); break;
                case "seek": Music.Skip(up ? 5 : -5); break;
                case "custom": Actions.Run(up ? Slot.Up : Slot.Down); break;
                case "apps":
                    // Alt stays down between the steps, so the row of apps stays open.
                    if (!switching) { switching = true; Keys.Down(0xA4); }
                    if (!up) Keys.Down(0xA0);
                    Keys.Down(0x09);
                    Keys.Up(0x09);
                    if (!up) Keys.Up(0xA0);
                    break;
            }
        }

        public void End() { if (switching) { switching = false; Keys.Up(0xA4); } }
    }
}
