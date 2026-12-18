//
//  MGHolidayAlarmUITests.swift
//  MGHolidayAlarmUITests
//
//  Created by 刘远明 on 2026/12/18.
//

import XCTest

final class MGHolidayAlarmUITests: XCTestCase {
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
