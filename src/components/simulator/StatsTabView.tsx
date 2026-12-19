import React, { useMemo, useState } from 'react';
import { ChevronLeft, ChevronRight } from 'lucide-react';
import {
  computeStatistics,
  getDateKey,
  parseDateKey,
  type AppLanguage,
  type DailyStoreState,
  type StatsPeriod,
  type VirtualClock,
} from '../../core/dailyEngine';
import { formatMonthYear, STRINGS } from '../../core/i18n';

interface StatsTabViewProps {
  store: DailyStoreState;
  clock: VirtualClock;
  lang: AppLanguage;
  isPhoneDark: boolean;
}

type SegmentKind = 'month' | 'year' | 'all';

export function StatsTabView({ store, clock, lang, isPhoneDark }: StatsTabViewProps) {
  const t = STRINGS[lang];
  const todayKey = useMemo(() => getDateKey(clock.nowMs, clock.timeZone), [clock.nowMs, clock.timeZone]);
  const todayParts = parseDateKey(todayKey) ?? { year: 2026, month: 12, day: 19 };

  const [segment, setSegment] = useState<SegmentKind>('month');
  const [year, setYear] = useState<number>(todayParts.year);
  const [month, setMonth] = useState<number>(todayParts.month);

  const period: StatsPeriod = useMemo(() => {
    if (segment === 'month') return { kind: 'month', year, month };
    if (segment === 'year') return { kind: 'year', year };
    return { kind: 'all' };
  }, [segment, year, month]);

  const stats = useMemo(
    () => computeStatistics(store, period, clock),
    [store, period, clock]
  );

  const canGoForward =
    segment === 'month'
      ? year < todayParts.year || (year === todayParts.year && month < todayParts.month)
      : segment === 'year'
        ? year < todayParts.year
        : false;

  const navigate = (delta: number) => {
    if (segment === 'month') {
      let m = month + delta;
      let y = year;
      while (m > 12) {
        m -= 12;
        y += 1;
      }
      while (m < 1) {
        m += 12;
        y -= 1;
      }
      setYear(y);
      setMonth(m);
    } else if (segment === 'year') {
      setYear((prev) => prev + delta);
    }
  };

  const cardSurface = isPhoneDark
    ? 'bg-[#1C1E1D] border border-[#2E3331]'
    : 'bg-white border border-[#E3E7E5]';
  const mutedText = isPhoneDark ? 'text-[#9EABA7]' : 'text-[#5C6B67]';
  const primaryText = isPhoneDark ? 'text-[#22A06B]' : 'text-[#167854]';
  const primaryBar = isPhoneDark ? 'bg-[#22A06B]' : 'bg-[#167854]';
  const primaryTrack = isPhoneDark ? 'bg-[#16382B]' : 'bg-[#E7F3EE]';
  const noteText = isPhoneDark ? 'text-[#E09243]' : 'text-[#A65B16]';

  const rateWidthPercent = Math.min(Math.max(stats.ratePercent ?? 0, 0), 100);
  const periodLabel =
    segment === 'month'
      ? formatMonthYear(year, month, lang)
      : segment === 'year'
        ? String(year)
        : t.statsAllTimeLabel;

  return (
    <div className="daily-screen-enter flex flex-col gap-4">
      <h1 className="text-[32px] font-bold tracking-tight leading-tight">{t.statsTitle}</h1>

      {/* Period Segmented Control (PRD §8) */}
      <div
        role="tablist"
        aria-label={t.statsTitle}
        className={`grid grid-cols-3 gap-1 rounded-[12px] p-1 ${
          isPhoneDark ? 'bg-[#1C1E1D] border border-[#2E3331]' : 'bg-[#E9EEEC]'
        }`}
      >
        {(
          [
            { id: 'month' as SegmentKind, label: t.statsPeriodMonth },
            { id: 'year' as SegmentKind, label: t.statsPeriodYear },
            { id: 'all' as SegmentKind, label: t.statsPeriodAll },
          ] as const
        ).map((item) => {
          const active = segment === item.id;
          return (
            <button
              key={item.id}
              type="button"
              role="tab"
              aria-selected={active}
              onClick={() => setSegment(item.id)}
              className={`min-h-[36px] rounded-[9px] text-xs font-semibold transition-all duration-150 ${
                active
                  ? isPhoneDark
                    ? 'bg-[#22A06B] text-white shadow-sm'
                    : 'bg-white text-[#167854] shadow-sm'
                  : mutedText
              }`}
            >
              {item.label}
            </button>
          );
        })}
      </div>

      {/* Period Header & Prev/Next Controls */}
      <div className="flex items-center justify-between">
        <span className="text-sm font-semibold tabular-nums">{periodLabel}</span>
        {segment !== 'all' && (
          <div className="flex items-center gap-1">
            <button
              type="button"
              aria-label="Previous period"
              onClick={() => navigate(-1)}
              className="flex h-9 w-9 items-center justify-center rounded-lg hover:bg-black/5 dark:hover:bg-white/5"
            >
              <ChevronLeft className="h-4 w-4" />
            </button>
            <button
              type="button"
              aria-label="Next period"
              disabled={!canGoForward}
              onClick={() => navigate(1)}
              className="flex h-9 w-9 items-center justify-center rounded-lg hover:bg-black/5 disabled:opacity-30 dark:hover:bg-white/5"
            >
              <ChevronRight className="h-4 w-4" />
            </button>
          </div>
        )}
      </div>

      {/* Attendance Rate Card */}
      <div className={`rounded-[16px] p-4 ${cardSurface}`}>
        <p className={`text-xs font-medium ${mutedText}`}>{t.statsRateLabel}</p>
        <div className="mt-1.5 flex items-baseline justify-between gap-2">
          <span
            data-testid="stats-rate-value"
            className={`text-[30px] font-bold tracking-tight tabular-nums ${primaryText}`}
          >
            {stats.rateDisplay}
          </span>
          <span className={`text-xs font-medium tabular-nums ${mutedText}`}>
            {stats.checkedInDays} / {stats.requiredDays} {t.statsDaysUnit}
          </span>
        </div>

        <div className={`mt-3 h-2 w-full overflow-hidden rounded-full ${primaryTrack}`}>
          <div
            className={`h-full rounded-full transition-all duration-300 ease-out ${primaryBar}`}
            style={{ width: `${rateWidthPercent}%` }}
          />
        </div>

        {stats.requiredDays === 0 && (
          <p className={`mt-2.5 text-[11px] ${mutedText}`}>{t.statsNoRequiredDays}</p>
        )}
      </div>

      {/* 2x2 Metrics Grid: Checked-in, Missed, Current Streak, Best Streak */}
      <div className="grid grid-cols-2 gap-3">
        <div className={`rounded-[16px] p-4 ${cardSurface}`}>
          <p className={`text-xs ${mutedText}`}>{t.statsCheckedIn}</p>
          <p
            data-testid="stats-checked-count"
            className={`mt-1.5 text-2xl font-bold tabular-nums ${primaryText}`}
          >
            {stats.checkedInDays}
          </p>
        </div>

        <div className={`rounded-[16px] p-4 ${cardSurface}`}>
          <p className={`text-xs ${mutedText}`}>{t.statsMissed}</p>
          <p
            data-testid="stats-missed-count"
            className={`mt-1.5 text-2xl font-bold tabular-nums ${
              stats.missedDays > 0 ? noteText : ''
            }`}
          >
            {stats.missedDays}
          </p>
        </div>

        <div className={`rounded-[16px] p-4 ${cardSurface}`}>
          <p className={`text-xs ${mutedText}`}>{t.statsCurrentStreak}</p>
          <p
            data-testid="stats-current-streak"
            className={`mt-1.5 text-xl font-bold tabular-nums ${primaryText}`}
          >
            {stats.currentStreak} {t.statsDaysUnit}
          </p>
        </div>

        <div className={`rounded-[16px] p-4 ${cardSurface}`}>
          <p className={`text-xs ${mutedText}`}>{t.statsLongestStreak}</p>
          <p
            data-testid="stats-longest-streak"
            className="mt-1.5 text-xl font-bold tabular-nums"
          >
            {stats.longestStreak} {t.statsDaysUnit}
          </p>
        </div>
      </div>

      {/* Days with Notes Card (PRD §8 & §13.1) */}
      <div className={`flex items-center justify-between rounded-[16px] px-4 py-3.5 ${cardSurface}`}>
        <span className="text-sm font-semibold">{t.statsDaysWithNotes}</span>
        <span
          data-testid="stats-notes-count"
          className={`text-lg font-bold tabular-nums ${noteText}`}
        >
          {stats.daysWithNotes}
        </span>
      </div>
    </div>
  );
}
