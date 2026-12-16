import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow!

    func applicationDidFinishLaunching(_ notification: Notification) {
        let contentSize = NSSize(width: 360, height: 408)
        window = NSWindow(
            contentRect: NSRect(origin: .zero, size: contentSize),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "DockDivider v0.1"
        window.contentView = PaletteView(frame: NSRect(origin: .zero, size: contentSize))
        // Always open centred on the primary screen (the one that owns the
        // Dock). Do not persist position: on multi-monitor setups an autosaved
        // frame can land on a secondary screen with no Dock at the bottom,
        // which makes "drag to Dock" impossible.
        // Pick the screen that actually hosts the Dock (its visibleFrame is
        // shorter than its frame). Fall back to the screen at origin (0,0).
        let dockScreen = NSScreen.screens.first { $0.frame.height - $0.visibleFrame.height > 0 }
                            ?? NSScreen.screens.first { $0.frame.minX == 0 && $0.frame.minY == 0 }
                            ?? NSScreen.main
        if let target = dockScreen {
            let x = target.frame.midX - contentSize.width / 2
            let y = target.frame.midY - contentSize.height / 2
            window.setFrameOrigin(NSPoint(x: x, y: y))
        } else {
            window.center()
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Low power: fully quit when the window closes — no lingering process.
        return true
    }
}
