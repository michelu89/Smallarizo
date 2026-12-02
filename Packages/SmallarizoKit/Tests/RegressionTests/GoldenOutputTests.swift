import CoreEngine
import CryptoKit
import Foundation
import ImageEngine
import PDFEngine
import TestSupport
import Testing

@Suite("Golden outputs")
struct GoldenOutputTests {
    struct Entry: Codable, Equatable {
        let kind: String
        let bytes: Int
        let sha256: String
        let passThrough: String?
        let missedTarget: Bool
    }

    static let isCI = ProcessInfo.processInfo.environment["CI"] == "true"

    static let goldenURL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("golden.json")

    static func makeFixtures(in folder: URL) throws -> [URL] {
        var urls: [URL] = []
        urls.append(
            try TestImages.write(TestImages.photo(width: 1600, height: 1200), as: .jpeg, to: folder.appendingPathComponent("photo.jpg")))
        urls.append(
            try TestImages.write(TestImages.photo(width: 1200, height: 900), as: .heic, to: folder.appendingPathComponent("photo.heic")))
        urls.append(
            try TestImages.write(TestImages.photo(width: 900, height: 600), as: .png, to: folder.appendingPathComponent("photo.png")))
        urls.append(
            try TestImages.write(TestImages.graphic(width: 900, height: 600), as: .png, to: folder.appendingPathComponent("graphic.png")))
        urls.append(
            try TestImages.write(
                TestImages.photo(width: 500, height: 500, alpha: true), as: .png, to: folder.appendingPathComponent("alpha.png")))
        urls.append(
            try TestImages.write(
                TestImages.uiScreenshot(width: 1440, height: 900), as: .png,
                to: folder.appendingPathComponent("screenshot.png"), properties: TestImages.retinaScreenshotProperties))
        urls.append(
            try TestImages.write(TestImages.sixteenBit(width: 600, height: 400), as: .png, to: folder.appendingPathComponent("deep.png")))
        urls.append(
            try TestImages.write(
                TestImages.photo(width: 400, height: 300), as: .jpeg, to: folder.appendingPathComponent("small.jpg"), quality: 0.3))
        if WebPCodec.isAvailable {
            let webp = folder.appendingPathComponent("photo.webp")
            try WebPCodec.encode(TestImages.photo(width: 1200, height: 900), quality: 1).write(to: webp)
            urls.append(webp)
        }
        let pdf = folder.appendingPathComponent("doc.pdf")
        try TestPDFs.write(to: pdf, pages: 2, imagePixels: 1800)
        urls.append(pdf)
        urls.append(
            try TestImages.write(TestImages.photo(width: 800, height: 600), as: .tiff, to: folder.appendingPathComponent("photo.tiff")))
        urls.append(
            try TestImages.write(TestImages.graphic(width: 600, height: 400), as: .bmp, to: folder.appendingPathComponent("graphic.bmp")))
        urls.append(
            try TestImages.write(TestImages.graphic(width: 400, height: 300), as: .gif, to: folder.appendingPathComponent("still.gif")))
        let svg = folder.appendingPathComponent("drawing.svg")
        try Data(Self.svgFixture.utf8).write(to: svg)
        urls.append(svg)
        return urls
    }

    static let svgFixture = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!-- exported -->
        <svg xmlns="http://www.w3.org/2000/svg" xmlns:inkscape="http://www.inkscape.org/namespaces/inkscape" viewBox="0 0 120 80">
          <metadata>generator</metadata>
          <g inkscape:label="Layer 1">
            <rect x="4.000000001" y="4.000000001" width="112.00000001" height="72.00000001" rx="12.123456" fill="#3A7BFD"/>
            <path d="M 20.123456789,20.987654321 L 100.111111111,20.222222222 L 60.333333333,60.444444444 Z" fill="#ffffff"/>
          </g>
        </svg>
        """

    @Test("Every goal produces the recorded output for every fixture")
    func goldenOutputs() async throws {
        let folder = try TestImages.makeTemporaryFolder("Golden")
        defer { try? FileManager.default.removeItem(at: folder) }
        let fixtures = try Self.makeFixtures(in: folder)
        let engines: [any CompressionEngine] = [ImageEngine(), PDFEngine(), SVGEngine()]
        var actual: [String: Entry] = [:]
        var timings: [String: Double] = [:]
        for goal in Goal.allCases {
            let start = ContinuousClock.now
            for url in fixtures {
                let item = try #require(FileIntake().resolve([url]).items.first)
                let job = Job.batch(from: [item], goal: goal, customTargetBytes: 150_000)[0]
                let engine = try #require(engines.first { $0.supports(job.kind) })
                let output = try await engine.compress(job) { _ in }
                let hash = SHA256.hash(data: output.data).map { String(format: "%02x", $0) }.joined()
                actual["\(goal.rawValue)/\(url.lastPathComponent)"] = Entry(
                    kind: output.kind.rawValue, bytes: output.data.count, sha256: hash,
                    passThrough: output.passThrough?.rawValue, missedTarget: output.missedTarget
                )
            }
            timings[goal.rawValue] =
                Double((ContinuousClock.now - start).components.attoseconds) / 1e18
                + Double((ContinuousClock.now - start).components.seconds)
        }
        print(
            "GOLDEN TIMINGS: "
                + timings.sorted { $0.key < $1.key }.map { "\($0.key)=\(String(format: "%.2f", $0.value))s" }.joined(separator: " "))

        if ProcessInfo.processInfo.environment["SMALLARIZO_RECORD_GOLDEN"] == "1" {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(actual).write(to: Self.goldenURL)
            print("GOLDEN RECORDED: \(actual.count) entries")
            return
        }
        let expected = try JSONDecoder().decode([String: Entry].self, from: Data(contentsOf: Self.goldenURL))
        #expect(Set(actual.keys) == Set(expected.keys))
        for (key, value) in expected.sorted(by: { $0.key < $1.key }) {
            guard let got = actual[key] else { continue }
            if value.kind == "pdf" {
                #expect(
                    got.kind == value.kind && got.passThrough == value.passThrough && got.missedTarget == value.missedTarget,
                    "\(key) changed")
                #expect(abs(got.bytes - value.bytes) <= max(value.bytes / 100, 64), "\(key) size \(got.bytes) vs \(value.bytes)")
            } else if Self.isCI && (value.kind == "jpeg" || value.kind == "heic") {
                #expect(
                    got.kind == value.kind && got.passThrough == value.passThrough && got.missedTarget == value.missedTarget,
                    "\(key) changed: \(String(describing: got)) vs \(value)")
                #expect(abs(got.bytes - value.bytes) <= value.bytes * 8 / 100, "\(key) size \(got.bytes) vs \(value.bytes)")
            } else {
                #expect(got == value, "\(key) changed: \(String(describing: got)) vs \(value)")
            }
        }
    }
}
