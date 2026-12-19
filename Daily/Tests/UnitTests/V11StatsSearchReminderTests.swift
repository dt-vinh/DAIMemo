import Foundation
import SwiftData
import XCTest
@testable import Daily

@MainActor
final class V11StatsSearchReminderTests: XCTestCase {
    private var container: ModelContainer!
    private var repository: SwiftDataDailyRepository!

    override func setUp() async throws {
        let schema = Schema([DailyRecord.self, NoteDraft.self, NotePhotoAttachment.self, UserSettings.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        container = try ModelContainer(for: schema, configurations: [config])
        repository = SwiftDataDailyRepository(modelContext: ModelContext(container))
    }

    override func tearDown() async throws {
        repository = nil
        container = nil
    }

    func testStatisticsMatchesPrdSection8And131Formulas() throws {
        // Tracking start: 2026-12-13, Today: 2026-12-19 (7 tracked days)
        let tz = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        let startClock = MockClock(iso8601: "2026-12-13T01:15:00Z", timeZone: tz)
        _ = try repository.loadOrInitializeSettings(clock: startClock)

        for day in 13...19 {
            let dayClock = MockClock(
                iso8601: String(format: "2026-12-%02dT01:15:00Z", day),
                timeZone: tz
            )
            _ = try repository.checkIn(
                expectedTodayKey: String(format: "2026-12-%02d", day),
                clock: dayClock
            )
        }

        let todayClock = MockClock(iso8601: "2026-12-19T01:20:00Z", timeZone: tz)
        _ = try repository.saveNote(dateKey: "2026-12-19", title: "Kế hoạch", content: "Học tiếng Đức", clock: todayClock)
        _ = try repository.saveNote(dateKey: "2026-12-18", title: "Nhật ký", content: "Ôn tiếng Đức Unit 9", clock: todayClock)
        _ = try repository.saveNote(dateKey: "2026-12-05", title: "Trước bắt đầu", content: "Ghi chú quá khứ", clock: todayClock)
        // Draft must not be counted in daysWithNotes
        _ = try repository.saveNote(dateKey: "2026-12-15", title: "Nháp", content: "   ", clock: todayClock)

        let settings = try repository.loadOrInitializeSettings(clock: todayClock)
        let all = try repository.allSnapshots()
        let stats = StatisticsService.compute(
            snapshots: all,
            trackingStartDate: settings.trackingStartDate,
            period: .month(year: 2026, month: 12),
            clock: todayClock
        )

        XCTAssertEqual(stats.requiredDays, 7)
        XCTAssertEqual(stats.checkedInDays, 7)
        XCTAssertEqual(stats.missedDays, 0)
        XCTAssertEqual(stats.formattedRate, "100%")
        XCTAssertEqual(stats.currentStreak, 7)
        XCTAssertEqual(stats.longestStreak, 7)
        XCTAssertEqual(stats.daysWithNotes, 3) // Includes 2026-12-05 pre-tracking note; excludes draft

        // Future period denominator = 0 -> "—" while streaks remain all-time (7)
        let futureStats = StatisticsService.compute(
            snapshots: all,
            trackingStartDate: settings.trackingStartDate,
            period: .month(year: 2027, month: 1),
            clock: todayClock
        )
        XCTAssertEqual(futureStats.requiredDays, 0)
        XCTAssertEqual(futureStats.formattedRate, "—")
        XCTAssertEqual(futureStats.currentStreak, 7)
    }

    func testNoteSearchVietnameseDiacriticsAndDateFilter() throws {
        let tz = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        let clock = MockClock(iso8601: "2026-12-19T01:20:00Z", timeZone: tz)
        _ = try repository.loadOrInitializeSettings(clock: clock)

        _ = try repository.saveNote(dateKey: "2026-12-19", title: "Kế hoạch", content: "Học tiếng Đức", clock: clock)
        _ = try repository.saveNote(dateKey: "2026-12-18", title: "Đọc sách", content: "Ôn tiếng ĐỨC Unit 9", clock: clock)
        _ = try repository.saveNote(dateKey: "2026-12-15", title: "Nháp tiếng Đức", content: "  ", clock: clock)
        _ = try repository.checkIn(expectedTodayKey: "2026-12-19", clock: clock)

        let all = try repository.allSnapshots()
        let hits = try NoteSearchService.search(snapshots: all, query: "tieng duc")
        XCTAssertEqual(hits.map(\.dateKey), ["2026-12-19", "2026-12-18"])

        let dHits = try NoteSearchService.search(snapshots: all, query: "doc sach")
        XCTAssertEqual(dHits.map(\.dateKey), ["2026-12-18"])

        XCTAssertThrowsError(
            try NoteSearchService.search(
                snapshots: all,
                query: "",
                fromDateKey: "2026-12-19",
                toDateKey: "2026-12-10"
            )
        ) { error in
            XCTAssertEqual(error as? DailyError, .invalidDateRange)
        }
    }

    func testReminderPlanner14DayWindowAndCompletionSkip() throws {
        let tz = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        // 2026-12-19 07:30 ICT (before 08:00 check-in reminder and 21:00 note reminder)
        let morningClock = MockClock(iso8601: "2026-12-19T00:30:00Z", timeZone: tz)
        _ = try repository.loadOrInitializeSettings(clock: morningClock)
        let settings = try repository.updateReminders(
            checkInEnabled: true,
            checkInHour: 8,
            checkInMinute: 0,
            noteEnabled: true,
            noteHour: 21,
            noteMinute: 0
        )

        // Denied permission schedules zero notifications
        let denied = ReminderSchedulePlanner.plan(
            settings: settings,
            todaySnapshot: nil,
            permission: .denied,
            clock: morningClock
        )
        XCTAssertTrue(denied.isEmpty)

        // Authorized before completion schedules 14 + 14 = 28 requests
        let planned = ReminderSchedulePlanner.plan(
            settings: settings,
            todaySnapshot: nil,
            permission: .authorized,
            clock: morningClock
        )
        XCTAssertEqual(planned.count, 28)
        XCTAssertEqual(planned.first?.id, "daily.reminder.checkIn.2026-12-19")

        // After today's check-in, today's check-in reminder is omitted (13 + 14 = 27)
        let todaySnap = try repository.checkIn(expectedTodayKey: "2026-12-19", clock: morningClock)
        let afterCheckIn = ReminderSchedulePlanner.plan(
            settings: settings,
            todaySnapshot: todaySnap,
            permission: .authorized,
            clock: morningClock
        )
        XCTAssertEqual(afterCheckIn.count, 27)
        XCTAssertFalse(afterCheckIn.contains { $0.id == "daily.reminder.checkIn.2026-12-19" })
    }
}
