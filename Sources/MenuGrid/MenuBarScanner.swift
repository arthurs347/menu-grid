import AppKit
import ApplicationServices

/// Finds other apps' menu bar icons through the Accessibility API.
enum MenuBarScanner {
    private static let extrasMenuBarAttribute = "AXExtrasMenuBar"

    /// Returns every menu bar icon of every running app (except MenuGrid), sorted left to right.
    static func scan() -> [MenuBarItem] {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        var items: [MenuBarItem] = []
        var usedIDs = Set<String>()

        for app in NSWorkspace.shared.runningApplications {
            let pid = app.processIdentifier
            guard pid != ownPID, pid > 0 else { continue }

            let axApp = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(axApp, 0.25)
            guard let extrasBar = element(axApp, extrasMenuBarAttribute) else { continue }

            let children = elements(extrasBar, kAXChildrenAttribute)
            let appName = app.localizedName ?? app.bundleIdentifier ?? "pid \(pid)"
            let appKey = app.bundleIdentifier ?? appName

            for (index, child) in children.enumerated() {
                guard let position = point(child, kAXPositionAttribute),
                      let size = size(child, kAXSizeAttribute),
                      size.width > 0, size.height > 0 else { continue }

                let identifier = string(child, kAXIdentifierAttribute)
                let title = string(child, kAXDescriptionAttribute)
                    ?? string(child, kAXTitleAttribute)
                    ?? string(child, kAXHelpAttribute)

                var id = "\(appKey)#\(identifier ?? title ?? "item\(index)")"
                if usedIDs.contains(id) { id += "#\(index)" }
                usedIDs.insert(id)

                items.append(MenuBarItem(
                    id: id,
                    pid: pid,
                    bundleID: app.bundleIdentifier,
                    appName: appName,
                    title: title,
                    frame: CGRect(origin: position, size: size),
                    element: child
                ))
            }
        }

        return items.sorted { $0.frame.minX < $1.frame.minX }
    }

    // MARK: - Accessibility helpers

    private static func copyValue(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value
    }

    private static func element(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        guard let value = copyValue(element, attribute),
              CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private static func elements(_ element: AXUIElement, _ attribute: String) -> [AXUIElement] {
        guard let value = copyValue(element, attribute) else { return [] }
        return (value as? [AXUIElement]) ?? []
    }

    private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        guard let value = copyValue(element, attribute) as? String, !value.isEmpty else { return nil }
        return value
    }

    private static func point(_ element: AXUIElement, _ attribute: String) -> CGPoint? {
        guard let value = copyValue(element, attribute),
              CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        guard AXValueGetValue(value as! AXValue, .cgPoint, &point) else { return nil }
        return point
    }

    private static func size(_ element: AXUIElement, _ attribute: String) -> CGSize? {
        guard let value = copyValue(element, attribute),
              CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var size = CGSize.zero
        guard AXValueGetValue(value as! AXValue, .cgSize, &size) else { return nil }
        return size
    }
}
