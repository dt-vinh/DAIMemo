import Foundation
import Observation
import SwiftData

/// Production SwiftData repository guaranteeing atomic upserts per unique dateKey,
/// strict check-in/note independence, and rollback safety on persistence failure (PRD §12.3, AC09, AC25).
@Observable
@MainActor
final class SwiftDataDailyRepository: DailyRepositoryProtocol {
    private let modelContext: ModelContext
    private let photoProcessor: PhotoProcessingProtocol
    private var isMutatingCheckIn = false

    /// Test-only failure injection hook used by unit/UI tests to verify AC09 and AC25.
    var shouldSimulateCommitFailure: Bool = false

    private(set) var dataRevision: Int = 0

    init(
        modelContext: ModelContext,
        photoProcessor: PhotoProcessingProtocol = OnDevicePhotoProcessor()
    ) {
        self.modelContext = modelContext
        self.photoProcessor = photoProcessor
        self.modelContext.autosaveEnabled = false
    }

    // MARK: - Settings

    func loadOrInitializeSettings(clock: ClockProviding) throws -> UserSettingsSnapshot {
        if let existing = try fetchSettingsModel() {
            return existing.asSnapshot
        }

        let todayKey = DateKeyService.todayKey(clock: clock)
        let settings = UserSettings(
            trackingStartDate: todayKey,
            theme: .system,
            language: .vi,
            schemaVersion: UserSettings.currentSchemaVersion
        )
        modelContext.insert(settings)
        try commitOrRollback()
        return settings.asSnapshot
    }

    func updateAppearance(_ theme: AppTheme) throws -> UserSettingsSnapshot {
        guard let settings = try fetchSettingsModel() else {
            throw DailyError.persistenceFailed
        }
        settings.theme = theme
        try commitOrRollback()
        return settings.asSnapshot
    }

    func updateLanguage(_ language: AppLanguage) throws -> UserSettingsSnapshot {
        guard let settings = try fetchSettingsModel() else {
            throw DailyError.persistenceFailed
        }
        settings.language = language
        try commitOrRollback()
        return settings.asSnapshot
    }

    func updateReminders(
        checkInEnabled: Bool,
        checkInHour: Int,
        checkInMinute: Int,
        noteEnabled: Bool,
        noteHour: Int,
        noteMinute: Int
    ) throws -> UserSettingsSnapshot {
        guard let settings = try fetchSettingsModel() else {
            throw DailyError.persistenceFailed
        }
        settings.checkInReminderEnabled = checkInEnabled
        settings.checkInReminderHour = max(0, min(23, checkInHour))
        settings.checkInReminderMinute = max(0, min(59, checkInMinute))
        settings.noteReminderEnabled = noteEnabled
        settings.noteReminderHour = max(0, min(23, noteHour))
        settings.noteReminderMinute = max(0, min(59, noteMinute))
        try commitOrRollback()
        return settings.asSnapshot
    }

    func updateBiometricLock(_ enabled: Bool) throws -> UserSettingsSnapshot {
        guard let settings = try fetchSettingsModel() else {
            throw DailyError.persistenceFailed
        }
        settings.biometricLockEnabled = enabled
        try commitOrRollback()
        return settings.asSnapshot
    }

    // MARK: - Queries

    func snapshot(for dateKey: String) throws -> DailySnapshot {
        let record = try fetchRecord(dateKey: dateKey)
        let draft = try fetchDraft(dateKey: dateKey)
        let photos = try fetchPhotos(dateKey: dateKey)
        return makeSnapshot(dateKey: dateKey, record: record, draft: draft, photos: photos)
    }

    func snapshots(forYear year: Int, month: Int) throws -> [String: DailySnapshot] {
        let prefix = String(format: "%04d-%02d-", year, month)
        let recordDescriptor = FetchDescriptor<DailyRecord>(
            predicate: #Predicate { $0.dateKey.starts(with: prefix) }
        )
        let draftDescriptor = FetchDescriptor<NoteDraft>(
            predicate: #Predicate { $0.dateKey.starts(with: prefix) }
        )
        let photoDescriptor = FetchDescriptor<NotePhotoAttachment>(
            predicate: #Predicate { $0.dateKey.starts(with: prefix) }
        )

        let records = try modelContext.fetch(recordDescriptor)
        let drafts = try modelContext.fetch(draftDescriptor)
        let photos = try modelContext.fetch(photoDescriptor)

        var recordMap: [String: DailyRecord] = [:]
        for record in records { recordMap[record.dateKey] = record }

        var draftMap: [String: NoteDraft] = [:]
        for draft in drafts { draftMap[draft.dateKey] = draft }

        var photoMap: [String: [NotePhotoAttachment]] = [:]
        for photo in photos {
            photoMap[photo.dateKey, default: []].append(photo)
        }

        let allKeys = Set(recordMap.keys).union(draftMap.keys).union(photoMap.keys)
        var result: [String: DailySnapshot] = [:]
        for key in allKeys {
            let dayPhotos = sortedPhotos(photoMap[key] ?? [])
            result[key] = makeSnapshot(
                dateKey: key,
                record: recordMap[key],
                draft: draftMap[key],
                photos: dayPhotos
            )
        }
        return result
    }

    func allSnapshots() throws -> [DailySnapshot] {
        let records = try modelContext.fetch(FetchDescriptor<DailyRecord>())
        let drafts = try modelContext.fetch(FetchDescriptor<NoteDraft>())
        let photos = try modelContext.fetch(FetchDescriptor<NotePhotoAttachment>())

        var recordMap: [String: DailyRecord] = [:]
        for record in records { recordMap[record.dateKey] = record }

        var draftMap: [String: NoteDraft] = [:]
        for draft in drafts { draftMap[draft.dateKey] = draft }

        var photoMap: [String: [NotePhotoAttachment]] = [:]
        for photo in photos {
            photoMap[photo.dateKey, default: []].append(photo)
        }

        let allKeys = Set(recordMap.keys).union(draftMap.keys).union(photoMap.keys)
        return allKeys
            .sorted(by: >)
            .map { key in
                makeSnapshot(
                    dateKey: key,
                    record: recordMap[key],
                    draft: draftMap[key],
                    photos: sortedPhotos(photoMap[key] ?? [])
                )
            }
    }

    // MARK: - Check-In (F02)

    func checkIn(expectedTodayKey: String, clock: ClockProviding) throws -> DailySnapshot {
        // Guard against rapid double-tap / re-entrant transactions (AC03)
        if isMutatingCheckIn {
            return try snapshot(for: expectedTodayKey)
        }
        isMutatingCheckIn = true
        defer { isMutatingCheckIn = false }

        let actualTodayKey = DateKeyService.todayKey(clock: clock)
        guard expectedTodayKey == actualTodayKey else {
            throw DailyError.dateChanged(expected: expectedTodayKey, current: actualTodayKey)
        }

        let settings = try loadOrInitializeSettings(clock: clock)
        // BR-05: Clock rolled back before trackingStartDate locks check-in
        if DateKeyService.compare(actualTodayKey, settings.trackingStartDate) == .orderedAscending {
            throw DailyError.clockBeforeTrackingStart
        }

        let existing = try fetchRecord(dateKey: actualTodayKey)
        // BR-01 & AC03: Already checked in -> idempotent, never overwrite checkInAt or throw duplicate error
        if let existing, existing.isCheckedIn {
            let draft = try fetchDraft(dateKey: actualTodayKey)
            let photos = try fetchPhotos(dateKey: actualTodayKey)
            return makeSnapshot(dateKey: actualTodayKey, record: existing, draft: draft, photos: photos)
        }

        let now = clock.now
        let tzId = clock.timeZone.identifier

        let record: DailyRecord
        if let existing {
            record = existing
            record.isCheckedIn = true
            record.checkInAt = now
            record.checkInTimeZone = tzId
            record.updatedAt = now
        } else {
            record = DailyRecord(
                dateKey: actualTodayKey,
                isCheckedIn: true,
                checkInAt: now,
                checkInTimeZone: tzId,
                createdAt: now,
                updatedAt: now
            )
            modelContext.insert(record)
        }

        try commitOrRollback()
        let draft = try fetchDraft(dateKey: actualTodayKey)
        let photos = try fetchPhotos(dateKey: actualTodayKey)
        return makeSnapshot(dateKey: actualTodayKey, record: record, draft: draft, photos: photos)
    }

    func cancelCheckIn(expectedTodayKey: String, clock: ClockProviding) throws -> DailySnapshot {
        if isMutatingCheckIn {
            return try snapshot(for: expectedTodayKey)
        }
        isMutatingCheckIn = true
        defer { isMutatingCheckIn = false }

        let actualTodayKey = DateKeyService.todayKey(clock: clock)
        guard expectedTodayKey == actualTodayKey else {
            throw DailyError.dateChanged(expected: expectedTodayKey, current: actualTodayKey)
        }

        guard let existing = try fetchRecord(dateKey: actualTodayKey) else {
            let draft = try fetchDraft(dateKey: actualTodayKey)
            let photos = try fetchPhotos(dateKey: actualTodayKey)
            return makeSnapshot(dateKey: actualTodayKey, record: nil, draft: draft, photos: photos)
        }

        let now = clock.now
        existing.isCheckedIn = false
        existing.checkInAt = nil
        existing.checkInTimeZone = nil
        existing.updatedAt = now

        // BR-10: Clean up empty record if no official note remains (trackingStartDate and photos are independent)
        if existing.isEmptyRecord {
            modelContext.delete(existing)
        }

        try commitOrRollback()
        let postRecord = try fetchRecord(dateKey: actualTodayKey)
        let draft = try fetchDraft(dateKey: actualTodayKey)
        let photos = try fetchPhotos(dateKey: actualTodayKey)
        return makeSnapshot(dateKey: actualTodayKey, record: postRecord, draft: draft, photos: photos)
    }

    // MARK: - Notes & Drafts (F03–F04)

    func saveNote(
        dateKey: String,
        title: String,
        content: String,
        clock: ClockProviding
    ) throws -> NoteSaveOutcome {
        let todayKey = DateKeyService.todayKey(clock: clock)
        // BR-06 & BR-09 & AC26: Never allow saving notes for a future date
        if DateKeyService.isFuture(dateKey, relativeTo: todayKey) {
            throw DailyError.futureDateNotAllowed
        }

        let existingRecord = try fetchRecord(dateKey: dateKey)
        let hasCommitted = existingRecord?.hasCommittedNote ?? false
        let validation = NoteValidator.validate(
            title: title,
            content: content,
            hasExistingCommittedNote: hasCommitted
        )

        let now = clock.now

        switch validation {
        case let .titleTooLong(count, max):
            throw DailyError.titleExceedsLimit(count: count, max: max)

        case let .contentTooLong(count, max):
            throw DailyError.contentExceedsLimit(count: count, max: max)

        case .emptyNew:
            // BR-08: Creating new note with both fields empty saves neither record nor draft
            if let existingDraft = try fetchDraft(dateKey: dateKey) {
                modelContext.delete(existingDraft)
                try commitOrRollback()
            }
            return .clearedEmptyNew

        case let .incompleteDraft(draftTitle, draftContent):
            // BR-08, AC15, AC16: Keep any previously committed note intact, persist draft separately
            if let existingDraft = try fetchDraft(dateKey: dateKey) {
                existingDraft.title = draftTitle
                existingDraft.content = draftContent
                existingDraft.updatedAt = now
            } else {
                let draft = NoteDraft(
                    dateKey: dateKey,
                    title: draftTitle,
                    content: draftContent,
                    updatedAt: now
                )
                modelContext.insert(draft)
            }
            try commitOrRollback()
            let updatedDraft = try fetchDraft(dateKey: dateKey)
            let photos = try fetchPhotos(dateKey: dateKey)
            return .savedDraft(makeSnapshot(dateKey: dateKey, record: existingRecord, draft: updatedDraft, photos: photos))

        case let .valid(optionalTitle, validContent):
            // Upsert official note and remove any stale draft in the same atomic transaction (PRD §11.1)
            let record: DailyRecord
            if let existingRecord {
                record = existingRecord
                let contentChanged = record.noteTitle != optionalTitle || record.noteContent != validContent
                if record.noteCreatedAt == nil {
                    record.noteCreatedAt = now
                    record.noteUpdatedAt = now
                } else if contentChanged {
                    record.noteUpdatedAt = now
                }
                record.noteTitle = optionalTitle
                record.noteContent = validContent
                record.updatedAt = now
            } else {
                record = DailyRecord(
                    dateKey: dateKey,
                    isCheckedIn: false,
                    checkInAt: nil,
                    checkInTimeZone: nil,
                    noteTitle: optionalTitle,
                    noteContent: validContent,
                    noteCreatedAt: now,
                    noteUpdatedAt: now,
                    createdAt: now,
                    updatedAt: now
                )
                modelContext.insert(record)
            }

            if let existingDraft = try fetchDraft(dateKey: dateKey) {
                modelContext.delete(existingDraft)
            }

            try commitOrRollback()
            let photos = try fetchPhotos(dateKey: dateKey)
            return .committed(makeSnapshot(dateKey: dateKey, record: record, draft: nil, photos: photos))
        }
    }

    func deleteNoteAndDraft(for dateKey: String) throws -> DailySnapshot {
        let existingRecord = try fetchRecord(dateKey: dateKey)
        let existingDraft = try fetchDraft(dateKey: dateKey)
        let existingPhotos = try fetchPhotos(dateKey: dateKey)

        if let existingDraft {
            modelContext.delete(existingDraft)
        }

        for photo in existingPhotos {
            modelContext.delete(photo)
        }

        if let existingRecord {
            existingRecord.noteTitle = nil
            existingRecord.noteContent = nil
            existingRecord.noteCreatedAt = nil
            existingRecord.noteUpdatedAt = nil
            existingRecord.updatedAt = Date()

            if existingRecord.isEmptyRecord {
                modelContext.delete(existingRecord)
            }
        }

        try commitOrRollback()

        let postRecord = try fetchRecord(dateKey: dateKey)
        return makeSnapshot(dateKey: dateKey, record: postRecord, draft: nil, photos: [])
    }

    // MARK: - Photo Attachments (Offline, On-Device SwiftData Binary Storage)

    func addPhotoAttachment(
        for dateKey: String,
        imageData: Data,
        clock: ClockProviding
    ) throws -> DailySnapshot {
        let todayKey = DateKeyService.todayKey(clock: clock)
        // BR-06 & BR-09 & AC26: Block adding photos to future dates
        if DateKeyService.isFuture(dateKey, relativeTo: todayKey) {
            throw DailyError.futureDateNotAllowed
        }

        let existingPhotos = try fetchPhotos(dateKey: dateKey)
        guard existingPhotos.count < NoteConstraints.maxPhotosPerDay else {
            throw DailyError.photoLimitExceeded(max: NoteConstraints.maxPhotosPerDay)
        }

        let payload = try photoProcessor.process(rawImageData: imageData)
        let nextOrder = (existingPhotos.map(\.sortOrder).max() ?? -1) + 1

        let attachment = NotePhotoAttachment(
            id: UUID(),
            dateKey: dateKey,
            imageData: payload.jpegData,
            thumbnailData: payload.thumbnailData,
            createdAt: clock.now,
            pixelWidth: payload.pixelWidth,
            pixelHeight: payload.pixelHeight,
            byteSize: payload.jpegData.count,
            sortOrder: nextOrder
        )
        modelContext.insert(attachment)
        try commitOrRollback()

        return try snapshot(for: dateKey)
    }

    func removePhotoAttachment(id: UUID, dateKey: String) throws -> DailySnapshot {
        let descriptor = FetchDescriptor<NotePhotoAttachment>(
            predicate: #Predicate { $0.id == id && $0.dateKey == dateKey }
        )
        guard let existing = try modelContext.fetch(descriptor).first else {
            return try snapshot(for: dateKey)
        }

        modelContext.delete(existing)
        try commitOrRollback()
        return try snapshot(for: dateKey)
    }

    // MARK: - Internal Helpers

    private func fetchSettingsModel() throws -> UserSettings? {
        let key = UserSettings.defaultSingletonKey
        let descriptor = FetchDescriptor<UserSettings>(
            predicate: #Predicate { $0.singletonKey == key }
        )
        return try modelContext.fetch(descriptor).first
    }

    private func fetchRecord(dateKey: String) throws -> DailyRecord? {
        let descriptor = FetchDescriptor<DailyRecord>(
            predicate: #Predicate { $0.dateKey == dateKey }
        )
        return try modelContext.fetch(descriptor).first
    }

    private func fetchDraft(dateKey: String) throws -> NoteDraft? {
        let descriptor = FetchDescriptor<NoteDraft>(
            predicate: #Predicate { $0.dateKey == dateKey }
        )
        return try modelContext.fetch(descriptor).first
    }

    private func fetchPhotos(dateKey: String) throws -> [NotePhotoAttachment] {
        let descriptor = FetchDescriptor<NotePhotoAttachment>(
            predicate: #Predicate { $0.dateKey == dateKey }
        )
        let photos = try modelContext.fetch(descriptor)
        return sortedPhotos(photos)
    }

    private func sortedPhotos(_ photos: [NotePhotoAttachment]) -> [NotePhotoAttachment] {
        photos.sorted { lhs, rhs in
            if lhs.sortOrder != rhs.sortOrder {
                return lhs.sortOrder < rhs.sortOrder
            }
            return lhs.createdAt < rhs.createdAt
        }
    }

    private func commitOrRollback() throws {
        if shouldSimulateCommitFailure {
            modelContext.rollback()
            throw DailyError.persistenceFailed
        }
        do {
            try modelContext.save()
            dataRevision += 1
        } catch {
            modelContext.rollback()
            throw DailyError.persistenceFailed
        }
    }

    private func makeSnapshot(
        dateKey: String,
        record: DailyRecord?,
        draft: NoteDraft?,
        photos: [NotePhotoAttachment] = []
    ) -> DailySnapshot {
        let photoSnapshots = photos.map { attachment in
            NotePhotoSnapshot(
                id: attachment.id,
                dateKey: attachment.dateKey,
                imageData: attachment.imageData,
                thumbnailData: attachment.thumbnailData,
                createdAt: attachment.createdAt,
                pixelWidth: attachment.pixelWidth,
                pixelHeight: attachment.pixelHeight,
                byteSize: attachment.byteSize,
                sortOrder: attachment.sortOrder
            )
        }
        return DailySnapshot(
            dateKey: dateKey,
            isCheckedIn: record?.isCheckedIn ?? false,
            checkInAt: record?.checkInAt,
            checkInTimeZone: record?.checkInTimeZone,
            noteTitle: record?.noteTitle,
            noteContent: record?.noteContent,
            noteCreatedAt: record?.noteCreatedAt,
            noteUpdatedAt: record?.noteUpdatedAt,
            draftTitle: draft?.title,
            draftContent: draft?.content,
            draftUpdatedAt: draft?.updatedAt,
            photos: photoSnapshots
        )
    }
}

private extension UserSettings {
    var asSnapshot: UserSettingsSnapshot {
        UserSettingsSnapshot(
            trackingStartDate: trackingStartDate,
            theme: theme,
            language: language,
            schemaVersion: schemaVersion,
            checkInReminderEnabled: checkInReminderEnabled,
            checkInReminderHour: checkInReminderHour,
            checkInReminderMinute: checkInReminderMinute,
            noteReminderEnabled: noteReminderEnabled,
            noteReminderHour: noteReminderHour,
            noteReminderMinute: noteReminderMinute,
            biometricLockEnabled: biometricLockEnabled
        )
    }
}
