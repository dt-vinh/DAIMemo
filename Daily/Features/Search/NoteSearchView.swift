import SwiftUI

/// Screen S07 – V1.1 Note Search & Inclusive Date Range Filter (PRD §8 & §13.2).
/// Searches committed notes by title or content (case- & Vietnamese diacritic-insensitive including đ/Đ),
/// sorts newest dateKey first, and navigates directly into S04 Daily Detail.
struct NoteSearchView: View {
    private let repository: DailyRepositoryProtocol
    private let clock: ClockProviding
    private let localization: LocalizationService

    @State private var viewModel: NoteSearchViewModel
    @State private var selectedDetailDateKey: String?

    init(
        repository: DailyRepositoryProtocol,
        clock: ClockProviding,
        localization: LocalizationService
    ) {
        self.repository = repository
        self.clock = clock
        self.localization = localization
        self._viewModel = State(
            initialValue: NoteSearchViewModel(
                repository: repository,
                clock: clock,
                localization: localization
            )
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DailySpacing.md) {
                dateFilterCard

                if let error = viewModel.validationErrorMessage {
                    ToastBannerView(message: error, tone: .error)
                } else {
                    Text("\(viewModel.results.count) \(localization.string("search.result_count"))")
                        .font(DailyTypography.footnote.monospacedDigit())
                        .foregroundStyle(DailyColors.textSecondary)

                    if viewModel.results.isEmpty {
                        emptyStateCard
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(viewModel.results, id: \.dateKey) { snap in
                                Button {
                                    selectedDetailDateKey = snap.dateKey
                                } label: {
                                    searchResultCard(snap)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, DailySpacing.screenHorizontal)
            .padding(.top, DailySpacing.sm)
            .padding(.bottom, DailySpacing.section)
        }
        .background(DailyColors.background.ignoresSafeArea())
        .navigationTitle(localization.string("search.title"))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(
            text: $viewModel.query,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: localization.string("search.placeholder")
        )
        .navigationDestination(item: $selectedDetailDateKey) { dateKey in
            DailyDetailView(
                dateKey: dateKey,
                repository: repository,
                clock: clock,
                localization: localization
            )
        }
        .onAppear {
            viewModel.runSearch()
        }
        .onChange(of: repository.dataRevision) { _, _ in
            viewModel.runSearch()
        }
    }

    private var dateFilterCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Toggle(
                    localization.string("search.filter_toggle"),
                    isOn: $viewModel.useDateFilter
                )
                .font(DailyTypography.subheadline.weight(.medium))
                .tint(DailyColors.primary)
            }

            if viewModel.useDateFilter {
                Divider().overlay(DailyColors.border)

                DatePicker(
                    localization.string("search.from_date"),
                    selection: Binding(
                        get: { viewModel.fromDate },
                        set: { viewModel.updateDateRange(from: $0, to: viewModel.toDate) }
                    ),
                    displayedComponents: .date
                )
                .font(DailyTypography.subheadline)

                DatePicker(
                    localization.string("search.to_date"),
                    selection: Binding(
                        get: { viewModel.toDate },
                        set: { viewModel.updateDateRange(from: viewModel.fromDate, to: $0) }
                    ),
                    displayedComponents: .date
                )
                .font(DailyTypography.subheadline)
            } else {
                Text(localization.string("search.date_range_all"))
                    .font(DailyTypography.caption)
                    .foregroundStyle(DailyColors.textSecondary)
            }
        }
        .dailyCard(padding: 14)
    }

    private func searchResultCard(_ snap: DailySnapshot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(DailyDateFormatter.formattedShortDate(
                    dateKey: snap.dateKey,
                    language: localization.language
                ))
                .font(DailyTypography.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(DailyColors.primary)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DailyColors.textSecondary)
            }

            if let title = snap.noteTitle, !title.isBlank {
                Text(title)
                    .font(DailyTypography.headline)
                    .foregroundStyle(DailyColors.textPrimary)
                    .lineLimit(1)
            }

            if let content = snap.noteContent {
                Text(content)
                    .font(DailyTypography.subheadline)
                    .foregroundStyle(DailyColors.textSecondary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dailyCard(padding: 16)
    }

    private var emptyStateCard: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 32))
                .foregroundStyle(DailyColors.textSecondary)

            Text(localization.string("search.empty_title"))
                .font(DailyTypography.headline)
                .foregroundStyle(DailyColors.textPrimary)

            Text(localization.string("search.empty_subtitle"))
                .font(DailyTypography.footnote)
                .foregroundStyle(DailyColors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .dailyCard(padding: 24)
    }
}

#Preview("Search Notes S07") {
    let container = AppContainer.preview
    NavigationStack {
        NoteSearchView(
            repository: container.repository!,
            clock: container.clock,
            localization: container.localization
        )
    }
}
