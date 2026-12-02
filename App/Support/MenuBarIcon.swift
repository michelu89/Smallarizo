import AppKit

enum MenuBarIcon {
    static let image: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            let outline = NSBezierPath()
            outline.move(to: NSPoint(x: 4, y: 2.5))
            outline.line(to: NSPoint(x: 10.6, y: 2.5))
            outline.line(to: NSPoint(x: 14, y: 5.9))
            outline.curve(to: NSPoint(x: 14, y: 15.5), controlPoint: NSPoint(x: 11.6, y: 9.2))
            outline.line(to: NSPoint(x: 4, y: 15.5))
            outline.curve(to: NSPoint(x: 4, y: 2.5), controlPoint: NSPoint(x: 6.4, y: 9))
            outline.close()
            outline.lineWidth = 1.5
            outline.lineJoinStyle = .round
            NSColor.black.setStroke()
            outline.stroke()

            let fold = NSBezierPath()
            fold.move(to: NSPoint(x: 10.6, y: 2.5))
            fold.line(to: NSPoint(x: 10.6, y: 5.9))
            fold.line(to: NSPoint(x: 14, y: 5.9))
            fold.lineWidth = 1.3
            fold.lineJoinStyle = .round
            fold.stroke()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Smallarizo"
        return image
    }()
}
