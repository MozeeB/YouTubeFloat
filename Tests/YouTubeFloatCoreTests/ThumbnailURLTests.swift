import Foundation
import Testing
@testable import YouTubeFloatCore

@Suite("ThumbnailURL")
struct ThumbnailURLTests {
    @Test("Accepts YouTube's own https image hosts", arguments: [
        "https://i.ytimg.com/vi/abc/hqdefault.jpg",
        "https://ytimg.com/x.jpg",
        "https://yt3.ggpht.com/a/b.jpg",
        "https://lh3.googleusercontent.com/x",
    ])
    func acceptsImageHosts(string: String) {
        #expect(ThumbnailURL.validated(string) != nil)
    }

    /// A thumbnail URL is read back from an editable file on disk, so a non-https
    /// scheme must never be fetched: file:// with an allowed host would otherwise
    /// read an arbitrary local file.
    @Test("Refuses anything that is not https, even on an allowed host", arguments: [
        "file://ytimg.com/Users/me/.ssh/id_rsa",
        "file:///etc/passwd",
        "http://i.ytimg.com/vi/abc/hq.jpg",
        "javascript:alert(1)",
        "data:image/png;base64,AAAA",
        "ftp://ytimg.com/x.jpg",
    ])
    func refusesNonHTTPS(string: String) {
        #expect(ThumbnailURL.validated(string) == nil)
    }

    @Test("Refuses hosts that only look like YouTube's", arguments: [
        "https://evilytimg.com/x.jpg",
        "https://ytimg.com.attacker.net/x.jpg",
        "https://attacker.net/x.jpg",
    ])
    func refusesLookalikeHosts(string: String) {
        #expect(ThumbnailURL.validated(string) == nil)
    }

    @Test("Refuses nothing and nonsense", arguments: [nil, "", "not a url", "   "])
    func refusesEmpty(string: String?) {
        #expect(ThumbnailURL.validated(string) == nil)
    }
}
