import Foundation

/// Locates a Chromium browser's profile folders under a home directory.
///
/// Kept here, away from AppKit, so the path handling is unit-tested: the folder name
/// contains a space, and a percent-encoded path silently fails every `FileManager` check.
public enum BrowserProfileLocator {
    public static let braveRelativePath = "Library/Application Support/BraveSoftware/Brave-Browser"
    public static let cookiesFileName = "Cookies"
    public static let localStateFileName = "Local State"

    public static func braveRoot(home: URL) -> URL {
        home.appending(path: braveRelativePath)
    }

    /// A filesystem path `FileManager` and SQLite can actually open (never percent-encoded).
    public static func filePath(_ url: URL) -> String {
        url.path(percentEncoded: false)
    }

    /// Names the profile folders inside `root` that hold a cookie database.
    public static func profileDirectories(in root: URL, using manager: FileManager = .default) -> [URL] {
        guard let entries = try? manager.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else {
            return []
        }
        return entries
            .filter { manager.fileExists(atPath: filePath($0.appending(path: cookiesFileName))) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Reads profile folder → display name from Brave's `Local State` file.
    public static func displayNames(root: URL) -> [String: String] {
        guard let data = try? Data(contentsOf: root.appending(path: localStateFileName)),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let profile = json["profile"] as? [String: Any],
              let cache = profile["info_cache"] as? [String: Any] else { return [:] }
        return cache.compactMapValues { ($0 as? [String: Any])?["name"] as? String }
    }
}
