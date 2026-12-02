import AppKit
import SwiftUI

@MainActor
public final class FloatingPanel: NSPanel {
    public var position: PanelPosition = .right
    public var canvasWidth: CGFloat = 340
    public private(set) var contentSize: CGSize = .zero
    public var onPaste: (() -> Void)?

    public init(rootView: some View) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 340, height: 600),
            styleMask: [.nonactivatingPanel, .fullSizeContentView, .borderless],
            backing: .buffered,
            defer: false
        )
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        isFloatingPanel = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovableByWindowBackground = false
        animationBehavior = .none
        isReleasedWhenClosed = false

        contentView = Self.container(hosting: rootView)
    }

    static func container(hosting rootView: some View) -> NSView {
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        let host = NSHostingView(rootView: rootView)
        host.sizingOptions = []
        host.frame = container.bounds
        host.autoresizingMask = [.width, .height]
        container.addSubview(host)
        return container
    }

    public override var canBecomeKey: Bool { true }
    public override var canBecomeMain: Bool { false }

    public override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown && !isKeyWindow {
            makeKey()
        }
        super.sendEvent(event)
    }

    public override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if event.type == .keyDown, modifiers == .command, event.charactersIgnoringModifiers?.lowercased() == "v", let onPaste {
            onPaste()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    @objc public func paste(_ sender: Any?) {
        onPaste?()
    }

    public func place(on screen: NSScreen?) {
        guard let screen = screen ?? NSScreen.main else { return }
        let target = PanelPlacement.canvasFrame(for: position, width: canvasWidth, in: screen.visibleFrame)
        if target.integral != frame.integral { setFrame(target, display: false) }
    }

    public func fit(contentSize size: CGSize) {
        contentSize = CGSize(width: ceil(size.width), height: ceil(size.height))
    }

    public var visibleContentFrame: NSRect {
        PanelPlacement.contentFrame(for: contentSize, position: position, in: frame)
    }

    public func updateMousePassThrough(at point: NSPoint = NSEvent.mouseLocation) {
        let inside = visibleContentFrame.insetBy(dx: -2, dy: -2).contains(point)
        if ignoresMouseEvents == inside { ignoresMouseEvents = !inside }
    }

    public var currentVisibleFrame: NSRect? {
        (screen ?? Self.screenUnderMouse())?.visibleFrame
    }

    public static func screenUnderMouse() -> NSScreen? {
        let location = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(location, $0.frame, false) } ?? NSScreen.main
    }
}
