# REQUIREMENTS_TRACEABILITY.md — PRD V1.0 Traceability & Conflict Resolution

Source of truth: `PRD_Daily_Checkin_Notes_iOS_V1.0.pdf` (17 pages).

## 1. Resolved Conflicts & Ambiguities Between Master Prompt and PRD

| Topic | Master Prompt | PRD V1.0 (Source of Truth) | Resolution Implemented |
| :--- | :--- | :--- | :--- |
| Primary Color Palette | Proposed Blue `#2563EB` / `#F5F5F7` | Emerald Green `#167854`, Light `#F6F7F6`, Text `#202927`, Note `#A65B16`, Destructive `#A63636` (§4.1, Q06) | Adopted PRD `#167854` emerald palette + Master Prompt Dark `#121212` canvas (since PRD §4.1 defers dark hex to semantic system tokens). |
| Check-in Screen Structure | Lists Screen 01 (Today) and Screen 02 (Check-in) | S01 Hôm nay embeds inline Check-in card for 1-tap check-in (§2.1, §5) | Modularized `CheckInCardView` under `Features/CheckIn/` and embedded it directly on `TodayView` (S01) and `DailyDetailView` (S04 for today). |
| Reminders (`UserNotifications`) | Listed in Technology Stack (§4) | Explicitly P1 / V1.1 (§2.2 F07–08, §9, §17.3 Q05) | Excluded from V1.0 UI per scope control; reserved `UserSettings` reminder columns for non-destructive V1.1 upgrade. |
| Default Language | Mentions multi-language settings | Vietnamese (`vi`) default, English (`en`) optional (§1, §4.2, §9) | Vietnamese default with instant runtime switch to English (`L10n` + `vi.lproj`/`en.lproj`). |
| Note Drafts & Timezone Metadata | Simplified `DailyRecord` list (§8) | Explicit `NoteDraft` entity, `checkInTimeZone`, `noteCreatedAt`, `noteUpdatedAt`, `schemaVersion` (§12) | Implemented full PRD §12 SwiftData schema. |

## 2. Functional Requirements Matrix (P0 / P1 / P2)

| ID | Feature | Priority / Version | Native iOS Implementation | Status |
| :--- | :--- | :--- | :--- | :--- |
| F01 | Today Overview (S01) | P0 / V1.0 | `TodayView.swift`, `TodayViewModel.swift` | Implemented |
| F02 | Daily Check-in & Confirmed Cancel | P0 / V1.0 | `CheckInCardView.swift`, `SwiftDataDailyRepository.swift` | Implemented |
| F03–04 | Note Create, Autosave (500ms/Flush), Draft, Edit, Delete (S03) | P0 / V1.0 | `NoteEditorView.swift`, `NoteEditorViewModel.swift`, `String+Grapheme.swift` | Implemented |
| F05 | Monthly Calendar & Daily Detail (S02, S04) | P0 / V1.0 | `CalendarTabView.swift`, `CalendarDayCell.swift`, `MonthYearPickerSheet.swift`, `DailyDetailView.swift` | Implemented |
| F10 | Settings: Theme, Language, Offline Privacy, Version (S06) | P0 / V1.0 | `SettingsView.swift`, `AppContainer.swift`, `LocalizationService.swift` | Implemented |
| F06 | Statistics, Rate & Streaks (S05) | P1 / V1.1 | Deferred (architecture ready via `dateKey` + `trackingStartDate`) | Out of V1.0 Scope |
| F07–08 | Local Check-in / Note Reminders | P1 / V1.1 | Deferred (`UserSettings` fields reserved) | Out of V1.0 Scope |
| F09 | Note Search & Date Filter (S07) | P1 / V1.1 | Deferred | Out of V1.0 Scope |
| F11 | iCloud Sync, Export, Face ID, Photos, Widgets | P2 / V2.0 | Deferred (`cloudKitDatabase: .none`) | Out of V1.0 Scope |

## 3. Business Rules Traceability (BR-01 – BR-10)

| Rule | Requirement Summary | Code Enforcement | Test Coverage |
| :--- | :--- | :--- | :--- |
| BR-01 | Max 1 record & 1 active check-in per `dateKey` | `@Attribute(.unique) dateKey`, idempotent `checkIn()` | `testAC02_AC03`, `dailyEngine.test.ts` |
| BR-02 | Check-in/cancel only for today; no past/future | `expectedTodayKey == actualTodayKey`, read-only S04 past/future | `testAC10`, `dailyEngine.test.ts` |
| BR-03 | Cancel then re-check-in records new timestamp | `cancelCheckIn()` nulls fields, next `checkIn()` sets new `now` | `testAC05_AC06`, `dailyEngine.test.ts` |
| BR-04 | `beforeTracking` vs `missed` vs `pendingToday` | `DateKeyService.resolveCheckInState` | `testAC20`, `dailyEngine.test.ts` |
| BR-05 | Device clock earlier than `trackingStartDate` locks check-in | `checkIn()` throws `.clockBeforeTrackingStart` | `testBR05`, `dailyEngine.test.ts` |
| BR-06 | 1 official note/day; today & past editable; future locked | `saveNote()` rejects future `dateKey` | `testAC13`, `testAC26`, `dailyEngine.test.ts` |
| BR-07 | Title ≤ 120, Content ≤ 10,000 Unicode graphemes; no silent truncate | `NoteValidator.validate()` (`String.count` / `Intl.Segmenter`) | `testAC24`, `dailyEngine.test.ts` |
| BR-08 | Trimmed non-empty body required; title-only -> `NoteDraft`; empty new -> no draft | `NoteValidator` + `NoteDraft` persistence | `testAC15_AC16`, `dailyEngine.test.ts` |
| BR-09 | Editor `dateKey` locked across midnight/TZ; block commit if future | `NoteEditorViewModel.dateKey` immutable + `saveNote()` guard | `testAC22`, `testAC26`, `dailyEngine.test.ts` |
| BR-10 | No empty `DailyRecord` auto-creation; `trackingStartDate` independent | `UserSettings.trackingStartDate` + `isEmptyRecord` cleanup | `testAC01`, `dailyEngine.test.ts` |

## 4. Acceptance Criteria Traceability (AC01 – AC27)

- **AC01–AC10 (Today & Check-in)**: Verified in `DailyBusinessRulesTests.swift`, `DailyUITests.swift`, and `src/core/dailyEngine.test.ts`.
- **AC11–AC18, AC24–AC26 (Notes & Drafts)**: Verified in `NoteValidationAndDraftTests.swift`, `DateKeyAndTimezoneTests.swift`, `DailyUITests.swift`, and `src/core/dailyEngine.test.ts`.
- **AC19–AC20 (Calendar & Daily Detail)**: Verified in `DateKeyAndTimezoneTests.swift`, `DailyUITests.swift`, `src/core/dailyEngine.test.ts`, and Playwright browser tests.
- **AC21 (Force-quit / Reboot persistence)**: Handled via `ModelContext.save()` explicit commits (no unsaved in-memory buffer) + `localStorage` persistence in simulator; physical iPhone reboot requires macOS/Xcode run.
- **AC22 (Timezone preservation)**: Verified in `DateKeyAndTimezoneTests.swift` and `src/core/dailyEngine.test.ts`.
- **AC23 (Theme & Language)**: Verified in `DailyBusinessRulesTests.swift`, `src/core/dailyEngine.test.ts`, and Playwright browser tests.
- **AC27 (Accessibility: VoiceOver, Dynamic Type, Dark Mode, small screens)**: Implemented via semantic SwiftUI `Font` scaling, `.accessibilityLabel`, non-color-only markers, 44×44pt minimum hitboxes, and verified at `390×844` in browser simulator; VoiceOver screen-reader verification requires physical iPhone / Xcode Accessibility Inspector.
