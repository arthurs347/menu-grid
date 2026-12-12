import AppKit
import ApplicationServices

/// Clicks and moves other apps' menu bar icons.
@MainActor
enum MenuBarActions {
    /// Opens the item's menu, as if the user had clicked it.
    static func press(_ item: MenuBarItem) {
        let result = AXUIElementPerformAction(item.element, kAXPressAction as CFString)
        if result != .success {
            click(at: item.center)
        }
    }

    /// Posts a left click at a point in global top-left coordinates, then puts the cursor back.
    static func click(at point: CGPoint) {
        let saved = CGEvent(source: nil)?.location
        let source = CGEventSource(stateID: .combinedSessionState)
        CGEvent(mouseEventSource: source, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)?
            .post(tap: .cghidEventTap)
        CGEvent(mouseEventSource: source, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left)?
            .post(tap: .cghidEventTap)
        if let saved {
            usleep(30_000)
            CGWarpMouseCursorPosition(saved)
        }
    }

    /// Moves a menu bar icon the same way a person would: by holding Command and dragging it.
    static func commandDrag(from start: CGPoint, to end: CGPoint) async {
        let saved = CGEvent(source: nil)?.location
        let source = CGEventSource(stateID: .combinedSessionState)

        func post(_ type: CGEventType, at point: CGPoint) {
            guard let event = CGEvent(mouseEventSource: source, mouseType: type,
                                      mouseCursorPosition: point, mouseButton: .left) else { return }
            event.flags = .maskCommand
            event.post(tap: .cghidEventTap)
        }

        post(.mouseMoved, at: start)
        await pause(0.05)
        post(.leftMouseDown, at: start)
        await pause(0.15)

        let steps = 14
        for step in 1...steps {
            let t = CGFloat(step) / CGFloat(steps)
            post(.leftMouseDragged, at: CGPoint(x: start.x + (end.x - start.x) * t, y: start.y))
            await pause(0.02)
        }
        await pause(0.15)
        post(.leftMouseUp, at: end)
        await pause(0.1)

        if let saved {
            CGWarpMouseCursorPosition(saved)
        }
    }
}

/// Looks at on-screen windows to tell whether an app still has a menu or popover open.
@MainActor
enum WindowInspector {
    static func hasOpenMenuOrPopover(pid: pid_t) -> Bool {
        guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                       kCGNullWindowID) as? [[String: Any]] else { return false }
        let statusLevel = Int(CGWindowLevelForKey(.statusWindow))
        let menuBarHeight = currentMenuBarHeight() + 4

        for info in windows {
            guard (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == pid else { continue }
            let layer = (info[kCGWindowLayer as String] as? NSNumber)?.intValue ?? 0
            guard layer >= statusLevel,
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else { continue }
            // The icon itself lives inside the menu bar strip; anything taller or lower is a menu or popover.
            if bounds.height > menuBarHeight || bounds.minY > menuBarHeight {
                return true
            }
        }
        return false
    }

    static func currentMenuBarHeight() -> CGFloat {
        guard let screen = NSScreen.screens.first else { return 24 }
        let height = screen.frame.maxY - screen.visibleFrame.maxY
        return max(height, 24)
    }
}
