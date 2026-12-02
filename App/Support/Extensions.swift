import AppKit
import ImageEngine

extension URL {
    func withSecurityScopedAccess<T>(_ body: () throws -> T) rethrows -> T {
        let accessing = startAccessingSecurityScopedResource()
        defer { if accessing { stopAccessingSecurityScopedResource() } }
        return try body()
    }

    func withSecurityScopedAccess<T>(isolation: isolated (any Actor)? = #isolation, _ body: () async throws -> T) async rethrows -> T {
        let accessing = startAccessingSecurityScopedResource()
        defer { if accessing { stopAccessingSecurityScopedResource() } }
        return try await body()
    }
}

extension NSImage {
    convenience init(_ image: SendableImage) {
        self.init(cgImage: image.cgImage, size: NSSize(width: image.cgImage.width, height: image.cgImage.height))
    }
}

struct ImageBox: Sendable {
    let image: NSImage?
    init(_ image: NSImage?) { self.image = image }
}
