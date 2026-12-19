/**
 * Pure business-rule engine mirroring Daily/Core/ (DateKeyService, NoteValidator, SwiftDataDailyRepository)
 * for deterministic node:test verification and the interactive iPhone V1.0 simulator.
 */

export type AppTheme = 'system' | 'light' | 'dark';
export type AppLanguage = 'vi' | 'en';

export interface DailyRecordDTO {
  id: string;
  dateKey: string; // YYYY-MM-DD (Gregorian, locked at creation)
  isCheckedIn: boolean;
  checkInAt: string | null; // ISO UTC
  checkInTimeZone: string | null; // IANA tz
  noteTitle: string | null;
  noteContent: string | null;
  noteCreatedAt: string | null; // ISO UTC
  noteUpdatedAt: string | null; // ISO UTC
  createdAt: string; // ISO UTC
  updatedAt: string; // ISO UTC
}

export interface NoteDraftDTO {
  dateKey: string;
  title: string;
  content: string;
  updatedAt: string; // ISO UTC
}

/** On-device binary photo attachment mirroring SwiftData NotePhotoAttachment (@Attribute(.externalStorage)). */
export interface NotePhotoDTO {
  id: string;
  dateKey: string;
  imageDataUrl: string;
  thumbnailDataUrl: string;
  createdAt: string; // ISO UTC
  pixelWidth: number;
  pixelHeight: number;
  byteSize: number;
  sortOrder: number;
}

export type NotificationPermissionStatus = 'notDetermined' | 'authorized' | 'denied';
export type ReminderKind = 'checkIn' | 'note';
export type BiometricHardwareMode = 'faceID' | 'touchID' | 'unavailable';
export type BiometricScenePhase = 'active' | 'inactive' | 'background';

export interface BiometricLockState {
  isLocked: boolean;
  isPrivacyShieldVisible: boolean;
}

export interface UserSettingsDTO {
  trackingStartDate: string; // YYYY-MM-DD
  theme: AppTheme;
  language: AppLanguage;
  schemaVersion: number;
  // V1.1 Local Reminders (PRD §12.2 & §13.3)
  checkInReminderEnabled: boolean;
  checkInReminderHour: number;
  checkInReminderMinute: number;
  noteReminderEnabled: boolean;
  noteReminderHour: number;
  noteReminderMinute: number;
  notificationPermission: NotificationPermissionStatus;
  // LocalAuthentication Biometric Lock (Face ID / Touch ID + passcode fallback)
  biometricLockEnabled: boolean;
}

export interface DailyStoreState {
  records: Record<string, DailyRecordDTO>;
  drafts: Record<string, NoteDraftDTO>;
  photos?: Record<string, NotePhotoDTO[]>;
  settings: UserSettingsDTO;
}

export interface VirtualClock {
  nowMs: number;
  timeZone: string;
}

export type DayCheckInStatus =
  | 'checkedIn'
  | 'pendingToday'
  | 'missed'
  | 'beforeTracking'
  | 'future'
  | 'clockBeforeTrackingStart';

export type DailyErrorCode =
  | 'PERSISTENCE_FAILED'
  | 'DATE_CHANGED'
  | 'FUTURE_DATE_NOT_ALLOWED'
  | 'PAST_CHECKIN_NOT_ALLOWED'
  | 'CLOCK_BEFORE_TRACKING_START'
  | 'TITLE_EXCEEDS_LIMIT'
  | 'CONTENT_EXCEEDS_LIMIT'
  | 'INVALID_DATE_RANGE'
  | 'BIOMETRIC_UNAVAILABLE'
  | 'BIOMETRIC_AUTH_FAILED'
  | 'PHOTO_LIMIT_EXCEEDED'
  | 'PHOTO_PROCESSING_FAILED';

export class DailyDomainError extends Error {
  code: DailyErrorCode;
  meta?: Record<string, string | number>;

  constructor(code: DailyErrorCode, meta?: Record<string, string | number>) {
    super(code);
    this.code = code;
    this.meta = meta;
  }
}

export const NOTE_MAX_TITLE_GRAPHEMES = 120;
export const NOTE_MAX_CONTENT_GRAPHEMES = 10_000;
export const NOTE_MAX_PHOTOS_PER_DAY = 4;

/** Counts Unicode extended grapheme clusters (matching Swift String.count per BR-07). */
export function countGraphemes(input: string): number {
  if (!input) return 0;
  if (typeof Intl !== 'undefined' && 'Segmenter' in Intl) {
    const segmenter = new Intl.Segmenter('en', { granularity: 'grapheme' });
    let count = 0;
    for (const _ of segmenter.segment(input)) {
      count += 1;
    }
    return count;
  }
  return Array.from(input).length;
}

/** Formats YYYY-MM-DD Gregorian dateKey in the given IANA timezone without 86,400s division (DST-safe). */
export function getDateKey(nowMs: number, timeZone: string): string {
  const formatter = new Intl.DateTimeFormat('en-CA', {
    timeZone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  });
  const parts = formatter.formatToParts(new Date(nowMs));
  const y = parts.find((p) => p.type === 'year')?.value ?? '1970';
  const m = parts.find((p) => p.type === 'month')?.value ?? '01';
  const d = parts.find((p) => p.type === 'day')?.value ?? '01';
  return `${y}-${m}-${d}`;
}

export function parseDateKey(dateKey: string): { year: number; month: number; day: number } | null {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(dateKey);
  if (!match) return null;
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  return { year, month, day };
}

export function compareDateKeys(a: string, b: string): -1 | 0 | 1 {
  if (a < b) return -1;
  if (a > b) return 1;
  return 0;
}

export function isFutureDate(dateKey: string, todayKey: string): boolean {
  return compareDateKeys(dateKey, todayKey) === 1;
}

export function isPastDate(dateKey: string, todayKey: string): boolean {
  return compareDateKeys(dateKey, todayKey) === -1;
}

export function hasCommittedNote(record?: DailyRecordDTO | null): boolean {
  return Boolean(record?.noteContent && record.noteContent.trim().length > 0);
}

export function hasActiveDraft(draft?: NoteDraftDTO | null): boolean {
  return Boolean(draft && (draft.title.length > 0 || draft.content.length > 0));
}

/** Resolves semantic check-in state per BR-04, BR-05, AC20. */
export function resolveDayCheckInStatus(
  dateKey: string,
  record: DailyRecordDTO | undefined,
  todayKey: string,
  trackingStartDate: string
): DayCheckInStatus {
  if (record?.isCheckedIn && record.checkInAt) {
    return 'checkedIn';
  }
  if (isFutureDate(dateKey, todayKey)) {
    return 'future';
  }
  if (dateKey === todayKey) {
    if (compareDateKeys(todayKey, trackingStartDate) === -1) {
      return 'clockBeforeTrackingStart';
    }
    return 'pendingToday';
  }
  if (compareDateKeys(dateKey, trackingStartDate) === -1) {
    return 'beforeTracking';
  }
  return 'missed';
}

/** Monday-first monthly calendar grid matching PRD §4.2 & §6. */
export function buildMonthGrid(year: number, month: number): Array<string | null> {
  const firstDate = new Date(Date.UTC(year, month - 1, 1));
  const daysInMonth = new Date(Date.UTC(year, month, 0)).getUTCDate();
  // getUTCDay(): 0=Sun, 1=Mon, ..., 6=Sat -> Monday-first offset: Mon=0..Sun=6
  const leadingBlanks = (firstDate.getUTCDay() + 6) % 7;
  const cells: Array<string | null> = Array.from({ length: leadingBlanks }, () => null);
  const mm = String(month).padStart(2, '0');
  for (let d = 1; d <= daysInMonth; d += 1) {
    cells.push(`${year}-${mm}-${String(d).padStart(2, '0')}`);
  }
  const trailing = (7 - (cells.length % 7)) % 7;
  for (let i = 0; i < trailing; i += 1) {
    cells.push(null);
  }
  return cells;
}

/** PRD §6 month switch selection rule: preserve selected day if in target month, otherwise day 1. */
export function resolveSelectedDateAfterMonthSwitch(
  currentSelectedKey: string,
  targetYear: number,
  targetMonth: number
): string {
  const parsed = parseDateKey(currentSelectedKey);
  if (parsed && parsed.year === targetYear && parsed.month === targetMonth) {
    return currentSelectedKey;
  }
  return `${targetYear}-${String(targetMonth).padStart(2, '0')}-01`;
}

/** Formats check-in timestamp in its ORIGINAL checkInTimeZone (PRD §12.3, AC22). */
export function formatTimeInZone(isoUtc: string, timeZone: string | null, fallbackTz: string): string {
  const tz = timeZone || fallbackTz;
  try {
    return new Intl.DateTimeFormat('en-GB', {
      timeZone: tz,
      hour: '2-digit',
      minute: '2-digit',
      hour12: false,
    }).format(new Date(isoUtc));
  } catch {
    return new Intl.DateTimeFormat('en-GB', {
      timeZone: 'UTC',
      hour: '2-digit',
      minute: '2-digit',
      hour12: false,
    }).format(new Date(isoUtc));
  }
}

/** AC01 & BR-10: Initializes fresh store with trackingStartDate = today and zero empty DailyRecords. */
export function createFreshStore(clock: VirtualClock): DailyStoreState {
  const todayKey = getDateKey(clock.nowMs, clock.timeZone);
  return {
    records: {},
    drafts: {},
    photos: {},
    settings: {
      trackingStartDate: todayKey,
      theme: 'system',
      language: 'vi',
      schemaVersion: 2,
      checkInReminderEnabled: false,
      checkInReminderHour: 8,
      checkInReminderMinute: 0,
      noteReminderEnabled: false,
      noteReminderHour: 21,
      noteReminderMinute: 0,
      notificationPermission: 'notDetermined',
      biometricLockEnabled: false,
    },
  };
}

/** Non-destructive V1.0 -> V1.1 store hydration preserving all existing records & trackingStartDate. */
export function migrateStoreToV11(raw: Partial<DailyStoreState>, clock: VirtualClock): DailyStoreState {
  const fallback = createFreshStore(clock);
  if (!raw || !raw.settings) return fallback;
  return {
    records: raw.records ?? {},
    drafts: raw.drafts ?? {},
    photos: raw.photos ?? {},
    settings: {
      trackingStartDate: raw.settings.trackingStartDate ?? fallback.settings.trackingStartDate,
      theme: raw.settings.theme ?? 'system',
      language: raw.settings.language ?? 'vi',
      schemaVersion: 2,
      checkInReminderEnabled: raw.settings.checkInReminderEnabled ?? false,
      checkInReminderHour: raw.settings.checkInReminderHour ?? 8,
      checkInReminderMinute: raw.settings.checkInReminderMinute ?? 0,
      noteReminderEnabled: raw.settings.noteReminderEnabled ?? false,
      noteReminderHour: raw.settings.noteReminderHour ?? 21,
      noteReminderMinute: raw.settings.noteReminderMinute ?? 0,
      notificationPermission: raw.settings.notificationPermission ?? 'notDetermined',
      biometricLockEnabled: raw.settings.biometricLockEnabled ?? false,
    },
  };
}

function generateId(): string {
  if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') {
    return crypto.randomUUID();
  }
  return `rec_${Math.random().toString(36).slice(2, 10)}_${Date.now().toString(36)}`;
}

/** F02: Atomic, idempotent today-only check-in (BR-01, BR-02, BR-03, BR-05, AC02, AC03, AC09, AC10). */
export function performCheckIn(
  state: DailyStoreState,
  expectedTodayKey: string,
  clock: VirtualClock,
  options?: { simulateCommitFailure?: boolean }
): { nextState: DailyStoreState; record: DailyRecordDTO; alreadyCheckedIn: boolean } {
  const actualTodayKey = getDateKey(clock.nowMs, clock.timeZone);
  if (expectedTodayKey !== actualTodayKey) {
    throw new DailyDomainError('DATE_CHANGED', { expected: expectedTodayKey, current: actualTodayKey });
  }
  if (compareDateKeys(actualTodayKey, state.settings.trackingStartDate) === -1) {
    throw new DailyDomainError('CLOCK_BEFORE_TRACKING_START');
  }

  const existing = state.records[actualTodayKey];
  if (existing?.isCheckedIn) {
    // AC03: Idempotent duplicate guard — do not change checkInAt or emit error
    return { nextState: state, record: existing, alreadyCheckedIn: true };
  }

  if (options?.simulateCommitFailure) {
    throw new DailyDomainError('PERSISTENCE_FAILED');
  }

  const nowIso = new Date(clock.nowMs).toISOString();
  const updatedRecord: DailyRecordDTO = existing
    ? {
        ...existing,
        isCheckedIn: true,
        checkInAt: nowIso,
        checkInTimeZone: clock.timeZone,
        updatedAt: nowIso,
      }
    : {
        id: generateId(),
        dateKey: actualTodayKey,
        isCheckedIn: true,
        checkInAt: nowIso,
        checkInTimeZone: clock.timeZone,
        noteTitle: null,
        noteContent: null,
        noteCreatedAt: null,
        noteUpdatedAt: null,
        createdAt: nowIso,
        updatedAt: nowIso,
      };

  return {
    nextState: {
      ...state,
      records: {
        ...state.records,
        [actualTodayKey]: updatedRecord,
      },
    },
    record: updatedRecord,
    alreadyCheckedIn: false,
  };
}

/** F02: Cancels today's check-in while keeping notes & drafts untouched (BR-02, BR-03, BR-10, AC05). */
export function performCancelCheckIn(
  state: DailyStoreState,
  expectedTodayKey: string,
  clock: VirtualClock,
  options?: { simulateCommitFailure?: boolean }
): DailyStoreState {
  const actualTodayKey = getDateKey(clock.nowMs, clock.timeZone);
  if (expectedTodayKey !== actualTodayKey) {
    throw new DailyDomainError('DATE_CHANGED', { expected: expectedTodayKey, current: actualTodayKey });
  }
  const existing = state.records[actualTodayKey];
  if (!existing || !existing.isCheckedIn) {
    return state;
  }
  if (options?.simulateCommitFailure) {
    throw new DailyDomainError('PERSISTENCE_FAILED');
  }

  const nowIso = new Date(clock.nowMs).toISOString();
  const nextRecords = { ...state.records };
  if (hasCommittedNote(existing)) {
    nextRecords[actualTodayKey] = {
      ...existing,
      isCheckedIn: false,
      checkInAt: null,
      checkInTimeZone: null,
      updatedAt: nowIso,
    };
  } else {
    // BR-10: No empty DailyRecord left behind; trackingStartDate stays in settings
    delete nextRecords[actualTodayKey];
  }

  return {
    ...state,
    records: nextRecords,
  };
}

export type SaveNoteOutcome =
  | { kind: 'committed'; nextState: DailyStoreState; record: DailyRecordDTO }
  | { kind: 'savedDraft'; nextState: DailyStoreState; draft: NoteDraftDTO }
  | { kind: 'clearedEmptyNew'; nextState: DailyStoreState };

/** F03-04: Saves official note or incomplete draft honoring BR-06..BR-10, AC11..AC18, AC24..AC26. */
export function saveNoteSnapshot(
  state: DailyStoreState,
  dateKey: string,
  title: string | null,
  content: string,
  clock: VirtualClock,
  options?: { simulateCommitFailure?: boolean }
): SaveNoteOutcome {
  const safeTitle = title ?? '';
  const todayKey = getDateKey(clock.nowMs, clock.timeZone);
  if (isFutureDate(dateKey, todayKey)) {
    throw new DailyDomainError('FUTURE_DATE_NOT_ALLOWED');
  }

  const titleCount = countGraphemes(safeTitle);
  if (titleCount > NOTE_MAX_TITLE_GRAPHEMES) {
    throw new DailyDomainError('TITLE_EXCEEDS_LIMIT', { count: titleCount, max: NOTE_MAX_TITLE_GRAPHEMES });
  }

  const contentCount = countGraphemes(content);
  if (contentCount > NOTE_MAX_CONTENT_GRAPHEMES) {
    throw new DailyDomainError('CONTENT_EXCEEDS_LIMIT', { count: contentCount, max: NOTE_MAX_CONTENT_GRAPHEMES });
  }

  if (options?.simulateCommitFailure) {
    throw new DailyDomainError('PERSISTENCE_FAILED');
  }

  const existingRecord = state.records[dateKey];
  const hasOfficial = hasCommittedNote(existingRecord);
  const nowIso = new Date(clock.nowMs).toISOString();

  // BR-08: Content trimmed must be non-empty for official note
  if (content.trim().length === 0) {
    if (!hasOfficial && safeTitle.length === 0 && content.length === 0) {
      const nextDrafts = { ...state.drafts };
      delete nextDrafts[dateKey];
      return { kind: 'clearedEmptyNew', nextState: { ...state, drafts: nextDrafts } };
    }

    // AC15 & AC16: Keep previously committed note intact, store incomplete draft separately
    const draft: NoteDraftDTO = {
      dateKey,
      title: safeTitle,
      content,
      updatedAt: nowIso,
    };
    return {
      kind: 'savedDraft',
      nextState: {
        ...state,
        drafts: {
          ...state.drafts,
          [dateKey]: draft,
        },
      },
      draft,
    };
  }

  // Valid official note: upsert DailyRecord & remove NoteDraft atomically
  const normalizedTitle = safeTitle.trim().length === 0 ? null : safeTitle;
  const contentChanged =
    !existingRecord ||
    existingRecord.noteTitle !== normalizedTitle ||
    existingRecord.noteContent !== content;

  const updatedRecord: DailyRecordDTO = existingRecord
    ? {
        ...existingRecord,
        noteTitle: normalizedTitle,
        noteContent: content,
        noteCreatedAt: existingRecord.noteCreatedAt ?? nowIso,
        noteUpdatedAt: existingRecord.noteCreatedAt
          ? contentChanged
            ? nowIso
            : existingRecord.noteUpdatedAt
          : nowIso,
        updatedAt: nowIso,
      }
    : {
        id: generateId(),
        dateKey,
        isCheckedIn: false,
        checkInAt: null,
        checkInTimeZone: null,
        noteTitle: normalizedTitle,
        noteContent: content,
        noteCreatedAt: nowIso,
        noteUpdatedAt: nowIso,
        createdAt: nowIso,
        updatedAt: nowIso,
      };

  const nextDrafts = { ...state.drafts };
  delete nextDrafts[dateKey];

  return {
    kind: 'committed',
    nextState: {
      ...state,
      records: {
        ...state.records,
        [dateKey]: updatedRecord,
      },
      drafts: nextDrafts,
    },
    record: updatedRecord,
  };
}

/** F04 / AC17: Deletes official note, draft, and attached photos while preserving check-in data. */
export function deleteNoteAndDraft(
  state: DailyStoreState,
  dateKey: string,
  clock: VirtualClock,
  options?: { simulateCommitFailure?: boolean }
): DailyStoreState {
  if (options?.simulateCommitFailure) {
    throw new DailyDomainError('PERSISTENCE_FAILED');
  }

  const nextDrafts = { ...state.drafts };
  delete nextDrafts[dateKey];

  const nextPhotos = { ...(state.photos ?? {}) };
  delete nextPhotos[dateKey];

  const existing = state.records[dateKey];
  const nextRecords = { ...state.records };
  if (existing) {
    if (existing.isCheckedIn) {
      nextRecords[dateKey] = {
        ...existing,
        noteTitle: null,
        noteContent: null,
        noteCreatedAt: null,
        noteUpdatedAt: null,
        updatedAt: new Date(clock.nowMs).toISOString(),
      };
    } else {
      delete nextRecords[dateKey];
    }
  }

  return {
    ...state,
    records: nextRecords,
    drafts: nextDrafts,
    photos: nextPhotos,
  };
}

export function updateSettings(
  state: DailyStoreState,
  patch: Partial<
    Pick<
      UserSettingsDTO,
      | 'theme'
      | 'language'
      | 'checkInReminderEnabled'
      | 'checkInReminderHour'
      | 'checkInReminderMinute'
      | 'noteReminderEnabled'
      | 'noteReminderHour'
      | 'noteReminderMinute'
      | 'notificationPermission'
      | 'biometricLockEnabled'
    >
  >
): DailyStoreState {
  return {
    ...state,
    settings: {
      ...state.settings,
      ...patch,
    },
  };
}

// MARK: - V1.1 Calendar-Day Arithmetic (DST-Safe, Never Divides Milliseconds by 86,400)

export function addCalendarDays(dateKey: string, deltaDays: number): string {
  const parsed = parseDateKey(dateKey);
  if (!parsed) return dateKey;
  const d = new Date(Date.UTC(parsed.year, parsed.month - 1, parsed.day + deltaDays));
  const y = String(d.getUTCFullYear()).padStart(4, '0');
  const m = String(d.getUTCMonth() + 1).padStart(2, '0');
  const day = String(d.getUTCDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
}

export function diffCalendarDays(fromKey: string, toKey: string): number {
  const a = parseDateKey(fromKey);
  const b = parseDateKey(toKey);
  if (!a || !b) return 0;
  const utcA = Date.UTC(a.year, a.month - 1, a.day);
  const utcB = Date.UTC(b.year, b.month - 1, b.day);
  return Math.round((utcB - utcA) / 86_400_000);
}

export function daysInMonth(year: number, month: number): number {
  return new Date(Date.UTC(year, month, 0)).getUTCDate();
}

// MARK: - V1.1 S05 Statistics Engine (PRD §13.1)

export type StatsPeriod =
  | { kind: 'month'; year: number; month: number }
  | { kind: 'year'; year: number }
  | { kind: 'all' };

export interface StatisticsSnapshot {
  requiredDays: number;
  checkedInDays: number;
  missedDays: number;
  /** Percentage rounded to 1 decimal place (e.g., 100 or 85.7), or null when denominator is 0 ("—"). */
  ratePercent: number | null;
  /** Formatted string matching PRD §13.1 ("100%", "85.7%", or "—"). */
  rateDisplay: string;
  /** All-time current streak (independent of selected period filter per PRD §8 & §13.1). */
  currentStreak: number;
  /** All-time longest streak from trackingStartDate to todayKey (PRD §13.1). */
  longestStreak: number;
  /** Days with valid committed notes in selected period up to todayKey (includes pre-tracking notes, excludes drafts). */
  daysWithNotes: number;
}

export function computeStatistics(
  state: DailyStoreState,
  period: StatsPeriod,
  clock: VirtualClock
): StatisticsSnapshot {
  const todayKey = getDateKey(clock.nowMs, clock.timeZone);
  const startKey = state.settings.trackingStartDate;

  // 1. Resolve period bounds
  let periodStart: string | null = null;
  let periodEnd: string = todayKey;

  if (period.kind === 'month') {
    const mm = String(period.month).padStart(2, '0');
    const last = String(daysInMonth(period.year, period.month)).padStart(2, '0');
    periodStart = `${String(period.year).padStart(4, '0')}-${mm}-01`;
    periodEnd = `${String(period.year).padStart(4, '0')}-${mm}-${last}`;
  } else if (period.kind === 'year') {
    const yyyy = String(period.year).padStart(4, '0');
    periodStart = `${yyyy}-01-01`;
    periodEnd = `${yyyy}-12-31`;
  }

  // 2. Intersection of period and [trackingStartDate, todayKey]
  const effectiveStart = periodStart
    ? compareDateKeys(periodStart, startKey) > 0
      ? periodStart
      : startKey
    : startKey;
  const effectiveEnd = compareDateKeys(periodEnd, todayKey) < 0 ? periodEnd : todayKey;

  let requiredDays = 0;
  let checkedInDays = 0;
  let missedDays = 0;

  if (compareDateKeys(effectiveStart, effectiveEnd) <= 0) {
    requiredDays = diffCalendarDays(effectiveStart, effectiveEnd) + 1;

    const checkedKeysInRange = new Set<string>();
    for (const rec of Object.values(state.records)) {
      if (
        rec.isCheckedIn &&
        compareDateKeys(rec.dateKey, effectiveStart) >= 0 &&
        compareDateKeys(rec.dateKey, effectiveEnd) <= 0
      ) {
        checkedKeysInRange.add(rec.dateKey);
      }
    }
    checkedInDays = checkedKeysInRange.size;

    // Missed = ended required days (dateKey < todayKey) without check-in. Today unchecked is never missed.
    const yesterdayKey = addCalendarDays(todayKey, -1);
    const endedEnd = compareDateKeys(effectiveEnd, yesterdayKey) < 0 ? effectiveEnd : yesterdayKey;
    if (compareDateKeys(effectiveStart, endedEnd) <= 0) {
      const endedTotal = diffCalendarDays(effectiveStart, endedEnd) + 1;
      let checkedInEnded = 0;
      for (const k of checkedKeysInRange) {
        if (compareDateKeys(k, endedEnd) <= 0) {
          checkedInEnded += 1;
        }
      }
      missedDays = Math.max(0, endedTotal - checkedInEnded);
    }
  }

  let ratePercent: number | null = null;
  let rateDisplay = '—';
  if (requiredDays > 0) {
    ratePercent = Math.round((checkedInDays / requiredDays) * 1000) / 10;
    rateDisplay = Number.isInteger(ratePercent) ? `${ratePercent}%` : `${ratePercent.toFixed(1)}%`;
  }

  // 3. All-time Current Streak (PRD §13.1: independent of period filter)
  let currentStreak = 0;
  if (compareDateKeys(todayKey, startKey) >= 0) {
    let cursor = state.records[todayKey]?.isCheckedIn ? todayKey : addCalendarDays(todayKey, -1);
    while (
      compareDateKeys(cursor, startKey) >= 0 &&
      state.records[cursor]?.isCheckedIn === true
    ) {
      currentStreak += 1;
      cursor = addCalendarDays(cursor, -1);
    }
  }

  // 4. All-time Longest Streak from trackingStartDate to todayKey (PRD §13.1)
  let longestStreak = 0;
  if (compareDateKeys(todayKey, startKey) >= 0) {
    const validCheckedKeys = Object.values(state.records)
      .filter(
        (rec) =>
          rec.isCheckedIn &&
          compareDateKeys(rec.dateKey, startKey) >= 0 &&
          compareDateKeys(rec.dateKey, todayKey) <= 0
      )
      .map((rec) => rec.dateKey)
      .sort((a, b) => a.localeCompare(b));

    let run = 0;
    let prev: string | null = null;
    for (const key of validCheckedKeys) {
      if (prev && addCalendarDays(prev, 1) === key) {
        run += 1;
      } else {
        run = 1;
      }
      if (run > longestStreak) longestStreak = run;
      prev = key;
    }
  }

  // 5. Days with valid committed notes in selected period up to todayKey (includes pre-start notes, excludes drafts)
  const noteCapEnd = compareDateKeys(periodEnd, todayKey) < 0 ? periodEnd : todayKey;
  let daysWithNotes = 0;
  for (const rec of Object.values(state.records)) {
    if (!hasCommittedNote(rec)) continue;
    if (compareDateKeys(rec.dateKey, noteCapEnd) > 0) continue;
    if (periodStart && compareDateKeys(rec.dateKey, periodStart) < 0) continue;
    daysWithNotes += 1;
  }

  return {
    requiredDays,
    checkedInDays,
    missedDays,
    ratePercent,
    rateDisplay,
    currentStreak,
    longestStreak,
    daysWithNotes,
  };
}

// MARK: - V1.1 S07 Note Search & Date Filter Engine (PRD §13.2)

/** Normalizes query & note text: trim, lowercase, Vietnamese diacritic-insensitive including đ/Đ. */
export function normalizeSearchText(input: string): string {
  return input
    .trim()
    .toLowerCase()
    .replace(/đ/g, 'd')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '');
}

export interface NoteSearchFilter {
  query: string;
  fromDateKey?: string | null;
  toDateKey?: string | null;
}

/** Searches valid committed notes (never drafts or check-in-only days), sorted newest dateKey first. */
export function searchNotes(
  state: DailyStoreState,
  filter: NoteSearchFilter
): DailyRecordDTO[] {
  const from = filter.fromDateKey?.trim() || null;
  const to = filter.toDateKey?.trim() || null;

  if (from && to && compareDateKeys(from, to) > 0) {
    throw new DailyDomainError('INVALID_DATE_RANGE');
  }

  const normalizedQuery = normalizeSearchText(filter.query);

  return Object.values(state.records)
    .filter((rec) => {
      if (!hasCommittedNote(rec)) return false;
      if (from && compareDateKeys(rec.dateKey, from) < 0) return false;
      if (to && compareDateKeys(rec.dateKey, to) > 0) return false;
      if (normalizedQuery.length === 0) return true;

      const titleNorm = normalizeSearchText(rec.noteTitle ?? '');
      const contentNorm = normalizeSearchText(rec.noteContent ?? '');
      return titleNorm.includes(normalizedQuery) || contentNorm.includes(normalizedQuery);
    })
    .sort((a, b) => b.dateKey.localeCompare(a.dateKey));
}

// MARK: - V1.1 S06 Local One-Shot 14-Day Reminder Planner (PRD §13.3)

export interface ScheduledReminderDTO {
  id: string; // daily.reminder.<kind>.<dateKey>
  kind: ReminderKind;
  dateKey: string;
  hour: number;
  minute: number;
}

function getLocalHourMinute(nowMs: number, timeZone: string): { hour: number; minute: number } {
  const parts = new Intl.DateTimeFormat('en-GB', {
    timeZone,
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
  }).formatToParts(new Date(nowMs));
  const hour = Number(parts.find((p) => p.type === 'hour')?.value ?? '0') % 24;
  const minute = Number(parts.find((p) => p.type === 'minute')?.value ?? '0');
  return { hour, minute };
}

/**
 * Computes pending one-shot local notifications for up to 14 days per enabled reminder type (PRD §13.3).
 * Never schedules when permission != authorized, skips today if already completed or time has passed.
 */
export function computeScheduledReminders(
  state: DailyStoreState,
  clock: VirtualClock,
  horizonDays = 14
): ScheduledReminderDTO[] {
  if (state.settings.notificationPermission !== 'authorized') {
    return [];
  }

  const todayKey = getDateKey(clock.nowMs, clock.timeZone);
  const { hour: nowHour, minute: nowMinute } = getLocalHourMinute(clock.nowMs, clock.timeZone);
  const todayRecord = state.records[todayKey];
  const queue: ScheduledReminderDTO[] = [];

  const planForType = (
    kind: ReminderKind,
    enabled: boolean,
    hour: number,
    minute: number,
    completedToday: boolean
  ) => {
    if (!enabled) return;
    for (let offset = 0; offset < horizonDays; offset += 1) {
      const targetKey = addCalendarDays(todayKey, offset);
      if (offset === 0) {
        if (completedToday) continue;
        const reminderTotalMin = hour * 60 + minute;
        const nowTotalMin = nowHour * 60 + nowMinute;
        if (reminderTotalMin <= nowTotalMin) continue;
      }
      queue.push({
        id: `daily.reminder.${kind}.${targetKey}`,
        kind,
        dateKey: targetKey,
        hour,
        minute,
      });
    }
  };

  planForType(
    'checkIn',
    state.settings.checkInReminderEnabled,
    state.settings.checkInReminderHour,
    state.settings.checkInReminderMinute,
    Boolean(todayRecord?.isCheckedIn)
  );

  planForType(
    'note',
    state.settings.noteReminderEnabled,
    state.settings.noteReminderHour,
    state.settings.noteReminderMinute,
    hasCommittedNote(todayRecord)
  );

  return queue;
}

/** Optional QA helper seeding a realistic 7-day Vietnamese/English journal streak matching PRD §8 mockup. */
export function createPrdDemoStore(clock: VirtualClock): DailyStoreState {
  const todayKey = getDateKey(clock.nowMs, clock.timeZone);
  const startKey = addCalendarDays(todayKey, -6);
  const base = createFreshStore(clock);
  base.settings.trackingStartDate = startKey;

  const sampleNotes: Record<number, { title: string; content: string }> = {
    0: {
      title: 'Kế hoạch trong ngày',
      content: 'Học tiếng Đức\nHoàn thành công việc\nTập thể dục buổi chiều',
    },
    1: {
      title: 'Nhật ký học tập',
      content: 'Ôn tiếng Đức, Unit 9\nLuyện nghe 20 phút và ghi chú từ vựng mới.',
    },
    3: {
      title: 'Ghi chú đọc sách',
      content: 'Đọc xong chương 4 về thiết kế giao diện tối giản cho iOS.',
    },
    5: {
      title: 'Tổng kết tuần',
      content: 'Duy trì điểm danh đều đặn mỗi sáng lúc 08:15.',
    },
  };

  for (let offset = 0; offset < 7; offset += 1) {
    const key = addCalendarDays(todayKey, -offset);
    const ts = new Date(clock.nowMs - offset * 86_400_000).toISOString();
    const note = sampleNotes[offset];
    base.records[key] = {
      id: generateId(),
      dateKey: key,
      isCheckedIn: true,
      checkInAt: ts,
      checkInTimeZone: clock.timeZone,
      noteTitle: note ? note.title : null,
      noteContent: note ? note.content : null,
      noteCreatedAt: note ? ts : null,
      noteUpdatedAt: note ? ts : null,
      createdAt: ts,
      updatedAt: ts,
    };
  }

  return base;
}

// MARK: - Biometric Authentication Lifecycle (Mirrors BiometricAuthService.swift)

/** Fail-closed cold launch lock state: locked whenever protection is enabled. */
export function resolveInitialBiometricLockState(settings: UserSettingsDTO): BiometricLockState {
  return {
    isLocked: settings.biometricLockEnabled,
    isPrivacyShieldVisible: false,
  };
}

/** Handles multitasking privacy shield (.inactive) and background relock (.background). */
export function transitionBiometricLockOnScenePhase(
  current: BiometricLockState,
  phase: BiometricScenePhase,
  isProtectionEnabled: boolean,
  suppressInactiveShield = false
): BiometricLockState {
  if (!isProtectionEnabled) {
    return { isLocked: false, isPrivacyShieldVisible: false };
  }
  if (phase === 'background') {
    return { isLocked: true, isPrivacyShieldVisible: true };
  }
  if (phase === 'inactive') {
    if (suppressInactiveShield) return current;
    return { ...current, isPrivacyShieldVisible: true };
  }
  return { isLocked: current.isLocked, isPrivacyShieldVisible: false };
}

export type BiometricUnlockResult =
  | { ok: true; lockState: BiometricLockState }
  | { ok: false; lockState: BiometricLockState; errorCode: 'BIOMETRIC_UNAVAILABLE' | 'BIOMETRIC_AUTH_FAILED' };

/** Fail-closed unlock transition mirroring LAContext .deviceOwnerAuthentication evaluation. */
export function evaluateBiometricUnlock(
  hardware: BiometricHardwareMode,
  authVerified: boolean,
  passcodeFallbackUsed = false
): BiometricUnlockResult {
  if (hardware === 'unavailable' && !passcodeFallbackUsed) {
    return {
      ok: false,
      lockState: { isLocked: true, isPrivacyShieldVisible: false },
      errorCode: 'BIOMETRIC_UNAVAILABLE',
    };
  }
  if (!authVerified) {
    return {
      ok: false,
      lockState: { isLocked: true, isPrivacyShieldVisible: false },
      errorCode: 'BIOMETRIC_AUTH_FAILED',
    };
  }
  return {
    ok: true,
    lockState: { isLocked: false, isPrivacyShieldVisible: false },
  };
}

export type BiometricToggleResult =
  | { ok: true; nextState: DailyStoreState }
  | { ok: false; nextState: DailyStoreState; errorCode: 'BIOMETRIC_UNAVAILABLE' | 'BIOMETRIC_AUTH_FAILED' };

/** Requires live owner verification before enabling OR disabling biometric protection in Settings. */
export function evaluateBiometricToggle(
  state: DailyStoreState,
  nextEnabled: boolean,
  hardware: BiometricHardwareMode,
  authVerified: boolean
): BiometricToggleResult {
  if (state.settings.biometricLockEnabled === nextEnabled) {
    return { ok: true, nextState: state };
  }
  if (nextEnabled && hardware === 'unavailable') {
    return { ok: false, nextState: state, errorCode: 'BIOMETRIC_UNAVAILABLE' };
  }
  if (!authVerified) {
    return { ok: false, nextState: state, errorCode: 'BIOMETRIC_AUTH_FAILED' };
  }
  return {
    ok: true,
    nextState: updateSettings(state, { biometricLockEnabled: nextEnabled }),
  };
}

// MARK: - Home Screen Widget Snapshot & Midnight Rollover (Mirrors WidgetSnapshotStore.swift)

export interface WidgetDayDotDTO {
  dateKey: string;
  isCheckedIn: boolean;
  isToday: boolean;
}

export interface DailyWidgetSnapshotDTO {
  todayDateKey: string;
  isCheckedInToday: boolean;
  todayCheckInTimeText: string | null;
  currentStreak: number;
  longestStreak: number;
  recentSevenDays: WidgetDayDotDTO[];
  languageCode: AppLanguage;
}

/** Builds a privacy-safe Home Screen widget snapshot (excludes all note titles, bodies, and drafts). */
export function computeWidgetSnapshot(
  state: DailyStoreState,
  clock: VirtualClock
): DailyWidgetSnapshotDTO {
  const todayKey = getDateKey(clock.nowMs, clock.timeZone);
  const stats = computeStatistics(state, { kind: 'all' }, clock);
  const todayRec = state.records[todayKey];
  const isCheckedInToday = Boolean(todayRec?.isCheckedIn && todayRec.checkInAt);

  const todayCheckInTimeText =
    isCheckedInToday && todayRec?.checkInAt
      ? formatTimeInZone(todayRec.checkInAt, todayRec.checkInTimeZone, clock.timeZone)
      : null;

  const recentSevenDays: WidgetDayDotDTO[] = [];
  for (let offset = -6; offset <= 0; offset += 1) {
    const key = addCalendarDays(todayKey, offset);
    recentSevenDays.push({
      dateKey: key,
      isCheckedIn: Boolean(state.records[key]?.isCheckedIn),
      isToday: offset === 0,
    });
  }

  return {
    todayDateKey: todayKey,
    isCheckedInToday,
    todayCheckInTimeText,
    currentStreak: stats.currentStreak,
    longestStreak: stats.longestStreak,
    recentSevenDays,
    languageCode: state.settings.language,
  };
}

/** Projects a stored widget snapshot forward across midnight boundaries before the main app launches. */
export function resolveWidgetSnapshotForClock(
  snapshot: DailyWidgetSnapshotDTO,
  clock: VirtualClock
): DailyWidgetSnapshotDTO {
  const activeTodayKey = getDateKey(clock.nowMs, clock.timeZone);
  const dayGap = diffCalendarDays(snapshot.todayDateKey, activeTodayKey);
  if (dayGap <= 0) {
    return snapshot;
  }

  const projectedStreak = dayGap === 1 && snapshot.isCheckedInToday ? snapshot.currentStreak : 0;
  const checkedLookup = new Map(snapshot.recentSevenDays.map((d) => [d.dateKey, d.isCheckedIn]));

  const rolledDots: WidgetDayDotDTO[] = [];
  for (let offset = -6; offset <= 0; offset += 1) {
    const key = addCalendarDays(activeTodayKey, offset);
    rolledDots.push({
      dateKey: key,
      isCheckedIn: offset < 0 ? Boolean(checkedLookup.get(key)) : false,
      isToday: offset === 0,
    });
  }

  return {
    ...snapshot,
    todayDateKey: activeTodayKey,
    isCheckedInToday: false,
    todayCheckInTimeText: null,
    currentStreak: projectedStreak,
    recentSevenDays: rolledDots,
  };
}

// MARK: - Streak Milestone Detection (Mirrors StreakMilestoneService.swift)

export const STREAK_MILESTONES: readonly number[] = [3, 7, 14, 21, 30, 50, 100, 180, 365];

export interface StreakMilestoneEvent {
  milestone: number;
  previousStreak: number;
  nextStreak: number;
}

/** Returns true when a streak count matches a milestone (3, 7, 14, 21, 30, 50, 100, 180, 365, or every 100 after 100). */
export function isStreakMilestone(streak: number): boolean {
  if (streak < 3) return false;
  if (STREAK_MILESTONES.includes(streak)) return true;
  return streak > 100 && streak % 100 === 0;
}

/** Computes the next upcoming milestone strictly greater than the current streak. */
export function getNextStreakMilestone(streak: number): number {
  for (const m of STREAK_MILESTONES) {
    if (m > streak) return m;
  }
  return Math.floor(streak / 100 + 1) * 100;
}

/**
 * Emits a milestone event only when an active check-in strictly advances the streak onto a milestone day.
 * Suppresses celebrations on cancellations, passive loads, and idempotent duplicate taps.
 */
export function detectStreakMilestone(
  previousStreak: number,
  nextStreak: number,
  didJustCheckIn: boolean
): StreakMilestoneEvent | null {
  if (!didJustCheckIn) return null;
  if (nextStreak <= previousStreak) return null;
  if (!isStreakMilestone(nextStreak)) return null;
  return {
    milestone: nextStreak,
    previousStreak,
    nextStreak,
  };
}

// MARK: - Visual Calendar Streak Calculation & Segment Geometry (Mirrors CalendarStreakService.swift)

export interface CalendarDayStreakLayout {
  isCheckedIn: boolean;
  /** Seamlessly connects to the adjacent cell on the left within the same calendar week row & month. */
  connectLeft: boolean;
  /** Seamlessly connects to the adjacent cell on the right within the same calendar week row & month. */
  connectRight: boolean;
  /** Streak continues logically from yesterday, which sits on the previous row or previous month/year. */
  continuesFromPrevious: boolean;
  /** Streak continues logically into tomorrow, which sits on the next row or next month/year. */
  continuesToNext: boolean;
  /** Total consecutive days in the streak run containing this date (0 when not checked in). */
  streakLength: number;
}

export const EMPTY_DAY_STREAK_LAYOUT: CalendarDayStreakLayout = {
  isCheckedIn: false,
  connectLeft: false,
  connectRight: false,
  continuesFromPrevious: false,
  continuesToNext: false,
  streakLength: 0,
};

export interface CalendarStreakSummary {
  currentStreak: number;
  longestStreak: number;
  totalCheckedInDays: number;
  isCheckedInToday: boolean;
}

/**
 * Computes current streak, longest streak, and total checked-in days directly from persisted records.
 * Preserves an active streak ending yesterday while today is still ongoing (unchecked).
 */
export function computeCalendarStreakSummary(
  state: DailyStoreState,
  clock: VirtualClock
): CalendarStreakSummary {
  const todayKey = getDateKey(clock.nowMs, clock.timeZone);
  const checkedKeys = new Set<string>();

  for (const record of Object.values(state.records)) {
    if (record.isCheckedIn && compareDateKeys(record.dateKey, todayKey) !== 1) {
      checkedKeys.add(record.dateKey);
    }
  }

  const isCheckedInToday = checkedKeys.has(todayKey);

  // Current streak: start from today if checked in, else yesterday so ongoing today never resets the streak.
  let currentStreak = 0;
  let cursor = isCheckedInToday ? todayKey : addCalendarDays(todayKey, -1);
  while (checkedKeys.has(cursor)) {
    currentStreak += 1;
    cursor = addCalendarDays(cursor, -1);
  }

  // Longest streak across all persisted check-ins (spans weeks, months, and years)
  const sortedKeys = Array.from(checkedKeys).sort();
  let longestStreak = 0;
  let currentRun = 0;
  let previousKey: string | null = null;

  for (const key of sortedKeys) {
    if (previousKey && addCalendarDays(previousKey, 1) === key) {
      currentRun += 1;
    } else {
      currentRun = 1;
    }
    if (currentRun > longestStreak) {
      longestStreak = currentRun;
    }
    previousKey = key;
  }

  return {
    currentStreak,
    longestStreak,
    totalCheckedInDays: checkedKeys.size,
    isCheckedInToday,
  };
}

/**
 * Computes connected streak segment geometry for every visible day in a Monday-first month grid.
 * Reads across the entire persisted record set so streaks continue across week rows, months, and years.
 */
export function computeMonthStreakLayouts(
  gridKeys: Array<string | null>,
  state: DailyStoreState,
  clock: VirtualClock
): Record<string, CalendarDayStreakLayout> {
  const todayKey = getDateKey(clock.nowMs, clock.timeZone);
  const checkedKeys = new Set<string>();

  for (const record of Object.values(state.records)) {
    if (record.isCheckedIn && compareDateKeys(record.dateKey, todayKey) !== 1) {
      checkedKeys.add(record.dateKey);
    }
  }

  // Compute consecutive run length for every checked-in date
  const sortedKeys = Array.from(checkedKeys).sort();
  const streakLengths: Record<string, number> = {};
  let currentRun: string[] = [];

  for (const key of sortedKeys) {
    if (currentRun.length > 0 && addCalendarDays(currentRun[currentRun.length - 1], 1) === key) {
      currentRun.push(key);
    } else {
      for (const member of currentRun) {
        streakLengths[member] = currentRun.length;
      }
      currentRun = [key];
    }
  }
  for (const member of currentRun) {
    streakLengths[member] = currentRun.length;
  }

  const layouts: Record<string, CalendarDayStreakLayout> = {};

  for (let index = 0; index < gridKeys.length; index += 1) {
    const dateKey = gridKeys[index];
    if (!dateKey) continue;

    if (!checkedKeys.has(dateKey)) {
      layouts[dateKey] = EMPTY_DAY_STREAK_LAYOUT;
      continue;
    }

    const col = index % 7;
    const prevDayKey = addCalendarDays(dateKey, -1);
    const nextDayKey = addCalendarDays(dateKey, 1);

    const hasLogicalPrev = checkedKeys.has(prevDayKey);
    const hasLogicalNext = checkedKeys.has(nextDayKey);

    const leftNeighbor = col > 0 ? gridKeys[index - 1] : null;
    const rightNeighbor = col < 6 && index + 1 < gridKeys.length ? gridKeys[index + 1] : null;

    const connectLeft = hasLogicalPrev && leftNeighbor !== null && leftNeighbor === prevDayKey;
    const connectRight = hasLogicalNext && rightNeighbor !== null && rightNeighbor === nextDayKey;

    layouts[dateKey] = {
      isCheckedIn: true,
      connectLeft,
      connectRight,
      continuesFromPrevious: hasLogicalPrev && !connectLeft,
      continuesToNext: hasLogicalNext && !connectRight,
      streakLength: streakLengths[dateKey] ?? 1,
    };
  }

  return layouts;
}

// MARK: - On-Device Note Photo Attachments (Mirrors NotePhotoAttachment.swift & SwiftDataDailyRepository)

export interface PhotoPayloadInput {
  imageDataUrl: string;
  thumbnailDataUrl: string;
  pixelWidth: number;
  pixelHeight: number;
  byteSize: number;
}

/** Returns sorted photo attachments for a dateKey (never mutates state). */
export function getPhotosForDate(state: DailyStoreState, dateKey: string): NotePhotoDTO[] {
  const list = state.photos?.[dateKey];
  if (!list || list.length === 0) return [];
  return [...list].sort((a, b) => {
    if (a.sortOrder !== b.sortOrder) return a.sortOrder - b.sortOrder;
    return a.createdAt.localeCompare(b.createdAt);
  });
}

/**
 * Attaches a processed binary JPEG photo to a dateKey.
 * Enforces: blocks future dates, max 4 photos per day, atomic rollback on failure,
 * and keeps check-in state independent.
 */
export function addPhotoAttachment(
  state: DailyStoreState,
  dateKey: string,
  payload: PhotoPayloadInput,
  clock: VirtualClock,
  options?: { simulateCommitFailure?: boolean }
): { nextState: DailyStoreState; photo: NotePhotoDTO } {
  const todayKey = getDateKey(clock.nowMs, clock.timeZone);
  if (isFutureDate(dateKey, todayKey)) {
    throw new DailyDomainError('FUTURE_DATE_NOT_ALLOWED');
  }

  const existing = getPhotosForDate(state, dateKey);
  if (existing.length >= NOTE_MAX_PHOTOS_PER_DAY) {
    throw new DailyDomainError('PHOTO_LIMIT_EXCEEDED', { max: NOTE_MAX_PHOTOS_PER_DAY });
  }

  if (!payload.imageDataUrl || !payload.imageDataUrl.startsWith('data:image/')) {
    throw new DailyDomainError('PHOTO_PROCESSING_FAILED');
  }

  if (options?.simulateCommitFailure) {
    throw new DailyDomainError('PERSISTENCE_FAILED');
  }

  const nowIso = new Date(clock.nowMs).toISOString();
  const nextSortOrder =
    existing.length > 0 ? Math.max(...existing.map((p) => p.sortOrder)) + 1 : 0;

  const photo: NotePhotoDTO = {
    id: generateId(),
    dateKey,
    imageDataUrl: payload.imageDataUrl,
    thumbnailDataUrl: payload.thumbnailDataUrl || payload.imageDataUrl,
    createdAt: nowIso,
    pixelWidth: Math.max(1, Math.round(payload.pixelWidth)),
    pixelHeight: Math.max(1, Math.round(payload.pixelHeight)),
    byteSize: Math.max(1, Math.round(payload.byteSize)),
    sortOrder: nextSortOrder,
  };

  return {
    nextState: {
      ...state,
      photos: {
        ...(state.photos ?? {}),
        [dateKey]: [...existing, photo],
      },
    },
    photo,
  };
}

/** Removes a single photo attachment atomically, leaving check-in & note text untouched. */
export function removePhotoAttachment(
  state: DailyStoreState,
  dateKey: string,
  photoId: string,
  options?: { simulateCommitFailure?: boolean }
): DailyStoreState {
  if (options?.simulateCommitFailure) {
    throw new DailyDomainError('PERSISTENCE_FAILED');
  }

  const existing = getPhotosForDate(state, dateKey);
  const filtered = existing
    .filter((p) => p.id !== photoId)
    .map((p, idx) => ({ ...p, sortOrder: idx }));

  const nextPhotos = { ...(state.photos ?? {}) };
  if (filtered.length === 0) {
    delete nextPhotos[dateKey];
  } else {
    nextPhotos[dateKey] = filtered;
  }

  return {
    ...state,
    photos: nextPhotos,
  };
}
