import React, { useMemo, useState } from 'react';
import { Check, CheckCircle2, CircleDashed, Flame, LayoutGrid } from 'lucide-react';
import {
  computeWidgetSnapshot,
  parseDateKey,
  type AppLanguage,
  type DailyStoreState,
  type VirtualClock,
} from '../../core/dailyEngine';
import { formatShortDate, formatWeekday, STRINGS } from '../../core/i18n';

type WidgetFamilyPreview = 'small' | 'medium';

interface HomeScreenWidgetPreviewProps {
  store: DailyStoreState;
  clock: VirtualClock;
  isDark: boolean;
  onWidgetTap: () => void;
}

function formatWeekdayShort(dateKey: string, language: AppLanguage): string {
  const parsed = parseDateKey(dateKey);
  if (!parsed) return '';
  const dow = new Date(Date.UTC(parsed.year, parsed.month - 1, parsed.day)).getUTCDay();
  if (language === 'en') {
    return ['S', 'M', 'T', 'W', 'T', 'F', 'S'][dow];
  }
  return ['CN', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'][dow];
}

export function HomeScreenWidgetPreview({
  store,
  clock,
  isDark,
  onWidgetTap,
}: HomeScreenWidgetPreviewProps) {
  const [family, setFamily] = useState<WidgetFamilyPreview>('medium');
  const snapshot = useMemo(() => computeWidgetSnapshot(store, clock), [store, clock]);

  const lang = snapshot.languageCode;
  const t = STRINGS[lang];
  const dayUnit = lang === 'en' ? (snapshot.currentStreak === 1 ? 'day' : 'days') : 'ngày';
  const statusText = snapshot.isCheckedInToday
    ? snapshot.todayCheckInTimeText
      ? `${t.checkedIn} · ${snapshot.todayCheckInTimeText}`
      : t.checkedIn
    : t.notCheckedIn;

  const wallpaperBg = isDark
    ? 'bg-gradient-to-br from-[#10201A] via-[#141A18] to-[#1A1D1C]'
    : 'bg-gradient-to-br from-[#DFEEE7] via-[#EBF2EE] to-[#F3F5F4]';

  const widgetSurface = isDark
    ? 'bg-[#1C1E1D] text-[#F2F5F4] ring-1 ring-white/10'
    : 'bg-white text-[#202927] ring-1 ring-black/6';

  const accentText = isDark ? 'text-[#22A06B]' : 'text-[#167854]';
  const accentBg = isDark ? 'bg-[#22A06B]' : 'bg-[#167854]';
  const accentSoftBg = isDark ? 'bg-[#16382B]' : 'bg-[#E7F3EE]';
  const flameText = isDark ? 'text-[#E09243]' : 'text-[#A65B16]';
  const mutedText = isDark ? 'text-[#9EABA7]' : 'text-[#5C6B67]';

  return (
    <section
      data-testid="home-screen-widget-section"
      className="rounded-2xl border border-[#E3E7E5] bg-white p-5 dark:border-[#2E3331] dark:bg-[#1C1E1D]"
    >
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex items-center gap-2">
          <LayoutGrid className="h-4 w-4 text-[#167854] dark:text-[#22A06B]" />
          <div>
            <h2 className="text-base font-semibold text-[#202927] dark:text-[#F2F5F4]">
              DailyWidgets — Home Screen Widget Preview
            </h2>
            <p className="mt-0.5 text-xs text-[#5C6B67] dark:text-[#9EABA7]">
              Live WidgetKit preview synced via App Group · taps deep-link to daily://today
            </p>
          </div>
        </div>

        <div
          role="group"
          aria-label="Widget family size"
          className="inline-flex rounded-lg bg-[#F6F7F6] p-1 dark:bg-[#141615]"
        >
          {(
            [
              { id: 'small' as const, label: 'Small' },
              { id: 'medium' as const, label: 'Medium' },
            ] as const
          ).map((item) => (
            <button
              key={item.id}
              type="button"
              data-testid={`widget-family-${item.id}`}
              onClick={() => setFamily(item.id)}
              className={`min-h-[30px] rounded-md px-2.5 py-1 text-xs font-semibold transition-colors ${
                family === item.id
                  ? 'bg-white text-[#167854] shadow-xs dark:bg-[#252827] dark:text-[#22A06B]'
                  : 'text-[#5C6B67] hover:text-[#202927] dark:text-[#9EABA7] dark:hover:text-[#F2F5F4]'
              }`}
            >
              {item.label}
            </button>
          ))}
        </div>
      </div>

      {/* Simulated iOS Home Screen Wallpaper Stage */}
      <div className={`mt-4 flex flex-col items-center justify-center rounded-2xl px-4 py-6 ${wallpaperBg}`}>
        <button
          type="button"
          data-testid="daily-widget-card"
          onClick={onWidgetTap}
          aria-label={`Daily widget: ${snapshot.currentStreak} ${dayUnit}, ${statusText}`}
          className={`text-left shadow-lg transition-transform hover:scale-[1.01] active:scale-[0.99] ${widgetSurface} ${
            family === 'small'
              ? 'flex h-[170px] w-[170px] flex-col justify-between rounded-[24px] p-4'
              : 'flex w-full max-w-[348px] flex-col justify-between rounded-[24px] p-4'
          }`}
        >
          {family === 'small' ? (
            <>
              <div className="flex items-center justify-between">
                <span className={`text-xs font-semibold ${mutedText}`}>Daily</span>
                {snapshot.isCheckedInToday ? (
                  <CheckCircle2 className={`h-4 w-4 ${accentText}`} />
                ) : (
                  <CircleDashed className={`h-4 w-4 ${mutedText}`} />
                )}
              </div>

              <div>
                <div className="flex items-baseline gap-1.5">
                  {snapshot.currentStreak > 0 && (
                    <Flame className={`h-4 w-4 shrink-0 self-center ${flameText}`} />
                  )}
                  <span
                    data-testid="widget-streak-count"
                    className="text-[34px] font-bold leading-none tracking-tight tabular-nums"
                  >
                    {snapshot.currentStreak}
                  </span>
                  <span className={`text-xs font-medium ${mutedText}`}>{dayUnit}</span>
                </div>
                <p className={`mt-1 text-[11px] font-medium ${mutedText}`}>
                  {t.statsCurrentStreak}
                </p>
              </div>

              <div
                data-testid="widget-today-status"
                className={`flex items-center gap-1.5 rounded-[10px] px-2.5 py-1.5 text-[11px] font-semibold ${
                  snapshot.isCheckedInToday
                    ? `${accentSoftBg} ${accentText}`
                    : isDark
                      ? 'bg-white/6 text-[#F2F5F4]'
                      : 'bg-black/5 text-[#202927]'
                }`}
              >
                <span
                  className={`h-1.5 w-1.5 shrink-0 rounded-full ${
                    snapshot.isCheckedInToday ? accentBg : 'bg-current opacity-45'
                  }`}
                />
                <span className="truncate">{statusText}</span>
              </div>
            </>
          ) : (
            <>
              <div className="flex items-start justify-between gap-3">
                <div className="min-w-0">
                  <p className={`text-[11px] font-semibold tabular-nums ${mutedText}`}>
                    {formatWeekday(snapshot.todayDateKey, lang)},{' '}
                    {formatShortDate(snapshot.todayDateKey, lang)}
                  </p>
                  <div
                    data-testid="widget-today-status"
                    className="mt-1 flex items-center gap-1.5"
                  >
                    {snapshot.isCheckedInToday ? (
                      <CheckCircle2 className={`h-4 w-4 shrink-0 ${accentText}`} />
                    ) : (
                      <CircleDashed className={`h-4 w-4 shrink-0 ${mutedText}`} />
                    )}
                    <span
                      className={`truncate text-sm font-semibold tabular-nums ${
                        snapshot.isCheckedInToday ? accentText : ''
                      }`}
                    >
                      {statusText}
                    </span>
                  </div>
                </div>

                <div className="shrink-0 text-right">
                  <div className="flex items-baseline justify-end gap-1">
                    {snapshot.currentStreak > 0 && (
                      <Flame className={`h-3.5 w-3.5 self-center ${flameText}`} />
                    )}
                    <span
                      data-testid="widget-streak-count"
                      className="text-2xl font-bold leading-none tabular-nums"
                    >
                      {snapshot.currentStreak}
                    </span>
                    <span className={`text-[11px] font-medium ${mutedText}`}>{dayUnit}</span>
                  </div>
                  <p className={`mt-1 text-[10px] font-medium tabular-nums ${mutedText}`}>
                    {t.widgetBestShort}: {snapshot.longestStreak}
                  </p>
                </div>
              </div>

              <div className="my-3 h-px bg-black/8 dark:bg-white/10" />

              <div>
                <div className="mb-2 flex items-center justify-between text-[11px]">
                  <span className={`font-medium ${mutedText}`}>{t.widgetLastSevenDays}</span>
                  {!snapshot.isCheckedInToday && (
                    <span className={`font-semibold ${accentText}`}>{t.widgetTapToCheckIn}</span>
                  )}
                </div>

                <div className="grid grid-cols-7 gap-1.5">
                  {snapshot.recentSevenDays.map((day) => (
                    <div
                      key={day.dateKey}
                      data-testid={day.isToday ? 'widget-dot-today' : undefined}
                      className="flex flex-col items-center gap-1"
                    >
                      {day.isCheckedIn ? (
                        <div
                          className={`flex h-6 w-6 items-center justify-center rounded-full text-white ${accentBg}`}
                        >
                          <Check className="h-3.5 w-3.5 stroke-[2.75]" />
                        </div>
                      ) : day.isToday ? (
                        <div
                          className={`h-6 w-6 rounded-full border-2 border-dashed ${
                            isDark ? 'border-[#22A06B]' : 'border-[#167854]'
                          }`}
                        />
                      ) : (
                        <div
                          className={`h-6 w-6 rounded-full ${
                            isDark ? 'bg-white/8' : 'bg-black/7'
                          }`}
                        />
                      )}
                      <span
                        className={`text-[10px] ${
                          day.isToday ? `font-bold ${accentText}` : `font-medium ${mutedText}`
                        }`}
                      >
                        {formatWeekdayShort(day.dateKey, lang)}
                      </span>
                    </div>
                  ))}
                </div>
              </div>
            </>
          )}
        </button>

        <span className={`mt-2.5 text-[11px] font-medium ${mutedText}`}>Daily</span>
      </div>
    </section>
  );
}
