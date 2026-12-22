//
//  ContentView.swift
//  MGHolidayAlarm
//
//  Created by Nicky on 2026/12/18.
//

import SwiftUI
import WidgetKit
#if DEBUG
import AlarmKit
#endif

struct ContentView: View {
    @State private var store: AlarmStore
    private let usesUITestStore: Bool
    @State private var selectedTab = 0
    @AppStorage(L10n.languageKey, store: L10n.preferences) private var language = "zh-Hans"
    @AppStorage(AppAppearance.storageKey) private var appearance = "system"
    @Environment(\.scenePhase) private var scenePhase

    init() {
        #if DEBUG
        usesUITestStore = ProcessInfo.processInfo.environment["UI_TEST_ISOLATE_ALARMS"] == "1"
        if usesUITestStore {
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("ui-test-\(UUID()).json")
            _store = State(initialValue: AlarmStore(fileURL: file, scheduler: AlarmScheduling(
                authorization: { .denied }, requestAuthorization: {}, inventory: { [:] },
                cancel: { _ in }, schedule: { _, _ in })))
            return
        }
        #else
        usesUITestStore = false
        #endif
        _store = State(initialValue: AlarmStore())
    }

    var body: some View {
        @Bindable var store = store
        TabView(selection: $selectedTab) {
            Tab(L10n.tr("闹钟"), systemImage: "alarm.fill", value: 0) { AlarmListView(store: store) }
            Tab(L10n.tr("日历"), systemImage: "calendar", value: 1) { HolidayCalendarView(store: store) }
            Tab(L10n.tr("铃声"), systemImage: "waveform", value: 2) { RingtoneLibraryView(store: store) }
            Tab(L10n.tr("设置"), systemImage: "slider.horizontal.3", value: 3) { SettingsView(store: store) }
        }
        // Recreate localized navigation only; keep the store and its observation tasks alive.
        .id(language)
        .environment(\.locale, L10n.locale)
        .preferredColorScheme(AppAppearance.resolve(appearance).colorScheme)
        .tint(.orange)
        .alert(L10n.tr("需要注意"), isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
            Button(L10n.tr("知道了")) { store.errorMessage = nil }
        } message: { Text(store.errorMessage ?? "") }
        .task { await store.refresh(); if !usesUITestStore { await store.updateHolidays() } }
        .task { if !usesUITestStore { await store.observeSystemAlarms() } }
        .onChange(of: language) { _, _ in
            WidgetCenter.shared.reloadAllTimelines()
            Task { await store.refresh() }
        }
        .onOpenURL { url in
            guard url.scheme == "holidayalarm" else { return }
            selectedTab = url.host == "calendar" ? 1 : 0
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await store.refresh(); if !usesUITestStore { await store.updateHolidays() } } } else { store.stopPreview() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            Task { await store.refresh() }
        }
    }
}

#Preview { ContentView() }
