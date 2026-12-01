import AppKit
import YouTubeFloatCore

/// A normal window listing watched videos, with a search field that filters as you type.
/// Double-click or Return plays the selected entry; Delete or the row menu removes it.
@MainActor
final class HistoryWindowController: NSObject, NSWindowDelegate, NSTableViewDataSource,
    NSTableViewDelegate, NSSearchFieldDelegate
{
    private static let windowSize = NSSize(width: 560, height: 520)
    private static let rowHeight: CGFloat = 56
    private static let padding: CGFloat = 12

    private let store: HistoryStore
    private let onPlay: (HistoryEntry) -> Void

    private let window: NSWindow
    private let searchField = NSSearchField()
    private let tableView = HistoryTableView()
    private let emptyLabel = NSTextField(labelWithString: "")
    private let thumbnails = ThumbnailCache()
    private var results: [HistoryEntry] = []

    init(store: HistoryStore, onPlay: @escaping (HistoryEntry) -> Void) {
        self.store = store
        self.onPlay = onPlay
        window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.windowSize),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        super.init()
        window.title = "History"
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        window.contentView = makeContentView()
    }

    /// Subscribes and reloads every time, so reopening the window never shows a stale list.
    func show() {
        store.onChange = { [weak self] in self?.reload() }
        reload()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(searchField)
    }

    // MARK: - Layout

    private func makeContentView() -> NSView {
        searchField.placeholderString = "Search your history"
        searchField.delegate = self
        searchField.translatesAutoresizingMaskIntoConstraints = false

        tableView.headerView = nil
        tableView.rowHeight = Self.rowHeight
        tableView.style = .inset
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.doubleAction = #selector(playSelected)
        tableView.menu = makeRowMenu()
        tableView.onReturn = { [weak self] in self?.playSelected() }
        tableView.onDelete = { [weak self] in self?.removeSelected() }
        tableView.addTableColumn(NSTableColumn(identifier: NSUserInterfaceItemIdentifier("entry")))

        let scrollView = NSScrollView()
        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        emptyLabel.alignment = .center
        emptyLabel.textColor = .secondaryLabelColor
        emptyLabel.maximumNumberOfLines = 0
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView()
        container.addSubview(searchField)
        container.addSubview(scrollView)
        container.addSubview(emptyLabel)
        let padding = Self.padding
        NSLayoutConstraint.activate([
            searchField.topAnchor.constraint(equalTo: container.topAnchor, constant: padding),
            searchField.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: padding),
            searchField.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -padding),
            scrollView.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: padding),
            scrollView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            emptyLabel.centerXAnchor.constraint(equalTo: scrollView.centerXAnchor),
            emptyLabel.widthAnchor.constraint(lessThanOrEqualTo: scrollView.widthAnchor, constant: -40),
            emptyLabel.centerYAnchor.constraint(equalTo: scrollView.centerYAnchor),
        ])
        return container
    }

    private func makeRowMenu() -> NSMenu {
        let menu = NSMenu()
        let play = NSMenuItem(title: "Play", action: #selector(playClickedRow), keyEquivalent: "")
        let remove = NSMenuItem(title: "Remove from History", action: #selector(removeClickedRow), keyEquivalent: "")
        [play, remove].forEach {
            $0.target = self
            menu.addItem($0)
        }
        return menu
    }

    // MARK: - Data

    /// Reloads while keeping the selected row selected: thumbnails and titles arrive
    /// after the list is shown, and losing the selection mid-click would act on the
    /// wrong entry.
    private func reload() {
        let selectedID = selectedEntry()?.id
        results = store.history.search(searchField.stringValue)
        tableView.reloadData()
        if let selectedID, let row = results.firstIndex(where: { $0.id == selectedID }) {
            tableView.selectRowIndexes([row], byExtendingSelection: false)
        }
        updateEmptyState()
    }

    /// Refreshes one row only, so an arriving thumbnail doesn't rebuild the whole table.
    private func reloadRow(forVideoID id: String) {
        guard let row = results.firstIndex(where: { $0.id == id }) else { return }
        tableView.reloadData(forRowIndexes: [row], columnIndexes: [0])
    }

    private func updateEmptyState() {
        if store.history.entries.isEmpty {
            emptyLabel.stringValue = "Nothing watched yet.\nOpen a video and it will appear here."
        } else if results.isEmpty {
            emptyLabel.stringValue = "No videos match “\(searchField.stringValue)”."
        } else {
            emptyLabel.stringValue = ""
        }
        emptyLabel.isHidden = emptyLabel.stringValue.isEmpty
    }

    func controlTextDidChange(_: Notification) {
        reload()
    }

    // MARK: - Table

    func numberOfRows(in _: NSTableView) -> Int { results.count }

    func tableView(_: NSTableView, viewFor _: NSTableColumn?, row: Int) -> NSView? {
        guard row < results.count else { return nil }
        let entry = results[row]
        let image = thumbnails.image(for: entry.id, url: entry.thumbnailURL) { [weak self] id in
            self?.reloadRow(forVideoID: id)
        }
        return HistoryRowView(entry: entry, thumbnail: image)
    }

    // MARK: - Actions

    private func selectedEntry() -> HistoryEntry? {
        let row = tableView.selectedRow
        guard row >= 0, row < results.count else { return nil }
        return results[row]
    }

    /// The row the context menu was opened on, which is not always the selected one.
    private func clickedEntry() -> HistoryEntry? {
        let row = tableView.clickedRow
        guard row >= 0, row < results.count else { return selectedEntry() }
        return results[row]
    }

    @objc private func playSelected() {
        guard let entry = selectedEntry() else { return }
        onPlay(entry)
    }

    @objc private func playClickedRow() {
        guard let entry = clickedEntry() else { return }
        onPlay(entry)
    }

    @objc private func removeClickedRow() {
        guard let entry = clickedEntry() else { return }
        store.remove(id: entry.id)
    }

    private func removeSelected() {
        guard let entry = selectedEntry() else { return }
        store.remove(id: entry.id)
    }

    func windowWillClose(_: Notification) {
        // Stop refreshing a hidden window; show() subscribes again.
        store.onChange = nil
    }
}

/// One row: thumbnail, title, and when it was watched.
private final class HistoryRowView: NSTableCellView {
    private static let thumbnailSize = NSSize(width: 80, height: 45)
    private static let dateFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter
    }()

    private let thumbnailView = NSImageView()

    init(entry: HistoryEntry, thumbnail: NSImage?) {
        super.init(frame: .zero)
        thumbnailView.image = thumbnail
        thumbnailView.imageScaling = .scaleProportionallyUpOrDown
        thumbnailView.wantsLayer = true
        thumbnailView.layer?.cornerRadius = 4
        thumbnailView.layer?.masksToBounds = true
        thumbnailView.translatesAutoresizingMaskIntoConstraints = false

        let title = NSTextField(labelWithString: entry.displayTitle)
        title.font = .systemFont(ofSize: 13, weight: .medium)
        title.lineBreakMode = .byTruncatingTail
        title.translatesAutoresizingMaskIntoConstraints = false

        let watched = Self.dateFormatter.localizedString(for: entry.lastWatched, relativeTo: Date())
        let subtitle = NSTextField(labelWithString: watched)
        subtitle.font = .systemFont(ofSize: 11)
        subtitle.textColor = .secondaryLabelColor
        subtitle.translatesAutoresizingMaskIntoConstraints = false

        addSubview(thumbnailView)
        addSubview(title)
        addSubview(subtitle)
        NSLayoutConstraint.activate([
            thumbnailView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            thumbnailView.centerYAnchor.constraint(equalTo: centerYAnchor),
            thumbnailView.widthAnchor.constraint(equalToConstant: Self.thumbnailSize.width),
            thumbnailView.heightAnchor.constraint(equalToConstant: Self.thumbnailSize.height),
            title.leadingAnchor.constraint(equalTo: thumbnailView.trailingAnchor, constant: 10),
            title.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            title.topAnchor.constraint(equalTo: thumbnailView.topAnchor, constant: 2),
            subtitle.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            subtitle.trailingAnchor.constraint(equalTo: title.trailingAnchor),
            subtitle.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 4),
        ])
        updatePlaceholderColor()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// A cgColor doesn't follow the system appearance, so it is set again on a change.
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updatePlaceholderColor()
    }

    private func updatePlaceholderColor() {
        guard thumbnailView.image == nil else {
            thumbnailView.layer?.backgroundColor = nil
            return
        }
        effectiveAppearance.performAsCurrentDrawingAppearance {
            thumbnailView.layer?.backgroundColor = NSColor.quaternaryLabelColor.cgColor
        }
    }
}
