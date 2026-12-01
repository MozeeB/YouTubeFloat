import AppKit
import YouTubeFloatCore

/// Owns the floating panel and its web player; the single place that changes player state.
@MainActor
final class PlayerController: NSObject, NSWindowDelegate {
    private let panel = FloatingPanel()
    private let webView = PlayerWebView()

    private(set) var isAlwaysOnTop = true
    private(set) var opacity: CGFloat = 1.0

    var isVisible: Bool {
        panel.isVisible
    }

    override init() {
        super.init()
        panel.contentView = webView
        panel.delegate = self
    }

    /// The close button hides the panel; stop the video so audio doesn't keep playing.
    func windowWillClose(_: Notification) {
        webView.stop()
    }

    /// Parses `text` and plays it. Returns false (and changes nothing) when it is not a YouTube video.
    @discardableResult
    func open(_ text: String) -> Bool {
        guard let request = YouTubeURLParser.parse(text) else { return false }
        webView.play(request)
        panel.orderFrontRegardless()
        return true
    }

    func toggleVisibility() {
        if panel.isVisible {
            panel.orderOut(nil)
        } else {
            panel.orderFrontRegardless()
        }
    }

    func setAlwaysOnTop(_ enabled: Bool) {
        isAlwaysOnTop = enabled
        panel.setAlwaysOnTop(enabled)
    }

    func setOpacity(_ value: CGFloat) {
        opacity = value
        panel.alphaValue = value
    }
}
