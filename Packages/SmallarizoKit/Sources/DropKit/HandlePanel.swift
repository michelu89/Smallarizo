import AppKit
import SwiftUI

@MainActor
public final class HandlePanel: NSPanel {
    public var onClick: (() -> Void)?

    public init(rootView: some View) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: PanelPlacement.handleThickness, height: PanelPlacement.handleLength),
            styleMask: [.nonactivatingPanel, .fullSizeContentView, .borderless],
            backing: .buffered,
            defer: true
        )
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        isFloatingPanel = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovableByWindowBackground = false
        animationBehavior = .none
        isReleasedWhenClosed = false
        contentView = FloatingPanel.container(hosting: rootView)
    }

    public override var canBecomeKey: Bool { false }
    public override var canBecomeMain: Bool { false }

    public override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseUp, NSMouseInRect(event.locationInWindow, contentView?.bounds ?? .zero, false) {
            onClick?()
            return
        }
        super.sendEvent(event)
    }

    public func place(_ position: PanelPosition, on screen: NSScreen?) {
        guard let screen = screen ?? NSScreen.main else { return }
        setFrame(PanelPlacement.handleFrame(for: position, in: screen.visibleFrame), display: true)
    }
}
