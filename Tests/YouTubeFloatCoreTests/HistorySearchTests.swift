import Foundation
import Testing
@testable import YouTubeFloatCore

@Suite("History search")
struct HistorySearchTests {
    private let day = Date(timeIntervalSince1970: 1_700_000_000)

    private func history() -> WatchHistory {
        WatchHistory()
            .recording(VideoRequest(id: "dQw4w9WgXcQ", startSeconds: 0), at: day)
            .updatingDetails(id: "dQw4w9WgXcQ", title: "Beginner's Guide to Café Crème", thumbnailURL: nil)
            .recording(VideoRequest(id: "jNQXAC9IVRw", startSeconds: 0), at: day.addingTimeInterval(10))
            .updatingDetails(id: "jNQXAC9IVRw", title: "Me at the zoo", thumbnailURL: nil)
            .recording(VideoRequest(id: "aaaaaaaaaaa", startSeconds: 0), at: day.addingTimeInterval(20))
    }

    @Test("An empty query shows everything, newest first")
    func emptyQueryShowsAll() {
        #expect(history().search("").count == 3)
        #expect(history().search("   ").first?.id == "aaaaaaaaaaa")
    }

    @Test("Matches titles regardless of case", arguments: ["zoo", "ZOO", "Me At The Zoo"])
    func matchesTitleIgnoringCase(query: String) {
        #expect(history().search(query).map(\.id) == ["jNQXAC9IVRw"])
    }

    @Test("Matches titles regardless of accents", arguments: ["cafe", "CAFÉ", "creme", "crème"])
    func matchesTitleIgnoringAccents(query: String) {
        #expect(history().search(query).map(\.id) == ["dQw4w9WgXcQ"])
    }

    @Test("Matches the video id, so an untitled entry is still findable")
    func matchesVideoID() {
        #expect(history().search("jNQXAC").map(\.id) == ["jNQXAC9IVRw"])
        #expect(history().search("aaaaa").map(\.id) == ["aaaaaaaaaaa"])
    }

    @Test("Returns nothing when nothing matches")
    func noMatches() {
        #expect(history().search("zzzzz").isEmpty)
    }

    @Test("Keeps newest-first order among matches")
    func keepsOrder() {
        let results = history().search("e")
        #expect(results.map(\.id) == ["jNQXAC9IVRw", "dQw4w9WgXcQ"])
    }
}
