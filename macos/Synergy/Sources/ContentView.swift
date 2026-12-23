import SwiftUI

struct ContentView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 0) {
            controlStrip
            settingsList
            Divider()
            pageBody
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(minWidth: 980, minHeight: 640)
        .onAppear { model.refreshPermissions() }
    }

    private var controlStrip: some View {
        VStack(spacing: 14) {
            Button(action: model.togglePause) {
                Image(systemName: model.isRunning ? "pause.fill" : "play.fill")
                    .font(.title3)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.borderless)
            .help(model.isRunning ? "Pause sharing" : "Paused")
            .background(model.isRunning ? Color.clear : Color.accentColor.opacity(0.18), in: RoundedRectangle(cornerRadius: 6))

            Button {
                model.page = .log
            } label: {
                Image(systemName: "doc.text")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.borderless)
            .help("Log")

            Button {
                model.settings.appearance = model.settings.appearance == "dark" ? "light" : "dark"
                model.save()
            } label: {
                Image(systemName: model.settings.appearance == "dark" ? "sun.max" : "moon")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.borderless)
            .help("Switch appearance")

            Spacer()
            Text(model.statusText)
                .font(.caption)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(4)
                .padding(.horizontal, 6)
        }
        .padding(.vertical, 16)
        .frame(width: 96)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var settingsList: some View {
        List(selection: $model.page) {
            section("Setup", pages: [.screenLayout, .keyboardMouse, .copyPaste, .license])
            section("Connections", pages: [.yourComputers, .addComputers])
            section("Advanced", pages: [.general, .network, .security, .miscellaneous, .troubleshooting, .log])
        }
        .listStyle(.sidebar)
        .frame(width: 220)
    }

    private func section(_ title: String, pages: [SettingsPage]) -> some View {
        Section(title) {
            ForEach(pages) { page in
                Text(page.title).tag(page)
            }
        }
    }

    @ViewBuilder
    private var pageBody: some View {
        switch model.page {
        case .screenLayout:
            ScreenLayoutView(model: model)
        case .keyboardMouse:
            Form {
                Toggle("Relative mouse moves", isOn: $model.settings.relativeMouseMoves)
                Toggle("Synchronize screen saver", isOn: $model.settings.screenSaverSync)
                Text("Hotkeys and lock-to-screen stay in the configuration file for this core.")
                    .foregroundStyle(.secondary)
            }
            .padding(20)
            .onChange(of: model.settings.relativeMouseMoves) { _, _ in model.save() }
        case .copyPaste:
            Form {
                Toggle("Share the clipboard", isOn: $model.settings.clipboardSharing)
                Stepper("Clipboard size limit: \(model.settings.clipboardLimitKB) KB", value: $model.settings.clipboardLimitKB, in: 256...16384, step: 256)
                Text("The current core shares clipboard text when sharing is enabled. The size limit is stored for this app.")
                    .foregroundStyle(.secondary)
            }
            .padding(20)
            .onChange(of: model.settings.clipboardSharing) { _, _ in model.save() }
        case .license:
            VStack(alignment: .leading, spacing: 12) {
                Text("License").font(.title2.weight(.semibold))
                Text("This is the open-source Synergy build. It does not use a commercial serial key or online activation.")
                Text("License: GNU General Public License version 2.")
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(20)
        case .yourComputers:
            List(model.settings.computers) { computer in
                HStack {
                    VStack(alignment: .leading) {
                        Text(computer.name).font(.headline)
                        Text(computer.isLocal ? "This Mac" : computer.address)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if model.settings.primaryID == computer.id {
                        Text("Primary").foregroundStyle(.secondary)
                    }
                    Menu("Menu") {
                        if model.settings.primaryID != computer.id {
                            Button("Make this primary") { model.makePrimary(computer.id) }
                        }
                        if !computer.isLocal {
                            Button("Remove computer", role: .destructive) { model.removeComputer(computer.id) }
                        }
                    }
                }
            }
            .padding(8)
        case .addComputers:
            VStack(alignment: .leading, spacing: 14) {
                Text("Add computers")
                    .font(.title2.weight(.semibold))
                labeledField("Computer name", text: $model.newComputerName)
                labeledField("IP address or hostname", text: $model.newComputerAddress)
                labeledField("Primary computer address", text: $model.settings.serverAddress)
                Text("Add a computer by name and address when it does not appear on its own. On a secondary Mac, set the primary computer address here.")
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Add computer") {
                    model.addComputer(name: model.newComputerName, address: model.newComputerAddress)
                    model.save()
                }
                .buttonStyle(.borderedProminent)
                .disabled(model.newComputerName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Spacer()
            }
            .padding(20)
            .onChange(of: model.settings.serverAddress) { _, _ in model.save() }
        case .general:
            Form {
                Picker("Appearance", selection: $model.settings.appearance) {
                    Text("Match system").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
                Picker("This computer", selection: $model.settings.role) {
                    Text("Primary, shares this keyboard and mouse").tag(ShareRole.primary)
                    Text("Secondary, uses another computer").tag(ShareRole.secondary)
                }
                Button("Reset settings") {
                    let name = model.localComputer?.name ?? "mac"
                    model.settings = .fresh(localName: name)
                    model.save()
                }
            }
            .padding(20)
            .onChange(of: model.settings.appearance) { _, _ in model.save() }
            .onChange(of: model.settings.role) { _, _ in model.save() }
        case .network:
            Form {
                TextField("Port", value: $model.settings.port, format: .number)
                Text("Synergy listens on this port on the primary computer. The default is 24800.")
                    .foregroundStyle(.secondary)
            }
            .padding(20)
            .onChange(of: model.settings.port) { _, _ in model.save() }
        case .security:
            Form {
                Toggle("Encrypt connections with TLS", isOn: $model.settings.encryption)
                Text("Encryption uses the core's TLS support. Compare fingerprints from the core log when another computer asks you to trust it.")
                    .foregroundStyle(.secondary)
            }
            .padding(20)
            .onChange(of: model.settings.encryption) { _, _ in model.save() }
        case .miscellaneous:
            Form {
                Picker("Log level", selection: $model.settings.logLevel) {
                    ForEach(["FATAL", "ERROR", "WARNING", "NOTE", "INFO", "DEBUG"], id: \.self) { level in
                        Text(level).tag(level)
                    }
                }
            }
            .padding(20)
            .onChange(of: model.settings.logLevel) { _, _ in model.save() }
        case .troubleshooting:
            permissionPage
        case .log:
            logPage
        }
    }

    private func labeledField(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)
            TextField(title, text: text)
                .textFieldStyle(.roundedBorder)
                .foregroundStyle(.primary)
        }
    }

    private var permissionPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("macOS permissions").font(.title2.weight(.semibold))
            Text("Sharing stays paused until this Mac trusts Synergy for Accessibility, Input Monitoring, and event posting.")
                .foregroundStyle(.secondary)
            permissionRow("Accessibility", state: model.accessibility, pane: "Privacy_Accessibility")
            permissionRow("Input Monitoring", state: model.inputMonitoring, pane: "Privacy_ListenEvent")
            permissionRow("Event posting", state: model.postEvents, pane: "Privacy_Accessibility")
            HStack {
                Button("Ask for permissions") { model.requestPermissions() }
                    .buttonStyle(.borderedProminent)
                Button("Refresh") { model.refreshPermissions() }
            }
            Spacer()
        }
        .padding(20)
    }

    private func permissionRow(_ title: String, state: PermissionState, pane: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(state == .granted ? "Allowed" : "Needed")
                .foregroundStyle(state == .granted ? Color.green : Color.orange)
            Button("Open Settings") { model.openPrivacyPane(pane) }
        }
    }

    private var logPage: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Log").font(.title2.weight(.semibold))
                Spacer()
                TextField("Search", text: $model.logSearch)
                    .frame(width: 220)
            }
            ScrollView {
                Text(model.filteredLog.isEmpty ? "No log output yet." : model.filteredLog)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .background(Color(nsColor: .textBackgroundColor))
        }
        .padding(20)
    }
}
