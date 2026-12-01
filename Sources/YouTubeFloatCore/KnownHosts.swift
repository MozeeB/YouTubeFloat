import Foundation

/// Host names the app treats specially, in one place so the navigation policy,
/// the session store and the cookie import can't drift apart.
public enum KnownHosts {
    public static let youTubeWatch = "www.youtube.com"
    /// Hosts that may serve the watch page in the player panel.
    public static let player = ["youtube.com", "m.youtube.com", "music.youtube.com"]
    /// EU cookie-consent page YouTube may redirect through before the video.
    public static let consent = "consent.youtube.com"
    /// Google's own account pages: the only hosts allowed in the sign-in window.
    public static let signIn = ["accounts.google.com", "accounts.youtube.com", "www.youtube.com"]
    /// Registrable domains cleared by "Sign out": deliberately wider than what is
    /// imported, so signing out leaves nothing of the session behind.
    public static let session = ["youtube.com", "google.com", "gstatic.com", "ytimg.com"]
    /// Domains whose cookies may be copied from another browser. Narrow on purpose:
    /// YouTube holds its own auth cookies, so the user's other Google sessions
    /// (Mail, Drive) are never read.
    public static let importable = ["youtube.com"]
}

/// Matches a host against a domain on label boundaries, so `evilyoutube.com`
/// never matches `youtube.com` the way a plain `hasSuffix` would.
public enum HostMatcher {
    public static func matches(host: String, domain: String) -> Bool {
        let host = host.lowercased()
        let domain = domain.lowercased()
        return host == domain || host.hasSuffix("." + domain)
    }

    public static func matchesAny(host: String, domains: [String]) -> Bool {
        domains.contains { matches(host: host, domain: $0) }
    }
}
