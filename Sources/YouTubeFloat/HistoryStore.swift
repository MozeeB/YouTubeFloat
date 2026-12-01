import Foundation
import YouTubeFloatCore

/// Holds the watch history and keeps it on disk.
///
/// The file lives in the app's own Application Support folder and is written
/// atomically, so an interrupted save can't leave a half-written list behind.
@MainActor
final class HistoryStore {
    private static let folderName = "YouTubeFloat"
    private static let fileName = "history.json"

    private(set) var history: WatchHistory
    /// Called whenever the list changes, so an open window can refresh.
    var onChange: (() -> Void)?

    init() {
        history = Self.load()
    }

    // MARK: - Changes

    func record(_ request: VideoRequest) {
        apply(history.recording(request))
    }

    func updateDetails(id: String, details: VideoDetails) {
        apply(history.updatingDetails(id: id, title: details.title, thumbnailURL: details.thumbnailURL))
    }

    func remove(id: String) {
        apply(history.removing(id: id))
    }

    func clear() {
        apply(history.cleared())
    }

    private func apply(_ updated: WatchHistory) {
        guard updated != history else { return }
        history = updated
        save()
        onChange?()
    }

    // MARK: - Disk

    private static var fileURL: URL? {
        guard let support = try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: true
        ) else { return nil }
        let folder = support.appending(path: folderName)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: fileName)
    }

    private static func load() -> WatchHistory {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return WatchHistory() }
        // A damaged file reads as an empty history rather than stopping the app.
        return WatchHistory(forgivingJSON: data)
    }

    private func save() {
        guard let url = Self.fileURL else { return }
        do {
            try history.encoded().write(to: url, options: .atomic)
        } catch {
            Log.session.error("Couldn't save history: \(error.localizedDescription, privacy: .public)")
        }
    }
}
