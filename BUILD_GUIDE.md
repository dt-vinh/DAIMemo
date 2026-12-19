# BUILD_GUIDE.md — Building & Running Daily on macOS / iPhone

## Prerequisites

- **macOS**: macOS 14 (Sonoma) or later
- **Xcode**: Xcode 15.4 or Xcode 16+ (Swift 5.9+, iOS 17.0 SDK)
- **Target Device**: iPhone Simulator (iOS 17+) or physical iPhone running iOS 17.0+
- **Optional**: [XcodeGen](https://github.com/yonaskolb/XcodeGen) if regenerating `Daily.xcodeproj` from `project.yml`

## 1. Open in Xcode

```bash
open Daily.xcodeproj
```

*(Optional: if you add or move Swift files, regenerate the project cleanly with `xcodegen generate`.)*

## 2. Configure Signing (Physical iPhone Only)

1. Select the **Daily** project in the Xcode Project Navigator.
2. Select the **Daily** target → **Signing & Capabilities**.
3. Enable **Automatically manage signing** and select your Apple Developer Team.
4. Change `PRODUCT_BUNDLE_IDENTIFIER` (`com.dailyapp.Daily`) if needed to a unique reverse-DNS identifier.

## 3. Build & Run

- Select an iPhone simulator (e.g., **iPhone 15 Pro — iOS 17.5**) or a connected iPhone.
- Press **⌘R** to build and run.
- Verify completely offline operation by enabling **Airplane Mode** on a physical device.

## 4. Run Automated Tests in Xcode

### Via Xcode UI
- Press **⌘U** to run both `DailyUnitTests` and `DailyUITests`.

### Via Command Line (`xcodebuild`)

```bash
xcodebuild test \
  -project Daily.xcodeproj \
  -scheme Daily \
  -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=latest'
```

## 5. Run Logic Engine Tests in This Linux Workspace

Because `xcodebuild` and `swiftc` require macOS, the TypeScript mirror of the PRD business rules (`src/core/dailyEngine.ts`) is verified directly inside this container:

```bash
npx --yes tsx --test src/core/dailyEngine.test.ts
```

## 6. Known Environment Note

Wait to sign and archive for TestFlight/App Store until you execute `xcodebuild test` and manual device verification (AC01–AC27, VoiceOver, Dynamic Type XXL, force-quit reboot test AC21) on macOS + physical iPhone.
