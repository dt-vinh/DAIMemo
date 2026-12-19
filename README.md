# Daily — Check-in & Notes (Native iOS V1.0)

**Daily** is an offline-first native iOS 17+ application built with **Swift, SwiftUI, Swift Observation, and SwiftData** following `PRD_Daily_Checkin_Notes_iOS_V1.0.pdf`.

> **Goal**: One tap to check in, one place to capture daily personal notes — completely offline on iPhone with zero accounts, zero telemetry, and strict separation between check-in and note lifecycles.

## V1.0 (MVP / P0) Features

- **S01 · Today (`TodayView`)**: Displays localized greeting, current weekday/date, one-tap Check-in / confirmed Cancel Check-in card, independent Today's Note preview (up to 3 lines) + incomplete draft indicator, and automatic refresh across midnight or timezone changes.
- **S02 · Monthly Calendar (`CalendarTabView`)**: Monday-first Vietnamese/English monthly grid, Previous/Next month navigation, Month/Year wheel picker, Today jump button, distinct non-color-only markers (emerald checkmark + amber note dot), and selected-date summary card.
- **S03 · Daily Note Editor (`NoteEditorView`)**: Locked business `dateKey`, optional 120-grapheme title, 10,000-grapheme multiline editor (no silent truncation), 500ms debounced autosave with immediate flush on Done/Back/background, incomplete draft persistence (`NoteDraft`), copy-content fallback on storage error, and confirmed deletion without altering check-in status.
- **S04 · Daily Detail (`DailyDetailView`)**: Full record inspection with strict action rules — Today allows check-in/cancel & note editing; Past dates (including before `trackingStartDate`) allow read-only check-in inspection & full note editing; Future dates display "Upcoming" / "Chưa đến ngày" and disable check-in and note editing.
- **S06 · Settings (`SettingsView`)**: System/Light/Dark appearance, runtime Vietnamese (default) / English language switch without modifying `dateKey` or note content, offline storage & privacy explanation, tracking start date, and version/build display.

## Architecture (MVVM + Repository + SwiftData)

```
Daily/
├── App/              # DailyApp, AppContainer (MSG-09 safe init), RootTabView, StoreErrorView
├── Core/
│   ├── Models/       # SwiftData @Model (DailyRecord, NoteDraft, UserSettings), DTOs, DailyError
│   ├── Services/     # ClockProviding, DateKeyService (DST-safe), LocalizationService
│   ├── Repositories/ # DailyRepositoryProtocol, SwiftDataDailyRepository (atomic upsert + rollback)
│   ├── Extensions/   # Unicode grapheme validator (BR-07/08), VI/EN & original-TZ date formatters
│   └── Utilities/    # DebounceTask (500ms), HapticFeedback
├── DesignSystem/     # DailyColors (PRD #167854 + #121212 dark), DailyTypography, Reusable Components
├── Features/         # Today, CheckIn, Notes, Calendar, DailyDetail, Settings
├── Resources/        # vi.lproj, en.lproj, L10n, Assets.xcassets, Info.plist
└── Tests/            # UnitTests (XCTest) & UITests (XCUITest)
```

## Out of Scope in V1.0 (Prepared for Future Versions)

- **V1.1 (P1)**: Statistics (`S05`), Note Search (`S07`), Local Reminders (`UserNotifications`) — schema fields in `UserSettings` are already reserved for non-destructive migration.
- **V2.0 (P2)**: iCloud sync, data export, Face ID lock, photo attachments, Home Screen widgets.

## Interactive Web Simulator & Project Explorer

This repository also includes a Vite + React workbench (`src/`) that runs an interactive simulator implementing the exact same PRD business engine (`src/core/dailyEngine.ts`, verified with `node:test`) alongside a full Xcode Swift source viewer and PRD traceability matrix.
