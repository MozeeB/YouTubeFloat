import Foundation
import Testing
@testable import YouTubeFloatCore

@Suite("BrowserProfileLocator")
struct BrowserProfileLocatorTests {
    /// Builds a fake Brave tree in a temporary folder and returns its home directory.
    private func makeFakeBrave(profiles: [String: String?]) throws -> URL {
        let home = URL.temporaryDirectory.appending(path: "ytfloat-tests-\(UUID().uuidString)")
        let root = BrowserProfileLocator.braveRoot(home: home)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        var cache: [String: Any] = [:]
        for (name, displayName) in profiles {
            let directory = root.appending(path: name)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try Data().write(to: directory.appending(path: BrowserProfileLocator.cookiesFileName))
            if let displayName {
                cache[name] = ["name": displayName]
            }
        }
        let state = try JSONSerialization.data(withJSONObject: ["profile": ["info_cache": cache]])
        try state.write(to: root.appending(path: BrowserProfileLocator.localStateFileName))
        return home
    }

    @Test("Builds a path FileManager can open, despite the space in the folder name")
    func pathIsNotPercentEncoded() throws {
        let home = try makeFakeBrave(profiles: ["Profile 1": "Work"])
        defer { try? FileManager.default.removeItem(at: home) }
        let path = BrowserProfileLocator.filePath(BrowserProfileLocator.braveRoot(home: home))
        #expect(!path.contains("%20"))
        #expect(path.contains("Application Support"))
        #expect(FileManager.default.fileExists(atPath: path))
    }

    @Test("Finds every profile folder that has a cookie database")
    func findsProfiles() throws {
        let home = try makeFakeBrave(profiles: ["Profile 1": "Work", "Profile 2": "Personal"])
        defer { try? FileManager.default.removeItem(at: home) }
        let root = BrowserProfileLocator.braveRoot(home: home)
        let found = BrowserProfileLocator.profileDirectories(in: root).map(\.lastPathComponent)
        #expect(found == ["Profile 1", "Profile 2"])
    }

    @Test("Skips folders with no cookie database")
    func skipsFoldersWithoutCookies() throws {
        let home = try makeFakeBrave(profiles: ["Profile 1": "Work"])
        defer { try? FileManager.default.removeItem(at: home) }
        let root = BrowserProfileLocator.braveRoot(home: home)
        try FileManager.default.createDirectory(
            at: root.appending(path: "Crashpad"), withIntermediateDirectories: true
        )
        #expect(BrowserProfileLocator.profileDirectories(in: root).count == 1)
    }

    @Test("Reads the profile names Brave shows the user")
    func readsDisplayNames() throws {
        let home = try makeFakeBrave(profiles: ["Profile 1": "Work", "Profile 2": "Personal"])
        defer { try? FileManager.default.removeItem(at: home) }
        let names = BrowserProfileLocator.displayNames(root: BrowserProfileLocator.braveRoot(home: home))
        #expect(names == ["Profile 1": "Work", "Profile 2": "Personal"])
    }

    @Test("Returns no profiles when Brave isn't installed")
    func handlesMissingBrave() {
        let root = BrowserProfileLocator.braveRoot(home: URL.temporaryDirectory.appending(path: "nope-\(UUID())"))
        #expect(BrowserProfileLocator.profileDirectories(in: root).isEmpty)
        #expect(BrowserProfileLocator.displayNames(root: root).isEmpty)
    }
}
