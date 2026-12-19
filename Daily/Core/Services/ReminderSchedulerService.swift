import Foundation
import Observation
import UserNotifications

enum ReminderKind: String, CaseIterable, Sendable {
    case checkIn
    case note

    var identifierPrefix: String {
        "daily.reminder.\(rawValue)."
    }

    func requestIdentifier(for dateKey: String) -> String {
        "\(identifierPrefix)\(dateKey)"
    }
}

enum NotificationPermissionState: String, Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
}

/// Deep-link target emitted when a user taps a local reminder notification (PRD §13.3).
/// Tapping any reminder (even an old one) always targets today and never auto-checks-in or auto-saves.
enum ReminderDeepLink: Equatable, Sendable {
    case openToday
    case openTodayNotePrompt
}

struct PlannedReminder: Equatable, Sendable {
    let id: String
    let kind: ReminderKind
    let dateKey: String
    let fireDate: Date
    let hour: Int
    let minute: Int
}

/// Pure 14-day rolling one-shot local reminder planner (PRD §13.3).
/// Handles DST gaps safely via Calendar.nextDate without duplicate notifications.
struct ReminderSchedulePlanner: Sendable {
    static let defaultHorizonDays = 14

    static func plan(
        settings: UserSettingsSnapshot,
        todaySnapshot: DailySnapshot?,
        permission: NotificationPermissionState,
        clock: ClockProviding,
        horizonDays: Int = defaultHorizonDays
    ) -> [PlannedReminder] {
        guard permission == .authorized else { return [] }

        let timeZone = clock.timeZone
        let calendar = DateKeyService.gregorianCalendar(timeZone: timeZone)
        let now = clock.now
        let todayKey = DateKeyService.todayKey(clock: clock)

        var planned: [PlannedReminder] = []

        func appendRequests(
            kind: ReminderKind,
            enabled: Bool,
            hour: Int,
            minute: Int,
            isCompletedToday: Bool
        ) {
            guard enabled else { return }

            for offset in 0..<horizonDays {
                guard let targetKey = DateKeyService.addingDays(offset, to: todayKey, timeZone: timeZone),
                      let dayStart = DateKeyService.date(from: targetKey, timeZone: timeZone)
                else {
                    continue
                }

                if offset == 0, isCompletedToday {
                    continue
                }

                // DST-safe resolution: if local hour:minute falls in a spring-forward gap,
                // `.nextTime` advances cleanly to the next valid local instant on that day.
                let matching = DateComponents(hour: hour, minute: minute, second: 0)
                let baseAnchor = dayStart.addingTimeInterval(-1)
                guard let fireDate = calendar.nextDate(
                    after: baseAnchor,
                    matching: matching,
                    matchingPolicy: .nextTime,
                    repeatedTimePolicy: .first,
                    direction: .forward
                ) else {
                    continue
                }

                // Ensure the resolved time hasn't spilled into the next day and is strictly in the future
                guard DateKeyService.dateKey(for: fireDate, timeZone: timeZone) == targetKey,
                      fireDate > now
                else {
                    continue
                }

                planned.append(
                    PlannedReminder(
                        id: kind.requestIdentifier(for: targetKey),
                        kind: kind,
                        dateKey: targetKey,
                        fireDate: fireDate,
                        hour: hour,
                        minute: minute
                    )
                )
            }
        }

        appendRequests(
            kind: .checkIn,
            enabled: settings.checkInReminderEnabled,
            hour: settings.checkInReminderHour,
            minute: settings.checkInReminderMinute,
            isCompletedToday: todaySnapshot?.isCheckedIn == true
        )

        appendRequests(
            kind: .note,
            enabled: settings.noteReminderEnabled,
            hour: settings.noteReminderHour,
            minute: settings.noteReminderMinute,
            isCompletedToday: todaySnapshot?.hasCommittedNote == true
        )

        return planned
    }
}

/// Manages iOS UserNotifications authorization, 14-day one-shot scheduling, and notification tap routing (PRD §13.3).
@Observable
@MainActor
final class ReminderSchedulerService: NSObject {
    private let center: UNUserNotificationCenter
    private(set) var permissionState: NotificationPermissionState = .notDetermined
    private(set) var scheduledCount: Int = 0
    var pendingDeepLink: ReminderDeepLink?

    override init() {
        self.center = UNUserNotificationCenter.current()
        super.init()
        self.center.delegate = self
    }

    func refreshPermissionStatus() async -> NotificationPermissionState {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            permissionState = .authorized
        case .denied:
            permissionState = .denied
        case .notDetermined:
            permissionState = .notDetermined
        @unknown default:
            permissionState = .notDetermined
        }
        return permissionState
    }

    func requestPermissionIfNeeded() async -> NotificationPermissionState {
        let current = await refreshPermissionStatus()
        guard current == .notDetermined else { return current }
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            permissionState = granted ? .authorized : .denied
        } catch {
            permissionState = .denied
        }
        return permissionState
    }

    /// Reconciles all pending Daily local notifications against current settings, completion state, and timezone.
    func syncSchedule(
        settings: UserSettingsSnapshot,
        todaySnapshot: DailySnapshot?,
        clock: ClockProviding,
        localization: LocalizationService
    ) async {
        let currentPermission = await refreshPermissionStatus()
        let pendingRequests = await center.pendingNotificationRequests()
        let dailyIds = pendingRequests
            .map(\.identifier)
            .filter {
                $0.hasPrefix(ReminderKind.checkIn.identifierPrefix)
                    || $0.hasPrefix(ReminderKind.note.identifierPrefix)
            }
        if !dailyIds.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: dailyIds)
        }

        let plan = ReminderSchedulePlanner.plan(
            settings: settings,
            todaySnapshot: todaySnapshot,
            permission: currentPermission,
            clock: clock
        )

        let calendar = DateKeyService.gregorianCalendar(timeZone: clock.timeZone)
        for item in plan {
            let content = UNMutableNotificationContent()
            content.title = localization.string("app.name")
            content.body = item.kind == .checkIn
                ? localization.string("msg.reminder_checkin")
                : localization.string("msg.reminder_note")
            content.sound = .default
            content.userInfo = [
                "reminderKind": item.kind.rawValue,
                "dateKey": item.dateKey
            ]

            let comps = calendar.dateComponents(
                [.year, .month, .day, .hour, .minute, .second],
                from: item.fireDate
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(
                identifier: item.id,
                content: content,
                trigger: trigger
            )
            try? await center.add(request)
        }

        scheduledCount = plan.count
    }

    func consumeDeepLink() -> ReminderDeepLink? {
        defer { pendingDeepLink = nil }
        return pendingDeepLink
    }
}

extension ReminderSchedulerService: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let rawKind = response.notification.request.content.userInfo["reminderKind"] as? String
        await MainActor.run {
            if rawKind == ReminderKind.note.rawValue {
                self.pendingDeepLink = .openTodayNotePrompt
            } else {
                self.pendingDeepLink = .openToday
            }
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
