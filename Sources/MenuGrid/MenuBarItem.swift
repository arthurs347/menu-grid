import AppKit
import ApplicationServices

/// One menu bar icon ("status item" / "menu extra") that belongs to another app.
struct MenuBarItem: Identifiable, @unchecked Sendable {
    /// Stable key built from the owning app and the item's accessibility identity.
    let id: String
    let pid: pid_t
    let bundleID: String?
    let appName: String
    let title: String?
    /// Frame in global screen coordinates with the origin at the top-left of the
    /// primary display. This is the space used by the Accessibility API and CGEvent.
    let frame: CGRect
    let element: AXUIElement

    var displayName: String {
        if let title, !title.isEmpty, title != appName {
            return "\(appName): \(title)"
        }
        return appName
    }

    var center: CGPoint { CGPoint(x: frame.midX, y: frame.midY) }

    var appIcon: NSImage? { NSRunningApplication(processIdentifier: pid)?.icon }
}

/// An image of a menu bar icon captured from the screen.
struct CapturedIcon {
    let image: NSImage
    /// True when the icon is drawn in light colors (for a dark menu bar), so the grid
    /// should put it on a dark tile to keep it readable.
    let isLight: Bool
}
