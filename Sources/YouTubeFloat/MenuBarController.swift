import AppKit
import YouTubeFloatCore

/// Menu-bar icon and menu. Translates clicks into `PlayerController` calls.
@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private static let statusIconName = "play.rectangle.on.rectangle"
    private static let opacityLevels: [CGFloat] = [1.0, 0.8, 0.6]
    private static let invalidLinkMessage = "That doesn't look like a YouTube video link."
    private static let invalidLinkHint = "Paste a link like https://youtu.be/… or https://www.youtube.com/watch?v=…"

    private let player: PlayerController
    private let session: SessionStore
    private let history: HistoryStore
    private var historyWindow: HistoryWindowController?
    /// Videos already looked up this run, so a title that can't be fetched
    /// (private or deleted video) isn't requested again on every replay.
    private var attemptedTitleLookups: Set<String> = []
    private var signInWindow: SignInWindowController?
    private var isImporting = false
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()

    init(player: PlayerController, session: SessionStore, history: HistoryStore) {
        self.player = player
        self.session = session
        self.history = history
        super.init()
        if let button = statusItem.button {
            let icon = NSImage(systemSymbolName: Self.statusIconName, accessibilityDescription: "YouTubeFloat")
            icon?.isTemplate = true
            button.image = icon
            // Without an image the item would be invisible and unclickable.
            if icon == nil {
                button.title = "▶"
            }
            button.toolTip = "YouTubeFloat"
        }
        menu.delegate = self
        statusItem.menu = menu
        player.onSignInRequested = { [weak self] in self?.signIn() }
        player.onVideoOpened = { [weak self] request in self?.recordAndLookUp(request) }
    }

    /// Rebuild each time so check marks always reflect current state.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(item("Open URL…", #selector(openURL), key: "o"))
        menu.addItem(item("Open from Clipboard", #selector(openFromClipboard), key: "v"))
        menu.addItem(item("History…", #selector(showHistory), key: "y"))
        menu.addItem(.separator())
        menu.addItem(item(player.isVisible ? "Hide Player" : "Show Player", #selector(toggleVisibility), key: "h"))
        let onTop = item("Always on Top", #selector(toggleAlwaysOnTop))
        onTop.state = player.isAlwaysOnTop ? .on : .off
        menu.addItem(onTop)
        menu.addItem(opacityMenuItem())
        let dock = item("Show in Dock", #selector(toggleDockIcon))
        dock.state = DockVisibility.isEnabled ? .on : .off
        menu.addItem(dock)
        menu.addItem(.separator())
        if session.isSignedIn {
            menu.addItem(item("Sign out of YouTube", #selector(signOut)))
        } else {
            menu.addItem(item("Sign in to YouTube…", #selector(signIn)))
            menu.addItem(item("Import login from Brave…", #selector(importFromBrave)))
        }
        if !history.history.entries.isEmpty {
            menu.addItem(item("Clear History…", #selector(clearHistory)))
        }
        menu.addItem(.separator())
        menu.addItem(item("Quit YouTubeFloat", #selector(quit), key: "q"))
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let menuItem = NSMenuItem(title: title, action: action, keyEquivalent: key)
        menuItem.target = self
        return menuItem
    }

    private func opacityMenuItem() -> NSMenuItem {
        let parent = NSMenuItem(title: "Opacity", action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        for level in Self.opacityLevels {
            let entry = item("\(Int(level * 100))%", #selector(setOpacity(_:)))
            entry.representedObject = level
            entry.state = abs(player.opacity - level) < 0.01 ? .on : .off
            submenu.addItem(entry)
        }
        parent.submenu = submenu
        return parent
    }

    // MARK: - Actions

    @objc private func openURL() {
        let alert = NSAlert()
        alert.messageText = "Open YouTube Video"
        alert.informativeText = "Paste a YouTube link or video ID."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 24))
        field.placeholderString = "https://youtu.be/…"
        field.stringValue = NSPasteboard.general.string(forType: .string) ?? ""
        alert.accessoryView = field
        alert.addButton(withTitle: "Play")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        play(field.stringValue)
    }

    @objc private func openFromClipboard() {
        play(NSPasteboard.general.string(forType: .string) ?? "")
    }

    @objc private func toggleVisibility() {
        player.toggleVisibility()
    }

    @objc private func toggleAlwaysOnTop() {
        player.setAlwaysOnTop(!player.isAlwaysOnTop)
    }

    @objc private func setOpacity(_ sender: NSMenuItem) {
        guard let level = sender.representedObject as? CGFloat else { return }
        player.setOpacity(level)
    }

    /// Records the video, then looks up its title in the background.
    private func recordAndLookUp(_ request: VideoRequest) {
        history.record(request)
        let hasTitle = history.history.entries.first { $0.id == request.id }?.title != nil
        guard !hasTitle, attemptedTitleLookups.insert(request.id).inserted else { return }
        Task { [weak self] in
            guard let details = await TitleFetcher.details(forVideoID: request.id) else { return }
            self?.history.updateDetails(id: request.id, details: details)
        }
    }

    @objc private func showHistory() {
        if historyWindow == nil {
            historyWindow = HistoryWindowController(store: history) { [weak self] entry in
                self?.player.play(VideoRequest(id: entry.id, startSeconds: entry.startSeconds))
            }
        }
        historyWindow?.show()
    }

    @objc private func clearHistory() {
        let answer = showAlert(
            style: .warning,
            message: "Clear your watch history?",
            detail: "This permanently deletes the \(history.history.entries.count) videos listed "
                + "in History. It can't be undone.",
            buttons: ["Clear History", "Cancel"]
        )
        guard answer == .alertFirstButtonReturn else { return }
        history.clear()
    }

    @objc private func toggleDockIcon() {
        DockVisibility.isEnabled = !DockVisibility.isEnabled
    }

    @objc private func signIn() {
        if signInWindow == nil {
            signInWindow = SignInWindowController { [weak self] in self?.signInWindowClosed() }
        }
        signInWindow?.show()
    }

    private func signInWindowClosed() {
        signInWindow = nil
        Task {
            let wasSignedIn = session.isSignedIn
            await session.refresh()
            // Don't restart the video when the user closed the window without signing in.
            if session.isSignedIn != wasSignedIn {
                player.reload()
            }
        }
    }

    /// Copies an existing YouTube session from a local Brave profile.
    @objc private func importFromBrave() {
        // A status menu keeps tracking during a modal alert, so without this a second
        // click would stack another dialog and another Keychain prompt.
        guard !isImporting else { return }
        isImporting = true
        // Reading Brave's profiles touches the disk, so it happens off the main thread
        // and the menu stays responsive.
        Task {
            defer { isImporting = false }
            let profiles: [BraveCookieImporter.Profile]
            do {
                profiles = try await BraveCookieImporter.profiles()
            } catch {
                showAlert(style: .warning, message: "Couldn't find Brave", detail: error.localizedDescription)
                return
            }
            guard let profile = chooseProfile(from: profiles) else { return }
            await runImport(from: profile)
        }
    }

    private func runImport(from profile: BraveCookieImporter.Profile) async {
        do {
            // Decryption and the Keychain prompt run off the main thread; only the
            // cookie-store writes come back to it.
            let cookies = try await BraveCookieImporter.session(from: profile)
            var imported = 0
            for cookie in cookies.compactMap({ HTTPCookie(properties: $0.httpCookieProperties) }) {
                await session.cookieStore.setCookie(cookie)
                imported += 1
            }
            await session.refresh()
            player.reload()
            showAlert(
                style: .informational,
                message: "Imported your YouTube login from Brave",
                detail: "Copied \(imported) YouTube cookies from “\(profile.displayName)”. "
                    + "If YouTube still asks you to sign in, sign in once in the player."
            )
        } catch {
            showAlert(style: .warning, message: "Import failed", detail: error.localizedDescription)
        }
    }

    /// Asks which Brave profile to copy from; the ones holding a YouTube login are marked.
    private func chooseProfile(from profiles: [BraveCookieImporter.Profile]) -> BraveCookieImporter.Profile? {
        let alert = NSAlert()
        alert.messageText = "Import YouTube login from Brave"
        alert.informativeText = """
        Choose the Brave profile that is signed in to YouTube. Only YouTube's own cookies \
        are copied — your other Google sessions, such as Mail and Drive, are not read. \
        macOS will ask you to allow access to Brave's Keychain key.
        """
        let popUp = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 320, height: 25))
        for profile in profiles {
            popUp.addItem(withTitle: profile.hasYouTubeLogin
                ? "\(profile.displayName) — signed in"
                : profile.displayName)
        }
        alert.accessoryView = popUp
        alert.addButton(withTitle: "Import")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        return profiles[popUp.indexOfSelectedItem]
    }

    @discardableResult
    private func showAlert(
        style: NSAlert.Style, message: String, detail: String, buttons: [String] = []
    ) -> NSApplication.ModalResponse {
        let alert = NSAlert()
        alert.alertStyle = style
        alert.messageText = message
        alert.informativeText = detail
        buttons.forEach { alert.addButton(withTitle: $0) }
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal()
    }

    @objc private func signOut() {
        Task {
            await session.signOut()
            player.reload()
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func play(_ text: String) {
        guard !player.open(text) else { return }
        showAlert(style: .warning, message: Self.invalidLinkMessage, detail: Self.invalidLinkHint)
    }
}
