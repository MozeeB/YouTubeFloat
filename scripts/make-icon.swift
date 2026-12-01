// Draws the app icon and writes AppIcon.icns. Run via scripts/make-icon.sh.
// Generic play-in-a-floating-window mark; deliberately not any service's branding.
import AppKit
import Foundation

let sizes = [16, 32, 64, 128, 256, 512, 1024]
let outputDirectory = URL(fileURLWithPath: CommandLine.arguments[1])

func drawIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()
    guard let context = NSGraphicsContext.current?.cgContext else { fatalError("no context") }
    context.setShouldAntialias(true)
    context.interpolationQuality = .high

    // macOS icons sit inset inside their canvas.
    let inset = size * 0.09
    let rect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let corner = rect.width * 0.225

    // Background: deep slate gradient.
    let background = NSBezierPath(roundedRect: rect, xRadius: corner, yRadius: corner)
    background.addClip()
    let gradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.17, green: 0.18, blue: 0.22, alpha: 1),
        NSColor(calibratedRed: 0.07, green: 0.07, blue: 0.09, alpha: 1),
    ])
    gradient?.draw(in: rect, angle: -90)

    // A second, offset pane: the "floating window" idea.
    let paneInset = rect.width * 0.17
    let pane = CGRect(
        x: rect.minX + paneInset,
        y: rect.minY + paneInset * 0.78,
        width: rect.width - paneInset * 1.55,
        height: rect.height - paneInset * 1.8
    )
    let paneRadius = pane.width * 0.11
    NSColor(calibratedWhite: 1, alpha: 0.10).setFill()
    NSBezierPath(
        roundedRect: pane.offsetBy(dx: rect.width * 0.055, dy: -rect.height * 0.045),
        xRadius: paneRadius, yRadius: paneRadius
    ).fill()

    NSColor(calibratedRed: 0.10, green: 0.10, blue: 0.12, alpha: 1).setFill()
    let frontPane = NSBezierPath(roundedRect: pane, xRadius: paneRadius, yRadius: paneRadius)
    frontPane.fill()
    NSColor(calibratedWhite: 1, alpha: 0.22).setStroke()
    frontPane.lineWidth = max(1, size * 0.006)
    frontPane.stroke()

    // Play triangle, centred in the front pane.
    let playHeight = pane.height * 0.46
    let playWidth = playHeight * 0.88
    let centre = CGPoint(x: pane.midX + playWidth * 0.08, y: pane.midY)
    let play = NSBezierPath()
    play.move(to: CGPoint(x: centre.x - playWidth / 2, y: centre.y + playHeight / 2))
    play.line(to: CGPoint(x: centre.x - playWidth / 2, y: centre.y - playHeight / 2))
    play.line(to: CGPoint(x: centre.x + playWidth / 2, y: centre.y))
    play.close()
    play.lineJoinStyle = .round
    play.lineWidth = playWidth * 0.18
    NSColor(calibratedRed: 0.98, green: 0.30, blue: 0.33, alpha: 1).setFill()
    NSColor(calibratedRed: 0.98, green: 0.30, blue: 0.33, alpha: 1).setStroke()
    play.fill()
    play.stroke()

    image.unlockFocus()
    return image
}

try? FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
for size in sizes {
    for scale in [1, 2] {
        let pixels = size * scale
        guard pixels <= 1024 else { continue }
        let image = drawIcon(size: CGFloat(pixels))
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { continue }
        let suffix = scale == 1 ? "" : "@2x"
        let name = "icon_\(size)x\(size)\(suffix).png"
        try png.write(to: outputDirectory.appending(path: name))
    }
}

print("wrote iconset to \(outputDirectory.path)")
