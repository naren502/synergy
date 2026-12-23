import ApplicationServices
import CoreGraphics
import Foundation

enum Permissions {
    static func accessibility() -> PermissionState {
        AXIsProcessTrusted() ? .granted : .missing
    }

    static func inputMonitoring() -> PermissionState {
        CGPreflightListenEventAccess() ? .granted : .missing
    }

    static func postEvents() -> PermissionState {
        CGPreflightPostEventAccess() ? .granted : .missing
    }

    static func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    static func requestInputMonitoring() {
        _ = CGRequestListenEventAccess()
    }

    static func requestPostEvents() {
        _ = CGRequestPostEventAccess()
    }

    static var allGranted: Bool {
        accessibility() == .granted && inputMonitoring() == .granted && postEvents() == .granted
    }
}
