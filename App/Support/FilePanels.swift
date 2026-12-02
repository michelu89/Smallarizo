import AppKit
import UniformTypeIdentifiers

@MainActor
enum FilePanels {
    static let supportedTypes: [UTType] = [.jpeg, .png, .heic, .heif, .webP, .pdf, .folder]

    static func chooseFiles(completion: @escaping @MainActor ([URL]) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowedContentTypes = supportedTypes
        panel.prompt = String(localized: "Choose")
        panel.message = String(localized: "Choose images, PDFs or folders")
        panel.level = .modalPanel
        present(panel) { urls in
            Log.menu.info("open panel closed: \(urls.count) items")
            if !urls.isEmpty { completion(urls) }
        }
    }

    static func chooseFolder(
        prompt: String, message: String, directory: URL? = nil, canCreate: Bool = false,
        completion: @escaping @MainActor (URL?) -> Void
    ) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = canCreate
        panel.directoryURL = directory
        panel.prompt = prompt
        panel.message = message
        present(panel) { urls in completion(urls.first) }
    }

    private static func present(_ panel: NSOpenPanel, completion: @escaping @MainActor ([URL]) -> Void) {
        NSApp.activate()
        Log.menu.info("open panel shown")
        panel.begin { response in
            let urls = response == .OK ? panel.urls : []
            Task { @MainActor in completion(urls) }
        }
    }
}
