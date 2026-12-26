import Foundation

/// Writes native Dock separator tiles directly into the Dock's persistent-apps
/// list. This is the only way to get a *true* gap: Dock renders `spacer-tile`
/// as empty space, whereas a fully transparent .app falls back to a grey icon.
///
/// Notes:
///  * `defaults import` alone does not refresh a running Dock; we restart it.
///  * All changes are confined to the user's own Dock, never system settings.
///  * No background process is left running — this module runs only when the
///    user clicks a style, keeping power usage at effectively zero.
enum DockSpacer {

    private static let dockDomain = "com.apple.dock"
    private static let separatorMarker = "DockDivider/Separators"

    /// Insert the tiles for a style into the Dock at the default position.
    /// `count` ("大小") repeats the whole style once per segment, so a 1.5-slot
    /// style becomes 3 slots at "3 段". All tiles are written in a single
    /// plist update and the Dock is restarted exactly once.
    static func addToDock(style: SeparatorStyle, count: Int) {
        var tileTypes: [String] = []
        for _ in 0..<max(1, count) {
            tileTypes.append(contentsOf: style.spacerTiles)
        }
        insert(tileTypes: tileTypes, atIndex: defaultInsertionIndex())
    }

    /// Insert native spacer tiles into the Dock at a chosen position.
    /// `tileTypes` is an ordered mix of "spacer-tile" and "small-spacer-tile".
    static func insert(tileTypes: [String], atIndex index: Int? = nil) {
        guard var dock = readDock() else { return }
        var apps = dock["persistent-apps"] as? [[String: Any]] ?? []

        // Remove any leftover placeholder tile from the old app-based design.
        var cleaned: [[String: Any]] = []
        for entry in apps {
            var isOurs = false
            if let tileData = entry["tile-data"] as? [String: Any],
               let fileData = tileData["file-data"] as? [String: Any],
               let url = fileData["_CFURLString"] as? String {
                isOurs = url.contains(separatorMarker)
            }
            if !isOurs { cleaned.append(entry) }
        }
        apps = cleaned

        let insertAt = min(max(index ?? apps.count, 0), apps.count)
        for (offset, tileType) in tileTypes.enumerated() {
            apps.insert(["tile-type": tileType], at: insertAt + offset)
        }
        dock["persistent-apps"] = apps
        writeDock(dock)
        restartDock()
    }

    /// Convenience wrapper for callers that just need N copies of one tile.
    static func insert(tileType: String = "spacer-tile", count: Int, atIndex index: Int? = nil) {
        insert(tileTypes: Array(repeating: tileType, count: max(1, count)), atIndex: index)
    }

    /// Insert after Finder + Launchpad (index 2), or earlier if fewer apps.
    static func defaultInsertionIndex() -> Int {
        guard let dock = readDock(),
              let apps = dock["persistent-apps"] as? [[String: Any]] else { return 2 }
        return min(2, apps.count)
    }

    // MARK: - plist I/O via `defaults` (works without special entitlements)

    private static func readDock() -> [String: Any]? {
        let task = Process()
        task.launchPath = "/usr/bin/defaults"
        task.arguments = ["export", dockDomain, "-"]
        let pipe = Pipe()
        task.standardOutput = pipe
        try? task.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard !data.isEmpty,
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
            return nil
        }
        return plist
    }

    private static func writeDock(_ dock: [String: Any]) {
        guard let data = try? PropertyListSerialization.data(fromPropertyList: dock, format: .xml, options: 0) else { return }
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("dd_dock_import.plist")
        try? data.write(to: tmp)
        let task = Process()
        task.launchPath = "/usr/bin/defaults"
        task.arguments = ["import", dockDomain, tmp.path]
        try? task.run()
        task.waitUntilExit()
    }

    static func restartDock() {
        let task = Process()
        task.launchPath = "/usr/bin/killall"
        task.arguments = ["Dock"]
        try? task.run()
        task.waitUntilExit()
    }
}
