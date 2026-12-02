# Smallarizo

Smallarizo is a small macOS menu bar app that makes images and PDFs smaller – completely offline, on your Mac.
Drag files to the edge of the screen, pick a goal, and drag the smaller copies wherever you need them.

## Features

- **Drop zone at the screen edge** that slides out while you drag images, PDFs or folders (position and screen configurable).
- **Goals:** *Automatic* (looks like the original), *Fit to size* (1 MB, 2 MB, 5 MB or your own size) and *Tiny*.
- **Honest quality:** every result shows whether a difference is visible, with an option to take the better-quality version.
- **Formats:** JPEG, PNG, HEIC, WebP, TIFF, BMP, GIF, AVIF, JPEG XL, SVG and PDF; optional WebP output.
- **Merge into one PDF**, share, mail, copy or drag the results out; paste images with ⌘V.
- **Finder integration:** service in the context menu, “Open With”, and a Shortcuts action.
- **Optional, off by default:** new screenshots from a folder you choose can be offered at the screen edge. Smallarizo never reads the clipboard on its own.
- **Originals are never changed, moved or deleted.** Results are new files (temporary, next to the original, or in a folder); existing files are never overwritten.
- **Private by design:** no network code, no telemetry, App Sandbox with three entitlements.
- English and German (selectable in Settings → General).

## Requirements

- macOS 26 or later
- Xcode 26 or later (Swift 6)
- To build the bundled libraries: `cmake`, Rust (`cargo`, `cbindgen`, target `x86_64-apple-darwin`) and `git`

## Building

```sh
Scripts/build-all.sh
```

This builds libwebp, oxipng and qpdf (with libjpeg-turbo) as XCFrameworks into `Vendor/` (versions in `Scripts/versions.env`) and regenerates the license list. Then open `Smallarizo.xcodeproj`, choose the scheme **Smallarizo** and run it (“Sign to Run Locally”, no team needed).

Tests:

```sh
cd Packages/SmallarizoKit && swift test
xcodebuild test -project Smallarizo.xcodeproj -scheme Smallarizo -destination 'platform=macOS'
```

The golden test in `Packages/SmallarizoKit/Tests/RegressionTests` must stay byte-identical unless the compression is changed on purpose.

Architecture: [ARCHITECTURE.md](ARCHITECTURE.md). Manual test checklist: [docs/TESTING.md](docs/TESTING.md). Releasing: [docs/RELEASE.md](docs/RELEASE.md).

## Third-party libraries

Smallarizo bundles [libwebp](https://chromium.googlesource.com/webm/libwebp) (BSD-3-Clause), [oxipng](https://github.com/shssoichiro/oxipng) (MIT) with its Rust crates, [qpdf](https://github.com/qpdf/qpdf) (Apache-2.0) and [libjpeg-turbo](https://github.com/libjpeg-turbo/libjpeg-turbo) (BSD-3-Clause, IJG, zlib). Their license texts are in `ThirdParty/` and shown in the app under Settings → About → Open-source licences. These libraries keep their own licenses.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

Smallarizo is licensed under the GNU General Public License v3.0 (GPL-3.0). See [LICENSE](LICENSE).

Copyright © 2026 michelu89. The bundled third-party libraries keep their own licenses (all GPL-3.0 compatible).
