import Foundation

/// One cookie read from another browser's store, before it is handed to WebKit.
public struct BrowserCookie: Equatable, Sendable {
    public let name: String
    public let value: String
    public let domain: String
    public let path: String
    public let expires: Date?
    public let isSecure: Bool
    public let isHTTPOnly: Bool

    public init(
        name: String, value: String, domain: String, path: String,
        expires: Date?, isSecure: Bool, isHTTPOnly: Bool
    ) {
        self.name = name
        self.value = value
        self.domain = domain
        self.path = path
        self.expires = expires
        self.isSecure = isSecure
        self.isHTTPOnly = isHTTPOnly
    }

    /// The property dictionary for a Foundation `HTTPCookie`.
    public var httpCookieProperties: [HTTPCookiePropertyKey: Any] {
        var properties: [HTTPCookiePropertyKey: Any] = [
            .name: name, .value: value, .domain: domain, .path: path,
        ]
        properties[.expires] = expires
        if isSecure {
            properties[.secure] = "TRUE"
        }
        if isHTTPOnly {
            properties[HTTPCookiePropertyKey("HttpOnly")] = "YES"
        }
        return properties
    }
}

/// One row as it comes out of a Chromium cookie database, before any filtering.
public struct ChromiumCookieRow: Equatable, Sendable {
    public let host: String
    public let name: String
    public let encryptedValue: Data
    public let plainValue: String
    public let path: String
    public let expiresUTC: Int64
    public let isSecure: Bool
    public let isHTTPOnly: Bool

    public init(
        host: String, name: String, encryptedValue: Data, plainValue: String,
        path: String, expiresUTC: Int64, isSecure: Bool, isHTTPOnly: Bool
    ) {
        self.host = host
        self.name = name
        self.encryptedValue = encryptedValue
        self.plainValue = plainValue
        self.path = path
        self.expiresUTC = expiresUTC
        self.isSecure = isSecure
        self.isHTTPOnly = isHTTPOnly
    }
}

/// Rules for which of another browser's cookies the app may copy, and how to read
/// Chromium's rows. Pure logic, because this is the boundary that keeps every other
/// site's cookies — mail, banking — out of the app.
public enum CookieImportRules {
    /// Chromium counts microseconds from 1601-01-01 (the Windows epoch).
    static let windowsEpochOffset: TimeInterval = 11_644_473_600
    static let microsecondsPerSecond: TimeInterval = 1_000_000
    /// Chromium writes 0 for a session cookie that has no expiry.
    static let sessionCookieTimestamp: Int64 = 0
    static let defaultPath = "/"

    /// Only YouTube's own cookies are ever copied. YouTube carries its full auth set
    /// (LOGIN_INFO, SID, SAPISID, __Secure-*PSID) on its own domain, so the account-wide
    /// google.com cookies — which also cover Mail and Drive — are never read.
    public static func isImportable(domain: String) -> Bool {
        let host = domain.hasPrefix(".") ? String(domain.dropFirst()) : domain
        guard !host.isEmpty else { return false }
        return HostMatcher.matchesAny(host: host, domains: KnownHosts.importable)
    }

    /// Converts one database row into a cookie to import, or nil to skip it.
    ///
    /// `decrypt` returns nil when a value cannot be decrypted; such rows are skipped
    /// rather than imported empty. Every row is checked against `isImportable` here,
    /// so no caller can bypass the domain limit.
    public static func cookie(
        from row: ChromiumCookieRow,
        decrypt: (Data, String) -> String?
    ) -> BrowserCookie? {
        guard isImportable(domain: row.host) else { return nil }
        let value: String? = if !row.encryptedValue.isEmpty {
            decrypt(row.encryptedValue, row.host)
        } else {
            row.plainValue
        }
        guard let value, !value.isEmpty else { return nil }
        return BrowserCookie(
            name: row.name,
            value: value,
            domain: row.host,
            path: row.path.isEmpty ? defaultPath : row.path,
            expires: expiryDate(fromChromiumTimestamp: row.expiresUTC),
            isSecure: row.isSecure,
            isHTTPOnly: row.isHTTPOnly
        )
    }

    /// Converts a Chromium `expires_utc` value; nil means a session cookie.
    public static func expiryDate(fromChromiumTimestamp timestamp: Int64) -> Date? {
        guard timestamp > sessionCookieTimestamp else { return nil }
        let seconds = TimeInterval(timestamp) / microsecondsPerSecond - windowsEpochOffset
        return Date(timeIntervalSince1970: seconds)
    }
}
