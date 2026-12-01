import Foundation

/// One video the user has watched in the app.
public struct HistoryEntry: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    /// Looked up from YouTube's oEmbed endpoint; nil until that succeeds, or if it fails.
    public var title: String?
    public var thumbnailURL: String?
    /// Where playback started, so re-opening resumes at the same point.
    public var startSeconds: Int
    public var lastWatched: Date

    public init(
        id: String, title: String? = nil, thumbnailURL: String? = nil,
        startSeconds: Int = 0, lastWatched: Date
    ) {
        self.id = id
        self.title = title
        self.thumbnailURL = thumbnailURL
        self.startSeconds = startSeconds
        self.lastWatched = lastWatched
    }

    /// What the list shows: the title when known, otherwise the bare video id.
    public var displayTitle: String {
        guard let title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return id
        }
        return title
    }
}
