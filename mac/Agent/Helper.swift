import AppKit

/// Starts the second process when you use one of the visible apps, and ends it when you use none.
final class Helper {
    private var process: Process?
    private var wanted = false
    private var falls: [Date] = []

    func apply(_ config: Config) {
        wanted = config.needsParts
        if wanted {
            start()
        } else {
            stop()
            // Left behind by a copy that did not end the normal way.
            if process == nil && AppleDock.isHidden { AppleDock.restore() }
        }
    }

    /// Started directly and not through macOS, so the Accessibility permission you gave to Gimbal also counts here.
    private func start() {
        guard process == nil else { return }
        let new = Process()
        new.executableURL = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/Gimbal Parts.app/Contents/MacOS/Gimbal Parts")
        new.standardInput = FileHandle.nullDevice
        new.standardOutput = FileHandle.nullDevice
        new.standardError = FileHandle.nullDevice
        new.terminationHandler = { [weak self] ended in
            DispatchQueue.main.async { self?.ended(ended) }
        }
        do {
            try new.run()
            process = new
        } catch {
            NSLog("Gimbal could not start its apps: \(error.localizedDescription)")
        }
    }

    private func ended(_ old: Process) {
        guard process === old else { return }
        process = nil
        guard wanted else {
            if AppleDock.isHidden { AppleDock.restore() }
            return
        }
        falls = falls.filter { Date().timeIntervalSince($0) < 120 } + [Date()]
        guard falls.count <= 3 else {
            NSLog("Gimbal's apps stopped \(falls.count) times in a row, so they stay off until you change a setting.")
            falls = []
            if AppleDock.isHidden { AppleDock.restore() }
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            if self?.wanted == true { self?.start() }
        }
    }

    func stop() {
        wanted = false
        process?.terminate()
    }
}
