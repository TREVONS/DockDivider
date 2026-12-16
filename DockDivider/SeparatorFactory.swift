import Foundation

/// Describes a single visual separator style offered in the palette.
enum SeparatorStyle: String, CaseIterable, Identifiable {
    // Ordered by gap width (narrow -> wide) so the palette reads left-to-right.
    case thin
    case dotted
    case dashed
    case transparent
    case solid
    case bold

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .thin:        return "极细缝"
        case .dotted:      return "细缝"
        case .dashed:      return "中缝"
        case .transparent: return "标准缝"
        case .solid:       return "宽缝"
        case .bold:        return "超宽缝"
        }
    }

    var iconName: String { rawValue }

    /// Approximate gap width expressed as a fraction of one Dock icon, for the
    /// default "1 段" size. A standard spacer is ~1 icon wide; a small spacer
    /// is ~1/4 of that. The "大小" setting multiplies this by 1/2/3.
    var widthHint: String {
        switch self {
        case .thin:        return "≈ 1/4 图标宽"
        case .dotted:      return "≈ 1/2 图标宽"
        case .dashed:      return "≈ 3/4 图标宽"
        case .transparent: return "≈ 1 图标宽"
        case .solid:       return "≈ 2 图标宽"
        case .bold:        return "≈ 3 图标宽"
        }
    }

    /// Every style now lands in the Dock as a *native spacer* — a true, empty
    /// gap with no icon and no border. macOS cannot draw dashed/dotted lines in
    /// the Dock, so the six styles are expressed as six widths of real gap:
    /// `small-spacer-tile` is roughly 1/4 of a standard `spacer-tile`.
    var spacerTileType: String {
        switch self {
        case .thin, .dotted, .dashed:  return "small-spacer-tile"
        case .transparent, .solid, .bold: return "spacer-tile"
        }
    }

    /// Number of spacer tiles laid down per unit. Combined with the "大小"
    /// setting this gives a clean width gradient from a hairline to a wide gap.
    var spacerBaseCount: Int {
        switch self {
        case .thin:        return 1   // ~1/4 icon (one small spacer)
        case .dotted:      return 2   // ~1/2 icon (two small spacers)
        case .dashed:      return 3   // ~3/4 icon (three small spacers)
        case .transparent: return 1   // ~1 icon (one standard spacer)
        case .solid:       return 2   // wide
        case .bold:        return 3   // widest
        }
    }
}

/// User preferences, persisted in UserDefaults. Both settings only affect
/// separator apps generated from now on — never any system-wide Dock setting.
struct Settings {
    static let segmentCountKey = "segmentCount"     // 1, 2 or 3 separator tiles per drag
    static let disableIndicatorKey = "disableIndicator" // per-app "关闭指示灯"

    static var segmentCount: Int {
        get {
            let v = UserDefaults.standard.integer(forKey: segmentCountKey)
            return (1...3).contains(v) ? v : 1
        }
        set { UserDefaults.standard.set(newValue, forKey: segmentCountKey) }
    }

    static var disableIndicator: Bool {
        get {
            if UserDefaults.standard.object(forKey: disableIndicatorKey) == nil { return true }
            return UserDefaults.standard.bool(forKey: disableIndicatorKey)
        }
        set { UserDefaults.standard.set(newValue, forKey: disableIndicatorKey) }
    }
}

/// Builds tiny, static .app bundles that act as Dock separators.
///
/// How it works / constraints:
///  * The Dock only accepts dragged application bundles, so every separator is
///    a real (minimal) .app whose icon is a transparent / line image. A fully
///    transparent icon renders as a gap in the Dock.
///  * The Dock's "running indicator" (little dot) only appears for apps that
///    are running as regular apps. Setting LSUIElement=true makes the bundle an
///    accessory app: even if launched it never shows an indicator. That is the
///    per-app "关闭指示灯" toggle — it never touches the global system setting.
///  * Width: the Dock fixes each tile's width, so a wider gap is produced by
///    laying down several consecutive separator bundles in one drag.
enum SeparatorFactory {

    static var separatorsDir: URL = {
        let apps = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = apps.appendingPathComponent("DockDivider/Separators", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    /// Generate `count` separator bundle URLs for a style. Each bundle gets a
    /// stable, unique name so re-generating with different settings creates a
    /// fresh Dock entry instead of mutating one already pinned by the Dock.
    @discardableResult
    static func generate(style: SeparatorStyle, count: Int, disableIndicator: Bool) -> [URL] {
        var result: [URL] = []
        let stamp = String(Int(Date().timeIntervalSince1970 * 1000))
        for i in 0..<max(1, count) {
            let name = "\(style.rawValue)_\(stamp)_\(i).app"
            let url = separatorsDir.appendingPathComponent(name, isDirectory: true)
            buildBundle(at: url, style: style, disableIndicator: disableIndicator)
            result.append(url)
        }
        return result
    }

    private static func buildBundle(at url: URL, style: SeparatorStyle, disableIndicator: Bool) {
        let fm = FileManager.default
        try? fm.createDirectory(at: url.appendingPathComponent("Contents/MacOS"), withIntermediateDirectories: true)
        try? fm.createDirectory(at: url.appendingPathComponent("Contents/Resources"), withIntermediateDirectories: true)

        let bundleID = "com.dockdivider.sep.\(style.rawValue).\(UUID().uuidString.prefix(8))"
        var plist: [String: Any] = [
            "CFBundleIdentifier": bundleID,
            "CFBundleName": "Separator",
            "CFBundleDisplayName": style.displayName,
            "CFBundlePackageType": "APPL",
            "CFBundleExecutable": "separator",
            "CFBundleIconFile": "\(style.iconName).icns",
            "CFBundleShortVersionString": "0.1",
            "CFBundleVersion": "0.1",
            "CFBundleInfoDictionaryVersion": "6.0",
            "LSMinimumSystemVersion": "13.0",
        ]
        // This is the per-app "关闭指示灯" switch. Accessory apps never show a
        // Dock running-indicator and never steal focus — exactly the low-power,
        // zero-UI behaviour a separator needs.
        if disableIndicator {
            plist["LSUIElement"] = true
        }
        let plistURL = url.appendingPathComponent("Contents/Info.plist")
        (plist as NSDictionary).write(to: plistURL, atomically: true)

        // Icon: copy the pre-generated style icon into the bundle.
        if let bundledIcon = Bundle.main.url(forResource: style.iconName, withExtension: "icns", subdirectory: "Separators") {
            let dest = url.appendingPathComponent("Contents/Resources/\(style.iconName).icns")
            try? fm.copyItem(at: bundledIcon, to: dest)
        }

        // A genuinely tiny executable: exits immediately, does nothing else.
        let exeURL = url.appendingPathComponent("Contents/MacOS/separator")
        if let stub = Bundle.main.url(forResource: "separator_stub", withExtension: nil) {
            try? fm.copyItem(at: stub, to: exeURL)
        } else {
            // Fallback stub (should not happen in a packaged build).
            try? "#!/bin/sh\nexit 0\n".write(to: exeURL, atomically: true, encoding: .utf8)
        }
        try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: exeURL.path)

        // Ad-hoc sign so the Dock treats it as a normal launchable app.
        let task = Process()
        task.launchPath = "/usr/bin/codesign"
        task.arguments = ["-s", "-", "--force", url.path]
        task.standardOutput = nil
        task.standardError = nil
        try? task.run()
        task.waitUntilExit()
    }
}
