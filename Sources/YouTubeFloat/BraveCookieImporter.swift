import Foundation
import Security
import SQLite3
import YouTubeFloatCore

/// Copies the user's existing YouTube session from their local Brave profile.
///
/// Everything happens on this Mac, in the user's own home folder: nothing is uploaded and
/// no cookie value is logged. The SQL asks only for YouTube's own rows, and every row is
/// then checked again by `CookieImportRules`, so the user's other sites — Google Mail and
/// Drive included — are never read or copied. macOS asks the user to allow Keychain access
/// the first time, because Brave encrypts its cookie values with a key kept there.
///
/// Deliberately not main-actor isolated: the Keychain prompt, the file copy and the SQLite
/// read all block, and must stay off the main thread.
enum BraveCookieImporter {
    private static let keychainService = "Brave Safe Storage"
    private static let loginCookieName = "LOGIN_INFO"
    /// Copied alongside the database so a mid-transaction profile still reads cleanly.
    private static let databaseSiblings = ["-journal", "-wal", "-shm"]
    /// Matches YouTube rows only, on a label boundary. No user input reaches this SQL.
    private static let youTubeHostClause = "(host_key = 'youtube.com' OR host_key LIKE '%.youtube.com')"

    struct Profile: Identifiable, Sendable {
        let id: String
        let displayName: String
        /// True when this profile holds a YouTube login cookie (read without decrypting).
        let hasYouTubeLogin: Bool
    }

    enum Failure: LocalizedError {
        case braveNotInstalled
        case keychainDenied
        case cannotReadCookies(String)
        case nothingImported

        var errorDescription: String? {
            switch self {
            case .braveNotInstalled:
                "Brave isn't installed, or it has no profiles in this user account."
            case .keychainDenied:
                "macOS didn't grant access to Brave's key in your Keychain, so the cookies "
                    + "couldn't be decrypted. Try again and choose Allow."
            case let .cannotReadCookies(detail):
                "Couldn't read Brave's cookie database: \(detail)"
            case .nothingImported:
                "No YouTube login was found in that Brave profile. Sign in to YouTube in "
                    + "Brave with that profile first, or pick a different one."
            }
        }
    }

    // MARK: - Public API (runs the blocking work off the main thread)

    /// Lists Brave profiles, the ones holding a YouTube login first.
    static func profiles() async throws -> [Profile] {
        try await offMainThread { try loadProfiles() }
    }

    /// Reads and decrypts the YouTube session cookies from `profile`.
    static func session(from profile: Profile) async throws -> [BrowserCookie] {
        try await offMainThread { try loadSession(from: profile) }
    }

    /// Runs blocking work on a dispatch thread rather than the cooperative pool: the
    /// Keychain prompt blocks until the user answers, which could be minutes, and
    /// parking a pool thread for that long starves other tasks.
    private static func offMainThread<T: Sendable>(
        _ work: @escaping @Sendable () throws -> T
    ) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(with: Result { try work() })
            }
        }
    }

    // MARK: - Profiles

    private static func loadProfiles() throws(Failure) -> [Profile] {
        let root = BrowserProfileLocator.braveRoot(home: URL.homeDirectory)
        let names = BrowserProfileLocator.displayNames(root: root)
        let found = BrowserProfileLocator.profileDirectories(in: root)
            .map { directory -> Profile in
                let id = directory.lastPathComponent
                return Profile(
                    id: id,
                    displayName: names[id] ?? id,
                    hasYouTubeLogin: hasYouTubeLogin(profileDirectory: directory)
                )
            }
            .sorted { ($0.hasYouTubeLogin ? 0 : 1, $0.id) < ($1.hasYouTubeLogin ? 0 : 1, $1.id) }
        guard !found.isEmpty else { throw .braveNotInstalled }
        return found
    }

    /// Checks for the login cookie by name only; values stay encrypted and unread.
    private static func hasYouTubeLogin(profileDirectory: URL) -> Bool {
        let sql = """
        SELECT COUNT(*) FROM cookies WHERE name = '\(loginCookieName)' AND \(youTubeHostClause)
        """
        guard let rows = try? readRows(profileDirectory: profileDirectory, sql: sql, columns: 1),
              let first = rows.first?.first else { return false }
        return first.integer > 0
    }

    // MARK: - Session

    private static func loadSession(from profile: Profile) throws(Failure) -> [BrowserCookie] {
        let phrase = try keychainKeyPhrase()
        guard let key = try? ChromiumCookieCrypto.deriveKey(keyPhrase: phrase) else {
            throw .keychainDenied
        }
        let directory = BrowserProfileLocator.braveRoot(home: URL.homeDirectory)
            .appending(path: profile.id)
        let sql = """
        SELECT host_key, name, encrypted_value, path, expires_utc, is_secure, is_httponly, value
        FROM cookies WHERE \(youTubeHostClause)
        """
        let rows = try readRows(profileDirectory: directory, sql: sql, columns: 8)
        // CookieImportRules re-checks every row's domain, so the SQL filter is not the
        // only thing keeping the user's other cookies out of the app.
        let cookies = rows.compactMap { row in
            CookieImportRules.cookie(from: chromiumRow(from: row)) { value, host in
                try? ChromiumCookieCrypto.decrypt(value: value, key: key, host: host)
            }
        }
        guard cookies.contains(where: { $0.name == loginCookieName }) else { throw .nothingImported }
        return cookies
    }

    private static func chromiumRow(from row: [Column]) -> ChromiumCookieRow {
        ChromiumCookieRow(
            host: row[0].text,
            name: row[1].text,
            encryptedValue: row[2].blob,
            plainValue: row[7].text,
            path: row[3].text,
            expiresUTC: row[4].integer,
            isSecure: row[5].integer != 0,
            isHTTPOnly: row[6].integer != 0
        )
    }

    /// Reads Brave's encryption key phrase from the login Keychain. macOS prompts the user
    /// and blocks until they answer — another reason this must not run on the main thread.
    private static func keychainKeyPhrase() throws(Failure) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess,
              let data = item as? Data,
              let phrase = String(data: data, encoding: .utf8)
        else {
            Log.session.error("Keychain read for the browser key failed: \(status, privacy: .public)")
            throw .keychainDenied
        }
        return phrase
    }

    // MARK: - SQLite

    enum Column {
        case integer(Int64)
        case text(String)
        case blob(Data)
        case null

        var text: String {
            if case let .text(value) = self {
                value
            } else {
                ""
            }
        }

        var integer: Int64 {
            if case let .integer(value) = self {
                value
            } else {
                0
            }
        }

        var blob: Data {
            if case let .blob(value) = self {
                value
            } else {
                Data()
            }
        }
    }

    /// Reads from a copy of the database, so an open Brave can't block the read
    /// and the original file is never modified.
    private static func readRows(
        profileDirectory: URL, sql: String, columns: Int
    ) throws(Failure) -> [[Column]] {
        let copy = try copyDatabase(from: profileDirectory)
        defer { removeCopy(copy) }

        var database: OpaquePointer?
        let path = BrowserProfileLocator.filePath(copy)
        guard sqlite3_open_v2(path, &database, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            let message = database.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "could not open"
            sqlite3_close(database)
            throw .cannotReadCookies(message)
        }
        defer { sqlite3_close(database) }

        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK else {
            throw .cannotReadCookies(String(cString: sqlite3_errmsg(database)))
        }
        defer { sqlite3_finalize(statement) }

        var rows: [[Column]] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rows.append((0 ..< columns).map { column(statement, Int32($0)) })
        }
        return rows
    }

    /// Copies the database and its journal siblings into a private temporary folder.
    private static func copyDatabase(from profileDirectory: URL) throws(Failure) -> URL {
        let name = BrowserProfileLocator.cookiesFileName
        let folder = URL.temporaryDirectory.appending(path: "ytfloat-\(UUID().uuidString)")
        let destination = folder.appending(path: name)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: profileDirectory.appending(path: name), to: destination)
            for suffix in databaseSiblings {
                let sibling = profileDirectory.appending(path: name + suffix)
                guard FileManager.default.fileExists(atPath: BrowserProfileLocator.filePath(sibling)) else {
                    continue
                }
                try? FileManager.default.copyItem(at: sibling, to: folder.appending(path: name + suffix))
            }
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw .cannotReadCookies(error.localizedDescription)
        }
        return destination
    }

    /// Removes the whole temporary folder, so no copy of the user's cookies is left behind.
    private static func removeCopy(_ databaseCopy: URL) {
        try? FileManager.default.removeItem(at: databaseCopy.deletingLastPathComponent())
    }

    private static func column(_ statement: OpaquePointer?, _ index: Int32) -> Column {
        switch sqlite3_column_type(statement, index) {
        case SQLITE_INTEGER:
            .integer(sqlite3_column_int64(statement, index))
        case SQLITE_TEXT:
            .text(String(cString: sqlite3_column_text(statement, index)))
        case SQLITE_BLOB:
            if let bytes = sqlite3_column_blob(statement, index) {
                .blob(Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, index))))
            } else {
                .null
            }
        default:
            .null
        }
    }
}
