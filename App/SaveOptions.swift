import CoreEngine
import Foundation
import Observation
import Storage

@MainActor
@Observable
final class SaveOptions {
    enum Outcome: Equatable {
        case skipped
        case saved(URL)
        case failed(LocalizedStringResource)
    }

    private(set) var grantedFolders: [URL] = []
    private(set) var outputFolder: URL?

    @ObservationIgnored private let bookmarks: BookmarkStore
    @ObservationIgnored private let outputFolderStore: BookmarkStore

    init(defaults: UserDefaults = .standard) {
        bookmarks = BookmarkStore(defaults: defaults)
        outputFolderStore = BookmarkStore(defaults: defaults, key: "outputFolderBookmark")
    }

    func load() {
        grantedFolders = bookmarks.folders()
        outputFolder = outputFolderStore.folders().last
    }

    func grantFolderAccess(suggested: URL? = nil, completion: ((URL?) -> Void)? = nil) {
        FilePanels.chooseFolder(
            prompt: String(localized: "Allow access"),
            message: String(
                localized:
                    "Smallarizo needs one-time access to this folder to save compressed files next to the originals."),
            directory: suggested
        ) { [weak self] url in
            guard let self else { return }
            if let url { self.addBookmark(url, to: self.bookmarks) }
            self.grantedFolders = self.bookmarks.folders()
            completion?(url)
        }
    }

    func revokeFolderAccess() {
        bookmarks.removeAll()
        grantedFolders = []
    }

    func chooseOutputFolder(completion: ((URL?) -> Void)? = nil) {
        FilePanels.chooseFolder(
            prompt: String(localized: "Choose folder"),
            message: String(localized: "Smallarizo saves the shrunk files into this folder."),
            canCreate: true
        ) { [weak self] url in
            guard let self else { return }
            if let url {
                self.outputFolderStore.removeAll()
                self.addBookmark(url, to: self.outputFolderStore)
                Log.jobs.info("output folder chosen")
            }
            self.outputFolder = self.outputFolderStore.folders().last
            completion?(url)
        }
    }

    private func addBookmark(_ url: URL, to store: BookmarkStore) {
        do {
            try store.add(url)
        } catch {
            Log.jobs.error("bookmark not stored: \(error.localizedDescription, privacy: .public)")
        }
    }

    func apply(_ mode: SaveMode, to result: JobResult) async -> Outcome {
        switch mode {
        case .temporaryOnly:
            return .skipped
        case .toFolder:
            return await saveToOutputFolder(result)
        case .nextToOriginal:
            return await saveBesideOriginal(result)
        }
    }

    private func saveBesideOriginal(_ result: JobResult) async -> Outcome {
        var folder = bookmarks.folder(containing: result.sourceURL)
        if folder == nil {
            let parent = result.sourceURL.deletingLastPathComponent()
            _ = await withCheckedContinuation { continuation in
                grantFolderAccess(suggested: parent) { continuation.resume(returning: $0) }
            }
            folder = bookmarks.folder(containing: result.sourceURL)
            guard folder != nil else { return .failed("No access to the folder – the result is ready to drag out only.") }
        }
        guard let folder else { return .skipped }
        do {
            let saved = try folder.withSecurityScopedAccess {
                try OriginalWriter.saveNextToOriginal(result.outputURL, source: result.sourceURL, kind: result.outputKind)
            }
            return .saved(saved)
        } catch {
            Log.jobs.error("save beside original failed: \(error.localizedDescription, privacy: .public)")
            return .failed(Self.message(for: error, name: result.sourceURL.lastPathComponent))
        }
    }

    private func saveToOutputFolder(_ result: JobResult) async -> Outcome {
        var folder = outputFolder ?? outputFolderStore.folders().last
        if folder == nil {
            _ = await withCheckedContinuation { continuation in
                chooseOutputFolder { continuation.resume(returning: $0) }
            }
            folder = outputFolderStore.folders().last
        }
        guard let folder else { return .failed("No destination folder chosen – the result is ready to drag out only.") }
        do {
            let saved = try folder.withSecurityScopedAccess {
                try OriginalWriter.saveToFolder(result.outputURL, folder: folder, source: result.sourceURL, kind: result.outputKind)
            }
            return .saved(saved)
        } catch {
            Log.jobs.error("save to folder failed: \(error.localizedDescription, privacy: .public)")
            return .failed(Self.message(for: error, name: result.sourceURL.lastPathComponent))
        }
    }

    static func message(for error: Error, name: String) -> LocalizedStringResource {
        switch error as? SafeSaveError {
        case .resultInvalid: "The result for “\(name)” was damaged and was not saved."
        default: "The result for “\(name)” could not be saved."
        }
    }
}
