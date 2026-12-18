import Foundation
import Testing
@testable import MGHolidayAlarm

@MainActor
struct CalendarWidgetTests {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return value
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private var now: Date { date(2026, 12, 31, hour: 12) }
    private var engine: HolidayEngine {
        HolidayEngine(datasets: [
            HolidayDataset(region: .cn, year: 2026, source: "fixture", days: []),
            HolidayDataset(region: .cn, year: 2027, source: "fixture", days: [
                HolidayRecord(date: "2027-01-01", name: "元旦", isOffDay: true),
                HolidayRecord(date: "2027-01-02", name: "补班示例", isOffDay: false)
            ])
        ], calendar: calendar)
    }

    private var snapshot: WidgetSnapshot {
        WidgetSnapshot(updatedAt: now, timeZoneID: calendar.timeZone.identifier,
            authorized: true, verified: true,
            alarms: [WidgetAlarm(id: UUID(), date: now.addingTimeInterval(60), label: "通勤")],
            holidays: [WidgetHoliday(date: date(2027, 1, 1), name: "元旦")],
            regionName: "中国大陆", holidayCoverageEnd: date(2028, 1, 1))
    }

    @Test func monthGridStartsOnMondayAndPadsSundayStart() {
        let grid = engine.monthDays(containing: date(2026, 2, 15))
        #expect(grid.count == 35)
        #expect(grid.prefix(6).allSatisfy { $0 == nil })
        #expect(grid[6] == date(2026, 2, 1))
        #expect(grid.compactMap { $0 }.count == 28)
    }

    @Test func leapYearAndSixWeekMonthHaveAllDates() {
        #expect(engine.monthDays(containing: date(2028, 2, 1)).compactMap { $0 }.count == 29)
        #expect(engine.monthDays(containing: date(2026, 3, 1)).count == 42)
    }

    @Test func outlookCrossesYearAndExcludesWeekendsAndMakeupDays() {
        let outlook = engine.holidayOutlook(region: .cn, from: date(2026, 12, 26), days: 15)
        #expect(outlook.holidays.count == 1)
        #expect(outlook.holidays.first?.date == date(2027, 1, 1))
        #expect(outlook.holidays.first?.name == "元旦")
    }

    @Test func outlookStopsAtMissingCoverageInsteadOfSkippingYear() {
        let missing = HolidayEngine(datasets: [engine.datasets[1]], calendar: calendar)
        let result = missing.holidayOutlook(region: .cn, from: now)
        #expect(result.holidays.isEmpty)
        #expect(result.coverageEnd == nil)
    }

    @Test func holidayCountdownUsesCalendarDaysAndIncludesToday() {
        #expect(snapshot.daysUntilHoliday(at: now, calendar: calendar) == 1)
        #expect(snapshot.daysUntilHoliday(at: date(2027, 1, 1, hour: 23), calendar: calendar) == 0)
        #expect(snapshot.nextHoliday(at: date(2027, 1, 2), calendar: calendar) == nil)
    }

    @Test func noHolidayAfterCoverageExpiresOrTimeZoneChanges() {
        #expect(snapshot.nextHoliday(at: date(2028, 1, 1), calendar: calendar) == nil)
        var other = calendar
        other.timeZone = TimeZone(secondsFromGMT: 0)!
        #expect(snapshot.nextHoliday(at: now, calendar: other) == nil)
    }

    @Test func nextAlarmSkipsExpiredAndInvalidSchedules() {
        var value = snapshot
        let zone = calendar.timeZone.identifier
        #expect(value.nextAlarm(at: now, timeZoneID: zone) != nil)
        #expect(value.nextAlarm(at: now.addingTimeInterval(60), timeZoneID: zone) == nil)
        value.verified = false
        #expect(value.nextAlarm(at: now, timeZoneID: zone) == nil)
        value.verified = true
        value.authorized = false
        #expect(value.needsSync(at: now, timeZoneID: zone))
        #expect(value.nextAlarm(at: now, timeZoneID: zone) == nil)
    }

    @Test func staleClockAndTimeZoneRequireSync() {
        let zone = calendar.timeZone.identifier
        #expect(!snapshot.needsSync(at: now, timeZoneID: zone))
        #expect(snapshot.needsSync(at: now.addingTimeInterval(86401), timeZoneID: zone))
        #expect(snapshot.needsSync(at: now.addingTimeInterval(-120), timeZoneID: zone))
        #expect(snapshot.needsSync(at: now, timeZoneID: "Europe/Berlin"))
    }

    @Test func expiredQueueDoesNotClaimRegisteredAlarm() {
        let text = snapshot.alarmStatus(at: now.addingTimeInterval(61), timeZoneID: calendar.timeZone.identifier)
        #expect(text.contains("暂无后续排程"))
    }

    @Test func snoozeActionWorksWithoutOldSnapshotEntry() {
        var value = snapshot
        value.alarms = []
        let id = UUID()
        let action = WidgetAlarmAction(alarmID: id, date: now.addingTimeInterval(540), label: "再睡一会")
        value = value.applying([action])
        #expect(value.nextAlarm(at: now, timeZoneID: calendar.timeZone.identifier)?.id == id)
        #expect(value.alarms.first?.label == "再睡一会")
    }

    @Test func acknowledgedActionDoesNotResurrectCancelledAlarm() {
        let action = WidgetAlarmAction(alarmID: UUID(), date: now.addingTimeInterval(540), label: "已取消")
        var value = snapshot
        value.alarms = []
        value.handledActionIDs = [action.id]
        #expect(value.applying([action]).alarms.isEmpty)
    }

    @Test func stopActionRemovesOnlyItsAlarmAndPreservesRegion() {
        let value = snapshot
        let action = WidgetAlarmAction(alarmID: value.alarms[0].id, date: nil, label: "")
        let result = value.applying([action])
        #expect(result.alarms.isEmpty)
        #expect(result.regionName == value.regionName)
        #expect(result.holidays.count == value.holidays.count)
    }

    @Test func snapshotRoundTripsWithAcknowledgedActions() throws {
        var value = snapshot
        value.handledActionIDs = [UUID()]
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(value))
        #expect(decoded.handledActionIDs == value.handledActionIDs)
        #expect(decoded.daysUntilHoliday(at: now, calendar: calendar) == 1)
    }
}