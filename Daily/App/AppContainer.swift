import Foundation
import Observation
import SwiftData

/// Root dependency container initializing SwiftData safely without ever silently wiping data on store error (PRD §3.2, MSG-09).
@Observable
@MainActor
final class AppContainer {
    enum LaunchState {
        case ready
        case storeInitializationFailed
    }

    let clock: ClockProviding
    let localization: LocalizationService
    let reminderScheduler: ReminderSchedulerService
    let biometricAuth: BiometricAuthService
    let widgetSync: WidgetSyncService
    let photoProcessor: PhotoProcessingProtocol
    private(set) var modelContainer: ModelContainer?
    private(set) var repository: SwiftDataDailyRepository?
    private(set) var settings: UserSettingsSnapshot?
    private(set) var launchState: LaunchState = .storeInitializationFailed

    private let inMemory: Bool

    init(
        clock: ClockProviding = SystemClock(),
        inMemory: Bool = false,
        biometricAuth: BiometricAuthService = BiometricAuthService(),
        widgetSync: WidgetSyncService = WidgetSyncService(),
        photoProcessor: PhotoProcessingProtocol = OnDevicePhotoProcessor()
    ) {
        self.clock = clock
        self.inMemory = inMemory
        self.localization = LocalizationService(language: .vi)
        self.reminderScheduler = ReminderSchedulerService()
        self.biometricAuth = biometricAuth
        self.widgetSync = widgetSync
        self.photoProcessor = photoProcessor
        initializeStore()
    }

    /// Initializes the local SwiftData store. If it fails, exposes `.storeInitializationFailed` so the user can retry (PRD §3.2).
    func initializeStore() {
        do {
            let schema = Schema([
                DailyRecord.self,
                NoteDraft.self,
                NotePhotoAttachment.self,
                UserSettings.self
            ])
            let configuration = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: inMemory,
                allowsSave: true,
                cloudKitDatabase: .none // Strict offline storage per PRD §2.3 & NFR-01
            )
            let container = try ModelContainer(for: schema, configurations: [configuration])
            let context = ModelContext(container)
            let repo = SwiftDataDailyRepository(
                modelContext: context,
                photoProcessor: photoProcessor
            )
            let loadedSettings = try repo.loadOrInitializeSettings(clock: clock)

            self.modelContainer = container
            self.repository = repo
            self.settings = loadedSettings
            self.localization.language = loadedSettings.language
            self.biometricAuth.configureForLaunch(
                isProtectionEnabled: loadedSettings.biometricLockEnabled
            )
            self.launchState = .ready
            syncReminders()
            syncWidgets()
        } catch {
            // Never create a fallback empty store silently (PRD §3.2, §12.3, MSG-09).
            self.launchState = .storeInitializationFailed
        }
    }

    func updateTheme(_ theme: AppTheme) throws {
        guard let repository else { throw DailyError.storeInitializationFailed }
        let updated = try repository.updateAppearance(theme)
        self.settings = updated
    }

    func updateLanguage(_ language: AppLanguage) throws {
        guard let repository else { throw DailyError.storeInitializationFailed }
        let updated = try repository.updateLanguage(language)
        self.settings = updated
        self.localization.language = updated.language
        syncReminders()
        syncWidgets()
    }

    func updateReminders(
        checkInEnabled: Bool,
        checkInHour: Int,
        checkInMinute: Int,
        noteEnabled: Bool,
        noteHour: Int,
        noteMinute: Int
    ) throws {
        guard let repository else { throw DailyError.storeInitializationFailed }
        let updated = try repository.updateReminders(
            checkInEnabled: checkInEnabled,
            checkInHour: checkInHour,
            checkInMinute: checkInMinute,
            noteEnabled: noteEnabled,
            noteHour: noteHour,
            noteMinute: noteMinute
        )
        self.settings = updated
        Task {
            if checkInEnabled || noteEnabled {
                _ = await reminderScheduler.requestPermissionIfNeeded()
            }
            await performReminderSync()
        }
    }

    /// Verifies identity via LocalAuthentication before enabling or disabling biometric protection.
    @discardableResult
    func setBiometricLockEnabled(_ enabled: Bool) async throws -> Bool {
        guard let repository else { throw DailyError.storeInitializationFailed }
        let reasonKey = enabled ? "security.reason_enable" : "security.reason_disable"
        let verified = await biometricAuth.verifyBeforeChangingSetting(
            enabling: enabled,
            localizedReason: localization.string(reasonKey)
        )
        guard verified else {
            return false
        }
        let updated = try repository.updateBiometricLock(enabled)
        self.settings = updated
        return true
    }

    func syncReminders() {
        Task {
            await performReminderSync()
        }
    }

    func syncWidgets() {
        guard let repository, let settings else { return }
        widgetSync.sync(repository: repository, settings: settings, clock: clock)
    }

    private func performReminderSync() async {
        guard let repository, let settings else { return }
        let todayKey = DateKeyService.todayKey(clock: clock)
        let todaySnap = try? repository.snapshot(for: todayKey)
        await reminderScheduler.syncSchedule(
            settings: settings,
            todaySnapshot: todaySnap,
            clock: clock,
            localization: localization
        )
    }

    static var preview: AppContainer {
        AppContainer(clock: SystemClock(), inMemory: true)
    }
}
