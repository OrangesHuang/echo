import SwiftUI
import HookProtocol

struct SettingsView: View {
    @State private var dynamicIslandEnabled = DynamicIslandPreferences.isEnabled
    @State private var selectedScreenID: String? = DynamicIslandPreferences.selectedScreenID
    @State private var screenVersion: Int = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerSection
                generalSection
                displaySection
                toolsSection
                statusSection
                aboutSection
            }
            .padding(20)
        }
        .frame(width: 440, height: 520)
        .onReceive(NotificationCenter.default.publisher(
            for: NSApplication.didChangeScreenParametersNotification)) { _ in
            screenVersion &+= 1
        }
    }

    private var headerSection: some View {
        HStack(spacing: 12) {
            Image(systemName: "circle.dashed")
                .font(.system(size: 32))
                .foregroundColor(.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text("Echo").font(.title2).bold()
                Text("Qoder CLI hook visualizer").font(.caption).foregroundColor(.secondary)
            }
            Spacer()
        }
    }

    private var generalSection: some View {
        GroupBox(label: Label("General", systemImage: "gear")) {
            VStack(alignment: .leading, spacing: 8) {
                Toggle("Enable Dynamic Island Halo", isOn: Binding(
                    get: { dynamicIslandEnabled },
                    set: { newVal in
                        dynamicIslandEnabled = newVal
                        if newVal {
                            DynamicIslandController.shared.start()
                        } else {
                            DynamicIslandController.shared.stop()
                        }
                    }
                ))
                .toggleStyle(.switch)
            }
            .padding(.vertical, 4)
        }
    }

    private var displaySection: some View {
        _ = screenVersion
        return GroupBox(label: Label("Display", systemImage: "display")) {
            VStack(alignment: .leading, spacing: 8) {
                Picker("Target Display:", selection: Binding(
                    get: { selectedScreenID ?? "" },
                    set: { newVal in
                        let val = newVal.isEmpty ? nil : newVal
                        selectedScreenID = val
                        DynamicIslandPreferences.selectedScreenID = val
                        DynamicIslandController.shared.refreshScreen()
                    }
                )) {
                    Text("Auto (Main Display)").tag("")
                    ForEach(NSScreen.screens, id: \.stableID) { screen in
                        Text("\(screen.displayName) - \(screen.resolutionString)")
                            .tag(screen.stableID)
                    }
                }
                .pickerStyle(.menu)
            }
            .padding(.vertical, 4)
        }
    }

    private var toolsSection: some View {
        GroupBox(label: Label("Terminal Tools", systemImage: "terminal")) {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(ToolHookManager.tools, id: \.id) { tool in
                    HStack {
                        Toggle(tool.displayName, isOn: Binding(
                            get: { ToolHookManager.isEnabled(tool) },
                            set: { ToolHookManager.setEnabled(tool, $0) }
                        ))
                        .toggleStyle(.switch)

                        Spacer()

                        Text(ToolHookManager.hooksInstalled(for: tool) ? "Installed" : "Not installed")
                            .font(.caption)
                            .foregroundColor(ToolHookManager.hooksInstalled(for: tool) ? .green : .secondary)
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var statusSection: some View {
        GroupBox(label: Label("Status", systemImage: "info.circle")) {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(ToolHookManager.tools, id: \.id) { tool in
                    statusRow("\(tool.displayName) Hook",
                              ToolHookManager.hooksInstalled(for: tool) ? "Active" : "Inactive",
                              color: ToolHookManager.hooksInstalled(for: tool) ? .green : .red)
                }

                let socketExists = FileManager.default.fileExists(atPath: HookProtocol.socketPath)
                statusRow("Socket", socketExists ? "Listening" : "Not listening",
                          color: socketExists ? .green : .red)

                let sessionCount = SessionStore.shared.activeSessions.count
                statusRow("Active Sessions", "\(sessionCount)", color: sessionCount > 0 ? .green : .secondary)

                if let primary = SessionStore.shared.primarySession {
                    statusRow("Current Project", primary.projectName, color: .secondary)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var aboutSection: some View {
        GroupBox(label: Label("About", systemImage: "questionmark.circle")) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Echo v0.1.0").font(.caption).bold()
                Text("macOS menu bar app for Qoder CLI hook visualization.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.vertical, 4)
        }
    }

    private func statusRow(_ label: String, _ value: String, color: Color) -> some View {
        HStack {
            Text(label).font(.caption).foregroundColor(.secondary)
            Spacer()
            Text(value).font(.caption).foregroundColor(color)
        }
    }
}
