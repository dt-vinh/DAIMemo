import XCTest

final class DailyUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()
    }

    /// Critical Flow 1 (AC01, AC02, AC04, AC05): Check in on Today, cancel with alert dismissal, then confirm cancel.
    func testCheckInAndConfirmedCancellationFlow() throws {
        let checkInButton = app.buttons["today_checkin_button"]
        XCTAssertTrue(checkInButton.waitForExistence(timeout: 3))
        checkInButton.tap()

        let cancelButton = app.buttons["today_cancel_checkin_button"]
        XCTAssertTrue(cancelButton.waitForExistence(timeout: 3))

        // AC04: Cancel alert dismissal preserves check-in
        cancelButton.tap()
        app.alerts.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(cancelButton.exists)

        // AC05: Confirming cancel resets to unchecked
        cancelButton.tap()
        app.alerts.buttons.element(boundBy: 1).tap()
        XCTAssertTrue(checkInButton.waitForExistence(timeout: 3))
    }

    /// Critical Flow 2 (AC11, AC12, AC17, AC18): Create note, flush on Done, verify preview, and delete independently.
    func testNoteCreateFlushAndDeleteFlow() throws {
        app.buttons["today_create_note_button"].tap()

        let titleField = app.textFields["note_title_field"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 3))
        titleField.tap()
        titleField.typeText("Kế hoạch trong ngày")

        let contentEditor = app.textViews["note_content_editor"]
        contentEditor.tap()
        contentEditor.typeText("Học tiếng Đức\nHoàn thành công việc")

        // Tap Done immediately (AC18 flush before 500ms)
        app.buttons["note_done_button"].tap()

        let previewCard = app.buttons["today_note_preview_card"]
        XCTAssertTrue(previewCard.waitForExistence(timeout: 3))
        previewCard.tap()

        app.buttons["note_delete_button"].tap()
        app.alerts.buttons.element(boundBy: 1).tap()
        XCTAssertTrue(app.buttons["today_create_note_button"].waitForExistence(timeout: 3))
    }

    /// Critical Flow 3 (AC19, AC23): Navigate Calendar -> Detail -> Settings appearance & language.
    func testCalendarAndSettingsNavigation() throws {
        app.tabBars.buttons.element(boundBy: 1).tap()
        XCTAssertTrue(app.buttons["calendar_today_button"].waitForExistence(timeout: 3))
        app.buttons["calendar_view_detail_button"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.tabBars.buttons.element(boundBy: 2).tap()
        XCTAssertTrue(app.buttons["settings_language_picker"].waitForExistence(timeout: 3))
    }
}
