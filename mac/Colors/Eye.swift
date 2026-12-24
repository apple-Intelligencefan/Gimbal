import AVFoundation

/// Reads the color of what is in front of the camera. It only takes a few hundred dots out of the middle of a picture.
/// No picture is shown, kept or sent.
final class Eye: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let session = AVCaptureSession()
    private let line = DispatchQueue(label: "local.gimbal.colors.eye", qos: .userInitiated)
    private var device: AVCaptureDevice?
    private var last = 0.0
    /// Comes on the main thread, about fifteen times a second.
    var onPatch: ((Patch) -> Void)?
    private(set) var steady = false

    /// The one above the screen. An iPhone nearby also counts as a camera, but holding things up to that is not the idea.
    static var camera: AVCaptureDevice? {
        let found = AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera], mediaType: .video, position: .unspecified).devices
        return found.first { isBuiltIn($0) } ?? found.first ?? AVCaptureDevice.default(for: .video)
    }

    static func isBuiltIn(_ camera: AVCaptureDevice?) -> Bool { camera?.transportType == 0x626C_746E }

    func start(failed: @escaping () -> Void) {
        line.async { [weak self] in
            guard let self = self else { return }
            if self.device == nil, !self.connect() {
                DispatchQueue.main.async(execute: failed)
                return
            }
            self.set(free: true)
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    func stop() {
        line.async { [weak self] in
            guard let self = self, self.session.isRunning else { return }
            self.session.stopRunning()
        }
    }

    /// From here on the camera keeps its settings, so a dark red does not turn into a light one. Not every camera can.
    func hold() { line.async { [weak self] in self?.set(free: false) } }

    private func connect() -> Bool {
        guard let camera = Eye.camera, let input = try? AVCaptureDeviceInput(device: camera) else { return false }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        if session.canSetSessionPreset(.vga640x480) { session.sessionPreset = .vga640x480 }
        guard session.canAddInput(input) else { return false }
        session.addInput(input)
        let output = AVCaptureVideoDataOutput()
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: line)
        guard session.canAddOutput(output) else { return false }
        session.addOutput(output)
        device = camera
        return true
    }

    private func set(free: Bool) {
        guard let device = device, (try? device.lockForConfiguration()) != nil else { return }
        defer { device.unlockForConfiguration() }
        let light: AVCaptureDevice.ExposureMode = free ? .continuousAutoExposure : .locked
        let shade: AVCaptureDevice.WhiteBalanceMode = free ? .continuousAutoWhiteBalance : .locked
        let can = device.isExposureModeSupported(light)
        if can { device.exposureMode = light }
        if device.isWhiteBalanceModeSupported(shade) { device.whiteBalanceMode = shade }
        let now = can && !free
        DispatchQueue.main.async { [weak self] in self?.steady = now }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        let time = CMSampleBufferGetPresentationTimeStamp(sample).seconds
        guard time - last > 1.0 / 16, let picture = CMSampleBufferGetImageBuffer(sample) else { return }
        last = time
        guard let patch = Eye.read(picture) else { return }
        DispatchQueue.main.async { [weak self] in self?.onPatch?(patch) }
    }

    /// The middle of the picture in 12 by 9 pieces, with 16 dots out of each.
    private static func read(_ picture: CVPixelBuffer) -> Patch? {
        CVPixelBufferLockBaseAddress(picture, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(picture, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(picture) else { return nil }
        let bytes = base.assumingMemoryBound(to: UInt8.self)
        let width = CVPixelBufferGetWidth(picture), height = CVPixelBufferGetHeight(picture), row = CVPixelBufferGetBytesPerRow(picture)
        guard width > 100, height > 100 else { return nil }
        let left = width * 3 / 10, top = height * 3 / 10, wide = width * 4 / 10 / 12, high = height * 4 / 10 / 9
        var pieces: [Tint] = []
        pieces.reserveCapacity(108)
        for r in 0..<9 {
            for c in 0..<12 {
                var red = 0, green = 0, blue = 0
                for y in 0..<4 {
                    for x in 0..<4 {
                        let at = (top + r * high + y * high / 4) * row + (left + c * wide + x * wide / 4) * 4
                        blue += Int(bytes[at])
                        green += Int(bytes[at + 1])
                        red += Int(bytes[at + 2])
                    }
                }
                pieces.append(Tint(r: Double(red) / 4080, g: Double(green) / 4080, b: Double(blue) / 4080))
            }
        }
        return Patch(pieces)
    }
}
