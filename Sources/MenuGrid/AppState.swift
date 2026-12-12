import AppKit
import Combine

/// Everything the grid and settings window show. Persists the user's choices in UserDefaults.
@MainActor
final class AppState: ObservableObject {
    private enum Keys {
        static let stored = "storedItemIDs"
        static let known = "knownItemIDs"
        static let columns = "gridColumns"
    }

    private let defaults = UserDefaults.standard

    /// Every menu bar icon found on the last scan, left to right.
    @Published var allItems: [MenuBarItem] = []

    /// IDs of icons kept in the grid (hidden from the menu bar), left to right.
    @Published var storedIDs: [String] {
        didSet { defaults.set(storedIDs, forKey: Keys.stored) }
    }

    /// IDs of every icon MenuGrid has ever seen, used to spot icons from newly launched apps.
    @Published var knownIDs: Set<String> {
        didSet { defaults.set(Array(knownIDs), forKey: Keys.known) }
    }

    @Published var columns: Int {
        didSet { defaults.set(columns, forKey: Keys.columns) }
    }

    @Published var icons: [String: CapturedIcon] = [:]
    @Published var hasAccessibility = false
    @Published var hasScreenRecording = false
    /// True while the stored icons are shown in the menu bar so the user can rearrange them.
    @Published var isRevealed = false
    /// The icon currently being moved in or out of the grid.
    @Published var busyItemID: String?
    /// A note for the user, such as a failed move.
    @Published var message: String?

    init() {
        storedIDs = defaults.stringArray(forKey: Keys.stored) ?? []
        knownIDs = Set(defaults.stringArray(forKey: Keys.known) ?? [])
        let savedColumns = defaults.integer(forKey: Keys.columns)
        columns = savedColumns == 0 ? 5 : savedColumns
    }

    var storedItems: [MenuBarItem] {
        storedIDs.compactMap { id in allItems.first { $0.id == id } }
    }

    func isStored(_ item: MenuBarItem) -> Bool {
        storedIDs.contains(item.id)
    }
}
