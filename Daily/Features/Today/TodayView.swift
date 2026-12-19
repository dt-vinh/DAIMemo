import SwiftUI

/// Screen S01 – Today: Current date, greeting, check-in card, and independent today's note preview.
struct TodayView: View {
    private let repository: DailyRepositoryProtocol
    private let clock: ClockProviding
    private let localization: LocalizationService

    @State private var viewModel: TodayViewModel
    @State private var editingDateKey: String?
    @Environment(\.scenePhase) private var scenePhase

    init(
        repository: DailyRepositoryProtocol,
        clock: ClockProviding,
        localization: LocalizationService
    ) {
        self.repository = repository
        self.clock = clock
        self.localization = localization
        self._viewModel = State(
            initialValue: TodayViewModel(
                repository: repository,
                clock: clock,
                localization: localization
            )
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DailySpacing.section) {
                    headerSection

                    if let toast = viewModel.toast {
                        ToastBannerView(message: toast) {
                            viewModel.dismissToast()
                        }
                    }

                    CheckInCardView(
                        checkInState: viewModel.checkInState,
                        isSaving: viewModel.isSavingCheckIn,
                        localization: localization,
                        onCheckIn: { viewModel.performCheckIn() },
                        onRequestCancel: { viewModel.requestCancelCheckIn() }
                    )

                    todayNoteSection
                }
                .padding(.horizontal, DailySpacing.screenHorizontal)
                .padding(.top, DailySpacing.md)
                .padding(.bottom, DailySpacing.section)
            }
            .background(DailyColors.background.ignoresSafeArea())
            .overlay {
                StreakConfettiView(trigger: viewModel.milestoneCelebrationTrigger)
                    .ignoresSafeArea()
            }
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(item: $editingDateKey) { dateKey in
                NoteEditorView(
                    dateKey: dateKey,
                    repository: repository,
                    clock: clock,
                    localization: localization
                )
            }
            .alert(
                localization.string("msg.cancel_confirm_title"),
                isPresented: $viewModel.showCancelConfirmation
            ) {
                Button(localization.string("msg.cancel_confirm_back"), role: .cancel) {}
                Button(localization.string("msg.cancel_confirm_action"), role: .destructive) {
                    viewModel.confirmCancelCheckIn()
                }
            } message: {
                Text(localization.string("msg.cancel_confirm_message"))
            }
            .onAppear {
                viewModel.refreshForCurrentDate()
            }
            .onChange(of: repository.dataRevision) { _, _ in
                viewModel.refreshForCurrentDate()
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    viewModel.refreshForCurrentDate()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                viewModel.refreshForCurrentDate()
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
                viewModel.refreshForCurrentDate()
            }
            .dailyHapticFeedback(.checkInSuccess, trigger: viewModel.checkInSuccessCount)
            .dailyHapticFeedback(.milestoneAchieved, trigger: viewModel.milestoneCelebrationTrigger)
        }
    }

    private var headerSection: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.greetingText)
                    .font(DailyTypography.subheadline.weight(.medium))
                    .foregroundStyle(DailyColors.primary)

                Text(localization.string("today.title"))
                    .font(DailyTypography.largeTitle)
                    .foregroundStyle(DailyColors.textPrimary)

                Text(viewModel.formattedDateHeader)
                    .font(DailyTypography.subheadline)
                    .foregroundStyle(DailyColors.textSecondary)
            }
            .accessibilityElement(children: .combine)

            Spacer(minLength: 8)

            StreakCounterView(
                streak: viewModel.currentStreak,
                isCheckedInToday: viewModel.snapshot.isCheckedIn,
                pulseTrigger: viewModel.streakPulseTrigger,
                milestoneTrigger: viewModel.milestoneCelebrationTrigger,
                celebratedMilestone: viewModel.celebratedMilestone,
                localization: localization
            )
            .padding(.top, 4)
        }
    }

    private var todayNoteSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(localization.string("today.note_section"))
                    .font(DailyTypography.headline)
                    .foregroundStyle(DailyColors.textPrimary)

                Spacer()

                Button {
                    editingDateKey = viewModel.todayKey
                } label: {
                    Text(
                        viewModel.snapshot.hasCommittedNote || viewModel.snapshot.hasDraft || viewModel.snapshot.hasPhotos
                            ? localization.string("today.note_edit")
                            : localization.string("today.note_create_short")
                    )
                    .font(DailyTypography.subheadline.weight(.semibold))
                    .foregroundStyle(DailyColors.primary)
                    .frame(minWidth: DailySpacing.minTouchTarget, minHeight: DailySpacing.minTouchTarget, alignment: .trailing)
                }
                .accessibilityIdentifier("today_note_header_action")
            }

            if viewModel.snapshot.hasDraft {
                draftBanner
            }

            notePreviewCard
        }
    }

    private var draftBanner: some View {
        Button {
            editingDateKey = viewModel.todayKey
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "doc.badge.ellipsis")
                    .foregroundStyle(DailyColors.noteAccent)
                Text(localization.string("today.note_draft_banner"))
                    .font(DailyTypography.subheadline.weight(.medium))
                    .foregroundStyle(DailyColors.textPrimary)
                Spacer()
                Text(localization.string("today.note_continue_draft"))
                    .font(DailyTypography.footnote.weight(.semibold))
                    .foregroundStyle(DailyColors.noteAccent)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(DailyColors.noteSoft)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var notePreviewCard: some View {
        if viewModel.snapshot.hasCommittedNote, let content = viewModel.snapshot.noteContent {
            Button {
                editingDateKey = viewModel.todayKey
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    if let title = viewModel.snapshot.noteTitle, !title.isBlank {
                        Text(title)
                            .font(DailyTypography.headline)
                            .foregroundStyle(DailyColors.textPrimary)
                            .lineLimit(1)
                    }

                    Text(content)
                        .font(DailyTypography.body)
                        .foregroundStyle(DailyColors.textPrimary)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)

                    if viewModel.snapshot.hasPhotos {
                        todayCompactPhotoRow(viewModel.snapshot.photos)
                            .padding(.top, 2)
                    }

                    HStack(spacing: 10) {
                        if let updatedAt = viewModel.snapshot.noteUpdatedAt {
                            let timeString = DailyDateFormatter.formattedTime(
                                updatedAt,
                                language: localization.language
                            )
                            Text(localization.string("today.note_saved_at", timeString))
                                .font(DailyTypography.caption.monospacedDigit())
                                .foregroundStyle(DailyColors.textSecondary)
                        }

                        if viewModel.snapshot.hasPhotos {
                            HStack(spacing: 4) {
                                Image(systemName: "photo")
                                    .font(.caption2)
                                Text("\(viewModel.snapshot.photos.count)")
                                    .font(DailyTypography.caption.monospacedDigit())
                            }
                            .foregroundStyle(DailyColors.textSecondary)
                        }
                    }
                    .padding(.top, 4)
                }
                .dailyCard(padding: 18)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("today_note_preview_card")
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text(localization.string("today.note_empty_title"))
                    .font(DailyTypography.headline)
                    .foregroundStyle(DailyColors.textPrimary)

                Text(localization.string("today.note_empty_subtitle"))
                    .font(DailyTypography.subheadline)
                    .foregroundStyle(DailyColors.textSecondary)

                if viewModel.snapshot.hasPhotos {
                    todayCompactPhotoRow(viewModel.snapshot.photos)
                        .padding(.top, 4)
                }

                Button {
                    editingDateKey = viewModel.todayKey
                } label: {
                    Text(localization.string("today.note_create_cta"))
                        .font(DailyTypography.subheadline.weight(.semibold))
                        .foregroundStyle(DailyColors.primary)
                        .frame(minHeight: DailySpacing.minTouchTarget)
                }
                .accessibilityIdentifier("today_create_note_button")
            }
            .dailyCard(padding: 18)
        }
    }

    private func todayCompactPhotoRow(_ photos: [NotePhotoSnapshot]) -> some View {
        HStack(spacing: 8) {
            ForEach(photos.prefix(NoteConstraints.maxPhotosPerDay)) { photo in
                BinaryPhotoThumbnailView(
                    thumbnailData: photo.thumbnailData,
                    fallbackImageData: photo.imageData
                )
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(DailyColors.border, lineWidth: 1)
                )
            }
        }
    }
}

#Preview("Today Screen") {
    let container = AppContainer.preview
    TodayView(
        repository: container.repository!,
        clock: container.clock,
        localization: container.localization
    )
}
