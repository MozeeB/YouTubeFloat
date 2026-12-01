import AppKit
import WebKit
import YouTubeFloatCore

/// Web view that plays one YouTube embed and sends any other navigation to the default browser.
final class PlayerWebView: WKWebView, WKNavigationDelegate, WKUIDelegate {
    /// Schemes YouTube's embed uses internally inside its iframe.
    private static let subframeSchemes: Set<String> = ["https", "http", "about", "blob", "data"]
    /// Only these may be handed to the default browser; never smb:, file:, custom app schemes…
    private static let externalSchemes: Set<String> = ["https", "http"]
    private static let blankPage = "<html><body style='background:#000'></body></html>"
    private static let offlinePage = """
    <html><body style="background:#000;color:#ccc;font:14px -apple-system;display:flex;\
    align-items:center;justify-content:center;height:100vh;margin:0;text-align:center">\
    Couldn't load the video.<br>Check your internet connection and try again.</body></html>
    """

    init() {
        let config = WKWebViewConfiguration()
        config.mediaTypesRequiringUserActionForPlayback = []
        config.preferences.isElementFullscreenEnabled = true
        super.init(frame: .zero, configuration: config)
        navigationDelegate = self
        uiDelegate = self
        setValue(false, forKey: "drawsBackground")
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func play(_ request: VideoRequest) {
        loadHTMLString(EmbedHTML.make(for: request), baseURL: EmbedHTML.baseURL)
    }

    func stop() {
        loadHTMLString(Self.blankPage, baseURL: nil)
    }

    // MARK: - WKNavigationDelegate

    func webView(
        _: WKWebView,
        decidePolicyFor action: WKNavigationAction,
        decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = action.request.url, let scheme = url.scheme?.lowercased() else {
            return decisionHandler(.cancel)
        }
        let isMainFrame = action.targetFrame?.isMainFrame ?? true
        if isMainFrame ? Self.isOwnPage(url) : Self.subframeSchemes.contains(scheme) {
            return decisionHandler(.allow)
        }
        // e.g. clicking "Watch on YouTube" or an ad: open in the real browser instead.
        Self.openExternally(url)
        decisionHandler(.cancel)
    }

    func webView(_: WKWebView, didFail _: WKNavigation!, withError error: Error) {
        NSLog("YouTubeFloat: navigation failed: \(error.localizedDescription)")
    }

    /// Offline / DNS errors land here, not in didFail.
    func webView(_: WKWebView, didFailProvisionalNavigation _: WKNavigation!, withError error: Error) {
        NSLog("YouTubeFloat: load failed: \(error.localizedDescription)")
        loadHTMLString(Self.offlinePage, baseURL: nil)
    }

    // MARK: - WKUIDelegate

    /// Links that try to open a new window (target=_blank) go to the default browser.
    func webView(
        _: WKWebView,
        createWebViewWith _: WKWebViewConfiguration,
        for action: WKNavigationAction,
        windowFeatures _: WKWindowFeatures
    ) -> WKWebView? {
        if let url = action.request.url {
            Self.openExternally(url)
        }
        return nil
    }

    // MARK: - Helpers

    /// The main frame may only show our own HTML wrapper (or a blank page).
    private static func isOwnPage(_ url: URL) -> Bool {
        url.scheme == "about" || url.host == EmbedHTML.baseURL.host
    }

    private static func openExternally(_ url: URL) {
        guard let scheme = url.scheme?.lowercased(), externalSchemes.contains(scheme) else {
            NSLog("YouTubeFloat: blocked navigation to non-web URL scheme")
            return
        }
        NSWorkspace.shared.open(url)
    }
}
