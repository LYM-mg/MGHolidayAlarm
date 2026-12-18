//
//  AppConfiguration.swift
//  MGHolidayAlarm
//
//  Created by Nicky on 2026/12/18.
//

import SwiftUI

enum AppAppearance: String, CaseIterable {
    case system, light, dark

    static let storageKey = "appAppearance"
    static func resolve(_ value: String?) -> AppAppearance { AppAppearance(rawValue: value ?? "") ?? .system }

    var title: String { title(language: L10n.language) }

    func title(language: String) -> String {
        switch self {
        case .system: L10n.tr("跟随系统", language: language)
        case .light: L10n.tr("浅色", language: language)
        case .dark: L10n.tr("深色", language: language)
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
