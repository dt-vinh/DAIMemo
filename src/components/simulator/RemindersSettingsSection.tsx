import React from 'react';
import { Bell, BellOff, ExternalLink } from 'lucide-react';
import {
  updateSettings,
  type AppLanguage,
  type DailyStoreState,
} from '../../core/dailyEngine';
import { STRINGS } from '../../core/i18n';

interface RemindersSettingsSectionProps {
  store: DailyStoreState;
  onStoreChange: (next: DailyStoreState) => void;
  lang: AppLanguage;
  isPhoneDark: boolean;
  scheduledCount: number;
  onShowToast: (text: string, tone: 'success' | 'warning') => void;
}

function formatTimeValue(hour: number, minute: number): string {
  return `${String(hour).padStart(2, '0')}:${String(minute).padStart(2, '0')}`;
}

export function RemindersSettingsSection({
  store,
  onStoreChange,
  lang,
  isPhoneDark,
  scheduledCount,
  onShowToast,
}: RemindersSettingsSectionProps) {
  const t = STRINGS[lang];
  const { settings } = store;

  const cardSurface = isPhoneDark
    ? 'bg-[#1C1E1D] border border-[#2E3331]'
    : 'bg-white border border-[#E3E7E5]';
  const mutedText = isPhoneDark ? 'text-[#9EABA7]' : 'text-[#5C6B67]';
  const primaryText = isPhoneDark ? 'text-[#22A06B]' : 'text-[#167854]';
  const destructiveText = isPhoneDark ? 'text-[#E56B6B]' : 'text-[#A63636]';

  const handleToggle = (kind: 'checkIn' | 'note', nextEnabled: boolean) => {
    // PRD §9: Turning on asks for iOS notification permission if notDetermined
    const nextPerm =
      nextEnabled && settings.notificationPermission === 'notDetermined'
        ? 'authorized'
        : settings.notificationPermission;

    if (kind === 'checkIn') {
      onStoreChange(
        updateSettings(store, {
          checkInReminderEnabled: nextEnabled,
          notificationPermission: nextPerm,
        })
      );
    } else {
      onStoreChange(
        updateSettings(store, {
          noteReminderEnabled: nextEnabled,
          notificationPermission: nextPerm,
        })
      );
    }
  };

  const handleTimeChange = (kind: 'checkIn' | 'note', timeStr: string) => {
    const [hStr, mStr] = timeStr.split(':');
    const hour = Number(hStr);
    const minute = Number(mStr);
    if (Number.isNaN(hour) || Number.isNaN(minute)) return;
    if (kind === 'checkIn') {
      onStoreChange(
        updateSettings(store, { checkInReminderHour: hour, checkInReminderMinute: minute })
      );
    } else {
      onStoreChange(
        updateSettings(store, { noteReminderHour: hour, noteReminderMinute: minute })
      );
    }
  };

  return (
    <div>
      <p className={`mb-2 px-1 text-xs font-semibold ${mutedText}`}>{t.sectionReminders}</p>
      <div className={`divide-y divide-black/6 rounded-[16px] dark:divide-white/8 ${cardSurface}`}>
        {/* Check-in Reminder Row */}
        <div className="px-4 py-3">
          <div className="flex items-center justify-between gap-2">
            <span className="text-sm font-medium">{t.reminderCheckIn}</span>
            <button
              type="button"
              role="switch"
              aria-checked={settings.checkInReminderEnabled}
              aria-label={t.reminderCheckIn}
              onClick={() => handleToggle('checkIn', !settings.checkInReminderEnabled)}
              className={`relative inline-flex h-7 w-12 shrink-0 items-center rounded-full transition-colors duration-200 ${
                settings.checkInReminderEnabled
                  ? 'bg-[#167854] dark:bg-[#22A06B]'
                  : isPhoneDark
                    ? 'bg-[#363B39]'
                    : 'bg-[#D6DCDC]'
              }`}
            >
              <span
                className={`inline-block h-5 w-5 rounded-full bg-white shadow-sm transition-transform duration-200 ${
                  settings.checkInReminderEnabled ? 'translate-x-6' : 'translate-x-1'
                }`}
              />
            </button>
          </div>
          {settings.checkInReminderEnabled && (
            <div className="mt-2.5 flex items-center justify-between text-xs">
              <span className={mutedText}>
                {t.reminderTime} · {t.reminderEveryDay}
              </span>
              <input
                type="time"
                aria-label={`${t.reminderCheckIn} ${t.reminderTime}`}
                value={formatTimeValue(settings.checkInReminderHour, settings.checkInReminderMinute)}
                onChange={(e) => handleTimeChange('checkIn', e.target.value)}
                className={`rounded-lg bg-transparent font-semibold tabular-nums outline-none ${primaryText}`}
              />
            </div>
          )}
        </div>

        {/* Note Reminder Row */}
        <div className="px-4 py-3">
          <div className="flex items-center justify-between gap-2">
            <span className="text-sm font-medium">{t.reminderNote}</span>
            <button
              type="button"
              role="switch"
              aria-checked={settings.noteReminderEnabled}
              aria-label={t.reminderNote}
              onClick={() => handleToggle('note', !settings.noteReminderEnabled)}
              className={`relative inline-flex h-7 w-12 shrink-0 items-center rounded-full transition-colors duration-200 ${
                settings.noteReminderEnabled
                  ? 'bg-[#167854] dark:bg-[#22A06B]'
                  : isPhoneDark
                    ? 'bg-[#363B39]'
                    : 'bg-[#D6DCDC]'
              }`}
            >
              <span
                className={`inline-block h-5 w-5 rounded-full bg-white shadow-sm transition-transform duration-200 ${
                  settings.noteReminderEnabled ? 'translate-x-6' : 'translate-x-1'
                }`}
              />
            </button>
          </div>
          {settings.noteReminderEnabled && (
            <div className="mt-2.5 flex items-center justify-between text-xs">
              <span className={mutedText}>
                {t.reminderTime} · {t.reminderEveryDay}
              </span>
              <input
                type="time"
                aria-label={`${t.reminderNote} ${t.reminderTime}`}
                value={formatTimeValue(settings.noteReminderHour, settings.noteReminderMinute)}
                onChange={(e) => handleTimeChange('note', e.target.value)}
                className={`rounded-lg bg-transparent font-semibold tabular-nums outline-none ${primaryText}`}
              />
            </div>
          )}
        </div>

        {/* Permission Status Row (PRD §9 & MSG-12) */}
        <div className="px-4 py-3">
          {settings.notificationPermission === 'denied' ? (
            <div className="flex flex-col gap-2">
              <p className={`inline-flex items-center gap-1.5 text-xs font-medium ${destructiveText}`}>
                <BellOff className="h-3.5 w-3.5 shrink-0" />
                <span>{t.reminderPermDenied}</span>
              </p>
              <button
                type="button"
                onClick={() => {
                  onStoreChange(updateSettings(store, { notificationPermission: 'authorized' }));
                  onShowToast(t.reminderPermGranted, 'success');
                }}
                className={`inline-flex items-center gap-1 self-start text-xs font-semibold ${primaryText}`}
              >
                <span>{t.reminderOpenSettings}</span>
                <ExternalLink className="h-3 w-3" />
              </button>
            </div>
          ) : settings.notificationPermission === 'authorized' ? (
            <div className="flex items-center justify-between text-xs">
              <span className={`inline-flex items-center gap-1.5 font-medium ${primaryText}`}>
                <Bell className="h-3.5 w-3.5 shrink-0" />
                <span>{t.reminderPermGranted}</span>
              </span>
              <span className={`tabular-nums ${mutedText}`}>{scheduledCount} / 14d</span>
            </div>
          ) : (
            <p className={`text-xs ${mutedText}`}>{t.reminderPermNotAsked}</p>
          )}
        </div>
      </div>
      <p className={`mt-2 px-1 text-[11px] leading-relaxed ${mutedText}`}>{t.reminderFooter}</p>
    </div>
  );
}
