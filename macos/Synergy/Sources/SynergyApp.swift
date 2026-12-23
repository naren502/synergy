import AppKit
import SwiftUI

@main
struct SynergyApp: App {
    @StateObject private var model = AppModel()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup("Synergy") {
            ContentView(model: model)
                .preferredColorScheme(colorScheme)
                .onAppear {
                    appDelegate.model = model
                    NSApp.setActivationPolicy(.regular)
                }
        }
        .defaultSize(width: 1080, height: 700)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Synergy") {
                    NSApp.orderFrontStandardAboutPanel(options: [
                        .applicationName: "Synergy",
                        .applicationVersion: "1.8.8",
                        .credits: NSAttributedString(string: "Open-source keyboard and mouse sharing for Apple silicon Macs.")
                    ])
                }
            }
            CommandMenu("Sharing") {
                Button(model.isRunning ? "Pause" : "Resume") { model.togglePause() }
                    .keyboardShortcut("p", modifiers: [.command])
                Button("Restart") { model.restartSharing() }
                    .keyboardShortcut("r", modifiers: [.command])
                Button("Show Log") { model.page = .log }
                    .keyboardShortcut("l", modifiers: [.command])
            }
        }

        MenuBarExtra("Synergy", systemImage: model.isRunning ? "circle.grid.2x2" : "pause.circle") {
            Button("Show config") {
                NSApp.activate(ignoringOtherApps: true)
                NSApp.windows.first?.makeKeyAndOrderFront(nil)
            }
            Button(model.isRunning ? "Pause" : "Resume") { model.togglePause() }
            Button("Restart") { model.restartSharing() }
            Divider()
            Button("Exit") {
                model.stopSharing()
                NSApp.terminate(nil)
            }
        }
    }

    private var colorScheme: ColorScheme? {
        switch model.settings.appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var model: AppModel?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        model?.stopSharing()
    }
}
