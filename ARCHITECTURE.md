# Smallarizo – Architecture

## Modules

| Module | Contents | AppKit allowed? |
|---|---|---|
| **App** (Xcode target) | SwiftUI interface, `AppState`, panel control, sharing/email, settings, services/“Open With”, screenshot watcher | yes |
| **DropKit** | AppKit building blocks: `FloatingPanel`, `DragMonitor`, `DropTargetView`/`DragOutView`, `DropReader` (file URLs, file promises, image data) | yes |
| **CoreEngine** | Models (`Job`, `Goal`, `JobResult`, `ImageKind`), `FileIntake`, `JobScheduler` (actor), `EngineRouter`, `QualityGuard` (SSIM), pure decisions (`ResultDescription`, `TargetSizeChoice`, `ScreenshotWatchPolicy`, `BurstBatcher`), `BlockingWork`, `CloudFiles` | no |
| **ImageEngine** | JPEG/PNG/HEIC/WebP/TIFF/BMP/GIF/AVIF/JPEG XL and SVG: decoding, analysis, screenshot detection, palette (`PaletteQuantizer`, `IndexedPNG`), target size search, `ImageWriter`, `SVGEngine`/`SVGMinifier`, bridges to libwebp/oxipng | no |
| **PDFEngine** | PDFKit preflight, qpdf via the C++ shim `CBridges`; `PDFMerger` combines originals (PDF pages and images as single pages) with PDFKit/CoreGraphics, then the normal PDF path runs once | no |
| **Storage** | `ResultStore`, `Cleanup`, `HistoryStore`, `BookmarkStore`, `OriginalWriter` (stage as a hidden file, verify with `ResultVerifier`, then move to a free name – originals are never touched), `DiskSpace` | no |
| **TestSupport** | test images/PDFs generated in code (tests only) | – |

Third-party libraries (libwebp, oxipng, qpdf with libjpeg-turbo) are static XCFrameworks in `Vendor/`, built by `Scripts/build-all.sh` from pinned upstream versions (`Scripts/versions.env`). They are only linked when the XCFramework exists.

## Data flow

```
Drop / service / Open With / Choose files / screenshot / ⌘V
        │
        ▼
AppState.start(urls, goal) ──► FileIntake (background) ──► Job.batch (budget split)
        │
        ▼
JobScheduler.run(jobs) ──► EngineRouter ──► ImageEngine / PDFEngine / SVGEngine ──► ResultStore (tmp/Results/<UUID>/)
        │  AsyncStream<JobEvent>
        ▼
AppState.apply(event) ──► file cards, result summary, save options (SaveOptions), history
```

All entry points (drop, Finder service, “Open With”, file picker, screenshots, paste) take the same path (`askForGoal` → `choose` → `start`, or `receiveDrop` → `start`).

## Panel state machine

`PanelMachine` (pure, tested in `PanelMachineTests`) has exactly one state at a time:
`hidden`, `dropZone`, `choosingGoal`, `working`, `results`, `addingMore`, `mergeSetup`, `mailOffer`.
Events (`dragBegan`, `dropped`, `jobsFinished`, `closePressed`, `mailPressed`, `idleTimeout`, …) are fed in through `AppState.send(_:)`; `PanelController.sync` shows or hides the window accordingly. No other code sets visibility directly.

The panel is a fixed-size, non-activating window; the SwiftUI content animates inside it and mouse events pass through outside the visible area.

## Concurrency

- Swift 6 with strict checking. UI state is `@MainActor`.
- `JobScheduler` is an actor; parallelism is limited by the core count and a memory budget based on the measured footprint.
- Blocking C libraries (libwebp, oxipng, qpdf) run through `BlockingWork` on their own dispatch queue, not in the Swift thread pool.
- Blocking file/ImageIO/PDFKit work from the app runs structured through `Background.run` (`@concurrent`); cancellation is passed on. Only pure cleanup work runs detached on purpose.
- `@unchecked Sendable` only where justified (immutable CGImage/property lists, lock-protected storage).

## Errors and diagnostics

- Engine errors are typed (`CompressionError`); user-facing texts live in one place (`CompressionError.message`, `ResultDescription.text`).
- Logging uses `os.Logger`, subsystem `app.smallarizo.mac`, categories `panel`, `jobs`, `sharing`, `menu`, `storage`.

## Localization

- English is the source language; German is a full translation. String catalogs: `App/Resources/Localizable.xcstrings`, `AppShortcuts.xcstrings`, `ServicesMenu.xcstrings`, `InfoPlist.xcstrings` and `Packages/SmallarizoKit/Sources/DropKit/Resources/Localizable.xcstrings`.
- `LocalizationTests` fails if a German translation is missing; `Scripts/check-localization.py` checks that every text used in code is in a catalog.
- The app language can be chosen in Settings → General (stored as the app’s own `AppleLanguages`); numbers and the output suffix (“-small”/“-klein”) follow it.

## Adding a format or a goal

- **Format:** add a case to `ImageKind` (UTType, extension), define the routing in `EngineRouter.plan`, implement the engine (`CompressionEngine`) and register it with the `EngineRouter` in `AppState`/`Intents`, extend detection in `FileIntake` and `FilePanels.supportedTypes`, add a golden fixture in `GoldenOutputTests` and re-record the reference on purpose.
- **Goal:** add a case to `Goal` (target size, edge limit, SSIM threshold), texts/symbol in `Goal+UI.swift`, a routing rule if needed, the tile in `DropStateView` and the Shortcuts entry in `PresetEntity` (its name is kept so existing shortcuts keep working).

## Quality assurance

- `swift test` in the package (including the golden test: images byte-identical, PDFs ±1 % because of date/ID) and `xcodebuild test` (app: state machine, every control, services, screenshots, localization, licenses).
- `OriginalsUntouchedTests` checks that originals are byte-identical and in place after all flows.
- Memory test: `SMALLARIZO_MEMORY_TEST=1 swift test -c release --filter MemoryBudgetTests`.
- Formatting: `xcrun swift-format format -i -r --configuration .swift-format App AppTests Packages/SmallarizoKit/Sources Packages/SmallarizoKit/Tests`.
