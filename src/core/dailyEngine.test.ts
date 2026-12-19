import test from 'node:test';
import assert from 'node:assert/strict';
import {
  buildMonthGrid,
  computeScheduledReminders,
  computeStatistics,
  computeWidgetSnapshot,
  countGraphemes,
  createFreshStore,
  createPrdDemoStore,
  DailyDomainError,
  deleteNoteAndDraft,
  evaluateBiometricToggle,
  evaluateBiometricUnlock,
  formatTimeInZone,
  getDateKey,
  hasActiveDraft,
  hasCommittedNote,
  migrateStoreToV11,
  normalizeSearchText,
  performCancelCheckIn,
  performCheckIn,
  resolveDayCheckInStatus,
  resolveInitialBiometricLockState,
  resolveSelectedDateAfterMonthSwitch,
  resolveWidgetSnapshotForClock,
  saveNoteSnapshot,
  searchNotes,
  transitionBiometricLockOnScenePhase,
  updateSettings,
  type VirtualClock,
} from './dailyEngine';

function makeClock(isoUtc: string, timeZone = 'Asia/Ho_Chi_Minh'): VirtualClock {
  return { nowMs: Date.parse(isoUtc), timeZone };
}

test('AC01 & BR-10: fresh launch initializes trackingStartDate without creating empty DailyRecord', () => {
  // 2026-12-19 08:15 ICT = 2026-12-19T01:15:00Z
  const clock = makeClock('2026-12-19T01:15:00Z', 'Asia/Ho_Chi_Minh');
  const store = createFreshStore(clock);

  assert.equal(store.settings.trackingStartDate, '2026-12-19');
  assert.equal(store.settings.language, 'vi');
  assert.equal(store.settings.theme, 'system');
  assert.equal(Object.keys(store.records).length, 0);
});

test('AC02 & AC03 & BR-01: check-in saves unique record and repeated check-in is idempotent', () => {
  const clock = makeClock('2026-12-19T01:15:00Z');
  const store = createFreshStore(clock);

  const first = performCheckIn(store, '2026-12-19', clock);
  assert.equal(first.alreadyCheckedIn, false);
  assert.equal(first.record.isCheckedIn, true);
  assert.equal(first.record.checkInTimeZone, 'Asia/Ho_Chi_Minh');
  assert.equal(Object.keys(first.nextState.records).length, 1);

  const laterClock = makeClock('2026-12-19T02:00:00Z');
  const second = performCheckIn(first.nextState, '2026-12-19', laterClock);
  assert.equal(second.alreadyCheckedIn, true);
  assert.equal(second.record.checkInAt, first.record.checkInAt);
  assert.equal(Object.keys(second.nextState.records).length, 1);
});

test('AC05 & AC06 & BR-03: cancel preserves note and re-check-in records new timestamp', () => {
  const clock1 = makeClock('2026-12-19T01:15:00Z');
  let state = createFreshStore(clock1);

  const first = performCheckIn(state, '2026-12-19', clock1);
  state = first.nextState;

  const savedNote = saveNoteSnapshot(state, '2026-12-19', 'Kế hoạch', 'Học tiếng Đức', clock1);
  assert.equal(savedNote.kind, 'committed');
  state = savedNote.nextState;

  state = performCancelCheckIn(state, '2026-12-19', clock1);
  assert.equal(state.records['2026-12-19'].isCheckedIn, false);
  assert.equal(state.records['2026-12-19'].checkInAt, null);
  assert.equal(state.records['2026-12-19'].noteContent, 'Học tiếng Đức');

  const clock2 = makeClock('2026-12-19T03:30:00Z');
  const reChecked = performCheckIn(state, '2026-12-19', clock2);
  assert.equal(reChecked.record.isCheckedIn, true);
  assert.notEqual(reChecked.record.checkInAt, first.record.checkInAt);
  assert.equal(reChecked.record.noteContent, 'Học tiếng Đức');
});

test('AC09 & AC25: simulated commit failure leaves prior committed state unchanged', () => {
  const clock = makeClock('2026-12-19T01:15:00Z');
  const state = createFreshStore(clock);

  assert.throws(
    () => performCheckIn(state, '2026-12-19', clock, { simulateCommitFailure: true }),
    (err: unknown) => err instanceof DailyDomainError && err.code === 'PERSISTENCE_FAILED'
  );
  assert.equal(state.records['2026-12-19'], undefined);

  const okNote = saveNoteSnapshot(state, '2026-12-19', 'Old', 'Committed body', clock);
  assert.equal(okNote.kind, 'committed');

  assert.throws(
    () =>
      saveNoteSnapshot(okNote.nextState, '2026-12-19', 'New', 'Edited body', clock, {
        simulateCommitFailure: true,
      }),
    (err: unknown) => err instanceof DailyDomainError && err.code === 'PERSISTENCE_FAILED'
  );
  assert.equal(okNote.nextState.records['2026-12-19'].noteContent, 'Committed body');
});

test('AC10 & BR-02: stale date check-in after midnight rejects with DATE_CHANGED', () => {
  const clock = makeClock('2026-12-19T01:15:00Z');
  const state = createFreshStore(clock);
  const nextDayClock = makeClock('2026-12-20T01:00:00Z');

  assert.throws(
    () => performCheckIn(state, '2026-12-19', nextDayClock),
    (err: unknown) => err instanceof DailyDomainError && err.code === 'DATE_CHANGED'
  );
  assert.equal(state.records['2026-12-19'], undefined);
});

test('BR-05: device clock rolled back before trackingStartDate locks check-in', () => {
  const clock = makeClock('2026-12-19T01:15:00Z');
  const state = createFreshStore(clock);
  const earlierClock = makeClock('2026-12-17T01:15:00Z');

  assert.equal(
    resolveDayCheckInStatus('2026-12-17', undefined, '2026-12-17', state.settings.trackingStartDate),
    'clockBeforeTrackingStart'
  );
  assert.throws(
    () => performCheckIn(state, '2026-12-17', earlierClock),
    (err: unknown) => err instanceof DailyDomainError && err.code === 'CLOCK_BEFORE_TRACKING_START'
  );
});

test('AC11, AC12, AC13, AC14: independent note with Vietnamese/emoji/newlines preserves noteCreatedAt and past dates work', () => {
  const clock1 = makeClock('2026-12-19T01:15:00Z');
  let state = createFreshStore(clock1);

  const created = saveNoteSnapshot(state, '2026-12-19', 'Nhật ký', 'Học tiếng Đức 🇩🇪\nDòng 2', clock1);
  assert.equal(created.kind, 'committed');
  state = created.nextState;
  assert.equal(created.record.isCheckedIn, false);
  const origCreatedAt = created.record.noteCreatedAt;

  const clock2 = makeClock('2026-12-19T02:00:00Z');
  const edited = saveNoteSnapshot(state, '2026-12-19', 'Nhật ký', 'Học tiếng Đức 🇩🇪\nĐã cập nhật', clock2);
  assert.equal(edited.kind, 'committed');
  assert.equal(edited.record.noteCreatedAt, origCreatedAt);
  assert.notEqual(edited.record.noteUpdatedAt, origCreatedAt);

  // AC13: Past date before trackingStartDate
  const pastNote = saveNoteSnapshot(edited.nextState, '2026-12-01', null, 'Ghi chú quá khứ', clock2);
  assert.equal(pastNote.kind, 'committed');
  assert.equal(pastNote.nextState.settings.trackingStartDate, '2026-12-19');
  assert.equal(pastNote.record.isCheckedIn, false);
});

test('AC15 & AC16 & BR-08: title-only saves NoteDraft; emptying existing note preserves committed note', () => {
  const clock = makeClock('2026-12-19T01:15:00Z');
  let state = createFreshStore(clock);

  // AC15
  const titleOnly = saveNoteSnapshot(state, '2026-12-18', 'Chỉ tiêu đề', '   \n ', clock);
  assert.equal(titleOnly.kind, 'savedDraft');
  assert.equal(hasCommittedNote(titleOnly.nextState.records['2026-12-18']), false);
  assert.equal(hasActiveDraft(titleOnly.nextState.drafts['2026-12-18']), true);

  // Empty new creates neither record nor draft
  const emptyNew = saveNoteSnapshot(titleOnly.nextState, '2026-12-17', '', '', clock);
  assert.equal(emptyNew.kind, 'clearedEmptyNew');
  assert.equal(emptyNew.nextState.records['2026-12-17'], undefined);
  assert.equal(emptyNew.nextState.drafts['2026-12-17'], undefined);

  // AC16
  const committed = saveNoteSnapshot(emptyNew.nextState, '2026-12-19', 'Title', 'Saved text', clock);
  assert.equal(committed.kind, 'committed');
  state = committed.nextState;

  const emptied = saveNoteSnapshot(state, '2026-12-19', 'Title', '', clock);
  assert.equal(emptied.kind, 'savedDraft');
  assert.equal(emptied.nextState.records['2026-12-19'].noteContent, 'Saved text');
  assert.equal(hasActiveDraft(emptied.nextState.drafts['2026-12-19']), true);
});

test('AC17: deleting note removes official note and draft while preserving check-in', () => {
  const clock = makeClock('2026-12-19T01:15:00Z');
  let state = createFreshStore(clock);
  const checked = performCheckIn(state, '2026-12-19', clock);
  state = checked.nextState;
  const saved = saveNoteSnapshot(state, '2026-12-19', 'T', 'Content', clock);
  assert.equal(saved.kind, 'committed');
  state = saved.nextState;

  const afterDel = deleteNoteAndDraft(state, '2026-12-19', clock);
  assert.equal(afterDel.records['2026-12-19'].isCheckedIn, true);
  assert.equal(afterDel.records['2026-12-19'].checkInAt, checked.record.checkInAt);
  assert.equal(afterDel.records['2026-12-19'].noteContent, null);
  assert.equal(afterDel.drafts['2026-12-19'], undefined);
});

test('AC20 & BR-04: classifies beforeTracking, missed, pendingToday, future correctly', () => {
  const today = '2026-12-19';
  const start = '2026-12-13';
  assert.equal(resolveDayCheckInStatus('2026-12-12', undefined, today, start), 'beforeTracking');
  assert.equal(resolveDayCheckInStatus('2026-12-15', undefined, today, start), 'missed');
  assert.equal(resolveDayCheckInStatus('2026-12-19', undefined, today, start), 'pendingToday');
  assert.equal(resolveDayCheckInStatus('2026-12-20', undefined, today, start), 'future');
});

test('AC22 & AC26 & BR-09: timezone shift preserves historical dateKey, original checkInTimeZone, and blocks future commit', () => {
  // 2026-12-19 08:15 in Ho Chi Minh (UTC+7)
  const vnClock = makeClock('2026-12-19T01:15:00Z', 'Asia/Ho_Chi_Minh');
  const state = createFreshStore(vnClock);
  const checked = performCheckIn(state, '2026-12-19', vnClock);

  // Switch to Los Angeles (UTC-8): same instant is 2026-12-18 17:15
  const laClock: VirtualClock = { nowMs: vnClock.nowMs, timeZone: 'America/Los_Angeles' };
  assert.equal(getDateKey(laClock.nowMs, laClock.timeZone), '2026-12-18');

  // Historical record remains on 2026-12-19 and displays 08:15 in original timezone
  const rec = checked.nextState.records['2026-12-19'];
  assert.equal(formatTimeInZone(rec.checkInAt!, rec.checkInTimeZone, laClock.timeZone), '08:15');

  // AC26: Editor locked on 2026-12-19 refuses commit because 2026-12-19 is now future in LA
  assert.throws(
    () => saveNoteSnapshot(checked.nextState, '2026-12-19', null, 'Blocked', laClock),
    (err: unknown) => err instanceof DailyDomainError && err.code === 'FUTURE_DATE_NOT_ALLOWED'
  );
});

test('AC23 & AC24 & BR-07: language/theme changes preserve user data; grapheme limits reject without silent truncation', () => {
  const clock = makeClock('2026-12-19T01:15:00Z');
  let state = createFreshStore(clock);
  const note = saveNoteSnapshot(state, '2026-12-19', 'Ghi chú', 'Nội dung tiếng Việt', clock);
  assert.equal(note.kind, 'committed');
  state = updateSettings(note.nextState, { theme: 'dark', language: 'en' });

  assert.equal(state.settings.theme, 'dark');
  assert.equal(state.settings.language, 'en');
  assert.equal(state.records['2026-12-19'].noteContent, 'Nội dung tiếng Việt');

  const overTitle = 'ế'.repeat(121);
  assert.equal(countGraphemes(overTitle), 121);
  assert.throws(
    () => saveNoteSnapshot(state, '2026-12-19', overTitle, 'OK', clock),
    (err: unknown) => err instanceof DailyDomainError && err.code === 'TITLE_EXCEEDS_LIMIT'
  );

  const emojiCluster = '👨‍👩‍👧‍👦';
  assert.equal(countGraphemes(emojiCluster), 1);
  const overContent = emojiCluster.repeat(10_001);
  assert.throws(
    () => saveNoteSnapshot(state, '2026-12-19', '', overContent, clock),
    (err: unknown) => err instanceof DailyDomainError && err.code === 'CONTENT_EXCEEDS_LIMIT'
  );
});

test('Calendar Monday-first grid and month-switch selection rule (PRD §6)', () => {
  // Dec 2026 starts on Tuesday -> 1 leading blank (Monday)
  const dec2026 = buildMonthGrid(2026, 12);
  assert.equal(dec2026[0], null);
  assert.equal(dec2026[1], '2026-12-01');
  assert.equal(dec2026.length % 7, 0);

  assert.equal(resolveSelectedDateAfterMonthSwitch('2026-12-19', 2026, 12), '2026-12-19');
  assert.equal(resolveSelectedDateAfterMonthSwitch('2026-12-19', 2026, 11), '2026-11-01');
});

test('V1.1 S05 Statistics (PRD §8 & §13.1): 7-day streak, 100% rate, missed excludes today, denominator 0 returns em-dash', () => {
  // 2026-12-19 08:15 ICT
  const clock = makeClock('2026-12-19T01:15:00Z', 'Asia/Ho_Chi_Minh');
  const demo = createPrdDemoStore(clock);

  const decStats = computeStatistics(demo, { kind: 'month', year: 2026, month: 12 }, clock);
  assert.equal(decStats.requiredDays, 7);
  assert.equal(decStats.checkedInDays, 7);
  assert.equal(decStats.missedDays, 0);
  assert.equal(decStats.rateDisplay, '100%');
  assert.equal(decStats.currentStreak, 7);
  assert.equal(decStats.longestStreak, 7);
  assert.equal(decStats.daysWithNotes, 4);

  // Cancel today -> today unchecked must NOT be counted as missed, current streak counts backward from yesterday (6)
  const afterCancelToday = performCancelCheckIn(demo, '2026-12-19', clock);
  const afterCancelStats = computeStatistics(
    afterCancelToday,
    { kind: 'month', year: 2026, month: 12 },
    clock
  );
  assert.equal(afterCancelStats.requiredDays, 7);
  assert.equal(afterCancelStats.checkedInDays, 6);
  assert.equal(afterCancelStats.missedDays, 0);
  assert.equal(afterCancelStats.rateDisplay, '85.7%');
  assert.equal(afterCancelStats.currentStreak, 6);
  assert.equal(afterCancelStats.longestStreak, 6);

  // Future month has denominator 0 -> rateDisplay "—", streaks still all-time (6)
  const futureStats = computeStatistics(
    afterCancelToday,
    { kind: 'month', year: 2027, month: 1 },
    clock
  );
  assert.equal(futureStats.requiredDays, 0);
  assert.equal(futureStats.rateDisplay, '—');
  assert.equal(futureStats.currentStreak, 6);
  assert.equal(futureStats.daysWithNotes, 0);

  // Pre-tracking note counts in daysWithNotes; incomplete NoteDraft does NOT count
  const withPreStartNote = saveNoteSnapshot(
    afterCancelToday,
    '2026-12-05',
    'Trước bắt đầu',
    'Ghi chú ngày 5',
    clock
  );
  assert.equal(withPreStartNote.kind, 'committed');
  const withDraft = saveNoteSnapshot(
    withPreStartNote.nextState,
    '2026-12-14',
    'Chỉ có tiêu đề',
    '   ',
    clock
  );
  assert.equal(withDraft.kind, 'savedDraft');
  const noteStats = computeStatistics(
    withDraft.nextState,
    { kind: 'month', year: 2026, month: 12 },
    clock
  );
  assert.equal(noteStats.daysWithNotes, 5);
});

test('V1.1 S07 Search (PRD §13.2): Vietnamese diacritics + đ/Đ folding, date filter, excludes drafts & check-in-only, rejects inverted range', () => {
  const clock = makeClock('2026-12-19T01:15:00Z', 'Asia/Ho_Chi_Minh');
  let state = createPrdDemoStore(clock);

  // Add a draft-only day to verify drafts never appear in search
  const draftRes = saveNoteSnapshot(state, '2026-12-15', 'Tiếng Đức draft', '  ', clock);
  assert.equal(draftRes.kind, 'savedDraft');
  state = draftRes.nextState;

  assert.equal(normalizeSearchText('  Học Tiếng ĐỨC  '), 'hoc tieng duc');

  // Case + diacritic + đ/Đ insensitive query
  const germanHits = searchNotes(state, { query: 'tieng duc' });
  assert.equal(germanHits.length, 2);
  assert.equal(germanHits[0].dateKey, '2026-12-19');
  assert.equal(germanHits[1].dateKey, '2026-12-18');

  // Search matching Đọc -> "doc"
  const readingHits = searchNotes(state, { query: 'DOC SACH' });
  assert.equal(readingHits.length, 1);
  assert.equal(readingHits[0].dateKey, '2026-12-16');

  // Empty query returns all 4 valid committed notes sorted newest first (excludes 3 check-in-only days and 1 draft)
  const allNotes = searchNotes(state, { query: '' });
  assert.equal(allNotes.length, 4);
  assert.deepEqual(
    allNotes.map((r) => r.dateKey),
    ['2026-12-19', '2026-12-18', '2026-12-16', '2026-12-14']
  );

  // Inclusive date range filter
  const ranged = searchNotes(state, {
    query: '',
    fromDateKey: '2026-12-16',
    toDateKey: '2026-12-18',
  });
  assert.deepEqual(
    ranged.map((r) => r.dateKey),
    ['2026-12-18', '2026-12-16']
  );

  // Inverted range throws INVALID_DATE_RANGE
  assert.throws(
    () => searchNotes(state, { query: '', fromDateKey: '2026-12-19', toDateKey: '2026-12-10' }),
    (err: unknown) => err instanceof DailyDomainError && err.code === 'INVALID_DATE_RANGE'
  );
});

test('V1.1 S06 Reminders (PRD §13.3): 14-day rolling one-shot schedule, permission gating, auto-cancel on completion', () => {
  // 2026-12-19 07:30 ICT (before 08:00 check-in reminder and before 21:00 note reminder)
  const morningClock = makeClock('2026-12-19T00:30:00Z', 'Asia/Ho_Chi_Minh');
  let state = createFreshStore(morningClock);

  // Enable reminders while permission is denied -> 0 scheduled
  state = updateSettings(state, {
    checkInReminderEnabled: true,
    noteReminderEnabled: true,
    notificationPermission: 'denied',
  });
  assert.equal(computeScheduledReminders(state, morningClock).length, 0);

  // Grant permission -> 14 check-in + 14 note = 28 requests, including today
  state = updateSettings(state, { notificationPermission: 'authorized' });
  const beforeComplete = computeScheduledReminders(state, morningClock);
  assert.equal(beforeComplete.length, 28);
  assert.equal(beforeComplete[0].id, 'daily.reminder.checkIn.2026-12-19');

  // Check in today -> today's check-in reminder is cancelled (13 check-in + 14 note = 27)
  const checked = performCheckIn(state, '2026-12-19', morningClock);
  const afterCheckIn = computeScheduledReminders(checked.nextState, morningClock);
  assert.equal(afterCheckIn.length, 27);
  assert.equal(
    afterCheckIn.some((r) => r.id === 'daily.reminder.checkIn.2026-12-19'),
    false
  );

  // Cancel check-in while still 07:30 (< 08:00) -> today's check-in reminder is restored (28)
  const afterCancel = performCancelCheckIn(checked.nextState, '2026-12-19', morningClock);
  assert.equal(computeScheduledReminders(afterCancel, morningClock).length, 28);

  // At 09:00 ICT (past 08:00, before 21:00) -> today's check-in skipped, today's note still scheduled (13 + 14 = 27)
  const lateMorningClock = makeClock('2026-12-19T02:00:00Z', 'Asia/Ho_Chi_Minh');
  assert.equal(computeScheduledReminders(afterCancel, lateMorningClock).length, 27);
});

test('V1.0 -> V1.1 non-destructive migration preserves records and sets reminder defaults', () => {
  const clock = makeClock('2026-12-19T01:15:00Z', 'Asia/Ho_Chi_Minh');
  const legacyV10 = {
    records: {
      '2026-12-19': {
        id: 'legacy-1',
        dateKey: '2026-12-19',
        isCheckedIn: true,
        checkInAt: '2026-12-19T01:15:00.000Z',
        checkInTimeZone: 'Asia/Ho_Chi_Minh',
        noteTitle: 'Old',
        noteContent: 'Preserved',
        noteCreatedAt: '2026-12-19T01:15:00.000Z',
        noteUpdatedAt: '2026-12-19T01:15:00.000Z',
        createdAt: '2026-12-19T01:15:00.000Z',
        updatedAt: '2026-12-19T01:15:00.000Z',
      },
    },
    drafts: {},
    settings: {
      trackingStartDate: '2026-12-10',
      theme: 'dark' as const,
      language: 'en' as const,
      schemaVersion: 1,
    },
  };
  const migrated = migrateStoreToV11(legacyV10 as unknown as Parameters<typeof migrateStoreToV11>[0], clock);
  assert.equal(migrated.settings.schemaVersion, 2);
  assert.equal(migrated.settings.trackingStartDate, '2026-12-10');
  assert.equal(migrated.settings.checkInReminderEnabled, false);
  assert.equal(migrated.settings.checkInReminderHour, 8);
  assert.equal(migrated.settings.noteReminderHour, 21);
  assert.equal(migrated.settings.biometricLockEnabled, false);
  assert.equal(migrated.records['2026-12-19'].noteContent, 'Preserved');
});

test('Biometric Lock lifecycle: fail-closed cold launch, inactive privacy shield, background relock, and authenticated settings toggle', () => {
  const clock = makeClock('2026-12-19T01:15:00Z', 'Asia/Ho_Chi_Minh');
  let state = createFreshStore(clock);

  // Disabled by default -> launches unlocked
  assert.equal(state.settings.biometricLockEnabled, false);
  assert.deepEqual(resolveInitialBiometricLockState(state.settings), {
    isLocked: false,
    isPrivacyShieldVisible: false,
  });

  // Hardware unavailable blocks enabling protection
  const unavailableToggle = evaluateBiometricToggle(state, true, 'unavailable', true);
  assert.equal(unavailableToggle.ok, false);
  if (!unavailableToggle.ok) {
    assert.equal(unavailableToggle.errorCode, 'BIOMETRIC_UNAVAILABLE');
  }
  assert.equal(unavailableToggle.nextState.settings.biometricLockEnabled, false);

  // Failed/cancelled Face ID prompt cannot enable protection
  const failedEnable = evaluateBiometricToggle(state, true, 'faceID', false);
  assert.equal(failedEnable.ok, false);
  assert.equal(failedEnable.nextState.settings.biometricLockEnabled, false);

  // Verified Face ID prompt enables protection
  const enabled = evaluateBiometricToggle(state, true, 'faceID', true);
  assert.equal(enabled.ok, true);
  state = enabled.nextState;
  assert.equal(state.settings.biometricLockEnabled, true);

  // Cold launch with protection enabled fails closed (locked before content renders)
  let lockState = resolveInitialBiometricLockState(state.settings);
  assert.equal(lockState.isLocked, true);

  // Failed unlock keeps app locked (fail-closed)
  const failedUnlock = evaluateBiometricUnlock('faceID', false);
  assert.equal(failedUnlock.ok, false);
  assert.equal(failedUnlock.lockState.isLocked, true);

  // Successful unlock opens app
  const unlocked = evaluateBiometricUnlock('faceID', true);
  assert.equal(unlocked.ok, true);
  lockState = unlocked.lockState;
  assert.equal(lockState.isLocked, false);

  // App switcher (.inactive) shows privacy shield without dropping unlock state unless suppressed
  const shielded = transitionBiometricLockOnScenePhase(lockState, 'inactive', true, false);
  assert.equal(shielded.isPrivacyShieldVisible, true);
  assert.equal(shielded.isLocked, false);

  // Suppressed .inactive (during active LocalAuthentication prompt) does not flicker privacy shield
  const suppressed = transitionBiometricLockOnScenePhase(lockState, 'inactive', true, true);
  assert.equal(suppressed.isPrivacyShieldVisible, false);

  // Returning to .background forces relock and privacy shield
  const backgrounded = transitionBiometricLockOnScenePhase(lockState, 'background', true);
  assert.equal(backgrounded.isLocked, true);
  assert.equal(backgrounded.isPrivacyShieldVisible, true);

  // Returning to .active clears transient shield while remaining locked until authenticated
  const foregrounded = transitionBiometricLockOnScenePhase(backgrounded, 'active', true);
  assert.equal(foregrounded.isLocked, true);
  assert.equal(foregrounded.isPrivacyShieldVisible, false);

  // Disabling protection in Settings ALSO requires verified authentication
  const failedDisable = evaluateBiometricToggle(state, false, 'faceID', false);
  assert.equal(failedDisable.ok, false);
  assert.equal(failedDisable.nextState.settings.biometricLockEnabled, true);

  const disabled = evaluateBiometricToggle(state, false, 'faceID', true);
  assert.equal(disabled.ok, true);
  assert.equal(disabled.nextState.settings.biometricLockEnabled, false);
});

test('DailyWidgets snapshot & midnight rollover: reflects live streak/status, omits notes, preserves streak on next day and resets after 2+ days', () => {
  const day1Clock = makeClock('2026-12-19T01:15:00Z', 'Asia/Ho_Chi_Minh');
  const demo = createPrdDemoStore(day1Clock);

  const snap = computeWidgetSnapshot(demo, day1Clock);
  assert.equal(snap.todayDateKey, '2026-12-19');
  assert.equal(snap.isCheckedInToday, true);
  assert.equal(snap.todayCheckInTimeText, '08:15');
  assert.equal(snap.currentStreak, 7);
  assert.equal(snap.longestStreak, 7);
  assert.equal(snap.recentSevenDays.length, 7);
  assert.equal(snap.recentSevenDays.every((d) => d.isCheckedIn), true);

  // Privacy: serialized widget payload must never leak private journal notes
  const serialized = JSON.stringify(snap);
  assert.equal(serialized.includes('Kế hoạch trong ngày'), false);
  assert.equal(serialized.includes('Học tiếng Đức'), false);

  // Midnight rollover (+1 day): today becomes pending, 7-day streak stays alive from yesterday
  const day2Clock = makeClock('2026-12-19T17:05:00Z', 'Asia/Ho_Chi_Minh'); // 2026-12-20 00:05 ICT
  const rolled1 = resolveWidgetSnapshotForClock(snap, day2Clock);
  assert.equal(rolled1.todayDateKey, '2026-12-20');
  assert.equal(rolled1.isCheckedInToday, false);
  assert.equal(rolled1.todayCheckInTimeText, null);
  assert.equal(rolled1.currentStreak, 7);
  assert.equal(rolled1.recentSevenDays[6].dateKey, '2026-12-20');
  assert.equal(rolled1.recentSevenDays[6].isCheckedIn, false);
  assert.equal(rolled1.recentSevenDays[5].isCheckedIn, true);

  // +2 days without checking in on Dec 20: streak resets to 0 while longestStreak remains 7
  const day3Clock = makeClock('2026-12-20T17:05:00Z', 'Asia/Ho_Chi_Minh'); // 2026-12-21 00:05 ICT
  const rolled2 = resolveWidgetSnapshotForClock(snap, day3Clock);
  assert.equal(rolled2.todayDateKey, '2026-12-21');
  assert.equal(rolled2.isCheckedInToday, false);
  assert.equal(rolled2.currentStreak, 0);
  assert.equal(rolled2.longestStreak, 7);

  // If yesterday was NOT checked in, next day resets streak to 0
  const afterCancel = performCancelCheckIn(demo, '2026-12-19', day1Clock);
  const pendingSnap = computeWidgetSnapshot(afterCancel, day1Clock);
  assert.equal(pendingSnap.isCheckedInToday, false);
  assert.equal(pendingSnap.currentStreak, 6);
  const rolledAfterMissed = resolveWidgetSnapshotForClock(pendingSnap, day2Clock);
  assert.equal(rolledAfterMissed.currentStreak, 0);
});



