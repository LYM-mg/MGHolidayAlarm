import Foundation

extension HolidayEngine {
    /// Monday-first grid. Nil cells pad the first and last weeks.
    func monthDays(containing date: Date) -> [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: date),
              let range = calendar.range(of: .day, in: .month, for: date) else { return [] }
        let padding = (calendar.component(.weekday, from: interval.start) + 5) % 7
        var days: [Date?] = Array(repeating: nil, count: padding)
        days += range.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: interval.start) }.map(Optional.some)
        days += Array(repeating: nil, count: (7 - days.count % 7) % 7)
        return days
    }

    /// Public holidays only; ordinary weekends and manual leave are excluded.
    func holidayOutlook(region: HolidayRegion, from date: Date, days: Int = 400) -> (holidays: [WidgetHoliday], coverageEnd: Date?) {
        let today = calendar.startOfDay(for: date)
        var holidays: [WidgetHoliday] = []
        var coverageEnd: Date?
        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let dataset = datasets.first(where: { $0.region == region && $0.year == calendar.component(.year, from: day) }) else { break }
            if let record = dataset.days.first(where: { $0.date == key(for: day) && $0.isOffDay }) {
                holidays.append(WidgetHoliday(date: day, name: record.name))
            }
            coverageEnd = calendar.date(byAdding: .day, value: 1, to: day)
        }
        return (holidays, coverageEnd)
    }
}