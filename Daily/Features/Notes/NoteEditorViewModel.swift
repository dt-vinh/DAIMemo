import Foundation
import Observation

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
    var canShowDelete: Bool { hasCommittedNote || hasDraft }

    var formattedDate: String {
        DailyDateFormatter.formattedShortDate(dateKey: dateKey, language: localization.language)
    }

    func loadInitialState() {
        do {
            let snapshot = try repository.snapshot(for: dateKey)
            hasCommittedNote = snapshot.hasCommittedNote
            hasDraft = snapshot.hasDraft
            lastSavedAt = snapshot.noteUpdatedAt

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
            HapticFeedback.warning()
            return true
        } catch {
            HapticFeedback.error()
            saveStatus = .persistenceError(localization.string("msg.save_error"))
            return false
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
