//
//  MGHolidayAlarmTests.swift
//  MGHolidayAlarmTests
//
//  Created by Nicky on 2026/12/18.
//

import Foundation
import AlarmKit
import Testing
@testable import MGHolidayAlarm

@MainActor
struct MGHolidayAlarmTests {
    @MainActor private final class FakeScheduler {
        var inventory: [UUID: Bool] = [:]
        var denied = false
        var full = false
        var blocked: Set<UUID> = []
        var registrations = 0

        var adapter: AlarmScheduling {
            AlarmScheduling(authorization: { self.denied ? .denied : .authorized }, requestAuthorization: {},
                            inventory: { self.inventory }, cancel: { id in
                if self.blocked.contains(id) { throw CocoaError(.userCancelled) }
                self.inventory.removeValue(forKey: id)
            }, schedule: { id, _ in
                if self.full { throw AlarmManager.AlarmError.maximumLimitReached }
                self.inventory[id] = false
                self.registrations += 1
            })
        }
    }

    private func upcomingAlarm() -> SmartAlarm {
        var alarm = SmartAlarm()
        alarm.oneTimeDate = Date.now.addingTimeInterval(86_400)
        alarm.isEnabled = true
        return alarm
    }

    @Test func cancellationFailureSurvivesRestartWithoutDisturbingOtherAlarm() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let fake = FakeScheduler()
        let store = AlarmStore(fileURL: url, scheduler: fake.adapter)
        let first = upcomingAlarm(), second = upcomingAlarm()
        await store.save(first)
        await store.save(second)
        let stale = try #require(store.confirmedSchedule(for: first.id).first?.id)
        let unaffected = try #require(store.confirmedSchedule(for: second.id).first?.id)
        fake.blocked.insert(stale)
        await store.delete(first)
        let reopened = AlarmStore(fileURL: url, scheduler: fake.adapter)
        #expect(reopened.pendingCancellationCount == 1)
        await reopened.refresh()
        #expect(reopened.pendingCancellationCount == 1)
        #expect(reopened.confirmedSchedule(for: second.id).first?.id == unaffected)
        fake.blocked.remove(stale)
        await reopened.refresh()
        #expect(reopened.pendingCancellationCount == 0)
        #expect(fake.inventory[stale] == nil)
        #expect(fake.registrations == 2)
    }

    @Test func deniedCapacityAndOrphanPreventUnverifiedRegistration() async {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let fake = FakeScheduler()
        fake.denied = true
        let store = AlarmStore(fileURL: url, scheduler: fake.adapter)
        let alarm = upcomingAlarm()
        await store.save(alarm)
        #expect(!store.didVerifySchedule)
        #expect(fake.registrations == 0)
        fake.denied = false
        fake.full = true
        await store.refresh(requestPermission: true)
        #expect(store.reachedSystemAlarmLimit)
        #expect(store.confirmedSchedule(for: alarm.id).isEmpty)
        let orphan = UUID()
        fake.full = false
        fake.inventory[orphan] = false
        fake.blocked.insert(orphan)
        await store.refresh()
        #expect(store.pendingCancellationCount == 1)
        #expect(fake.registrations == 0)
        fake.blocked.remove(orphan)
        await store.refresh()
        #expect(fake.registrations == 1)
    }

    @Test func registeredIDIsRecoveredAfterFinalWriteFails() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let fake = FakeScheduler()
        let store = AlarmStore(fileURL: url, scheduler: fake.adapter, writeState: { data, url in
            if fake.registrations > 0 { throw CocoaError(.fileWriteUnknown) }
            try data.write(to: url, options: .atomic)
        })
        let alarm = upcomingAlarm()
        await store.save(alarm)
        #expect(!store.didVerifySchedule)
        let registeredID = try #require(fake.inventory.keys.first)
        let reopened = AlarmStore(fileURL: url, scheduler: fake.adapter)
        await reopened.refresh()
        #expect(reopened.confirmedSchedule(for: alarm.id).first?.id == registeredID)
        #expect(fake.registrations == 1)
    }
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private func date(_ month: Int, _ day: Int, hour: Int = 0, minute: Int = 0) -> Date {
        date(2026, month, day, hour: hour, minute: minute)
    }

    private var engine: HolidayEngine {
        HolidayEngine(datasets: [
            HolidayDataset(region: .cn, year: 2026, source: "fixture", days: [
                HolidayRecord(date: "2026-01-01", name: "元旦", isOffDay: true),
                HolidayRecord(date: "2026-01-04", name: "元旦", isOffDay: false)
            ]),
            HolidayDataset(region: .hk, year: 2026, source: "fixture", days: [
                HolidayRecord(date: "2026-01-04", name: "测试假期", isOffDay: true)
            ])
        ], calendar: calendar)
    }

    @Test func freeEditionPreservesExistingProSettingsButBlocksNewOnes() {
        var alarm = SmartAlarm()
        #expect(FreeEditionPolicy.permits(alarm, comparedTo: nil))
        alarm.regions = [.cn, .hk]
        alarm.templateID = UUID()
        alarm.makeupSoundID = UUID()
        #expect(!FreeEditionPolicy.permits(alarm, comparedTo: nil))
        var edit = alarm
        edit.label = "Updated"
        #expect(FreeEditionPolicy.permits(edit, comparedTo: alarm))
        edit.restSoundID = UUID()
        #expect(!FreeEditionPolicy.permits(edit, comparedTo: alarm))
        edit.restSoundID = nil
        edit.regions = [.cn]
        #expect(FreeEditionPolicy.permits(edit, comparedTo: alarm))
    }

    @Test func updatingSharedTemplateChangesBothAlarmsWithoutChangingTheirSettings() {
        var template = WorkTemplate()
        var first = SmartAlarm()
        var second = SmartAlarm()
        first.templateID = template.id
        second.templateID = template.id
        second.hour = 9
        second.soundID = UUID()
        template.rule.skipsHolidays = false
        template.rule.weekdays = [7]
        #expect(engine.decision(on: date(1, 3), alarm: template.applying(to: first), overrides: [:]).isWorkday)
        template.rule.weekdays = [1]
        for alarm in [first, second] {
            let resolved = template.applying(to: alarm)
            #expect(!engine.decision(on: date(1, 3), alarm: resolved, overrides: [:]).isWorkday)
            #expect(engine.decision(on: date(1, 4), alarm: resolved, overrides: [:]).isWorkday)
            #expect(resolved.hour == alarm.hour && resolved.soundID == alarm.soundID)
        }
    }

    @Test func manualRestPreventsRingingEvenWhenRestSoundsAreEnabled() {
        var alarm = SmartAlarm()
        alarm.ringsOnRestDays = true
        alarm.restSoundID = UUID()
        let overrides: [String: DayOverride] = ["2026-01-04": .rest]
        let result = engine.decision(on: date(1, 4), alarm: alarm, overrides: overrides)
        #expect(!engine.shouldRing(alarm, decision: result))
        #expect(engine.occurrences(for: alarm, after: date(1, 4), overrides: overrides, days: 1).isEmpty)
    }

    @Test func sharedCycleAndDaySoundsRespectVacation() {
        var template = WorkTemplate()
        template.rule.skipsHolidays = false
        template.rule.cycle = WorkCycle(anchor: date(1, 2), work: 4, rest: 2)
        var alarm = template.applying(to: SmartAlarm())
        alarm.restSoundID = UUID()
        #expect(!engine.decision(on: date(1, 1), alarm: alarm, overrides: [:]).isWorkday)
        #expect(engine.decision(on: date(1, 2), alarm: alarm, overrides: [:]).isWorkday)
        #expect(engine.soundID(for: alarm, on: date(1, 1), overrides: [:]) == alarm.restSoundID)
        alarm.ringsOnRestDays = true
        let vacation = VacationPlan(start: "2026-01-01", end: "2026-01-01", alarmIDs: [alarm.id])
        #expect(engine.occurrences(for: alarm, after: date(1, 1), overrides: [:], days: 1, vacation: vacation).isEmpty)
        var makeup = SmartAlarm()
        makeup.makeupSoundID = UUID()
        #expect(engine.soundID(for: makeup, on: date(1, 4), overrides: [:]) == makeup.makeupSoundID)
    }

    @Test func vacationPausesOnlySelectedAlarmsAndResumesAfterInclusiveEnd() {
        var alarm = SmartAlarm()
        alarm.skipsHolidays = false
        alarm.weekdays = Set(1...7)
        let plan = VacationPlan(start: "2026-01-02", end: "2026-01-03", alarmIDs: [alarm.id])
        let expected = [date(1, 1, hour: 7, minute: 30), date(1, 4, hour: 7, minute: 30)]
        #expect(engine.occurrences(for: alarm, after: date(1, 1), overrides: ["2026-01-02": .work], days: 4, vacation: plan) == expected)
        var other = alarm
        other.id = UUID()
        #expect(engine.occurrences(for: other, after: date(1, 1), overrides: [:], days: 4, vacation: plan).count == 4)
        alarm.oneTimeDate = date(1, 3)
        #expect(engine.occurrences(for: alarm, after: date(1, 1), overrides: [:], vacation: plan).isEmpty)
    }

    @Test func manualOverridesBeatHolidaysAndMakeupWorkdays() {
        let alarm = SmartAlarm()
        #expect(engine.decision(on: date(1, 1), alarm: alarm, overrides: ["2026-01-01": .work]).isWorkday)
        #expect(!engine.decision(on: date(1, 4), alarm: alarm, overrides: ["2026-01-04": .rest]).isWorkday)
    }

    @Test func oneTimeAlarmUsesItsDateOnceAndIgnoresHolidayOverrides() throws {
        var alarm = SmartAlarm()
        alarm.oneTimeDate = date(1, 1)
        let expected = date(1, 1, hour: 7, minute: 30)
        #expect(engine.occurrences(for: alarm, after: date(2025, 1, 1), overrides: ["2026-01-01": .rest]) == [expected])
        #expect(engine.occurrences(for: alarm, after: expected, overrides: [:]).isEmpty)
        #expect(try JSONDecoder().decode(SmartAlarm.self, from: JSONEncoder().encode(alarm)) == alarm)
    }

    @Test func alternateSaturdaysUseAnAnchorAcrossYears() {
        var alarm = SmartAlarm()
        alarm.skipsHolidays = false
        alarm.workingSaturdayAnchor = date(2025, 12, 31)
        #expect(engine.decision(on: date(2025, 12, 20), alarm: alarm, overrides: [:]).isWorkday)
        #expect(engine.decision(on: date(1, 3), alarm: alarm, overrides: [:]).isWorkday)
        #expect(!engine.decision(on: date(1, 10), alarm: alarm, overrides: [:]).isWorkday)
        #expect(engine.decision(on: date(1, 10), alarm: alarm, overrides: ["2026-01-10": .work]).isWorkday)
        #expect(engine.decision(on: date(1, 17), alarm: alarm, overrides: [:]).isWorkday)
    }

    @Test func holidayRefreshStartsNextYearInNovember() throws {
        #expect(HolidayUpdates.years(at: date(2027, 10, 31), calendar: calendar) == [2027])
        #expect(HolidayUpdates.years(at: date(2027, 11, 1), calendar: calendar) == [2027, 2028])
        let bundled = try HolidayEngine.bundled().datasets
        #expect(Set(bundled.filter { $0.year == 2025 }.map(\.region)) == Set(HolidayRegion.allCases))
        let empty = HolidayDataset(region: .cn, year: 2025, source: "unavailable", days: [])
        #expect(HolidayUpdates.merged(bundled, with: [empty]) == bundled)
    }

    @Test func makeupSundayRingsAndHolidayThursdayDoesNot() {
        #expect(engine.decision(on: date(1, 4), alarm: SmartAlarm(), overrides: [:]).isWorkday)
        #expect(!engine.decision(on: date(1, 1), alarm: SmartAlarm(), overrides: [:]).isWorkday)
        #expect(!engine.decision(on: date(1, 3), alarm: SmartAlarm(), overrides: [:]).isWorkday)
    }

    @Test func anyRegionRestWinsOverMakeupWorkday() {
        var alarm = SmartAlarm()
        alarm.regions = [.cn, .hk]
        #expect(!engine.decision(on: date(1, 4), alarm: alarm, overrides: [:]).isWorkday)
    }

    @Test func disabledHolidayRuleUsesWeeklySchedule() {
        var alarm = SmartAlarm()
        alarm.skipsHolidays = false
        #expect(engine.decision(on: date(1, 1), alarm: alarm, overrides: [:]).isWorkday)
        #expect(!engine.decision(on: date(1, 4), alarm: alarm, overrides: [:]).isWorkday)
    }

    @Test func missingYearDoesNotSilentlySchedule() {
        let alarm = SmartAlarm()
        #expect(!engine.decision(on: date(2027, 1, 4), alarm: alarm, overrides: [:]).hasCoverage)
        #expect(engine.occurrences(for: alarm, after: date(2027, 1, 1), overrides: [:]).isEmpty)
        #expect(engine.occurrences(for: alarm, after: date(2027, 1, 1), overrides: ["2027-01-04": .work]).count == 1)
    }

    @Test func nextOccurrenceIsStrictlyInFutureAndRespectsLocalTime() throws {
        let alarm = SmartAlarm()
        let next = try #require(engine.occurrences(for: alarm, after: date(1, 5, hour: 7, minute: 30), overrides: [:]).first)
        #expect(next == date(1, 6, hour: 7, minute: 30))
        #expect(engine.key(for: date(1, 1)) == "2026-01-01")
    }

    @Test func disabledAlarmHasNoOccurrences() {
        var alarm = SmartAlarm()
        alarm.isEnabled = false
        #expect(engine.occurrences(for: alarm, after: date(1, 1), overrides: [:]).isEmpty)
    }

    @Test func stableFingerprintIgnoresSetInsertionOrder() {
        var first = SmartAlarm()
        first.regions = [.cn, .hk]
        var second = first
        second.regions = [.hk, .cn]
        second.weekdays = [6, 5, 4, 3, 2]
        #expect(first.schedulingFingerprint == second.schedulingFingerprint)
        second.minute += 1
        #expect(first.schedulingFingerprint != second.schedulingFingerprint)
    }

    @Test func bundledDataHasAllSupportedRegionsAndKnownMakeupDay() throws {
        let bundled = try HolidayEngine.bundled()
        for region in HolidayRegion.allCases {
            #expect(bundled.datasets.contains { $0.region == region && $0.year == 2026 })
        }
        #expect(bundled.datasets.first { $0.region == .cn && $0.year == 2026 }?.days.contains {
            $0.date == "2026-01-04" && !$0.isOffDay
        } == true)
        for dataset in bundled.datasets {
            #expect(!dataset.source.isEmpty)
            #expect(dataset.days.allSatisfy { $0.date.hasPrefix(String(dataset.year)) })
        }
    }
}
