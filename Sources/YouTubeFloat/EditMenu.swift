import AppKit

/// Minimal main menu with standard Edit commands so Cmd-X/C/V/A/Z work in text fields.
enum EditMenu {
    private static let items: [(String, Selector, String)] = [
        ("Undo", Selector(("undo:")), "z"),
        ("Cut", #selector(NSText.cut(_:)), "x"),
        ("Copy", #selector(NSText.copy(_:)), "c"),
        ("Paste", #selector(NSText.paste(_:)), "v"),
        ("Select All", #selector(NSText.selectAll(_:)), "a"),
    ]

    @MainActor
    static func make() -> NSMenu {
        let edit = NSMenu(title: "Edit")
        for (title, action, key) in items {
            edit.addItem(NSMenuItem(title: title, action: action, keyEquivalent: key))
        }
        let editItem = NSMenuItem(title: "Edit", action: nil, keyEquivalent: "")
        editItem.submenu = edit
        let main = NSMenu()
        main.addItem(NSMenuItem()) // app menu placeholder
        main.addItem(editItem)
        return main
    }
}
