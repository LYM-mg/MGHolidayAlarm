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
    var regions: Set<HolidayRegion> = [.cn]
    var weekdays: Set<Int> = [2, 3, 4, 5, 6]
    var soundID: UUID?
    var timeText: String { String(format: "%02d:%02d", hour, minute) }
    var schedulingFingerprint: String {
        [label, String(hour), String(minute), String(skipsHolidays),
         weekdays.sorted().map(String.init).joined(separator: ","),
         regions.map(\.rawValue).sorted().joined(separator: ","),
         soundID?.uuidString ?? "default"].joined(separator: "|")
    }
}
