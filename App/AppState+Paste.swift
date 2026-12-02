import AppKit
import DropKit

extension AppState {
    var canPaste: Bool {
        [.dropZone, .results, .addingMore].contains(panel.phase) && !isProcessing
    }

    var hasPastedResults: Bool {
        results.contains { pastedSources.contains($0.sourceURL) }
    }

    func paste(from pasteboard: NSPasteboard = .general) {
        guard canPaste else { return }
        guard DropReader.canRead(pasteboard) else {
            notice = "The clipboard contains no image and no file."
            return
        }
        let folder = Self.newInboxFolder()
        let (urls, promises) = DropReader.readImmediately(pasteboard, into: folder)
        Log.jobs.info("paste: \(urls.count) items, \(promises.count) promises")
        if !promises.isEmpty {
            Task { [weak self] in
                let received = await DropReader.receive(promises, into: folder)
                self?.acceptPasted(urls + received)
            }
            return
        }
        acceptPasted(urls)
    }

    private func acceptPasted(_ urls: [URL]) {
        guard !urls.isEmpty else {
            notice = "The clipboard contains no image and no file."
            return
        }
        notice = nil
        pastedSources.formUnion(urls)
        askForGoal(urls)
    }
}
