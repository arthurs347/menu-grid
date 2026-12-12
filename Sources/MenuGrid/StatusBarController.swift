import AppKit

/// Owns MenuGrid's two menu bar items:
///  - the grid button, which opens the grid popover;
///  - the divider, a thin line to its left. Every icon to the left of the divider is "stored".
///
/// To hide stored icons, the divider grows very wide, which pushes everything to its left
/// off the edge of the screen. To show them again it shrinks back to a thin line.
@MainActor
final class StatusBarController: NSObject {
    static let expandedLength: CGFloat = 14
    static let collapsedLength: CGFloat = 10_000

    let mainItem: NSStatusItem
    let dividerItem: NSStatusItem
    private(set) var isCollapsed = false

    var onLeftClick: (() -> Void)?
    var onRightClick: (() -> Void)?

    override init() {
        // Status items are added right to left, so the divider ends up just left of the grid button.
        mainItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        mainItem.autosaveName = "MenuGridButton"
        dividerItem = NSStatusBar.system.statusItem(withLength: StatusBarController.expandedLength)
        dividerItem.autosaveName = "MenuGridDivider"
        super.init()

        if let button = mainItem.button {
            let image = NSImage(systemSymbolName: "square.grid.3x3.fill", accessibilityDescription: "MenuGrid")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "MenuGrid: click for your stored icons, right-click for options"
            button.target = self
            button.action = #selector(mainClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        if let button = dividerItem.button {
            button.toolTip = "MenuGrid divider: icons to the left of this line are stored in the grid"
        }
        updateDivider()
    }

    @objc private func mainClicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        let wantsMenu = event?.type == .rightMouseUp
            || event?.modifierFlags.contains(.control) == true
            || event?.modifierFlags.contains(.option) == true
        if wantsMenu {
            onRightClick?()
        } else {
            onLeftClick?()
        }
    }

    func showMenu(_ menu: NSMenu) {
        mainItem.menu = menu
        mainItem.button?.performClick(nil)
        mainItem.menu = nil
    }

    /// Shows stored icons in the menu bar again.
    func expand() {
        dividerItem.length = Self.expandedLength
        isCollapsed = false
        updateDivider()
    }

    /// Pushes stored icons off screen. Does nothing if the user dragged the divider to the
    /// right of the grid button, because that would hide the grid button too.
    func collapse() {
        guard dividerIsLeftOfButton else { return }
        dividerItem.length = Self.collapsedLength
        isCollapsed = true
        updateDivider()
    }

    var dividerIsLeftOfButton: Bool {
        guard let divider = dividerItem.button?.window?.frame,
              let button = mainItem.button?.window?.frame else { return false }
        return divider.maxX <= button.minX + 1
    }

    /// The divider's frame in global top-left coordinates (the Accessibility / CGEvent space).
    /// Only meaningful while expanded.
    var dividerFrame: CGRect? {
        guard let window = dividerItem.button?.window else { return nil }
        let frame = window.frame
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        return CGRect(x: frame.minX, y: primaryHeight - frame.maxY, width: frame.width, height: frame.height)
    }

    private func updateDivider() {
        dividerItem.button?.image = isCollapsed ? nil : Self.dividerImage
    }

    private static let dividerImage: NSImage = {
        let image = NSImage(size: NSSize(width: 4, height: 16), flipped: false) { _ in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: NSRect(x: 1, y: 0, width: 2, height: 16), xRadius: 1, yRadius: 1).fill()
            return true
        }
        image.isTemplate = true
        return image
    }()
}
