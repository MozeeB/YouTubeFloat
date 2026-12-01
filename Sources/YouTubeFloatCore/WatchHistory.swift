import Foundation

/// The list of videos watched in the app, newest first.
///
/// A value type: every change returns a new history, so there is no shared mutable
/// state and the store can swap one value for another atomically.
public struct WatchHistory: Equatable, Sendable {
    /// Older entries are dropped beyond this, so the file cannot grow without bound.
    public static let maxEntries = 200

    public private(set) var entries: [HistoryEntry]

    public init(entries: [HistoryEntry] = []) {
        // The cap applies on load too: a hand-edited file must not grow the list
        // without bound just because it skipped `recording`.
        self.entries = Array(Self.ordered(entries).prefix(Self.maxEntries))
    }

    // MARK: - Changes

    /// Records a watched video. Re-watching updates the existing entry and moves it to
    /// the top, keeping the title already looked up for it, rather than duplicating it.
    public func recording(_ request: VideoRequest, at date: Date = Date()) -> WatchHistory {
        guard YouTubeURLParser.isValidID(request.id) else { return self }
        var updated = entries.filter { $0.id != request.id }
        let existing = entries.first { $0.id == request.id }
        updated.insert(
            HistoryEntry(
                id: request.id,
                title: existing?.title,
                thumbnailURL: existing?.thumbnailURL,
                startSeconds: request.startSeconds,
                lastWatched: date
            ),
            at: 0
        )
        return WatchHistory(entries: updated)
    }

    /// Fills in the title and thumbnail once they have been looked up.
    public func updatingDetails(id: String, title: String?, thumbnailURL: String?) -> WatchHistory {
        guard entries.contains(where: { $0.id == id }) else { return self }
        let updated = entries.map { entry -> HistoryEntry in
            guard entry.id == id else { return entry }
            var copy = entry
            copy.title = title ?? entry.title
            copy.thumbnailURL = thumbnailURL ?? entry.thumbnailURL
            return copy
        }
        return WatchHistory(entries: updated)
    }

    public func removing(id: String) -> WatchHistory {
        WatchHistory(entries: entries.filter { $0.id != id })
    }

    public func cleared() -> WatchHistory {
        WatchHistory()
    }

    // MARK: - Search

    /// Entries whose title or id contains `query`, ignoring case and accents.
    /// An empty query returns everything.
    public func search(_ query: String) -> [HistoryEntry] {
        let needle = Self.normalized(query)
        guard !needle.isEmpty else { return entries }
        return entries.filter { entry in
            Self.normalized(entry.title ?? "").contains(needle)
                || Self.normalized(entry.id).contains(needle)
        }
    }

    private static func normalized(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    private static func ordered(_ entries: [HistoryEntry]) -> [HistoryEntry] {
        entries.sorted { $0.lastWatched > $1.lastWatched }
    }
}

// MARK: - Persistence

public extension WatchHistory {
    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(entries)
    }

    init(json data: Data) throws {
        let decoded = try JSONDecoder().decode([HistoryEntry].self, from: data)
        self.init(entries: decoded.filter { YouTubeURLParser.isValidID($0.id) })
    }

    /// A history file that cannot be read is treated as empty: losing the list is
    /// better than refusing to start.
    init(forgivingJSON data: Data) {
        self = (try? WatchHistory(json: data)) ?? WatchHistory()
    }
}
