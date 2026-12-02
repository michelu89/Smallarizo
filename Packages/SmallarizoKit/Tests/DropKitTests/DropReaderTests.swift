import AppKit
import Foundation
import TestSupport
import Testing
import UniformTypeIdentifiers

@testable import DropKit

@Suite("Drop reader")
@MainActor
struct DropReaderTests {
    @Test("Image data without a file URL is written to a temporary file")
    func pastedImageData() throws {
        let folder = try TestImages.makeTemporaryFolder("Paste")
        defer { try? FileManager.default.removeItem(at: folder) }
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("SmallarizoTest-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.setData(TestImages.encode(TestImages.graphic(width: 200, height: 100), as: .png), forType: .png)

        #expect(DropReader.canRead(pasteboard))
        let (urls, promises) = DropReader.readImmediately(pasteboard, into: folder)
        #expect(promises.isEmpty)
        let url = try #require(urls.first)
        #expect(url.pathExtension == "png")
        #expect(TestImages.image(from: try Data(contentsOf: url))?.width == 200)
    }

    @Test("TIFF data is converted to PNG")
    func tiffData() throws {
        let folder = try TestImages.makeTemporaryFolder("PasteTIFF")
        defer { try? FileManager.default.removeItem(at: folder) }
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("SmallarizoTest-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        let image = NSImage(cgImage: TestImages.photo(width: 80, height: 60), size: NSSize(width: 80, height: 60))
        pasteboard.setData(image.tiffRepresentation, forType: .tiff)
        let url = try #require(DropReader.readImmediately(pasteboard, into: folder).urls.first)
        #expect(url.pathExtension == "png")
    }

    @Test("File URLs are passed through unchanged")
    func fileURLs() throws {
        let folder = try TestImages.makeTemporaryFolder("PasteURL")
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = try TestImages.write(TestImages.photo(width: 40, height: 40), as: .jpeg, to: folder.appendingPathComponent("a.jpg"))
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("SmallarizoTest-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.writeObjects([file as NSURL])
        #expect(DropReader.readImmediately(pasteboard, into: folder).urls.map(\.standardizedFileURL) == [file.standardizedFileURL])
    }
}

@Suite("Drag type filter")
@MainActor
struct DragTypeFilterTests {
    private let supported: [UTType] = [.jpeg, .png, .heic, .webP, .pdf]

    @Test("Supported files and folders with a supported file open the drop zone; other files and empty folders do not")
    func filter() throws {
        let folder = try TestImages.makeTemporaryFolder("DragFilter")
        defer { try? FileManager.default.removeItem(at: folder) }
        let image = try TestImages.write(TestImages.photo(width: 20, height: 20), as: .jpeg, to: folder.appendingPathComponent("a.jpg"))
        let text = folder.appendingPathComponent("notes.txt")
        try Data("x".utf8).write(to: text)
        let sub = folder.appendingPathComponent("Folder", isDirectory: true)
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)

        func pasteboard(_ urls: [URL]) -> NSPasteboard {
            let board = NSPasteboard(name: NSPasteboard.Name("SmallarizoDrag-\(UUID().uuidString)"))
            board.clearContents()
            board.writeObjects(urls.map { $0 as NSURL })
            return board
        }
        #expect(DropReader.containsSupportedFiles(pasteboard([image]), supported: supported))
        #expect(DropReader.containsSupportedFiles(pasteboard([text, image]), supported: supported))
        #expect(!DropReader.containsSupportedFiles(pasteboard([sub]), supported: supported))
        try TestImages.write(TestImages.photo(width: 20, height: 20), as: .png, to: sub.appendingPathComponent("in/b.png"))
        #expect(DropReader.containsSupportedFiles(pasteboard([sub]), supported: supported))
        #expect(!DropReader.containsSupportedFiles(pasteboard([text]), supported: supported))
        let psd = folder.appendingPathComponent("image.psd")
        try Data("8BPS".utf8).write(to: psd)
        #expect(!DropReader.containsSupportedFiles(pasteboard([psd]), supported: supported))
        #expect(
            DropReader.verdict(
                fileURLs: [sub], fileTypes: [.folder], promiseTypes: [], promiseCount: 0, hasImageData: false, supported: supported)
                == .checkFolders([sub]))
    }
}

@Suite("Drop zone visibility decision")
struct DropZoneDecisionTests {
    private let supported: [UTType] = [.jpeg, .png, .heic, .webP, .pdf]

    @Test("Supported files and folders show the drop zone")
    func supportedTypes() {
        #expect(
            DropReader.shouldShowDropZone(fileTypes: [.jpeg], promiseTypes: [], promiseCount: 0, hasImageData: false, supported: supported))
        #expect(
            DropReader.shouldShowDropZone(fileTypes: [.pdf], promiseTypes: [], promiseCount: 0, hasImageData: false, supported: supported))
        #expect(
            DropReader.shouldShowDropZone(
                fileTypes: [.plainText, .png], promiseTypes: [], promiseCount: 0, hasImageData: false, supported: supported))
        #expect(
            DropReader.shouldShowDropZone(
                fileTypes: [.folder], promiseTypes: [], promiseCount: 0, hasImageData: false, supported: supported))
    }

    @Test("Only unsupported files do not show it")
    func unsupportedTypes() {
        #expect(
            !DropReader.shouldShowDropZone(
                fileTypes: [.plainText], promiseTypes: [], promiseCount: 0, hasImageData: false, supported: supported))
        #expect(
            !DropReader.shouldShowDropZone(
                fileTypes: [.zip, .mp3], promiseTypes: [], promiseCount: 0, hasImageData: false, supported: supported))
        #expect(
            !DropReader.shouldShowDropZone(fileTypes: [nil], promiseTypes: [], promiseCount: 0, hasImageData: false, supported: supported))
        #expect(!DropReader.shouldShowDropZone(fileTypes: [], promiseTypes: [], promiseCount: 0, hasImageData: false, supported: supported))
    }

    @Test("File promises: unknown types show, known unsupported types do not; raw image data shows")
    func promisesAndData() {
        #expect(DropReader.shouldShowDropZone(fileTypes: [], promiseTypes: [], promiseCount: 1, hasImageData: false, supported: supported))
        #expect(
            DropReader.shouldShowDropZone(
                fileTypes: [], promiseTypes: ["public.jpeg"], promiseCount: 1, hasImageData: false, supported: supported))
        #expect(
            !DropReader.shouldShowDropZone(
                fileTypes: [], promiseTypes: ["public.plain-text"], promiseCount: 1, hasImageData: false, supported: supported))
        #expect(DropReader.shouldShowDropZone(fileTypes: [], promiseTypes: [], promiseCount: 0, hasImageData: true, supported: supported))
    }
}
