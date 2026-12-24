using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Threading;

namespace Gimbal {
    enum Zone { None, Left, Right, Bottom, Buttons, Draw }

    /// <summary>Decides what a finger means. Knows nothing of Windows, so the checks can run it anywhere.</summary>
    sealed class PadEngine {
        public PadSettings Set;
        public Zone Zone { get; private set; }
        public SliderDriver Driver { get; private set; }
        public int Button { get; private set; } = -1;
        public bool Held { get; private set; }
        public bool Drawing { get; private set; }
        public List<Pt> Stroke { get; private set; } = new List<Pt>();
        public Pt At;
        public double Aspect = 1.6;
        public DateTime UsedAt = DateTime.MinValue;
        /// <summary>A text to show, a sign, and whether it worked.</summary>
        public Action<string, string, bool> Say = (a, b, c) => { };
        /// <summary>A drawing that waits until you let go of the key, with the line you drew.</summary>
        public PadShape Ready { get; private set; }
        /// <summary>The pad that was locked open has no key to let go of.</summary>
        public bool Locked;
        public Action<List<Pt>, PadShape> Form = (a, b) => { };
        public Action Dropped = () => { };
        public Action Changed = () => { }, Tick = () => { };
        public Func<double, Action, Action> Later = (s, a) => () => { };

        List<Recognizer.Template> shapes = new List<Recognizer.Template>();
        Action stopHold;
        int finger = -1;
        bool several;
        Pt start, last;

        public PadEngine(PadSettings s) { Use(s); }

        public void Use(PadSettings s) { Set = s; shapes = Recognizer.Templates(s.Drawn); }

        public bool OnControl => Zone == Zone.Left || Zone == Zone.Right || Zone == Zone.Bottom || Zone == Zone.Buttons || Drawing || (DateTime.Now - UsedAt).TotalSeconds < 0.35;

        public void Frame(List<Finger> fingers) {
            if (fingers.Count == 0) {
                if (!several && Zone != Zone.None) Lift();
                several = false;
                finger = -1;
                Zone = Zone.None;
                Changed();
                return;
            }
            // Two or more fingers belong to Windows: scrolling, pinching and swiping stay as they are.
            if (fingers.Count > 1) { if (!several) { Cancel(); several = true; Changed(); } return; }
            if (several) return;
            var p = new Pt(Math.Min(1, Math.Max(0, fingers[0].X)), Math.Min(1, Math.Max(0, fingers[0].Y)));
            if (fingers[0].Id != finger || Zone == Zone.None) { Cancel(); finger = fingers[0].Id; Land(p); } else Move(p);
            At = p;
            Changed();
        }

        public Zone ZoneAt(Pt p) {
            if (Set.Buttons && Set.Row1.Count > 0 && p.Y > 1 - Set.Row) return Zone.Buttons;
            if (Set.Left.Kind != "off" && p.X < Set.Edge) return Zone.Left;
            if (Set.Right.Kind != "off" && p.X > 1 - Set.Edge) return Zone.Right;
            if (Set.Bottom.Kind != "off" && p.Y < Set.Row) return Zone.Bottom;
            return Zone.Draw;
        }

        void Land(Pt p) {
            start = last = p;
            Zone = ZoneAt(p);
            if (Zone != Zone.Draw) Forget();
            switch (Zone) {
                case Zone.Left: Driver = new SliderDriver(Set.Left); break;
                case Zone.Right: Driver = new SliderDriver(Set.Right); break;
                case Zone.Bottom: Driver = new SliderDriver(Set.Bottom); break;
                case Zone.Buttons: Point(p); break;
                case Zone.Draw: Stroke = new List<Pt> { p }; break;
            }
        }

        static double Far(Pt a, Pt b) => Math.Sqrt((a.X - b.X) * (a.X - b.X) + (a.Y - b.Y) * (a.Y - b.Y));

        void Move(Pt p) {
            switch (Zone) {
                case Zone.Left:
                case Zone.Right: if (Driver.Move(p.Y - last.Y)) Tick(); break;
                case Zone.Bottom: if (Driver.Move(p.X - last.X)) Tick(); break;
                case Zone.Buttons: Point(p); break;
                case Zone.Draw:
                    if (!Set.Shapes) break;
                    if (!Drawing && Far(p, start) > 0.05) Drawing = true;
                    if (Far(p, last) < 0.004) return;
                    Stroke.Add(p);
                    break;
            }
            last = p;
        }

        /// <summary>The finger may slide along the row to choose. Sliding down out of the row chooses nothing.</summary>
        void Point(Pt p) {
            var now = p.Y > 1 - Set.Row - 0.1 ? Math.Min(Set.Row1.Count - 1, (int)(p.X * Set.Row1.Count)) : -1;
            if (now == Button) return;
            stopHold?.Invoke();
            stopHold = null;
            Held = false;
            Button = now;
            if (now < 0 || Set.Row1[now].Hold.Empty) return;
            stopHold = Later(Set.HoldTime, () => {
                if (Zone != Zone.Buttons || Button != now) return;
                Held = true;
                Do(Set.Row1[now].Hold, null);
            });
        }

        void Lift() {
            var was = Zone;
            Zone = Zone.None;
            stopHold?.Invoke();
            stopHold = null;
            if (was != Zone.Draw || Drawing) UsedAt = DateTime.Now;
            if (was == Zone.Buttons && !Held && Button >= 0) Do(Set.Row1[Button].Tap, null);
            if (was == Zone.Draw && Drawing) {
                // Real proportions, so a round circle on a wide trackpad stays round.
                var hit = Recognizer.Match(Stroke.Select(q => new Pt(q.X * Aspect, q.Y)).ToList(), shapes, Set.Strictness, Set.Closest);
                Ready = null;
                if (hit == null) Say("No Match", "\uE9CE", false);
                else if (!Set.OnRelease || Locked || hit.Action.Empty) Do(hit.Action, hit.Name);
                else { Tick(); Ready = hit; Form(Stroke, hit); }
            } else if (was == Zone.Draw) Forget(); // A tap takes it back.
            Driver?.End();
            Driver = null;
            Button = -1;
            Held = Drawing = false;
        }

        public void Cancel() {
            stopHold?.Invoke();
            stopHold = null;
            Driver?.End();
            Driver = null;
            Button = -1;
            Held = Drawing = false;
            Stroke = new List<Pt>();
            Zone = Zone.None;
        }

        void Forget() {
            if (Ready == null) return;
            Ready = null;
            Dropped();
        }

        /// <summary>The pad closed for another reason. Nothing happens.</summary>
        public void Drop() => Ready = null;

        /// <summary>The key went up: what you drew happens now.</summary>
        public PadShape Release() {
            // Many people let go of the key while the finger is still there. That drawing counts too, unless it was only a twitch.
            if (Drawing && Set.OnRelease && Recognizer.Length(Stroke) > 0.22) Lift();
            var one = Ready;
            Ready = null;
            if (one != null) Actions.Run(one.Action);
            return one;
        }

        void Do(PadAction a, string name) {
            if (a.Empty) return;
            Tick();
            var title = Actions.Title(a);
            Say(name == null ? title : name + "  \u2192  " + title, Actions.Of(a.Kind).Glyph, true);
            Actions.Run(a);
        }
    }

    /// <summary>The trigger key, the frozen pointer and the pad on the screen.</summary>
    sealed class PadPart : IPart {
        public static readonly (string id, string title, int code, bool ours)[] KeysToHold = {
            ("rightCtrl", "Right Ctrl", 0xA3, false), ("leftCtrl", "Left Ctrl", 0xA2, false), ("rightAlt", "Right Alt", 0xA5, false), ("leftAlt", "Left Alt", 0xA4, false),
            ("rightShift", "Right Shift", 0xA1, false), ("capsLock", "Caps Lock", 0x14, true), ("insert", "Insert", 0x2D, true), ("f8", "F8", 0x77, true), ("f9", "F9", 0x78, true), ("f10", "F10", 0x79, true),
        };
        public static PadPart Live;

        readonly PadEngine engine = new PadEngine(Store.Now.Pad);
        Thread thread;
        Dispatcher hooks;
        IntPtr keyHook, mouseHook;
        Native.HookProc keyProc, mouseProc;
        HwndSource ears;
        TouchReader reader;
        PadWindow window;
        DispatcherTimer watchdog;

        // Read on the hook thread, written on the window thread.
        volatile int code;
        volatile bool ours, held, open, latched, freeze, byMouse, onControl, blocked, swallowUp;
        double mouseX, mouseY;
        bool mouseDown;
        DateTime pressed, tapped = DateTime.MinValue, touched;
        DispatcherTimer wait;

        /// <summary>For the test page: how often the pad opened, and what it did.</summary>
        public static int Opened, Used;
        public static event Action<string> Happened;
        public static bool HasTouchpad => TouchReader.Present;

        public void Start() {
            Live = this;
            var p = new HwndSourceParameters("Gimbal ears") { ParentWindow = new IntPtr(-3), WindowStyle = 0 };
            ears = new HwndSource(p);
            ears.AddHook(Hear);
            reader = new TouchReader(ears.Handle) { Frame = f => { touched = DateTime.Now; engine.Aspect = reader.Aspect; engine.Frame(f); } };
            engine.Changed = () => { onControl = engine.OnControl; window?.View.Refresh(); };
            engine.Say = (text, glyph, good) => { Used++; Happened?.Invoke(text); window?.View.Flash(text, glyph, good); };
            engine.Form = (line, shape) => { Used++; Happened?.Invoke(shape.Name); window?.View.Form(line, shape); };
            engine.Dropped = () => window?.View.Clear();
            engine.Tick = () => { if (Store.Now.Pad.Sounds) System.Media.SystemSounds.Beep.Play(); };
            engine.Later = (s, a) => { var t = Ui.After(s, a); return t.Stop; };
            Apply();
            thread = new Thread(() => {
                hooks = Dispatcher.CurrentDispatcher;
                keyProc = OnKey;
                mouseProc = OnMouse;
                keyHook = Native.SetWindowsHookEx(13, keyProc, Native.GetModuleHandle(null), 0);
                if (keyHook == IntPtr.Zero) Log.Say("Windows did not let Gimbal watch the key: " + Marshal.GetLastWin32Error());
                Dispatcher.Run();
                if (keyHook != IntPtr.Zero) Native.UnhookWindowsHookEx(keyHook);
                if (mouseHook != IntPtr.Zero) Native.UnhookWindowsHookEx(mouseHook);
            }) { IsBackground = true, Priority = ThreadPriority.AboveNormal, Name = "Keys" };
            thread.SetApartmentState(ApartmentState.STA);
            thread.Start();
        }

        public void Apply() {
            var s = Store.Now.Pad;
            engine.Use(s);
            var k = KeysToHold.FirstOrDefault(x => x.id == s.Key);
            if (k.id == null) k = KeysToHold[0];
            code = k.code;
            ours = k.ours;
            freeze = s.Freeze;
            if (window != null && !open) { window.Close(); window = null; }
        }

        public void Stop() {
            Close();
            hooks?.BeginInvokeShutdown(DispatcherPriority.Send);
            thread?.Join(800);
            window?.Close();
            window = null;
            ears?.Dispose();
            Live = null;
        }

        // ---- The key. This runs for every key you press, so it only looks at one number.

        IntPtr OnKey(int n, IntPtr what, IntPtr data) {
            if (n >= 0) {
                var k = Marshal.PtrToStructure<Native.KBDLLHOOKSTRUCT>(data);
                if (k.dwExtraInfo != Keys.Mark) {
                    var down = (int)what == 0x100 || (int)what == 0x104;
                    if (k.vkCode == code) {
                        if (down && !held) { held = true; Ui.Do(KeyDown); }
                        if (!down && held) { held = false; Ui.Do(KeyUp); }
                        if (ours) return new IntPtr(1);
                    } else if (down && open) {
                        if (latched && k.vkCode == 0x1B) { Ui.Do(Close); return new IntPtr(1); }
                        // Typing while the key is down means a normal shortcut.
                        if (!latched) { blocked = true; Ui.Do(Close); }
                    } else if (down && held) { blocked = true; }
                }
            }
            return Native.CallNextHookEx(keyHook, n, what, data);
        }

        IntPtr OnMouse(int n, IntPtr what, IntPtr data) {
            if (n >= 0 && open) {
                var m = Marshal.PtrToStructure<Native.MSLLHOOKSTRUCT>(data);
                if (m.dwExtraInfo != Keys.Mark) {
                    var msg = (int)what;
                    if (byMouse) {
                        if (msg == 0x200) {
                            Native.GetCursorPos(out var now);
                            int dx = m.pt.X - now.X, dy = m.pt.Y - now.Y;
                            Ui.Do(() => MouseMoved(dx, dy));
                            return new IntPtr(1);
                        }
                        if (msg == 0x201 || msg == 0x202) { Ui.Do(() => MousePressed(msg == 0x201)); return new IntPtr(1); }
                    } else {
                        if (msg == 0x200 && freeze) return new IntPtr(1);
                        if (msg == 0x201 && onControl) { swallowUp = true; return new IntPtr(1); }
                        if (msg == 0x202 && swallowUp) { swallowUp = false; return new IntPtr(1); }
                    }
                }
            }
            return Native.CallNextHookEx(mouseHook, n, what, data);
        }

        void KeyDown() {
            pressed = DateTime.Now;
            if (latched) { Close(); blocked = true; return; }
            blocked = false;
            if (!MayOpen()) return;
            wait?.Stop();
            wait = Ui.After(Math.Max(0.01, Store.Now.Pad.Delay), () => { if (held && !blocked) Open(); });
        }

        void KeyUp() {
            wait?.Stop();
            var quick = (DateTime.Now - pressed).TotalSeconds < 0.28 && !blocked;
            if (Store.Now.Pad.Latch && quick && MayOpen()) {
                if ((DateTime.Now - tapped).TotalSeconds < 0.5) {
                    tapped = DateTime.MinValue;
                    Open();
                    latched = true;
                    engine.Locked = true;
                    window?.View.Flash("Pad Stays Open", "\uE718", true);
                    return;
                }
                tapped = DateTime.Now;
            }
            if (latched) return;
            var hit = open && !blocked ? engine.Release() : null;
            if (hit != null) window?.View.Leave();
            Close(hit != null ? 0.55 : 0);
        }

        static bool MayOpen() {
            var quiet = Store.Now.Pad.QuietApps;
            if (quiet.Count == 0) return true;
            var name = Path.GetFileNameWithoutExtension(Native.Program(Native.GetForegroundWindow()));
            return !quiet.Any(q => q.Equals(name, StringComparison.OrdinalIgnoreCase));
        }

        void Open() {
            if (open) return;
            var input = Store.Now.Pad.Input;
            byMouse = input == "mouse" || input == "auto" && !TouchReader.Present;
            mouseX = 0.5; mouseY = 0.5; mouseDown = false;
            engine.Cancel();
            engine.At = new Pt(0.5, 0.5);
            onControl = false;
            swallowUp = false;
            touched = DateTime.Now;
            open = true;
            Opened++;
            Happened?.Invoke("open");
            hooks?.BeginInvoke(new Action(() => { if (open && mouseHook == IntPtr.Zero) mouseHook = Native.SetWindowsHookEx(14, mouseProc, Native.GetModuleHandle(null), 0); }));
            if (!byMouse) reader.Start();
            if (Store.Now.Pad.Display) {
                if (window == null) window = new PadWindow(engine);
                window.View.ByMouse = byMouse;
                window.Appear();
            }
            // A safety net: if Windows never says that the key went up, let the pointer go anyway.
            watchdog?.Stop();
            watchdog = Ui.Every(0.5, () => {
                var idle = (DateTime.Now - touched).TotalSeconds;
                if (latched || ours ? idle > 20 : (Native.GetAsyncKeyState(code) & 0x8000) == 0) { held = false; Close(); }
            });
        }

        /// <summary>Everything goes back to normal here, whatever the reason for closing was.</summary>
        void Close() => Close(0);

        void Close(double linger) {
            wait?.Stop();
            latched = false;
            engine.Locked = false;
            if (!open) return;
            open = false;
            watchdog?.Stop();
            reader.Stop();
            engine.Cancel();
            if (linger == 0) engine.Drop();
            hooks?.BeginInvoke(new Action(() => { if (!open && mouseHook != IntPtr.Zero) { Native.UnhookWindowsHookEx(mouseHook); mouseHook = IntPtr.Zero; } }));
            if (linger == 0) window?.Vanish(); else Ui.After(linger, () => { if (!open) window?.Vanish(); });
            Happened?.Invoke("close");
        }

        void MouseMoved(int dx, int dy) {
            if (!open) return;
            touched = DateTime.Now;
            mouseX = Math.Min(1, Math.Max(0, mouseX + dx / 620.0));
            mouseY = Math.Min(1, Math.Max(0, mouseY - dy / 390.0));
            if (mouseDown) engine.Frame(new List<Finger> { new Finger { Id = 1, X = mouseX, Y = mouseY } });
            else { engine.At = new Pt(mouseX, mouseY); window?.View.Refresh(); }
        }

        void MousePressed(bool down) {
            if (!open) return;
            touched = DateTime.Now;
            mouseDown = down;
            engine.Frame(down ? new List<Finger> { new Finger { Id = 1, X = mouseX, Y = mouseY } } : new List<Finger>());
        }

        IntPtr Hear(IntPtr hwnd, int message, IntPtr w, IntPtr l, ref bool handled) {
            if (message != 0x00FF || !open) return IntPtr.Zero;
            uint size = 0, head = (uint)Marshal.SizeOf(typeof(Native.RAWINPUTHEADER));
            Native.GetRawInputData(l, 0x10000003, IntPtr.Zero, ref size, head);
            if (size == 0 || size > 65536) return IntPtr.Zero;
            var p = Marshal.AllocHGlobal((int)size);
            try {
                if (Native.GetRawInputData(l, 0x10000003, p, ref size, head) == size) {
                    var all = new byte[size];
                    Marshal.Copy(p, all, 0, (int)size);
                    reader.Read(p, all, (int)head);
                }
            } catch (Exception e) { Log.Say("Touchpad: " + e.Message); } finally { Marshal.FreeHGlobal(p); }
            return IntPtr.Zero;
        }
    }

    sealed class PadWindow : Floating {
        public readonly PadView View;
        public PadWindow(PadEngine engine) : base(true, true) {
            var s = Math.Min(1.6, Math.Max(0.6, Store.Now.Pad.Scale));
            View = new PadView(engine) { Width = 420 * s, Height = 262 * s };
            Content = new System.Windows.Controls.Border { Padding = new Thickness(26), Child = Glass.Lift(new Glass(View, 30 * s, 0)) };
            SizeToContent = SizeToContent.WidthAndHeight;
            Opacity = 0;
        }

        public void Appear() {
            var a = SystemParameters.WorkArea;
            double w = View.Width + 54, h = View.Height + 54;
            Left = a.Left + (a.Width - w) / 2;
            Top = Store.Now.Pad.Place == "top" ? a.Top + 14 : Store.Now.Pad.Place == "center" ? a.Top + (a.Height - h) / 2 : a.Bottom - h - 14;
            View.Clear();
            Show();
            Look.Fade(this, 1, 0.12);
            // Quick, because your finger is already on its way.
            if (Content is System.Windows.Controls.Border b && b.Child is FrameworkElement body) Look.Bounce(body, 0.93);
        }

        public void Vanish() => Look.Fade(this, 0, 0.18, () => { if (Opacity < 0.05) Hide(); });
    }

    /// <summary>Draws the pad: sliders at the edges, buttons on top and your finger.</summary>
    sealed class PadView : FrameworkElement {
        readonly PadEngine e;
        public bool ByMouse;
        string words, sign;
        bool good;
        DispatcherTimer gone;

        public PadView(PadEngine engine) { e = engine; ClipToBounds = true; }

        public void Refresh() => InvalidateVisual();
        public void Clear() { words = null; formed = null; moving?.Stop(); InvalidateVisual(); }

        // Your line on its way to the clean drawing, and then into the app.
        (List<Pt> from, List<Pt> to)? formed;
        double turned, left;
        bool leaving;
        string label;
        System.Windows.Media.Imaging.BitmapSource picture;
        DispatcherTimer moving;

        public void Form(List<Pt> line, PadShape shape) {
            words = null;
            gone?.Stop();
            // Real proportions while it is compared, and the size of the pad again to draw it.
            var real = line.Select(q => new Pt(q.X * e.Aspect, q.Y)).ToList();
            var clean = e.Set.Clean && shape.Samples.Count > 0 ? Recognizer.Unpack(shape.Samples[0]) : real;
            var pair = Recognizer.Pair(real, clean);
            formed = (pair.from.Select(q => new Pt(q.X / e.Aspect, q.Y)).ToList(), pair.to);
            label = shape.Name + "  \u2192  " + Actions.Title(shape.Action);
            picture = shape.Action.Kind == "open" && !shape.Action.Value.Contains("://") ? AppIcon.Of(shape.Action.Value) as System.Windows.Media.Imaging.BitmapSource : null;
            glyph = Actions.Of(shape.Action.Kind).Glyph;
            leaving = false;
            left = 0;
            turned = Store.Now.Motion ? 0 : 1;
            Move();
        }

        string glyph;

        /// <summary>The key went up: the drawing folds into the middle, and what it opens comes out.</summary>
        public void Leave() {
            if (formed == null) return;
            leaving = true;
            left = Store.Now.Motion ? 0 : 1;
            Move();
        }

        void Move() {
            moving?.Stop();
            InvalidateVisual();
            if (!Store.Now.Motion) return;
            moving = Ui.Every(1.0 / 60, () => {
                turned = Math.Min(1, turned + 1.0 / 20);
                if (leaving) left = Math.Min(1, left + 1.0 / 30);
                if (turned >= 1 && (!leaving || left >= 1)) moving.Stop();
                InvalidateVisual();
            });
        }

        void PaintFormed(DrawingContext d, double top, double low, double k) {
            double w = ActualWidth, cx = w / 2, high = ActualHeight - top - low, cy = top + high / 2 - 8 * k;
            var (from, to) = formed.Value;
            double x0 = to.Min(q => q.X), x1 = to.Max(q => q.X), y0 = to.Min(q => q.Y), y1 = to.Max(q => q.Y);
            var scale = Math.Min(w * 0.5 / Math.Max(0.001, x1 - x0), (high - 52 * k) / Math.Max(0.001, y1 - y0));
            double glide = 1 - Math.Pow(1 - turned, 3), fold = left < 0.45 ? Math.Pow(left / 0.45, 2) : 1;
            var at = from.Zip(to, (a, b) => {
                var s = On(a);
                double x = cx + (b.X - (x0 + x1) / 2) * scale, y = cy - (b.Y - (y0 + y1) / 2) * scale;
                x = s.X + (x - s.X) * glide; y = s.Y + (y - s.Y) * glide;
                return new Point(x + (cx - x) * fold, y + (cy - y) * fold);
            }).ToList();
            if (left < 0.5) for (var i = 1; i < at.Count; i++)
                d.DrawLine(new Pen(Look.B(Look.Meter((double)i / at.Count)), 4.6 * k * (1 - 0.6 * fold)) { StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round }, at[i - 1], at[i]);
            if (left > 0.3) {
                var part = Math.Min(1, (left - 0.3) / 0.7);
                var size = (1 - Math.Pow(1 - part, 3) + 0.16 * Math.Sin(part * Math.PI)) * 56 * k;
                if (picture != null) d.DrawImage(picture, new Rect(cx - size / 2, cy - size / 2, size, size));
                else if (size > 4) Middle(d, Words(glyph, size * 0.6, Look.B(Look.Hot), Look.Icons), cx, cy);
            }
            Middle(d, Words(label, 13 * k, Look.B(Look.Sand), null, true), cx, ActualHeight - low - 16 * k);
        }

        public void Flash(string text, string icon, bool ok) {
            formed = null;
            words = text; sign = icon; good = ok;
            gone?.Stop();
            gone = Ui.After(1.1, Clear);
            InvalidateVisual();
        }

        FormattedText Words(string s, double size, Brush b, FontFamily f = null, bool bold = false) => new FormattedText(s, CultureInfo.InvariantCulture, FlowDirection.LeftToRight,
            new Typeface(f ?? Look.Letters, FontStyles.Normal, bold ? FontWeights.SemiBold : FontWeights.Normal, FontStretches.Normal), size, b, 1.25) { MaxTextWidth = Math.Max(20, ActualWidth - 20), MaxLineCount = 1, Trimming = TextTrimming.CharacterEllipsis };

        void Middle(DrawingContext d, FormattedText t, double x, double y) => d.DrawText(t, new Point(x - t.WidthIncludingTrailingWhitespace / 2, y - t.Height / 2));

        protected override void OnRender(DrawingContext d) {
            double w = ActualWidth, h = ActualHeight, edge = w * e.Set.Edge, row = h * e.Set.Row, k = w / 420;
            Brush hot = Look.B(Look.Hot), sand = Look.B(Look.Sand), muted = Look.B(Look.Muted), soft = Look.B(Look.Veil, 0.07);
            bool hasRow = e.Set.Buttons && e.Set.Row1.Count > 0, foot = e.Set.Bottom.Kind != "off";
            double top = hasRow ? row : 0, low = foot ? row : 0;

            if (hasRow) {
                var each = w / e.Set.Row1.Count;
                for (var i = 0; i < e.Set.Row1.Count; i++) {
                    var on = e.Zone == Zone.Buttons && e.Button == i;
                    var r = new Rect(i * each + 7 * k, 7 * k, each - 14 * k, row - 10 * k);
                    d.DrawRoundedRectangle(on ? hot : soft, null, r, 14 * k, 14 * k);
                    var a = on && e.Held ? e.Set.Row1[i].Hold : e.Set.Row1[i].Tap;
                    Middle(d, Words(Actions.Of(a.Kind).Glyph, 17 * k, on ? Look.B(Look.OnHot) : sand, Look.Icons), r.X + r.Width / 2, r.Y + r.Height / 2);
                }
            }
            Side(d, e.Set.Left, Zone.Left, new Rect(7 * k, top + 6 * k, edge - 10 * k, h - top - low - 12 * k), k);
            Side(d, e.Set.Right, Zone.Right, new Rect(w - edge + 3 * k, top + 6 * k, edge - 10 * k, h - top - low - 12 * k), k);
            if (foot) {
                var on = e.Zone == Zone.Bottom;
                var r = new Rect(7 * k, h - row + 3 * k, w - 14 * k, row - 10 * k);
                d.DrawRoundedRectangle(on ? Look.B(Look.Hot, 0.24) : soft, null, r, 14 * k, 14 * k);
                Middle(d, Words(Sliders.Of(e.Set.Bottom.Kind).glyph, 15 * k, on ? hot : muted, Look.Icons), r.X + 22 * k, r.Y + r.Height / 2);
                for (var i = 0; i < 27; i++) {
                    var x = r.X + 48 * k + i * (r.Width - 72 * k) / 26;
                    var near = on ? Math.Max(0, 1 - Math.Abs(x / w - e.At.X) * 6) : 0;
                    d.DrawEllipse(near > 0 ? Look.B(Look.Meter(near), 0.4 + 0.6 * near) : Look.B(Look.Dot), null, new Point(x, r.Y + r.Height / 2), (1.9 + 2 * near) * k, (1.9 + 2 * near) * k);
                }
                if (on && e.Driver != null && e.Driver.Steps != 0) {
                    var label = e.Set.Bottom.Kind == "seek" ? (e.Driver.Steps > 0 ? "+" : "\u2212") + Math.Abs(e.Driver.Steps * 5) + " s" : Math.Abs(e.Driver.Steps).ToString();
                    Middle(d, Words(label, 27 * k, sand, null, true), w / 2, top + (h - top - low) / 2);
                }
            }
            if (e.Driver?.Level != null) Middle(d, Words(Math.Round(e.Driver.Level.Value * 100) + "%", 29 * k, sand, null, true), w / 2, top + (h - top - low) / 2);

            if (e.Set.Trail && e.Drawing && e.Stroke.Count > 1) {
                var n = e.Stroke.Count;
                for (var i = 1; i < n; i++) {
                    var pen = new Pen(Look.B(Look.Meter((double)i / n), 0.25 + 0.75 * i / n), (2.5 + 3 * (double)i / n) * k) { StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round };
                    d.DrawLine(pen, On(e.Stroke[i - 1]), On(e.Stroke[i]));
                }
            }
            if (e.Zone != Zone.None || ByMouse) {
                var p = On(e.At);
                d.DrawEllipse(Look.B(Look.Hot, 0.22), null, p, 15 * k, 15 * k);
                d.DrawEllipse(e.Zone == Zone.None ? muted : sand, null, p, 5.5 * k, 5.5 * k);
            }
            if (formed != null && !e.Drawing) PaintFormed(d, top, low, k);
            else if (words != null) {
                double cy = top + (h - top - low) / 2;
                Middle(d, Words(sign, 25 * k, good ? hot : muted, Look.Icons), w / 2, cy - 15 * k);
                Middle(d, Words(words, 14.5 * k, sand, null, true), w / 2, cy + 17 * k);
            } else if (ByMouse && e.Zone == Zone.None) Middle(d, Words("Press The Mouse Button To Touch The Pad", 11.5 * k, muted), w / 2, h - low - 16 * k);
        }

        Point On(Pt p) => new Point(p.X * ActualWidth, (1 - p.Y) * ActualHeight);

        void Side(DrawingContext d, SliderSlot slot, Zone zone, Rect r, double k) {
            if (slot.Kind == "off" || r.Width < 4 || r.Height < 20) return;
            var on = e.Zone == zone;
            d.DrawRoundedRectangle(on ? Look.B(Look.Hot, 0.24) : Look.B(Look.Veil, 0.07), null, r, 14 * k, 14 * k);
            Middle(d, Words(Sliders.Of(slot.Kind).glyph, 15 * k, on ? Look.B(Look.Hot) : Look.B(Look.Muted), Look.Icons), r.X + r.Width / 2, r.Bottom - 17 * k);
            var level = on ? e.Driver?.Level : null;
            const int n = 11;
            for (var i = 0; i < n; i++) {
                var y = r.Bottom - 36 * k - i * (r.Height - 50 * k) / (n - 1);
                double lit = level != null ? (level.Value * n > i ? 1 : 0) : on ? Math.Max(0, 1 - Math.Abs(1 - y / ActualHeight - e.At.Y) * 6) : 0;
                d.DrawEllipse(lit > 0 ? Look.B(Look.Meter((double)i / n), 0.35 + 0.65 * lit) : Look.B(Look.Dot), null, new Point(r.X + r.Width / 2, y), (2 + lit) * k, (2 + lit) * k);
            }
        }
    }
}
