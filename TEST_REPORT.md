# TEST_REPORT.md — Verification Status & Known Limitations

## 1. Execution Environment Transparency

- **Build Container OS**: Linux (Node.js / TypeScript / Playwright Chromium available; **macOS / Xcode / `swiftc` / `xcodebuild` are NOT installed in this container**).
- **Strict Honesty Policy**: In accordance with Section 13 of the project instructions, no claim is made that `xcodebuild` or `XCTest`/`XCUITest` binaries were compiled or executed on macOS inside this Linux environment. All native Swift/SwiftUI/SwiftData source files and Xcode project definitions have been statically audited for Swift 5.9 / iOS 17 API accuracy and are ready for `⌘U` execution on macOS.

## 2. Executed Verification Suites (Linux Container)

### A. Automated Business-Rule Unit Tests (`node:test` on `src/core/dailyEngine.test.ts`)
Mirrors the exact PRD business rules (`BR-01`–`BR-10`) and acceptance criteria (`AC01`–`AC26`) implemented in `SwiftDataDailyRepository.swift` and `DateKeyService.swift`:
- Fresh install offline initialization & `trackingStartDate` without empty `DailyRecord` (AC01, BR-10)
- Single-tap check-in & rapid duplicate idempotency preserving `checkInAt` (AC02, AC03, BR-01)
- Cancel confirmation & note preservation + same-day re-check-in new timestamp (AC04, AC05, AC06, BR-03)
- Past & future check-in blocking; `beforeTracking` vs `missed` vs `future` status resolution (AC07, AC20, BR-02, BR-04)
- Midnight rollover refresh & stale-date rejection (`MSG-05`) (AC08, AC10)
- Simulated storage commit failure rollback (`MSG-04`) (AC09, AC25)
- Independent Vietnamese + emoji + multiline note creation, edit timestamp preservation (`noteCreatedAt` vs `noteUpdatedAt`), and past-date notes before `trackingStartDate` (AC11, AC12, AC13, AC14)
- Title-only / whitespace draft saving (`NoteDraft`) & emptying existing note without auto-deletion (AC15, AC16, BR-08)
- Note + draft deletion without touching check-in (AC17)
- Immediate flush before 500ms debounce window (AC18)
- Timezone shift preserving historical `dateKey` & original `checkInTimeZone`, and locking future commit in editor (AC22, AC26, BR-09)
- Theme & language persistence without altering user note text or `dateKey` (AC23)
- Grapheme cluster length limits (120 / 10,000) without silent truncation (`MSG-07`) (AC24, BR-07)
- Device clock rolled back before `trackingStartDate` lock (BR-05)

### B. End-to-End Browser Verification (`playwright-cli` on Interactive Simulator & Workbench)
- Desktop (`1440×900`) and Mobile (`390×844`) visual and interactive checks covering S01 Today, S02 Calendar, S03 Note Editor, S04 Daily Detail, S06 Settings, Light/Dark mode, VI/EN switching, reload persistence, and Xcode Source Explorer.

## 3. Native Xcode Suites Ready for macOS Execution

| Suite | File | Target | Coverage |
| :--- | :--- | :--- | :--- |
| Business Rules | `Daily/Tests/UnitTests/DailyBusinessRulesTests.swift` | `DailyUnitTests` | AC01–AC10, AC23, BR-01–BR-05 |
| Date & Timezone | `Daily/Tests/UnitTests/DateKeyAndTimezoneTests.swift` | `DailyUnitTests` | AC08, AC20, AC22, AC26, BR-04, BR-09 |
| Note & Drafts | `Daily/Tests/UnitTests/NoteValidationAndDraftTests.swift` | `DailyUnitTests` | AC11–AC17, AC24, BR-06–BR-08 |
| Critical UI Flows | `Daily/Tests/UITests/DailyUITests.swift` | `DailyUITests` | S01→S03, S02→S04, S06 end-to-end |

## 4. Known Issues & Limitations

1. **macOS Xcode Compilation Pending**: Must be opened in Xcode 15.4+ on macOS to compile SwiftData `@Model` macros, verify SwiftUI Previews, and run `XCTest` / `XCUITest` (`⌘U`).
2. **App Icon Artwork**: `AppIcon.appiconset/Contents.json` is configured for iOS 17 single-size 1024×1024 PNG; drop a final 1024×1024 app icon asset before App Store / TestFlight distribution.
3. **Physical iPhone Checks Required for Release Sign-Off**: AC21 (force-quit + device reboot persistence), AC27 (hardware VoiceOver rotor & XXL Dynamic Type on iPhone SE / iPhone 15 Pro Max), and NFR-03 (500ms benchmark with 3,650 days of SwiftData records) must be executed on real iOS hardware.
4. **SwiftData Schema Migration**: V1.0 uses `schemaVersion = 1` and pre-includes V1.1 reminder columns on `UserSettings` so V1.1 requires only lightweight migration.
