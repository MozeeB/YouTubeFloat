import Foundation

/// The title and thumbnail for a video, from YouTube's public oEmbed endpoint.
///
/// This is the only request the app makes itself; it carries the video id and nothing
/// else — no cookies, no account, no identifying details.
public struct VideoDetails: Equatable, Sendable {
    public let title: String
    public let thumbnailURL: String?

    public init(title: String, thumbnailURL: String?) {
        self.title = title
        self.thumbnailURL = thumbnailURL
    }
}

public enum OEmbed {
    static let endpoint = "https://www.youtube.com/oembed"
    static let watchURLPrefix = "https://www.youtube.com/watch?v="

    /// The lookup URL for a video, or nil when the id is not a valid video id.
    public static func requestURL(forVideoID id: String) -> URL? {
        guard YouTubeURLParser.isValidID(id) else { return nil }
        var components = URLComponents(string: endpoint)
        components?.queryItems = [
            URLQueryItem(name: "url", value: watchURLPrefix + id),
            URLQueryItem(name: "format", value: "json"),
        ]
        return components?.url
    }

    /// Reads the fields the history list needs; any other field is ignored.
    public static func details(fromJSON data: Data) -> VideoDetails? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let title = object["title"] as? String,
              !title.isEmpty else { return nil }
        let thumbnail = object["thumbnail_url"] as? String
        return VideoDetails(title: title, thumbnailURL: thumbnail)
    }
}
