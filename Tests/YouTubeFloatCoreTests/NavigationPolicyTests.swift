import Foundation
import Testing
@testable import YouTubeFloatCore

@Suite("NavigationPolicy")
struct NavigationPolicyTests {
    private func decide(
        _ string: String,
        mainFrame: Bool = true,
        _ context: NavigationPolicy.Context = .player
    ) -> NavigationPolicy.Decision {
        NavigationPolicy.decide(url: URL(string: string)!, isMainFrame: mainFrame, context: context)
    }

    // MARK: Player panel, main frame

    @Test("Player allows YouTube watch pages", arguments: [
        "https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=0s",
        "https://youtube.com/watch?v=dQw4w9WgXcQ",
        "https://consent.youtube.com/m?continue=x",
        "about:blank",
    ])
    func playerAllowsWatch(url: String) {
        #expect(decide(url) == .allow)
    }

    @Test("Player sends other web pages to the browser", arguments: [
        "https://www.youtube.com/@SomeChannel",
        "https://www.youtube.com/embed/dQw4w9WgXcQ",
        "https://ads.example.com/landing",
        "http://youtubefloat.local/x",
        "https://evil.com/embed/x",
        "https://www.youtube.com.evil.com/watch?v=dQw4w9WgXcQ",
    ])
    func playerOpensOthersExternally(url: String) {
        #expect(decide(url) == .openExternally)
    }

    @Test("Player hands YouTube's own Sign in button to the sign-in window", arguments: [
        "https://accounts.google.com/ServiceLogin?service=youtube",
        "https://accounts.youtube.com/x",
    ])
    func playerOpensSignIn(url: String) {
        #expect(decide(url) == .openSignIn)
    }

    // MARK: Sign-in window, main frame

    @Test("Sign-in allows Google and YouTube sign-in hosts", arguments: [
        "https://accounts.google.com/ServiceLogin?service=youtube",
        "https://accounts.youtube.com/accounts/SetSID",
        "https://www.youtube.com/",
    ])
    func signInAllowsGoogle(url: String) {
        #expect(decide(url, .signIn) == .allow)
    }

    @Test("Sign-in sends other sites to the browser, lookalikes included", arguments: [
        "https://example.com/",
        "http://accounts.google.com/",
        "https://evilgoogle.com/",
        "https://accounts.google.com.evil.net/",
        "https://notyoutube.com/",
        "https://sites.google.com/view/fake-login",
    ])
    func signInOpensOthersExternally(url: String) {
        #expect(decide(url, .signIn) == .openExternally)
    }

    @Test("The player never loads a watch page over plain http")
    func playerRequiresHTTPS() {
        #expect(decide("http://www.youtube.com/watch?v=dQw4w9WgXcQ") == .openExternally)
    }

    @Test("A URL with no scheme is blocked, never handed to the system")
    func blocksSchemelessURL() {
        let url = URL(string: "not-a-url")!
        #expect(NavigationPolicy.decide(url: url, isMainFrame: true, context: .player) == .block)
        #expect(!NavigationPolicy.isWebURL(url))
    }

    // MARK: Subframes and schemes (both contexts)

    @Test("Subframes may load web, blob and data content but not other schemes")
    func subframes() {
        #expect(decide("https://googleads.g.doubleclick.net/x", mainFrame: false) == .allow)
        #expect(decide("blob:https://www.youtube.com/abc", mainFrame: false) == .allow)
        #expect(decide("about:blank", mainFrame: false) == .allow)
        #expect(decide("file:///etc/passwd", mainFrame: false) == .block)
        #expect(decide("smb://server/share", mainFrame: false) == .block)
    }

    @Test("Non-web schemes are blocked, never handed to the OS", arguments: [
        "smb://server/share", "file:///etc/passwd", "javascript:alert(1)", "zoommtg://join",
    ])
    func blocksNonWebSchemes(url: String) {
        #expect(decide(url) == .block)
        #expect(decide(url, .signIn) == .block)
    }

    @Test("Only http(s) URLs count as web URLs")
    func webURLs() {
        #expect(NavigationPolicy.isWebURL(URL(string: "https://example.com")!))
        #expect(NavigationPolicy.isWebURL(URL(string: "HTTP://example.com")!))
        #expect(!NavigationPolicy.isWebURL(URL(string: "about:blank")!))
        #expect(!NavigationPolicy.isWebURL(URL(string: "smb://server")!))
    }
}
