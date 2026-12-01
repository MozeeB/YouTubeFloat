import AppKit

/// Holds the web view with the drag bar above it, and reveals the bar whenever the
/// pointer is anywhere over the panel. The tracking has to live here: a tracking area
/// only ever covers its own view, so one on the 26pt bar would never see the video area.
final class PanelContentView: NSView {
    private let dragBar: DragBar
    private var trackingArea: NSTrackingArea?

    init(webView: NSView, dragBar: DragBar) {
        self.dragBar = dragBar
        super.init(frame: .zero)
        webView.translatesAutoresizingMaskIntoConstraints = false
        dragBar.translatesAutoresizingMaskIntoConstraints = false
        addSubview(webView)
        addSubview(dragBar)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: topAnchor),
            webView.bottomAnchor.constraint(equalTo: bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: trailingAnchor),
            dragBar.topAnchor.constraint(equalTo: topAnchor),
            dragBar.leadingAnchor.constraint(equalTo: leadingAnchor),
            dragBar.trailingAnchor.constraint(equalTo: trailingAnchor),
            dragBar.heightAnchor.constraint(equalToConstant: DragBar.height),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with _: NSEvent) {
        dragBar.setVisible(true)
    }

    override func mouseExited(with _: NSEvent) {
        dragBar.setVisible(false)
    }
}
