using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Microsoft.Win32;

namespace Gimbal {
    /// <summary>Puts Gimbal in its own place on this PC, for this person only, so Windows never asks for an administrator.</summary>
    static class Setup {
        const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run", ListKey = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\Gimbal";
        public static readonly string Home = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Programs", "Gimbal");
        public static readonly string Target = Path.Combine(Home, "Gimbal.exe");
        public static string Me => Process.GetCurrentProcess().MainModule.FileName;
        static string StartMenu => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), "Gimbal.lnk");
        public static bool Installed => string.Equals(Path.GetFullPath(Me), Path.GetFullPath(Target), StringComparison.OrdinalIgnoreCase);
        public static string Trouble = "";

        /// <summary>The other copies of Gimbal that run for this person.</summary>
        static List<Process> Others() {
            var me = Process.GetCurrentProcess();
            return Process.GetProcessesByName("Gimbal").Where(p => {
                try { return p.Id != me.Id && p.SessionId == me.SessionId && string.Equals(p.MainModule.FileName, Target, StringComparison.OrdinalIgnoreCase); } catch { return false; }
            }).ToList();
        }

        static void CloseOthers() {
            if (Others().Count == 0) return;
            // Asks first: a Gimbal that closes itself gives the taskbar back and saves its settings.
            try { using (var e = EventWaitHandle.OpenExisting("Local\\Gimbal.Quit")) e.Set(); } catch { }
            for (var i = 0; i < 40 && Others().Count > 0; i++) Thread.Sleep(100);
            foreach (var p in Others()) try { p.Kill(); p.WaitForExit(4000); } catch { }
        }

        public static bool Install(bool open) {
            try {
                CloseOthers();
                Directory.CreateDirectory(Home);
                var fresh = Target + ".new";
                File.Copy(Me, fresh, true);
                // The mark that says "from the internet" belongs to the download. You already said yes to that one.
                try { File.Delete(fresh + ":Zone.Identifier"); } catch { }
                Put(fresh, Target);
                Link(StartMenu, Target);
                using (var k = Registry.CurrentUser.CreateSubKey(ListKey)) {
                    k.SetValue("DisplayName", "Gimbal");
                    k.SetValue("DisplayVersion", About.Version);
                    k.SetValue("DisplayIcon", Target);
                    k.SetValue("Publisher", "Gimbal");
                    k.SetValue("InstallLocation", Home);
                    k.SetValue("UninstallString", "\"" + Target + "\" --uninstall");
                    k.SetValue("QuietUninstallString", "\"" + Target + "\" --uninstall --silent");
                    k.SetValue("EstimatedSize", (int)(new FileInfo(Target).Length / 1024), RegistryValueKind.DWord);
                    k.SetValue("NoModify", 1, RegistryValueKind.DWord);
                    k.SetValue("NoRepair", 1, RegistryValueKind.DWord);
                    if (About.Page != "") k.SetValue("URLInfoAbout", About.Page);
                }
                Store.Load();
                StartWithWindows(Store.Now.StartWithWindows);
                if (open) Process.Start(new ProcessStartInfo(Target) { UseShellExecute = false, WorkingDirectory = Home });
                return true;
            } catch (Exception e) {
                Trouble = e.Message;
                Log.Say("Installing did not work: " + e);
                return false;
            }
        }

        /// <summary>Puts a file in place in one move, so there is never half a Gimbal.</summary>
        static void Put(string fresh, string place) {
            for (var i = 0; ; i++) {
                try {
                    if (File.Exists(place)) File.Replace(fresh, place, null, true); else File.Move(fresh, place);
                    return;
                } catch (IOException) when (i < 20) { Thread.Sleep(250); }
                catch (UnauthorizedAccessException) when (i < 20) { Thread.Sleep(250); }
            }
        }

        static void Link(string where, string to) {
            var shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
            dynamic link = ((dynamic)shell).CreateShortcut(where);
            link.TargetPath = to;
            link.WorkingDirectory = Path.GetDirectoryName(to);
            link.Description = "Gimbal";
            link.Save();
        }

        public static void StartWithWindows(bool on) {
            try {
                using (var k = Registry.CurrentUser.CreateSubKey(RunKey)) {
                    if (on) k.SetValue("Gimbal", "\"" + Target + "\" --quiet"); else k.DeleteValue("Gimbal", false);
                }
            } catch (Exception e) { Log.Say("Starting with Windows could not be changed: " + e.Message); }
        }

        /// <summary>Takes away only what Install put there. Settings stay, unless you say otherwise.</summary>
        public static int Uninstall(bool silent) {
            var settings = false;
            if (!silent) {
                var say = MessageBox.Show("Remove Gimbal from this PC?\n\nYes removes the app and keeps your settings.\nNo removes the app and your settings.", "Gimbal", MessageBoxButton.YesNoCancel, MessageBoxImage.Question);
                if (say == MessageBoxResult.Cancel) return 1;
                settings = say == MessageBoxResult.No;
            }
            CloseOthers();
            DockPart.GiveTaskbarBack();
            StartWithWindows(false);
            try { if (File.Exists(StartMenu)) File.Delete(StartMenu); } catch { }
            try { Registry.CurrentUser.DeleteSubKeyTree(ListKey, false); } catch { }
            if (settings) foreach (var name in new[] { "config.json", "config.json.broken", "gimbal.log", "clips.bin", "wallpaper.bmp", "wallpaper.png" }) try { File.Delete(Path.Combine(Store.Folder, name)); } catch { }
            // A program cannot delete itself while it runs, so a small command does it a moment later. It names each file it takes away.
            var files = string.Join(" ", new[] { Target, Target + ".old", Target + ".new" }.Select(f => "\"" + f + "\""));
            Process.Start(new ProcessStartInfo("cmd.exe", "/d /c \"ping -n 3 127.0.0.1 >nul & del /f /q " + files + " 2>nul & rd \"" + Home + "\" 2>nul\"") { UseShellExecute = false, CreateNoWindow = true, WorkingDirectory = Path.GetTempPath() });
            return 0;
        }

        /// <summary>
        /// Runs from the new version: --update. Waits for the old one to close, takes its place, starts, and brings the old one back
        /// when the new one does not stay open.
        /// </summary>
        public static int Swap(string[] args) {
            var old = Target + ".old";
            try {
                CloseOthers();
                Directory.CreateDirectory(Home);
                if (File.Exists(Target)) File.Copy(Target, old, true);
                File.Copy(Me, Target + ".new", true);
                Put(Target + ".new", Target);
                var p = Process.Start(new ProcessStartInfo(Target, "--quiet") { UseShellExecute = false, WorkingDirectory = Home });
                if (!p.WaitForExit(12000)) {
                    using (var k = Registry.CurrentUser.OpenSubKey(ListKey, true)) k?.SetValue("DisplayVersion", About.Version);
                    Log.Say("Updated to " + About.Version);
                    return 0;
                }
                Log.Say("Version " + About.Version + " did not stay open, so the old one is back.");
            } catch (Exception e) { Log.Say("The update did not work: " + e.Message); }
            try {
                if (File.Exists(old)) { CloseOthers(); File.Copy(old, Target + ".new", true); Put(Target + ".new", Target); }
                if (Others().Count == 0 && File.Exists(Target)) Process.Start(new ProcessStartInfo(Target, "--quiet") { UseShellExecute = false, WorkingDirectory = Home });
            } catch (Exception e) { Log.Say("The old version could not come back: " + e.Message); }
            return 1;
        }
    }

    /// <summary>Gets a new version from the newest release on GitHub. Sends nothing about you or this PC.</summary>
    static class Updater {
        public static string State = "";
        public static event Action News;
        static bool busy;

        static void Say(string s) { State = s; Ui.Do(() => News?.Invoke()); }

        /// <summary>Reads the small list that says which version is the newest. Null when anything about it is odd.</summary>
        public static (string version, string sha, string notes)? Read(string text) {
            var v = Regex.Match(text ?? "", @"^version=(\d{1,4}\.\d{1,4}\.\d{1,4})\r?$", RegexOptions.Multiline);
            var s = Regex.Match(text ?? "", @"^sha256=([0-9a-f]{64})\r?$", RegexOptions.Multiline);
            var n = Regex.Match(text ?? "", @"^notes=([^\r\n]{0,300})", RegexOptions.Multiline);
            return v.Success && s.Success ? (v.Groups[1].Value, s.Groups[1].Value, n.Groups[1].Value) : ((string, string, string)?)null;
        }

        public static bool Newer(string a, string than) => System.Version.TryParse(a, out var x) && System.Version.TryParse(than, out var y) && x > y;

        public static string Hash(string file) {
            using (var f = File.OpenRead(file)) using (var s = SHA256.Create()) return BitConverter.ToString(s.ComputeHash(f)).Replace("-", "").ToLowerInvariant();
        }

        public static void Look(bool asked) {
            if (busy || !asked && !Store.Now.AutoUpdate) return;
            if (About.Repo == "" || !Setup.Installed) { if (asked) Say("This copy does not update itself"); return; }
            busy = true;
            if (asked) Say("Looking");
            Task.Run(async () => {
                try {
                    ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
                    using (var web = new HttpClient { Timeout = TimeSpan.FromMinutes(5) }) {
                        web.DefaultRequestHeaders.UserAgent.ParseAdd("Gimbal");
                        var from = About.Page + "/releases/latest/download/";
                        var list = Read(await web.GetStringAsync(from + "update-windows.txt"));
                        if (list == null || !Newer(list.Value.version, About.Version)) { Say("You have the newest version"); return; }
                        Say("Getting " + list.Value.version);
                        var file = Path.Combine(Store.Folder, "update", "Gimbal.exe");
                        Directory.CreateDirectory(Path.GetDirectoryName(file));
                        using (var get = await web.GetStreamAsync(from + "Gimbal-" + list.Value.version + "-Windows.exe")) using (var put = File.Create(file)) await get.CopyToAsync(put);
                        if (Hash(file) != list.Value.sha) { File.Delete(file); Say("The download did not arrive whole"); return; }
                        Say("Putting " + list.Value.version + " in place");
                        if (Store.Now.UpdateNotes) { Ui.Do(() => Hub.Tell("Updating Gimbal To " + list.Value.version, "It closes for a moment and comes back by itself.")); await Task.Delay(2500); }
                        Process.Start(new ProcessStartInfo(file, "--update") { UseShellExecute = false, WorkingDirectory = Store.Folder });
                    }
                } catch (Exception e) {
                    Log.Say("Looking for an update: " + e.Message);
                    Say(e is HttpRequestException || e is TaskCanceledException ? "GitHub could not be reached" : "That did not work");
                } finally { busy = false; }
            });
        }
    }

    /// <summary>The picture in the installer: waves of dots that turn around an open ring.</summary>
    sealed class DotShow : FrameworkElement {
        public double Time, Fill;
        const double Gap = 17;
        protected override void OnRender(DrawingContext d) {
            double w = ActualWidth, h = ActualHeight, cx = w / 2, cy = h / 2;
            for (var y = Gap / 2; y < h; y += Gap) for (var x = Gap / 2; x < w; x += Gap) {
                double dx = x - cx, dy = y - cy, far = Math.Sqrt(dx * dx + dy * dy), turn = Math.Atan2(dy, dx);
                var wave = 0.5 + 0.5 * Math.Sin(far / 34 - Time * 1.9 + Math.Sin(turn * 3 + Time * 0.5) * 0.9);
                // Two rings that turn against each other, like the rings of a gimbal.
                double Ring(double r, double speed, double wide) {
                    var on = Math.Exp(-Math.Pow((far - r) / wide, 2));
                    var open = 0.5 + 0.5 * Math.Cos(turn - Time * speed);
                    return on * (0.25 + 0.75 * Math.Pow(open, 0.6));
                }
                var ring = Math.Max(Ring(92, 0.9, 11), Ring(142, -0.6, 10));
                if (Fill > 0) ring = Math.Max(ring, Math.Exp(-Math.Pow((far - 92) / 11, 2)) * (((turn + Math.PI * 2.5) % (Math.PI * 2)) / (Math.PI * 2) < Fill ? 1 : 0));
                var light = Math.Min(1, ring + wave * 0.2);
                d.DrawEllipse(Look.B(Look.Mix(Look.Dot, Look.Mix(Look.Warm, Look.Hot, wave), Math.Min(1, ring * 1.15)), Math.Round(0.25 + 0.75 * light, 1)), null, new Point(x, y), 1.3 + 3.6 * light * light, 1.3 + 3.6 * light * light);
            }
        }
    }

    /// <summary>What you see when you open the download: one picture, one button.</summary>
    sealed class SetupWindow : Window {
        public readonly DotShow Show_ = new DotShow { Height = 372 };
        readonly TextBlock title = Look.Text("Gimbal", 34, true), line = Look.Quiet("Eight small apps in one: a trackpad with powers, a Dock, a notch, widgets and more.", 14);
        readonly Button go;
        readonly Stopwatch clock = Stopwatch.StartNew();
        bool busy, done;

        public SetupWindow() {
            Title = "Install Gimbal";
            Width = 620; Height = 640;
            ResizeMode = ResizeMode.CanMinimize;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;
            Background = Look.B(Look.Ink);
            Icon = BitmapFrame.Create(About.Icon());
            SourceInitialized += (s, e) => Native.Dark(new System.Windows.Interop.WindowInteropHelper(this).Handle);
            var stage = new Grid { Height = 372, ClipToBounds = true };
            stage.Children.Add(Show_);
            stage.Children.Add(new Image { Source = BitmapFrame.Create(About.Icon()), Width = 104, Height = 104, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center });
            title.HorizontalAlignment = line.HorizontalAlignment = HorizontalAlignment.Center;
            line.TextAlignment = TextAlignment.Center;
            go = Look.Push(File.Exists(Setup.Target) ? "Update Gimbal" : "Install", Press, true);
            go.HorizontalAlignment = HorizontalAlignment.Center;
            go.IsDefault = true;
            go.MinWidth = 170; go.MinHeight = 38;
            var small = Look.Quiet("Only for you, without an administrator. Version " + About.Version + ".", 11.5);
            small.HorizontalAlignment = HorizontalAlignment.Center;
            var words = Look.Column(12, title, line, go, small);
            words.Margin = new Thickness(44, 0, 44, 0);
            Content = Look.Column(6, stage, words);
            EventHandler tick = (s, e) => {
                // Thirty pictures a second is plenty, and none while nobody can see them.
                if (WindowState == WindowState.Minimized || clock.Elapsed.TotalSeconds - Show_.Time < 0.032) return;
                Show_.Time = clock.Elapsed.TotalSeconds;
                if (busy) Show_.Fill = Math.Min(done ? 1 : 0.9, Show_.Fill + (done ? 0.08 : 0.018));
                Show_.InvalidateVisual();
            };
            if (SystemParameters.ClientAreaAnimation) { CompositionTarget.Rendering += tick; Closed += (s, e) => CompositionTarget.Rendering -= tick; }
        }

        void Press() {
            if (done) { Close(); return; }
            if (busy) return;
            busy = true;
            go.IsEnabled = false;
            line.Text = "Putting it in place.";
            Task.Run(() => {
                var began = DateTime.Now;
                var good = Setup.Install(false);
                // Long enough to see the ring fill up.
                while ((DateTime.Now - began).TotalSeconds < 1.6) Thread.Sleep(50);
                Dispatcher.BeginInvoke((Action)(() => {
                    if (!good) { busy = false; Show_.Fill = 0; go.IsEnabled = true; line.Text = "That did not work: " + Setup.Trouble; return; }
                    done = true;
                    title.Text = "Ready";
                    line.Text = "Gimbal opens now. Next time you find it in the Start menu.";
                    Ui.After(1.4, () => { Process.Start(new ProcessStartInfo(Setup.Target) { UseShellExecute = false, WorkingDirectory = Setup.Home }); Close(); });
                }));
            });
        }
    }
}
