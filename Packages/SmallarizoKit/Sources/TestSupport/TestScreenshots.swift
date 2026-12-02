import CoreEngine
import CoreGraphics
import CoreText
import Foundation
import ImageIO

public extension TestImages {
    static var retinaScreenshotProperties: [CFString: Any] {
        [
            kCGImagePropertyDPIWidth: 144,
            kCGImagePropertyDPIHeight: 144,
            kCGImagePropertyExifDictionary: [kCGImagePropertyExifUserComment: "Screenshot"] as [CFString: Any],
        ]
    }

    static func uiScreenshot(width: Int = 2880, height: Int = 1800, photoInset: Bool = false) -> CGImage {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace.sRGBSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )!
        let W = CGFloat(width), H = CGFloat(height)
        context.setFillColor(CGColor(red: 0.93, green: 0.94, blue: 0.96, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: W, height: H))

        let gradient = CGGradient(
            colorsSpace: CGColorSpace.sRGBSpace,
            colors: [CGColor(red: 0.97, green: 0.97, blue: 0.98, alpha: 1), CGColor(red: 0.90, green: 0.91, blue: 0.93, alpha: 1)]
                as CFArray,
            locations: [0, 1]
        )!
        context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: H), end: CGPoint(x: 0, y: H - 104), options: [])
        for (i, color) in [
            CGColor(red: 1, green: 0.37, blue: 0.34, alpha: 1), CGColor(red: 1, green: 0.74, blue: 0.18, alpha: 1),
            CGColor(red: 0.16, green: 0.79, blue: 0.25, alpha: 1),
        ].enumerated() {
            context.setFillColor(color)
            context.fillEllipse(in: CGRect(x: 36 + CGFloat(i) * 44, y: H - 70, width: 28, height: 28))
        }

        context.setFillColor(CGColor(red: 0.86, green: 0.88, blue: 0.92, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 520, height: H - 104))
        context.setFillColor(CGColor(red: 0.20, green: 0.48, blue: 0.96, alpha: 1))
        context.addPath(
            CGPath(roundedRect: CGRect(x: 24, y: H - 260, width: 472, height: 64), cornerWidth: 14, cornerHeight: 14, transform: nil))
        context.fillPath()

        func text(_ string: String, x: CGFloat, y: CGFloat, size: CGFloat, color: CGColor) {
            let font = CTFontCreateWithName("Helvetica" as CFString, size, nil)
            let attributes: [CFString: Any] = [kCTFontAttributeName: font, kCTForegroundColorAttributeName: color]
            let line = CTLineCreateWithAttributedString(CFAttributedStringCreate(nil, string as CFString, attributes as CFDictionary)!)
            context.textPosition = CGPoint(x: x, y: y)
            CTLineDraw(line, context)
        }
        let words = ["Projekt", "Bericht", "Entwurf", "Bilder", "Rechnung", "Notizen", "Termine", "Archiv", "Kunden", "Vorlage"]
        for row in 0..<Int((H - 330) / 70) {
            text(
                "\(words[row % words.count]) \(row + 1)", x: 60, y: H - 320 - CGFloat(row) * 70, size: 30,
                color: CGColor(gray: 0.15, alpha: 1))
        }

        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 560, y: 40, width: W - 600, height: H - 184))
        var y = H - 220
        var row = 0
        while y > 120 {
            let line = (0..<12).map { words[($0 * 7 + row) % words.count].lowercased() }.joined(separator: " ")
            text(
                line, x: 620, y: y, size: 26,
                color: row % 9 == 0 ? CGColor(red: 0.1, green: 0.3, blue: 0.8, alpha: 1) : CGColor(gray: 0.2, alpha: 1))
            if row % 6 == 5 {
                context.setFillColor(CGColor(red: 0.20, green: 0.48, blue: 0.96, alpha: 1))
                context.addPath(
                    CGPath(
                        roundedRect: CGRect(x: W - 420, y: y - 12, width: 300, height: 56), cornerWidth: 12, cornerHeight: 12,
                        transform: nil))
                context.fillPath()
                text("Speichern", x: W - 340, y: y + 4, size: 26, color: CGColor(gray: 1, alpha: 1))
            }
            y -= 46
            row += 1
        }
        addGrain(context, regions: [CGRect(x: 0, y: 0, width: 520, height: H - 104), CGRect(x: 0, y: H - 104, width: W, height: 104)])
        if photoInset {
            let photo = TestImages.photo(width: 900, height: 600)
            context.draw(photo, in: CGRect(x: W - 1060, y: 160, width: 900, height: 600))
        }
        return context.makeImage()!
    }

    private static func addGrain(_ context: CGContext, regions: [CGRect]) {
        guard let data = context.data else { return }
        let bytesPerRow = context.bytesPerRow, height = context.height
        let p = data.bindMemory(to: UInt8.self, capacity: bytesPerRow * height)
        var rng = Noise(state: 0xA5A5_5A5A_1234_5678)
        for region in regions {
            for y in Int(region.minY)..<min(Int(region.maxY), height) {
                let row = (height - 1 - y) * bytesPerRow
                for x in Int(region.minX)..<min(Int(region.maxX), context.width) {
                    let delta = Int(rng.next() % 3) - 1
                    for c in 0..<3 {
                        let i = row + x * 4 + c
                        p[i] = UInt8(clamping: Int(p[i]) + delta)
                    }
                }
            }
        }
    }

    static func writeAnimatedPNG(to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 2, nil)!
        let frameProperties: [CFString: Any] = [kCGImagePropertyPNGDictionary: [kCGImagePropertyAPNGDelayTime: 0.5] as [CFString: Any]]
        CGImageDestinationSetProperties(
            destination, [kCGImagePropertyPNGDictionary: [kCGImagePropertyAPNGLoopCount: 0] as [CFString: Any]] as CFDictionary)
        CGImageDestinationAddImage(destination, photo(width: 120, height: 80), frameProperties as CFDictionary)
        CGImageDestinationAddImage(destination, graphic(width: 120, height: 80), frameProperties as CFDictionary)
        precondition(CGImageDestinationFinalize(destination))
    }

    static func sixteenBit(width: Int, height: Int) -> CGImage {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 16, bytesPerRow: 0,
            space: CGColorSpace.sRGBSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder16Little.rawValue
        )!
        context.draw(photo(width: width, height: height), in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }
}
