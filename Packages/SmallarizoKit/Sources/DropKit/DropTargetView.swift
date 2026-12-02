import AppKit
import SwiftUI

@MainActor
public final class DropTargetView: NSView {
    public var onHoverChange: ((Bool) -> Void)?
    public var onDrop: (([URL]) -> Void)?
    public var onDropAccepted: (() -> Void)?
    public var inboxFolder: () -> URL = {
        FileManager.default.temporaryDirectory.appendingPathComponent("Inbox", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
    }
    public var onClick: (() -> Void)?
    public var onPressChange: ((Bool) -> Void)?

    private var isPressed = false

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes(DropReader.acceptedTypes)
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    public override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        guard Self.hasFileURLs(sender) else { return [] }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        onHoverChange?(true)
        return .copy
    }

    public override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        Self.hasFileURLs(sender) ? .copy : []
    }

    public override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        onHoverChange?(false)
    }

    public override func prepareForDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        Self.hasFileURLs(sender)
    }

    public override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        onHoverChange?(false)
        let folder = inboxFolder()
        let (urls, promises) = DropReader.readImmediately(sender.draggingPasteboard, into: folder)
        guard !urls.isEmpty || !promises.isEmpty else { return false }
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        if !promises.isEmpty { onDropAccepted?() }
        if promises.isEmpty {
            onDrop?(urls)
        } else {
            Task { @MainActor [weak self] in
                let received = await DropReader.receive(promises, into: folder)
                guard !(urls + received).isEmpty else { return }
                self?.onDrop?(urls + received)
            }
        }
        return true
    }

    public override func draggingEnded(_ sender: any NSDraggingInfo) {
        onHoverChange?(false)
    }

    private static func hasFileURLs(_ info: any NSDraggingInfo) -> Bool {
        DropReader.canRead(info.draggingPasteboard)
    }

    public override func mouseDown(with event: NSEvent) {
        isPressed = true
        onPressChange?(true)
    }

    public override func mouseUp(with event: NSEvent) {
        let inside = bounds.contains(convert(event.locationInWindow, from: nil))
        if isPressed {
            isPressed = false
            onPressChange?(false)
            if inside { onClick?() }
        }
    }
}

public struct DropTargetArea: NSViewRepresentable {
    let onHoverChange: (Bool) -> Void
    let onPressChange: (Bool) -> Void
    let onDrop: ([URL]) -> Void
    let onDropAccepted: () -> Void
    let inboxFolder: () -> URL
    let onClick: () -> Void

    public init(
        onHoverChange: @escaping (Bool) -> Void,
        onPressChange: @escaping (Bool) -> Void = { _ in },
        onDrop: @escaping ([URL]) -> Void,
        onDropAccepted: @escaping () -> Void = {},
        inboxFolder: @escaping () -> URL = {
            FileManager.default.temporaryDirectory.appendingPathComponent("Inbox/\(UUID().uuidString)")
        },
        onClick: @escaping () -> Void
    ) {
        self.onHoverChange = onHoverChange
        self.onPressChange = onPressChange
        self.onDrop = onDrop
        self.onDropAccepted = onDropAccepted
        self.inboxFolder = inboxFolder
        self.onClick = onClick
    }

    public func makeNSView(context: Context) -> DropTargetView {
        let view = DropTargetView(frame: .zero)
        updateNSView(view, context: context)
        return view
    }

    public func updateNSView(_ view: DropTargetView, context: Context) {
        view.onHoverChange = onHoverChange
        view.onPressChange = onPressChange
        view.onDrop = onDrop
        view.onDropAccepted = onDropAccepted
        view.inboxFolder = inboxFolder
        view.onClick = onClick
    }
}
