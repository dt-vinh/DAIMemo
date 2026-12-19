import PhotosUI
import SwiftUI
import UIKit

/// Screen S03 – Daily Note Editor: Locked business dateKey, optional 120-char title,
/// 10,000-char multiline editor, quiet offline photo strip, autosave indicator, and confirmed deletion.
struct NoteEditorView: View {
    private let localization: LocalizationService
    @State private var viewModel: NoteEditorViewModel
    @State private var lastPlayedSaveCount: Int = 0
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var selectedPhotoForLightbox: NotePhotoSnapshot?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var focusedField: Field?

    private enum Field {
        case title
        case content
    }

    init(
        dateKey: String,
        repository: DailyRepositoryProtocol,
        clock: ClockProviding,
        localization: LocalizationService
    ) {
        self.localization = localization
        self._viewModel = State(
            initialValue: NoteEditorViewModel(
                dateKey: dateKey,
                repository: repository,
                clock: clock,
                localization: localization
            )
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DailySpacing.md) {
                headerDateBlock
                titleFieldCard
                contentEditorCard
                PhotoAttachmentStripView(
                    photos: viewModel.photos,
                    maxPhotos: NoteConstraints.maxPhotosPerDay,
                    isEditable: true,
                    isImporting: viewModel.isImportingPhotos,
                    errorMessage: viewModel.photoErrorMessage,
                    localization: localization,
                    pickerItems: $pickerItems,
                    onRequestCamera: {
                        focusedField = nil
                        Task {
                            await viewModel.requestCameraCapture()
                        }
                    },
                    onTapPhoto: { photo in
                        focusedField = nil
                        selectedPhotoForLightbox = photo
                    },
                    onRemovePhoto: { id in
                        viewModel.removePhoto(id: id)
                    }
                )
                statusAndActionsFooter
            }
            .padding(.horizontal, DailySpacing.screenHorizontal)
            .padding(.top, DailySpacing.sm)
            .padding(.bottom, DailySpacing.section)
        }
        .background(DailyColors.background.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    if viewModel.flushAndCheckCanExit() {
                        triggerNoteSaveHapticIfNeeded()
                        dismiss()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text(localization.string("note.back"))
                    }
                    .foregroundStyle(DailyColors.primary)
                }
                .accessibilityIdentifier("note_back_button")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    focusedField = nil
                    if viewModel.flushAndCheckCanExit() {
                        triggerNoteSaveHapticIfNeeded()
                        dismiss()
                    }
                } label: {
                    Text(localization.string("note.done"))
                        .font(DailyTypography.headline)
                        .foregroundStyle(DailyColors.primary)
                }
                .accessibilityIdentifier("note_done_button")
            }

            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(localization.string("note.done")) {
                    focusedField = nil
                }
                .foregroundStyle(DailyColors.primary)
            }
        }
        .alert(
            localization.string("msg.delete_note_title"),
            isPresented: $viewModel.showDeleteConfirmation
        ) {
            Button(localization.string("msg.delete_note_cancel"), role: .cancel) {}
            Button(localization.string("msg.delete_note_confirm"), role: .destructive) {
                if viewModel.confirmDeleteNote() {
                    dismiss()
                }
            }
        } message: {
            Text(localization.string("msg.delete_note_message"))
        }
        .alert(
            localization.string("note.leave_unsaved_title"),
            isPresented: $viewModel.showUnsavedExitConfirmation
        ) {
            Button(localization.string("note.retry")) {
                if viewModel.retrySave() {
                    triggerNoteSaveHapticIfNeeded()
                    dismiss()
                }
            }
            Button(localization.string("note.discard_and_exit"), role: .destructive) {
                dismiss()
            }
            Button(localization.string("msg.delete_note_cancel"), role: .cancel) {}
        } message: {
            Text(localization.string("note.leave_unsaved_message"))
        }
        .onAppear {
            HapticFeedback.prepare()
        }
        .onChange(of: viewModel.noteSaveSuccessCount) { _, _ in
            guard scenePhase == .active else { return }
            triggerNoteSaveHapticIfNeeded()
        }
        .onChange(of: pickerItems) { _, newItems in
            guard !newItems.isEmpty else { return }
            let picked = newItems
            pickerItems = []
            Task {
                await viewModel.importPickedPhotos(picked)
            }
        }
        .fullScreenCover(item: $selectedPhotoForLightbox) { photo in
            PhotoLightboxView(
                photo: photo,
                localization: localization,
                onDelete: {
                    viewModel.removePhoto(id: photo.id)
                }
            )
        }
        .fullScreenCover(isPresented: $viewModel.showCameraCapture) {
            CameraCaptureView(
                onCaptureData: { data in
                    viewModel.importCapturedPhotoData(data)
                },
                onCancel: {
                    viewModel.showCameraCapture = false
                }
            )
            .ignoresSafeArea()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                HapticFeedback.prepare()
            } else if newPhase == .background || newPhase == .inactive {
                viewModel.flushForBackground()
            }
        }
    }

    private func triggerNoteSaveHapticIfNeeded() {
        guard viewModel.noteSaveSuccessCount > lastPlayedSaveCount else { return }
        lastPlayedSaveCount = viewModel.noteSaveSuccessCount
        HapticFeedback.noteSaved()
    }

    private var headerDateBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(localization.string("note.title"))
                .font(DailyTypography.largeTitle)
                .foregroundStyle(DailyColors.textPrimary)

            Text(viewModel.formattedDate)
                .font(DailyTypography.subheadline.monospacedDigit())
                .foregroundStyle(DailyColors.textSecondary)
        }
    }

    private var titleFieldCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(localization.string("note.title_placeholder"))
                    .font(DailyTypography.caption)
                    .foregroundStyle(DailyColors.textSecondary)

                Spacer()

                Text(localization.string("note.title_char_count", viewModel.titleGraphemeCount))
                    .font(DailyTypography.caption.monospacedDigit())
                    .foregroundStyle(viewModel.isTitleOverLimit ? DailyColors.destructive : DailyColors.textSecondary)
            }

            TextField(
                localization.string("note.title_placeholder"),
                text: $viewModel.title
            )
            .font(DailyTypography.headline)
            .foregroundStyle(DailyColors.textPrimary)
            .focused($focusedField, equals: .title)
            .submitLabel(.next)
            .onSubmit { focusedField = .content }
            .onChange(of: viewModel.title) { _, _ in
                viewModel.handleTextChange()
            }
            .accessibilityIdentifier("note_title_field")
        }
        .dailyCard(padding: 16)
    }

    private var contentEditorCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(localization.string("note.content_label"))
                .font(DailyTypography.caption)
                .foregroundStyle(DailyColors.textSecondary)

            ZStack(alignment: .topLeading) {
                if viewModel.content.isEmpty {
                    Text(localization.string("note.content_placeholder"))
                        .font(DailyTypography.body)
                        .foregroundStyle(DailyColors.textSecondary.opacity(0.65))
                        .padding(.top, 8)
                        .padding(.leading, 4)
                        .allowsHitTesting(false)
                }

                TextEditor(text: $viewModel.content)
                    .font(DailyTypography.body)
                    .foregroundStyle(DailyColors.textPrimary)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 240)
                    .focused($focusedField, equals: .content)
                    .onChange(of: viewModel.content) { _, _ in
                        viewModel.handleTextChange()
                    }
                    .accessibilityIdentifier("note_content_editor")
            }

            HStack {
                Text(localization.string("note.char_count", viewModel.contentGraphemeCount))
                    .font(DailyTypography.caption.monospacedDigit())
                    .foregroundStyle(viewModel.isContentOverLimit ? DailyColors.destructive : DailyColors.textSecondary)
                Spacer()
            }
        }
        .dailyCard(padding: 16)
    }

    private var statusAndActionsFooter: some View {
        VStack(alignment: .leading, spacing: 12) {
            statusRow

            if viewModel.canShowDelete {
                Button(role: .destructive) {
                    viewModel.showDeleteConfirmation = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "trash")
                        Text(localization.string("note.delete"))
                    }
                    .font(DailyTypography.subheadline.weight(.semibold))
                    .foregroundStyle(DailyColors.destructive)
                    .frame(minHeight: DailySpacing.minTouchTarget)
                }
                .accessibilityIdentifier("note_delete_button")
            }
        }
    }

    @ViewBuilder
    private var statusRow: some View {
        switch viewModel.saveStatus {
        case .idle:
            EmptyView()

        case .saving:
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text(localization.string("note.status_saving"))
                    .font(DailyTypography.footnote)
                    .foregroundStyle(DailyColors.textSecondary)
            }

        case let .autosaved(savedAt):
            let timeStr = DailyDateFormatter.formattedTime(savedAt, language: localization.language)
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(DailyColors.primary)
                Text(localization.string("note.status_autosaved", timeStr))
                    .font(DailyTypography.footnote.monospacedDigit())
                    .foregroundStyle(DailyColors.primary)
            }

        case .incompleteDraft:
            HStack(spacing: 6) {
                Image(systemName: "doc.badge.ellipsis")
                    .font(.caption)
                    .foregroundStyle(DailyColors.noteAccent)
                Text(localization.string("msg.note_invalid"))
                    .font(DailyTypography.footnote)
                    .foregroundStyle(DailyColors.noteAccent)
            }

        case let .validationError(message):
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(DailyColors.destructive)
                Text(message)
                    .font(DailyTypography.footnote)
                    .foregroundStyle(DailyColors.destructive)
            }

        case let .persistenceError(message):
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "xmark.octagon.fill")
                        .foregroundStyle(DailyColors.destructive)
                    Text(message)
                        .font(DailyTypography.footnote.weight(.medium))
                        .foregroundStyle(DailyColors.destructive)
                }

                HStack(spacing: 12) {
                    Button(localization.string("note.retry")) {
                        _ = viewModel.retrySave()
                    }
                    .font(DailyTypography.subheadline.weight(.semibold))
                    .foregroundStyle(DailyColors.primary)
                    .frame(minHeight: DailySpacing.minTouchTarget)

                    Button(localization.string("note.copy_content")) {
                        let combined = [viewModel.title, viewModel.content]
                            .filter { !$0.isBlank }
                            .joined(separator: "\n\n")
                        UIPasteboard.general.string = combined
                        viewModel.copiedFeedbackVisible = true
                    }
                    .font(DailyTypography.subheadline.weight(.medium))
                    .foregroundStyle(DailyColors.textSecondary)
                    .frame(minHeight: DailySpacing.minTouchTarget)
                }

                if viewModel.copiedFeedbackVisible {
                    Text(localization.string("note.copied"))
                        .font(DailyTypography.caption)
                        .foregroundStyle(DailyColors.primary)
                }
            }
            .padding(14)
            .background(DailyColors.destructiveSoft)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}

#Preview("Note Editor") {
    let container = AppContainer.preview
    NavigationStack {
        NoteEditorView(
            dateKey: DateKeyService.todayKey(clock: container.clock),
            repository: container.repository!,
            clock: container.clock,
            localization: container.localization
        )
    }
}
