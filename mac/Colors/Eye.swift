import AVFoundation

/// Reads the color of what is in front of the camera. It only takes a few thousand dots out of every picture.
/// No picture is shown, kept or sent.
final class Eye: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let session = AVCaptureSession()
    private let line = DispatchQueue(label: "local.gimbal.colors.eye", qos: .userInitiated)
    private var device: AVCaptureDevice?
    private var last = 0.0
    /// Comes on the main thread, about fifteen times a second.
    var onShot: ((Shot) -> Void)?

    /// The one above the screen. An iPhone nearby also counts as a camera, but holding things up to that is not the idea.
    static var camera: AVCaptureDevice? {
        let found = AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera], mediaType: .video, position: .unspecified).devices
        return found.first { isBuiltIn($0) } ?? found.first ?? AVCaptureDevice.default(for: .video)
    }

    static func isBuiltIn(_ camera: AVCaptureDevice?) -> Bool {
        guard let camera = camera else { return false }
        return Crown.ownCamera(transport: camera.transportType, name: camera.localizedName, model: camera.modelID)
    }

    func start(failed: @escaping () -> Void) {
        line.async { [weak self] in
            guard let self = self else { return }
            if self.device == nil, !self.connect() {
                DispatchQueue.main.async(execute: failed)
                return
            }
            self.free()
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    func stop() {
        line.async { [weak self] in
            guard let self = self, self.session.isRunning else { return }
            self.session.stopRunning()
        }
    }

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

    /// The camera may adjust itself as much as it likes: the paper in the picture changes just as much.
    private func free() {
        guard let device = device, (try? device.lockForConfiguration()) != nil else { return }
        defer { device.unlockForConfiguration() }
        if device.isExposureModeSupported(.continuousAutoExposure) { device.exposureMode = .continuousAutoExposure }
        if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) { device.whiteBalanceMode = .continuousAutoWhiteBalance }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        let time = CMSampleBufferGetPresentationTimeStamp(sample).seconds
        guard time - last > 1.0 / 16, let picture = CMSampleBufferGetImageBuffer(sample) else { return }
        last = time
        guard let shot = Eye.read(picture) else { return }
        DispatchQueue.main.async { [weak self] in self?.onShot?(shot) }
    }

    /// The picture in 16 by 12 pieces, with 25 dots out of each.
    private static func read(_ picture: CVPixelBuffer) -> Shot? {
        CVPixelBufferLockBaseAddress(picture, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(picture, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(picture) else { return nil }
        let bytes = base.assumingMemoryBound(to: UInt8.self)
        let width = CVPixelBufferGetWidth(picture), height = CVPixelBufferGetHeight(picture), row = CVPixelBufferGetBytesPerRow(picture)
        guard width > 100, height > 100 else { return nil }
        return Shot { c, r in
            var red = 0, green = 0, blue = 0
            for y in 0..<5 {
                let line = ((r * 5 + y) * 2 + 1) * height / (Shot.high * 10) * row
                for x in 0..<5 {
                    let at = line + ((c * 5 + x) * 2 + 1) * width / (Shot.wide * 10) * 4
                    blue += Int(bytes[at])
                    green += Int(bytes[at + 1])
                    red += Int(bytes[at + 2])
                }
            }
            return Tint(r: Double(red) / 6375, g: Double(green) / 6375, b: Double(blue) / 6375)
        }
    }
}
