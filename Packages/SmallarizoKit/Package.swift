// swift-tools-version: 6.2
import Foundation
import PackageDescription

let vendor = URL(fileURLWithPath: Context.packageDirectory).appendingPathComponent("../../Vendor").standardizedFileURL
func vendored(_ name: String) -> Bool {
    FileManager.default.fileExists(atPath: vendor.appendingPathComponent("\(name).xcframework").path)
}
let hasWebP = vendored("WebP")
let hasOxiPNG = vendored("OxiPNG")
let hasQPDF = vendored("QPDF")

var targets: [Target] = [
    .target(name: "CoreEngine"),
    .target(
        name: "ImageEngine",
        dependencies: ["CoreEngine"]
            + (hasWebP ? [.target(name: "WebP")] : [])
            + (hasOxiPNG ? [.target(name: "OxiPNG")] : [])
    ),
    .target(
        name: "PDFEngine",
        dependencies: ["CoreEngine", "ImageEngine"] + (hasQPDF ? [.target(name: "CBridges")] : [])
    ),
    .target(name: "Storage", dependencies: ["CoreEngine"]),
    .target(name: "DropKit", resources: [.process("Resources")]),
    .target(name: "TestSupport", dependencies: ["CoreEngine"]),
    .testTarget(name: "CoreEngineTests", dependencies: ["CoreEngine", "ImageEngine", "Storage", "TestSupport"]),
    .testTarget(name: "DropKitTests", dependencies: ["DropKit", "TestSupport"]),
    .testTarget(name: "ImageEngineTests", dependencies: ["ImageEngine", "CoreEngine", "TestSupport"]),
    .testTarget(name: "PDFEngineTests", dependencies: ["PDFEngine", "CoreEngine", "TestSupport"]),
    .testTarget(
        name: "RegressionTests", dependencies: ["ImageEngine", "PDFEngine", "CoreEngine", "Storage", "TestSupport"], exclude: ["golden.json", "golden-traits.json"]),
]
if hasWebP { targets.append(.binaryTarget(name: "WebP", path: "../../Vendor/WebP.xcframework")) }
if hasOxiPNG { targets.append(.binaryTarget(name: "OxiPNG", path: "../../Vendor/OxiPNG.xcframework")) }
if hasQPDF {
    targets.append(.binaryTarget(name: "QPDF", path: "../../Vendor/QPDF.xcframework"))
    targets.append(
        .target(
            name: "CBridges",
            dependencies: ["QPDF"],
            linkerSettings: [.linkedLibrary("z"), .linkedLibrary("c++")]
        ))
}

let package = Package(
    name: "SmallarizoKit",
    defaultLocalization: "en",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "DropKit", targets: ["DropKit"]),
        .library(name: "CoreEngine", targets: ["CoreEngine"]),
        .library(name: "ImageEngine", targets: ["ImageEngine"]),
        .library(name: "PDFEngine", targets: ["PDFEngine"]),
        .library(name: "Storage", targets: ["Storage"]),
    ],
    targets: targets,
    swiftLanguageModes: [.v6],
    cxxLanguageStandard: .cxx20
)
