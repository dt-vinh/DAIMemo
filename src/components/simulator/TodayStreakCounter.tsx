import React from 'react';
import { Flame, Sparkles } from 'lucide-react';
import type { AppLanguage } from '../../core/dailyEngine';
import { STRINGS } from '../../core/i18n';

interface TodayStreakBadgeProps {
  streak: number;
  isCheckedInToday: boolean;
  isDark: boolean;
  lang: AppLanguage;
  pulseSeq: number;
  milestoneSeq: number;
  celebratedMilestone: number | null;
}

export function TodayStreakBadge({
  streak,
  isCheckedInToday,
  isDark,
  lang,
  pulseSeq,
  milestoneSeq,
  celebratedMilestone,
}: TodayStreakBadgeProps) {
  const t = STRINGS[lang];
  const isActive = streak > 0;
  const isMilestoneActive = celebratedMilestone !== null;
  const unitLabel =
    lang === 'en' && streak === 1 ? (t.todayStreakDaySingular ?? 'day') : t.todayStreakDays;

  const badgeSurface = isMilestoneActive
    ? isDark
      ? 'bg-[#2B2416] border-[#D97706]/60 shadow-[0_4px_18px_rgba(217,119,6,0.22)]'
      : 'bg-[#FFF9EE] border-[#D97706]/45 shadow-[0_4px_18px_rgba(22,120,84,0.16)]'
    : isCheckedInToday && isActive
      ? isDark
        ? 'bg-[#16382B] border-[#22A06B]/35'
        : 'bg-[#E7F3EE] border-[#167854]/25'
      : isDark
        ? 'bg-[#1C1E1D] border-[#2E3331]'
        : 'bg-white border-[#E3E7E5]';

  const countColor = isMilestoneActive
    ? isDark
      ? 'text-[#FBBF24]'
      : 'text-[#B45309]'
    : isCheckedInToday && isActive
      ? isDark
        ? 'text-[#22A06B]'
        : 'text-[#167854]'
      : isDark
        ? 'text-[#F2F5F4]'
        : 'text-[#202927]';

  const flameColor = isActive
    ? isCheckedInToday || isMilestoneActive
      ? isDark
        ? 'text-[#F59E0B]'
        : 'text-[#D97706]'
      : isDark
        ? 'text-[#22A06B]'
        : 'text-[#167854]'
    : isDark
      ? 'text-[#6A7673]'
      : 'text-[#8A9894]';

  const ringColorClass = isMilestoneActive
    ? 'border-[#D97706]/70'
    : isDark
      ? 'border-[#22A06B]/60'
      : 'border-[#167854]/55';

  const pulseAnimClass =
    milestoneSeq > 0 && isMilestoneActive
      ? 'daily-streak-milestone-pulse'
      : pulseSeq > 0
        ? 'daily-streak-pulse'
        : '';

  const animKey = isMilestoneActive ? `m-${milestoneSeq}` : `p-${pulseSeq}`;

  return (
    <div
      data-testid="today-streak-container"
      data-streak={streak}
      data-pulse-seq={pulseSeq}
      data-milestone-seq={milestoneSeq}
      data-milestone-active={isMilestoneActive ? 'true' : 'false'}
      className="flex shrink-0 flex-col items-end gap-1.5 pt-1"
    >
      <div
        key={animKey}
        data-testid="today-streak-badge"
        aria-label={`${t.statsCurrentStreak}: ${streak} ${unitLabel}`}
        className={`relative inline-flex items-center gap-1.5 rounded-full border px-3 py-1.5 transition-colors duration-200 ${badgeSurface} ${pulseAnimClass}`}
      >
        {/* Subtle radial pulse ring(s) */}
        {(pulseSeq > 0 || isMilestoneActive) && (
          <span
            key={`ring-1-${animKey}`}
            aria-hidden="true"
            className={`daily-streak-ring pointer-events-none absolute inset-0 rounded-full border-2 ${ringColorClass}`}
          />
        )}
        {isMilestoneActive && (
          <span
            key={`ring-2-${milestoneSeq}`}
            aria-hidden="true"
            className="daily-streak-ring-delayed pointer-events-none absolute inset-0 rounded-full border border-[#22A06B]/55"
          />
        )}

        <Flame
          className={`h-3.5 w-3.5 shrink-0 ${flameColor} ${isActive ? 'fill-current' : ''}`}
          aria-hidden="true"
        />
        <span className="inline-flex items-baseline gap-1 tabular-nums leading-none">
          <span
            key={`num-${streak}`}
            data-testid="today-streak-count"
            className={`daily-streak-num-pop text-[16px] font-bold tracking-tight ${countColor}`}
          >
            {streak}
          </span>
          <span
            className={`text-[11px] font-semibold ${
              isDark ? 'text-[#9EABA7]' : 'text-[#5C6B67]'
            }`}
          >
            {unitLabel}
          </span>
        </span>
      </div>

      {isMilestoneActive && celebratedMilestone !== null && (
        <div
          key={`badge-${milestoneSeq}`}
          data-testid="today-milestone-badge"
          className={`daily-milestone-pill inline-flex items-center gap-1 rounded-full px-2.5 py-0.5 text-[10px] font-semibold ${
            isDark
              ? 'bg-[#352516] text-[#F59E0B]'
              : 'bg-[#FDF3E7] text-[#A65B16]'
          }`}
        >
          <Sparkles className="h-3 w-3 shrink-0" aria-hidden="true" />
          <span>
            {lang === 'vi'
              ? `${t.todayMilestoneBadge} ${celebratedMilestone} ${t.todayStreakDays}`
              : `${celebratedMilestone}-${t.todayStreakDaySingular ?? 'day'} ${t.todayMilestoneBadge.toLowerCase()}`}
          </span>
        </div>
      )}
    </div>
  );
}

interface ConfettiPieceSpec {
  id: number;
  color: string;
  width: number;
  height: number;
  isCircle: boolean;
  peakX: number;
  peakY: number;
  endX: number;
  endY: number;
  midRot: number;
  endRot: number;
  delayMs: number;
  durationMs: number;
}

const CONFETTI_PALETTE = [
  '#167854', // Daily emerald
  '#22A06B', // Bright mint
  '#D97706', // Warm amber
  '#F59E0B', // Soft gold
  '#6EE7B7', // Sage mint
  '#E06D53', // Subtle coral
];

// Deterministic 28-piece burst radiating gracefully from the Today streak badge
const CONFETTI_PIECES: ConfettiPieceSpec[] = Array.from({ length: 28 }, (_, i) => {
  const spread = -1 + (i / 27) * 2; // -1 (left) .. +1 (right)
  const peakX = Math.round(spread * (78 + ((i * 29) % 78)) - 42);
  const peakY = Math.round(-28 - ((i * 19) % 46));
  const endX = Math.round(peakX * 1.45 + (((i * 17) % 36) - 18));
  const endY = Math.round(155 + ((i * 31) % 140));
  const dir = i % 2 === 0 ? 1 : -1;
  const midRot = dir * (95 + ((i * 23) % 90));
  const endRot = dir * (280 + ((i * 41) % 220));
  const isCircle = i % 4 === 0;

  return {
    id: i,
    color: CONFETTI_PALETTE[i % CONFETTI_PALETTE.length],
    width: isCircle ? 7 : 6 + (i % 3),
    height: isCircle ? 7 : 10 + ((i * 2) % 4),
    isCircle,
    peakX,
    peakY,
    endX,
    endY,
    midRot,
    endRot,
    delayMs: (i % 5) * 24,
    durationMs: 1700 + (i % 5) * 85,
  };
});

interface StreakConfettiOverlayProps {
  active: boolean;
  burstKey: number;
}

export function StreakConfettiOverlay({ active, burstKey }: StreakConfettiOverlayProps) {
  if (!active || burstKey <= 0) return null;

  return (
    <div
      key={burstKey}
      data-testid="streak-confetti-overlay"
      aria-hidden="true"
      className="pointer-events-none absolute inset-0 z-20 overflow-hidden"
    >
      <div className="relative h-full w-full">
        {CONFETTI_PIECES.map((p) => (
          <span
            key={p.id}
            className="daily-confetti-piece absolute"
            style={
              {
                right: '56px',
                top: '148px',
                width: `${p.width}px`,
                height: `${p.height}px`,
                borderRadius: p.isCircle ? '9999px' : '2px',
                backgroundColor: p.color,
                '--cx-peak': `${p.peakX}px`,
                '--cy-peak': `${p.peakY}px`,
                '--cx-end': `${p.endX}px`,
                '--cy-end': `${p.endY}px`,
                '--cr-mid': `${p.midRot}deg`,
                '--cr-end': `${p.endRot}deg`,
                '--c-delay': `${p.delayMs}ms`,
                '--c-dur': `${p.durationMs}ms`,
              } as React.CSSProperties
            }
          />
        ))}
      </div>
    </div>
  );
}
