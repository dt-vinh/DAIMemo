import SwiftUI

/// Screen S05 – V1.1 Statistics tab matching PRD §8 & §13.1.
/// Displays Month / Year / All-time period filter, check-in rate, checked-in/missed totals,
/// all-time current & longest streaks, and days with committed notes.
struct StatisticsView: View {
    private let repository: DailyRepositoryProtocol
    private let clock: ClockProviding
    private let localization: LocalizationService

    @State private var viewModel: StatisticsViewModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        repository: DailyRepositoryProtocol,
        clock: ClockProviding,
        localization: LocalizationService
    ) {
        self.repository = repository
        self.clock = clock
        self.localization = localization
        self._viewModel = State(
            initialValue: StatisticsViewModel(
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
                    periodPicker
                    periodHeaderRow
                    rateCard
                    metricGrid
                    notesSummaryCard
                }
                .padding(.horizontal, DailySpacing.screenHorizontal)
                .padding(.top, DailySpacing.sm)
                .padding(.bottom, DailySpacing.section)
            }
            .background(DailyColors.background.ignoresSafeArea())
            .navigationTitle(localization.string("stats.title"))
            .onAppear {
                viewModel.reload()
            }
            .onChange(of: repository.dataRevision) { _, _ in
                viewModel.reload()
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

    private var periodPicker: some View {
        Picker(localization.string("stats.title"), selection: $viewModel.selectedSegment) {
            Text(localization.string("stats.period_month")).tag(StatisticsPeriodSegment.month)
            Text(localization.string("stats.period_year")).tag(StatisticsPeriodSegment.year)
            Text(localization.string("stats.period_all")).tag(StatisticsPeriodSegment.all)
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("stats_period_picker")
    }

    private var periodHeaderRow: some View {
        HStack {
            if viewModel.selectedSegment != .all {
                Button {
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.22)) {
                        viewModel.navigatePeriod(delta: -1)
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DailyColors.textPrimary)
                        .frame(width: DailySpacing.minTouchTarget, height: DailySpacing.minTouchTarget)
                }
                .accessibilityLabel(localization.string("a11y.prev_month"))
            }

            Text(viewModel.periodTitle)
                .font(DailyTypography.headline)
                .foregroundStyle(DailyColors.textPrimary)

            Spacer()

            if viewModel.selectedSegment != .all {
                Button {
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.22)) {
                        viewModel.navigatePeriod(delta: 1)
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(
                            viewModel.canNavigateForward ? DailyColors.textPrimary : DailyColors.textSecondary.opacity(0.35)
                        )
                        .frame(width: DailySpacing.minTouchTarget, height: DailySpacing.minTouchTarget)
                }
                .disabled(!viewModel.canNavigateForward)
                .accessibilityLabel(localization.string("a11y.next_month"))
            }
        }
    }

    private var rateCard: some View {
        let fraction = min(max((viewModel.stats.ratePercent ?? 0) / 100.0, 0), 1)
        return VStack(alignment: .leading, spacing: 12) {
            Text(localization.string("stats.rate_label"))
                .font(DailyTypography.subheadline)
                .foregroundStyle(DailyColors.textSecondary)

            HStack(alignment: .firstTextBaseline) {
                Text(viewModel.stats.formattedRate)
                    .font(.system(size: 34, weight: .bold, design: .default).monospacedDigit())
                    .foregroundStyle(DailyColors.primary)
                    .contentTransition(.numericText())

                Spacer()

                Text("\(viewModel.stats.checkedInDays) / \(viewModel.stats.requiredDays) \(localization.string("stats.days_unit"))")
                    .font(DailyTypography.subheadline.weight(.medium).monospacedDigit())
                    .foregroundStyle(DailyColors.textSecondary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(DailyColors.primarySoft)
                        .frame(height: 8)

                    Capsule()
                        .fill(DailyColors.primary)
                        .frame(width: geo.size.width * fraction, height: 8)
                        .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85), value: fraction)
                }
            }
            .frame(height: 8)

            if viewModel.stats.requiredDays == 0 {
                Text(localization.string("stats.no_required_days"))
                    .font(DailyTypography.footnote)
                    .foregroundStyle(DailyColors.textSecondary)
            }
        }
        .dailyCard(padding: 18)
        .accessibilityElement(children: .combine)
    }

    private var metricGrid: some View {
        let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
        return LazyVGrid(columns: columns, spacing: 12) {
            metricTile(
                title: localization.string("stats.checked_in"),
                value: "\(viewModel.stats.checkedInDays)",
                accent: DailyColors.primary
            )
            metricTile(
                title: localization.string("stats.missed"),
                value: "\(viewModel.stats.missedDays)",
                accent: viewModel.stats.missedDays > 0 ? DailyColors.noteAccent : DailyColors.textPrimary
            )
            metricTile(
                title: localization.string("stats.current_streak"),
                value: "\(viewModel.stats.currentStreak) \(localization.string("stats.days_unit"))",
                accent: DailyColors.primary
            )
            metricTile(
                title: localization.string("stats.longest_streak"),
                value: "\(viewModel.stats.longestStreak) \(localization.string("stats.days_unit"))",
                accent: DailyColors.textPrimary
            )
        }
    }

    private func metricTile(title: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(DailyTypography.footnote)
                .foregroundStyle(DailyColors.textSecondary)

            Text(value)
                .font(.system(size: 24, weight: .bold).monospacedDigit())
                .foregroundStyle(accent)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dailyCard(padding: 16)
        .accessibilityElement(children: .combine)
    }

    private var notesSummaryCard: some View {
        HStack {
            Text(localization.string("stats.days_with_notes"))
                .font(DailyTypography.headline)
                .foregroundStyle(DailyColors.textPrimary)

            Spacer()

            Text("\(viewModel.stats.daysWithNotes)")
                .font(DailyTypography.title.monospacedDigit())
                .foregroundStyle(DailyColors.noteAccent)
                .contentTransition(.numericText())
        }
        .dailyCard(padding: 16)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Statistics S05") {
    let container = AppContainer.preview
    StatisticsView(
        repository: container.repository!,
        clock: container.clock,
        localization: container.localization
    )
}
