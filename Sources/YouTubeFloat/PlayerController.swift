import AppKit
import YouTubeFloatCore

/// Owns the floating panel and its web player; the single place that changes player state.
@MainActor
final class PlayerController: NSObject, NSWindowDelegate {
    private static let offlinePage = """
    <html><body style="background:#000;color:#ccc;font:14px -apple-system;display:flex;\
    align-items:center;justify-content:center;height:100vh;margin:0;text-align:center">\
    Couldn't load the video.<br>Check your internet connection and try again.</body></html>
    """
    private static let blankURL = URL(string: "about:blank")!

    private let panel = FloatingPanel()
    private let webView = PolicyWebView(context: .player, userScripts: [PlayerPageStyle.userScript()])
    private let dragBar = DragBar()
    private var current: VideoRequest?
    /// True once the close button stopped playback: the panel must not restart on its own.
    private var isStopped = true

    var isVisible: Bool {
        panel.isVisible
    }

    var isAlwaysOnTop: Bool {
        panel.level == .floating
    }

    var opacity: CGFloat {
        panel.alphaValue
    }

    /// Called with each video the user opens, so it can be recorded in the history.
    var onVideoOpened: ((VideoRequest) -> Void)?
    /// Set by the owner to show the sign-in window when YouTube asks the user to sign in.
    var onSignInRequested: (() -> Void)? {
        get { webView.onSignInRequested }
        set { webView.onSignInRequested = newValue }
    }

    override init() {
        super.init()
        panel.contentView = makeContentView()
        panel.delegate = self
        webView.onLoadFailure = { [weak self] in self?.showOffline() }
    }

    /// The web view fills the panel with a drag strip above it, since a web view
    /// swallows the mouse events that would otherwise move the window.
    private func makeContentView() -> NSView {
        // Double-clicking the bar goes through the panel's close path, so playback
        // stops exactly as it does with the close button.
        dragBar.onDoubleClick = { [weak panel] in panel?.close() }
        return PanelContentView(webView: webView, dragBar: dragBar)
    }

    /// Shows the panel with the welcome placeholder, so launching the app shows something.
    func showWelcome() {
        webView.loadHTMLString(WelcomePage.html, baseURL: nil)
        panel.orderFrontRegardless()
    }

    /// The close button hides the panel; stop the video so audio doesn't keep playing.
    func windowWillClose(_: Notification) {
        stop()
    }

    /// Parses `text` and plays it. Returns false (and changes nothing) when it is not a YouTube video.
    @discardableResult
    func open(_ text: String) -> Bool {
        guard let request = YouTubeURLParser.parse(text) else { return false }
        return play(request)
    }

    /// Plays a video that is already parsed, e.g. chosen from the history.
    @discardableResult
    func play(_ request: VideoRequest) -> Bool {
        guard load(request) else { return false }
        current = request
        isStopped = false
        dragBar.setVisible(false)
        panel.orderFrontRegardless()
        onVideoOpened?(request)
        return true
    }

    /// Reloads the current video, e.g. after signing in or out. Does nothing for a video
    /// the user has stopped, so signing in never restarts audio in a closed panel.
    func reload() {
        guard let current, !isStopped else { return }
        load(current)
    }

    func toggleVisibility() {
        if panel.isVisible {
            panel.orderOut(nil)
            return
        }
        // Showing again after the close button needs its content loaded back.
        if isStopped {
            if let current, load(current) {
                isStopped = false
            } else {
                webView.loadHTMLString(WelcomePage.html, baseURL: nil)
            }
        }
        dragBar.setVisible(false)
        panel.orderFrontRegardless()
    }

    func setAlwaysOnTop(_ enabled: Bool) {
        panel.setAlwaysOnTop(enabled)
    }

    func setOpacity(_ value: CGFloat) {
        panel.alphaValue = value
    }

    @discardableResult
    private func load(_ request: VideoRequest) -> Bool {
        guard let url = WatchURL.make(for: request) else { return false }
        webView.load(URLRequest(url: url))
        return true
    }

    private func stop() {
        isStopped = true
        webView.load(URLRequest(url: Self.blankURL))
    }

    private func showOffline() {
        webView.loadHTMLString(Self.offlinePage, baseURL: nil)
    }
}
