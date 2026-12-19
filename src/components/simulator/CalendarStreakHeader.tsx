import React from 'react';
import { CheckCircle2, Flame } from 'lucide-react';
import type { AppLanguage, CalendarStreakSummary } from '../../core/dailyEngine';
import { STRINGS } from '../../core/i18n';

interface CalendarStreakHeaderProps {
  summary: CalendarStreakSummary;
  pulseSeq: number;
  language: AppLanguage;
  cardSurface: string;
  mutedText: string;
  primaryText: string;
}

/**
 * Prominent streak summary header displayed above the Calendar grid.
 * Mirrors CalendarStreakHeaderView.swift with a flame icon, current streak headline,
 * ongoing-day reassurance subtitle, and 3-column metrics (Current, Best, Total).
 */
export function CalendarStreakHeader({
  summary,
  pulseSeq,
  language,
  cardSurface,
  mutedText,
  primaryText,
}: CalendarStreakHeaderProps) {
  const t = STRINGS[language];
  const hasActiveStreak = summary.currentStreak > 0;

  const headline = t.calendarStreakHeadline.replace('{n}', String(summary.currentStreak));
  const subtitle = summary.isCheckedInToday
    ? t.calendarStreakDoneToday
    : hasActiveStreak
      ? t.calendarStreakOngoingHint.replace('{n}', String(summary.currentStreak + 1))
      : t.calendarStreakStartHint;

  return (
    <div
      data-testid="calendar-streak-header"
      className={`rounded-[16px] p-4 ${cardSurface}`}
    >
      {/* Hero streak row */}
      <div className="flex items-center gap-3">
        <div
          key={`flame-${pulseSeq}`}
          aria-hidden="true"
          className={`flex h-11 w-11 shrink-0 items-center justify-center rounded-full transition-colors ${
            hasActiveStreak
              ? 'bg-gradient-to-br from-[#FF9E24] to-[#EF5A21] text-white shadow-[0_4px_14px_rgba(239,90,33,0.32)]'
              : 'bg-[#F1F4F2] text-[#5C6B67]/60 dark:bg-[#252827] dark:text-[#9EABA7]/60'
          } ${pulseSeq > 0 ? 'daily-streak-pulse' : ''}`}
        >
          <Flame className="h-5 w-5 fill-current" />
        </div>

        <div className="min-w-0 flex-1">
          <p
            key={`headline-${summary.currentStreak}-${pulseSeq}`}
            data-testid="calendar-streak-headline"
            className={`text-[20px] font-bold tracking-tight leading-tight tabular-nums ${
              pulseSeq > 0 ? 'daily-streak-num-pop' : ''
            }`}
          >
            {headline}
          </p>
          <p
            className={`mt-0.5 text-[11px] leading-snug ${
              summary.isCheckedInToday ? primaryText : mutedText
            }`}
          >
            {subtitle}
          </p>
        </div>

        {summary.isCheckedInToday && (
          <CheckCircle2
            aria-hidden="true"
            className={`h-5 w-5 shrink-0 ${primaryText}`}
          />
        )}
      </div>

      {/* 3-column summary metrics: Current Streak, Longest Streak, Total Check-ins */}
      <div className="mt-3.5 grid grid-cols-3 divide-x divide-black/8 border-t border-black/8 pt-3 dark:divide-white/10 dark:border-white/10">
        <div className="flex flex-col items-center px-1 text-center">
          <span
            data-testid="calendar-metric-current"
            className={`text-base font-bold tabular-nums ${
              hasActiveStreak ? 'text-[#E8661E] dark:text-[#FF8D42]' : ''
            }`}
          >
            {summary.currentStreak}
          </span>
          <span className={`mt-0.5 truncate text-[10px] font-medium ${mutedText}`}>
            {t.statsCurrentStreak}
          </span>
        </div>

        <div className="flex flex-col items-center px-1 text-center">
          <span
            data-testid="calendar-metric-longest"
            className={`text-base font-bold tabular-nums ${primaryText}`}
          >
            {summary.longestStreak}
          </span>
          <span className={`mt-0.5 truncate text-[10px] font-medium ${mutedText}`}>
            {t.statsLongestStreak}
          </span>
        </div>

        <div className="flex flex-col items-center px-1 text-center">
          <span
            data-testid="calendar-metric-total"
            className="text-base font-bold tabular-nums"
          >
            {summary.totalCheckedInDays}
          </span>
          <span className={`mt-0.5 truncate text-[10px] font-medium ${mutedText}`}>
            {t.calendarTotalCheckins}
          </span>
        </div>
      </div>
    </div>
  );
}
