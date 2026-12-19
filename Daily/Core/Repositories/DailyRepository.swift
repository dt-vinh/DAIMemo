import Foundation

/// Outcome of persisting a note snapshot from the editor.
enum NoteSaveOutcome: Equatable, Sendable {
    case committed(DailySnapshot)
    case savedDraft(DailySnapshot)
    case clearedEmptyNew
}

/// Repository abstraction separating SwiftData persistence from MVVM view models and unit tests.
@MainActor
protocol DailyRepositoryProtocol: AnyObject {
    /// Incremented whenever any committed data changes so all tabs stay strictly synchronized (PRD §12.3).
    var dataRevision: Int { get }

    func loadOrInitializeSettings(clock: ClockProviding) throws -> UserSettingsSnapshot
    func updateAppearance(_ theme: AppTheme) throws -> UserSettingsSnapshot
    func updateLanguage(_ language: AppLanguage) throws -> UserSettingsSnapshot
    func updateReminders(
        checkInEnabled: Bool,
        checkInHour: Int,
        checkInMinute: Int,
        noteEnabled: Bool,
        noteHour: Int,
        noteMinute: Int
    ) throws -> UserSettingsSnapshot
    func updateBiometricLock(_ enabled: Bool) throws -> UserSettingsSnapshot

    func snapshot(for dateKey: String) throws -> DailySnapshot
    func snapshots(forYear year: Int, month: Int) throws -> [String: DailySnapshot]
    func allSnapshots() throws -> [DailySnapshot]

    /// Performs idempotent atomic check-in for today only (BR-01, BR-02, BR-03, BR-05, AC02, AC03, AC10).
    func checkIn(expectedTodayKey: String, clock: ClockProviding) throws -> DailySnapshot

    /// Cancels today's check-in while leaving note & draft untouched (BR-02, BR-03, AC05).
    func cancelCheckIn(expectedTodayKey: String, clock: ClockProviding) throws -> DailySnapshot

    /// Persists a valid official note or saves an incomplete NoteDraft (BR-06, BR-07, BR-08, BR-09, BR-10).
    func saveNote(
        dateKey: String,
        title: String,
        content: String,
        clock: ClockProviding
    ) throws -> NoteSaveOutcome

    /// Deletes official note metadata, any NoteDraft, AND attached photos for dateKey while preserving check-in (BR-06, BR-10, AC17).
    func deleteNoteAndDraft(for dateKey: String) throws -> DailySnapshot

    /// Processes and stores an offline on-device photo attachment for today or a past date (BR-06, BR-09, NFR-01).
    func addPhotoAttachment(
        for dateKey: String,
        imageData: Data,
        clock: ClockProviding
    ) throws -> DailySnapshot

    /// Removes a single on-device photo attachment and cleans up its sandbox file after commit.
    func removePhotoAttachment(id: UUID, dateKey: String) throws -> DailySnapshot
}

struct UserSettingsSnapshot: Equatable, Sendable {
    let trackingStartDate: String
    let theme: AppTheme
    let language: AppLanguage
    let schemaVersion: Int
    let checkInReminderEnabled: Bool
    let checkInReminderHour: Int
    let checkInReminderMinute: Int
    let noteReminderEnabled: Bool
    let noteReminderHour: Int
    let noteReminderMinute: Int
    let biometricLockEnabled: Bool
}
