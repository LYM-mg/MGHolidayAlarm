//
//  HolidayEngine.swift
//  MGHolidayAlarm
//
//  Created by Nicky on 2026/12/18.
//

import Foundation

enum DayOverride: String, Codable, CaseIterable {
    case work = "班", rest = "休"
}
nonisolated struct HolidayRecord: Codable, Hashable, Sendable {
    var date: String
    var name: String
    var isOffDay: Bool
}
nonisolated struct HolidayDataset: Codable, Hashable, Sendable {
    var region: HolidayRegion
    var year: Int
    var source: String
    var days: [HolidayRecord]
}
struct DayDecision {
    var isWorkday: Bool
    var reason: String
    var hasCoverage: Bool
    var isMakeup = false
    var explicitlyPaused = false
}
struct VacationPlan: Codable, Equatable {
    var start: String
    var end: String
    var alarmIDs: Set<UUID>

    func pauses(_ id: UUID, on day: String) -> Bool {
        alarmIDs.contains(id) && start <= day && day <= end
    }
}

struct HolidayEngine {
    static let schedulingDays = 180
    static let schedulingBudget = 360
    var datasets: [HolidayDataset]
    var calendar: Calendar = .autoupdatingCurrent

    static func bundled() throws -> HolidayEngine {
        guard let url = Bundle.main.url(forResource: "holidays", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return HolidayEngine(datasets: try JSONDecoder().decode([HolidayDataset].self, from: Data(contentsOf: url)))
    }
    func key(for date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
    func decision(on date: Date, alarm: SmartAlarm, overrides: [String: DayOverride], vacation: VacationPlan? = nil) -> DayDecision {
        if vacation?.pauses(alarm.id, on: key(for: date)) == true {
            return DayDecision(isWorkday: false, reason: L10n.tr("放假模式"), hasCoverage: true, explicitlyPaused: true)
        }
        if let oneTimeDate = alarm.oneTimeDate {
            let matches = calendar.isDate(date, inSameDayAs: oneTimeDate)
            return DayDecision(isWorkday: matches, reason: matches ? L10n.tr("一次性") : "", hasCoverage: true)
        }
        let key = key(for: date)
        if let manual = overrides[key] {
            return DayDecision(isWorkday: manual == .work, reason: L10n.tr(manual == .work ? "手动工作日" : "手动休息日"), hasCoverage: true, explicitlyPaused: manual == .rest)
        }
        let weekday = calendar.component(.weekday, from: date)
        let year = calendar.component(.year, from: date)
        let selected = datasets.filter { alarm.regions.contains($0.region) && $0.year == year }
        let covered = !alarm.skipsHolidays || alarm.regions.allSatisfy { region in selected.contains { $0.region == region } }
        if alarm.skipsHolidays {
            let records = selected.flatMap(\.days).filter { $0.date == key }
            if let holiday = records.first(where: \.isOffDay) {
                return DayDecision(isWorkday: false, reason: L10n.tr(holiday.name), hasCoverage: covered)
            }
            if alarm.regions.contains(.hk), weekday == 1 {
                return DayDecision(isWorkday: false, reason: L10n.tr("香港公众假期 · 星期日"), hasCoverage: covered)
            }
            if let work = records.first(where: { !$0.isOffDay }) {
                return DayDecision(isWorkday: true, reason: L10n.format("holiday.makeup", L10n.tr(work.name)), hasCoverage: covered, isMakeup: true)
            }
        }
        var works = alarm.weekdays.contains(weekday)
        if let cycle = alarm.cycle {
            let offset = calendar.dateComponents([.day], from: calendar.startOfDay(for: cycle.anchor), to: calendar.startOfDay(for: date)).day ?? 0
            works = cycle.works(offset: offset)
        } else if weekday == 7, let anchor = alarm.workingSaturdayAnchor {
            let anchorDay = calendar.startOfDay(for: anchor)
            let daysSinceMonday = (calendar.component(.weekday, from: anchorDay) + 5) % 7
            let saturday = calendar.date(byAdding: .day, value: 5 - daysSinceMonday, to: anchorDay) ?? anchorDay
            let delta = calendar.dateComponents([.day], from: saturday, to: calendar.startOfDay(for: date)).day ?? 0
            works = delta.isMultiple(of: 14)
        }
        return DayDecision(isWorkday: works, reason: L10n.tr(works ? "常规工作日" : alarm.cycle == nil ? "每周休息日" : "轮班休息日"), hasCoverage: covered)
    }
    func shouldRing(_ alarm: SmartAlarm, decision: DayDecision) -> Bool {
        decision.hasCoverage && !decision.explicitlyPaused && (decision.isWorkday || (alarm.oneTimeDate == nil && alarm.ringsOnRestDays == true))
    }

    func soundID(for alarm: SmartAlarm, on date: Date, overrides: [String: DayOverride]) -> UUID? {
        let result = decision(on: date, alarm: alarm, overrides: overrides)
        if result.isMakeup { return alarm.makeupSoundID ?? alarm.soundID }
        if !result.isWorkday { return alarm.restSoundID ?? alarm.soundID }
        return alarm.soundID
    }

    func occurrences(for alarm: SmartAlarm, after now: Date, overrides: [String: DayOverride], days: Int = Self.schedulingDays, vacation: VacationPlan? = nil) -> [Date] {
        guard alarm.isEnabled else { return [] }
        if let date = alarm.oneTimeDate {
            guard let fire = calendar.date(bySettingHour: alarm.hour, minute: alarm.minute, second: 0, of: date), fire > now else { return [] }
            return vacation?.pauses(alarm.id, on: key(for: fire)) == true ? [] : [fire]
        }
        return (0..<days).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)),
                  let fire = calendar.date(bySettingHour: alarm.hour, minute: alarm.minute, second: 0, of: day), fire > now else { return nil }
            guard vacation?.pauses(alarm.id, on: key(for: fire)) != true else { return nil }
            let result = decision(on: day, alarm: alarm, overrides: overrides)
            return shouldRing(alarm, decision: result) ? fire : nil
        }
    }
}
