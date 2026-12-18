//
//  MGHolidayAlarmApp.swift
//  MGHolidayAlarm
//
//  Created by Nicky on 2026/12/18.
//

import SwiftUI

@main
struct MGHolidayAlarmApp: App {
    init() {
        #if DEBUG
        if let language = ProcessInfo.processInfo.environment["UI_TEST_LANGUAGE"] {
            if language == "reset" { L10n.preferences.removeObject(forKey: L10n.languageKey) }
            else { L10n.preferences.set(L10n.resolvedLanguage(language), forKey: L10n.languageKey) }
            UserDefaults.standard.removeObject(forKey: AppAppearance.storageKey)
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
