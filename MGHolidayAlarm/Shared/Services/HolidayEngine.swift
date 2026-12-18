import Foundation

enum DayOverride: String, Codable, CaseIterable {
    case work = "班", rest = "休"
}

struct HolidayRecord: Codable {
    var date: String
    var name: String
    var isOffDay: Bool
}

struct HolidayDataset: Codable {
    var region: HolidayRegion
    var year: Int
    var source: String
    var days: [HolidayRecord]
}

struct DayDecision {
    var isWorkday: Bool
    var reason: String
    var hasCoverage: Bool
}

struct HolidayEngine {
    var datasets: [HolidayDataset]
    var calendar: Calendar = .autoupdatingCurrent

    static func bundled() throws -> HolidayEngine {
        guard let url = Bundle.main.url(forResource: "holidays", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return HolidayEngine(datasets: try JSONDecoder().decode([HolidayDataset].self, from: Data(contentsOf: url)))
    }

    func key(for date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    func decision(on date: Date, alarm: SmartAlarm, overrides: [String: DayOverride]) -> DayDecision {
        let key = key(for: date)
        if let manual = overrides[key] {
            return DayDecision(isWorkday: manual == .work, reason: "手动设为\(manual.rawValue)", hasCoverage: true)
        }
        let weekday = calendar.component(.weekday, from: date)
        let year = calendar.component(.year, from: date)
        let selected = datasets.filter { alarm.regions.contains($0.region) && $0.year == year }
        let covered = !alarm.skipsHolidays || alarm.regions.allSatisfy { region in
            selected.contains { $0.region == region }
        }
        if alarm.skipsHolidays {
            let records = selected.flatMap(\.days).filter { $0.date == key }
            if let holiday = records.first(where: \.isOffDay) {
                return DayDecision(isWorkday: false, reason: holiday.name, hasCoverage: covered)
            }
            // Hong Kong general holidays include every Sunday.
            if alarm.regions.contains(.hk), weekday == 1 {
                return DayDecision(isWorkday: false, reason: "香港公众假期 · 星期日", hasCoverage: covered)
            }
            if let work = records.first(where: { !$0.isOffDay }) {
                return DayDecision(isWorkday: true, reason: "\(work.name) · 调休补班", hasCoverage: covered)
            }
        }
        return DayDecision(isWorkday: alarm.weekdays.contains(weekday),
                           reason: alarm.weekdays.contains(weekday) ? "常规工作日" : "每周休息日",
                           hasCoverage: covered)
    }

    func occurrences(for alarm: SmartAlarm, after now: Date, overrides: [String: DayOverride], days: Int = 60) -> [Date] {
        guard alarm.isEnabled else { return [] }
        return (0..<days).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)),
                  let fire = calendar.date(bySettingHour: alarm.hour, minute: alarm.minute, second: 0, of: day),
                  fire > now else { return nil }
            let result = decision(on: day, alarm: alarm, overrides: overrides)
            // Never silently schedule through an unknown holiday year.
            return result.isWorkday && result.hasCoverage ? fire : nil
        }
    }
}
