using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Management;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using Windows.Foundation;
using Windows.Media.Control;
using Windows.Storage.Streams;

namespace Gimbal {
    static class Ui {
        public static Dispatcher Line;
        /// <summary>Runs on the window thread, a moment later.</summary>
        public static void Do(Action a) => Line?.BeginInvoke(a);

        public static DispatcherTimer Every(double seconds, Action a) {
            var t = new DispatcherTimer(DispatcherPriority.Background) { Interval = TimeSpan.FromSeconds(seconds) };
            t.Tick += (s, e) => a();
            t.Start();
            return t;
        }

        public static DispatcherTimer After(double seconds, Action a) {
            var t = new DispatcherTimer { Interval = TimeSpan.FromSeconds(seconds) };
            t.Tick += (s, e) => { t.Stop(); a(); };
            t.Start();
            return t;
        }
    }

    /// <summary>The volume of the speakers that are in use now.</summary>
    static class Sound {
        [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class DeviceList { }
        [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IDeviceList {
            [PreserveSig] int EnumAudioEndpoints(int flow, int mask, out IntPtr devices);
            [PreserveSig] int GetDefaultAudioEndpoint(int flow, int role, out IDevice device);
        }
        [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IDevice { [PreserveSig] int Activate(ref Guid id, int context, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); }
        [ComImport, Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IVolume {
            [PreserveSig] int RegisterControlChangeNotify(IntPtr n);
            [PreserveSig] int UnregisterControlChangeNotify(IntPtr n);
            [PreserveSig] int GetChannelCount(out uint n);
            [PreserveSig] int SetMasterVolumeLevel(float db, ref Guid who);
            [PreserveSig] int SetMasterVolumeLevelScalar(float level, ref Guid who);
            [PreserveSig] int GetMasterVolumeLevel(out float db);
            [PreserveSig] int GetMasterVolumeLevelScalar(out float level);
            [PreserveSig] int SetChannelVolumeLevel(uint c, float db, ref Guid who);
            [PreserveSig] int SetChannelVolumeLevelScalar(uint c, float level, ref Guid who);
            [PreserveSig] int GetChannelVolumeLevel(uint c, out float db);
            [PreserveSig] int GetChannelVolumeLevelScalar(uint c, out float level);
            [PreserveSig] int SetMute([MarshalAs(UnmanagedType.Bool)] bool mute, ref Guid who);
            [PreserveSig] int GetMute([MarshalAs(UnmanagedType.Bool)] out bool mute);
        }

        static Guid me = Guid.NewGuid();

        // A PC without speakers is asked again only now and then.
        static bool silent;
        static int silentAt;

        static T Use<T>(Func<IVolume, T> f, T otherwise) {
            if (silent && unchecked(Environment.TickCount - silentAt) < 5000) return otherwise;
            object list = null, volume = null;
            IDevice device = null;
            try {
                list = new DeviceList();
                if (((IDeviceList)list).GetDefaultAudioEndpoint(0, 1, out device) != 0 || device == null) { silent = true; silentAt = Environment.TickCount; return otherwise; }
                silent = false;
                var id = typeof(IVolume).GUID;
                if (device.Activate(ref id, 23, IntPtr.Zero, out volume) != 0) return otherwise;
                return f((IVolume)volume);
            } catch { return otherwise; } finally {
                foreach (var o in new[] { volume, device, list }) if (o != null) Marshal.ReleaseComObject(o);
            }
        }

        /// <summary>How loud, and if it is muted, in one question.</summary>
        public static (double level, bool muted)? Both => Use<(double, bool)?>(v => v.GetMasterVolumeLevelScalar(out var l) == 0 && v.GetMute(out var m) == 0 ? (l, m) : ((double, bool)?)null, null);

        public static double? Level {
            get => Use<double?>(v => v.GetMasterVolumeLevelScalar(out var l) == 0 ? l : (double?)null, null);
            set { if (value != null) Use(v => { if (value > 0) v.SetMute(false, ref me); return v.SetMasterVolumeLevelScalar((float)Math.Min(1, Math.Max(0, value.Value)), ref me); }, 0); }
        }

        public static bool Muted {
            get => Use(v => v.GetMute(out var m) == 0 && m, false);
            set => Use(v => v.SetMute(value, ref me), 0);
        }
    }

    /// <summary>The brightness of a laptop screen. Most monitors on a cable do not listen to this.</summary>
    static class Light {
        static double? known;
        static DateTime asked = DateTime.MinValue;
        static int wish = -1;
        static bool busy;

        public static double? Level {
            get {
                if ((DateTime.Now - asked).TotalSeconds < 3) return known;
                asked = DateTime.Now;
                try {
                    using (var s = new ManagementObjectSearcher("root\\WMI", "SELECT CurrentBrightness FROM WmiMonitorBrightness WHERE Active=TRUE"))
                    using (var all = s.Get())
                        foreach (ManagementObject o in all) return known = Convert.ToDouble(o["CurrentBrightness"]) / 100;
                } catch { }
                return known = null;
            }
        }

        /// <summary>Windows needs a moment for each change, so only the newest wish is sent.</summary>
        public static void Set(double level) {
            known = Math.Min(1, Math.Max(0, level));
            asked = DateTime.Now;
            wish = (int)Math.Round(known.Value * 100);
            if (busy) return;
            busy = true;
            Task.Run(() => {
                var done = -1;
                try {
                    while (done != wish) {
                        done = wish;
                        using (var s = new ManagementObjectSearcher("root\\WMI", "SELECT * FROM WmiMonitorBrightnessMethods WHERE Active=TRUE"))
                        using (var all = s.Get())
                            foreach (ManagementObject o in all) o.InvokeMethod("WmiSetBrightness", new object[] { 1u, (byte)done });
                    }
                } catch (Exception e) { Log.Say("Brightness: " + e.Message); }
                busy = false;
            });
        }

        public static void Step(double by) { var now = Level; if (now != null) Set(now.Value + by); }
    }

    /// <summary>What plays now, in any app that tells Windows about it: Spotify, browsers, players.</summary>
    static class Music {
        public sealed class Track {
            public string Title = "", Artist = "", App = "";
            public bool Playing, MaySeek;
            public double Length, At;
            public DateTime Read = DateTime.UtcNow;
            public BitmapSource Cover;
            public double Now => Math.Min(Length > 0 ? Length : double.MaxValue, At + (Playing ? (DateTime.UtcNow - Read).TotalSeconds : 0));
            public double Part => Length > 0 ? Math.Min(1, Now / Length) : 0;
        }

        public static Track Playing { get; private set; }
        public static event Action Changed;
        static GlobalSystemMediaTransportControlsSessionManager manager;
        static readonly object gate = new object();
        static string coverOf = "";
        static BitmapSource cover;

        static T Wait<T>(IAsyncOperation<T> op, int ms = 3000) {
            var until = Environment.TickCount + ms;
            while (op.Status == AsyncStatus.Started) {
                if (Environment.TickCount - until > 0) { op.Cancel(); throw new TimeoutException(); }
                Thread.Sleep(4);
            }
            return op.GetResults();
        }

        static GlobalSystemMediaTransportControlsSession Session() {
            if (manager == null) manager = Wait(GlobalSystemMediaTransportControlsSessionManager.RequestAsync());
            // With an app of your choice, another one that plays is left alone.
            var want = Store.Now.Player;
            if (want == "auto") return manager.GetCurrentSession();
            return manager.GetSessions().FirstOrDefault(s => Mine(want, s.SourceAppUserModelId));
        }

        public static readonly (string id, string title, string start)[] Players = {
            ("auto", "Whatever Plays", ""), ("spotify", "Spotify", "spotify:"), ("applemusic", "Apple Music", "musics:"), ("vlc", "VLC", "vlc"), ("chrome", "Chrome", "chrome"), ("msedge", "Edge", "msedge"),
        };

        public static bool Mine(string want, string id) => (id ?? "").Replace(" ", "").IndexOf(want, StringComparison.OrdinalIgnoreCase) >= 0;

        /// <summary>play, next or previous, for the app you chose. It opens when it is not there yet.</summary>
        public static void Do(string what) {
            var want = Store.Now.Player;
            if (want == "auto") { Keys.Press(what); return; }
            Task.Run(() => {
                try {
                    var s = Session();
                    if (s == null) { if (what == "play") Ui.Do(() => Actions.Open(Players.FirstOrDefault(p => p.id == want).start)); return; }
                    Wait(what == "play" ? s.TryTogglePlayPauseAsync() : what == "next" ? s.TrySkipNextAsync() : s.TrySkipPreviousAsync());
                } catch (Exception e) { Log.Say("Music: " + e.Message); }
                Look();
            });
        }

        /// <summary>Asks Windows what plays. Runs beside the window thread and tells it only when something changed.</summary>
        public static void Look() => Task.Run(() => {
            if (!Monitor.TryEnter(gate)) return;
            try {
                var s = Session();
                Track t = null;
                if (s != null) {
                    var about = Wait(s.TryGetMediaPropertiesAsync());
                    var info = s.GetPlaybackInfo();
                    var line = s.GetTimelineProperties();
                    t = new Track {
                        Title = about.Title ?? "", Artist = about.Artist ?? "", App = s.SourceAppUserModelId ?? "",
                        Playing = info.PlaybackStatus == GlobalSystemMediaTransportControlsSessionPlaybackStatus.Playing,
                        MaySeek = info.Controls.IsPlaybackPositionEnabled,
                        Length = (line.EndTime - line.StartTime).TotalSeconds, At = (line.Position - line.StartTime).TotalSeconds,
                    };
                    // The place was right when the app last said so, which may be a while ago.
                    var age = (DateTimeOffset.UtcNow - line.LastUpdatedTime).TotalSeconds;
                    if (t.Playing && age > 0 && age < 36000) t.At += age;
                    var key = t.Title + "|" + t.Artist;
                    if (key != coverOf) { coverOf = key; cover = Picture(about.Thumbnail); }
                    t.Cover = cover;
                }
                Ui.Do(() => { Playing = t; Changed?.Invoke(); });
            } catch (Exception e) {
                if (!(e is TimeoutException)) Log.Say("Music: " + e.Message);
                manager = null;
            } finally { Monitor.Exit(gate); }
        });

        static BitmapSource Picture(IRandomAccessStreamReference from) {
            if (from == null) return null;
            try {
                using (var stream = Wait(from.OpenReadAsync()))
                using (var reader = new DataReader(stream.GetInputStreamAt(0))) {
                    var size = (uint)Math.Min(stream.Size, 8_000_000);
                    var load = reader.LoadAsync(size);
                    var until = Environment.TickCount + 3000;
                    while (load.Status == AsyncStatus.Started && Environment.TickCount - until < 0) Thread.Sleep(4);
                    var bytes = new byte[load.GetResults()];
                    reader.ReadBytes(bytes);
                    var b = new BitmapImage();
                    b.BeginInit();
                    b.CacheOption = BitmapCacheOption.OnLoad;
                    b.DecodePixelWidth = 160;
                    b.StreamSource = new MemoryStream(bytes);
                    b.EndInit();
                    b.Freeze();
                    return b;
                }
            } catch { return null; }
        }

        static double owed;
        static bool jumping;

        /// <summary>Jumps in the song or video. Quick jumps are added up, and an app that does not listen gets its arrow keys.</summary>
        public static void Skip(double seconds) {
            lock (typeof(Music)) { owed += seconds; if (jumping) return; jumping = true; }
            Task.Run(() => {
                while (true) {
                    double by;
                    lock (typeof(Music)) { by = owed; owed = 0; if (by == 0) { jumping = false; break; } }
                    var done = false;
                    try {
                        var s = Session();
                        // The arrow keys would go to whatever is in front, and not to the app you chose.
                        if (s == null && Store.Now.Player != "auto") done = true;
                        if (s != null && s.GetPlaybackInfo().Controls.IsPlaybackPositionEnabled) {
                            var line = s.GetTimelineProperties();
                            var playing = s.GetPlaybackInfo().PlaybackStatus == GlobalSystemMediaTransportControlsSessionPlaybackStatus.Playing;
                            var at = line.Position + (playing ? DateTimeOffset.UtcNow - line.LastUpdatedTime : TimeSpan.Zero) + TimeSpan.FromSeconds(by);
                            done = Wait(s.TryChangePlaybackPositionAsync(Between(at, line.StartTime, line.EndTime).Ticks));
                        }
                    } catch (Exception e) { Log.Say("Skip: " + e.Message); }
                    if (!done) for (var i = 0; i < Presses(by); i++) Keys.Press(by < 0 ? "left" : "right");
                    Thread.Sleep(60);
                }
                Look();
            });
        }

        /// <summary>Players jump 5 seconds for one press of an arrow key.</summary>
        public static int Presses(double seconds) => Math.Max(1, (int)Math.Round(Math.Abs(seconds) / 5));

        public static TimeSpan Between(TimeSpan at, TimeSpan low, TimeSpan high) => at < low ? low : high > low && at > high ? high : at;

        public static void GoTo(double part) => Task.Run(() => {
            try {
                var s = Session();
                if (s == null) return;
                var line = s.GetTimelineProperties();
                Wait(s.TryChangePlaybackPositionAsync(line.StartTime.Ticks + (long)((line.EndTime - line.StartTime).Ticks * Math.Min(1, Math.Max(0, part)))));
            } catch (Exception e) { Log.Say("Go to: " + e.Message); }
            Look();
        });

        public static void Press(string key) { Do(key); Ui.After(0.35, Look); }

        public static void Pretend(Track t) { Playing = t; Changed?.Invoke(); }
    }

    /// <summary>Processor, memory, network, battery and disk. Looked at only while something shows them.</summary>
    static class Pulse {
        public static double Cpu, Memory, Down, Up, BatteryLevel = -1, DiskFree, DiskAll;
        public static bool Charging;
        public static int BatteryMinutes = -1;
        public static readonly List<double> CpuPast = new List<double>(), DownPast = new List<double>();
        public static event Action Beat;
        static int watchers;
        static DispatcherTimer timer;
        static long idle, kernel, user, got, sent;
        static DateTime netAt, netsAt;
        static System.Net.NetworkInformation.NetworkInterface[] nets;

        public static void Watch(bool on) {
            watchers = Math.Max(0, watchers + (on ? 1 : -1));
            if (watchers > 0 && timer == null) { Look(); timer = Ui.Every(2, Look); }
            if (watchers == 0 && timer != null) { timer.Stop(); timer = null; }
        }

        public static void Look() {
            if (Native.GetSystemTimes(out var i, out var k, out var u)) {
                long all = k - kernel + (u - user);
                if (kernel != 0 && all > 0) Cpu = Math.Min(1, Math.Max(0, 1 - (double)(i - idle) / all));
                idle = i; kernel = k; user = u;
            }
            var m = new Native.MEMORYSTATUSEX { dwLength = (uint)Marshal.SizeOf(typeof(Native.MEMORYSTATUSEX)) };
            if (Native.GlobalMemoryStatusEx(ref m)) Memory = m.dwMemoryLoad / 100.0;
            try {
                long d = 0, s = 0;
                // Which networks there are changes rarely, and asking for the list is the slow part.
                if (nets == null || (DateTime.UtcNow - netsAt).TotalSeconds > 20 || netsAt > DateTime.UtcNow) { nets = System.Net.NetworkInformation.NetworkInterface.GetAllNetworkInterfaces(); netsAt = DateTime.UtcNow; }
                foreach (var n in nets) {
                    if (n.OperationalStatus != System.Net.NetworkInformation.OperationalStatus.Up || n.NetworkInterfaceType == System.Net.NetworkInformation.NetworkInterfaceType.Loopback) continue;
                    var st = n.GetIPStatistics();
                    d += st.BytesReceived; s += st.BytesSent;
                }
                var seconds = (DateTime.UtcNow - netAt).TotalSeconds;
                if (got > 0 && seconds > 0.2 && seconds < 30) { Down = Math.Max(0, (d - got) / seconds); Up = Math.Max(0, (s - sent) / seconds); }
                got = d; sent = s; netAt = DateTime.UtcNow;
            } catch { nets = null; }
            var p = System.Windows.Forms.SystemInformation.PowerStatus;
            BatteryLevel = p.BatteryChargeStatus.HasFlag(System.Windows.Forms.BatteryChargeStatus.NoSystemBattery) || p.BatteryLifePercent > 1 ? -1 : p.BatteryLifePercent;
            Charging = p.PowerLineStatus == System.Windows.Forms.PowerLineStatus.Online;
            BatteryMinutes = p.BatteryLifeRemaining > 0 ? p.BatteryLifeRemaining / 60 : -1;
            try {
                var disk = new DriveInfo(Path.GetPathRoot(Environment.SystemDirectory));
                DiskFree = disk.AvailableFreeSpace; DiskAll = disk.TotalSize;
            } catch { }
            Keep(CpuPast, Cpu);
            Keep(DownPast, Down);
            Beat?.Invoke();
        }

        static void Keep(List<double> list, double v) { list.Add(v); if (list.Count > 80) list.RemoveAt(0); }

        public static string Bytes(double n) => n >= 1e12 ? (n / 1e12).ToString("0.0") + " TB" : n >= 1e9 ? (n / 1e9).ToString("0") + " GB" : n >= 1e6 ? (n / 1e6).ToString("0.0") + " MB" : (n / 1e3).ToString("0") + " KB";
    }
}
