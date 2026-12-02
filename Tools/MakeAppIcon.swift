import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha)
}

func sheetPath() -> CGPath {
    let path = CGMutablePath()
    path.move(to: CGPoint(x: 300, y: 220))
    path.addLine(to: CGPoint(x: 612, y: 220))
    path.addLine(to: CGPoint(x: 724, y: 332))
    path.addQuadCurve(to: CGPoint(x: 724, y: 804), control: CGPoint(x: 612, y: 512))
    path.addLine(to: CGPoint(x: 300, y: 804))
    path.addQuadCurve(to: CGPoint(x: 300, y: 220), control: CGPoint(x: 412, y: 512))
    path.closeSubpath()
    return path
}

func drawIcon(side: Int) -> CGImage {
    let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
    let context = CGContext(
        data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
        space: srgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    let scale = CGFloat(side) / 1024
    context.translateBy(x: 0, y: CGFloat(side))
    context.scaleBy(x: scale, y: -scale)

    let body = CGPath(roundedRect: CGRect(x: 80, y: 80, width: 864, height: 864), cornerWidth: 196, cornerHeight: 196, transform: nil)
    context.saveGState()
    context.addPath(body)
    context.clip()
    let background = CGGradient(colorsSpace: srgb, colors: [color(0x3A7BFD), color(0x6B3FE0)] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(background, start: CGPoint(x: 80, y: 80), end: CGPoint(x: 944, y: 944), options: [])
    context.restoreGState()

    let sheet = sheetPath()
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -18 * scale), blur: 22 * scale, color: color(0x1A1050, 0.35))
    context.addPath(sheet)
    context.setFillColor(color(0xFFFFFF))
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(sheet)
    context.clip()
    let paper = CGGradient(colorsSpace: srgb, colors: [color(0xFFFFFF), color(0xE6ECFF)] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(paper, start: CGPoint(x: 512, y: 220), end: CGPoint(x: 512, y: 804), options: [])
    context.restoreGState()

    let fold = CGMutablePath()
    fold.move(to: CGPoint(x: 612, y: 220))
    fold.addLine(to: CGPoint(x: 612, y: 332))
    fold.addLine(to: CGPoint(x: 724, y: 332))
    fold.closeSubpath()
    context.addPath(fold)
    context.setFillColor(color(0xC9D4FF))
    context.fillPath()

    if side >= 64 {
        context.setStrokeColor(color(0x6B3FE0, 0.28))
        context.setLineWidth(22)
        context.setLineCap(.round)
        for (x, y, length) in [(360.0, 300.0, 200.0), (372, 360, 220), (440, 664, 150), (410, 724, 210)] {
            context.move(to: CGPoint(x: x, y: y))
            context.addLine(to: CGPoint(x: x + length, y: y))
        }
        context.strokePath()
    }
    return context.makeImage()!
}

func writePNG(_ image: CGImage, to url: URL) {
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, nil)
    precondition(CGImageDestinationFinalize(destination))
}

let output = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.appiconset")
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

var entries: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        writePNG(drawIcon(side: pixels), to: output.appendingPathComponent(name))
        entries.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": entries, "info": ["author": "xcode", "version": 1]]
let json = try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
try json.write(to: output.appendingPathComponent("Contents.json"))
print("Wrote \(entries.count) icon images to \(output.path)")
