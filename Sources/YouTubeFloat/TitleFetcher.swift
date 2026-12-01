import Foundation
import YouTubeFloatCore

/// Looks up video titles from YouTube's public oEmbed endpoint.
///
/// This is the only request the app makes on its own. It sends the video id and nothing
/// else: no cookies (an ephemeral session is used), no account, no identifying details.
/// A failed lookup is not an error the user needs to see — the entry keeps showing its id.
enum TitleFetcher {
    private static let timeout: TimeInterval = 10

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.timeoutIntervalForRequest = timeout
        return URLSession(configuration: configuration)
    }()

    static func details(forVideoID id: String) async -> VideoDetails? {
        guard let url = OEmbed.requestURL(forVideoID: id) else { return nil }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                // 401/404 here just means the video is private or gone.
                return nil
            }
            return OEmbed.details(fromJSON: data)
        } catch {
            Log.web.info("Title lookup failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}
