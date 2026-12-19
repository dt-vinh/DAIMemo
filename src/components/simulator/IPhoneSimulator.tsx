import React, { useEffect, useMemo, useRef, useState } from 'react';
import {
  AlertTriangle,
  BarChart3,
  Calendar as CalendarIcon,
  Check,
  CheckCircle2,
  ChevronDown,
  ChevronLeft,
  ChevronRight,
  CircleDashed,
  Clock,
  Copy,
  FileEdit,
  MinusCircle,
  RotateCcw,
  Search,
  Settings as SettingsIcon,
  Trash2,
  X,
  XCircle,
} from 'lucide-react';
import {
  buildMonthGrid,
  computeScheduledReminders,
  countGraphemes,
  DailyDomainError,
  deleteNoteAndDraft,
  evaluateBiometricToggle,
  evaluateBiometricUnlock,
  formatTimeInZone,
  getDateKey,
  hasActiveDraft,
  hasCommittedNote,
  isFutureDate,
  NOTE_MAX_CONTENT_GRAPHEMES,
  NOTE_MAX_TITLE_GRAPHEMES,
  parseDateKey,
  performCancelCheckIn,
  performCheckIn,
  resolveDayCheckInStatus,
  resolveInitialBiometricLockState,
  resolveSelectedDateAfterMonthSwitch,
  saveNoteSnapshot,
  transitionBiometricLockOnScenePhase,
  updateSettings,
  type AppLanguage,
  type AppTheme,
  type BiometricHardwareMode,
  type BiometricLockState,
  type DailyStoreState,
  type ReminderKind,
  type VirtualClock,
} from '../../core/dailyEngine';
import {
  formatMonthYear,
  formatShortDate,
  formatWeekday,
  getGreeting,
  STRINGS,
  WEEKDAYS_MON_FIRST,
} from '../../core/i18n';
import { StatsTabView } from './StatsTabView';
import { NoteSearchView } from './NoteSearchView';
import { RemindersSettingsSection } from './RemindersSettingsSection';
import { BiometricAuthPromptModal, BiometricLockOverlay } from './BiometricLockOverlay';
import { SecuritySettingsSection } from './SecuritySettingsSection';

const APP_ICON_URL = '/src/assets/images/daily_ios_app_icon_1797667369947.jpg';

type TabId = 'today' | 'calendar' | 'stats' | 'settings';
type RouteState =
  | { screen: 'root' }
  | {
      screen: 'noteEditor';
      dateKey: string;
      originTab: TabId;
      returnToDetail?: boolean;
      returnToSearch?: boolean;
    }
  | { screen: 'dailyDetail'; dateKey: string; returnToSearch?: boolean }
  | { screen: 'noteSearch' };

interface ToastState {
  text: string;
  tone: 'success' | 'warning' | 'error';
  retry?: () => void;
}

interface IPhoneSimulatorProps {
  store: DailyStoreState;
  onStoreChange: (next: DailyStoreState) => void;
  clock: VirtualClock;
  simulateCommitFailure: boolean;
  simulateStoreInitFailure: boolean;
  onRetryStoreInit: () => void;
  hostPrefersDark: boolean;
  pendingReminderTap?: { id: number; kind: ReminderKind } | null;
  biometricHardware: BiometricHardwareMode;
  biometricOutcome: 'succeed' | 'fail';
  backgroundRelockSignal: number;
}

export function IPhoneSimulator({
  store,
  onStoreChange,
  clock,
  simulateCommitFailure,
  simulateStoreInitFailure,
  onRetryStoreInit,
  hostPrefersDark,
  pendingReminderTap,
  biometricHardware,
  biometricOutcome,
  backgroundRelockSignal,
}: IPhoneSimulatorProps) {
  const [activeTab, setActiveTab] = useState<TabId>('today');
  const [route, setRoute] = useState<RouteState>({ screen: 'root' });
  const [toast, setToast] = useState<ToastState | null>(null);
  const [showCancelCheckInModal, setShowCancelCheckInModal] = useState(false);

  // Biometric lock lifecycle state (fail-closed on cold launch when enabled)
  const [lockState, setLockState] = useState<BiometricLockState>(() =>
    resolveInitialBiometricLockState(store.settings)
  );
  const [lockError, setLockError] = useState<string | null>(null);
  const [settingsBioError, setSettingsBioError] = useState<string | null>(null);
  const [pendingToggleTarget, setPendingToggleTarget] = useState<boolean | null>(null);
  const prevRelockSignalRef = useRef(backgroundRelockSignal);

  // Displayed Today key tracked separately so stale-date AC10 can be demonstrated if desired
  const actualTodayKey = useMemo(() => getDateKey(clock.nowMs, clock.timeZone), [clock.nowMs, clock.timeZone]);
  const [displayedTodayKey, setDisplayedTodayKey] = useState<string>(actualTodayKey);

  // Sync displayed today automatically on clock changes (AC08) unless user specifically tests stale date
  useEffect(() => {
    setDisplayedTodayKey(actualTodayKey);
  }, [actualTodayKey]);

  // Calendar state
  const todayParts = parseDateKey(actualTodayKey) ?? { year: 2026, month: 12, day: 19 };
  const [calYear, setCalYear] = useState<number>(todayParts.year);
  const [calMonth, setCalMonth] = useState<number>(todayParts.month);
  const [selectedDateKey, setSelectedDateKey] = useState<string>(actualTodayKey);
  const [showMonthPicker, setShowMonthPicker] = useState(false);
  const [pickerYear, setPickerYear] = useState<number>(todayParts.year);
  const [pickerMonth, setPickerMonth] = useState<number>(todayParts.month);

  // Note Editor state
  const [editorTitle, setEditorTitle] = useState('');
  const [editorContent, setEditorContent] = useState('');
  const [editorStatus, setEditorStatus] = useState<
    | { kind: 'idle' }
    | { kind: 'saving' }
    | { kind: 'autosaved'; atIso: string }
    | { kind: 'draft' }
    | { kind: 'validationError'; message: string }
    | { kind: 'persistenceError'; message: string }
  >({ kind: 'idle' });
  const [editorDirty, setEditorDirty] = useState(false);
  const [showDeleteNoteModal, setShowDeleteNoteModal] = useState(false);
  const [showUnsavedExitModal, setShowUnsavedExitModal] = useState(false);
  const [copiedBanner, setCopiedBanner] = useState(false);

  const debounceRef = useRef<number | null>(null);
  const toastTimerRef = useRef<number | null>(null);

  const lang: AppLanguage = store.settings.language;
  const t = STRINGS[lang];
  const isPhoneDark =
    store.settings.theme === 'dark' || (store.settings.theme === 'system' && hostPrefersDark);

  const showToast = (next: ToastState) => {
    if (toastTimerRef.current) window.clearTimeout(toastTimerRef.current);
    setToast(next);
    if (!next.retry) {
      toastTimerRef.current = window.setTimeout(() => setToast(null), 2800);
    }
  };

  useEffect(() => {
    return () => {
      if (debounceRef.current) window.clearTimeout(debounceRef.current);
      if (toastTimerRef.current) window.clearTimeout(toastTimerRef.current);
    };
  }, []);

  const scheduledReminders = useMemo(
    () => computeScheduledReminders(store, clock),
    [store, clock]
  );

  // Open Note Editor (S03) with locked dateKey
  const openNoteEditor = (
    dateKey: string,
    originTab: TabId,
    returnToDetail = false,
    returnToSearch = false
  ) => {
    if (debounceRef.current) window.clearTimeout(debounceRef.current);
    const rec = store.records[dateKey];
    const draft = store.drafts[dateKey];
    if (hasActiveDraft(draft)) {
      setEditorTitle(draft!.title);
      setEditorContent(draft!.content);
      setEditorStatus({ kind: 'draft' });
    } else if (hasCommittedNote(rec)) {
      setEditorTitle(rec!.noteTitle ?? '');
      setEditorContent(rec!.noteContent ?? '');
      setEditorStatus(
        rec!.noteUpdatedAt ? { kind: 'autosaved', atIso: rec!.noteUpdatedAt } : { kind: 'idle' }
      );
    } else {
      setEditorTitle('');
      setEditorContent('');
      setEditorStatus({ kind: 'idle' });
    }
    setEditorDirty(false);
    setCopiedBanner(false);
    setRoute({ screen: 'noteEditor', dateKey, originTab, returnToDetail, returnToSearch });
  };

  // Unlock automatically if biometric protection is turned off (e.g. reset / preset load)
  useEffect(() => {
    if (!store.settings.biometricLockEnabled) {
      setLockState({ isLocked: false, isPrivacyShieldVisible: false });
      setLockError(null);
    }
  }, [store.settings.biometricLockEnabled]);

  // Simulate iOS .background -> .active relock lifecycle from QA Inspector
  useEffect(() => {
    if (backgroundRelockSignal === prevRelockSignalRef.current) return;
    prevRelockSignalRef.current = backgroundRelockSignal;
    if (!store.settings.biometricLockEnabled) return;
    setLockState((prev) => {
      const bg = transitionBiometricLockOnScenePhase(prev, 'background', true);
      return transitionBiometricLockOnScenePhase(bg, 'active', true);
    });
    setLockError(null);
    setPendingToggleTarget(null);
  }, [backgroundRelockSignal, store.settings.biometricLockEnabled]);

  const handleBiometricUnlock = () => {
    const result = evaluateBiometricUnlock(biometricHardware, biometricOutcome === 'succeed');
    setLockState(result.lockState);
    if (result.ok) {
      setLockError(null);
    } else if (result.errorCode === 'BIOMETRIC_UNAVAILABLE') {
      setLockError(t.securityErrorUnavailable);
    } else {
      setLockError(t.securityErrorFailed);
    }
  };

  const handleRequestBiometricToggle = (nextEnabled: boolean) => {
    setSettingsBioError(null);
    if (nextEnabled && biometricHardware === 'unavailable') {
      setSettingsBioError(t.securityErrorUnavailable);
      return;
    }
    setPendingToggleTarget(nextEnabled);
  };

  const handleConfirmBiometricPrompt = () => {
    if (pendingToggleTarget === null) return;
    const target = pendingToggleTarget;
    setPendingToggleTarget(null);
    const result = evaluateBiometricToggle(
      store,
      target,
      biometricHardware,
      biometricOutcome === 'succeed'
    );
    if (result.ok) {
      onStoreChange(result.nextState);
      setSettingsBioError(null);
    } else if (result.errorCode === 'BIOMETRIC_UNAVAILABLE') {
      setSettingsBioError(t.securityErrorUnavailable);
    } else {
      setSettingsBioError(t.securityErrorFailed);
    }
  };

  const handleCancelBiometricPrompt = () => {
    setPendingToggleTarget(null);
    setSettingsBioError(t.securityErrorCancelled);
  };

  // PRD §13.3: Tapping a local reminder notification (even an old one) always targets Today,
  // opening Today (check-in reminder) or Today's Note Editor (note reminder) without auto-committing.
  // Gated until biometric lock is cleared so deep links never reveal private notes while locked.
  const lastHandledReminderIdRef = useRef<number | null>(null);
  useEffect(() => {
    if (!pendingReminderTap || pendingReminderTap.id === lastHandledReminderIdRef.current) return;
    if (lockState.isLocked || lockState.isPrivacyShieldVisible) return;
    lastHandledReminderIdRef.current = pendingReminderTap.id;
    setActiveTab('today');
    setDisplayedTodayKey(actualTodayKey);
    if (pendingReminderTap.kind === 'note') {
      openNoteEditor(actualTodayKey, 'today', false, false);
    } else {
      setRoute({ screen: 'root' });
    }
  }, [pendingReminderTap, actualTodayKey, lockState.isLocked, lockState.isPrivacyShieldVisible]);

  const commitEditorSnapshot = (dateKey: string, titleVal: string, contentVal: string): boolean => {
    try {
      const outcome = saveNoteSnapshot(store, dateKey, titleVal, contentVal, clock, {
        simulateCommitFailure,
      });
      onStoreChange(outcome.nextState);
      setEditorDirty(false);
      if (outcome.kind === 'committed') {
        setEditorStatus({ kind: 'autosaved', atIso: outcome.record.noteUpdatedAt ?? new Date(clock.nowMs).toISOString() });
      } else if (outcome.kind === 'savedDraft') {
        setEditorStatus({ kind: 'draft' });
      } else {
        setEditorStatus({ kind: 'idle' });
      }
      return true;
    } catch (err) {
      if (err instanceof DailyDomainError) {
        if (err.code === 'TITLE_EXCEEDS_LIMIT') {
          setEditorStatus({ kind: 'validationError', message: t.msgTitleLimit });
        } else if (err.code === 'CONTENT_EXCEEDS_LIMIT') {
          setEditorStatus({ kind: 'validationError', message: t.msgContentLimit });
        } else if (err.code === 'FUTURE_DATE_NOT_ALLOWED') {
          setEditorStatus({ kind: 'validationError', message: t.msgFutureDate });
        } else {
          setEditorStatus({ kind: 'persistenceError', message: t.saveErrorRetry });
        }
      } else {
        setEditorStatus({ kind: 'persistenceError', message: t.saveErrorRetry });
      }
      return false;
    }
  };

  const handleEditorFieldChange = (dateKey: string, nextTitle: string, nextContent: string) => {
    setEditorTitle(nextTitle);
    setEditorContent(nextContent);
    setEditorDirty(true);

    if (debounceRef.current) window.clearTimeout(debounceRef.current);

    if (countGraphemes(nextTitle) > NOTE_MAX_TITLE_GRAPHEMES) {
      setEditorStatus({ kind: 'validationError', message: t.msgTitleLimit });
      return;
    }
    if (countGraphemes(nextContent) > NOTE_MAX_CONTENT_GRAPHEMES) {
      setEditorStatus({ kind: 'validationError', message: t.msgContentLimit });
      return;
    }

    setEditorStatus({ kind: 'saving' });
    debounceRef.current = window.setTimeout(() => {
      commitEditorSnapshot(dateKey, nextTitle, nextContent);
    }, 500);
  };

  const handleExitEditor = () => {
    if (route.screen !== 'noteEditor') return;
    if (debounceRef.current) window.clearTimeout(debounceRef.current);

    const blockingError =
      editorStatus.kind === 'validationError' || editorStatus.kind === 'persistenceError';

    if (editorDirty || blockingError) {
      const ok = commitEditorSnapshot(route.dateKey, editorTitle, editorContent);
      if (!ok) {
        setShowUnsavedExitModal(true);
        return;
      }
    }

    if (route.returnToDetail) {
      setRoute({
        screen: 'dailyDetail',
        dateKey: route.dateKey,
        returnToSearch: route.returnToSearch,
      });
    } else {
      setRoute({ screen: 'root' });
      setActiveTab(route.originTab);
    }
  };

  const handleConfirmDeleteNote = () => {
    if (route.screen !== 'noteEditor') return;
    if (debounceRef.current) window.clearTimeout(debounceRef.current);
    try {
      const next = deleteNoteAndDraft(store, route.dateKey, clock, { simulateCommitFailure });
      onStoreChange(next);
      setShowDeleteNoteModal(false);
      if (route.returnToDetail) {
        setRoute({
          screen: 'dailyDetail',
          dateKey: route.dateKey,
          returnToSearch: route.returnToSearch,
        });
      } else {
        setRoute({ screen: 'root' });
        setActiveTab(route.originTab);
      }
    } catch {
      setShowDeleteNoteModal(false);
      setEditorStatus({ kind: 'persistenceError', message: t.saveErrorRetry });
    }
  };

  const handleCheckIn = (targetDateKey: string) => {
    try {
      const result = performCheckIn(store, targetDateKey, clock, { simulateCommitFailure });
      onStoreChange(result.nextState);
      if (!result.alreadyCheckedIn) {
        showToast({ text: t.msgCheckInSuccess, tone: 'success' });
      }
    } catch (err) {
      if (err instanceof DailyDomainError && err.code === 'DATE_CHANGED') {
        setDisplayedTodayKey(actualTodayKey);
        showToast({ text: t.msgDateChanged, tone: 'warning' });
      } else if (err instanceof DailyDomainError && err.code === 'PERSISTENCE_FAILED') {
        showToast({
          text: t.saveErrorRetry,
          tone: 'error',
          retry: () => handleCheckIn(targetDateKey),
        });
      } else {
        showToast({ text: t.clockLockedTitle, tone: 'warning' });
      }
    }
  };

  const handleConfirmCancelCheckIn = (targetDateKey: string) => {
    try {
      const next = performCancelCheckIn(store, targetDateKey, clock, { simulateCommitFailure });
      onStoreChange(next);
      setShowCancelCheckInModal(false);
      showToast({ text: t.msgCancelSuccess, tone: 'success' });
    } catch (err) {
      setShowCancelCheckInModal(false);
      if (err instanceof DailyDomainError && err.code === 'DATE_CHANGED') {
        setDisplayedTodayKey(actualTodayKey);
        showToast({ text: t.msgDateChanged, tone: 'warning' });
      } else {
        showToast({
          text: t.saveErrorRetry,
          tone: 'error',
          retry: () => handleConfirmCancelCheckIn(targetDateKey),
        });
      }
    }
  };

  const navigateMonth = (delta: number) => {
    let m = calMonth + delta;
    let y = calYear;
    while (m > 12) {
      m -= 12;
      y += 1;
    }
    while (m < 1) {
      m += 12;
      y -= 1;
    }
    setCalYear(y);
    setCalMonth(m);
    setSelectedDateKey(resolveSelectedDateAfterMonthSwitch(selectedDateKey, y, m));
  };

  const jumpToToday = () => {
    const parts = parseDateKey(actualTodayKey);
    if (parts) {
      setCalYear(parts.year);
      setCalMonth(parts.month);
      setSelectedDateKey(actualTodayKey);
    }
  };

  // Status bar clock readout matching simulated clock
  const statusBarTime = formatTimeInZone(new Date(clock.nowMs).toISOString(), clock.timeZone, clock.timeZone);

  // Shared surface tokens inside iPhone frame matching PRD §4.1 (#167854, #F6F7F6, #121212)
  const phoneBg = isPhoneDark ? 'bg-[#121212] text-[#F2F5F4]' : 'bg-[#F6F7F6] text-[#202927]';
  const cardSurface = isPhoneDark
    ? 'bg-[#1C1E1D] border border-[#2E3331]'
    : 'bg-white border border-[#E3E7E5]';
  const mutedText = isPhoneDark ? 'text-[#9EABA7]' : 'text-[#5C6B67]';
  const primaryText = isPhoneDark ? 'text-[#22A06B]' : 'text-[#167854]';
  const primaryBg = isPhoneDark ? 'bg-[#22A06B] text-white' : 'bg-[#167854] text-white';
  const primarySoftBg = isPhoneDark
    ? 'bg-[#16382B] text-[#22A06B]'
    : 'bg-[#E7F3EE] text-[#167854]';
  const noteSoftBg = isPhoneDark ? 'bg-[#352516] text-[#E09243]' : 'bg-[#FDF3E7] text-[#A65B16]';
  const destructiveText = isPhoneDark ? 'text-[#E56B6B]' : 'text-[#A63636]';

  const todayRecord = store.records[displayedTodayKey];
  const todayDraft = store.drafts[displayedTodayKey];
  const todayStatus = resolveDayCheckInStatus(
    displayedTodayKey,
    todayRecord,
    actualTodayKey,
    store.settings.trackingStartDate
  );

  const monthCells = useMemo(() => buildMonthGrid(calYear, calMonth), [calYear, calMonth]);
  const selectedRecord = store.records[selectedDateKey];
  const selectedDraft = store.drafts[selectedDateKey];
  const selectedStatus = resolveDayCheckInStatus(
    selectedDateKey,
    selectedRecord,
    actualTodayKey,
    store.settings.trackingStartDate
  );

  const renderStatusText = (
    status: ReturnType<typeof resolveDayCheckInStatus>,
    record?: typeof todayRecord
  ) => {
    if (status === 'checkedIn' && record?.checkInAt) {
      const time = formatTimeInZone(record.checkInAt, record.checkInTimeZone, clock.timeZone);
      return `${t.checkedIn} · ${time}`;
    }
    if (status === 'pendingToday') return t.notCheckedIn;
    if (status === 'missed') return t.statusMissed;
    if (status === 'beforeTracking') return t.statusBeforeTracking;
    if (status === 'future') return t.statusFuture;
    return t.clockLockedTitle;
  };

  return (
    <div className="flex flex-col items-center">
      {/* iPhone 15 Pro Hardware Frame */}
      <div
        data-testid="iphone-simulator"
        className="relative isolate w-full max-w-[388px] rounded-[44px] bg-[#181B1A] p-[11px] shadow-2xl ring-1 ring-black/15"
      >
        <div
          className={`relative flex h-[690px] flex-col overflow-hidden rounded-[34px] transition-colors duration-200 ${phoneBg}`}
        >
          {/* iOS Status Bar */}
          <div className="flex h-11 shrink-0 items-center justify-between px-6 pt-1 text-xs font-semibold tabular-nums">
            <span>{statusBarTime}</span>
            <div className="h-[22px] w-[86px] rounded-full bg-black" aria-hidden="true" />
            <div className="flex items-center gap-1.5 text-[11px]">
              <span>Offline</span>
              <span>100%</span>
            </div>
          </div>

          {/* MSG-09 Store Initialization Failure Recovery */}
          {simulateStoreInitFailure ? (
            <div className="flex flex-1 flex-col items-center justify-center px-6 text-center">
              <AlertTriangle className={`mb-4 h-12 w-12 ${destructiveText}`} />
              <h2 className="text-xl font-semibold">{t.msgStoreInitError}</h2>
              <p className={`mt-2 text-sm leading-relaxed ${mutedText}`}>{t.msgStoreInitSubtitle}</p>
              <button
                type="button"
                onClick={onRetryStoreInit}
                className={`mt-6 flex min-h-[48px] w-full items-center justify-center gap-2 rounded-[14px] px-4 font-semibold transition-opacity hover:opacity-90 ${primaryBg}`}
              >
                <RotateCcw className="h-4 w-4" />
                <span>{t.retry}</span>
              </button>
            </div>
          ) : (
            <>
              {/* Active Screen Viewport */}
              <div className="relative flex-1 overflow-y-auto px-5 pb-6 pt-2">
                {/* Toast Feedback Banner */}
                {toast && (
                  <div
                    role="status"
                    className={`mb-3 flex items-center justify-between gap-2 rounded-[14px] border px-3.5 py-2.5 text-xs font-medium ${
                      toast.tone === 'success'
                        ? `${primarySoftBg} border-[#167854]/20`
                        : toast.tone === 'warning'
                          ? `${noteSoftBg} border-[#A65B16]/25`
                          : isPhoneDark
                            ? 'bg-[#3A1D1D] text-[#E56B6B] border-[#E56B6B]/25'
                            : 'bg-[#FDECEC] text-[#A63636] border-[#A63636]/25'
                    }`}
                  >
                    <span className="leading-snug">{toast.text}</span>
                    {toast.retry ? (
                      <button
                        type="button"
                        onClick={() => {
                          const fn = toast.retry;
                          setToast(null);
                          fn?.();
                        }}
                        className="shrink-0 font-semibold underline"
                      >
                        {t.retry}
                      </button>
                    ) : (
                      <button
                        type="button"
                        aria-label="Dismiss notification"
                        onClick={() => setToast(null)}
                        className="shrink-0 p-1 opacity-75 hover:opacity-100"
                      >
                        <X className="h-3.5 w-3.5" />
                      </button>
                    )}
                  </div>
                )}

                {/* S03 – NOTE EDITOR */}
                {route.screen === 'noteEditor' && (
                  <div className="daily-screen-enter flex flex-col gap-4">
                    <div className="flex items-center justify-between">
                      <button
                        type="button"
                        onClick={handleExitEditor}
                        className={`flex min-h-[44px] items-center gap-1 text-sm font-medium ${primaryText}`}
                      >
                        <ChevronLeft className="h-4 w-4" />
                        <span>{t.back}</span>
                      </button>
                      <button
                        type="button"
                        onClick={handleExitEditor}
                        className={`min-h-[44px] px-2 text-sm font-semibold ${primaryText}`}
                      >
                        {t.done}
                      </button>
                    </div>

                    <div>
                      <h2 className="text-[28px] font-bold tracking-tight leading-tight">{t.noteTitle}</h2>
                      <p className={`mt-0.5 text-xs tabular-nums ${mutedText}`}>
                        {formatShortDate(route.dateKey, lang)}
                      </p>
                    </div>

                    {/* Title input */}
                    <div className={`rounded-[16px] p-3.5 ${cardSurface}`}>
                      <div className="mb-1 flex items-center justify-between text-[11px]">
                        <label htmlFor="sim-note-title" className={mutedText}>
                          {t.titlePlaceholder}
                        </label>
                        <span
                          className={`tabular-nums ${
                            countGraphemes(editorTitle) > NOTE_MAX_TITLE_GRAPHEMES
                              ? destructiveText
                              : mutedText
                          }`}
                        >
                          {countGraphemes(editorTitle)} / 120
                        </span>
                      </div>
                      <input
                        id="sim-note-title"
                        type="text"
                        value={editorTitle}
                        onChange={(e) =>
                          handleEditorFieldChange(route.dateKey, e.target.value, editorContent)
                        }
                        placeholder={t.titlePlaceholder}
                        className="w-full bg-transparent text-[15px] font-semibold outline-none placeholder:opacity-45"
                      />
                    </div>

                    {/* Multiline Content Editor */}
                    <div className={`rounded-[16px] p-3.5 ${cardSurface}`}>
                      <label htmlFor="sim-note-content" className={`mb-1 block text-[11px] ${mutedText}`}>
                        {t.contentLabel}
                      </label>
                      <textarea
                        id="sim-note-content"
                        rows={8}
                        value={editorContent}
                        onChange={(e) =>
                          handleEditorFieldChange(route.dateKey, editorTitle, e.target.value)
                        }
                        placeholder={t.contentPlaceholder}
                        className="w-full resize-none bg-transparent text-[15px] leading-relaxed outline-none placeholder:opacity-45"
                      />
                      <div
                        className={`mt-2 text-[11px] tabular-nums ${
                          countGraphemes(editorContent) > NOTE_MAX_CONTENT_GRAPHEMES
                            ? destructiveText
                            : mutedText
                        }`}
                      >
                        {countGraphemes(editorContent).toLocaleString()} / 10,000 {t.charUnit}
                      </div>
                    </div>

                    {/* Save status row */}
                    <div className="text-xs">
                      {editorStatus.kind === 'saving' && (
                        <span className={mutedText}>{t.saving}</span>
                      )}
                      {editorStatus.kind === 'autosaved' && (
                        <span className={`inline-flex items-center gap-1.5 font-medium tabular-nums ${primaryText}`}>
                          <CheckCircle2 className="h-3.5 w-3.5" />
                          {t.autosaved} · {formatTimeInZone(editorStatus.atIso, clock.timeZone, clock.timeZone)}
                        </span>
                      )}
                      {editorStatus.kind === 'draft' && (
                        <span className="inline-flex items-center gap-1.5 font-medium text-[#A65B16] dark:text-[#E09243]">
                          <FileEdit className="h-3.5 w-3.5" />
                          {t.draftHint}
                        </span>
                      )}
                      {editorStatus.kind === 'validationError' && (
                        <span className={`inline-flex items-start gap-1.5 font-medium ${destructiveText}`}>
                          <AlertTriangle className="mt-0.5 h-3.5 w-3.5 shrink-0" />
                          {editorStatus.message}
                        </span>
                      )}
                      {editorStatus.kind === 'persistenceError' && (
                        <div
                          className={`rounded-[12px] p-3 ${
                            isPhoneDark ? 'bg-[#3A1D1D]' : 'bg-[#FDECEC]'
                          }`}
                        >
                          <p className={`font-medium ${destructiveText}`}>{editorStatus.message}</p>
                          <div className="mt-2 flex items-center gap-4">
                            <button
                              type="button"
                              onClick={() =>
                                commitEditorSnapshot(route.dateKey, editorTitle, editorContent)
                              }
                              className={`font-semibold ${primaryText}`}
                            >
                              {t.retry}
                            </button>
                            <button
                              type="button"
                              onClick={() => {
                                const text = [editorTitle, editorContent].filter(Boolean).join('\n\n');
                                navigator.clipboard?.writeText(text).catch(() => {});
                                setCopiedBanner(true);
                              }}
                              className={`inline-flex items-center gap-1 ${mutedText}`}
                            >
                              <Copy className="h-3.5 w-3.5" />
                              {t.copyContent}
                            </button>
                          </div>
                          {copiedBanner && (
                            <p className={`mt-1.5 text-[11px] ${primaryText}`}>{t.copiedContent}</p>
                          )}
                        </div>
                      )}
                    </div>

                    {/* Delete Note Action (only shown if note or draft exists per PRD §7) */}
                    {(hasCommittedNote(store.records[route.dateKey]) ||
                      hasActiveDraft(store.drafts[route.dateKey])) && (
                      <button
                        type="button"
                        onClick={() => setShowDeleteNoteModal(true)}
                        className={`inline-flex min-h-[44px] items-center gap-1.5 self-start text-sm font-semibold ${destructiveText}`}
                      >
                        <Trash2 className="h-4 w-4" />
                        <span>{t.deleteNote}</span>
                      </button>
                    )}
                  </div>
                )}

                {/* S07 – NOTE SEARCH (V1.1) */}
                {route.screen === 'noteSearch' && (
                  <NoteSearchView
                    store={store}
                    lang={lang}
                    isPhoneDark={isPhoneDark}
                    onBack={() => setRoute({ screen: 'root' })}
                    onOpenDetail={(dateKey) =>
                      setRoute({ screen: 'dailyDetail', dateKey, returnToSearch: true })
                    }
                  />
                )}

                {/* S04 – DAILY DETAIL */}
                {route.screen === 'dailyDetail' && (() => {
                  const dKey = route.dateKey;
                  const rec = store.records[dKey];
                  const draft = store.drafts[dKey];
                  const dStatus = resolveDayCheckInStatus(
                    dKey,
                    rec,
                    actualTodayKey,
                    store.settings.trackingStartDate
                  );
                  const isTodayDetail = dKey === actualTodayKey;
                  const isFutureDetail = isFutureDate(dKey, actualTodayKey);

                  return (
                    <div className="daily-screen-enter flex flex-col gap-5">
                      <button
                        type="button"
                        onClick={() =>
                          setRoute(route.returnToSearch ? { screen: 'noteSearch' } : { screen: 'root' })
                        }
                        className={`flex min-h-[44px] items-center gap-1 self-start text-sm font-medium ${primaryText}`}
                      >
                        <ChevronLeft className="h-4 w-4" />
                        <span>{route.returnToSearch ? t.searchTitle : t.calendarTitle}</span>
                      </button>

                      <div>
                        <h2 className="text-[28px] font-bold tracking-tight tabular-nums leading-tight">
                          {formatShortDate(dKey, lang)}
                        </h2>
                        <p className={`mt-0.5 text-sm ${mutedText}`}>{formatWeekday(dKey, lang)}</p>
                      </div>

                      {/* Check-in block */}
                      {isTodayDetail ? (
                        <div className={`rounded-[16px] p-5 text-center ${cardSurface}`}>
                          {dStatus === 'checkedIn' && rec?.checkInAt ? (
                            <>
                              <CheckCircle2 className={`mx-auto h-10 w-10 ${primaryText}`} />
                              <p className={`mt-2 text-lg font-semibold ${primaryText}`}>{t.checkedIn}</p>
                              <p className={`mt-0.5 text-xs tabular-nums ${mutedText}`}>
                                {t.checkedInAt} {formatTimeInZone(rec.checkInAt, rec.checkInTimeZone, clock.timeZone)}
                              </p>
                              <button
                                type="button"
                                onClick={() => setShowCancelCheckInModal(true)}
                                className={`mt-4 min-h-[48px] w-full rounded-[14px] text-sm font-semibold ${primarySoftBg}`}
                              >
                                {t.cancelCheckIn}
                              </button>
                            </>
                          ) : (
                            <>
                              <MinusCircle className={`mx-auto h-10 w-10 ${primaryText}`} />
                              <p className="mt-2 text-lg font-semibold">{t.notCheckedIn}</p>
                              <button
                                type="button"
                                disabled={dStatus === 'clockBeforeTrackingStart'}
                                onClick={() => handleCheckIn(dKey)}
                                className={`mt-4 min-h-[48px] w-full rounded-[14px] text-sm font-semibold disabled:opacity-45 ${primaryBg}`}
                              >
                                {t.checkInCta}
                              </button>
                            </>
                          )}
                        </div>
                      ) : (
                        <div className={`rounded-[16px] p-4 ${cardSurface}`}>
                          <p className="text-sm font-semibold">{t.detailCheckIn}</p>
                          <div className="mt-2 flex items-center gap-2 text-sm font-medium tabular-nums">
                            {dStatus === 'checkedIn' && <CheckCircle2 className={`h-4 w-4 ${primaryText}`} />}
                            {dStatus === 'missed' && <XCircle className="h-4 w-4 text-[#A65B16]" />}
                            {dStatus === 'beforeTracking' && <CircleDashed className={`h-4 w-4 ${mutedText}`} />}
                            {dStatus === 'future' && <Clock className={`h-4 w-4 ${mutedText}`} />}
                            <span className={dStatus === 'checkedIn' ? primaryText : ''}>
                              {renderStatusText(dStatus, rec)}
                            </span>
                          </div>
                          <p className={`mt-1.5 text-xs ${mutedText}`}>
                            {isFutureDetail ? t.futureNoteLocked : t.pastReadonly}
                          </p>
                        </div>
                      )}

                      {/* Note block */}
                      <div className="flex flex-col gap-2.5">
                        <div className="flex items-center justify-between">
                          <h3 className="text-[15px] font-semibold">{t.detailNote}</h3>
                          {!isFutureDetail && (
                            <button
                              type="button"
                              onClick={() =>
                                openNoteEditor(dKey, 'calendar', true, Boolean(route.returnToSearch))
                              }
                              className={`min-h-[44px] px-1 text-sm font-semibold ${primaryText}`}
                            >
                              {hasCommittedNote(rec) || hasActiveDraft(draft) ? t.edit : t.createShort}
                            </button>
                          )}
                        </div>

                        {isFutureDetail ? (
                          <div className={`rounded-[16px] p-4 text-xs ${cardSurface} ${mutedText}`}>
                            {t.futureNoteLocked}
                          </div>
                        ) : hasCommittedNote(rec) ? (
                          <div className={`rounded-[16px] p-4 ${cardSurface}`}>
                            {hasActiveDraft(draft) && (
                              <p className="mb-2 text-xs font-medium text-[#A65B16] dark:text-[#E09243]">
                                {t.draftBanner}
                              </p>
                            )}
                            {rec?.noteTitle && (
                              <p className="mb-1.5 text-[15px] font-semibold">{rec.noteTitle}</p>
                            )}
                            <p className="whitespace-pre-wrap text-sm leading-relaxed">
                              {rec?.noteContent}
                            </p>
                            {rec?.noteUpdatedAt && (
                              <p className={`mt-3 text-[11px] tabular-nums ${mutedText}`}>
                                {t.savedAt} ·{' '}
                                {formatTimeInZone(rec.noteUpdatedAt, clock.timeZone, clock.timeZone)}
                              </p>
                            )}
                          </div>
                        ) : (
                          <div className={`rounded-[16px] p-4 ${cardSurface}`}>
                            <p className={`text-xs ${hasActiveDraft(draft) ? 'text-[#A65B16]' : mutedText}`}>
                              {hasActiveDraft(draft) ? t.draftBanner : t.emptyDayNote}
                            </p>
                            <button
                              type="button"
                              onClick={() =>
                                openNoteEditor(dKey, 'calendar', true, Boolean(route.returnToSearch))
                              }
                              className={`mt-2 min-h-[44px] text-sm font-semibold ${primaryText}`}
                            >
                              {hasActiveDraft(draft) ? t.continueDraft : t.createNote}
                            </button>
                          </div>
                        )}
                      </div>
                    </div>
                  );
                })()}

                {/* S01 – TODAY TAB */}
                {route.screen === 'root' && activeTab === 'today' && (
                  <div className="daily-screen-enter flex flex-col gap-5">
                    <div>
                      <p className={`text-xs font-semibold ${primaryText}`}>
                        {getGreeting(clock.nowMs, clock.timeZone, lang)}
                      </p>
                      <h1 className="mt-0.5 text-[32px] font-bold tracking-tight leading-tight">
                        {t.todayTitle}
                      </h1>
                      <p className={`mt-0.5 text-sm tabular-nums ${mutedText}`}>
                        {formatWeekday(displayedTodayKey, lang)}, {formatShortDate(displayedTodayKey, lang)}
                      </p>
                    </div>

                    {/* Check-in Card (PRD S01 A/B) */}
                    <div className={`rounded-[16px] p-5 text-center ${cardSurface}`}>
                      {todayStatus === 'checkedIn' && todayRecord?.checkInAt ? (
                        <>
                          <CheckCircle2
                            className={`daily-check-pop mx-auto h-11 w-11 ${primaryText}`}
                          />
                          <p className={`mt-2.5 text-xl font-semibold ${primaryText}`}>{t.checkedIn}</p>
                          <p className={`mt-0.5 text-sm tabular-nums ${mutedText}`}>
                            {t.checkedInAt}{' '}
                            {formatTimeInZone(
                              todayRecord.checkInAt,
                              todayRecord.checkInTimeZone,
                              clock.timeZone
                            )}
                          </p>
                          <button
                            type="button"
                            onClick={() => setShowCancelCheckInModal(true)}
                            className={`mt-4 min-h-[48px] w-full rounded-[14px] text-sm font-semibold transition-opacity hover:opacity-90 ${primarySoftBg}`}
                          >
                            {t.cancelCheckIn}
                          </button>
                        </>
                      ) : todayStatus === 'clockBeforeTrackingStart' ? (
                        <>
                          <Clock className="mx-auto h-10 w-10 text-[#A65B16]" />
                          <p className="mt-2.5 text-base font-semibold">{t.clockLockedTitle}</p>
                          <p className={`mt-1 text-xs leading-relaxed ${mutedText}`}>
                            {t.clockLockedSubtitle}
                          </p>
                          <button
                            type="button"
                            disabled
                            className={`mt-4 min-h-[48px] w-full rounded-[14px] text-sm font-semibold opacity-45 ${primaryBg}`}
                          >
                            {t.checkInCta}
                          </button>
                        </>
                      ) : (
                        <>
                          <MinusCircle className={`mx-auto h-11 w-11 ${primaryText}`} />
                          <p className="mt-2.5 text-xl font-semibold">{t.notCheckedIn}</p>
                          <p className={`mt-0.5 text-sm ${mutedText}`}>{t.notCheckedInSubtitle}</p>
                          <button
                            type="button"
                            onClick={() => handleCheckIn(displayedTodayKey)}
                            className={`mt-4 min-h-[48px] w-full rounded-[14px] text-sm font-semibold transition-transform active:scale-[0.98] ${primaryBg}`}
                          >
                            {t.checkInCta}
                          </button>
                        </>
                      )}
                    </div>

                    {/* Today's Note Section */}
                    <div className="flex flex-col gap-2.5">
                      <div className="flex items-center justify-between">
                        <h2 className="text-[15px] font-semibold">{t.todayNoteSection}</h2>
                        <button
                          type="button"
                          onClick={() => openNoteEditor(displayedTodayKey, 'today')}
                          className={`min-h-[44px] px-1 text-sm font-semibold ${primaryText}`}
                        >
                          {hasCommittedNote(todayRecord) || hasActiveDraft(todayDraft)
                            ? t.edit
                            : t.createShort}
                        </button>
                      </div>

                      {hasActiveDraft(todayDraft) && (
                        <button
                          type="button"
                          onClick={() => openNoteEditor(displayedTodayKey, 'today')}
                          className={`flex items-center justify-between rounded-[12px] px-3.5 py-2.5 text-left text-xs font-medium ${noteSoftBg}`}
                        >
                          <span>{t.draftBanner}</span>
                          <span className="font-semibold underline">{t.continueDraft}</span>
                        </button>
                      )}

                      {hasCommittedNote(todayRecord) ? (
                        <button
                          type="button"
                          onClick={() => openNoteEditor(displayedTodayKey, 'today')}
                          className={`w-full rounded-[16px] p-4 text-left transition-colors ${cardSurface}`}
                        >
                          {todayRecord?.noteTitle && (
                            <p className="truncate text-[15px] font-semibold">
                              {todayRecord.noteTitle}
                            </p>
                          )}
                          <p className="mt-1 line-clamp-3 whitespace-pre-wrap text-sm leading-relaxed opacity-90">
                            {todayRecord?.noteContent}
                          </p>
                          {todayRecord?.noteUpdatedAt && (
                            <p className={`mt-2.5 text-[11px] tabular-nums ${mutedText}`}>
                              {t.savedAt} ·{' '}
                              {formatTimeInZone(
                                todayRecord.noteUpdatedAt,
                                clock.timeZone,
                                clock.timeZone
                              )}
                            </p>
                          )}
                        </button>
                      ) : (
                        <div className={`rounded-[16px] p-4 ${cardSurface}`}>
                          <p className="text-[15px] font-semibold">{t.noNoteTitle}</p>
                          <p className={`mt-1 text-xs ${mutedText}`}>{t.noNoteSubtitle}</p>
                          <button
                            type="button"
                            onClick={() => openNoteEditor(displayedTodayKey, 'today')}
                            className={`mt-2 min-h-[44px] text-sm font-semibold ${primaryText}`}
                          >
                            {t.createNoteCta}
                          </button>
                        </div>
                      )}
                    </div>
                  </div>
                )}

                {/* S02 – CALENDAR TAB */}
                {route.screen === 'root' && activeTab === 'calendar' && (
                  <div className="daily-screen-enter flex flex-col gap-4">
                    <div className="flex items-center justify-between gap-2">
                      <h1 className="text-[32px] font-bold tracking-tight leading-tight">
                        {t.calendarTitle}
                      </h1>
                      <div className="flex items-center gap-1">
                        <button
                          type="button"
                          aria-label={t.searchTitle}
                          onClick={() => setRoute({ screen: 'noteSearch' })}
                          className={`flex h-11 w-11 items-center justify-center rounded-xl transition-colors hover:bg-black/5 dark:hover:bg-white/5 ${primaryText}`}
                        >
                          <Search className="h-5 w-5" />
                        </button>
                        <button
                          type="button"
                          onClick={jumpToToday}
                          className={`min-h-[44px] px-2 text-sm font-semibold ${primaryText}`}
                        >
                          {t.todayBtn}
                        </button>
                      </div>
                    </div>

                    <div className={`rounded-[16px] p-3.5 ${cardSurface}`}>
                      <div className="mb-3 flex items-center justify-between">
                        <button
                          type="button"
                          aria-label="Previous month"
                          onClick={() => navigateMonth(-1)}
                          className="flex h-11 w-11 items-center justify-center rounded-lg hover:bg-black/5 dark:hover:bg-white/5"
                        >
                          <ChevronLeft className="h-4 w-4" />
                        </button>
                        <button
                          type="button"
                          onClick={() => {
                            setPickerYear(calYear);
                            setPickerMonth(calMonth);
                            setShowMonthPicker(true);
                          }}
                          className="inline-flex min-h-[44px] items-center gap-1 text-sm font-semibold"
                        >
                          <span>{formatMonthYear(calYear, calMonth, lang)}</span>
                          <ChevronDown className={`h-3.5 w-3.5 ${mutedText}`} />
                        </button>
                        <button
                          type="button"
                          aria-label="Next month"
                          onClick={() => navigateMonth(1)}
                          className="flex h-11 w-11 items-center justify-center rounded-lg hover:bg-black/5 dark:hover:bg-white/5"
                        >
                          <ChevronRight className="h-4 w-4" />
                        </button>
                      </div>

                      {/* Monday-first weekday headers */}
                      <div className="mb-1.5 grid grid-cols-7 text-center text-[11px] font-semibold">
                        {WEEKDAYS_MON_FIRST[lang].map((day) => (
                          <span key={day} className={mutedText}>
                            {day}
                          </span>
                        ))}
                      </div>

                      {/* Day cells */}
                      <div className="grid grid-cols-7 gap-y-1">
                        {monthCells.map((key, idx) => {
                          if (!key) {
                            return <div key={`blank-${idx}`} className="h-11" />;
                          }
                          const rec = store.records[key];
                          const checked = Boolean(rec?.isCheckedIn);
                          const noted = hasCommittedNote(rec);
                          const isSelected = key === selectedDateKey;
                          const isTodayCell = key === actualTodayKey;
                          const future = isFutureDate(key, actualTodayKey);
                          const dayNum = parseDateKey(key)?.day ?? '';

                          return (
                            <button
                              key={key}
                              type="button"
                              aria-label={`${formatShortDate(key, lang)}${checked ? `, ${t.legendChecked}` : ''}${noted ? `, ${t.legendNote}` : ''}`}
                              onClick={() => setSelectedDateKey(key)}
                              className="flex h-11 flex-col items-center justify-center gap-0.5 rounded-lg"
                            >
                              <span
                                className={`relative flex h-8 w-8 items-center justify-center rounded-full text-xs tabular-nums transition-colors ${
                                  isSelected
                                    ? `${primaryBg} font-bold`
                                    : checked
                                      ? `${primarySoftBg} font-semibold`
                                      : isTodayCell
                                        ? `font-bold ring-1 ring-[#167854] ${primaryText}`
                                        : future
                                          ? 'opacity-45'
                                          : ''
                                }`}
                              >
                                {dayNum}
                                {checked && (
                                  <span
                                    aria-hidden="true"
                                    className={`absolute -right-0.5 -top-0.5 flex h-3.5 w-3.5 items-center justify-center rounded-full ${
                                      isSelected
                                        ? 'bg-white text-[#167854]'
                                        : 'bg-[#167854] text-white'
                                    }`}
                                  >
                                    <Check className="h-2.5 w-2.5 stroke-[3]" />
                                  </span>
                                )}
                              </span>
                              <span
                                aria-hidden="true"
                                className={`h-1.5 w-1.5 rounded-full ${
                                  noted ? 'bg-[#A65B16] dark:bg-[#E09243]' : 'bg-transparent'
                                }`}
                              />
                            </button>
                          );
                        })}
                      </div>

                      {/* Legend */}
                      <div className="mt-3 flex items-center gap-4 border-t border-black/8 pt-2.5 text-[11px] dark:border-white/10">
                        <span className={`inline-flex items-center gap-1.5 ${mutedText}`}>
                          <CheckCircle2 className={`h-3.5 w-3.5 ${primaryText}`} />
                          {t.legendChecked}
                        </span>
                        <span className={`inline-flex items-center gap-1.5 ${mutedText}`}>
                          <span className="h-2 w-2 rounded-full bg-[#A65B16] dark:bg-[#E09243]" />
                          {t.legendNote}
                        </span>
                      </div>
                    </div>

                    {/* Selected Day Summary Card */}
                    <div className={`rounded-[16px] p-4 ${cardSurface}`}>
                      <p className="text-sm font-semibold tabular-nums">
                        {formatShortDate(selectedDateKey, lang)}
                      </p>
                      <p
                        className={`mt-1 text-xs font-medium tabular-nums ${
                          selectedStatus === 'checkedIn'
                            ? primaryText
                            : selectedStatus === 'missed'
                              ? 'text-[#A65B16] dark:text-[#E09243]'
                              : mutedText
                        }`}
                      >
                        {renderStatusText(selectedStatus, selectedRecord)}
                      </p>
                      {hasCommittedNote(selectedRecord) ? (
                        <div className="mt-2">
                          {selectedRecord?.noteTitle && (
                            <p className="truncate text-xs font-semibold">
                              {selectedRecord.noteTitle}
                            </p>
                          )}
                          <p className={`line-clamp-2 text-xs ${mutedText}`}>
                            {selectedRecord?.noteContent}
                          </p>
                        </div>
                      ) : hasActiveDraft(selectedDraft) ? (
                        <p className="mt-1.5 text-xs text-[#A65B16] dark:text-[#E09243]">
                          {t.draftBanner}
                        </p>
                      ) : null}

                      <button
                        type="button"
                        onClick={() => setRoute({ screen: 'dailyDetail', dateKey: selectedDateKey })}
                        className={`mt-2 inline-flex min-h-[44px] items-center gap-1 text-xs font-semibold ${primaryText}`}
                      >
                        <span>{t.viewDetail}</span>
                        <ChevronRight className="h-3.5 w-3.5" />
                      </button>
                    </div>
                  </div>
                )}

                {/* S05 – STATISTICS TAB (V1.1) */}
                {route.screen === 'root' && activeTab === 'stats' && (
                  <StatsTabView
                    store={store}
                    clock={clock}
                    lang={lang}
                    isPhoneDark={isPhoneDark}
                  />
                )}

                {/* S06 – SETTINGS TAB */}
                {route.screen === 'root' && activeTab === 'settings' && (
                  <div className="daily-screen-enter flex flex-col gap-5">
                    <h1 className="text-[32px] font-bold tracking-tight leading-tight">
                      {t.settingsTitle}
                    </h1>

                    {/* Interface Group */}
                    <div>
                      <p className={`mb-2 px-1 text-xs font-semibold ${mutedText}`}>
                        {t.sectionInterface}
                      </p>
                      <div className={`divide-y divide-black/6 rounded-[16px] dark:divide-white/8 ${cardSurface}`}>
                        <div className="flex items-center justify-between gap-2 px-4 py-3">
                          <label htmlFor="sim-appearance" className="text-sm font-medium">
                            {t.appearance}
                          </label>
                          <select
                            id="sim-appearance"
                            value={store.settings.theme}
                            onChange={(e) =>
                              onStoreChange(
                                updateSettings(store, { theme: e.target.value as AppTheme })
                              )
                            }
                            className={`rounded-lg bg-transparent py-1 text-right text-sm font-medium outline-none ${primaryText}`}
                          >
                            <option value="system" className="text-black">
                              {t.themeSystem}
                            </option>
                            <option value="light" className="text-black">
                              {t.themeLight}
                            </option>
                            <option value="dark" className="text-black">
                              {t.themeDark}
                            </option>
                          </select>
                        </div>

                        <div className="flex items-center justify-between gap-2 px-4 py-3">
                          <label htmlFor="sim-language" className="text-sm font-medium">
                            {t.language}
                          </label>
                          <select
                            id="sim-language"
                            value={store.settings.language}
                            onChange={(e) =>
                              onStoreChange(
                                updateSettings(store, { language: e.target.value as AppLanguage })
                              )
                            }
                            className={`rounded-lg bg-transparent py-1 text-right text-sm font-medium outline-none ${primaryText}`}
                          >
                            <option value="vi" className="text-black">
                              Tiếng Việt
                            </option>
                            <option value="en" className="text-black">
                              English
                            </option>
                          </select>
                        </div>
                      </div>
                    </div>

                    {/* V1.1 Local Reminders Group (PRD §9 & §13.3) */}
                    <RemindersSettingsSection
                      store={store}
                      onStoreChange={onStoreChange}
                      lang={lang}
                      isPhoneDark={isPhoneDark}
                      scheduledCount={scheduledReminders.length}
                      onShowToast={(text, tone) => showToast({ text, tone })}
                    />

                    {/* LocalAuthentication Biometric Security Group */}
                    <SecuritySettingsSection
                      store={store}
                      hardware={biometricHardware}
                      lang={lang}
                      isPhoneDark={isPhoneDark}
                      errorMessage={settingsBioError}
                      onRequestToggle={handleRequestBiometricToggle}
                    />

                    {/* Data & About Group */}
                    <div>
                      <p className={`mb-2 px-1 text-xs font-semibold ${mutedText}`}>
                        {t.sectionData}
                      </p>
                      <div className={`divide-y divide-black/6 rounded-[16px] dark:divide-white/8 ${cardSurface}`}>
                        <div className="flex items-center gap-3 px-4 py-3">
                          <div className="h-11 w-11 shrink-0 overflow-hidden rounded-[12px] bg-[#167854] shadow-sm ring-1 ring-black/10">
                            <img
                              src={APP_ICON_URL}
                              alt="Daily iOS app icon"
                              referrerPolicy="no-referrer"
                              className="h-full w-full object-cover"
                            />
                          </div>
                          <div className="min-w-0">
                            <p className="text-sm font-semibold">Daily</p>
                            <p className={`truncate text-xs ${mutedText}`}>
                              {t.version} 1.1.0 (2)
                            </p>
                          </div>
                        </div>
                        <div className="px-4 py-3">
                          <p className="text-sm font-medium">{t.storageTitle}</p>
                          <p className={`mt-0.5 text-xs leading-relaxed ${mutedText}`}>
                            {t.storageSubtitle}
                          </p>
                        </div>
                        <div className="px-4 py-3">
                          <p className="text-sm font-medium">{t.privacyTitle}</p>
                          <p className={`mt-0.5 text-xs leading-relaxed ${mutedText}`}>
                            {t.privacySubtitle}
                          </p>
                        </div>
                        <div className="flex items-center justify-between px-4 py-3 text-sm">
                          <span>{t.trackingSince}</span>
                          <span className={`tabular-nums ${mutedText}`}>
                            {formatShortDate(store.settings.trackingStartDate, lang)}
                          </span>
                        </div>
                        <div className="flex items-center justify-between px-4 py-3 text-sm">
                          <span>{t.version}</span>
                          <span className={`tabular-nums ${mutedText}`}>1.1.0 (2)</span>
                        </div>
                      </div>
                      <p className={`mt-2 px-1 text-xs ${mutedText}`}>{t.footerNote}</p>
                    </div>
                  </div>
                )}
              </div>

              {/* V1.1 4-Tab Bottom Bar (hidden when inside S03 full-screen Note Editor) */}
              {route.screen !== 'noteEditor' && (
                <nav
                  aria-label="iOS Tab Bar"
                  className={`grid h-[68px] shrink-0 grid-cols-4 border-t px-1.5 pb-1.5 pt-1 ${
                    isPhoneDark
                      ? 'border-[#2E3331] bg-[#171918]/95'
                      : 'border-[#E3E7E5] bg-white/95'
                  }`}
                >
                  {(
                    [
                      { id: 'today' as TabId, label: t.tabToday, Icon: CheckCircle2 },
                      { id: 'calendar' as TabId, label: t.tabCalendar, Icon: CalendarIcon },
                      { id: 'stats' as TabId, label: t.tabStats, Icon: BarChart3 },
                      { id: 'settings' as TabId, label: t.tabSettings, Icon: SettingsIcon },
                    ] as const
                  ).map(({ id, label, Icon }) => {
                    const isActive = activeTab === id;
                    return (
                      <button
                        key={id}
                        type="button"
                        onClick={() => {
                          setRoute({ screen: 'root' });
                          setActiveTab(id);
                        }}
                        className={`flex min-h-[44px] flex-col items-center justify-center gap-0.5 text-[11px] font-medium transition-colors ${
                          isActive ? primaryText : mutedText
                        }`}
                      >
                        <Icon className="h-5 w-5" />
                        <span className="truncate">{label}</span>
                      </button>
                    );
                  })}
                </nav>
              )}

              {/* Native iOS Alert: Confirm Cancel Check-in (MSG-02) */}
              {showCancelCheckInModal && (
                <div
                  role="dialog"
                  aria-modal="true"
                  aria-label={t.msgCancelTitle}
                  className="absolute inset-0 z-30 flex items-center justify-center bg-black/45 p-6 backdrop-blur-[1px]"
                >
                  <div
                    className={`w-full max-w-[280px] overflow-hidden rounded-2xl text-center shadow-xl ${
                      isPhoneDark ? 'bg-[#252827] text-white' : 'bg-white text-[#202927]'
                    }`}
                  >
                    <div className="px-4 py-4">
                      <p className="text-[15px] font-semibold">{t.msgCancelTitle}</p>
                      <p className={`mt-1 text-xs ${mutedText}`}>{t.msgCancelMessage}</p>
                    </div>
                    <div className="grid grid-cols-2 border-t border-black/10 dark:border-white/10">
                      <button
                        type="button"
                        onClick={() => setShowCancelCheckInModal(false)}
                        className="min-h-[44px] border-r border-black/10 text-sm font-medium dark:border-white/10"
                      >
                        {t.back}
                      </button>
                      <button
                        type="button"
                        onClick={() =>
                          handleConfirmCancelCheckIn(
                            route.screen === 'dailyDetail' ? route.dateKey : displayedTodayKey
                          )
                        }
                        className={`min-h-[44px] text-sm font-semibold ${destructiveText}`}
                      >
                        {t.cancelCheckIn}
                      </button>
                    </div>
                  </div>
                </div>
              )}

              {/* Native iOS Alert: Confirm Delete Note (MSG-06) */}
              {showDeleteNoteModal && (
                <div
                  role="dialog"
                  aria-modal="true"
                  aria-label={t.msgDeleteNoteTitle}
                  className="absolute inset-0 z-30 flex items-center justify-center bg-black/45 p-6 backdrop-blur-[1px]"
                >
                  <div
                    className={`w-full max-w-[280px] overflow-hidden rounded-2xl text-center shadow-xl ${
                      isPhoneDark ? 'bg-[#252827] text-white' : 'bg-white text-[#202927]'
                    }`}
                  >
                    <div className="px-4 py-4">
                      <p className="text-[15px] font-semibold">{t.msgDeleteNoteTitle}</p>
                      <p className={`mt-1 text-xs ${mutedText}`}>{t.msgDeleteNoteMessage}</p>
                    </div>
                    <div className="grid grid-cols-2 border-t border-black/10 dark:border-white/10">
                      <button
                        type="button"
                        onClick={() => setShowDeleteNoteModal(false)}
                        className="min-h-[44px] border-r border-black/10 text-sm font-medium dark:border-white/10"
                      >
                        {t.cancel}
                      </button>
                      <button
                        type="button"
                        onClick={handleConfirmDeleteNote}
                        className={`min-h-[44px] text-sm font-semibold ${destructiveText}`}
                      >
                        {t.delete}
                      </button>
                    </div>
                  </div>
                </div>
              )}

              {/* Native iOS Alert: Unsaved Error Exit Confirmation */}
              {showUnsavedExitModal && route.screen === 'noteEditor' && (
                <div
                  role="dialog"
                  aria-modal="true"
                  aria-label={t.unsavedTitle}
                  className="absolute inset-0 z-30 flex items-center justify-center bg-black/45 p-6 backdrop-blur-[1px]"
                >
                  <div
                    className={`w-full max-w-[280px] overflow-hidden rounded-2xl text-center shadow-xl ${
                      isPhoneDark ? 'bg-[#252827] text-white' : 'bg-white text-[#202927]'
                    }`}
                  >
                    <div className="px-4 py-4">
                      <p className="text-[15px] font-semibold">{t.unsavedTitle}</p>
                      <p className={`mt-1 text-xs ${mutedText}`}>{t.unsavedMessage}</p>
                    </div>
                    <div className="flex flex-col divide-y divide-black/10 border-t border-black/10 dark:divide-white/10 dark:border-white/10">
                      <button
                        type="button"
                        onClick={() => {
                          setShowUnsavedExitModal(false);
                          if (commitEditorSnapshot(route.dateKey, editorTitle, editorContent)) {
                            setRoute(
                              route.returnToDetail
                                ? { screen: 'dailyDetail', dateKey: route.dateKey }
                                : { screen: 'root' }
                            );
                          }
                        }}
                        className={`min-h-[44px] text-sm font-semibold ${primaryText}`}
                      >
                        {t.retry}
                      </button>
                      <button
                        type="button"
                        onClick={() => {
                          setShowUnsavedExitModal(false);
                          setRoute(
                            route.returnToDetail
                              ? { screen: 'dailyDetail', dateKey: route.dateKey }
                              : { screen: 'root' }
                          );
                        }}
                        className={`min-h-[44px] text-sm font-medium ${destructiveText}`}
                      >
                        {t.leaveWithoutSaving}
                      </button>
                      <button
                        type="button"
                        onClick={() => setShowUnsavedExitModal(false)}
                        className="min-h-[44px] text-sm"
                      >
                        {t.cancel}
                      </button>
                    </div>
                  </div>
                </div>
              )}

              {/* Month/Year Picker Sheet (PRD §6) */}
              {showMonthPicker && (
                <div
                  role="dialog"
                  aria-modal="true"
                  aria-label={t.pickerTitle}
                  className="absolute inset-0 z-30 flex items-end bg-black/45 backdrop-blur-[1px]"
                >
                  <div
                    className={`daily-sheet-enter w-full rounded-t-3xl p-5 shadow-2xl ${
                      isPhoneDark ? 'bg-[#1C1E1D] text-white' : 'bg-white text-[#202927]'
                    }`}
                  >
                    <div className="mb-4 flex items-center justify-between">
                      <h3 className="text-base font-semibold">{t.pickerTitle}</h3>
                      <button
                        type="button"
                        onClick={() => setShowMonthPicker(false)}
                        className={`text-sm ${mutedText}`}
                      >
                        {t.cancel}
                      </button>
                    </div>
                    <div className="grid grid-cols-2 gap-3">
                      <select
                        aria-label="Month"
                        value={pickerMonth}
                        onChange={(e) => setPickerMonth(Number(e.target.value))}
                        className={`min-h-[44px] rounded-xl border px-3 text-sm ${cardSurface}`}
                      >
                        {Array.from({ length: 12 }, (_, idx) => idx + 1).map((m) => (
                          <option key={m} value={m} className="text-black">
                            {formatMonthYear(pickerYear, m, lang).split(',')[0].split(' ')[0]}{' '}
                            {lang === 'vi' ? m : ''}
                          </option>
                        ))}
                      </select>
                      <select
                        aria-label="Year"
                        value={pickerYear}
                        onChange={(e) => setPickerYear(Number(e.target.value))}
                        className={`min-h-[44px] rounded-xl border px-3 text-sm tabular-nums ${cardSurface}`}
                      >
                        {Array.from({ length: 11 }, (_, idx) => calYear - 5 + idx).map((y) => (
                          <option key={y} value={y} className="text-black">
                            {y}
                          </option>
                        ))}
                      </select>
                    </div>
                    <button
                      type="button"
                      onClick={() => {
                        setCalYear(pickerYear);
                        setCalMonth(pickerMonth);
                        setSelectedDateKey(
                          resolveSelectedDateAfterMonthSwitch(
                            selectedDateKey,
                            pickerYear,
                            pickerMonth
                          )
                        );
                        setShowMonthPicker(false);
                      }}
                      className={`mt-4 min-h-[48px] w-full rounded-[14px] text-sm font-semibold ${primaryBg}`}
                    >
                      {t.apply}
                    </button>
                  </div>
                </div>
              )}
              {/* Full-Screen Biometric Lock & Multitasking Privacy Shield */}
              <BiometricLockOverlay
                isLocked={lockState.isLocked}
                isPrivacyShieldVisible={lockState.isPrivacyShieldVisible}
                hardware={biometricHardware}
                lang={lang}
                isPhoneDark={isPhoneDark}
                errorMessage={lockError}
                onUnlock={handleBiometricUnlock}
              />

              {/* Native iOS Face ID / Touch ID Verification Prompt for Settings Toggle */}
              <BiometricAuthPromptModal
                open={pendingToggleTarget !== null}
                enabling={Boolean(pendingToggleTarget)}
                hardware={biometricHardware}
                lang={lang}
                isPhoneDark={isPhoneDark}
                onConfirm={handleConfirmBiometricPrompt}
                onCancel={handleCancelBiometricPrompt}
              />
            </>
          )}
        </div>
      </div>
    </div>
  );
}
