import Foundation
import Testing
@testable import YouTubeFloatCore

@Suite("WatchHistory")
struct WatchHistoryTests {
    private let first = "dQw4w9WgXcQ"
    private let second = "jNQXAC9IVRw"
    private let day = Date(timeIntervalSince1970: 1_700_000_000)

    private func request(_ id: String, start: Int = 0) -> VideoRequest {
        VideoRequest(id: id, startSeconds: start)
    }

    // MARK: - Recording (acceptance criterion 18)

    @Test("Records a watched video")
    func recordsEntry() throws {
        let history = WatchHistory().recording(request(first), at: day)
        let entry = try #require(history.entries.first)
        #expect(history.entries.count == 1)
        #expect(entry.id == first)
        #expect(entry.lastWatched == day)
    }

    @Test("Re-watching moves the entry to the top instead of duplicating it")
    func doesNotDuplicate() throws {
        let later = day.addingTimeInterval(60)
        let history = WatchHistory()
            .recording(request(first), at: day)
            .recording(request(second), at: day.addingTimeInterval(30))
            .recording(request(first, start: 90), at: later)
        #expect(history.entries.count == 2)
        let top = try #require(history.entries.first)
        #expect(top.id == first)
        #expect(top.lastWatched == later)
        #expect(top.startSeconds == 90)
    }

    @Test("Keeps a re-watched entry's title rather than losing it")
    func keepsTitleOnRewatch() throws {
        let history = WatchHistory()
            .recording(request(first), at: day)
            .updatingDetails(id: first, title: "A title", thumbnailURL: "https://img/x.jpg")
            .recording(request(first), at: day.addingTimeInterval(10))
        let entry = try #require(history.entries.first)
        #expect(entry.title == "A title")
        #expect(entry.thumbnailURL == "https://img/x.jpg")
    }

    @Test("Refuses anything that is not a valid video id")
    func refusesInvalidID() {
        let history = WatchHistory().recording(request("not-an-id"), at: day)
        #expect(history.entries.isEmpty)
    }

    @Test("Keeps only the newest entries")
    func trimsToLimit() {
        var history = WatchHistory()
        // Distinct valid ids: 11 chars from the allowed set.
        for index in 0 ..< (WatchHistory.maxEntries + 20) {
            let id = String(format: "vid%08d", index)
            history = history.recording(request(id), at: day.addingTimeInterval(Double(index)))
        }
        #expect(history.entries.count == WatchHistory.maxEntries)
        // The newest recording is kept, the oldest dropped.
        #expect(history.entries.first?.id == String(format: "vid%08d", WatchHistory.maxEntries + 19))
        #expect(!history.entries.contains { $0.id == "vid00000000" })
    }

    // MARK: - Managing (criterion 21)

    @Test("Removes one entry and clears them all")
    func removesAndClears() {
        let history = WatchHistory()
            .recording(request(first), at: day)
            .recording(request(second), at: day)
        #expect(history.removing(id: first).entries.map(\.id) == [second])
        #expect(history.cleared().entries.isEmpty)
        // Removing something absent changes nothing.
        #expect(history.removing(id: "aaaaaaaaaaa").entries.count == 2)
    }

    @Test("Updating details of an unknown video changes nothing")
    func ignoresUnknownDetails() {
        let history = WatchHistory().recording(request(first), at: day)
        let updated = history.updatingDetails(id: second, title: "x", thumbnailURL: nil)
        #expect(updated == history)
    }

    // MARK: - Persistence (criterion 21, Data Schema)

    @Test("Survives a round trip through JSON")
    func roundTripsThroughJSON() throws {
        let history = WatchHistory()
            .recording(request(first, start: 42), at: day)
            .updatingDetails(id: first, title: "Title", thumbnailURL: "https://img/x.jpg")
        let data = try history.encoded()
        let decoded = try WatchHistory(json: data)
        #expect(decoded == history)
    }

    @Test("Treats a malformed file as empty rather than failing")
    func toleratesMalformedJSON() {
        #expect(WatchHistory(forgivingJSON: Data("not json".utf8)).entries.isEmpty)
        #expect(WatchHistory(forgivingJSON: Data()).entries.isEmpty)
    }

    @Test("Drops stored entries whose id is not a valid video id")
    func dropsInvalidStoredEntries() {
        let json = """
        [
          {"id":"\(first)","startSeconds":0,"lastWatched":0},
          {"id":"../../etc/passwd","startSeconds":0,"lastWatched":0},
          {"id":"short","startSeconds":0,"lastWatched":0}
        ]
        """
        let history = WatchHistory(forgivingJSON: Data(json.utf8))
        #expect(history.entries.map(\.id) == [first])
    }
}

@Suite("HistoryEntry display")
struct HistoryEntryDisplayTests {
    private let day = Date(timeIntervalSince1970: 1_700_000_000)

    @Test("Shows the title when there is one")
    func showsTitle() {
        let entry = HistoryEntry(id: "dQw4w9WgXcQ", title: "Me at the zoo", lastWatched: day)
        #expect(entry.displayTitle == "Me at the zoo")
    }

    @Test("Falls back to the video id when the title is missing or blank", arguments: [
        nil, "", "   ", "\n\t",
    ])
    func fallsBackToID(title: String?) {
        let entry = HistoryEntry(id: "dQw4w9WgXcQ", title: title, lastWatched: day)
        #expect(entry.displayTitle == "dQw4w9WgXcQ")
    }
}

@Suite("WatchHistory loading limits")
struct WatchHistoryLoadLimitTests {
    @Test("Caps the list when loading a file with far too many entries")
    func capsOnLoad() throws {
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        let entries = (0 ..< 1000).map { index in
            HistoryEntry(
                id: String(format: "vid%08d", index),
                lastWatched: day.addingTimeInterval(Double(index))
            )
        }
        let data = try JSONEncoder().encode(entries)
        let history = WatchHistory(forgivingJSON: data)
        #expect(history.entries.count == WatchHistory.maxEntries)
        // The newest survive the trim.
        #expect(history.entries.first?.id == "vid00000999")
    }
}
