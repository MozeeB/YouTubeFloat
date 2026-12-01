import AppKit

/// Menu-bar icon and menu. Translates clicks into `PlayerController` calls.
@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private static let opacityLevels: [CGFloat] = [1.0, 0.8, 0.6]
    private static let invalidLinkMessage = "That doesn't look like a YouTube video link."
    private static let invalidLinkHint = "Paste a link like https://youtu.be/… or https://www.youtube.com/watch?v=…"

    private let player: PlayerController
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()

    init(player: PlayerController) {
        self.player = player
        super.init()
        statusItem.button?.image = NSImage(systemSymbolName: "play.rectangle.on.rectangle", accessibilityDescription: "YouTubeFloat")
        menu.delegate = self
        statusItem.menu = menu
    }

    /// Rebuild each time so check marks always reflect current state.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(item("Open URL…", #selector(openURL), key: "o"))
        menu.addItem(item("Open from Clipboard", #selector(openFromClipboard), key: "v"))
        menu.addItem(.separator())
        menu.addItem(item(player.isVisible ? "Hide Player" : "Show Player", #selector(toggleVisibility), key: "h"))
        let onTop = item("Always on Top", #selector(toggleAlwaysOnTop))
        onTop.state = player.isAlwaysOnTop ? .on : .off
        menu.addItem(onTop)
        menu.addItem(opacityMenuItem())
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

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func play(_ text: String) {
        guard !player.open(text) else { return }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = Self.invalidLinkMessage
        alert.informativeText = Self.invalidLinkHint
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}
