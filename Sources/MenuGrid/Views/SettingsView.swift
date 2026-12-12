import SwiftUI

/// Lets the user pick which menu bar icons are stored in the grid.
struct SettingsView: View {
    @ObservedObject var state: AppState
    let controller: AppController
    @State private var launchAtLogin = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            permissionsSection
            Divider()
            iconsSection
            Divider()
            optionsSection
        }
        .padding(18)
        .frame(minWidth: 480, minHeight: 520)
        .onAppear { launchAtLogin = controller.launchAtLogin }
    }

    private var permissionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Permissions").font(.headline)
            PermissionRow(
                title: "Accessibility",
                detail: "Required. Finds, opens and moves other apps' menu bar icons.",
                granted: state.hasAccessibility,
                action: {
                    Permissions.requestAccessibility()
                    Permissions.openPrivacyPane("Privacy_Accessibility")
                }
            )
            PermissionRow(
                title: "Screen Recording",
                detail: "Optional. Shows the real icons in the grid instead of app icons. macOS may need MenuGrid to be reopened after you turn it on.",
                granted: state.hasScreenRecording,
                action: { Permissions.requestScreenRecording() }
            )
        }
    }

    private var iconsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Menu bar icons").font(.headline)
                Spacer()
                Button(state.isRevealed ? "Hide Stored Icons" : "Show Stored Icons") {
                    controller.setRevealed(!state.isRevealed)
                }
                .controlSize(.small)
                Button("Refresh") {
                    Task { await controller.syncFromMenuBar(captureImages: true) }
                }
                .controlSize(.small)
            }
            Text("Turn an icon on to keep it in the grid and hide it from the menu bar. You can also hold ⌘ and drag icons across the MenuGrid divider yourself while stored icons are shown.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let message = state.message {
                HStack(alignment: .top) {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("Dismiss") { state.message = nil }
                        .controlSize(.mini)
                }
            }

            if state.allItems.isEmpty {
                Text(state.hasAccessibility ? "No menu bar icons found yet. Click Refresh." : "Grant Accessibility access to see your menu bar icons.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                List(state.allItems) { item in
                    HStack(spacing: 10) {
                        ItemIconView(item: item, icon: state.icons[item.id])
                            .frame(width: 30, height: 20)
                            .padding(3)
                            .background(
                                RoundedRectangle(cornerRadius: 5)
                                    .fill(state.icons[item.id]?.isLight == true ? Color.black.opacity(0.75) : Color.clear)
                            )
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.appName)
                            if let title = item.title, title != item.appName {
                                Text(title)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        Spacer()
                        if state.busyItemID == item.id {
                            ProgressView().controlSize(.small)
                        }
                        Toggle("Store in grid", isOn: Binding(
                            get: { state.isStored(item) },
                            set: { controller.setStored(item, stored: $0) }
                        ))
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .disabled(state.busyItemID != nil || !state.hasAccessibility)
                        .help("Store in grid")
                    }
                    .padding(.vertical, 2)
                }
                .listStyle(.inset(alternatesRowBackgrounds: true))
                .frame(minHeight: 220)
            }
        }
    }

    private var optionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Options").font(.headline)
            Stepper("Grid columns: \(state.columns)", value: $state.columns, in: 3...8)
            Toggle("Launch MenuGrid at login", isOn: Binding(
                get: { launchAtLogin },
                set: { newValue in
                    controller.setLaunchAtLogin(newValue)
                    launchAtLogin = controller.launchAtLogin
                }
            ))
        }
    }
}

private struct PermissionRow: View {
    let title: String
    let detail: String
    let granted: Bool
    let action: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: granted ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(granted ? Color.green : Color.red)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if !granted {
                Button("Grant…", action: action)
                    .controlSize(.small)
            }
        }
    }
}
