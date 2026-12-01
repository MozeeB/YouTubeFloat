import AppKit

/// Entry point: a menu-bar-only (accessory) app with no Dock icon.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var player: PlayerController?
    private var menuBar: MenuBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Accessory apps show no menu bar, but key equivalents (Cmd-V etc.) still route
        // through the main menu, so the Edit menu is what makes paste work in text fields.
        NSApp.mainMenu = EditMenu.make()
        let player = PlayerController()
        self.player = player
        menuBar = MenuBarController(player: player)
        // Allow `YouTubeFloat <url>` from the command line for quick testing.
        if let url = CommandLine.arguments.dropFirst().first {
            player.open(url)
        }
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    // NSApplication.delegate is weak: keep the delegate alive for the whole run loop.
    withExtendedLifetime(delegate) {
        app.run()
    }
}
