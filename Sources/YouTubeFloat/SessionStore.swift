import WebKit
import YouTubeFloatCore

/// Tracks whether the user is signed in to YouTube, using WebKit's persistent cookie store.
/// The app never reads cookie values; it only checks that YouTube's login cookie exists.
@MainActor
final class SessionStore {
    private static let loginCookieName = "LOGIN_INFO"
    private static let youTubeDomain = "youtube.com"

    private let dataStore = WKWebsiteDataStore.default()
    private(set) var isSignedIn = false

    var cookieStore: WKHTTPCookieStore {
        dataStore.httpCookieStore
    }

    func refresh() async {
        let cookies = await dataStore.httpCookieStore.allCookies()
        isSignedIn = cookies.contains { cookie in
            // Chromium-style cookies carry a leading dot; HostMatcher wants a bare host.
            let host = cookie.domain.hasPrefix(".") ? String(cookie.domain.dropFirst()) : cookie.domain
            return cookie.name == Self.loginCookieName
                && HostMatcher.matches(host: host, domain: Self.youTubeDomain)
        }
        Log.session.info("Signed in: \(self.isSignedIn, privacy: .public)")
    }

    /// Deletes all website data (cookies, storage) for the YouTube session domains.
    func signOut() async {
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        let records = await dataStore.dataRecords(ofTypes: types)
        let sessionRecords = records.filter {
            HostMatcher.matchesAny(host: $0.displayName, domains: KnownHosts.session)
        }
        await dataStore.removeData(ofTypes: types, for: sessionRecords)
        await refresh()
    }
}
