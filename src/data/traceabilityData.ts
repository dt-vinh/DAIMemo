export interface FeatureRow {
  id: string;
  name: string;
  priority: 'P0 / V1.0' | 'P1 / V1.1' | 'P2 / V2.0';
  status: 'Implemented' | 'Deferred (Architecture Ready)';
  swiftFiles: string[];
}

export interface BusinessRuleRow {
  id: string;
  summary: string;
  enforcement: string;
  swiftFile: string;
}

export interface AcceptanceCriterionRow {
  id: string;
  feature: string;
  scenario: string;
  expected: string;
  swiftTest: string;
  nodeVerified: boolean;
}

export interface ConflictRow {
  topic: string;
  masterPrompt: string;
  prdSource: string;
  resolution: string;
}

export const FEATURES_MATRIX: FeatureRow[] = [
  {
    id: 'F01',
    name: 'Today Overview (S01)',
    priority: 'P0 / V1.0',
    status: 'Implemented',
    swiftFiles: ['Daily/Features/Today/TodayView.swift', 'Daily/Features/Today/TodayViewModel.swift'],
  },
  {
    id: 'F02',
    name: 'Daily Check-in & Confirmed Cancellation',
    priority: 'P0 / V1.0',
    status: 'Implemented',
    swiftFiles: [
      'Daily/Features/CheckIn/CheckInCardView.swift',
      'Daily/Core/Repositories/SwiftDataDailyRepository.swift',
    ],
  },
  {
    id: 'F03–04',
    name: 'Daily Note Create, Autosave (500ms/Flush), Drafts, Edit & Delete (S03)',
    priority: 'P0 / V1.0',
    status: 'Implemented',
    swiftFiles: [
      'Daily/Features/Notes/NoteEditorView.swift',
      'Daily/Features/Notes/NoteEditorViewModel.swift',
      'Daily/Core/Extensions/String+Grapheme.swift',
    ],
  },
  {
    id: 'F05',
    name: 'Monthly Calendar & Daily Detail (S02, S04)',
    priority: 'P0 / V1.0',
    status: 'Implemented',
    swiftFiles: [
      'Daily/Features/Calendar/CalendarTabView.swift',
      'Daily/Features/Calendar/CalendarDayCell.swift',
      'Daily/Features/DailyDetail/DailyDetailView.swift',
    ],
  },
  {
    id: 'F10',
    name: 'Settings: Appearance, Language, Local Privacy & Version (S06)',
    priority: 'P0 / V1.0',
    status: 'Implemented',
    swiftFiles: [
      'Daily/Features/Settings/SettingsView.swift',
      'Daily/Core/Services/LocalizationService.swift',
    ],
  },
  {
    id: 'F06',
    name: 'Statistics, Attendance Rate & All-Time Streaks (S05)',
    priority: 'P1 / V1.1',
    status: 'Implemented',
    swiftFiles: [
      'Daily/Core/Services/StatisticsService.swift',
      'Daily/Features/Statistics/StatisticsView.swift',
      'Daily/Features/Statistics/StatisticsViewModel.swift',
    ],
  },
  {
    id: 'F07–08',
    name: 'Local Check-in & Note Reminders (UserNotifications, 14-day Rolling)',
    priority: 'P1 / V1.1',
    status: 'Implemented',
    swiftFiles: [
      'Daily/Core/Services/ReminderSchedulerService.swift',
      'Daily/Features/Settings/SettingsView.swift',
      'Daily/Core/Models/UserSettings.swift',
    ],
  },
  {
    id: 'F09',
    name: 'Vietnamese Note Search & Inclusive Date Filter (S07)',
    priority: 'P1 / V1.1',
    status: 'Implemented',
    swiftFiles: [
      'Daily/Core/Services/NoteSearchService.swift',
      'Daily/Features/Search/NoteSearchView.swift',
      'Daily/Features/Search/NoteSearchViewModel.swift',
    ],
  },
  {
    id: 'F11',
    name: 'iCloud Sync, Export, Face ID, Photos & Widgets',
    priority: 'P2 / V2.0',
    status: 'Deferred (Architecture Ready)',
    swiftFiles: ['Daily/App/AppContainer.swift'],
  },
];

export const BUSINESS_RULES_MATRIX: BusinessRuleRow[] = [
  {
    id: 'BR-01',
    summary: 'At most 1 DailyRecord and 1 active check-in per Gregorian dateKey.',
    enforcement: '@Attribute(.unique) dateKey + idempotent checkIn() preserving original checkInAt.',
    swiftFile: 'Daily/Core/Repositories/SwiftDataDailyRepository.swift',
  },
  {
    id: 'BR-02',
    summary: 'Check-in and cancel only permitted on today; no retroactive or future check-in.',
    enforcement: 'expectedTodayKey == actualTodayKey guard + read-only S04 for past/future dates.',
    swiftFile: 'Daily/Core/Repositories/SwiftDataDailyRepository.swift',
  },
  {
    id: 'BR-03',
    summary: 'Cancel then re-check-in same day records new timestamp; no cancel log in MVP.',
    enforcement: 'cancelCheckIn() clears checkInAt/checkInTimeZone; next checkIn() writes fresh UTC now.',
    swiftFile: 'Daily/Core/Repositories/SwiftDataDailyRepository.swift',
  },
  {
    id: 'BR-04',
    summary: 'Before trackingStartDate = "Not tracked"; past unchecked = "Missed"; today = "Not checked in".',
    enforcement: 'DateKeyService.resolveCheckInState() exhaustive state classifier.',
    swiftFile: 'Daily/Core/Services/DateKeyService.swift',
  },
  {
    id: 'BR-05',
    summary: 'Device clock is time source; if today moves before trackingStartDate, lock check-in.',
    enforcement: 'checkIn() throws DailyError.clockBeforeTrackingStart and disables CTA.',
    swiftFile: 'Daily/Core/Services/DateKeyService.swift',
  },
  {
    id: 'BR-06',
    summary: 'One official note per day; editable for today & past dates; blocked for future dates.',
    enforcement: 'saveNote() rejects future dateKey with DailyError.futureDateNotAllowed.',
    swiftFile: 'Daily/Core/Repositories/SwiftDataDailyRepository.swift',
  },
  {
    id: 'BR-07',
    summary: 'Title ≤ 120 and Content ≤ 10,000 Unicode grapheme clusters; never silently truncate on paste.',
    enforcement: 'NoteValidator checks String.count (Swift extended grapheme clusters) and reports MSG-07.',
    swiftFile: 'Daily/Core/Extensions/String+Grapheme.swift',
  },
  {
    id: 'BR-08',
    summary: 'Trimmed body must be non-empty; title-only or emptied existing note saves NoteDraft; empty new saves nothing.',
    enforcement: 'Separate SwiftData NoteDraft model; official note remains untouched on invalid draft.',
    swiftFile: 'Daily/Core/Models/NoteDraft.swift',
  },
  {
    id: 'BR-09',
    summary: 'Editor dateKey stays locked across midnight/TZ change; block commit if dateKey becomes future.',
    enforcement: 'Immutable NoteEditorViewModel.dateKey + runtime future check on persist.',
    swiftFile: 'Daily/Features/Notes/NoteEditorViewModel.swift',
  },
  {
    id: 'BR-10',
    summary: 'Never auto-create empty DailyRecord; delete empty record cleanly while keeping trackingStartDate.',
    enforcement: 'trackingStartDate persisted in singleton UserSettings; isEmptyRecord cleanup on delete/cancel.',
    swiftFile: 'Daily/Core/Models/UserSettings.swift',
  },
];

export const ACCEPTANCE_CRITERIA_MATRIX: AcceptanceCriterionRow[] = [
  { id: 'AC01', feature: 'F01', scenario: 'Fresh install opened offline', expected: 'Today shows date, unchecked, no note, sets trackingStartDate, no login.', swiftTest: 'DailyBusinessRulesTests.swift', nodeVerified: true },
  { id: 'AC02', feature: 'F02', scenario: 'Tap Check In on Today', expected: 'Saves 1 record with dateKey & checkInAt; updates Today & Calendar.', swiftTest: 'DailyBusinessRulesTests.swift', nodeVerified: true },
  { id: 'AC03', feature: 'F02', scenario: 'Rapid double-tap Check In', expected: 'Single record; original checkInAt unchanged; no duplicate error.', swiftTest: 'DailyBusinessRulesTests.swift', nodeVerified: true },
  { id: 'AC04', feature: 'F02', scenario: 'Tap Cancel Check-in then Back', expected: 'Alert closes; check-in record unchanged.', swiftTest: 'DailyUITests.swift', nodeVerified: true },
  { id: 'AC05', feature: 'F02', scenario: 'Confirm Cancel when note exists', expected: 'isCheckedIn=false, checkInAt=null; note untouched; Calendar updated.', swiftTest: 'DailyBusinessRulesTests.swift', nodeVerified: true },
  { id: 'AC06', feature: 'F02', scenario: 'Cancel then Check In again same day', expected: 'Single record with updated timestamp; note preserved.', swiftTest: 'DailyBusinessRulesTests.swift', nodeVerified: true },
  { id: 'AC07', feature: 'F02', scenario: 'Select past or future day', expected: 'No check-in/cancel action available; data unchanged.', swiftTest: 'DateKeyAndTimezoneTests.swift', nodeVerified: true },
  { id: 'AC08', feature: 'F01–02', scenario: 'Keep app open or background past 00:00', expected: 'Today refreshes to new dateKey; prior day remains intact.', swiftTest: 'DateKeyAndTimezoneTests.swift', nodeVerified: true },
  { id: 'AC09', feature: 'F02', scenario: 'Mock commit failure on check-in/cancel', expected: 'No fake success; prior state preserved; Retry shown.', swiftTest: 'DailyBusinessRulesTests.swift', nodeVerified: true },
  { id: 'AC10', feature: 'F02', scenario: 'Stale screen date tapped after midnight', expected: 'Blocks write to old date; shows MSG-05 and refreshes Today.', swiftTest: 'DailyBusinessRulesTests.swift', nodeVerified: true },
  { id: 'AC11', feature: 'F03', scenario: 'Create valid note while unchecked', expected: 'Autosaves without altering check-in; note dot appears.', swiftTest: 'NoteValidationAndDraftTests.swift', nodeVerified: true },
  { id: 'AC12', feature: 'F03', scenario: 'Vietnamese diacritics, emoji & multiline note', expected: 'Exact text and line breaks preserved; noteCreatedAt/UpdatedAt set.', swiftTest: 'NoteValidationAndDraftTests.swift', nodeVerified: true },
  { id: 'AC13', feature: 'F03', scenario: 'Create note on past date (even before start)', expected: 'Saves under chosen dateKey; check-in & trackingStartDate untouched.', swiftTest: 'NoteValidationAndDraftTests.swift', nodeVerified: true },
  { id: 'AC14', feature: 'F03–04', scenario: 'Edit existing note and reopen', expected: 'Updated text; dateKey & noteCreatedAt unchanged; noteUpdatedAt updated.', swiftTest: 'NoteValidationAndDraftTests.swift', nodeVerified: true },
  { id: 'AC15', feature: 'F03', scenario: 'Title-only or whitespace-only body', expected: 'Saves NoteDraft; no official note and no Calendar note dot.', swiftTest: 'NoteValidationAndDraftTests.swift', nodeVerified: true },
  { id: 'AC16', feature: 'F04', scenario: 'Clear body of existing note then Done', expected: 'Committed note preserved; incomplete draft saved; never auto-deleted.', swiftTest: 'NoteValidationAndDraftTests.swift', nodeVerified: true },
  { id: 'AC17', feature: 'F04', scenario: 'Delete note on checked-in day (cancel & confirm)', expected: 'Cancel keeps note; confirm deletes note+draft while keeping check-in.', swiftTest: 'NoteValidationAndDraftTests.swift', nodeVerified: true },
  { id: 'AC18', feature: 'F03', scenario: 'Tap Done within 500ms of typing', expected: 'Flushes latest edit immediately before navigating back.', swiftTest: 'DailyUITests.swift', nodeVerified: true },
  { id: 'AC19', feature: 'F05', scenario: 'Switch Calendar months, view Detail, go back', expected: 'Accurate month/markers; selected day retained; no records created on read.', swiftTest: 'DailyUITests.swift', nodeVerified: true },
  { id: 'AC20', feature: 'F05', scenario: 'Select before-start, missed, and future dates', expected: 'Displays 3 distinct statuses; future note editing locked.', swiftTest: 'DateKeyAndTimezoneTests.swift', nodeVerified: true },
  { id: 'AC21', feature: 'NFR', scenario: 'Force-quit and reboot after Saved confirmation', expected: 'Committed records survive restart (SwiftData explicit save / localStorage).', swiftTest: 'Manual iOS Device Test', nodeVerified: false },
  { id: 'AC22', feature: 'BR-09', scenario: 'Change timezone after check-in/note', expected: 'Historical dateKey fixed; checkInAt rendered in original checkInTimeZone.', swiftTest: 'DateKeyAndTimezoneTests.swift', nodeVerified: true },
  { id: 'AC23', feature: 'F10', scenario: 'Switch theme & language then relaunch', expected: 'Preferences persist; UI localized; user note text & dateKey untouched.', swiftTest: 'DailyBusinessRulesTests.swift', nodeVerified: true },
  { id: 'AC24', feature: 'F03', scenario: 'Paste > 120 title or > 10,000 content graphemes', expected: 'Shows MSG-07 limit error; no silent truncation; keeps text editable.', swiftTest: 'NoteValidationAndDraftTests.swift', nodeVerified: true },
  { id: 'AC25', feature: 'F03', scenario: 'Mock note save error then retry', expected: 'Preserves editor text & committed note; retry succeeds cleanly.', swiftTest: 'DailyBusinessRulesTests.swift', nodeVerified: true },
  { id: 'AC26', feature: 'F03', scenario: 'Timezone shift makes locked editor dateKey future', expected: 'Blocks commit with error while preserving editor text.', swiftTest: 'DateKeyAndTimezoneTests.swift', nodeVerified: true },
  { id: 'AC27', feature: 'NFR', scenario: 'VoiceOver, Dynamic Type XXL, Dark Mode, small iPhone', expected: 'Accessible labels, >=44pt targets, non-color indicators, zero clipping.', swiftTest: 'Manual iOS Device / Simulator', nodeVerified: false },
];

export const RESOLVED_CONFLICTS: ConflictRow[] = [
  {
    topic: 'Primary Color Palette',
    masterPrompt: 'Proposed Blue #2563EB, Light #F5F5F7, Dark #121212.',
    prdSource: 'Emerald #167854, Light #F6F7F6, Text #202927, Note #A65B16, Destructive #A63636 (§4.1, Q06).',
    resolution: 'Followed PRD #167854 emerald palette as primary source of truth + #121212 dark canvas.',
  },
  {
    topic: 'Check-in Screen Flow',
    masterPrompt: 'Listed Screen 01 (Today) and Screen 02 (Check-in) separately.',
    prdSource: 'S01 embeds Check-in card directly for 1-tap check-in (§2.1, §5).',
    resolution: 'Modularized CheckInCardView in Features/CheckIn/ and embedded it on Today & Daily Detail.',
  },
  {
    topic: 'Local Reminders (UserNotifications)',
    masterPrompt: 'Mentioned UserNotifications in Tech Stack (§4).',
    prdSource: 'Explicitly P1 / V1.1 scope (§2.2 F07–08, §9, §17.3 Q05).',
    resolution: 'Kept V1.0 UI strictly P0 (3 tabs, no reminders toggle) and pre-allocated UserSettings reminder fields for V1.1.',
  },
  {
    topic: 'Note Drafts & Check-in Timezone',
    masterPrompt: 'Simplified DailyRecord model in §8.',
    prdSource: 'Requires NoteDraft entity, checkInTimeZone, noteCreatedAt/UpdatedAt, schemaVersion (§12).',
    resolution: 'Implemented the complete PRD §12 SwiftData schema.',
  },
];
