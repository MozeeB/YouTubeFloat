import AppKit

/// Entry point: a menu-bar-only (accessory) app with no Dock icon.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var player: PlayerController?
    private var menuBar: MenuBarController?
    private let session = SessionStore()
    private let history = HistoryStore()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Accessory apps show no menu bar, but key equivalents (Cmd-V etc.) still route
        // through the main menu, so the Edit menu is what makes paste work in text fields.
        NSApp.mainMenu = EditMenu.make()
        DockVisibility.apply()
        let player = PlayerController()
        self.player = player
        menuBar = MenuBarController(player: player, session: session, history: history)
        Task { await session.refresh() }
        // Allow `YouTubeFloat <url>` from the command line for quick testing.
        if let url = CommandLine.arguments.dropFirst().first, player.open(url) {
            return
        }
        player.showWelcome()
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    // The real policy is applied in applicationDidFinishLaunching from the user's setting;
    // start as an accessory so no icon flashes in the Dock before that.
    app.setActivationPolicy(.accessory)
    // NSApplication.delegate is weak: keep the delegate alive for the whole run loop.
    withExtendedLifetime(delegate) {
        app.run()
    }
}
