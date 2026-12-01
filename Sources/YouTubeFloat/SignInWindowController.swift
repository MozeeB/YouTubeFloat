import AppKit
import YouTubeFloatCore

/// A normal window showing Google's sign-in page. Closing it reports back so the player
/// can reload with the new session.
///
/// The window identifies honestly as this app: no browser user-agent is faked. Google may
/// therefore refuse to sign in here, in which case importing the session from a browser
/// already signed in is the way through.
@MainActor
final class SignInWindowController: NSObject, NSWindowDelegate {
    private static let signInURL = URL(
        string: "https://accounts.google.com/ServiceLogin?service=youtube&continue=https://www.youtube.com/"
    )!
    private static let windowSize = NSSize(width: 480, height: 680)
    private static let titlePrefix = "Sign in to YouTube"

    private let window: NSWindow
    private let webView = PolicyWebView(context: .signIn)
    private let onClose: () -> Void
    private var hasLoaded = false

    init(onClose: @escaping () -> Void) {
        self.onClose = onClose
        window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.windowSize),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        super.init()
        window.title = Self.titlePrefix
        window.isReleasedWhenClosed = false
        window.contentView = webView
        window.delegate = self
        window.center()
        // Show which site is asking for the password, so a wrong page is visible.
        webView.onHostChanged = { [weak window] host in
            window?.title = "\(Self.titlePrefix) — \(host)"
        }
    }

    /// Shows the window. The page loads only once, so clicking "Sign in" again never
    /// throws away a sign-in already in progress (a 2FA step, for example).
    func show() {
        if !hasLoaded {
            hasLoaded = true
            webView.load(URLRequest(url: Self.signInURL))
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_: Notification) {
        // AppKit is still inside the window's close; let it finish before the owner
        // releases this controller (and with it the window and web view).
        let onClose = onClose
        Task { @MainActor in onClose() }
    }
}
