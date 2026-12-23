import Foundation

enum SettingsPage: String, CaseIterable, Identifiable, Hashable {
    case screenLayout
    case keyboardMouse
    case copyPaste
    case license
    case yourComputers
    case addComputers
    case general
    case network
    case security
    case miscellaneous
    case troubleshooting
    case log

    var id: String { rawValue }

    var title: String {
        switch self {
        case .screenLayout: return "Screen layout"
        case .keyboardMouse: return "Keyboard & mouse"
        case .copyPaste: return "Copy & paste"
        case .license: return "License"
        case .yourComputers: return "Your computers"
        case .addComputers: return "Add computers"
        case .general: return "General"
        case .network: return "Network"
        case .security: return "Security"
        case .miscellaneous: return "Miscellaneous"
        case .troubleshooting: return "Troubleshooting"
        case .log: return "Log"
        }
    }

    var section: String {
        switch self {
        case .screenLayout, .keyboardMouse, .copyPaste, .license:
            return "Setup"
        case .yourComputers, .addComputers:
            return "Connections"
        case .general, .network, .security, .miscellaneous, .troubleshooting, .log:
            return "Advanced"
        }
    }
}

struct Computer: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var address: String
    var isLocal: Bool
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    init(
        id: UUID = UUID(),
        name: String,
        address: String = "",
        isLocal: Bool = false,
        x: Double,
        y: Double,
        width: Double = 220,
        height: Double = 140
    ) {
        self.id = id
        self.name = name
        self.address = address
        self.isLocal = isLocal
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

enum ShareRole: String, Codable {
    case primary
    case secondary
}

struct AppSettings: Codable, Equatable {
    var role: ShareRole
    var primaryID: UUID?
    var computers: [Computer]
    var serverAddress: String
    var port: Int
    var clipboardSharing: Bool
    var clipboardLimitKB: Int
    var relativeMouseMoves: Bool
    var screenSaverSync: Bool
    var encryption: Bool
    var logLevel: String
    var appearance: String
    var paused: Bool
    var discoverable: Bool

    static func fresh(localName: String) -> AppSettings {
        let local = Computer(name: localName, isLocal: true, x: 280, y: 160)
        return AppSettings(
            role: .primary,
            primaryID: local.id,
            computers: [local],
            serverAddress: "",
            port: 24800,
            clipboardSharing: true,
            clipboardLimitKB: 3072,
            relativeMouseMoves: false,
            screenSaverSync: true,
            encryption: true,
            logLevel: "INFO",
            appearance: "system",
            paused: false,
            discoverable: true
        )
    }
}

enum PermissionState: String {
    case granted
    case missing
    case unknown
}
