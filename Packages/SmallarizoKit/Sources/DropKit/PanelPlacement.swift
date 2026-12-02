import AppKit

public enum PanelPosition: String, CaseIterable, Sendable, Identifiable, Codable {
    case topLeft, top, topRight
    case left, right
    case bottomLeft, bottom, bottomRight

    public var id: String { rawValue }

    var hugsLeft: Bool { self == .left || self == .topLeft || self == .bottomLeft }
    var hugsRight: Bool { self == .right || self == .topRight || self == .bottomRight }
    var hugsTop: Bool { self == .top || self == .topLeft || self == .topRight }
    var hugsBottom: Bool { self == .bottom || self == .bottomLeft || self == .bottomRight }

    public var slideEdge: NSRectEdge {
        if hugsRight { return .maxX }
        if hugsLeft { return .minX }
        return hugsTop ? .maxY : .minY
    }

    public var handleIsVertical: Bool { hugsLeft || hugsRight }
}

public enum PanelScreenMode: String, CaseIterable, Sendable, Identifiable, Codable {
    case followMouse, main
    public var id: String { rawValue }
}

public enum PanelPlacement {
    public static func screenIndex(for mode: PanelScreenMode, mouse: NSPoint, screens: [NSRect]) -> Int? {
        guard !screens.isEmpty else { return nil }
        guard mode == .followMouse else { return 0 }
        return screens.firstIndex { NSMouseInRect(mouse, $0, false) } ?? 0
    }

    public static func screen(for mode: PanelScreenMode, mouse: NSPoint = NSEvent.mouseLocation) -> NSScreen? {
        let screens = NSScreen.screens
        return screenIndex(for: mode, mouse: mouse, screens: screens.map(\.frame)).map { screens[$0] }
    }

    public static let handleLength: CGFloat = 64
    public static let handleThickness: CGFloat = 10
    public static let cornerInset: CGFloat = 28

    public static func canvasFrame(for position: PanelPosition, width: CGFloat, in visible: NSRect) -> NSRect {
        let x: CGFloat
        if position.hugsLeft {
            x = visible.minX
        } else if position.hugsRight {
            x = visible.maxX - width
        } else {
            x = visible.midX - width / 2
        }
        return NSRect(x: x, y: visible.minY, width: width, height: visible.height).integral
    }

    public static func contentFrame(for size: CGSize, position: PanelPosition, in canvas: NSRect) -> NSRect {
        let width = min(size.width, canvas.width), height = min(size.height, canvas.height)
        let x: CGFloat
        if position.hugsLeft {
            x = canvas.minX
        } else if position.hugsRight {
            x = canvas.maxX - width
        } else {
            x = canvas.midX - width / 2
        }
        let y: CGFloat
        if position.hugsTop {
            y = canvas.maxY - height
        } else if position.hugsBottom {
            y = canvas.minY
        } else {
            y = canvas.midY - height / 2
        }
        return NSRect(x: x, y: y, width: width, height: height)
    }

    public static func handleFrame(for position: PanelPosition, in visible: NSRect) -> NSRect {
        let length = handleLength, thickness = handleThickness
        let size = position.handleIsVertical ? CGSize(width: thickness, height: length) : CGSize(width: length, height: thickness)
        let x: CGFloat
        let y: CGFloat
        if position.handleIsVertical {
            x = position.hugsLeft ? visible.minX : visible.maxX - thickness
            if position.hugsTop {
                y = visible.maxY - cornerInset - length
            } else if position.hugsBottom {
                y = visible.minY + cornerInset
            } else {
                y = visible.midY - length / 2
            }
        } else {
            x = visible.midX - length / 2
            y = position.hugsTop ? visible.maxY - thickness : visible.minY
        }
        return NSRect(origin: NSPoint(x: x, y: y), size: size).integral
    }
}
