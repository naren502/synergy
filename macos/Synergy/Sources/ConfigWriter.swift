import Foundation

enum ConfigWriter {
    static func synergyConfig(settings: AppSettings) -> String {
        let computers = settings.computers
        var lines: [String] = ["section: screens"]
        for computer in computers {
            lines.append("\t\(sanitize(computer.name)):")
        }
        lines.append("end")
        lines.append("")
        lines.append("section: links")
        for computer in computers {
            lines.append("\t\(sanitize(computer.name)):")
            for (direction, neighbor) in neighbors(of: computer, in: computers) {
                lines.append("\t\t\(direction) = \(sanitize(neighbor.name))")
            }
        }
        lines.append("end")
        lines.append("")
        lines.append("section: options")
        lines.append("\trelativeMouseMoves = \(settings.relativeMouseMoves ? "true" : "false")")
        lines.append("\tscreenSaverSync = \(settings.screenSaverSync ? "true" : "false")")
        lines.append("\tclipboardSharing = \(settings.clipboardSharing ? "true" : "false")")
        lines.append("\tswitchCorners = none")
        lines.append("\tswitchCornerSize = 0")
        lines.append("end")
        lines.append("")
        return lines.joined(separator: "\n")
    }

    static func sanitize(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
        let scalars = trimmed.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }
        let cleaned = String(scalars)
        return cleaned.isEmpty ? "computer" : cleaned
    }

    private static func neighbors(of computer: Computer, in computers: [Computer]) -> [(String, Computer)] {
        var result: [(String, Computer)] = []
        for other in computers where other.id != computer.id {
            if touches(computer, other, direction: "right") { result.append(("right", other)) }
            if touches(computer, other, direction: "left") { result.append(("left", other)) }
            if touches(computer, other, direction: "down") { result.append(("down", other)) }
            if touches(computer, other, direction: "up") { result.append(("up", other)) }
        }
        return result
    }

    private static func touches(_ a: Computer, _ b: Computer, direction: String) -> Bool {
        let gap = 28.0
        switch direction {
        case "right":
            return abs((a.x + a.width) - b.x) <= gap && overlap(a.y, a.height, b.y, b.height)
        case "left":
            return abs((b.x + b.width) - a.x) <= gap && overlap(a.y, a.height, b.y, b.height)
        case "down":
            return abs((a.y + a.height) - b.y) <= gap && overlap(a.x, a.width, b.x, b.width)
        case "up":
            return abs((b.y + b.height) - a.y) <= gap && overlap(a.x, a.width, b.x, b.width)
        default:
            return false
        }
    }

    private static func overlap(_ a0: Double, _ aLen: Double, _ b0: Double, _ bLen: Double) -> Bool {
        let start = max(a0, b0)
        let end = min(a0 + aLen, b0 + bLen)
        return end - start > 12
    }
}
