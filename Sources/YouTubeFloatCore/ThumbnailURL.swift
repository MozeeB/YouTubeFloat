import Foundation

/// Validates thumbnail URLs before anything fetches them.
///
/// A thumbnail URL arrives from a network response and is then stored in a plain JSON
/// file the user (or anything else on the machine) can edit. Checking only the host is
/// not enough: `file://ytimg.com/Users/me/.ssh/id_rsa` has an allowed host and would make
/// URLSession read that local file. The scheme must be checked too.
public enum ThumbnailURL {
    public static let allowedHosts = ["ytimg.com", "youtube.com", "ggpht.com", "googleusercontent.com"]
    static let requiredScheme = "https"

    public static func validated(_ string: String?) -> URL? {
        guard let string, let url = URL(string: string),
              url.scheme?.lowercased() == requiredScheme,
              let host = url.host,
              HostMatcher.matchesAny(host: host, domains: allowedHosts) else { return nil }
        return url
    }
}
