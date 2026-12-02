import AppKit
import UniformTypeIdentifiers

@MainActor
public final class DragMonitor {
    public var onFileDragBegan: (() -> Void)?
    public var onDragEnded: (() -> Void)?
    public var onUnsupportedDrag: (() -> Void)?
    private var folderCheck: Task<Void, Never>?
    public var isSuppressed = false
    public var supportedTypes: [UTType] = [.image, .pdf]

    public private(set) var isFileDragActive = false
    private var monitor: Any?
    private var lastChangeCount: Int

    public init() {
        lastChangeCount = NSPasteboard(name: .drag).changeCount
    }

    public var isRunning: Bool { monitor != nil }

    public func start() {
        guard monitor == nil else { return }
        lastChangeCount = NSPasteboard(name: .drag).changeCount
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDragged, .leftMouseUp]) { [weak self] event in
            let type = event.type
            MainActor.assumeIsolated {
                self?.handle(type)
            }
        }
    }

    public func reset() {
        isFileDragActive = false
        lastChangeCount = NSPasteboard(name: .drag).changeCount
    }

    public func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        isFileDragActive = false
    }

    private func checkFolders(_ folders: [URL], changeCount: Int) {
        folderCheck?.cancel()
        let supported = supportedTypes
        folderCheck = Task { [weak self] in
            let found = await Task.detached(priority: .userInitiated) {
                DropReader.folderContainsSupported(folders, supported: supported)
            }.value
            guard let self, !Task.isCancelled, self.lastChangeCount == changeCount else { return }
            guard NSEvent.pressedMouseButtons & 1 == 1 else { return }
            if found {
                self.isFileDragActive = true
                self.onFileDragBegan?()
            } else {
                self.onUnsupportedDrag?()
            }
        }
    }

    private func handle(_ type: NSEvent.EventType) {
        switch type {
        case .leftMouseDragged:
            let pasteboard = NSPasteboard(name: .drag)
            let changeCount = pasteboard.changeCount
            if isFileDragActive {
                guard changeCount != lastChangeCount else { return }
                isFileDragActive = false
            }
            guard changeCount != lastChangeCount else { return }
            lastChangeCount = changeCount
            guard !isSuppressed else { return }
            switch DropReader.verdict(pasteboard, supported: supportedTypes) {
            case .show:
                isFileDragActive = true
                onFileDragBegan?()
            case .hide:
                onUnsupportedDrag?()
            case .checkFolders(let folders):
                checkFolders(folders, changeCount: changeCount)
            }
        case .leftMouseUp:
            folderCheck?.cancel()
            folderCheck = nil
            lastChangeCount = NSPasteboard(name: .drag).changeCount
            guard isFileDragActive else { return }
            isFileDragActive = false
            onDragEnded?()
        default:
            break
        }
    }
}
