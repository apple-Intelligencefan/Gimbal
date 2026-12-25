using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Threading;
using Forms = System.Windows.Forms;

namespace Gimbal {
    /// <summary>One app inside Gimbal, while it is switched on.</summary>
    interface IPart {
        void Start();
        /// <summary>The settings changed.</summary>
        void Apply();
        void Stop();
    }

    /// <summary>Keeps the apps that are on running, and nothing else.</summary>
    static class Hub {
        static readonly Dictionary<string, IPart> running = new Dictionary<string, IPart>();
        static Forms.NotifyIcon tray;
        static Launcher window;
        static HwndSource keys;
        static readonly Dictionary<int, Action> hot = new Dictionary<int, Action>();
        static int nextKey = 1;
        static DispatcherTimer updates;

        static IPart Make(string id) {
            switch (id) {
                case "trackpad": return new PadPart();
                case "dock": return new DockPart();
                case "notch": return new NotchPart();
                case "widgets": return new WidgetPart();
                case "windows": return new Snap();
                case "clipboard": return new ClipPart();
                case "colors": return new ScanPart();
                default: return new WallPart();
            }
        }

        public static T Get<T>() where T : class, IPart => running.Values.OfType<T>().FirstOrDefault();

        /// <summary>Starts and stops apps until it matches the switches.</summary>
        public static void Sync() {
            foreach (var p in PartInfo.All) {
                var want = Store.Now.IsOn(p.Id);
                try {
                    if (want && running.TryGetValue(p.Id, out var now)) now.Apply();
                    else if (want) { var part = Make(p.Id); running[p.Id] = part; part.Start(); }
                    else if (running.TryGetValue(p.Id, out var old)) { running.Remove(p.Id); old.Stop(); }
                } catch (Exception e) { Log.Say(p.Title + ": " + e); }
            }
        }

        public static void Switch(string id, bool on) {
            var c = Store.Now;
            if (on && !c.Added.Contains(id)) c.Added.Add(id);
            c.On.Remove(id);
            if (on) c.On.Add(id);
            Store.Save();
        }

        public static void Remove(string id) {
            Store.Now.On.Remove(id);
            Store.Now.Added.Remove(id);
            Store.Save();
        }

        public static void Start(bool show) {
            Look.Use(Store.Now);
            Store.Changed += () => { Look.Use(Store.Now); Sync(); };
            keys = new HwndSource(new HwndSourceParameters("Gimbal shortcuts") { ParentWindow = new IntPtr(-3), WindowStyle = 0 });
            keys.AddHook((IntPtr h, int m, IntPtr w, IntPtr l, ref bool done) => {
                if (m == 0x0312 && hot.TryGetValue(w.ToInt32(), out var a)) { done = true; a(); }
                return IntPtr.Zero;
            });
            Sync();
            tray = new Forms.NotifyIcon { Text = "Gimbal", Visible = true, Icon = System.Drawing.Icon.ExtractAssociatedIcon(Process.GetCurrentProcess().MainModule.FileName) };
            tray.MouseClick += (s, e) => { if (e.Button == Forms.MouseButtons.Left) ShowLauncher(); };
            tray.BalloonTipClicked += (s, e) => ShowLauncher(told);
            var menu = new Forms.ContextMenuStrip();
            menu.Items.Add("Open Gimbal", null, (s, e) => ShowLauncher());
            menu.Items.Add("Look For Updates", null, (s, e) => Updater.Look(true));
            menu.Items.Add("-");
            menu.Items.Add("Quit", null, (s, e) => Quit());
            tray.ContextMenuStrip = menu;
            if (show || !Store.Now.Welcomed) ShowLauncher();
            Ui.After(3, WhatsNew.Tell);
            Microsoft.Win32.SystemEvents.UserPreferenceChanged += (s, e) => { if (e.Category == Microsoft.Win32.UserPreferenceCategory.General && Store.Now.Skin == "system") Ui.Do(() => Store.Save()); };
            Ui.After(40, () => Updater.Look(false));
            updates = Ui.Every(6 * 3600, () => Updater.Look(false));
            Ui.After(12, Trim);
        }

        public static void ShowLauncher(string page = null) {
            if (window == null) {
                window = new Launcher();
                window.Closed += (s, e) => { window = null; Ui.After(2, Trim); };
            }
            window.Show();
            if (window.WindowState == WindowState.Minimized) window.WindowState = WindowState.Normal;
            window.Activate();
            if (page != null) window.Open(page);
        }

        /// <summary>Gives memory back that was only needed to draw a window.</summary>
        static void Trim() {
            GC.Collect();
            GC.WaitForPendingFinalizers();
            GC.Collect();
            Native.SetProcessWorkingSetSize(Process.GetCurrentProcess().Handle, new IntPtr(-1), new IntPtr(-1));
        }

        /// <summary>A shortcut that works everywhere. 0 when another app already has it.</summary>
        public static int Listen(string combo, Action a) {
            var codes = Keys.Codes(combo);
            if (codes == null || keys == null) return 0;
            uint mods = 0x4000, key = 0;
            foreach (var c in codes) {
                if (c == 0x11) mods |= 2; else if (c == 0x10) mods |= 4; else if (c == 0x12) mods |= 1; else if (c == 0x5B) mods |= 8; else key = (uint)c;
            }
            // Without Ctrl, Alt or Windows it would take a letter away from every app.
            if (key == 0 || (mods & 11) == 0 && (key < 0x70 || key > 0x87)) return 0;
            var id = nextKey++;
            if (!Native.RegisterHotKey(keys.Handle, id, mods, key)) return 0;
            hot[id] = a;
            return id;
        }

        public static void Forget(int id) {
            if (id == 0 || !hot.Remove(id)) return;
            Native.UnregisterHotKey(keys.Handle, id);
        }

        static string told;
        /// <summary>A notification of Windows itself. A click opens the page that belongs to it.</summary>
        public static void Tell(string title, string text, string page = null) { told = page; tray?.ShowBalloonTip(6000, title, text, Forms.ToolTipIcon.None); }

        public static void Quit() {
            foreach (var p in running.Values.ToList()) try { p.Stop(); } catch (Exception e) { Log.Say(e.ToString()); }
            running.Clear();
            Store.Write();
            if (tray != null) { tray.Visible = false; tray.Dispose(); }
            Application.Current.Shutdown();
        }
    }

    static class Program {
        static Mutex only;
        // Kept, because Windows stops listening once these are cleaned up.
        static readonly List<object> kept = new List<object>();
        static void Listen(EventWaitHandle to, Action then) {
            kept.Add(to);
            kept.Add(ThreadPool.RegisterWaitForSingleObject(to, (s, late) => Ui.Do(then), null, -1, false));
        }

        [STAThread]
        static int Main(string[] args) {
            AppDomain.CurrentDomain.UnhandledException += (s, e) => { Log.Say("STOPPED " + e.ExceptionObject); try { DockPart.GiveTaskbarBack(); } catch { } };
            var job = args.FirstOrDefault() ?? "";
            var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
            app.DispatcherUnhandledException += (s, e) => { Log.Say(e.Exception.ToString()); e.Handled = job == "" || job == "--quiet"; };
            Ui.Line = app.Dispatcher;
            // Checks and pictures never touch the settings of the person who runs them.
            Store.ReadOnly = job == "--check" || job == "--pictures";
            if (!Store.ReadOnly) Store.Load();
            Look.Start(app);
            switch (job) {
                case "--check": return Checks.Run(args.Skip(1).FirstOrDefault());
                case "--pictures": return Pictures.Run(args.Skip(1).FirstOrDefault() ?? "pictures");
                case "--install": return Setup.Install(true) ? 0 : 1;
                case "--uninstall": return Setup.Uninstall(args.Contains("--silent"));
                case "--update": return Setup.Swap(args);
            }
            // The download is the installer: started from anywhere else than its own place, it offers to install.
            if (!Setup.Installed && job != "--portable") {
                app.ShutdownMode = ShutdownMode.OnLastWindowClose;
                new SetupWindow().Show();
                return app.Run();
            }
            only = new Mutex(true, "Local\\Gimbal.One", out var first);
            var call = new EventWaitHandle(false, EventResetMode.AutoReset, "Local\\Gimbal.Show");
            if (!first) { if (job != "--quiet") call.Set(); return 0; }
            // The installer asks the old version to close itself.
            Listen(new EventWaitHandle(false, EventResetMode.AutoReset, "Local\\Gimbal.Quit"), Hub.Quit);
            Listen(call, () => Hub.ShowLauncher());
            app.Startup += (s, e) => Hub.Start(job != "--quiet");
            app.SessionEnding += (s, e) => { Store.Write(); DockPart.GiveTaskbarBack(); };
            var code = app.Run();
            GC.KeepAlive(only);
            return code;
        }
    }
}
