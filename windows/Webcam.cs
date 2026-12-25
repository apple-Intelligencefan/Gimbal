using System;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Windows.Foundation;
using Windows.Graphics.Imaging;
using Windows.Media.Capture;
using Windows.Media.Capture.Frames;
using Windows.Media.MediaProperties;
using Windows.Storage.Streams;

namespace Gimbal {
    /// <summary>Reads colors from the webcam. No picture is shown, kept or sent.</summary>
    sealed class Webcam {
        MediaCapture capture;
        MediaFrameReader reader;
        volatile bool over, busy;
        int last;
        readonly object gate = new object();
        /// <summary>Both come on the window thread.</summary>
        public Action<Shot> Seen;
        /// <summary>True when Windows does not allow the camera, false when there is none that works.</summary>
        public Action<bool> Failed;

        static void Till(IAsyncInfo op, int ms = 9000) {
            var from = Environment.TickCount;
            while (op.Status == AsyncStatus.Started) {
                if (unchecked(Environment.TickCount - from) > ms) { op.Cancel(); throw new TimeoutException(); }
                Thread.Sleep(5);
            }
            if (op.Status == AsyncStatus.Error) throw op.ErrorCode;
            if (op.Status == AsyncStatus.Canceled) throw new TimeoutException();
        }
        static T Wait<T>(IAsyncOperation<T> op) { Till(op); return op.GetResults(); }
        static void Wait(IAsyncAction op) { Till(op); op.GetResults(); }

        public void Start() => Task.Run(() => {
            try { lock (gate) Open(); } catch (Exception e) {
                Log.Say("Webcam: " + e.Message);
                Stop();
                var no = e is UnauthorizedAccessException || e.HResult == unchecked((int)0x80070005);
                Ui.Do(() => Failed?.Invoke(no));
            }
        });

        /// <summary>The one above the screen comes first. The one on the back of a tablet and a made-up camera come last.</summary>
        static int Rank(MediaFrameSourceGroup group, MediaFrameSourceInfo info) {
            var name = (group.DisplayName ?? "").ToLowerInvariant();
            var rank = name.Contains("virtual") || name.Contains("obs") ? 5 : 0;
            var side = info.DeviceInformation?.EnclosureLocation?.Panel;
            if (side == Windows.Devices.Enumeration.Panel.Front) rank -= 2;
            if (side == Windows.Devices.Enumeration.Panel.Back) rank += 3;
            return rank;
        }

        void Open() {
            if (over) return;
            // A camera for face recognition sees heat and no color.
            var found = Wait(MediaFrameSourceGroup.FindAllAsync())
                .Select(g => (group: g, info: g.SourceInfos.FirstOrDefault(i => i.SourceKind == MediaFrameSourceKind.Color && (i.MediaStreamType == MediaStreamType.VideoPreview || i.MediaStreamType == MediaStreamType.VideoRecord))))
                .Where(x => x.info != null).OrderBy(x => Rank(x.group, x.info)).ToList();
            if (found.Count == 0) throw new InvalidOperationException("no camera");
            Exception wrong = null;
            foreach (var (group, info) in found) {
                try { Use(group, info); return; } catch (UnauthorizedAccessException) { throw; } catch (Exception e) { wrong = e; Close(); }
            }
            throw wrong;
        }

        void Use(MediaFrameSourceGroup group, MediaFrameSourceInfo info) {
            capture = new MediaCapture();
            Wait(capture.InitializeAsync(new MediaCaptureInitializationSettings {
                SourceGroup = group, SharingMode = MediaCaptureSharingMode.ExclusiveControl, MemoryPreference = MediaCaptureMemoryPreference.Cpu, StreamingCaptureMode = StreamingCaptureMode.Video,
            }));
            var source = capture.FrameSources[info.Id];
            var small = source.SupportedFormats.Where(f => f.VideoFormat.Width >= 320 && f.VideoFormat.Width <= 1280).OrderBy(f => Math.Abs((int)f.VideoFormat.Width - 640)).FirstOrDefault();
            try { if (small != null) Wait(source.SetFormatAsync(small)); } catch (Exception e) { Log.Say("Webcam size: " + e.Message); }
            reader = Wait(capture.CreateFrameReaderAsync(source, MediaEncodingSubtypes.Bgra8));
            reader.AcquisitionMode = MediaFrameReaderAcquisitionMode.Realtime;
            reader.FrameArrived += Arrived;
            if (Wait(reader.StartAsync()) != MediaFrameReaderStartStatus.Success) throw new InvalidOperationException("the camera does not start");
        }

        void Arrived(MediaFrameReader from, MediaFrameArrivedEventArgs e) {
            // Fifteen a second is plenty.
            if (over || busy || unchecked(Environment.TickCount - last) < 62) return;
            busy = true;
            try {
                last = Environment.TickCount;
                using (var frame = from.TryAcquireLatestFrame())
                using (var picture = frame?.VideoMediaFrame?.SoftwareBitmap) {
                    if (picture == null) return;
                    var plain = picture.BitmapPixelFormat == BitmapPixelFormat.Bgra8 ? picture : SoftwareBitmap.Convert(picture, BitmapPixelFormat.Bgra8);
                    try {
                        int w = plain.PixelWidth, h = plain.PixelHeight;
                        if (w < 100 || h < 100) return;
                        var size = (uint)(w * h * 4);
                        var room = new Windows.Storage.Streams.Buffer(size);
                        plain.CopyToBuffer(room);
                        var dots = new byte[size];
                        using (var read = DataReader.FromBuffer(room)) read.ReadBytes(dots);
                        var shot = Shot.Read(dots, w, h);
                        Ui.Do(() => { if (!over) Seen?.Invoke(shot); });
                    } finally { if (!ReferenceEquals(plain, picture)) plain.Dispose(); }
                }
            } catch (Exception x) { if (!over) Log.Say("Webcam picture: " + x.Message); } finally { busy = false; }
        }

        void Close() {
            try { if (reader != null) { reader.FrameArrived -= Arrived; Wait(reader.StopAsync()); reader.Dispose(); } } catch { }
            try { capture?.Dispose(); } catch { }
            reader = null;
            capture = null;
        }

        /// <summary>The light of the camera goes out right after this.</summary>
        public void Stop() {
            over = true;
            Task.Run(() => { lock (gate) Close(); });
        }
    }
}
