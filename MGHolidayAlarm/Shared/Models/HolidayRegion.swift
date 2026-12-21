//
//  HolidayRegion.swift
//  MGHolidayAlarm
//
//  Created by Nicky on 2026/12/18.
//

import Foundation

nonisolated enum HolidayRegion: String, Codable, CaseIterable, Identifiable, Sendable {
    case cn = "CN"
    case hk = "HK"
    case us = "US"
    case germany = "DE"
    case bavaria = "DE-BY"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cn: return L10n.tr("中国大陆 · 含调休")
        case .hk: return L10n.tr("香港 · 公众假期")
        case .us: return L10n.tr("美国 · 联邦假日")
        case .germany: return L10n.tr("德国 · 全国假日")
        case .bavaria: return L10n.tr("德国 · 巴伐利亚州")
        }
    }
}
    
