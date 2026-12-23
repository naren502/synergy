import Foundation

final class CoreProcess {
    private var process: Process?
    private let logHandler: (String) -> Void

    init(logHandler: @escaping (String) -> Void) {
        self.logHandler = logHandler
    }

    var isRunning: Bool {
        process?.isRunning ?? false
    }

    func start(executable: URL, arguments: [String]) throws {
        stop()
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
            DispatchQueue.main.async {
                self?.logHandler(text)
            }
        }
        process.terminationHandler = { [weak self] finished in
            DispatchQueue.main.async {
                self?.logHandler("Core exited with status \(finished.terminationStatus)\n")
            }
        }
        try process.run()
        self.process = process
    }

    func stop() {
        process?.terminate()
        process = nil
    }
}

enum BundlePaths {
    static var macOSDirectory: URL {
        Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS", isDirectory: true)
    }

    static func core(_ name: String) -> URL {
        let bundled = macOSDirectory.appendingPathComponent(name)
        if FileManager.default.isExecutableFile(atPath: bundled.path) {
            return bundled
        }
        return URL(fileURLWithPath: name)
    }

    static var supportDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("Synergy", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}
