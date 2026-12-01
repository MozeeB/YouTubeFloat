import Foundation

/// Builds the tiny HTML page the web view loads to show the YouTube embed.
public enum EmbedHTML {
    public static let embedHost = "https://www.youtube-nocookie.com"
    /// Origin the page pretends to be served from; YouTube's embed rejects pages with no origin.
    public static let baseURL = URL(string: "https://youtubefloat.local/")!

    static let blankPage = "<!doctype html><html><body style=\"background:#000\"></body></html>"

    public static func make(for request: VideoRequest) -> String {
        // Re-check here: VideoRequest has a public init, and only a valid ID is safe to interpolate.
        guard YouTubeURLParser.isValidID(request.id) else { return blankPage }
        let start = max(0, request.startSeconds)
        let src = "\(embedHost)/embed/\(request.id)?autoplay=1&playsinline=1&rel=0&start=\(start)"
        return """
        <!doctype html>
        <html>
        <head>
        <meta name="viewport" content="width=device-width,initial-scale=1">
        <style>
          html, body { margin: 0; height: 100%; background: #000; overflow: hidden; }
          iframe { position: absolute; inset: 0; width: 100%; height: 100%; border: 0; }
        </style>
        </head>
        <body>
        <iframe src="\(src)"
          referrerpolicy="strict-origin-when-cross-origin"
          allow="autoplay; encrypted-media; picture-in-picture; fullscreen"
          allowfullscreen></iframe>
        </body>
        </html>
        """
    }
}
