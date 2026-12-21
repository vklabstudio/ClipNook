import AppKit

let size = 1024
let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
    let tile = NSBezierPath(roundedRect: NSRect(x: 86, y: 86, width: 852, height: 852),
                            xRadius: 192, yRadius: 192)
    let dark = NSColor(srgbRed: 0.07, green: 0.10, blue: 0.17, alpha: 1)
    let blue = NSColor(srgbRed: 0.15, green: 0.24, blue: 0.39, alpha: 1)
    NSGradient(starting: blue, ending: dark)?.draw(in: tile, angle: -58)

    let paper = NSBezierPath(roundedRect: NSRect(x: 310, y: 251, width: 404, height: 495),
                             xRadius: 64, yRadius: 64)
    NSColor(srgbRed: 0.91, green: 0.96, blue: 1, alpha: 1).setStroke()
    paper.lineWidth = 36
    paper.stroke()

    let clasp = NSBezierPath(roundedRect: NSRect(x: 413, y: 693, width: 198, height: 102),
                             xRadius: 42, yRadius: 42)
    NSColor(srgbRed: 0.51, green: 0.91, blue: 0.82, alpha: 1).setFill()
    clasp.fill()

    NSColor(srgbRed: 0.74, green: 0.84, blue: 0.96, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: 397, y: 543, width: 230, height: 30), xRadius: 15, yRadius: 15).fill()
    NSBezierPath(roundedRect: NSRect(x: 397, y: 459, width: 230, height: 30), xRadius: 15, yRadius: 15).fill()
    NSBezierPath(roundedRect: NSRect(x: 397, y: 375, width: 150, height: 30), xRadius: 15, yRadius: 15).fill()
    return true
}
let data = NSBitmapImageRep(data: image.tiffRepresentation!)!.representation(using: .png, properties: [:])!
try data.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
