import Foundation

/// A video the player should load.
public struct VideoRequest: Equatable, Sendable {
    public let id: String
    public let startSeconds: Int

    public init(id: String, startSeconds: Int) {
        self.id = id
        self.startSeconds = startSeconds
    }
}

/// Turns user-pasted text into a `VideoRequest`, or nil when it is not a YouTube video.
public enum YouTubeURLParser {
    static let idLength = 11
    /// Longest start-time string accepted ("99h59m59s" is 9); stops Int overflow on crafted links.
    static let maxStartTimeLength = 12
    private static let idCharacters = CharacterSet(
        charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-"
    )
    private static let fullHosts: Set<String> = [
        "youtube.com", "m.youtube.com", "music.youtube.com", "youtube-nocookie.com",
    ]
    private static let shortHost = "youtu.be"
    private static let idPathPrefixes = ["shorts", "embed", "live", "v"]

    public static func parse(_ input: String) -> VideoRequest? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        if isValidID(text) {
            return VideoRequest(id: text, startSeconds: 0)
        }
        guard let components = urlComponents(from: text),
              let id = extractID(from: components),
              isValidID(id)
        else {
            return nil
        }
        let items = components.queryItems ?? []
        let rawStart = items.first { $0.name == "t" || $0.name == "start" }?.value
        return VideoRequest(id: id, startSeconds: parseStartTime(rawStart))
    }

    static func isValidID(_ candidate: String) -> Bool {
        candidate.count == idLength
            && candidate.unicodeScalars.allSatisfy { idCharacters.contains($0) }
    }

    private static func urlComponents(from text: String) -> URLComponents? {
        let hasScheme = text.range(of: "^[A-Za-z][A-Za-z0-9+.-]*://", options: .regularExpression) != nil
        let withScheme = hasScheme ? text : "https://\(text)"
        guard let components = URLComponents(string: withScheme),
              let scheme = components.scheme?.lowercased(),
              scheme == "https" || scheme == "http"
        else {
            return nil
        }
        return components
    }

    private static func extractID(from components: URLComponents) -> String? {
        guard var host = components.host?.lowercased() else { return nil }
        if host.hasPrefix("www.") {
            host.removeFirst(4)
        }

        let segments = components.path.split(separator: "/").map(String.init)

        if host == shortHost {
            return segments.first
        }
        guard fullHosts.contains(host) else { return nil }

        if segments.first == "watch" {
            return components.queryItems?.first { $0.name == "v" }?.value
        }
        if segments.count >= 2, idPathPrefixes.contains(segments[0]) {
            return segments[1]
        }
        return nil
    }

    /// Converts a YouTube start-time value into whole seconds.
    ///
    /// Formats seen in real links: "90", "90s", "1m30s", "1h2m3s".
    /// Anything missing, empty, negative or unparseable must return 0
    /// (play from the beginning) rather than failing the whole link.
    static func parseStartTime(_ input: String?) -> Int {
        guard let raw = input?.lowercased(), !raw.isEmpty, raw.count <= maxStartTimeLength else { return 0 }
        let unitSeconds: [Character: Int] = ["h": 3600, "m": 60, "s": 1]
        var total = 0
        var digits = ""
        for char in raw {
            if char.isASCII, char.isNumber {
                digits.append(char)
            } else if let multiplier = unitSeconds[char], let value = Int(digits) {
                total += value * multiplier
                digits = ""
            } else {
                return 0 // unknown character, sign, or unit with no number
            }
        }
        // Trailing digits with no unit ("90", "1m30") count as seconds.
        if !digits.isEmpty {
            guard let value = Int(digits) else { return 0 }
            total += value
        }
        return total
    }
}
