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
        case oneTimeDate, workingSaturdayAnchor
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
        snoozeMinutes = min(60, max(1, try values.decodeIfPresent(Int.self, forKey: .snoozeMinutes) ?? 9))
    }
}
