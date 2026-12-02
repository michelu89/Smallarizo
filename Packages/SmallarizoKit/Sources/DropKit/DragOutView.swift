import AppKit
import Quartz
import SwiftUI

@MainActor
public final class DragOutView: NSView, NSDraggingSource, @preconcurrency QLPreviewPanelDataSource {
    public var fileURLs: [URL] = []
    public var dragImage: NSImage?
    public var onDragStarted: (() -> Void)?
    public var onDragEnded: ((Bool) -> Void)?
    public var onClick: ((NSEvent.ModifierFlags) -> Void)?

    private var mouseDownLocation: NSPoint?
    private var didStartDrag = false

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    public override var acceptsFirstResponder: Bool { true }

    public override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        mouseDownLocation = event.locationInWindow
        didStartDrag = false
    }

    public override func mouseDragged(with event: NSEvent) {
        guard !didStartDrag, !fileURLs.isEmpty, let start = mouseDownLocation else { return }
        let location = event.locationInWindow
        guard hypot(location.x - start.x, location.y - start.y) > 3 else { return }
        didStartDrag = true

        let origin = convert(start, from: nil)
        let image = dragImage ?? NSWorkspace.shared.icon(for: .image)
        let side: CGFloat = 56
        let items = fileURLs.enumerated().map { index, url -> NSDraggingItem in
            let item = NSDraggingItem(pasteboardWriter: url as NSURL)
            let offset = CGFloat(min(index, 4)) * 4
            item.setDraggingFrame(
                NSRect(x: origin.x - side / 2 + offset, y: origin.y - side / 2 - offset, width: side, height: side),
                contents: index == 0 ? image : NSWorkspace.shared.icon(forFile: url.path)
            )
            return item
        }
        onDragStarted?()
        let session = beginDraggingSession(with: items, event: event, source: self)
        session.animatesToStartingPositionsOnCancelOrFail = true
        session.draggingFormation = .pile
    }

    public override func mouseUp(with event: NSEvent) {
        if !didStartDrag, bounds.contains(convert(event.locationInWindow, from: nil)) {
            onClick?(event.modifierFlags)
        }
        mouseDownLocation = nil
    }

    public override func keyDown(with event: NSEvent) {
        if event.charactersIgnoringModifiers == " " {
            toggleQuickLook()
        } else {
            super.keyDown(with: event)
        }
    }

    public func toggleQuickLook() {
        guard !fileURLs.isEmpty, let panel = QLPreviewPanel.shared() else { return }
        if QLPreviewPanel.sharedPreviewPanelExists() && panel.isVisible {
            panel.orderOut(nil)
        } else {
            panel.makeKeyAndOrderFront(nil)
        }
    }

    public override func acceptsPreviewPanelControl(_ panel: QLPreviewPanel!) -> Bool { true }

    public override func beginPreviewPanelControl(_ panel: QLPreviewPanel!) {
        MainActor.assumeIsolated {
            panel.dataSource = self
            panel.reloadData()
        }
    }

    public override func endPreviewPanelControl(_ panel: QLPreviewPanel!) {
        MainActor.assumeIsolated {
            panel.dataSource = nil
        }
    }

    public func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        fileURLs.count
    }

    public func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> (any QLPreviewItem)! {
        fileURLs[index] as NSURL
    }

    public func draggingSession(
        _ session: NSDraggingSession,
        sourceOperationMaskFor context: NSDraggingContext
    ) -> NSDragOperation {
        .copy
    }

    public func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        didStartDrag = false
        mouseDownLocation = nil
        onDragEnded?(!operation.isEmpty)
    }
}

public struct DragOutArea: NSViewRepresentable {
    let fileURLs: [URL]
    let dragImage: NSImage?
    let onDragStarted: () -> Void
    let onDragEnded: (Bool) -> Void
    let onClick: (NSEvent.ModifierFlags) -> Void

    public init(
        fileURLs: [URL],
        dragImage: NSImage?,
        onDragStarted: @escaping () -> Void = {},
        onDragEnded: @escaping (Bool) -> Void,
        onClick: @escaping (NSEvent.ModifierFlags) -> Void = { _ in }
    ) {
        self.fileURLs = fileURLs
        self.dragImage = dragImage
        self.onDragStarted = onDragStarted
        self.onDragEnded = onDragEnded
        self.onClick = onClick
    }

    public func makeNSView(context: Context) -> DragOutView {
        let view = DragOutView(frame: .zero)
        updateNSView(view, context: context)
        return view
    }

    public func updateNSView(_ view: DragOutView, context: Context) {
        view.fileURLs = fileURLs
        view.dragImage = dragImage
        view.onDragStarted = onDragStarted
        view.onDragEnded = onDragEnded
        view.onClick = onClick
    }
}
