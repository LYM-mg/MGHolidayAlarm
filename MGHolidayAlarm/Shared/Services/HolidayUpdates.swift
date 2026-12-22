import Foundation

nonisolated enum HolidayUpdates {
    static let cache = URL.applicationSupportDirectory.appendingPathComponent("holiday-datasets.json")

    private struct China: Decodable {
        let year: Int
        let papers: [String]?
        let days: [HolidayRecord]
    }
    private struct PublicHoliday: Decodable {
        let date: String
        let name: String
        let global: Bool
        let counties: [String]?
        let types: [String]
    }

    static func years(at date: Date, calendar: Calendar) -> [Int] {
        let year = calendar.component(.year, from: date)
        return calendar.component(.month, from: date) >= 11 ? [year, year + 1] : [year]
    }

    static func merged(_ base: [HolidayDataset], with updates: [HolidayDataset]) -> [HolidayDataset] {
        var result = base
        for item in updates where !item.days.isEmpty {
            result.removeAll { $0.region == item.region && $0.year == item.year }
            result.append(item)
        }
        return result
    }

    static func fetch(years: [Int]) async -> [HolidayDataset] {
        await withTaskGroup(of: [HolidayDataset].self) { group in
            for year in years {
                for region in [HolidayRegion.cn, .hk, .us, .germany] {
                    group.addTask { (try? await fetch(year: year, region: region)) ?? [] }
                }
            }
            var result: [HolidayDataset] = []
            for await batch in group { result += batch }
            return result
        }
    }

    private static func fetch(year: Int, region: HolidayRegion) async throws -> [HolidayDataset] {
        let source: String
        switch region {
        case .cn: source = "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/\(year).json"
        case .hk: source = "https://www.gov.hk/en/about/abouthk/holiday/\(year).htm"
        default: source = "https://date.nager.at/api/v3/PublicHolidays/\(year)/\(region.rawValue)"
        }
        if region == .cn {
            let fallback = "https://cdn.jsdelivr.net/gh/NateScarlet/holiday-cn@master/\(year).json"
            for candidate in [source, fallback] {
                try Task.checkCancellation()
                if let datasets = try? await fetch(year: year, region: region, source: candidate), !datasets.isEmpty {
                    return datasets
                }
            }
            return []
        }
        return try await fetch(year: year, region: region, source: source)
    }

    private static func fetch(year: Int, region: HolidayRegion, source: String) async throws -> [HolidayDataset] {
        let request = URLRequest(url: URL(string: source)!, timeoutInterval: 12)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200, data.count < 1_000_000 else { return [] }
        func make(_ region: HolidayRegion, _ days: [HolidayRecord], _ link: String = source) -> [HolidayDataset] {
            guard days.count >= 8, days.allSatisfy({ $0.date.hasPrefix("\(year)-") && $0.date.count == 10 && !$0.name.isEmpty }) else { return [] }
            return [HolidayDataset(region: region, year: year, source: link, days: days)]
        }
        switch region {
        case .cn:
            let result = try JSONDecoder().decode(China.self, from: data)
            guard result.year == year, let paper = result.papers?.first, URL(string: paper)?.host == "www.gov.cn" else { return [] }
            return make(region, result.days, paper)
        case .hk:
            guard let html = String(data: data, encoding: .utf8) else { return [] }
            return make(region, hongKongDays(html, year: year))
        default:
            let rows = try JSONDecoder().decode([PublicHoliday].self, from: data)
            return (region == .germany ? [region, .bavaria] : [region]).flatMap { target in
                make(target, rows.filter { $0.types.contains("Public") && ($0.global || $0.counties?.contains(target.rawValue) == true) }
                    .map { HolidayRecord(date: $0.date, name: $0.name, isOffDay: true) })
            }
        }
    }

    static func hongKongDays(_ html: String, year: Int) -> [HolidayRecord] {
        let pattern = #"(?is)<td\s+class="desc"[^>]*>((?:(?!</td>).)*)</td>\s*<td\s+class="date"[^>]*>\s*(\d{1,2})\s+([A-Za-z]+)\s*</td>"#
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return [] }
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        let months = calendar.monthSymbols
        let rows = expression.matches(in: html, range: NSRange(html.startIndex..., in: html)).compactMap { match -> HolidayRecord? in
            guard let name = Range(match.range(at: 1), in: html), let day = Range(match.range(at: 2), in: html),
                  let month = Range(match.range(at: 3), in: html), let number = Int(html[day]),
                  let index = months.firstIndex(of: String(html[month])) else { return nil }
            let label = String(html[name]).replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                .replacingOccurrences(of: "&rsquo;", with: "’").replacingOccurrences(of: "&nbsp;", with: " ")
                .replacingOccurrences(of: "&amp;", with: "&").trimmingCharacters(in: .whitespacesAndNewlines)
            return HolidayRecord(date: String(format: "%04d-%02d-%02d", year, index + 1, number), name: label, isOffDay: true)
        }
        // Reject incomplete or unrelated pages rather than replacing verified data.
        guard rows.count >= 17, Set(rows.map(\.date)).count == rows.count else { return [] }
        return rows
    }
}
