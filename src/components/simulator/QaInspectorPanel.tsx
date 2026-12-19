import React, { useMemo } from 'react';
import { Bell, Clock, Database, Globe, Lock, RotateCcw, ScanFace, ShieldAlert, Sparkles } from 'lucide-react';
import {
  computeScheduledReminders,
  formatTimeInZone,
  getDateKey,
  hasCommittedNote,
  type BiometricHardwareMode,
  type DailyStoreState,
  type NotificationPermissionStatus,
  type ReminderKind,
  type VirtualClock,
} from '../../core/dailyEngine';

import { HomeScreenWidgetPreview } from './HomeScreenWidgetPreview';

interface QaInspectorPanelProps {
  store: DailyStoreState;
  clock: VirtualClock;
  isDark: boolean;
  onShiftDays: (days: number) => void;
  onChangeTimeZone: (tz: string) => void;
  onResetClockToNow: () => void;
  simulateCommitFailure: boolean;
  onToggleCommitFailure: (next: boolean) => void;
  simulateStoreInitFailure: boolean;
  onToggleStoreInitFailure: (next: boolean) => void;
  onResetFreshInstall: () => void;
  onLoadPrdDemo: () => void;
  onChangeNotificationPermission: (status: NotificationPermissionStatus) => void;
  onSimulateReminderTap: (kind: ReminderKind) => void;
  biometricHardware: BiometricHardwareMode;
  onChangeBiometricHardware: (mode: BiometricHardwareMode) => void;
  biometricOutcome: 'succeed' | 'fail';
  onChangeBiometricOutcome: (outcome: 'succeed' | 'fail') => void;
  onSimulateBackgroundRelock: () => void;
  onWidgetTap: () => void;
}

const TIMEZONE_PRESETS = [
  { id: 'Asia/Ho_Chi_Minh', label: 'Asia/Ho_Chi_Minh (UTC+7)' },
  { id: 'America/Los_Angeles', label: 'America/Los_Angeles (UTC-8)' },
  { id: 'Europe/Berlin', label: 'Europe/Berlin (UTC+1)' },
  { id: 'UTC', label: 'UTC (UTC+0)' },
];

export function QaInspectorPanel({
  store,
  clock,
  isDark,
  onShiftDays,
  onChangeTimeZone,
  onResetClockToNow,
  simulateCommitFailure,
  onToggleCommitFailure,
  simulateStoreInitFailure,
  onToggleStoreInitFailure,
  onResetFreshInstall,
  onLoadPrdDemo,
  onChangeNotificationPermission,
  onSimulateReminderTap,
  biometricHardware,
  onChangeBiometricHardware,
  biometricOutcome,
  onChangeBiometricOutcome,
  onSimulateBackgroundRelock,
  onWidgetTap,
}: QaInspectorPanelProps) {
  const todayKey = getDateKey(clock.nowMs, clock.timeZone);
  const recordRows = Object.values(store.records).sort((a, b) =>
    b.dateKey.localeCompare(a.dateKey)
  );
  const draftRows = Object.values(store.drafts).sort((a, b) =>
    b.dateKey.localeCompare(a.dateKey)
  );
  const scheduledReminders = useMemo(
    () => computeScheduledReminders(store, clock),
    [store, clock]
  );

  return (
    <div className="flex flex-col gap-6">
      {/* Section 1: Clock & Timezone QA Harness (AC08, AC22, AC26, BR-05) */}
      <section className="rounded-2xl border border-[#E3E7E5] bg-white p-5 dark:border-[#2E3331] dark:bg-[#1C1E1D]">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div>
            <h2 className="text-base font-semibold text-[#202927] dark:text-[#F2F5F4]">
              Clock & Timezone Test Harness
            </h2>
            <p className="mt-0.5 text-xs text-[#5C6B67] dark:text-[#9EABA7]">
              Verify midnight rollover (AC08), clock-before-start lock (BR-05), and timezone stability (AC22, AC26).
            </p>
          </div>
          <button
            type="button"
            onClick={onResetClockToNow}
            className="inline-flex min-h-[36px] items-center gap-1.5 rounded-lg border border-[#E3E7E5] px-3 py-1.5 text-xs font-medium text-[#202927] transition-colors hover:bg-[#F6F7F6] dark:border-[#2E3331] dark:text-[#F2F5F4] dark:hover:bg-[#252827]"
          >
            <RotateCcw className="h-3.5 w-3.5" />
            Reset Clock
          </button>
        </div>

        <div className="mt-4 grid grid-cols-1 gap-3 sm:grid-cols-2">
          <div className="rounded-xl bg-[#F6F7F6] p-3.5 dark:bg-[#141615]">
            <div className="flex items-center gap-1.5 text-xs text-[#5C6B67] dark:text-[#9EABA7]">
              <Clock className="h-3.5 w-3.5" />
              <span>Active Business Date Key</span>
            </div>
            <p className="mt-1 font-mono text-lg font-semibold tabular-nums text-[#202927] dark:text-[#F2F5F4]">
              {todayKey}
            </p>
            <div className="mt-2.5 flex flex-wrap gap-2">
              <button
                type="button"
                onClick={() => onShiftDays(-1)}
                className="min-h-[36px] rounded-lg border border-[#E3E7E5] bg-white px-2.5 py-1 text-xs font-medium text-[#202927] hover:bg-[#EEF2F0] dark:border-[#2E3331] dark:bg-[#1C1E1D] dark:text-[#F2F5F4]"
              >
                -1 Day (BR-05)
              </button>
              <button
                type="button"
                onClick={() => onShiftDays(1)}
                className="min-h-[36px] rounded-lg bg-[#167854] px-3 py-1 text-xs font-medium text-white hover:bg-[#126244] dark:bg-[#22A06B]"
              >
                +1 Day (Midnight)
              </button>
            </div>
          </div>

          <div className="rounded-xl bg-[#F6F7F6] p-3.5 dark:bg-[#141615]">
            <label
              htmlFor="qa-timezone-select"
              className="flex items-center gap-1.5 text-xs text-[#5C6B67] dark:text-[#9EABA7]"
            >
              <Globe className="h-3.5 w-3.5" />
              <span>Simulated Device Timezone</span>
            </label>
            <select
              id="qa-timezone-select"
              value={clock.timeZone}
              onChange={(e) => onChangeTimeZone(e.target.value)}
              className="mt-2 min-h-[40px] w-full rounded-lg border border-[#E3E7E5] bg-white px-2.5 text-xs font-medium text-[#202927] outline-none dark:border-[#2E3331] dark:bg-[#1C1E1D] dark:text-[#F2F5F4]"
            >
              {TIMEZONE_PRESETS.map((tz) => (
                <option key={tz.id} value={tz.id}>
                  {tz.label}
                </option>
              ))}
            </select>
            <p className="mt-2 text-[11px] text-[#5C6B67] dark:text-[#9EABA7]">
              Tracking Start: <span className="font-mono">{store.settings.trackingStartDate}</span>
            </p>
          </div>
        </div>
      </section>

      {/* Section 1.5: DailyWidgets Home Screen Widget Preview */}
      <HomeScreenWidgetPreview
        store={store}
        clock={clock}
        isDark={isDark}
        onWidgetTap={onWidgetTap}
      />

      {/* Section 2: Persistence Fault Injection (AC09, AC25, MSG-09, AC01) */}
      <section className="rounded-2xl border border-[#E3E7E5] bg-white p-5 dark:border-[#2E3331] dark:bg-[#1C1E1D]">
        <div className="flex items-center gap-2">
          <ShieldAlert className="h-4 w-4 text-[#A65B16] dark:text-[#E09243]" />
          <h2 className="text-base font-semibold text-[#202927] dark:text-[#F2F5F4]">
            Persistence & Failure Injection
          </h2>
        </div>

        <div className="mt-3.5 flex flex-col divide-y divide-[#E3E7E5] dark:divide-[#2E3331]">
          <label className="flex cursor-pointer items-center justify-between gap-4 py-2.5 text-sm">
            <div>
              <span className="font-medium text-[#202927] dark:text-[#F2F5F4]">
                Simulate Commit Failure (AC09, AC25)
              </span>
              <p className="text-xs text-[#5C6B67] dark:text-[#9EABA7]">
                Forces rollback on check-in and note save to verify Retry & Copy Content.
              </p>
            </div>
            <input
              type="checkbox"
              checked={simulateCommitFailure}
              onChange={(e) => onToggleCommitFailure(e.target.checked)}
              className="h-4 w-4 accent-[#167854]"
            />
          </label>

          <label className="flex cursor-pointer items-center justify-between gap-4 py-2.5 text-sm">
            <div>
              <span className="font-medium text-[#202927] dark:text-[#F2F5F4]">
                Simulate Store Open Failure (MSG-09)
              </span>
              <p className="text-xs text-[#5C6B67] dark:text-[#9EABA7]">
                Shows non-destructive launch error screen without wiping existing records.
              </p>
            </div>
            <input
              type="checkbox"
              checked={simulateStoreInitFailure}
              onChange={(e) => onToggleStoreInitFailure(e.target.checked)}
              className="h-4 w-4 accent-[#167854]"
            />
          </label>

          <div className="flex flex-wrap items-center justify-between gap-4 pt-3">
            <div>
              <p className="text-sm font-medium text-[#202927] dark:text-[#F2F5F4]">
                Test Data Presets (AC01 & PRD §8 Demo)
              </p>
              <p className="text-xs text-[#5C6B67] dark:text-[#9EABA7]">
                Load the 7-day PRD V1.1 dataset (7 check-ins, 4 Vietnamese notes) or wipe to a fresh offline install.
              </p>
            </div>
            <div className="flex flex-wrap items-center gap-2">
              <button
                type="button"
                onClick={onLoadPrdDemo}
                className="inline-flex min-h-[38px] shrink-0 items-center gap-1.5 rounded-lg bg-[#E7F3EE] px-3 py-1.5 text-xs font-semibold text-[#167854] hover:bg-[#D7EBE2] dark:bg-[#16382B] dark:text-[#22A06B] dark:hover:bg-[#1C4737]"
              >
                <Sparkles className="h-3.5 w-3.5" />
                <span>Load 7-Day PRD Sample</span>
              </button>
              <button
                type="button"
                onClick={onResetFreshInstall}
                className="min-h-[38px] shrink-0 rounded-lg border border-[#A63636]/30 px-3 py-1.5 text-xs font-semibold text-[#A63636] hover:bg-[#FDECEC] dark:border-[#E56B6B]/30 dark:text-[#E56B6B] dark:hover:bg-[#3A1D1D]"
              >
                Reset Data
              </button>
            </div>
          </div>
        </div>
      </section>

      {/* Section 2.5: V1.1 Local Reminders & Notification QA (PRD §9 & §13.3) */}
      <section className="rounded-2xl border border-[#E3E7E5] bg-white p-5 dark:border-[#2E3331] dark:bg-[#1C1E1D]">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div className="flex items-center gap-2">
            <Bell className="h-4 w-4 text-[#167854] dark:text-[#22A06B]" />
            <h2 className="text-base font-semibold text-[#202927] dark:text-[#F2F5F4]">
              V1.1 Local Reminders & UNNotification QA
            </h2>
          </div>
          <span className="font-mono text-xs tabular-nums text-[#5C6B67] dark:text-[#9EABA7]">
            {scheduledReminders.length} pending one-shot
          </span>
        </div>

        <div className="mt-3.5 grid grid-cols-1 gap-3 sm:grid-cols-2">
          <div className="rounded-xl bg-[#F6F7F6] p-3.5 dark:bg-[#141615]">
            <label
              htmlFor="qa-notif-perm"
              className="block text-xs font-medium text-[#5C6B67] dark:text-[#9EABA7]"
            >
              iOS Notification Permission (MSG-12)
            </label>
            <select
              id="qa-notif-perm"
              value={store.settings.notificationPermission}
              onChange={(e) =>
                onChangeNotificationPermission(e.target.value as NotificationPermissionStatus)
              }
              className="mt-2 min-h-[38px] w-full rounded-lg border border-[#E3E7E5] bg-white px-2.5 text-xs font-medium text-[#202927] outline-none dark:border-[#2E3331] dark:bg-[#1C1E1D] dark:text-[#F2F5F4]"
            >
              <option value="notDetermined">notDetermined (Prompt on enable)</option>
              <option value="authorized">authorized (Schedule 14-day window)</option>
              <option value="denied">denied (Show MSG-12 + Open Settings)</option>
            </select>
          </div>

          <div className="rounded-xl bg-[#F6F7F6] p-3.5 dark:bg-[#141615]">
            <p className="text-xs font-medium text-[#5C6B67] dark:text-[#9EABA7]">
              Simulate Notification Tap (No Auto-Commit)
            </p>
            <div className="mt-2 flex flex-wrap gap-2">
              <button
                type="button"
                onClick={() => onSimulateReminderTap('checkIn')}
                className="min-h-[36px] rounded-lg border border-[#E3E7E5] bg-white px-2.5 py-1 text-xs font-medium text-[#202927] hover:bg-[#EEF2F0] dark:border-[#2E3331] dark:bg-[#1C1E1D] dark:text-[#F2F5F4]"
              >
                Tap Check-in Alert
              </button>
              <button
                type="button"
                onClick={() => onSimulateReminderTap('note')}
                className="min-h-[36px] rounded-lg border border-[#E3E7E5] bg-white px-2.5 py-1 text-xs font-medium text-[#202927] hover:bg-[#EEF2F0] dark:border-[#2E3331] dark:bg-[#1C1E1D] dark:text-[#F2F5F4]"
              >
                Tap Note Alert
              </button>
            </div>
          </div>
        </div>

        {scheduledReminders.length > 0 && (
          <div className="mt-3 rounded-xl bg-[#F6F7F6] px-3.5 py-2.5 text-xs dark:bg-[#141615]">
            <p className="font-medium text-[#5C6B67] dark:text-[#9EABA7]">
              Next Scheduled Requests (14-Day Rolling Window)
            </p>
            <div className="mt-1.5 flex flex-col gap-1 font-mono text-[11px] tabular-nums">
              {scheduledReminders.slice(0, 3).map((item) => (
                <div
                  key={item.id}
                  className="flex items-center justify-between gap-2 text-[#202927] dark:text-[#F2F5F4]"
                >
                  <span className="truncate">{item.id}</span>
                  <span className="shrink-0 text-[#167854] dark:text-[#22A06B]">
                    {String(item.hour).padStart(2, '0')}:{String(item.minute).padStart(2, '0')}
                  </span>
                </div>
              ))}
            </div>
          </div>
        )}
      </section>

      {/* Section 2.75: Biometric Auth QA (LocalAuthentication Face ID / Touch ID) */}
      <section className="rounded-2xl border border-[#E3E7E5] bg-white p-5 dark:border-[#2E3331] dark:bg-[#1C1E1D]">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div className="flex items-center gap-2">
            <ScanFace className="h-4 w-4 text-[#167854] dark:text-[#22A06B]" />
            <h2 className="text-base font-semibold text-[#202927] dark:text-[#F2F5F4]">
              Biometric Auth QA (LocalAuthentication)
            </h2>
          </div>
          <span className="font-mono text-xs text-[#5C6B67] dark:text-[#9EABA7]">
            {store.settings.biometricLockEnabled ? 'Lock Enabled' : 'Lock Off'}
          </span>
        </div>

        <div className="mt-3.5 grid grid-cols-1 gap-3 sm:grid-cols-2">
          <div className="rounded-xl bg-[#F6F7F6] p-3.5 dark:bg-[#141615]">
            <label
              htmlFor="qa-biometric-hardware"
              className="block text-xs font-medium text-[#5C6B67] dark:text-[#9EABA7]"
            >
              Simulated Device Hardware
            </label>
            <select
              id="qa-biometric-hardware"
              value={biometricHardware}
              onChange={(e) => onChangeBiometricHardware(e.target.value as BiometricHardwareMode)}
              className="mt-2 min-h-[38px] w-full rounded-lg border border-[#E3E7E5] bg-white px-2.5 text-xs font-medium text-[#202927] outline-none dark:border-[#2E3331] dark:bg-[#1C1E1D] dark:text-[#F2F5F4]"
            >
              <option value="faceID">Face ID (iPhone 15 Pro)</option>
              <option value="touchID">Touch ID (iPhone SE)</option>
              <option value="unavailable">Unavailable (No Biometrics / Passcode)</option>
            </select>
          </div>

          <div className="rounded-xl bg-[#F6F7F6] p-3.5 dark:bg-[#141615]">
            <label
              htmlFor="qa-biometric-outcome"
              className="block text-xs font-medium text-[#5C6B67] dark:text-[#9EABA7]"
            >
              Next Auth Prompt Outcome
            </label>
            <select
              id="qa-biometric-outcome"
              value={biometricOutcome}
              onChange={(e) => onChangeBiometricOutcome(e.target.value as 'succeed' | 'fail')}
              className="mt-2 min-h-[38px] w-full rounded-lg border border-[#E3E7E5] bg-white px-2.5 text-xs font-medium text-[#202927] outline-none dark:border-[#2E3331] dark:bg-[#1C1E1D] dark:text-[#F2F5F4]"
            >
              <option value="succeed">Succeed (Owner Verified)</option>
              <option value="fail">Fail / Cancel (Stay Fail-Closed)</option>
            </select>
          </div>
        </div>

        <div className="mt-3 flex flex-wrap items-center justify-between gap-3 rounded-xl bg-[#F6F7F6] px-3.5 py-2.5 dark:bg-[#141615]">
          <p className="text-xs text-[#5C6B67] dark:text-[#9EABA7]">
            {store.settings.biometricLockEnabled
              ? 'Simulate moving Daily to background and reopening to verify fail-closed lock screen.'
              : 'Enable Lock with Face ID / Touch ID in Settings first to test background relock.'}
          </p>
          <button
            type="button"
            data-testid="qa-simulate-background-relock"
            disabled={!store.settings.biometricLockEnabled}
            onClick={onSimulateBackgroundRelock}
            className="inline-flex min-h-[36px] shrink-0 items-center gap-1.5 rounded-lg bg-[#167854] px-3 py-1.5 text-xs font-semibold text-white transition-opacity hover:bg-[#126244] disabled:opacity-40 dark:bg-[#22A06B]"
          >
            <Lock className="h-3.5 w-3.5" />
            <span>Simulate Background & Relock</span>
          </button>
        </div>
      </section>

      {/* Section 3: Live SwiftData Schema Inspector */}
      <section className="rounded-2xl border border-[#E3E7E5] bg-white p-5 dark:border-[#2E3331] dark:bg-[#1C1E1D]">
        <div className="flex items-center justify-between gap-2">
          <div className="flex items-center gap-2">
            <Database className="h-4 w-4 text-[#167854] dark:text-[#22A06B]" />
            <h2 className="text-base font-semibold text-[#202927] dark:text-[#F2F5F4]">
              Live Local Store Inspector
            </h2>
          </div>
          <span className="font-mono text-xs tabular-nums text-[#5C6B67] dark:text-[#9EABA7]">
            {recordRows.length} DailyRecord · {draftRows.length} NoteDraft
          </span>
        </div>

        <div className="mt-3 overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead>
              <tr className="border-b border-[#E3E7E5] text-[#5C6B67] dark:border-[#2E3331] dark:text-[#9EABA7]">
                <th className="py-2 pr-3 font-medium">dateKey</th>
                <th className="py-2 pr-3 font-medium">Check-in</th>
                <th className="py-2 pr-3 font-medium">Original TZ</th>
                <th className="py-2 font-medium">Committed Note</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#E3E7E5]/70 font-mono tabular-nums dark:divide-[#2E3331]/70">
              {recordRows.length === 0 ? (
                <tr>
                  <td
                    colSpan={4}
                    className="py-4 font-sans text-xs text-[#5C6B67] dark:text-[#9EABA7]"
                  >
                    No DailyRecord rows yet (BR-10: empty records are never auto-created).
                  </td>
                </tr>
              ) : (
                recordRows.map((rec) => (
                  <tr key={rec.id} className="text-[#202927] dark:text-[#F2F5F4]">
                    <td className="py-2 pr-3 font-semibold">{rec.dateKey}</td>
                    <td className="py-2 pr-3">
                      {rec.isCheckedIn && rec.checkInAt
                        ? formatTimeInZone(rec.checkInAt, rec.checkInTimeZone, clock.timeZone)
                        : '—'}
                    </td>
                    <td className="py-2 pr-3 text-[#5C6B67] dark:text-[#9EABA7]">
                      {rec.checkInTimeZone ?? '—'}
                    </td>
                    <td className="max-w-[180px] truncate py-2 font-sans">
                      {hasCommittedNote(rec)
                        ? rec.noteTitle || rec.noteContent
                        : '—'}
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>

        {draftRows.length > 0 && (
          <div className="mt-4 border-t border-[#E3E7E5] pt-3 dark:border-[#2E3331]">
            <p className="text-xs font-semibold text-[#A65B16] dark:text-[#E09243]">
              Active NoteDraft Rows (Isolated from Official Notes)
            </p>
            <div className="mt-2 flex flex-col gap-1.5 text-xs">
              {draftRows.map((d) => (
                <div
                  key={d.dateKey}
                  className="flex items-center justify-between rounded-lg bg-[#FDF3E7] px-3 py-2 text-[#202927] dark:bg-[#352516] dark:text-[#F2F5F4]"
                >
                  <span className="font-mono font-semibold">{d.dateKey}</span>
                  <span className="truncate pl-3 text-[#5C6B67] dark:text-[#9EABA7]">
                    {d.title || '(empty title)'} — {d.content.length} chars
                  </span>
                </div>
              ))}
            </div>
          </div>
        )}
      </section>
    </div>
  );
}
