//
//  HolidayRegion.swift
//  MGHolidayAlarm
//
//  Created by Nicky on 2026/12/18.
//

import Foundation

/// 1. 节假日模型（兼容中国调休、香港、欧美州级假期）

/// 地区编码
enum HolidayRegion: String, Codable, CaseIterable, Identifiable {
    case cn = "CN", hk = "HK", us = "US", germany = "DE", bavaria = "DE-BY"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .cn: "中国大陆 · 含调休"
        case .hk: "香港 · 公众假期"
        case .us: "美国 · 联邦假日"
        case .germany: "德国 · 全国假日"
        case .bavaria: "德国 · 巴伐利亚州"
        }
    }
}

/// 某一天的特殊属性
enum DayOverrideType: String, Codable, Sendable {
    case holiday   // 休息日（不响闹钟）
    case workday   // 调休补班日（需要响闹钟，中国特有）
}

/// 单个节假日/调休条目（对应 JSON 里的每一条）
struct HolidayEntry: Codable, Identifiable, Hashable, Sendable {
    var id: String { "\(region.rawValue)-\(date)-\(type.rawValue)" }
    let region: HolidayRegion
    let subdivision: String?       // 例如 "US-CA"、"DE-BY"，全国通用则为 nil
    let date: String               // 统一用 "YYYY-MM-DD"，避免时区偏移引发 bug
    let name: String               // 如 "春节"、"Christmas Day"
    let type: DayOverrideType
    let isOfficial: Bool           // 区分法定假日 vs 仅银行/学校假期
}

/// 用户自己的日历覆盖（例如：请了年假，手动把 2026-12-24 标为“休”）
struct UserDayOverride: Codable, Identifiable, Sendable {
    var id: String { date }
    let date: String               // "YYYY-MM-DD"
    let type: DayOverrideType
    let note: String?              // 如 "年假"、"出差加班"
}
