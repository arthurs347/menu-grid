import SwiftUI

/// The dropdown shown when the MenuGrid icon is clicked: a grid of the stored menu bar icons.
struct GridView: View {
    @ObservedObject var state: AppState
    var onSelect: (MenuBarItem) -> Void
    var onOpenSettings: () -> Void

    private let cellWidth: CGFloat = 56

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !state.hasAccessibility {
                PermissionBanner(
                    text: "MenuGrid needs Accessibility access to find and open menu bar icons.",
                    buttonTitle: "Grant Access",
                    action: {
                        Permissions.requestAccessibility()
                        Permissions.openPrivacyPane("Privacy_Accessibility")
                    }
                )
            }

            if state.storedItems.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "square.grid.3x3")
                        .font(.system(size: 28))
                        .foregroundStyle(.secondary)
                    Text("No icons stored yet")
                        .font(.headline)
                    Text("Choose which menu bar icons to keep in this grid.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Choose Icons…", action: onOpenSettings)
                        .controlSize(.small)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            } else {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.fixed(cellWidth), spacing: 6), count: max(state.columns, 1)),
                    spacing: 6
                ) {
                    ForEach(state.storedItems) { item in
                        GridCell(item: item, icon: state.icons[item.id]) { onSelect(item) }
                    }
                }
            }

            if let message = state.message {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            HStack {
                Text("MenuGrid")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if state.hasAccessibility && !state.hasScreenRecording && !state.storedItems.isEmpty {
                    Text("· turn on Screen Recording for real icons")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                Spacer()
                Button(action: onOpenSettings) {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.borderless)
                .help("Settings")
            }
        }
        .padding(12)
        .frame(width: max(CGFloat(max(state.columns, 1)) * (cellWidth + 6) + 18, 240))
    }
}

private struct GridCell: View {
    let item: MenuBarItem
    let icon: CapturedIcon?
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                ItemIconView(item: item, icon: icon)
                    .frame(width: 36, height: 22)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 7)
                            .fill(icon?.isLight == true ? Color.black.opacity(0.75) : Color.primary.opacity(0.06))
                    )
                Text(item.appName)
                    .font(.system(size: 9))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 56)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isHovering ? Color.accentColor.opacity(0.18) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(item.displayName)
    }
}

/// Shows the captured menu bar icon, or the owning app's icon when no capture is available.
struct ItemIconView: View {
    let item: MenuBarItem
    let icon: CapturedIcon?

    var body: some View {
        if let icon {
            Image(nsImage: icon.image)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
        } else if let appIcon = item.appIcon {
            Image(nsImage: appIcon)
                .resizable()
                .aspectRatio(contentMode: .fit)
        } else {
            Image(systemName: "questionmark.square.dashed")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .foregroundStyle(.secondary)
        }
    }
}

struct PermissionBanner: View {
    let text: String
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.yellow)
            VStack(alignment: .leading, spacing: 6) {
                Text(text)
                    .font(.caption)
                    .fixedSize(horizontal: false, vertical: true)
                Button(buttonTitle, action: action)
                    .controlSize(.small)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.yellow.opacity(0.12)))
    }
}
