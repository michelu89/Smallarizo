# Releasing on GitHub

## Automatic release (recommended)

1. Open *Actions → Release → Run workflow* on GitHub, choose the `main` branch and enter the version, for example `1.2.0` (format `X.Y.Z`).
2. The workflow
   - checks the version format and stops if the tag `v<version>` already exists,
   - builds the third-party libraries, runs all package and app tests (including the golden test) and checks the localization,
   - builds the release with `MARKETING_VERSION = <version>` and `CURRENT_PROJECT_VERSION = <run number>`, so Settings → About shows exactly this version,
   - verifies the version and the signature of the app,
   - creates `Smallarizo-<version>.dmg` (app plus a link to Applications) and `Smallarizo-<version>.dmg.sha256`,
   - checks that the app from the disk image has the right version, launches and loads all libraries,
   - creates the tag `v<version>` and a **pre-release** with release notes generated since the previous tag (pre-releases included), with the disk image and checksum attached.
3. Check the pre-release on GitHub. When it is good, edit it and untick “Set as a pre-release” to publish it as the latest release.

The version in the project (`MARKETING_VERSION` in Xcode) is not changed by the workflow; it only applies to the released build.

## Continuous integration

Every pull request and every push to `main` runs `.github/workflows/ci.yml`.

The macOS jobs run on the `macos-26` runner with Xcode 26.6:

- **Third-party libraries** builds libwebp, oxipng and qpdf only when the cache misses and saves the cache right after building.
- **Package tests** (optimised build, including the golden test) and **App tests** (arm64, serial, with a timeout factor for slower runners) run in parallel.
- **Release build** builds the universal app, runs the launch check (`Scripts/check-launch.sh`) and uploads it as a ZIP artifact (kept for 14 days).
- **zizmor** checks the workflows for security problems and reports to code scanning.
- **OSV scan** checks all lockfiles (Rust crates) and, through `Scripts/check-native-vulnerabilities.py`, the pinned commits of libwebp, oxipng, qpdf and libjpeg-turbo against the OSV database.
- **Dependency review** (pull requests only) fails on new dependencies with high-severity vulnerabilities or licenses that are not GPL-3.0 compatible.

CodeQL (`.github/workflows/codeql.yml`) analyses the Swift code on every push to `main`, once a week and on pull requests that change Swift, C/C++ or Rust files.

Dependabot (`.github/dependabot.yml`) proposes updates for the pinned actions and the Rust crates once a week.

## Manual release

### 1. Set the version

In Xcode, raise `MARKETING_VERSION` (e.g. `0.2.0`) and `CURRENT_PROJECT_VERSION` for the *Smallarizo* target.

### 2. Update libraries and the license list

```sh
Scripts/build-all.sh
```

Afterwards `App/Resources/ThirdPartyLicenses.json` must match the bundled libraries.

### 3. Tests

```sh
cd Packages/SmallarizoKit && swift test -c release -Xswiftc -enable-testing && cd ../..
xcodebuild test -project Smallarizo.xcodeproj -scheme Smallarizo -destination 'platform=macOS' ENABLE_HARDENED_RUNTIME=NO OTHER_CODE_SIGN_FLAGS=
```

### 4. Build the release (ad hoc signed)

```sh
xcodebuild -project Smallarizo.xcodeproj -scheme Smallarizo -configuration Release \
  -destination 'platform=macOS' -derivedDataPath build/release build
codesign --verify --deep --strict --verbose=2 build/release/Build/Products/Release/Smallarizo.app
```

The project signs ad hoc (`CODE_SIGN_IDENTITY = "-"`) with the Hardened Runtime and the App Sandbox.

### 5. Create the disk image

```sh
Scripts/make-dmg.sh build/release/Build/Products/Release/Smallarizo.app <version> dist
```

On GitHub, go to *Releases → Draft a new release*, create the tag `v<version>`, attach the disk image and the checksum file.

## Gatekeeper and notarization

An ad hoc signed app is not notarized. macOS blocks it on first launch after downloading. Users then open it via *System Settings → Privacy & Security → Open Anyway*, or build it themselves from source.

Avoiding the warning requires an Apple Developer account:

1. Sign with a “Developer ID Application” certificate (choose the team in Xcode, change `CODE_SIGN_IDENTITY`, remove `OTHER_CODE_SIGN_FLAGS`).
2. Notarize the disk image with `xcrun notarytool submit Smallarizo-<version>.dmg --keychain-profile <profile> --wait`.
3. Run `xcrun stapler staple Smallarizo-<version>.dmg`.
