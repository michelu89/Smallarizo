import AppKit
import CoreEngine
import Foundation
import ImageEngine
import ImageIO
import Storage

@MainActor
final class ScreenshotWatcher {
    static let flushCheckInterval: Duration = .milliseconds(500)
    private weak var state: AppState?
    private let store: BookmarkStore
    private(set) var folder: URL?
    private var isAccessing = false
    private var source: DispatchSourceFileSystemObject?
    private var known: Set<String> = []
    private var ownOutputs: Set<String> = []
    private var watchStarted = Date()
    private var batcher = BurstBatcher()
    private var flushTask: Task<Void, Never>?
    private var scanTask: Task<Void, Never>?

    init(state: AppState, defaults: UserDefaults = .standard) {
        self.state = state
        store = BookmarkStore(defaults: defaults, key: "screenshotFolderBookmark")
    }

    var isWatching: Bool { source != nil }

    func resumeIfEnabled() {
        guard let state, state.settings.autoScreenshots else { return }
        guard let folder = resolvedFolder() else {
            disable(note: "The screenshot folder can no longer be reached – automatic offering has been turned off.")
            return
        }
        start(folder)
    }

    func enable() {
        FilePanels.chooseFolder(
            prompt: String(localized: "Choose folder"),
            message: String(
                localized:
                    "Where does your Mac save screenshots? Smallarizo offers new screenshots from this folder for shrinking."),
            directory: Self.suggestedScreenshotFolder()
        ) { [weak self] url in
            guard let self, let state = self.state else { return }
            guard let url else {
                state.settings.autoScreenshots = false
                return
            }
            self.store.removeAll()
            do {
                try self.store.add(url)
            } catch {
                Log.jobs.error("screenshot folder bookmark failed: \(error.localizedDescription, privacy: .public)")
            }
            state.settings.autoScreenshots = true
            if let folder = self.resolvedFolder() { self.start(folder) }
        }
    }

    func disable(note: LocalizedStringResource?) {
        stop()
        state?.settings.autoScreenshots = false
        if let note { state?.notice = note }
        Log.jobs.info("screenshot watching off")
    }

    func noteOwnOutput(_ url: URL) {
        ownOutputs.insert(url.lastPathComponent)
    }

    private func resolvedFolder() -> URL? {
        guard let url = store.folders().last else { return nil }
        let isFolder = url.withSecurityScopedAccess {
            var isDirectory: ObjCBool = false
            return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
        }
        return isFolder ? url : nil
    }

    private func start(_ url: URL) {
        stop()
        isAccessing = url.startAccessingSecurityScopedResource()
        folder = url
        watchStarted = Date()
        known = Set((try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? [])
        let descriptor = open(url.path, O_EVTONLY)
        guard descriptor >= 0 else {
            disable(note: "The screenshot folder cannot be watched – automatic offering has been turned off.")
            return
        }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor, eventMask: [.write, .delete, .rename, .revoke], queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                guard let self, let source = self.source else { return }
                let event = source.data
                if event.contains(.delete) || event.contains(.rename) || event.contains(.revoke) {
                    self.disable(
                        note: "The screenshot folder was moved or deleted – automatic offering has been turned off.")
                } else {
                    self.scheduleScan()
                }
            }
        }
        source.setCancelHandler { close(descriptor) }
        self.source = source
        source.resume()
        Log.jobs.info("screenshot watching on")
    }

    private func stop() {
        source?.cancel()
        source = nil
        scanTask?.cancel()
        flushTask?.cancel()
        batcher = BurstBatcher()
        if isAccessing, let folder { folder.stopAccessingSecurityScopedResource() }
        isAccessing = false
        folder = nil
    }

    private func scheduleScan() {
        scanTask?.cancel()
        scanTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard let self, !Task.isCancelled else { return }
            await self.scan()
        }
    }

    private func scan() async {
        guard let folder else { return }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        let fresh = names.filter { !known.contains($0) && !$0.hasPrefix(".") }
        for name in fresh {
            let url = folder.appendingPathComponent(name)
            guard await Self.isCompletelyWritten(url) else { continue }
            known.insert(name)
            let candidate = await Background.run { Self.inspect(url) }
            guard let candidate,
                ScreenshotWatchPolicy.shouldOffer(candidate, watchStarted: watchStarted, now: Date(), known: [], ownOutputs: ownOutputs)
            else { continue }
            batcher.add(url, at: Date())
        }
        scheduleBurstCheck()
    }

    private func scheduleBurstCheck() {
        guard !batcher.isEmpty, flushTask == nil else { return }
        flushTask = Task { @MainActor [weak self] in
            while let self, !Task.isCancelled {
                try? await Task.sleep(for: Self.flushCheckInterval)
                if let batch = self.batcher.flushIfDue(now: Date()) {
                    self.flushTask = nil
                    self.state?.handleScreenshots(batch)
                    return
                }
            }
        }
    }

    private static func isCompletelyWritten(_ url: URL) async -> Bool {
        func size() -> Int? { (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize }
        guard let first = size(), first > 0 else { return false }
        try? await Task.sleep(for: .milliseconds(300))
        return size() == first
    }

    nonisolated static func inspect(_ url: URL) -> ScreenshotWatchPolicy.Candidate? {
        let values = try? url.resourceValues(forKeys: [.creationDateKey, .contentTypeKey])
        let type = values?.contentType
        let kind = type.flatMap(ImageKind.init)
        guard let kind, kind.isImage, let source = CGImageSourceCreateWithURL(url as CFURL, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        else {
            return .init(url: url, created: values?.creationDate ?? .distantPast, isImage: false, isScreenshot: false)
        }
        let width = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
        let height = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
        let traits = ScreenshotClassifier.screenshotTraits(properties: properties, width: width, height: height, kind: kind)
        return .init(url: url, created: values?.creationDate ?? .distantPast, isImage: true, isScreenshot: traits.isScreenshot)
    }

    static func suggestedScreenshotFolder() -> URL {
        let home = getpwuid(getuid()).flatMap { String(validatingCString: $0.pointee.pw_dir) } ?? NSHomeDirectory()
        return URL(fileURLWithPath: home, isDirectory: true).appendingPathComponent("Desktop", isDirectory: true)
    }
}
