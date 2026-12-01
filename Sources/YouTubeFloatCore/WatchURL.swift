import Foundation

/// Builds the youtube.com watch-page URL the player loads as its top-level page.
///
/// The watch page (not an embed) is used because only a top-level youtube.com page
/// receives the first-party login cookie; WebKit's tracking prevention strips it from
/// iframes, and YouTube rejects a top-level /embed/ page (errors 152/153).
public enum WatchURL {
    public static let host = "www.youtube.com"

    public static func make(for request: VideoRequest) -> URL? {
        // VideoRequest has a public init: re-validate before building a URL from the ID.
        guard YouTubeURLParser.isValidID(request.id) else { return nil }
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = "/watch"
        components.queryItems = [
            URLQueryItem(name: "v", value: request.id),
            URLQueryItem(name: "t", value: "\(max(0, request.startSeconds))s"),
        ]
        return components.url
    }
}
