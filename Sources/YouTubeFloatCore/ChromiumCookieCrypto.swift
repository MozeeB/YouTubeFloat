import CommonCrypto
import Foundation

/// Decrypts cookie values stored by a Chromium browser (Brave, Chrome, Edge…) on macOS.
///
/// Chromium encrypts each cookie value with AES-128-CBC. The key is PBKDF2-SHA1 over a
/// key phrase kept in the login Keychain; the salt, iteration count and IV are constants
/// baked into Chromium. This only ever runs on files in the user's own home folder.
public enum ChromiumCookieCrypto {
    /// Chromium's constants (chrome/browser/os_crypt/os_crypt_mac.mm).
    static let salt = "saltysalt"
    static let iterations: UInt32 = 1003
    static let keyLength = 16
    /// The IV is 16 spaces.
    static let ivByte: UInt8 = 0x20
    /// Marks a value encrypted with the v10 scheme; anything else is stored in the clear.
    static let versionPrefix = Data("v10".utf8)
    /// Chromium 130+ prefixes the plaintext with a SHA-256 hash of the cookie's host.
    static let domainHashLength = 32

    public enum Failure: Error, Equatable {
        case keyDerivationFailed
        case decryptionFailed
        case notUTF8
    }

    /// Derives the AES key from the key phrase Chromium stores in the Keychain ("Brave Safe Storage").
    public static func deriveKey(keyPhrase: String) throws(Failure) -> Data {
        var key = Data(count: keyLength)
        let saltBytes = Array(salt.utf8)
        let phraseBytes = Array(keyPhrase.utf8)
        let status: Int32 = key.withUnsafeMutableBytes { keyBuffer in
            CCKeyDerivationPBKDF(
                CCPBKDFAlgorithm(kCCPBKDF2),
                phraseBytes, phraseBytes.count,
                saltBytes, saltBytes.count,
                CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA1),
                iterations,
                keyBuffer.bindMemory(to: UInt8.self).baseAddress, keyLength
            )
        }
        guard status == kCCSuccess else { throw .keyDerivationFailed }
        return key
    }

    /// Decrypts one stored cookie value. A value with no `v10` prefix is already plaintext.
    public static func decrypt(value: Data, key: Data, host: String) throws(Failure) -> String {
        guard value.starts(with: versionPrefix) else {
            guard let text = String(data: value, encoding: .utf8) else { throw .notUTF8 }
            return text
        }
        let ciphertext = value.dropFirst(versionPrefix.count)
        let plaintext = try decryptCBC(ciphertext: Data(ciphertext), key: key)
        return try text(from: plaintext, host: host)
    }

    /// Strips the host-hash prefix newer Chromium versions prepend to the plaintext.
    static func text(from plaintext: Data, host: String) throws(Failure) -> String {
        if plaintext.count > domainHashLength,
           plaintext.prefix(domainHashLength) == Data(SHA256.hash(of: Data(host.utf8)))
        {
            guard let text = String(data: plaintext.dropFirst(domainHashLength), encoding: .utf8) else {
                throw .notUTF8
            }
            return text
        }
        guard let text = String(data: plaintext, encoding: .utf8) else { throw .notUTF8 }
        return text
    }

    static func decryptCBC(ciphertext: Data, key: Data) throws(Failure) -> Data {
        guard !ciphertext.isEmpty, ciphertext.count % kCCBlockSizeAES128 == 0 else {
            throw .decryptionFailed
        }
        let iv = Data(repeating: ivByte, count: kCCBlockSizeAES128)
        var output = Data(count: ciphertext.count + kCCBlockSizeAES128)
        var decryptedCount = 0
        let status: Int32 = output.withUnsafeMutableBytes { outputBuffer in
            ciphertext.withUnsafeBytes { inputBuffer in
                key.withUnsafeBytes { keyBuffer in
                    iv.withUnsafeBytes { ivBuffer in
                        CCCrypt(
                            CCOperation(kCCDecrypt),
                            CCAlgorithm(kCCAlgorithmAES),
                            CCOptions(kCCOptionPKCS7Padding),
                            keyBuffer.baseAddress, keyBuffer.count,
                            ivBuffer.baseAddress,
                            inputBuffer.baseAddress, inputBuffer.count,
                            outputBuffer.baseAddress, outputBuffer.count,
                            &decryptedCount
                        )
                    }
                }
            }
        }
        guard status == kCCSuccess else { throw .decryptionFailed }
        return output.prefix(decryptedCount)
    }
}

/// Minimal SHA-256 so Core stays free of CryptoKit's platform availability rules.
enum SHA256 {
    static func hash(of data: Data) -> [UInt8] {
        var digest = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        data.withUnsafeBytes { buffer in
            _ = CC_SHA256(buffer.baseAddress, CC_LONG(buffer.count), &digest)
        }
        return digest
    }
}
