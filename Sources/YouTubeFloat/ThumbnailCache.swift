import AppKit
import YouTubeFloatCore

/// Loads thumbnail images once each and remembers the outcome.
///
/// Both an in-flight set and a failure set are needed: the table reloads whenever a
/// title or image arrives, and without them every reload would start another request
/// for each row still waiting, and retry every failure forever.
@MainActor
final class ThumbnailCache {
    private var images: [String: NSImage] = [:]
    private var inFlight: Set<String> = []
    private var failed: Set<String> = []

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.timeoutIntervalForRequest = 10
        return URLSession(configuration: configuration)
    }()

    /// The cached image, or nil while it loads. `onLoad` runs only when one arrives.
    func image(for id: String, url urlString: String?, onLoad: @escaping (String) -> Void) -> NSImage? {
        if let image = images[id] {
            return image
        }
        guard !inFlight.contains(id), !failed.contains(id) else { return nil }
        // ThumbnailURL rejects non-https and non-YouTube hosts, so a hand-edited
        // history file can't make this read a local file.
        guard let url = ThumbnailURL.validated(urlString) else {
            failed.insert(id)
            return nil
        }
        inFlight.insert(id)
        Task { [weak self] in
            let image = await Self.load(url)
            guard let self else { return }
            inFlight.remove(id)
            if let image {
                images[id] = image
                onLoad(id)
            } else {
                failed.insert(id)
            }
        }
        return nil
    }

    private static func load(_ url: URL) async -> NSImage? {
        guard let (data, response) = try? await session.data(from: url),
              let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
        return NSImage(data: data)
    }
}
