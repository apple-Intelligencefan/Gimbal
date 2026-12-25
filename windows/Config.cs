using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Web.Script.Serialization;

namespace Gimbal {
    /// <summary>One app inside Gimbal. Each has its own switch, and costs nothing while it is off.</summary>
    public sealed class PartInfo {
        public string Id, Title, Glyph, Line;
        public static readonly PartInfo[] All = {
            new PartInfo { Id = "trackpad", Title = "Trackpad", Glyph = "\uE7C9", Line = "Hold one key and the edges and the middle of your trackpad do what you choose. Works with a mouse too." },
            new PartInfo { Id = "dock", Title = "Dock", Glyph = "\uE75B", Line = "A glass Dock with your apps and live widgets beside them." },
            new PartInfo { Id = "notch", Title = "Notch", Glyph = "\uE76F", Line = "A glass pill at the top of the screen. Rest the pointer on it and it opens." },
            new PartInfo { Id = "widgets", Title = "Desktop Widgets", Glyph = "\uE80A", Line = "Live glass cards on your desktop, wherever you put them." },
            new PartInfo { Id = "windows", Title = "Windows", Glyph = "\uE737", Line = "Put windows into place with a shortcut." },
            new PartInfo { Id = "clipboard", Title = "Clipboard", Glyph = "\uE77F", Line = "Everything you copied, searchable and one shortcut away." },
            new PartInfo { Id = "wallpapers", Title = "Wallpapers", Glyph = "\uE91B", Line = "720 wallpapers that Gimbal draws itself, sharp on every display." },
            new PartInfo { Id = "colors", Title = "Color Scan", Glyph = "\uE790", Line = "Hold something up to your webcam on white paper, and its color and code are yours." },
        };
        public static PartInfo Of(string id) => All.First(p => p.Id == id);
    }

    public sealed class PadAction {
        public string Kind = "none", Value = "";
        public PadAction() { }
        public PadAction(string kind, string value = "") { Kind = kind; Value = value; }
        public bool Empty => string.IsNullOrEmpty(Kind) || Kind == "none";
    }

    public sealed class PadButton {
        public PadAction Tap = new PadAction(), Hold = new PadAction();
        public PadButton() { }
        public PadButton(string tap, string hold) { Tap = new PadAction(tap); Hold = new PadAction(hold); }
    }

    public struct Pt {
        public double X, Y;
        public Pt(double x, double y) { X = x; Y = y; }
    }

    public sealed class PadShape {
        public string Name = "";
        /// <summary>Every drawing is a flat list: x, y, x, y. The y axis points up.</summary>
        public List<double[]> Samples = new List<double[]>();
        public PadAction Action = new PadAction();
        public bool On = true;
    }

    public sealed class SliderSlot {
        public string Kind = "off";
        public double Speed = 1;
        public bool Flip;
        public PadAction Up = new PadAction(), Down = new PadAction();
        public SliderSlot() { }
        public SliderSlot(string kind) { Kind = kind; }
    }

    public sealed class PadSettings {
        public string Key = "rightCtrl";
        public double Delay = 0.08, Edge = 0.13, Row = 0.2, HoldTime = 0.45, Strictness = 0.5, Scale = 1;
        /// <summary>A drawing waits until you let go of the key, the closest one wins, and it turns into a clean one.</summary>
        public bool OnRelease = true, Closest = true, Clean = true;
        public bool Freeze = true, Latch = true, Sounds, Trail = true, Shapes = true, Buttons = true, Display = true, WholePad = true;
        /// <summary>auto uses the trackpad if there is one, and the mouse otherwise.</summary>
        public string Input = "auto";
        public string Place = "bottom";
        public SliderSlot Left = new SliderSlot("brightness"), Right = new SliderSlot("volume"), Bottom = new SliderSlot("seek");
        public List<PadButton> Row1 = new List<PadButton> {
            new PadButton("previousTrack", "skipBack10"), new PadButton("playPause", "mute"), new PadButton("nextTrack", "skipAhead10"),
        };
        public List<PadShape> Drawn = Starter.Shapes();
        public List<string> QuietApps = new List<string>();
    }

    public sealed class DockSettings {
        public double Size = 50;
        public bool Grow = true, HideTaskbar, OpenApps = true, Names = true;
        /// <summary>never, smart (when a window is in the way) or always.</summary>
        public string Hiding = "smart";
        public List<string> Apps = new List<string>();
        public List<string> Gadgets = new List<string> { "music", "battery", "clock" };
    }

    public sealed class NotchSettings {
        public bool Hover = true, Volume = true, Caps = true, Power = true, Live = true;
        public double Width = 190;
        public List<string> Tabs = new List<string> { "music", "timer", "battery", "activity", "todo", "note", "claude" };
    }

    public sealed class Placed {
        public string Gadget = "clock", Size = "small";
        public double X = 40, Y = 40;
        public Placed() { }
        public Placed(string g, string size, double x, double y) { Gadget = g; Size = size; X = x; Y = y; }
    }

    public sealed class SnapSettings {
        public double Gap = 8;
        public bool Glide = true;
        public Dictionary<string, string> Keys = Snap.Standard();
    }

    public sealed class ClipSettings {
        public string Key = "ctrl+shift+v";
        public int Keep = 200;
        public bool Pictures = true, OnDisk;
        public List<string> QuietApps = new List<string> { "1Password", "Bitwarden", "KeePass", "KeePassXC", "LastPass", "Dashlane" };
    }

    public sealed class WallSettings {
        public string Style = "dunes", Theme = "ember";
        /// <summary>Every drawing falls out differently with another number.</summary>
        public int Number = 1;
        public bool Daily;
        public string LastDay = "";
    }

    public sealed class ScanSettings {
        public string Key = "ctrl+alt+shift+c", Site = "colorhexa";
        public bool CopyAtOnce = true, FullLight = true;
        /// <summary>The colors you scanned, the newest first. Only on this PC.</summary>
        public List<string> Past = new List<string>();
    }

    public sealed class TodoItem { public string Text = ""; public bool Done; }
    public sealed class DateMark { public string Name = "", Day = ""; }

    /// <summary>The choices that belong to a widget itself, the same wherever it is shown.</summary>
    public sealed class Choices {
        public bool LongTime = true;
        public List<string> Clocks = new List<string> { "Pacific Standard Time", "Central Standard Time", "Tokyo Standard Time" };
        public List<DateMark> Dates = new List<DateMark> { new DateMark { Name = "New Year", Day = "2027-01-01" } };
        public string PingHost = "1.1.1.1", Note = "";
        public int TimerMinutes = 10, FocusMinutes = 25, RestMinutes = 5, SkipSeconds = 10, Counter;
        public List<TodoItem> Todo = new List<TodoItem>();
    }

    public sealed class Config {
        public int Version = 1;
        public bool Welcomed, Dots = true, Motion = true, StartWithWindows = true, AutoUpdate = true;
        public bool UpdateNotes = true;
        /// <summary>What is behind Gimbal's own window, and if it moves.</summary>
        public string Back = "sea";
        public bool BackMoves = true;
        /// <summary>The tutorials you opened.</summary>
        public List<string> SeenGuides = new List<string>();
        /// <summary>The version whose news you saw.</summary>
        public string SeenNews = "";
        public string Theme = "ember", CustomHex = "E5402B";
        /// <summary>dark, light, system (like Windows) or color, with its own color.</summary>
        public string Skin = "dark", SkinHex = "143B4A";
        /// <summary>auto is whatever plays.</summary>
        public string Player = "auto";
        /// <summary>When this changes, everything has to be drawn again.</summary>
        public string LookKey() => Theme + CustomHex + Skin + SkinHex + (Skin == "system" ? Gimbal.Look.SystemLight() : false);
        public double Glass = 0.86;
        /// <summary>Apps that were added, and the ones that are switched on.</summary>
        public List<string> Added = new List<string>(), On = new List<string>();
        public PadSettings Pad = new PadSettings();
        public DockSettings Dock = new DockSettings();
        public NotchSettings Notch = new NotchSettings();
        public List<Placed> Widgets = new List<Placed> {
            new Placed("digital", "medium", 40, 40), new Placed("music", "medium", 40, 216), new Placed("activity", "small", 396, 40), new Placed("moon", "small", 396, 216),
        };
        public SnapSettings Snap = new SnapSettings();
        public ClipSettings Clips = new ClipSettings();
        public WallSettings Wall = new WallSettings();
        public ScanSettings Scan = new ScanSettings();
        public Choices Choices = new Choices();

        public bool IsOn(string part) => On.Contains(part);
    }

    public static class Store {
        public static readonly string Folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Gimbal");
        static string File_ => Path.Combine(Folder, "config.json");
        public static Config Now = new Config();
        /// <summary>Set while checks and pictures run, so nothing of the person's own is changed.</summary>
        public static bool ReadOnly;
        public static event Action Changed;
        static System.Windows.Threading.DispatcherTimer later;

        public static JavaScriptSerializer Json => new JavaScriptSerializer { MaxJsonLength = 64 * 1024 * 1024 };

        public static Config Read(string text) {
            var c = Json.Deserialize<Config>(text) ?? new Config();
            // A hand made or half written file never leaves something empty.
            var fresh = new Config();
            foreach (var f in typeof(Config).GetFields()) if (f.GetValue(c) == null) f.SetValue(c, f.GetValue(fresh));
            foreach (var f in typeof(PadSettings).GetFields()) if (f.GetValue(c.Pad) == null) f.SetValue(c.Pad, f.GetValue(fresh.Pad));
            foreach (var f in typeof(Choices).GetFields()) if (f.GetValue(c.Choices) == null) f.SetValue(c.Choices, f.GetValue(fresh.Choices));
            foreach (var f in typeof(ScanSettings).GetFields()) if (f.GetValue(c.Scan) == null) f.SetValue(c.Scan, f.GetValue(fresh.Scan));
            c.Scan.Past = c.Scan.Past.Where(p => Tint.Read(p) != null).Take(60).ToList();
            c.Pad.Row = Between(c.Pad.Row, 0.1, 0.35);
            c.Pad.Edge = Between(c.Pad.Edge, 0.06, 0.3);
            c.Dock.Size = Between(c.Dock.Size, 28, 96);
            c.Notch.Width = Between(c.Notch.Width, 120, 420);
            c.Glass = Between(c.Glass, 0.4, 1);
            c.Added = c.Added.Where(p => PartInfo.All.Any(i => i.Id == p)).Distinct().ToList();
            c.On = c.On.Where(c.Added.Contains).Distinct().ToList();
            c.Widgets = c.Widgets.Where(w => w != null && Gadget.Find(w.Gadget) != null).Take(40).ToList();
            return c;
        }

        static double Between(double v, double low, double high) => double.IsNaN(v) ? low : Math.Min(high, Math.Max(low, v));

        public static void Load() {
            try {
                if (File.Exists(File_)) Now = Read(File.ReadAllText(File_));
            } catch (Exception e) {
                // A broken file is kept beside the new one.
                Log.Say("The settings could not be read: " + e.Message);
                try { File.Copy(File_, File_ + ".broken", true); } catch { }
                Now = new Config();
            }
        }

        public static void Write() {
            if (ReadOnly) return;
            try {
                Directory.CreateDirectory(Folder);
                var temp = File_ + ".new";
                File.WriteAllText(temp, Json.Serialize(Now));
                if (File.Exists(File_)) File.Replace(temp, File_, null); else File.Move(temp, File_);
            } catch (Exception e) { Log.Say("The settings could not be saved: " + e.Message); }
        }

        /// <summary>Saves a moment later, so dragging a slider writes once.</summary>
        public static void Save(bool tell = true) {
            if (tell) Changed?.Invoke();
            if (later == null) {
                later = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromSeconds(0.6) };
                later.Tick += (s, e) => { later.Stop(); Write(); };
            }
            later.Stop();
            later.Start();
        }
    }

    public static class Log {
        public static readonly string Place = Path.Combine(Store.Folder, "gimbal.log");
        static readonly object gate = new object();
        public static void Say(string line) {
            lock (gate) {
                try {
                    Directory.CreateDirectory(Store.Folder);
                    if (File.Exists(Place) && new FileInfo(Place).Length > 300_000) File.Delete(Place);
                    File.AppendAllText(Place, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss ") + line + Environment.NewLine);
                } catch { }
            }
        }
    }

    public static class About {
        static readonly Assembly me = typeof(About).Assembly;
        public static readonly string Version = me.GetName().Version.ToString(3);
        public static readonly string Repo = me.GetCustomAttributes<AssemblyMetadataAttribute>().FirstOrDefault(a => a.Key == "Repo")?.Value ?? "";
        public static string Page => Repo == "" ? "" : "https://github.com/" + Repo;
        public static Stream Icon() => me.GetManifestResourceStream("icon.png");
    }
}
