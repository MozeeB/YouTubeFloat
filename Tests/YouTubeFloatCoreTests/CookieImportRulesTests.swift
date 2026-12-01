import Foundation
import Testing
@testable import YouTubeFloatCore

@Suite("CookieImportRules")
struct CookieImportRulesTests {
    @Test("Imports YouTube's own cookies", arguments: [
        ".youtube.com", "youtube.com", "www.youtube.com", "m.youtube.com",
    ])
    func importsYouTubeDomains(domain: String) {
        #expect(CookieImportRules.isImportable(domain: domain))
    }

    /// The user's wider Google session (Mail, Drive) must never be copied: YouTube
    /// carries its own auth cookies, so there is no reason to read the rest.
    @Test("Leaves every other site's cookies alone, Google's included", arguments: [
        ".google.com", "mail.google.com", "accounts.google.com", "drive.google.com",
        ".gstatic.com", "i.ytimg.com",
        ".bank.example", "evilyoutube.com", ".notgoogle.com", "youtube.com.evil.com",
        "facebook.com", "", ".", "google.com.attacker.net",
    ])
    func skipsOtherDomains(domain: String) {
        #expect(!CookieImportRules.isImportable(domain: domain))
    }

    @Test("Reads Chromium's expiry timestamps")
    func readsExpiry() throws {
        // 2025-01-01T00:00:00Z == 1735689600 unix == 13380163200000000 Chromium.
        let date = try #require(CookieImportRules.expiryDate(fromChromiumTimestamp: 13_380_163_200_000_000))
        #expect(abs(date.timeIntervalSince1970 - 1_735_689_600) < 1)
    }

    @Test("Treats zero and negative timestamps as session cookies", arguments: [Int64(0), -1])
    func zeroMeansSessionCookie(timestamp: Int64) {
        #expect(CookieImportRules.expiryDate(fromChromiumTimestamp: timestamp) == nil)
    }
}

@Suite("CookieImportRules.cookie(from:)")
struct CookieRowMappingTests {
    private let neverCalled: (Data, String) -> String? = { _, _ in
        Issue.record("decrypt must not run for a cookie that may not be imported")
        return nil
    }

    private func row(
        host: String = ".youtube.com",
        name: String = "LOGIN_INFO",
        encrypted: Data = Data([1]),
        plain: String = "",
        path: String = "/",
        expires: Int64 = 13_380_163_200_000_000,
        secure: Bool = true,
        httpOnly: Bool = true
    ) -> ChromiumCookieRow {
        ChromiumCookieRow(
            host: host, name: name, encryptedValue: encrypted, plainValue: plain,
            path: path, expiresUTC: expires, isSecure: secure, isHTTPOnly: httpOnly
        )
    }

    @Test("Maps a YouTube cookie, decrypting its value")
    func mapsYouTubeCookie() throws {
        let cookie = try #require(CookieImportRules.cookie(from: row()) { _, _ in "value" })
        #expect(cookie.name == "LOGIN_INFO")
        #expect(cookie.value == "value")
        #expect(cookie.domain == ".youtube.com")
        #expect(cookie.isSecure)
        #expect(cookie.isHTTPOnly)
    }

    @Test("Never decrypts or returns a cookie from another site", arguments: [
        ".google.com", "mail.google.com", ".bank.example", "evilyoutube.com",
        "youtube.com.evil.net", "accounts.google.com", "",
    ])
    func refusesOtherSites(host: String) {
        #expect(CookieImportRules.cookie(from: row(host: host), decrypt: neverCalled) == nil)
    }

    @Test("Skips a row whose value cannot be decrypted, rather than importing it empty")
    func skipsUndecryptableRow() {
        #expect(CookieImportRules.cookie(from: row()) { _, _ in nil } == nil)
        #expect(CookieImportRules.cookie(from: row()) { _, _ in "" } == nil)
    }

    @Test("Falls back to an unencrypted value when there is no encrypted one")
    func usesPlaintextValue() throws {
        let cookie = try #require(
            CookieImportRules.cookie(from: row(encrypted: Data(), plain: "plain"), decrypt: neverCalled)
        )
        #expect(cookie.value == "plain")
    }

    @Test("Passes the row's own host to decrypt, since the host is part of the plaintext")
    func passesHostToDecrypt() throws {
        var seenHost: String?
        _ = CookieImportRules.cookie(from: row(host: ".youtube.com")) { _, host in
            seenHost = host
            return "v"
        }
        #expect(seenHost == ".youtube.com")
    }

    @Test("Defaults an empty path and carries the expiry through")
    func fillsDefaults() throws {
        let cookie = try #require(CookieImportRules.cookie(from: row(path: "")) { _, _ in "v" })
        #expect(cookie.path == "/")
        #expect(cookie.expires != nil)
        let session = try #require(CookieImportRules.cookie(from: row(expires: 0)) { _, _ in "v" })
        #expect(session.expires == nil)
    }

    @Test("Builds HTTPCookie properties WebKit accepts")
    func buildsHTTPCookieProperties() throws {
        let cookie = try #require(CookieImportRules.cookie(from: row()) { _, _ in "v" })
        let http = try #require(HTTPCookie(properties: cookie.httpCookieProperties))
        #expect(http.name == "LOGIN_INFO")
        #expect(http.domain == ".youtube.com")
        #expect(http.isSecure)
    }
}
