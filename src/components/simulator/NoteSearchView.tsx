import React, { useMemo, useState } from 'react';
import { AlertTriangle, ChevronLeft, ChevronRight, Search, SlidersHorizontal, X } from 'lucide-react';
import {
  DailyDomainError,
  searchNotes,
  type AppLanguage,
  type DailyStoreState,
} from '../../core/dailyEngine';
import { formatShortDate, STRINGS } from '../../core/i18n';

interface NoteSearchViewProps {
  store: DailyStoreState;
  lang: AppLanguage;
  isPhoneDark: boolean;
  onBack: () => void;
  onOpenDetail: (dateKey: string) => void;
}

export function NoteSearchView({
  store,
  lang,
  isPhoneDark,
  onBack,
  onOpenDetail,
}: NoteSearchViewProps) {
  const t = STRINGS[lang];
  const [query, setQuery] = useState('');
  const [showDateFilter, setShowDateFilter] = useState(false);
  const [fromDateKey, setFromDateKey] = useState('');
  const [toDateKey, setToDateKey] = useState('');

  const searchOutcome = useMemo(() => {
    try {
      const items = searchNotes(store, {
        query,
        fromDateKey: showDateFilter ? fromDateKey : null,
        toDateKey: showDateFilter ? toDateKey : null,
      });
      return { items, error: null as string | null };
    } catch (err) {
      if (err instanceof DailyDomainError && err.code === 'INVALID_DATE_RANGE') {
        return { items: [], error: t.searchInvalidRange };
      }
      return { items: [], error: t.saveErrorRetry };
    }
  }, [store, query, showDateFilter, fromDateKey, toDateKey, t.searchInvalidRange, t.saveErrorRetry]);

  const cardSurface = isPhoneDark
    ? 'bg-[#1C1E1D] border border-[#2E3331]'
    : 'bg-white border border-[#E3E7E5]';
  const mutedText = isPhoneDark ? 'text-[#9EABA7]' : 'text-[#5C6B67]';
  const primaryText = isPhoneDark ? 'text-[#22A06B]' : 'text-[#167854]';
  const destructiveText = isPhoneDark ? 'text-[#E56B6B]' : 'text-[#A63636]';

  return (
    <div className="daily-screen-enter flex flex-col gap-4">
      <div className="flex items-center justify-between">
        <button
          type="button"
          onClick={onBack}
          className={`flex min-h-[44px] items-center gap-1 text-sm font-medium ${primaryText}`}
        >
          <ChevronLeft className="h-4 w-4" />
          <span>{t.calendarTitle}</span>
        </button>

        <button
          type="button"
          onClick={() => setShowDateFilter((prev) => !prev)}
          className={`inline-flex min-h-[44px] items-center gap-1.5 text-xs font-semibold ${
            showDateFilter ? primaryText : mutedText
          }`}
        >
          <SlidersHorizontal className="h-3.5 w-3.5" />
          <span>{t.searchFilterToggle}</span>
        </button>
      </div>

      <h2 className="text-[28px] font-bold tracking-tight leading-tight">{t.searchTitle}</h2>

      {/* Search Input */}
      <div className={`flex items-center gap-2 rounded-[14px] px-3.5 py-2.5 ${cardSurface}`}>
        <Search className={`h-4 w-4 shrink-0 ${mutedText}`} />
        <input
          id="sim-search-input"
          type="text"
          aria-label={t.searchTitle}
          value={query}
          onChange={(e) => setQuery(e.target.value)}
          placeholder={t.searchPlaceholder}
          className="w-full bg-transparent text-sm outline-none placeholder:opacity-55"
        />
        {query.length > 0 && (
          <button
            type="button"
            aria-label="Clear search"
            onClick={() => setQuery('')}
            className={`rounded-full p-1 ${mutedText} hover:opacity-100`}
          >
            <X className="h-3.5 w-3.5" />
          </button>
        )}
      </div>

      {/* Date Range Filter Row (PRD §8 & §13.2) */}
      {showDateFilter ? (
        <div className={`rounded-[14px] p-3.5 ${cardSurface}`}>
          <div className="grid grid-cols-2 gap-2.5">
            <label className="flex flex-col gap-1 text-[11px]">
              <span className={mutedText}>{t.searchFromDate}</span>
              <input
                type="date"
                aria-label={t.searchFromDate}
                value={fromDateKey}
                onChange={(e) => setFromDateKey(e.target.value)}
                className={`min-h-[38px] rounded-lg border px-2 text-xs tabular-nums outline-none ${
                  isPhoneDark
                    ? 'border-[#2E3331] bg-[#141615] text-white'
                    : 'border-[#E3E7E5] bg-[#F6F7F6] text-[#202927]'
                }`}
              />
            </label>
            <label className="flex flex-col gap-1 text-[11px]">
              <span className={mutedText}>{t.searchToDate}</span>
              <input
                type="date"
                aria-label={t.searchToDate}
                value={toDateKey}
                onChange={(e) => setToDateKey(e.target.value)}
                className={`min-h-[38px] rounded-lg border px-2 text-xs tabular-nums outline-none ${
                  isPhoneDark
                    ? 'border-[#2E3331] bg-[#141615] text-white'
                    : 'border-[#E3E7E5] bg-[#F6F7F6] text-[#202927]'
                }`}
              />
            </label>
          </div>
          {(fromDateKey || toDateKey) && (
            <button
              type="button"
              onClick={() => {
                setFromDateKey('');
                setToDateKey('');
              }}
              className={`mt-2 text-xs font-semibold ${primaryText}`}
            >
              {t.searchClearFilter}
            </button>
          )}
        </div>
      ) : (
        <p className={`text-xs font-medium ${primaryText}`}>{t.searchDateRangeAll}</p>
      )}

      {/* Results or Validation Error */}
      {searchOutcome.error ? (
        <div
          role="alert"
          className={`flex items-start gap-2 rounded-[14px] border p-3.5 text-xs font-medium ${
            isPhoneDark
              ? 'border-[#E56B6B]/25 bg-[#3A1D1D] text-[#E56B6B]'
              : 'border-[#A63636]/25 bg-[#FDECEC] text-[#A63636]'
          }`}
        >
          <AlertTriangle className={`mt-0.5 h-4 w-4 shrink-0 ${destructiveText}`} />
          <span>{searchOutcome.error}</span>
        </div>
      ) : (
        <>
          <p className={`text-xs tabular-nums ${mutedText}`}>
            {searchOutcome.items.length} {t.searchResultCount}
          </p>

          {searchOutcome.items.length === 0 ? (
            <div className={`rounded-[16px] p-6 text-center ${cardSurface}`}>
              <Search className={`mx-auto h-7 w-7 opacity-45 ${mutedText}`} />
              <p className="mt-2.5 text-sm font-semibold">{t.searchEmptyTitle}</p>
              <p className={`mt-1 text-xs leading-relaxed ${mutedText}`}>
                {t.searchEmptySubtitle}
              </p>
            </div>
          ) : (
            <div className="flex flex-col gap-2.5">
              {searchOutcome.items.map((rec) => (
                <button
                  key={rec.dateKey}
                  type="button"
                  onClick={() => onOpenDetail(rec.dateKey)}
                  className={`w-full rounded-[16px] p-4 text-left transition-transform active:scale-[0.99] ${cardSurface}`}
                >
                  <div className="flex items-center justify-between gap-2">
                    <span className={`text-[11px] font-semibold tabular-nums ${primaryText}`}>
                      {formatShortDate(rec.dateKey, lang)}
                    </span>
                    <ChevronRight className={`h-3.5 w-3.5 ${mutedText}`} />
                  </div>
                  {rec.noteTitle && (
                    <p className="mt-1 truncate text-sm font-semibold">{rec.noteTitle}</p>
                  )}
                  <p className={`mt-0.5 line-clamp-2 whitespace-pre-wrap text-xs leading-relaxed ${mutedText}`}>
                    {rec.noteContent}
                  </p>
                </button>
              ))}
            </div>
          )}
        </>
      )}
    </div>
  );
}
