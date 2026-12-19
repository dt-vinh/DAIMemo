import SwiftUI

/// Screen S04 – Daily Detail: Full date record with check-in status (editable only for today)
/// and full note content (editable for today and past dates; disabled for future dates).
struct DailyDetailView: View {
    private let repository: DailyRepositoryProtocol
    private let clock: ClockProviding
    private let localization: LocalizationService

    @State private var viewModel: DailyDetailViewModel
    @State private var openNoteEditor = false
    @State private var selectedPhotoForLightbox: NotePhotoSnapshot?
    @Environment(\.scenePhase) private var scenePhase

    init(
        dateKey: String,
        repository: DailyRepositoryProtocol,
        clock: ClockProviding,
        localization: LocalizationService
    ) {
        self.repository = repository
        self.clock = clock
        self.localization = localization
        self._viewModel = State(
            initialValue: DailyDetailViewModel(
                dateKey: dateKey,
                repository: repository,
                clock: clock,
                localization: localization
            )
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DailySpacing.section) {
                dateHeader

                if let toast = viewModel.toast {
                    ToastBannerView(message: toast) {
                        viewModel.toast = nil
                    }
                }

                checkInSection
                noteSection
            }
            .padding(.horizontal, DailySpacing.screenHorizontal)
            .padding(.top, DailySpacing.sm)
            .padding(.bottom, DailySpacing.section)
        }
        .background(DailyColors.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $openNoteEditor) {
            NoteEditorView(
                dateKey: viewModel.dateKey,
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
                viewModel.confirmCancelTodayCheckIn()
            }
        } message: {
            Text(localization.string("msg.cancel_confirm_message"))
        }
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
        .fullScreenCover(item: $selectedPhotoForLightbox) { photo in
            PhotoLightboxView(
                photo: photo,
                localization: localization,
                onDelete: nil
            )
        }
        .dailyHapticFeedback(.checkInSuccess, trigger: viewModel.checkInSuccessCount)
    }

    private var dateHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(DailyDateFormatter.formattedShortDate(
                dateKey: viewModel.dateKey,
                language: localization.language
            ))
            .font(DailyTypography.largeTitle.monospacedDigit())
            .foregroundStyle(DailyColors.textPrimary)

            Text(DailyDateFormatter.formattedWeekday(
                dateKey: viewModel.dateKey,
                language: localization.language
            ))
            .font(DailyTypography.subheadline)
            .foregroundStyle(DailyColors.textSecondary)
        }
    }

    @ViewBuilder
    private var checkInSection: some View {
        if viewModel.isToday {
            CheckInCardView(
                checkInState: viewModel.checkInState,
                isSaving: viewModel.isSavingCheckIn,
                localization: localization,
                onCheckIn: { viewModel.performTodayCheckIn() },
                onRequestCancel: { viewModel.showCancelConfirmation = true }
            )
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text(localization.string("detail.checkin_section"))
                    .font(DailyTypography.headline)
                    .foregroundStyle(DailyColors.textPrimary)

                switch viewModel.checkInState {
                case let .checkedIn(at, tzId):
                    let time = DailyDateFormatter.formattedTime(at, timeZoneIdentifier: tzId, language: localization.language)
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(DailyColors.primary)
                        Text("\(localization.string("today.checked_in")) · \(time)")
                            .font(DailyTypography.body.weight(.medium).monospacedDigit())
                            .foregroundStyle(DailyColors.primary)
                    }

                case .missed:
                    HStack(spacing: 8) {
                        Image(systemName: "xmark.circle")
                            .foregroundStyle(DailyColors.noteAccent)
                        Text(localization.string("detail.status_missed"))
                            .font(DailyTypography.body.weight(.medium))
                            .foregroundStyle(DailyColors.noteAccent)
                    }

                case .beforeTracking:
                    HStack(spacing: 8) {
                        Image(systemName: "circle.dashed")
                            .foregroundStyle(DailyColors.textSecondary)
                        Text(localization.string("detail.status_before_tracking"))
                            .font(DailyTypography.body)
                            .foregroundStyle(DailyColors.textSecondary)
                    }

                case .future:
                    HStack(spacing: 8) {
                        Image(systemName: "calendar.badge.clock")
                            .foregroundStyle(DailyColors.textSecondary)
                        Text(localization.string("detail.status_future"))
                            .font(DailyTypography.body)
                            .foregroundStyle(DailyColors.textSecondary)
                    }

                case .pendingToday, .clockBeforeTrackingStart:
                    EmptyView()
                }

                Text(
                    viewModel.isFuture
                        ? localization.string("msg.future_date")
                        : localization.string("detail.past_readonly")
                )
                .font(DailyTypography.footnote)
                .foregroundStyle(DailyColors.textSecondary)
            }
            .dailyCard(padding: 18)
        }
    }

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(localization.string("detail.note_section"))
                    .font(DailyTypography.headline)
                    .foregroundStyle(DailyColors.textPrimary)

                Spacer()

                if viewModel.canEditNote {
                    Button {
                        openNoteEditor = true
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
                    .accessibilityIdentifier("detail_note_action_button")
                }
            }

            if viewModel.isFuture {
                Text(localization.string("detail.future_note_locked"))
                    .font(DailyTypography.subheadline)
                    .foregroundStyle(DailyColors.textSecondary)
                    .dailyCard(padding: 18)
            } else if viewModel.snapshot.hasCommittedNote, let content = viewModel.snapshot.noteContent {
                VStack(alignment: .leading, spacing: 12) {
                    if viewModel.snapshot.hasDraft {
                        Text(localization.string("today.note_draft_banner"))
                            .font(DailyTypography.caption.weight(.semibold))
                            .foregroundStyle(DailyColors.noteAccent)
                    }

                    if let title = viewModel.snapshot.noteTitle, !title.isBlank {
                        Text(title)
                            .font(DailyTypography.headline)
                            .foregroundStyle(DailyColors.textPrimary)
                    }

                    Text(content)
                        .font(DailyTypography.body)
                        .foregroundStyle(DailyColors.textPrimary)
                        .textSelection(.enabled)

                    if viewModel.snapshot.hasPhotos {
                        PhotoAttachmentStripView(
                            photos: viewModel.snapshot.photos,
                            isEditable: false,
                            localization: localization,
                            onTapPhoto: { photo in
                                selectedPhotoForLightbox = photo
                            }
                        )
                        .padding(.top, 2)
                    }

                    if let updatedAt = viewModel.snapshot.noteUpdatedAt {
                        let timeString = DailyDateFormatter.formattedTime(updatedAt, language: localization.language)
                        Text(localization.string("today.note_saved_at", timeString))
                            .font(DailyTypography.caption.monospacedDigit())
                            .foregroundStyle(DailyColors.textSecondary)
                            .padding(.top, 4)
                    }
                }
                .dailyCard(padding: 18)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    Text(
                        viewModel.snapshot.hasDraft
                            ? localization.string("today.note_draft_banner")
                            : localization.string("detail.empty_note")
                    )
                    .font(DailyTypography.subheadline)
                    .foregroundStyle(viewModel.snapshot.hasDraft ? DailyColors.noteAccent : DailyColors.textSecondary)

                    if viewModel.snapshot.hasPhotos {
                        PhotoAttachmentStripView(
                            photos: viewModel.snapshot.photos,
                            isEditable: false,
                            localization: localization,
                            onTapPhoto: { photo in
                                selectedPhotoForLightbox = photo
                            }
                        )
                    }

                    Button {
                        openNoteEditor = true
                    } label: {
                        Text(
                            viewModel.snapshot.hasDraft || viewModel.snapshot.hasPhotos
                                ? localization.string("today.note_continue_draft")
                                : localization.string("detail.create_note")
                        )
                        .font(DailyTypography.subheadline.weight(.semibold))
                        .foregroundStyle(DailyColors.primary)
                        .frame(minHeight: DailySpacing.minTouchTarget)
                    }
                    .accessibilityIdentifier("detail_create_note_button")
                }
                .dailyCard(padding: 18)
            }
        }
    }
}

#Preview("Daily Detail") {
    let container = AppContainer.preview
    NavigationStack {
        DailyDetailView(
            dateKey: DateKeyService.todayKey(clock: container.clock),
            repository: container.repository!,
            clock: container.clock,
            localization: container.localization
        )
    }
}
