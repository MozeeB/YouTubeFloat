import AppKit
import WebKit
import YouTubeFloatCore

/// A web view that enforces `NavigationPolicy` for its context and shares the app's
/// persistent cookie store, so a sign-in in one web view applies to the other.
final class PolicyWebView: WKWebView, WKNavigationDelegate, WKUIDelegate {
    /// WebKit reports "frame load interrupted by policy change" with this domain and code
    /// whenever our policy cancels a navigation. It is not a real load failure.
    private static let webKitErrorDomain = "WebKitErrorDomain"
    private static let frameLoadInterruptedCode = 102

    /// Shortest gap between two browser hand-offs; a script clicking links in a loop
    /// must not be able to spray tabs at the user.
    private static let externalOpenInterval: TimeInterval = 1
    private static var lastExternalOpen = Date.distantPast

    private let context: NavigationPolicy.Context
    /// Called when a top-level page fails to load for a real reason (offline, DNS…).
    var onLoadFailure: (() -> Void)?
    /// Called when the page tries to go to Google's sign-in (player context only).
    var onSignInRequested: (() -> Void)?
    /// Called after each committed main-frame navigation, with the host being shown.
    var onHostChanged: ((String) -> Void)?

    init(context: NavigationPolicy.Context, userScripts: [WKUserScript] = []) {
        self.context = context
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.mediaTypesRequiringUserActionForPlayback = []
        config.preferences.isElementFullscreenEnabled = true
        userScripts.forEach(config.userContentController.addUserScript)
        super.init(frame: .zero, configuration: config)
        navigationDelegate = self
        uiDelegate = self
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // MARK: - WKNavigationDelegate

    func webView(
        _: WKWebView,
        decidePolicyFor action: WKNavigationAction,
        decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = action.request.url else { return decisionHandler(.cancel) }
        let isMainFrame = action.targetFrame?.isMainFrame ?? true
        switch NavigationPolicy.decide(url: url, isMainFrame: isMainFrame, context: context) {
        case .allow:
            decisionHandler(.allow)
        case .openExternally:
            // Only a click opens the browser; a script redirect is cancelled silently,
            // so a page can't spam the user's browser with new windows.
            if action.navigationType == .linkActivated {
                Self.openExternally(url)
            } else {
                Log.web.notice("Cancelled a page-initiated navigation away from the player")
            }
            decisionHandler(.cancel)
        case .openSignIn:
            onSignInRequested?()
            decisionHandler(.cancel)
        case .block:
            Log.web.notice("Blocked navigation to a non-web URL scheme")
            decisionHandler(.cancel)
        }
    }

    func webView(_ webView: WKWebView, didCommit _: WKNavigation!) {
        if let host = webView.url?.host {
            onHostChanged?(host)
        }
    }

    func webView(_: WKWebView, didFail _: WKNavigation!, withError error: Error) {
        handleFailure(error)
    }

    func webView(_: WKWebView, didFailProvisionalNavigation _: WKNavigation!, withError error: Error) {
        handleFailure(error)
    }

    private func handleFailure(_ error: Error) {
        let nsError = error as NSError
        guard !Self.isCancellation(nsError) else { return }
        // Log the domain and code only: error messages can embed the failing URL.
        Log.web.error("Load failed: \(nsError.domain, privacy: .public) \(nsError.code, privacy: .public)")
        onLoadFailure?()
    }

    /// Hands a URL to the default browser, no more than once per interval.
    private static func openExternally(_ url: URL) {
        let now = Date()
        guard now.timeIntervalSince(lastExternalOpen) >= externalOpenInterval else {
            Log.web.notice("Rate-limited a repeated request to open the browser")
            return
        }
        lastExternalOpen = now
        NSWorkspace.shared.open(url)
    }

    /// Cancellations happen when a newer load, or our own policy, replaces this one.
    static func isCancellation(_ error: NSError) -> Bool {
        if error.domain == NSURLErrorDomain, error.code == NSURLErrorCancelled {
            return true
        }
        return error.domain == webKitErrorDomain && error.code == frameLoadInterruptedCode
    }

    // MARK: - WKUIDelegate

    /// Pop-ups (target=_blank) never open inside the app; web links go to the default browser.
    func webView(
        _: WKWebView,
        createWebViewWith _: WKWebViewConfiguration,
        for action: WKNavigationAction,
        windowFeatures _: WKWindowFeatures
    ) -> WKWebView? {
        // Same rule as the main path: only a click reaches the browser, so a script
        // calling window.open() in a loop can't spray tabs at the user.
        guard action.navigationType == .linkActivated,
              let url = action.request.url,
              NavigationPolicy.isWebURL(url) else { return nil }
        Self.openExternally(url)
        return nil
    }
}
