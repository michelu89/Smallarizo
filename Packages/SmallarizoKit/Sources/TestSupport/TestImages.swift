import CoreEngine
import CoreGraphics
import CoreText
import Foundation
import ImageIO

public enum TestImages {
    struct Noise {
        init(state: UInt64) { self.state = state }
        var state: UInt64
        mutating func next() -> UInt8 {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return UInt8(truncatingIfNeeded: state >> 24)
        }
    }

    public static func photo(
        width: Int, height: Int, alpha: Bool = false, noise amplitude: Int = 24, seed: UInt64 = 0x9E3779B97F4A7C15
    ) -> CGImage {
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        var rng = Noise(state: seed)
        for y in 0..<height {
            let fy = Double(y) / Double(max(height - 1, 1))
            for x in 0..<width {
                let fx = Double(x) / Double(max(width - 1, 1))
                let wave = (sin(fx * 9.0) * cos(fy * 7.0) + 1) / 2
                let grain = Int(rng.next()) % (2 * amplitude + 1) - amplitude
                let chroma = max(1, amplitude / 4)
                let jitter = { (base: Double) -> UInt8 in
                    let n = Int(rng.next()) % (2 * chroma + 1) - chroma
                    return UInt8(clamping: Int(base * 255) + grain + n)
                }
                let i = y * bytesPerRow + x * 4
                let a: Double = alpha ? max(0, min(1, 1.2 - hypot(fx - 0.5, fy - 0.5) * 2)) : 1
                pixels[i] = UInt8(Double(jitter(0.2 + 0.6 * fx)) * a)
                pixels[i + 1] = UInt8(Double(jitter(0.3 + 0.5 * wave)) * a)
                pixels[i + 2] = UInt8(Double(jitter(0.8 - 0.6 * fy)) * a)
                pixels[i + 3] = UInt8(a * 255)
            }
        }
        let info = alpha ? CGImageAlphaInfo.premultipliedLast.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue
        let provider = CGDataProvider(data: Data(pixels) as CFData)!
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: bytesPerRow,
            space: CGColorSpace.sRGBSpace, bitmapInfo: CGBitmapInfo(rawValue: info),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )!
    }

    public static func graphic(width: Int, height: Int, alpha: Bool = false) -> CGImage {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace.sRGBSpace,
            bitmapInfo: (alpha ? CGImageAlphaInfo.premultipliedLast : CGImageAlphaInfo.noneSkipLast).rawValue
        )!
        if !alpha {
            context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        context.setFillColor(CGColor(red: 0.15, green: 0.4, blue: 0.85, alpha: 1))
        context.fill(CGRect(x: 0, y: height - 60, width: width, height: 60))
        context.setFillColor(CGColor(red: 0.92, green: 0.92, blue: 0.94, alpha: 1))
        for row in 0..<6 {
            context.fill(CGRect(x: 40, y: 40 + row * 70, width: width / 2, height: 40))
        }
        let font = CTFontCreateWithName("Helvetica" as CFString, 28, nil)
        let attributes: [CFString: Any] = [kCTFontAttributeName: font, kCTForegroundColorAttributeName: CGColor(gray: 0.1, alpha: 1)]
        for row in 0..<8 {
            let text = CFAttributedStringCreate(
                nil, "Testzeile \(row): Smallarizo komprimiert lokal." as CFString, attributes as CFDictionary)!
            let line = CTLineCreateWithAttributedString(text)
            context.textPosition = CGPoint(x: CGFloat(width / 2 + 20), y: CGFloat(60 + row * 50))
            CTLineDraw(line, context)
        }
        return context.makeImage()!
    }

    public static var gpsProperties: [CFString: Any] {
        [
            kCGImagePropertyGPSDictionary: [
                kCGImagePropertyGPSLatitude: 48.137154,
                kCGImagePropertyGPSLatitudeRef: "N",
                kCGImagePropertyGPSLongitude: 11.576124,
                kCGImagePropertyGPSLongitudeRef: "E",
                kCGImagePropertyGPSAltitude: 519.0,
            ] as [CFString: Any],
            kCGImagePropertyExifDictionary: [
                kCGImagePropertyExifBodySerialNumber: "SN-1234567890",
                kCGImagePropertyExifLensSerialNumber: "LENS-42",
                kCGImagePropertyExifDateTimeOriginal: "2026:11:13 12:00:00",
            ] as [CFString: Any],
            kCGImagePropertyTIFFDictionary: [
                kCGImagePropertyTIFFMake: "TestCam",
                kCGImagePropertyTIFFModel: "Synthetic 1",
            ] as [CFString: Any],
        ]
    }

    public static func encode(_ image: CGImage, as kind: ImageKind, quality: Double = 1.0, properties: [CFString: Any] = [:]) -> Data {
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data, kind.utType.identifier as CFString, 1, nil)!
        var options = properties
        if kind.isLossy { options[kCGImageDestinationLossyCompressionQuality] = quality }
        CGImageDestinationAddImage(destination, image, options as CFDictionary)
        precondition(CGImageDestinationFinalize(destination), "test image encoding failed")
        return data as Data
    }

    @discardableResult
    public static func write(
        _ image: CGImage, as kind: ImageKind, to url: URL, quality: Double = 1.0, properties: [CFString: Any] = [:]
    ) throws -> URL {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encode(image, as: kind, quality: quality, properties: properties).write(to: url)
        return url
    }

    public static func makeTemporaryFolder(_ name: String = "SmallarizoTests") throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(name, isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    public static func properties(of data: Data) -> [CFString: Any] {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return [:] }
        return CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
    }

    public static func image(from data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    public static func intakeItem(for url: URL) -> IntakeItem? {
        FileIntake().resolve([url]).items.first
    }
}
