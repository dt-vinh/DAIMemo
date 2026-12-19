import Foundation
import Observation
import PhotosUI
import SwiftUI

enum NoteSaveStatus: Equatable {
    case idle
    case saving
    case autosaved(Date)
    case incompleteDraft
    case validationError(String)
    case persistenceError(String)
}

/// ViewModel for S03 Note Editor enforcing locked dateKey (BR-09), 500ms debounced autosave + flush (AC18),
/// Unicode grapheme limits without silent truncation (BR-07, AC24), draft preservation (AC15, AC16),
/// and independent deletion (AC17).
@Observable
@MainActor
final class NoteEditorViewModel {
    let dateKey: String
    private let repository: DailyRepositoryProtocol
    private let clock: ClockProviding
    private let localization: LocalizationService
    private let debouncer = DebounceTask()

    var title: String = ""
    var content: String = ""
    private(set) var saveStatus: NoteSaveStatus = .idle
    private(set) var hasCommittedNote: Bool = false
    private(set) var hasDraft: Bool = false
    private(set) var lastSavedAt: Date?
    private(set) var noteSaveSuccessCount: Int = 0
    private(set) var photos: [NotePhotoSnapshot] = []
    private(set) var isImportingPhotos: Bool = false

    var photoErrorMessage: String?
    var showCameraCapture: Bool = false
    var showDeleteConfirmation: Bool = false
    var showUnsavedExitConfirmation: Bool = false
    var copiedFeedbackVisible: Bool = false

    private var hasUnsavedChanges: Bool = false
    private var isDeleted: Bool = false

    init(
        dateKey: String,
        repository: DailyRepositoryProtocol,
        clock: ClockProviding,
        localization: LocalizationService
    ) {
        self.dateKey = dateKey
        self.repository = repository
        self.clock = clock
        self.localization = localization
        loadInitialState()
    }

    var titleGraphemeCount: Int { title.graphemeCount }
    var contentGraphemeCount: Int { content.graphemeCount }
    var isTitleOverLimit: Bool { titleGraphemeCount > NoteConstraints.maxTitleLength }
    var isContentOverLimit: Bool { contentGraphemeCount > NoteConstraints.maxContentLength }
    var canShowDelete: Bool { hasCommittedNote || hasDraft || !photos.isEmpty }
    var remainingPhotoSlots: Int { max(0, NoteConstraints.maxPhotosPerDay - photos.count) }
    var canAddMorePhotos: Bool { remainingPhotoSlots > 0 && !isImportingPhotos }

    var formattedDate: String {
        DailyDateFormatter.formattedShortDate(dateKey: dateKey, language: localization.language)
    }

    func loadInitialState() {
        do {
            let snapshot = try repository.snapshot(for: dateKey)
            hasCommittedNote = snapshot.hasCommittedNote
            hasDraft = snapshot.hasDraft
            lastSavedAt = snapshot.noteUpdatedAt
            photos = snapshot.photos
            photoErrorMessage = nil

            if snapshot.hasDraft {
                // PRD §11.1: Restore draft if one exists
                title = snapshot.draftTitle ?? ""
                content = snapshot.draftContent ?? ""
                saveStatus = .incompleteDraft
            } else if snapshot.hasCommittedNote {
                title = snapshot.noteTitle ?? ""
                content = snapshot.noteContent ?? ""
                if let updated = snapshot.noteUpdatedAt {
                    saveStatus = .autosaved(updated)
                }
            } else {
                title = ""
                content = ""
                saveStatus = .idle
            }
            hasUnsavedChanges = false
        } catch {
            saveStatus = .persistenceError(localization.string("msg.save_error"))
        }
    }

    /// Called on every title or content edit; schedules 500ms debounced save without truncating user input (BR-07).
    func handleTextChange() {
        hasUnsavedChanges = true

        if isTitleOverLimit {
            debouncer.cancel()
            saveStatus = .validationError(localization.string("msg.title_limit_exceeded"))
            return
        }
        if isContentOverLimit {
            debouncer.cancel()
            saveStatus = .validationError(localization.string("msg.content_limit_exceeded"))
            return
        }

        saveStatus = .saving
        debouncer.schedule(delayMilliseconds: 500) { [weak self] in
            self?.persistSnapshot()
        }
    }

    /// Flushes any pending edit immediately (used by Done, Back, and scenePhase background per AC18).
    /// Returns true if safe to dismiss immediately, false if an error occurred and user must decide.
    @discardableResult
    func flushAndCheckCanExit() -> Bool {
        debouncer.cancel()
        if isDeleted { return true }
        if !hasUnsavedChanges && !isInBlockingErrorState {
            return true
        }
        let succeeded = persistSnapshot()
        if !succeeded {
            showUnsavedExitConfirmation = true
            return false
        }
        return true
    }

    func flushForBackground() {
        debouncer.cancel()
        guard !isDeleted, hasUnsavedChanges else { return }
        _ = persistSnapshot()
    }

    @discardableResult
    func retrySave() -> Bool {
        debouncer.cancel()
        return persistSnapshot()
    }

    func confirmDeleteNote() -> Bool {
        debouncer.cancel()
        do {
            _ = try repository.deleteNoteAndDraft(for: dateKey)
            isDeleted = true
            hasCommittedNote = false
            hasDraft = false
            hasUnsavedChanges = false
            title = ""
            content = ""
            photos = []
            photoErrorMessage = nil
            HapticFeedback.warning()
            return true
        } catch {
            HapticFeedback.error()
            saveStatus = .persistenceError(localization.string("msg.save_error"))
            return false
        }
    }

    /// Loads selected items from privacy-preserving PhotosPicker and stores them locally on-device.
    func importPickedPhotos(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        isImportingPhotos = true
        photoErrorMessage = nil
        defer { isImportingPhotos = false }

        var addedAny = false
        for item in items {
            if remainingPhotoSlots == 0 {
                photoErrorMessage = localization.string(
                    "msg.photo_limit_exceeded",
                    NoteConstraints.maxPhotosPerDay
                )
                HapticFeedback.warning()
                break
            }
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    photoErrorMessage = localization.string("msg.photo_processing_failed")
                    HapticFeedback.error()
                    continue
                }
                if attachPhotoData(data) {
                    addedAny = true
                }
            } catch {
                photoErrorMessage = localization.string("msg.photo_processing_failed")
                HapticFeedback.error()
            }
        }

        if addedAny {
            HapticFeedback.noteSaved()
        }
    }

    /// Verifies camera hardware availability and permission before presenting native CameraCaptureView.
    func requestCameraCapture() async {
        guard remainingPhotoSlots > 0 else {
            photoErrorMessage = localization.string(
                "msg.photo_limit_exceeded",
                NoteConstraints.maxPhotosPerDay
            )
            HapticFeedback.warning()
            return
        }

        let access = await CameraAuthorizationService.requestAccessIfNeeded()
        switch access {
        case .authorized:
            photoErrorMessage = nil
            showCameraCapture = true
        case .unavailable:
            photoErrorMessage = localization.string("msg.camera_unavailable")
            HapticFeedback.warning()
        case .denied:
            photoErrorMessage = localization.string("msg.camera_permission_denied")
            HapticFeedback.warning()
        }
    }

    /// Processes and persists a newly captured camera image into SwiftData binary storage.
    func importCapturedPhotoData(_ data: Data) {
        showCameraCapture = false
        isImportingPhotos = true
        photoErrorMessage = nil
        defer { isImportingPhotos = false }

        if attachPhotoData(data) {
            HapticFeedback.noteSaved()
        }
    }

    @discardableResult
    func attachPhotoData(_ data: Data) -> Bool {
        do {
            let updated = try repository.addPhotoAttachment(
                for: dateKey,
                imageData: data,
                clock: clock
            )
            photos = updated.photos
            photoErrorMessage = nil
            return true
        } catch let error as DailyError {
            HapticFeedback.error()
            switch error {
            case let .photoLimitExceeded(max):
                photoErrorMessage = localization.string(error.messageKey, max)
            default:
                photoErrorMessage = localization.string(error.messageKey)
            }
            return false
        } catch {
            HapticFeedback.error()
            photoErrorMessage = localization.string("msg.save_error")
            return false
        }
    }

    func removePhoto(id: UUID) {
        do {
            let updated = try repository.removePhotoAttachment(id: id, dateKey: dateKey)
            photos = updated.photos
            photoErrorMessage = nil
            HapticFeedback.impact(.light)
        } catch {
            HapticFeedback.error()
            photoErrorMessage = localization.string("msg.save_error")
        }
    }

    private var isInBlockingErrorState: Bool {
        switch saveStatus {
        case .validationError, .persistenceError:
            return true
        default:
            return false
        }
    }

    @discardableResult
    private func persistSnapshot() -> Bool {
        do {
            let outcome = try repository.saveNote(
                dateKey: dateKey,
                title: title,
                content: content,
                clock: clock
            )
            hasUnsavedChanges = false
            switch outcome {
            case let .committed(snapshot):
                hasCommittedNote = snapshot.hasCommittedNote
                hasDraft = false
                let savedTime = snapshot.noteUpdatedAt ?? clock.now
                lastSavedAt = savedTime
                saveStatus = .autosaved(savedTime)
                noteSaveSuccessCount += 1
            case let .savedDraft(snapshot):
                hasCommittedNote = snapshot.hasCommittedNote
                hasDraft = snapshot.hasDraft
                saveStatus = .incompleteDraft
            case .clearedEmptyNew:
                hasCommittedNote = false
                hasDraft = false
                saveStatus = .idle
            }
            return true
        } catch let error as DailyError {
            HapticFeedback.error()
            switch error {
            case .titleExceedsLimit, .contentExceedsLimit, .futureDateNotAllowed:
                saveStatus = .validationError(localization.string(error.messageKey))
            default:
                saveStatus = .persistenceError(localization.string(error.messageKey))
            }
            return false
        } catch {
            HapticFeedback.error()
            saveStatus = .persistenceError(localization.string("msg.save_error"))
            return false
        }
    }
}
