import Foundation
import Testing
@testable import YouTubeFloatCore

@Suite("WatchURL")
struct WatchURLTests {
    private let id = "dQw4w9WgXcQ"

    private func query(_ url: URL) -> [String: String] {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }

    @Test("Builds a youtube.com watch URL with the video and start time")
    func buildsWatchURL() throws {
        let url = try #require(WatchURL.make(for: VideoRequest(id: id, startSeconds: 42)))
        #expect(url.scheme == "https")
        #expect(url.host == "www.youtube.com")
        #expect(url.path == "/watch")
        #expect(query(url) == ["v": id, "t": "42s"])
    }

    @Test("Clamps a negative start time to zero")
    func clampsNegativeStart() throws {
        let url = try #require(WatchURL.make(for: VideoRequest(id: id, startSeconds: -10)))
        #expect(query(url)["t"] == "0s")
    }

    @Test("Rejects an ID that is not a valid YouTube ID", arguments: [
        "\"><script>x</script>", "short", "../../etc/passwd", "",
    ])
    func rejectsInvalidID(badID: String) {
        #expect(WatchURL.make(for: VideoRequest(id: badID, startSeconds: 0)) == nil)
    }
}
