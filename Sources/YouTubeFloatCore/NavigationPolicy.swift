import Foundation

/// Decides what a web view may load. Pure logic so it can be unit-tested without WebKit.
public enum NavigationPolicy {
    public enum Context: Sendable {
        /// The floating video panel: only YouTube watch pages.
        case player
        /// The sign-in window: only Google / YouTube account pages.
        case signIn
    }

    public enum Decision: Equatable, Sendable {
        case allow
        /// Cancel here and open in the user's default browser.
        case openExternally
        /// Cancel here and show the app's sign-in window (YouTube's own "Sign in" button).
        case openSignIn
        /// Cancel and do nothing (non-web scheme, or a page trying to navigate us away).
        case block
    }

    private static let webSchemes: Set<String> = ["https", "http"]
    /// Schemes the YouTube page uses for its own nested frames and media.
    private static let subframeSchemes: Set<String> = ["https", "about", "blob", "data"]
    private static let watchPath = "/watch"
    private static let accountHosts = ["accounts.google.com", "accounts.youtube.com"]

    public static func decide(url: URL, isMainFrame: Bool, context: Context) -> Decision {
        guard let scheme = url.scheme?.lowercased() else { return .block }
        if !isMainFrame {
            return subframeSchemes.contains(scheme) ? .allow : .block
        }
        if scheme == "about" {
            return .allow
        }
        guard webSchemes.contains(scheme) else { return .block }
        if isAllowedMainFrame(url, scheme: scheme, context: context) {
            return .allow
        }
        if context == .player, let host = url.host, HostMatcher.matchesAny(host: host, domains: accountHosts) {
            return .openSignIn
        }
        return .openExternally
    }

    /// True for http(s) URLs: the only kind ever handed to the default browser.
    public static func isWebURL(_ url: URL) -> Bool {
        url.scheme.map { webSchemes.contains($0.lowercased()) } ?? false
    }

    private static func isAllowedMainFrame(_ url: URL, scheme: String, context: Context) -> Bool {
        guard scheme == "https", let host = url.host?.lowercased() else { return false }
        switch context {
        case .player:
            if host == KnownHosts.consent {
                return true
            }
            return HostMatcher.matchesAny(host: host, domains: KnownHosts.player)
                && url.path == watchPath
        case .signIn:
            return KnownHosts.signIn.contains(host)
        }
    }
}
