import CommonCrypto
import Foundation
import Testing
@testable import YouTubeFloatCore

@Suite("ChromiumCookieCrypto")
struct ChromiumCookieCryptoTests {
    /// Chromium's published fallback key phrase (os_crypt_mac.mm), not anyone's credential.
    private let chromiumDefaultKeyPhrase = "peanuts"

    /// Encrypts the way Chromium does, so decryption is tested against a separate code path.
    private func encrypt(_ text: String, key: Data, hostHashFor host: String? = nil) throws -> Data {
        var plaintext = Data(text.utf8)
        if let host {
            plaintext = Data(SHA256.hash(of: Data(host.utf8))) + plaintext
        }
        let iv = Data(repeating: ChromiumCookieCrypto.ivByte, count: kCCBlockSizeAES128)
        var output = Data(count: plaintext.count + kCCBlockSizeAES128)
        var written = 0
        let status: Int32 = output.withUnsafeMutableBytes { out in
            plaintext.withUnsafeBytes { input in
                key.withUnsafeBytes { keyBuffer in
                    iv.withUnsafeBytes { ivBuffer in
                        CCCrypt(
                            CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES),
                            CCOptions(kCCOptionPKCS7Padding),
                            keyBuffer.baseAddress, keyBuffer.count, ivBuffer.baseAddress,
                            input.baseAddress, input.count,
                            out.baseAddress, out.count, &written
                        )
                    }
                }
            }
        }
        #expect(status == kCCSuccess)
        return ChromiumCookieCrypto.versionPrefix + output.prefix(written)
    }

    @Test("Derives Chromium's AES key from the stored key phrase", arguments: [
        ("peanuts", "d9a09d499b4e1b7461f28e67972c6dbd"),
        ("test-phrase", "b6257f76f67371bb12da535228ca04b1"),
    ])
    func derivesKnownKey(phrase: String, expected: String) throws {
        let key = try ChromiumCookieCrypto.deriveKey(keyPhrase: phrase)
        #expect(key.map { String(format: "%02x", $0) }.joined() == expected)
        #expect(key.count == ChromiumCookieCrypto.keyLength)
    }

    @Test("Round-trips a v10 cookie value")
    func decryptsV10() throws {
        let key = try ChromiumCookieCrypto.deriveKey(keyPhrase: chromiumDefaultKeyPhrase)
        let cookieValue = "AFmmF9-sample-login-value"
        let encrypted = try encrypt(cookieValue, key: key)
        #expect(try ChromiumCookieCrypto.decrypt(value: encrypted, key: key, host: ".youtube.com") == cookieValue)
    }

    @Test("Strips the host hash newer Chromium versions prepend")
    func stripsHostHash() throws {
        let key = try ChromiumCookieCrypto.deriveKey(keyPhrase: chromiumDefaultKeyPhrase)
        let host = ".youtube.com"
        let encrypted = try encrypt("value-123", key: key, hostHashFor: host)
        #expect(try ChromiumCookieCrypto.decrypt(value: encrypted, key: key, host: host) == "value-123")
    }

    @Test("Keeps plaintext that happens to start with the hash length")
    func keepsPlaintextWithoutHostHash() throws {
        let key = try ChromiumCookieCrypto.deriveKey(keyPhrase: chromiumDefaultKeyPhrase)
        let long = String(repeating: "a", count: 40)
        let encrypted = try encrypt(long, key: key)
        #expect(try ChromiumCookieCrypto.decrypt(value: encrypted, key: key, host: ".youtube.com") == long)
    }

    @Test("Returns an unencrypted value unchanged")
    func passesThroughPlaintext() throws {
        let key = try ChromiumCookieCrypto.deriveKey(keyPhrase: chromiumDefaultKeyPhrase)
        let value = Data("plain-value".utf8)
        #expect(try ChromiumCookieCrypto.decrypt(value: value, key: key, host: "x") == "plain-value")
    }

    @Test("Reports a failure for a value the key cannot decrypt")
    func failsWithWrongKey() throws {
        let key = try ChromiumCookieCrypto.deriveKey(keyPhrase: chromiumDefaultKeyPhrase)
        let wrong = try ChromiumCookieCrypto.deriveKey(keyPhrase: "other-phrase")
        let encrypted = try encrypt("fixture-value", key: key)
        #expect(throws: ChromiumCookieCrypto.Failure.self) {
            try ChromiumCookieCrypto.decrypt(value: encrypted, key: wrong, host: "x")
        }
    }

    @Test("Rejects a truncated ciphertext instead of crashing")
    func rejectsTruncated() throws {
        let key = try ChromiumCookieCrypto.deriveKey(keyPhrase: chromiumDefaultKeyPhrase)
        let truncated = ChromiumCookieCrypto.versionPrefix + Data([1, 2, 3])
        #expect(throws: ChromiumCookieCrypto.Failure.decryptionFailed) {
            try ChromiumCookieCrypto.decrypt(value: truncated, key: key, host: "x")
        }
    }
}
