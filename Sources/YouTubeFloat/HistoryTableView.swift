import AppKit

/// A table that reports Return and Delete.
///
/// These have to be handled by an `NSResponder` in the responder chain: a method on the
/// window controller is never called by AppKit, however convincing its signature looks.
final class HistoryTableView: NSTableView {
    private static let returnKeys: Set<UInt16> = [36, 76] // Return, keypad Enter
    private static let deleteKeys: Set<UInt16> = [51, 117] // Delete, forward delete

    var onReturn: (() -> Void)?
    var onDelete: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        if Self.returnKeys.contains(event.keyCode) {
            onReturn?()
        } else if Self.deleteKeys.contains(event.keyCode) {
            onDelete?()
        } else {
            super.keyDown(with: event)
        }
    }
}
