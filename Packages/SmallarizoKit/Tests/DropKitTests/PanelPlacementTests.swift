import AppKit
import Testing

@testable import DropKit

@Suite("Panel placement")
struct PanelPlacementTests {
    static let screens: [(String, NSRect)] = [
        ("dock bottom", NSRect(x: 0, y: 70, width: 1440, height: 805)),
        ("dock left", NSRect(x: 80, y: 0, width: 1360, height: 875)),
        ("dock right", NSRect(x: 0, y: 0, width: 1360, height: 875)),
        ("secondary left", NSRect(x: -1920, y: 0, width: 1920, height: 1055)),
        ("small", NSRect(x: 0, y: 0, width: 1024, height: 600)),
    ]
    static let sizes = [CGSize(width: 344, height: 300), CGSize(width: 344, height: 560)]

    @Test("The window canvas is a fixed strip inside the visible frame at the chosen edge", arguments: PanelPosition.allCases)
    func canvas(position: PanelPosition) {
        for (name, visible) in Self.screens {
            let canvas = PanelPlacement.canvasFrame(for: position, width: 340, in: visible)
            #expect(visible.insetBy(dx: -1, dy: -1).contains(canvas), "\(position) \(name)")
            #expect(canvas.height == visible.height.rounded(), "\(position) \(name)")
            if position.hugsRight { #expect(abs(canvas.maxX - visible.maxX) < 1, "\(position) \(name)") }
            if position.hugsLeft { #expect(abs(canvas.minX - visible.minX) < 1, "\(position) \(name)") }
            if position == .top || position == .bottom { #expect(abs(canvas.midX - visible.midX) < 1, "\(position) \(name)") }
        }
    }

    @Test("Content sits inside the canvas, flush with the chosen edges", arguments: PanelPosition.allCases)
    func content(position: PanelPosition) {
        for (name, visible) in Self.screens {
            let canvas = PanelPlacement.canvasFrame(for: position, width: 340, in: visible)
            for size in Self.sizes {
                let rect = PanelPlacement.contentFrame(for: size, position: position, in: canvas)
                #expect(canvas.insetBy(dx: -0.5, dy: -0.5).contains(rect), "\(position) \(name)")
                if position.hugsRight { #expect(rect.maxX == canvas.maxX) }
                if position.hugsLeft { #expect(rect.minX == canvas.minX) }
                if position.hugsTop { #expect(rect.maxY == canvas.maxY) }
                if position.hugsBottom { #expect(rect.minY == canvas.minY) }
                if position == .left || position == .right { #expect(abs(rect.midY - canvas.midY) < 1) }
            }
        }
    }

    @Test("Growing content keeps its anchored edge: the window never moves or resizes", arguments: PanelPosition.allCases)
    func growKeepsEdge(position: PanelPosition) {
        let canvas = PanelPlacement.canvasFrame(for: position, width: 340, in: Self.screens[0].1)
        let small = PanelPlacement.contentFrame(for: CGSize(width: 324, height: 300), position: position, in: canvas)
        let large = PanelPlacement.contentFrame(for: CGSize(width: 324, height: 460), position: position, in: canvas)
        if position.hugsTop { #expect(small.maxY == large.maxY) }
        if position.hugsBottom { #expect(small.minY == large.minY) }
        if !position.hugsTop && !position.hugsBottom { #expect(small.midY == large.midY) }
    }

    @Test("Content larger than the canvas is clamped to it")
    func clamped() {
        let canvas = PanelPlacement.canvasFrame(for: .right, width: 340, in: Self.screens[4].1)
        let rect = PanelPlacement.contentFrame(for: CGSize(width: 400, height: 2000), position: .right, in: canvas)
        #expect(canvas.contains(rect))
    }

    @Test("The handle sits on the chosen edge, inside the visible frame", arguments: PanelPosition.allCases)
    func handle(position: PanelPosition) {
        for (name, visible) in Self.screens {
            let rect = PanelPlacement.handleFrame(for: position, in: visible)
            #expect(visible.contains(rect), "\(position) \(name)")
            #expect(min(rect.width, rect.height) == PanelPlacement.handleThickness)
            if position.hugsRight { #expect(rect.maxX == visible.maxX) }
            if position.hugsLeft { #expect(rect.minX == visible.minX) }
            if position == .top { #expect(rect.maxY == visible.maxY) }
            if position == .bottom { #expect(rect.minY == visible.minY) }
            #expect(position.handleIsVertical == (rect.height > rect.width))
        }
    }

    @Test("Slide-in edge follows the position; corners slide in from the side")
    func slideEdges() {
        #expect(PanelPosition.right.slideEdge == .maxX)
        #expect(PanelPosition.bottomLeft.slideEdge == .minX)
        #expect(PanelPosition.top.slideEdge == .maxY)
        #expect(PanelPosition.bottom.slideEdge == .minY)
    }

    @Test("Screen choice: with the mouse picks the screen under the pointer, main always the first; fallbacks")
    func screenChoice() {
        let screens = [NSRect(x: 0, y: 0, width: 1440, height: 900), NSRect(x: 1440, y: -200, width: 2560, height: 1440)]
        #expect(PanelPlacement.screenIndex(for: .followMouse, mouse: NSPoint(x: 2000, y: 300), screens: screens) == 1)
        #expect(PanelPlacement.screenIndex(for: .followMouse, mouse: NSPoint(x: 100, y: 100), screens: screens) == 0)
        #expect(PanelPlacement.screenIndex(for: .main, mouse: NSPoint(x: 2000, y: 300), screens: screens) == 0)
        #expect(PanelPlacement.screenIndex(for: .followMouse, mouse: NSPoint(x: -5000, y: 0), screens: screens) == 0)
        #expect(PanelPlacement.screenIndex(for: .followMouse, mouse: .zero, screens: []) == nil)
    }

    @Test("Panel and handle land on the same screen for every position")
    func sameScreen() {
        let second = NSRect(x: 1440, y: -200, width: 2560, height: 1415)
        for position in PanelPosition.allCases {
            let canvas = PanelPlacement.canvasFrame(for: position, width: 340, in: second)
            let handle = PanelPlacement.handleFrame(for: position, in: second)
            #expect(second.insetBy(dx: -1, dy: -1).contains(canvas) && second.contains(handle), "\(position)")
        }
    }
}
