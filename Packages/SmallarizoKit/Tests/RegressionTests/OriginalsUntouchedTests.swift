import CoreEngine
import CryptoKit
import Foundation
import ImageEngine
import PDFEngine
import Storage
import TestSupport
import Testing

@Suite("Originals are never touched")
struct OriginalsUntouchedTests {
    static func fingerprint(_ urls: [URL]) throws -> [String: String] {
        var result: [String: String] = [:]
        for url in urls {
            let data = try Data(contentsOf: url)
            result[url.path] = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        }
        return result
    }

    @Test("After compressing, saving beside, saving to a folder and merging, every original is byte-identical in its place")
    func allFlows() async throws {
        let folder = try TestImages.makeTemporaryFolder("Untouched")
        defer { try? FileManager.default.removeItem(at: folder) }
        let originals = try GoldenOutputTests.makeFixtures(in: folder)
        let before = try Self.fingerprint(originals)
        let output = folder.appendingPathComponent("Output", isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let store = ResultStore(root: folder.appendingPathComponent(".results", isDirectory: true))
        let engines: [any CompressionEngine] = [ImageEngine(), PDFEngine(), SVGEngine()]

        let intake = FileIntake().resolve([folder])
        #expect(intake.items.count == originals.count)
        for goal in [Goal.auto, .smallest, .customSize] {
            for item in intake.items {
                let job = Job.batch(from: [item], goal: goal, customTargetBytes: 150_000)[0]
                let engine = try #require(engines.first { $0.supports(job.kind) })
                let compressed = try await engine.compress(job) { _ in }
                guard compressed.passThrough == nil else { continue }
                let result = try store.store(compressed.data, for: item.url, kind: compressed.kind)
                _ = try OriginalWriter.saveNextToOriginal(result, source: item.url, kind: compressed.kind)
                _ = try OriginalWriter.saveToFolder(result, folder: output, source: item.url, kind: compressed.kind)
            }
        }
        let mergeSources = intake.items.filter { [.pdf, .jpeg, .png].contains($0.kind) }
            .map { PDFMerger.Source(url: $0.url, kind: $0.kind) }
        _ = try PDFMerger.merge(mergeSources, to: output.appendingPathComponent("merged.pdf"))

        #expect(try Self.fingerprint(originals) == before)
        let hidden = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasPrefix(".smallarizo-") }
        #expect(hidden.isEmpty)
    }
}
