//
//  SmartAlarm.swift
//  MGHolidayAlarm
//
//  Created by Nicky on 2026/12/18.
//

import Foundation

struct SmartAlarm: Codable, Identifiable, Equatable {
    var id = UUID()
    var label = "早起通勤"
    var hour = 7
    var minute = 30
    var isEnabled = true
    var skipsHolidays = true
    var snoozeMinutes = 9
    var effectiveSnoozeMinutes: Int { min(60, max(1, snoozeMinutes)) }
    var regions: Set<HolidayRegion> = [.cn]
    var weekdays: Set<Int> = [2, 3, 4, 5, 6]
    var soundID: UUID?
    var templateID: UUID?
    var cycle: WorkCycle?
    var makeupSoundID: UUID?
    var restSoundID: UUID?
    var ringsOnRestDays: Bool?
    var oneTimeDate: Date?
    var workingSaturdayAnchor: Date?
    var timeText: String { String(format: "%02d:%02d", hour, minute) }
    var schedulingFingerprint: String {
        [label, String(hour), String(minute), String(skipsHolidays),
         weekdays.sorted().map(String.init).joined(separator: ","),
         regions.map(\.rawValue).sorted().joined(separator: ","),
         soundID?.uuidString ?? "default", String(effectiveSnoozeMinutes),
         oneTimeDate.map { String($0.timeIntervalSinceReferenceDate) } ?? "weekly",
         workingSaturdayAnchor.map { String($0.timeIntervalSinceReferenceDate) } ?? "fixed"].joined(separator: "|")
    }
    
    enum CodingKeys: String, CodingKey {
        case id, label, hour, minute, isEnabled, skipsHolidays, regions, weekdays, soundID, snoozeMinutes
        case oneTimeDate, workingSaturdayAnchor, templateID, cycle, makeupSoundID, restSoundID, ringsOnRestDays
    }
    
    init() { }
    
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        label = try values.decode(String.self, forKey: .label)
        hour = try values.decode(Int.self, forKey: .hour)
        minute = try values.decode(Int.self, forKey: .minute)
        isEnabled = try values.decode(Bool.self, forKey: .isEnabled)
        skipsHolidays = try values.decode(Bool.self, forKey: .skipsHolidays)
        regions = try values.decode(Set<HolidayRegion>.self, forKey: .regions)
        weekdays = try values.decode(Set<Int>.self, forKey: .weekdays)
        soundID = try values.decodeIfPresent(UUID.self, forKey: .soundID)
        oneTimeDate = try values.decodeIfPresent(Date.self, forKey: .oneTimeDate)
        workingSaturdayAnchor = try values.decodeIfPresent(Date.self, forKey: .workingSaturdayAnchor)
        templateID = try values.decodeIfPresent(UUID.self, forKey: .templateID)
        cycle = try values.decodeIfPresent(WorkCycle.self, forKey: .cycle)
        makeupSoundID = try values.decodeIfPresent(UUID.self, forKey: .makeupSoundID)
        restSoundID = try values.decodeIfPresent(UUID.self, forKey: .restSoundID)
        ringsOnRestDays = try values.decodeIfPresent(Bool.self, forKey: .ringsOnRestDays)
        snoozeMinutes = min(60, max(1, try values.decodeIfPresent(Int.self, forKey: .snoozeMinutes) ?? 9))
    }
}

struct WorkCycle: Codable, Equatable {
    var anchor = Date.now
    var work = 4
    var rest = 2

    func works(offset: Int) -> Bool {
        let on = min(30, max(1, work))
        let length = on + min(30, max(1, rest))
        return ((offset % length) + length) % length < on
    }
}

struct WorkTemplate: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var rule = SmartAlarm()
    var overrides: [String: DayOverride] = [:]

    func applying(to alarm: SmartAlarm) -> SmartAlarm {
        guard alarm.oneTimeDate == nil else { return alarm }
        var result = alarm
        result.weekdays = rule.weekdays
        result.workingSaturdayAnchor = rule.workingSaturdayAnchor
        result.skipsHolidays = rule.skipsHolidays
        result.regions = rule.regions
        result.cycle = rule.cycle
        return result
    }
}

/// Free mode permits reducing usage or keeping settings already in use.
enum FreeEditionPolicy {
    static func permits(_ alarm: SmartAlarm, comparedTo previous: SmartAlarm?) -> Bool {
        if alarm.oneTimeDate == nil {
            if alarm.regions.count > 1 && !alarm.regions.isSubset(of: previous?.regions ?? []) { return false }
            if let value = alarm.templateID, value != previous?.templateID { return false }
            if let value = alarm.workingSaturdayAnchor, value != previous?.workingSaturdayAnchor { return false }
            if let value = alarm.cycle, value != previous?.cycle { return false }
        }
        if let value = alarm.makeupSoundID, value != previous?.makeupSoundID { return false }
        if let value = alarm.restSoundID, value != previous?.restSoundID { return false }
        if alarm.ringsOnRestDays == true && previous?.ringsOnRestDays != true { return false }
        return true
    }
}
