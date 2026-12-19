import SwiftUI

/// Screen S02 – Monthly Calendar with Monday-first grid, independent check-in & note indicators,
/// summary card for selected date, and navigation to S04 Daily Detail.
struct CalendarTabView: View {
    private let repository: DailyRepositoryProtocol
    private let clock: ClockProviding
    private let localization: LocalizationService

    @State private var viewModel: CalendarViewModel
    @State private var detailDateKey: String?
    @State private var showSearch = false
    @State private var showMonthYearPicker = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    init(
        repository: DailyRepositoryProtocol,
        clock: ClockProviding,
        localization: LocalizationService
    ) {
        self.repository = repository
        self.clock = clock
        self.localization = localization
        self._viewModel = State(
            initialValue: CalendarViewModel(
                repository: repository,
                clock: clock,
                localization: localization
            )
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DailySpacing.md) {
                    CalendarStreakHeaderView(
                        summary: viewModel.streakSummary,
                        pulseToken: viewModel.streakPulseToken,
                        localization: localization
                    )
                    calendarGridCard
                    selectedDaySummaryCard
                }
                .padding(.horizontal, DailySpacing.screenHorizontal)
                .padding(.top, DailySpacing.sm)
                .padding(.bottom, DailySpacing.section)
            }
            .background(DailyColors.background.ignoresSafeArea())
            .navigationTitle(localization.string("calendar.title"))
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showSearch = true
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.body.weight(.medium))
                            .foregroundStyle(DailyColors.primary)
                    }
                    .accessibilityLabel(localization.string("search.title"))
                    .accessibilityIdentifier("calendar_search_button")

                    Button(localization.string("calendar.today_button")) {
                        withAnimation(reduceMotion ? nil : .snappy(duration: 0.22)) {
                            viewModel.jumpToToday()
                        }
                    }
                    .font(DailyTypography.subheadline.weight(.semibold))
                    .foregroundStyle(DailyColors.primary)
                    .accessibilityIdentifier("calendar_today_button")
                }
            }
            .navigationDestination(item: $detailDateKey) { dateKey in
                DailyDetailView(
                    dateKey: dateKey,
                    repository: repository,
                    clock: clock,
                    localization: localization
                )
            }
            .navigationDestination(isPresented: $showSearch) {
                NoteSearchView(
                    repository: repository,
                    clock: clock,
                    localization: localization
                )
            }
            .sheet(isPresented: $showMonthYearPicker) {
                MonthYearPickerSheet(
                    initialYear: viewModel.displayedYear,
                    initialMonth: viewModel.displayedMonth,
                    localization: localization
                ) { year, month in
                    viewModel.setDisplayedMonth(year: year, month: month)
                }
            }
            .onAppear {
                viewModel.reload()
            }
            .onChange(of: repository.dataRevision) { _, _ in
                withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.78)) {
                    viewModel.reload()
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    viewModel.reload()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                viewModel.reload()
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
                viewModel.reload()
            }
        }
    }

    private var calendarGridCard: some View {
        VStack(spacing: DailySpacing.md) {
            HStack {
                Button {
                    viewModel.navigateMonth(delta: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(DailyColors.textPrimary)
                        .frame(width: DailySpacing.minTouchTarget, height: DailySpacing.minTouchTarget)
                }
                .accessibilityLabel(localization.string("a11y.prev_month"))
                .accessibilityIdentifier("calendar_prev_month")

                Spacer()

                Button {
                    showMonthYearPicker = true
                } label: {
                    HStack(spacing: 4) {
                        Text(viewModel.monthTitle)
                            .font(DailyTypography.headline)
                            .foregroundStyle(DailyColors.textPrimary)
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(DailyColors.textSecondary)
                    }
                    .frame(minHeight: DailySpacing.minTouchTarget)
                }
                .accessibilityIdentifier("calendar_month_picker_trigger")

                Spacer()

                Button {
                    viewModel.navigateMonth(delta: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(DailyColors.textPrimary)
                        .frame(width: DailySpacing.minTouchTarget, height: DailySpacing.minTouchTarget)
                }
                .accessibilityLabel(localization.string("a11y.next_month"))
                .accessibilityIdentifier("calendar_next_month")
            }

            // Weekday header row (Monday first per PRD §4.2)
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(DailyDateFormatter.weekdaySymbolsMondayFirst(language: localization.language), id: \.self) { symbol in
                    Text(symbol)
                        .font(DailyTypography.caption.weight(.semibold))
                        .foregroundStyle(DailyColors.textSecondary)
                        .frame(maxWidth: .infinity)
                }
            }

            // Connected streak day cells (zero horizontal gap for seamless multi-day pills)
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(viewModel.gridCells.enumerated()), id: \.offset) { _, maybeKey in
                    if let key = maybeKey {
                        let snap = viewModel.monthSnapshots[key]
                        CalendarDayCell(
                            dateKey: key,
                            isToday: key == viewModel.todayKey,
                            isSelected: key == viewModel.selectedDateKey,
                            checkInState: viewModel.checkInState(for: key),
                            streakLayout: viewModel.streakLayout(for: key),
                            hasCommittedNote: snap?.hasCommittedNote ?? false,
                            localization: localization
                        ) {
                            viewModel.selectDate(key)
                        }
                    } else {
                        Color.clear
                            .frame(height: DailySpacing.minTouchTarget)
                    }
                }
            }
            .animation(
                reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.78),
                value: viewModel.checkedInDateKeys
            )

            Divider()
                .overlay(DailyColors.border)

            // Legend (Connected Streak, Missed, Note)
            HStack(spacing: 16) {
                HStack(spacing: 6) {
                    Capsule()
                        .fill(DailyColors.primary)
                        .frame(width: 20, height: 10)
                    Text(localization.string("calendar.legend_streak"))
                        .font(DailyTypography.caption)
                        .foregroundStyle(DailyColors.textSecondary)
                }

                HStack(spacing: 6) {
                    Circle()
                        .strokeBorder(
                            DailyColors.noteAccent.opacity(0.65),
                            style: StrokeStyle(lineWidth: 1.25, dash: [2.5, 2])
                        )
                        .frame(width: 11, height: 11)
                    Text(localization.string("calendar.legend_missed"))
                        .font(DailyTypography.caption)
                        .foregroundStyle(DailyColors.textSecondary)
                }

                HStack(spacing: 6) {
                    Circle()
                        .fill(DailyColors.noteAccent)
                        .frame(width: 7, height: 7)
                    Text(localization.string("calendar.legend_note"))
                        .font(DailyTypography.caption)
                        .foregroundStyle(DailyColors.textSecondary)
                }

                Spacer()
            }
        }
        .dailyCard(padding: 16)
    }

    private var selectedDaySummaryCard: some View {
        let snap = viewModel.selectedSnapshot
        return VStack(alignment: .leading, spacing: 10) {
            Text(DailyDateFormatter.formattedShortDate(
                dateKey: viewModel.selectedDateKey,
                language: localization.language
            ))
            .font(DailyTypography.headline.monospacedDigit())
            .foregroundStyle(DailyColors.textPrimary)

            Text(statusSummaryText(for: viewModel.selectedCheckInState))
                .font(DailyTypography.subheadline.monospacedDigit())
                .foregroundStyle(statusSummaryColor(for: viewModel.selectedCheckInState))

            if snap.hasCommittedNote {
                if let title = snap.noteTitle, !title.isBlank {
                    Text(title)
                        .font(DailyTypography.subheadline.weight(.medium))
                        .foregroundStyle(DailyColors.textPrimary)
                        .lineLimit(1)
                }
                if let content = snap.noteContent {
                    Text(content)
                        .font(DailyTypography.footnote)
                        .foregroundStyle(DailyColors.textSecondary)
                        .lineLimit(2)
                }
            } else if snap.hasDraft {
                Text(localization.string("today.note_draft_banner"))
                    .font(DailyTypography.footnote)
                    .foregroundStyle(DailyColors.noteAccent)
            }

            Button {
                detailDateKey = viewModel.selectedDateKey
            } label: {
                HStack(spacing: 4) {
                    Text(localization.string("calendar.view_detail"))
                        .font(DailyTypography.subheadline.weight(.semibold))
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(DailyColors.primary)
                .frame(minHeight: DailySpacing.minTouchTarget)
            }
            .accessibilityIdentifier("calendar_view_detail_button")
        }
        .dailyCard(padding: 18)
    }

    private func statusSummaryText(for state: DayCheckInState) -> String {
        switch state {
        case let .checkedIn(at, tzId):
            let time = DailyDateFormatter.formattedTime(at, timeZoneIdentifier: tzId, language: localization.language)
            return "\(localization.string("today.checked_in")) · \(time)"
        case .pendingToday:
            return localization.string("today.not_checked_in")
        case .missed:
            return localization.string("detail.status_missed")
        case .beforeTracking:
            return localization.string("detail.status_before_tracking")
        case .future:
            return localization.string("detail.status_future")
        case .clockBeforeTrackingStart:
            return localization.string("today.clock_locked_title")
        }
    }

    private func statusSummaryColor(for state: DayCheckInState) -> Color {
        switch state {
        case .checkedIn: return DailyColors.primary
        case .missed, .clockBeforeTrackingStart: return DailyColors.noteAccent
        default: return DailyColors.textSecondary
        }
    }
}

#Preview("Calendar Tab") {
    let container = AppContainer.preview
    CalendarTabView(
        repository: container.repository!,
        clock: container.clock,
        localization: container.localization
    )
}
