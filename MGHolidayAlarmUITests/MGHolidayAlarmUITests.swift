//
//  MGHolidayAlarmUITests.swift
//  MGHolidayAlarmUITests
//
//  Created by Nicky on 2026/12/18.
//

import XCTest

final class MGHolidayAlarmUITests: XCTestCase {
    @MainActor
    func testCalendarShowsDayBadgesAndSelectionFollowsMonth() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let calendarTab = app.buttons["日历"]
        XCTAssertTrue(calendarTab.waitForExistence(timeout: 10))
        calendarTab.tap()
        let calendar = Calendar.current
        let today = Date.now
        func key(_ date: Date) -> String {
            let parts = calendar.dateComponents([.year, .month, .day], from: date)
            return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
        }
        let todayButton = app.buttons["calendarDay-\(key(today))"]
        XCTAssertTrue(todayButton.waitForExistence(timeout: 5))
        XCTAssertTrue(todayButton.label.contains("班") || todayButton.label.contains("休"))
        app.buttons["nextMonth"].tap()
        let next = try XCTUnwrap(calendar.date(byAdding: .month, value: 1, to: today))
        let nextButton = app.buttons["calendarDay-\(key(next))"]
        XCTAssertTrue(nextButton.waitForExistence(timeout: 5))
        XCTAssertTrue(nextButton.isSelected)
        app.buttons["calendarToday"].tap()
        XCTAssertTrue(todayButton.waitForExistence(timeout: 5))
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "班休月历"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testAlarmEditorCanOpenAndCancel() {
        let app = XCUIApplication()
        app.launch()
        let add = app.buttons["addAlarm"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        XCTAssertTrue(app.textFields["alarmLabel"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["saveAlarm"].exists)
        app.buttons["取消"].tap()
        XCTAssertTrue(add.waitForExistence(timeout: 5))
    }
}
