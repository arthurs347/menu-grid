import AppKit
import ServiceManagement
import SwiftUI

/// Ties the menu bar items, the grid popover, the settings window and the scanner together.
@MainActor
final class AppController: NSObject {
    let state = AppState()
    private let statusBar = StatusBarController()
    private let popover = NSPopover()
    private var settingsWindow: NSWindow?
    private var rehideTask: Task<Void, Never>?
    private var permissionTask: Task<Void, Never>?
    private var workspaceObservers: [NSObjectProtocol] = []

    func start() {
        statusBar.onLeftClick = { [weak self] in self?.togglePopover() }
        statusBar.onRightClick = { [weak self] in self?.showContextMenu() }

        let grid = GridView(
            state: state,
            onSelect: { [weak self] item in self?.activate(item) },
            onOpenSettings: { [weak self] in
                self?.popover.performClose(nil)
                self?.openSettings()
            }
        )
        let hosting = NSHostingController(rootView: grid)
        hosting.sizingOptions = [.preferredContentSize]
        popover.contentViewController = hosting
        popover.behavior = .transient
        popover.animates = true

        refreshPermissions(syncWhenGranted: false)
        if !state.hasAccessibility {
            Permissions.requestAccessibility()
            openSettings()
        }
        watchPermissions()
        observeWorkspace()

        Task { await syncFromMenuBar(captureImages: true) }
    }

    // MARK: - Grid popover

    private func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        guard let button = statusBar.mainItem.button else { return }
        refreshPermissions(syncWhenGranted: true)
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        Task { await refreshWithoutMoving() }
    }

    /// Opens a stored icon's menu: briefly reveals the icon, presses it, and hides it again
    /// once its menu or popover has closed.
    func activate(_ item: MenuBarItem) {
        popover.performClose(nil)
        rehideTask?.cancel()

        Task {
            let wasCollapsed = statusBar.isCollapsed
            if wasCollapsed {
                statusBar.expand()
                await pause(0.3)
            }
            let fresh = await scan().first { $0.id == item.id } ?? item
            MenuBarActions.press(fresh)
            if wasCollapsed {
                scheduleRehide(watching: fresh.pid)
            }
        }
    }

    private func scheduleRehide(watching pid: pid_t) {
        rehideTask = Task { [weak self] in
            await pause(1.2)
            let deadline = Date().addingTimeInterval(120)
            while !Task.isCancelled, Date() < deadline, WindowInspector.hasOpenMenuOrPopover(pid: pid) {
                await pause(0.75)
            }
            guard !Task.isCancelled, let self else { return }
            self.rehideTask = nil
            self.collapseIfNeeded()
        }
    }

    // MARK: - Context menu

    private func showContextMenu() {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Open Grid", action: #selector(openGridAction), keyEquivalent: ""))
        menu.addItem(NSMenuItem(
            title: state.isRevealed ? "Hide Stored Icons" : "Show Stored Icons in Menu Bar",
            action: #selector(toggleRevealAction), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Settings…", action: #selector(openSettingsAction), keyEquivalent: ","))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit MenuGrid", action: #selector(quitAction), keyEquivalent: "q"))
        for item in menu.items { item.target = self }
        statusBar.showMenu(menu)
    }

    @objc private func openGridAction() { togglePopover() }
    @objc private func openSettingsAction() { openSettings() }
    @objc private func quitAction() { NSApp.terminate(nil) }
    @objc private func toggleRevealAction() { setRevealed(!state.isRevealed) }

    /// Shows stored icons in the menu bar so the user can Command-drag them across the divider
    /// by hand. Hiding them again re-reads which icons are left of the divider.
    func setRevealed(_ revealed: Bool) {
        rehideTask?.cancel()
        rehideTask = nil
        state.isRevealed = revealed
        if revealed {
            statusBar.expand()
        } else {
            Task { await syncFromMenuBar(captureImages: true) }
        }
    }

    // MARK: - Settings window

    func openSettings() {
        if settingsWindow == nil {
            let hosting = NSHostingController(rootView: SettingsView(state: state, controller: self))
            let window = NSWindow(contentViewController: hosting)
            window.title = "MenuGrid Settings"
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.setContentSize(NSSize(width: 540, height: 620))
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
        Task { await refreshWithoutMoving() }
    }

    var launchAtLogin: Bool {
        SMAppService.mainApp.status == .enabled
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            state.message = "Couldn't change Launch at Login: \(error.localizedDescription)"
        }
    }

    // MARK: - Storing icons

    /// Moves an icon into the grid (left of the divider) or back to the menu bar (right of it).
    func setStored(_ item: MenuBarItem, stored: Bool) {
        guard state.hasAccessibility else {
            Permissions.requestAccessibility()
            return
        }
        guard state.busyItemID == nil else { return }
        state.busyItemID = item.id
        state.message = nil
        rehideTask?.cancel()
        rehideTask = nil

        Task {
            defer { state.busyItemID = nil }

            if statusBar.isCollapsed {
                statusBar.expand()
                await pause(0.35)
            }
            await readPositions(captureImages: false)

            guard let current = state.allItems.first(where: { $0.id == item.id }),
                  let divider = statusBar.dividerFrame else {
                state.message = "That icon is no longer in the menu bar."
                collapseIfNeeded()
                return
            }

            let isLeftOfDivider = current.frame.midX < divider.minX
            if isLeftOfDivider != stored {
                let targetX = stored ? divider.minX - 3 : divider.maxX + 3
                await MenuBarActions.commandDrag(from: current.center,
                                                 to: CGPoint(x: targetX, y: current.center.y))
                await pause(0.5)
            }
            await readPositions(captureImages: true)

            if state.isStored(item) != stored {
                let direction = stored ? "left" : "right"
                state.message = "Couldn't move \(item.displayName) automatically. Hold Command (⌘) and drag it to the \(direction) of the MenuGrid divider (the thin line next to the grid icon), then choose Hide Stored Icons. Some system icons, like the clock, can't be moved."
                state.isRevealed = true
            } else {
                collapseIfNeeded()
            }
        }
    }

    // MARK: - Scanning

    private func scan() async -> [MenuBarItem] {
        await Task.detached(priority: .userInitiated) { MenuBarScanner.scan() }.value
    }

    /// Briefly reveals stored icons so their real positions can be read, updates which icons
    /// are stored, then hides them again.
    func syncFromMenuBar(captureImages: Bool) async {
        guard state.hasAccessibility else { return }
        if statusBar.isCollapsed {
            statusBar.expand()
            await pause(0.35)
        }
        await readPositions(captureImages: captureImages)
        collapseIfNeeded()
    }

    /// Reads which icons sit left of the divider. Call only while the divider is expanded.
    private func readPositions(captureImages: Bool) async {
        let items = await scan()
        state.allItems = items
        state.knownIDs.formUnion(items.map(\.id))

        guard let divider = statusBar.dividerFrame else { return }
        let sameBar = items.filter { abs($0.frame.minY - divider.minY) < max(divider.height, 10) }
        let candidates = sameBar.isEmpty ? items : sameBar
        state.storedIDs = candidates
            .filter { $0.frame.midX < divider.minX }
            .map(\.id)

        if captureImages, state.hasScreenRecording {
            let captured = await IconCapturer.capture(items)
            state.icons.merge(captured) { _, new in new }
        }
    }

    /// Refreshes names and accessibility handles without touching the menu bar.
    private func refreshWithoutMoving() async {
        guard state.hasAccessibility else { return }
        state.allItems = await scan()
        let missing = state.storedItems.filter { state.icons[$0.id] == nil }
        if !missing.isEmpty, state.hasScreenRecording {
            let captured = await IconCapturer.capture(missing)
            state.icons.merge(captured) { _, new in new }
        }
    }

    private func collapseIfNeeded() {
        guard !state.isRevealed, rehideTask == nil else { return }
        if state.storedIDs.isEmpty {
            statusBar.expand()
        } else {
            statusBar.collapse()
        }
    }

    // MARK: - Permissions & app launches

    private func refreshPermissions(syncWhenGranted: Bool) {
        let hadAccessibility = state.hasAccessibility
        state.hasAccessibility = Permissions.hasAccessibility
        state.hasScreenRecording = Permissions.hasScreenRecording
        if syncWhenGranted, !hadAccessibility, state.hasAccessibility {
            Task { await syncFromMenuBar(captureImages: true) }
        }
    }

    private func watchPermissions() {
        permissionTask = Task { [weak self] in
            while !Task.isCancelled {
                await pause(2)
                guard let self else { return }
                self.refreshPermissions(syncWhenGranted: true)
            }
        }
    }

    private func observeWorkspace() {
        let center = NSWorkspace.shared.notificationCenter
        workspaceObservers.append(center.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                // Give the new app a moment to add its menu bar icon.
                await pause(2.5)
                await self?.handleAppsChanged()
            }
        })
        workspaceObservers.append(center.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                await self?.refreshWithoutMoving()
            }
        })
    }

    /// macOS adds a new app's icon at the left end of the menu bar, which is the stored side.
    /// Re-read positions so new icons show up in the grid instead of vanishing.
    private func handleAppsChanged() async {
        guard state.hasAccessibility else { return }
        let items = await scan()
        let hasNewIcons = items.contains { !state.knownIDs.contains($0.id) }
        let isIdle = rehideTask == nil && state.busyItemID == nil && !state.isRevealed
        if hasNewIcons, isIdle {
            await syncFromMenuBar(captureImages: true)
        } else {
            state.allItems = items
        }
    }
}
