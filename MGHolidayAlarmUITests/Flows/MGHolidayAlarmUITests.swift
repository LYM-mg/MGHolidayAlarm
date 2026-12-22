//
//  MGHolidayAlarmUITests.swift
//  MGHolidayAlarmUITests
//
//  Created by Nicky on 2026/12/18.
//

import XCTest

final class MGHolidayAlarmUITests: XCTestCase {
    @MainActor
    private func isolatedApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["UI_TEST_ISOLATE_ALARMS"] = "1"
        return app
    }

    @MainActor
    func testVacationRequiresSelectionAndClosesWithoutSaving() {
        continueAfterFailure = false
        let app = isolatedApp()
        app.launchEnvironment["UI_TEST_LANGUAGE"] = "en"
        app.launch()
        let vacation = app.buttons["openVacation"]
        XCTAssertTrue(vacation.waitForExistence(timeout: 10))
        waitUntilReady(vacation)
        vacation.tap()
        let save = app.buttons["saveVacation"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["removeVacation"].exists)
        XCTAssertFalse(save.isEnabled)
        let close = app.buttons["closeVacation"]
        XCTAssertTrue(close.exists)
        close.tap()
        XCTAssertTrue(vacation.waitForExistence(timeout: 5))
        XCTAssertFalse(save.exists)
    }

    @MainActor
    func testLanguageAndAppearancePersist() {
        continueAfterFailure = false
        let app = isolatedApp()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["UI_TEST_LANGUAGE"] = "reset"
        app.launch()
        XCTAssertTrue(app.buttons["设置"].waitForExistence(timeout: 10))
        app.buttons["设置"].tap()
        XCTAssertTrue(app.buttons["appAppearance"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["appAppearance"].label.contains("跟随系统"))
        app.buttons["appAppearance"].tap()
        XCTAssertTrue(app.buttons["appearance-dark"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["appearance-dark"].label, "深色")
        app.buttons["appearance-dark"].tap()
        app.buttons["appLanguage"].tap()
        app.buttons["English"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["appAppearance"].label.contains("Dark"))
        app.terminate()
        app.launchEnvironment.removeValue(forKey: "UI_TEST_LANGUAGE")
        app.launch()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 10))
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["appAppearance"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["appAppearance"].label.contains("Dark"))
        app.buttons["appLanguage"].tap()
        app.buttons["繁體中文"].tap()
        XCTAssertTrue(app.navigationBars["設定"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["appAppearance"].label.contains("深色"))
        app.buttons["appAppearance"].tap()
        app.buttons["appearance-light"].tap()
        XCTAssertTrue(app.buttons["appAppearance"].label.contains("淺色"))
        app.buttons["appAppearance"].tap()
        app.buttons["appearance-system"].tap()
        XCTAssertTrue(app.buttons["appAppearance"].label.contains("跟隨系統"))
    }

    @MainActor
    func testSimplifiedChineseFlows() throws { try exercise(language: "zh-Hans", calendarTitle: "日历", soundsTitle: "铃声", minutes: "15 分钟", badges: ["班", "休"]) }

    @MainActor
    func testTraditionalChineseFlows() throws { try exercise(language: "zh-Hant", calendarTitle: "日曆", soundsTitle: "鈴聲", minutes: "15 分鐘", badges: ["班", "休"]) }

    @MainActor
    func testEnglishFlows() throws { try exercise(language: "en", calendarTitle: "Calendar", soundsTitle: "Sounds", minutes: "15 min", badges: ["Work", "Off"]) }

    @MainActor
    private func exercise(language: String, calendarTitle: String, soundsTitle: String, minutes: String, badges: [String]) throws {
        continueAfterFailure = false
        let app = isolatedApp()
        app.launchEnvironment["UI_TEST_LANGUAGE"] = language
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language == "en" ? "en_US" : language == "zh-Hant" ? "zh_TW" : "zh_CN"]
        app.launch()
        let addButton = app.buttons["addAlarm"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 10))
        waitUntilReady(addButton)
        addButton.tap()
        XCTAssertTrue(app.textFields["alarmLabel"].waitForExistence(timeout: 5))
        let snooze = app.buttons["snoozeMinutes"]
        for _ in 0..<4 {
            if snooze.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(snooze.exists)
        snooze.tap()
        let option = app.descendants(matching: .any).matching(identifier: minutes).firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()
        app.buttons["cancelAlarm"].tap()

        let calendarTab = app.buttons[calendarTitle]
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
        XCTAssertTrue(badges.contains { todayButton.label.contains($0) })
        app.swipeLeft()
        let next = try XCTUnwrap(calendar.date(byAdding: .month, value: 1, to: today))
        let nextButton = app.buttons["calendarDay-\(key(next))"]
        XCTAssertTrue(nextButton.waitForExistence(timeout: 5))
        XCTAssertTrue(nextButton.isSelected)
        app.swipeRight()
        XCTAssertTrue(todayButton.waitForExistence(timeout: 5))
        XCTAssertTrue(todayButton.isSelected)
        app.buttons["calendarToday"].tap()
        XCTAssertTrue(todayButton.waitForExistence(timeout: 5))
        app.buttons["calendarJumpDate"].tap()
        XCTAssertTrue(app.buttons["calendarConfirmJump"].waitForExistence(timeout: 5))
        app.buttons["calendarCancelJump"].tap()
        XCTAssertTrue(todayButton.waitForExistence(timeout: 5))
        XCTAssertTrue(todayButton.isSelected)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Calendar-\(language)"
        attachment.lifetime = .keepAlways
        self.add(attachment)
        app.buttons[soundsTitle].tap()
        XCTAssertTrue(app.buttons["importAudio"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["openRecorder"].exists)
    }
    private func waitUntilReady(_ element: XCUIElement) {
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND enabled == true AND hittable == true"), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 15), .completed, "Button did not become ready: \(element.debugDescription)")
    }

}
