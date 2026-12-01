import AppKit

/// A thin strip across the top of the panel that moves the window.
///
/// The panel's content is a web view, which consumes every mouse event, so
/// `isMovableByWindowBackground` alone never gets a drag. This view sits above the
/// web view and hands its drags to the window. `PanelContentView` reveals it whenever
/// the pointer is over the panel, so it doesn't cover the video while watching.
final class DragBar: NSView {
    static let height: CGFloat = 26
    private static let fadeDuration = 0.15
    private static let gripSize = NSSize(width: 44, height: 4)

    /// Called on a double-click. Set by the owner so hiding also stops playback.
    var onDoubleClick: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        alphaValue = 0
        layer?.backgroundColor = NSColor(calibratedWhite: 0, alpha: 0.55).cgColor
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // MARK: - Dragging

    override func mouseDown(with event: NSEvent) {
        // performDrag runs its own event loop and consumes the matching mouse-up,
        // so a double-click has to be caught here rather than in mouseUp.
        if event.clickCount == 2 {
            onDoubleClick?()
            return
        }
        window?.performDrag(with: event)
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }

    // MARK: - Reveal

    func setVisible(_ visible: Bool) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.fadeDuration
            animator().alphaValue = visible ? 1 : 0
        }
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let grip = NSRect(
            x: (bounds.width - Self.gripSize.width) / 2,
            y: (bounds.height - Self.gripSize.height) / 2,
            width: Self.gripSize.width,
            height: Self.gripSize.height
        )
        NSColor(calibratedWhite: 1, alpha: 0.5).setFill()
        NSBezierPath(
            roundedRect: grip,
            xRadius: Self.gripSize.height / 2,
            yRadius: Self.gripSize.height / 2
        ).fill()
    }
}
