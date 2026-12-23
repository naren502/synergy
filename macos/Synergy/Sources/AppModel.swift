import AppKit
import Combine
import Foundation

@MainActor
final class AppModel: ObservableObject {
    @Published var settings: AppSettings
    @Published var page: SettingsPage = .screenLayout
    @Published var logText: String = ""
    @Published var statusText: String = "Ready"
    @Published var isRunning = false
    @Published var accessibility: PermissionState = .unknown
    @Published var inputMonitoring: PermissionState = .unknown
    @Published var postEvents: PermissionState = .unknown
    @Published var logSearch: String = ""
    @Published var newComputerName: String = ""
    @Published var newComputerAddress: String = ""

    private var logCore: CoreProcess?
    private let settingsURL: URL

    init() {
        let name = Host.current().localizedName ?? ProcessInfo.processInfo.hostName
        settingsURL = BundlePaths.supportDirectory.appendingPathComponent("settings.json")
        if let data = try? Data(contentsOf: settingsURL),
           let saved = try? JSONDecoder().decode(AppSettings.self, from: data) {
            settings = saved
        } else {
            settings = .fresh(localName: ConfigWriter.sanitize(name))
        }
        logCore = CoreProcess { [weak self] chunk in
            self?.appendLog(chunk)
        }
        refreshPermissions()
        if !settings.paused {
            // Stay ready. Sharing starts when the user resumes, matching a first launch.
        }
        statusText = settings.paused ? "Paused" : "Ready"
    }

    var localComputer: Computer? {
        settings.computers.first(where: { $0.isLocal })
    }

    var filteredLog: String {
        let query = logSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return logText }
        return logText
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { $0.localizedCaseInsensitiveContains(query) }
            .joined(separator: "\n")
    }

    func refreshPermissions() {
        accessibility = Permissions.accessibility()
        inputMonitoring = Permissions.inputMonitoring()
        postEvents = Permissions.postEvents()
    }

    func requestPermissions() {
        Permissions.requestAccessibility()
        Permissions.requestInputMonitoring()
        Permissions.requestPostEvents()
        refreshPermissions()
    }

    func openPrivacyPane(_ pane: String) {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!
        NSWorkspace.shared.open(url)
    }

    func save() {
        if let data = try? JSONEncoder().encode(settings) {
            try? data.write(to: settingsURL, options: .atomic)
        }
    }

    func makePrimary(_ id: UUID) {
        settings.primaryID = id
        settings.role = (localComputer?.id == id) ? .primary : .secondary
        save()
        appendLog("Primary computer is now \(name(for: id)).\n")
    }

    func addComputer(name: String, address: String) {
        let cleaned = ConfigWriter.sanitize(name)
        guard !cleaned.isEmpty else { return }
        let anchor = settings.computers.max(by: { ($0.x + $0.width) < ($1.x + $1.width) })
        let computer = Computer(
            name: cleaned,
            address: address.trimmingCharacters(in: .whitespacesAndNewlines),
            x: (anchor?.x ?? 280) + (anchor?.width ?? 220) + 24,
            y: anchor?.y ?? 160
        )
        settings.computers.append(computer)
        save()
        page = .screenLayout
        newComputerName = ""
        newComputerAddress = ""
    }

    func removeComputer(_ id: UUID) {
        guard let computer = settings.computers.first(where: { $0.id == id }), !computer.isLocal else { return }
        settings.computers.removeAll { $0.id == id }
        if settings.primaryID == id {
            settings.primaryID = localComputer?.id
            settings.role = .primary
        }
        save()
    }

    func moveComputer(_ id: UUID, to point: CGPoint) {
        guard let index = settings.computers.firstIndex(where: { $0.id == id }) else { return }
        settings.computers[index].x = point.x
        settings.computers[index].y = point.y
    }

    func resizeComputer(_ id: UUID, width: Double, height: Double) {
        guard let index = settings.computers.firstIndex(where: { $0.id == id }) else { return }
        settings.computers[index].width = max(140, width)
        settings.computers[index].height = max(90, height)
    }

    func snapComputer(_ id: UUID) {
        guard let index = settings.computers.firstIndex(where: { $0.id == id }) else { return }
        var moving = settings.computers[index]
        for other in settings.computers where other.id != id {
            if abs((moving.x + moving.width) - other.x) < 28 { moving.x = other.x - moving.width }
            if abs((other.x + other.width) - moving.x) < 28 { moving.x = other.x + other.width }
            if abs((moving.y + moving.height) - other.y) < 28 { moving.y = other.y - moving.height }
            if abs((other.y + other.height) - moving.y) < 28 { moving.y = other.y + other.height }
        }
        settings.computers[index] = moving
        save()
    }

    func togglePause() {
        if settings.paused || !isRunning {
            settings.paused = false
            save()
            startSharing()
        } else {
            settings.paused = true
            save()
            stopSharing()
            statusText = "Paused"
        }
    }

    func startSharing() {
        refreshPermissions()
        guard Permissions.allGranted else {
            statusText = "Permission needed"
            appendLog("Grant Accessibility, Input Monitoring, and event posting before sharing.\n")
            page = .troubleshooting
            return
        }
        guard let local = localComputer else { return }
        do {
            if settings.role == .primary {
                let config = ConfigWriter.synergyConfig(settings: settings)
                let configURL = BundlePaths.supportDirectory.appendingPathComponent("synergy.conf")
                try config.write(to: configURL, atomically: true, encoding: .utf8)
                var args = ["-f", "--no-tray", "--debug", settings.logLevel, "--name", local.name, "-c", configURL.path, "--address", ":\(settings.port)"]
                if settings.encryption { args.append("--enable-crypto") }
                try logCore?.start(executable: BundlePaths.core("synergys"), arguments: args)
                statusText = "Sharing from this Mac"
            } else {
                let host = settings.serverAddress.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !host.isEmpty else {
                    statusText = "Add the primary computer's address"
                    page = .addComputers
                    return
                }
                var args = ["-f", "--no-tray", "--debug", settings.logLevel, "--name", local.name, "\(host):\(settings.port)"]
                if settings.encryption { args.append("--enable-crypto") }
                try logCore?.start(executable: BundlePaths.core("synergyc"), arguments: args)
                statusText = "Connected to \(host)"
            }
            isRunning = true
            settings.paused = false
            save()
        } catch {
            isRunning = false
            statusText = "Couldn't start"
            appendLog("Couldn't start the core: \(error.localizedDescription)\n")
        }
    }

    func stopSharing() {
        logCore?.stop()
        isRunning = false
    }

    func restartSharing() {
        stopSharing()
        if !settings.paused {
            startSharing()
        }
    }

    func appendLog(_ chunk: String) {
        logText += chunk
        if logText.count > 200_000 {
            logText = String(logText.suffix(160_000))
        }
    }

    func name(for id: UUID) -> String {
        settings.computers.first(where: { $0.id == id })?.name ?? "computer"
    }
}
