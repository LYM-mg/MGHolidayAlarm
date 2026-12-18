import Foundation

nonisolated enum WidgetShared {
    static let groupID = "group.com.chiefsecurities.mgholidayalarm"
    static let kind = "HolidayAlarmOverview"

    static func fileURL() throws -> URL {
        guard let directory = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) else {
            throw CocoaError(.fileNoSuchFile)
        }
        return directory.appendingPathComponent("widget-snapshot-v1.json")
    }

    static func read() -> WidgetSnapshot? {
        guard let url = try? fileURL(), let data = try? Data(contentsOf: url) else { return nil }
        return (try? JSONDecoder().decode(WidgetSnapshot.self, from: data))?.applying(actions())
    }

    static func write(_ snapshot: WidgetSnapshot) throws {
        try JSONEncoder().encode(snapshot).write(to: fileURL(), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    private static func actionsDirectory() throws -> URL {
        try fileURL().deletingLastPathComponent().appendingPathComponent("alarm-actions", isDirectory: true)
    }

    static func actions() -> [WidgetAlarmAction] {
        guard let directory = try? actionsDirectory(),
              let urls = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else { return [] }
        return urls.compactMap { url in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONDecoder().decode(WidgetAlarmAction.self, from: data)
        }
    }

    /// Intent writers never overwrite the app-owned snapshot or unrelated alarm actions.
    static func writeAction(_ action: WidgetAlarmAction) throws {
        let directory = try actionsDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("\(action.alarmID.uuidString).json")
        try JSONEncoder().encode(action).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

nonisolated struct WidgetAlarmAction: Codable, Sendable {
    var id = UUID()
    var alarmID: UUID
    var date: Date?
    var label: String
    var createdAt = Date.now
}

nonisolated struct WidgetAlarm: Codable, Sendable, Identifiable {
    var id: UUID
    var date: Date
    var label: String
}

nonisolated struct WidgetHoliday: Codable, Sendable {
    var date: Date
    var name: String
}

nonisolated struct WidgetSnapshot: Codable, Sendable {
    var updatedAt: Date
    var timeZoneID: String
    var authorized: Bool
    var verified: Bool
    var alarms: [WidgetAlarm]
    var holidays: [WidgetHoliday]
    var regionName: String
    var holidayCoverageEnd: Date?
    var handledActionIDs: Set<UUID>?
    var regionCode: String?

    func applying(_ actions: [WidgetAlarmAction]) -> WidgetSnapshot {
        var result = self
        for action in actions.sorted(by: { $0.createdAt < $1.createdAt }) where !(handledActionIDs ?? []).contains(action.id) {
            result.alarms.removeAll { $0.id == action.alarmID }
            if let date = action.date {
                result.alarms.append(WidgetAlarm(id: action.alarmID, date: date, label: action.label))
            }
        }
        return result
    }

    func nextAlarm(at now: Date, timeZoneID: String = TimeZone.current.identifier) -> WidgetAlarm? {
        guard authorized, verified, self.timeZoneID == timeZoneID else { return nil }
        return alarms.filter { $0.date > now }.min { $0.date < $1.date }
    }

    func nextHoliday(at now: Date, calendar: Calendar = .current) -> WidgetHoliday? {
        guard timeZoneID == calendar.timeZone.identifier,
              let end = holidayCoverageEnd, now < end else { return nil }
        let today = calendar.startOfDay(for: now)
        return holidays.filter { $0.date >= today }.min { $0.date < $1.date }
    }

    func daysUntilHoliday(at now: Date, calendar: Calendar = .current) -> Int? {
        guard let holiday = nextHoliday(at: now, calendar: calendar) else { return nil }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: holiday.date).day
    }

    func needsSync(at now: Date, timeZoneID: String = TimeZone.current.identifier) -> Bool {
        !authorized || !verified || self.timeZoneID != timeZoneID || now.timeIntervalSince(updatedAt) > 86400 || now < updatedAt.addingTimeInterval(-60)
    }

    func alarmStatus(at now: Date, timeZoneID: String = TimeZone.current.identifier) -> String {
        if !authorized { return "请打开应用授权系统闹钟" }
        if needsSync(at: now, timeZoneID: timeZoneID) { return "数据待确认 · 轻点打开应用同步" }
        if nextAlarm(at: now, timeZoneID: timeZoneID) == nil { return "暂无后续排程 · 打开应用设置或补充" }
        return "上次确认已登记 · 打开应用可补充排程"
    }

    static var preview: WidgetSnapshot {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        return WidgetSnapshot(updatedAt: .now, timeZoneID: TimeZone.current.identifier,
            authorized: true, verified: true,
            alarms: [WidgetAlarm(id: UUID(), date: calendar.date(byAdding: .day, value: 1, to: today)!.addingTimeInterval(7.5 * 3600), label: "早起通勤")],
            holidays: [WidgetHoliday(date: calendar.date(byAdding: .day, value: 5, to: today)!, name: "元旦")],
            regionName: "中国大陆 · 含调休", holidayCoverageEnd: calendar.date(byAdding: .year, value: 1, to: today))
    }
}
