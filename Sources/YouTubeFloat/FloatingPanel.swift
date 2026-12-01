import AppKit

/// A panel that stays on every desktop (Space), floats over full-screen apps,
/// and never takes focus away from the app the user is working in.
final class FloatingPanel: NSPanel {
    static let defaultSize = NSSize(width: 480, height: 270)
    static let screenMargin: CGFloat = 24
    static let frameAutosaveName = "YouTubeFloatPanel"

    init() {
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.defaultSize),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        configureFloating()
        configureAppearance()
        placeWindow()
    }

    private func configureFloating() {
        isFloatingPanel = true
        level = .floating
        // canJoinAllSpaces: visible on every desktop.
        // fullScreenAuxiliary: allowed on top of another app's full-screen Space.
        // stationary: does not slide away with the Space-switch animation.
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        isReleasedWhenClosed = false
    }

    private func configureAppearance() {
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        backgroundColor = .black
        contentAspectRatio = Self.defaultSize
        minSize = NSSize(width: 240, height: 135)
    }

    private func placeWindow() {
        // Restores the last frame if one was saved; otherwise bottom-right corner.
        if setFrameUsingName(Self.frameAutosaveName) {
            setFrameAutosaveName(Self.frameAutosaveName)
            return
        }
        setFrameAutosaveName(Self.frameAutosaveName)
        guard let visible = NSScreen.main?.visibleFrame else { return }
        let origin = NSPoint(
            x: visible.maxX - Self.defaultSize.width - Self.screenMargin,
            y: visible.minY + Self.screenMargin
        )
        setFrameOrigin(origin)
    }

    /// Toggles between floating above all windows and behaving like a normal window.
    func setAlwaysOnTop(_ enabled: Bool) {
        level = enabled ? .floating : .normal
    }

    /// A non-activating panel still needs to accept clicks for the YouTube controls.
    override var canBecomeKey: Bool {
        true
    }
}
