import AppKit

/// Whether the app shows a Dock icon and appears in Cmd-Tab.
///
/// It defaults to on: a menu-bar-only app is easy to lose. Turning it off makes the
/// app an accessory, which keeps it out of the Dock and the app switcher.
@MainActor
enum DockVisibility {
    private static let defaultsKey = "showInDock"

    static var isEnabled: Bool {
        get {
            // No stored value yet means a first launch: show the icon.
            UserDefaults.standard.object(forKey: defaultsKey) as? Bool ?? true
        }
        set {
            UserDefaults.standard.set(newValue, forKey: defaultsKey)
            apply()
        }
    }

    static func apply() {
        NSApp.setActivationPolicy(isEnabled ? .regular : .accessory)
    }
}
