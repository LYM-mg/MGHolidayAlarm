import SwiftUI

struct VacationView: View {
    let store: AlarmStore
    @Environment(\.dismiss) private var dismiss
    @State private var start = Date.now
    @State private var end = Date.now
    @State private var selected: Set<UUID> = []
    @State private var attempted = false
    @State private var isSaving = false

    private var plan: VacationPlan {
        VacationPlan(start: store.engine.key(for: start), end: store.engine.key(for: end), alarmIDs: selected)
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker(L10n.tr("开始日期"), selection: $start, displayedComponents: .date)
                DatePicker(L10n.tr("结束日期"), selection: $end, displayedComponents: .date)
                Section(L10n.tr("选择暂停的闹钟")) {
                    ForEach(store.alarms) { alarm in
                        Toggle("\(alarm.timeText) · \(alarm.label)", isOn: Binding(get: { selected.contains(alarm.id) }, set: {
                            if $0 { selected.insert(alarm.id) } else { selected.remove(alarm.id) }
                        }))
                    }
                }
                Section {
                    Text(L10n.tr("起止日期均包含在内。假期结束后按原规则恢复；未登记的提醒仍需打开应用补排。已响铃或贪睡的闹钟不受影响。"))
                        .font(.footnote).foregroundStyle(.secondary)
                    if !selected.isEmpty && plan.start <= plan.end {
                        Text(store.impactPreview(vacation: plan)).font(.footnote)
                    }
                    if attempted {
                        if let summary = store.syncSummary { Text(summary).font(.footnote) }
                        if let error = store.errorMessage { Text(error).foregroundStyle(.red) }
                        else if store.didVerifySchedule && store.vacation == plan {
                            ForEach(store.alarms.filter { selected.contains($0.id) && $0.isEnabled }) { alarm in
                                let next = store.futureScheduled.first { $0.alarmID == alarm.id && store.engine.key(for: $0.date) > plan.end }
                                Text(alarm.label + " · " + (next?.date.formatted(.dateTime.month().day().hour().minute().locale(L10n.locale)) ?? L10n.tr("尚未登记假期后的提醒")))
                            }
                        }
                    }
                    if store.vacation != nil {
                        Button(L10n.tr("取消放假计划"), role: .destructive) {
                            Task { await store.setVacation(nil); if store.errorMessage == nil { dismiss() } else { attempted = true } }
                        }.accessibilityIdentifier("removeVacation")
                    }
                }
            }
            .disabled(store.isBusy)
            .interactiveDismissDisabled(store.isBusy)
            .navigationTitle(L10n.tr("放假模式"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L10n.tr("关闭")) { dismiss() }.disabled(store.isBusy).accessibilityIdentifier("closeVacation") }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("保存")) {
                        guard !isSaving, !store.isBusy, !store.loadFailed else { return }
                        let pendingPlan = plan
                        isSaving = true
                        Task {
                            defer { isSaving = false }
                            guard !store.isBusy, !store.loadFailed else { return }
                            await store.setVacation(pendingPlan)
                            attempted = true
                        }
                    }
                        .accessibilityIdentifier("saveVacation")
                        .disabled(store.isBusy || selected.isEmpty || plan.start > plan.end || plan.end < store.engine.key(for: .now))
                }
            }
            .onChange(of: plan) { _, _ in attempted = false }
            .onAppear {
                guard let saved = store.vacation else { return }
                let calendar = store.engine.calendar
                func parse(_ key: String) -> Date? {
                    let parts = key.split(separator: "-").compactMap { Int($0) }
                    guard parts.count == 3 else { return nil }
                    return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
                }
                start = parse(saved.start) ?? .now
                end = parse(saved.end) ?? .now
                selected = saved.alarmIDs.intersection(store.alarms.map(\.id))
            }
        }
        .editorSavingOverlay(isSaving)
    }
}
