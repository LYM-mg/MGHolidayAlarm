import SwiftUI

struct AlarmListView: View {
    @Bindable var store: AlarmStore
    @State private var editing: SmartAlarm?
    @State private var showingVacation = false
    @State private var syncResult = false
    @State private var isManuallySyncing = false

    private func repeatSummary(_ alarm: SmartAlarm) -> String {
        if let date = alarm.oneTimeDate {
            return L10n.tr("一次性") + " · " + date.formatted(.dateTime.year().month().day().locale(L10n.locale))
        }
        if let cycle = alarm.cycle { return L10n.format("cycle.summary", cycle.work, cycle.rest) }
        var days = alarm.weekdays
        if alarm.workingSaturdayAnchor != nil { days.remove(7) }
        let workweek: Set<Int> = [2, 3, 4, 5, 6]
        let includesWorkweek = days.isSuperset(of: workweek)
        if includesWorkweek { days.subtract(workweek) }
        var summary = includesWorkweek ? [L10n.tr("工作日")] : []
        summary += [2, 3, 4, 5, 6, 7, 1].filter { days.contains($0) }.map(L10n.weekday)
        if alarm.workingSaturdayAnchor != nil { summary.append(L10n.tr("大小周")) }
        return summary.isEmpty ? L10n.tr("未选择重复日") : summary.joined(separator: " · ")
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Label(L10n.tr("让假期，自然醒"), systemImage: "sun.horizon.fill").font(.headline).foregroundStyle(.orange)
                            Spacer()
                            if store.isProPreview { VIPBadge() }
                        }
                        if store.authorized, store.didVerifySchedule, let next = store.futureScheduled.first {
                            Text(next.date, format: .dateTime.hour().minute()).font(.system(size: 48, weight: .light, design: .rounded))
                            Text(L10n.format("alarm.next", next.date.formatted(.dateTime.month().day().weekday().locale(L10n.locale)))).foregroundStyle(.secondary)
                        } else {
                            Text(L10n.tr("把安心留给清晨")).font(.title2.bold())
                            Text(L10n.tr(store.authorized ? "暂无已确认的系统排程" : "保存并开启闹钟时，将申请系统闹钟权限"))
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }.padding(.vertical, 12)
                }.listRowBackground(Color.orange.opacity(0.08))
                Section(L10n.tr("我的闹钟")) {
                    if store.alarms.isEmpty {
                        ContentUnavailableView(L10n.tr("还没有闹钟"), systemImage: "alarm", description: Text(L10n.tr("点右上角 +，设置属于你的工作日清晨")))
                    }
                    if store.hasUnconfirmedCancellation {
                        VStack(alignment: .leading, spacing: 8) {
                            Label(L10n.tr("系统取消尚未确认，原提醒仍可能响铃。"), systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                            syncButton
                        }
                    }
                    ForEach(store.alarms) { alarm in
                        let confirmed = store.confirmedSchedule(for: alarm.id)
                        let confirmedDates = Set(confirmed.map(\.date))
                        let missing = alarm.isEnabled ? store.expectedDates(for: alarm).first { !confirmedDates.contains($0) } : nil
                        VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Button { editing = alarm } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(alarm.timeText).font(.system(size: 42, weight: .light, design: .rounded))
                                    Text(alarm.label.isEmpty ? L10n.tr("闹钟") : alarm.label).font(.headline)
                                    Label(repeatSummary(alarm), systemImage: alarm.oneTimeDate == nil ? "repeat" : "calendar")
                                        .font(.caption).foregroundStyle(.secondary)
                                    if !alarm.isEnabled {
                                        Text(L10n.tr("已关闭")).font(.caption).foregroundStyle(.secondary)
                                    } else {
                                        if let next = confirmed.first {
                                            Text(L10n.format("schedule.next", next.date.formatted(.dateTime.weekday().hour().minute().locale(L10n.locale))))
                                                .font(.subheadline).foregroundStyle(.orange)
                                        }
                                        if let expected = missing {
                                            let reason = store.scheduleFailures[alarm.id]?[expected] ?? L10n.tr(!store.authorized ? "未获得闹钟权限" : !store.didVerifySchedule ? "系统排程尚未核验" : "超出本次预排预算")
                                            Text(L10n.format("schedule.missing", expected.formatted(.dateTime.month().day().weekday().hour().minute().locale(L10n.locale)), reason))
                                                .font(.caption).foregroundStyle(.red)
                                        } else if confirmed.isEmpty {
                                            Text(L10n.tr(store.didVerifySchedule ? "暂无已登记提醒" : "系统排程尚未核验")).font(.caption).foregroundStyle(.secondary)
                                        }
                                        if let last = confirmed.last {
                                            Text(L10n.format("alarm.last", last.date.formatted(.dateTime.year().month().day().hour().minute().locale(L10n.locale))))
                                                .font(.caption).foregroundStyle(.secondary)
                                        }
                                    }
                                }.frame(maxWidth: .infinity, alignment: .leading)
                            }.buttonStyle(.plain)
                            Toggle(L10n.tr("启用闹钟"), isOn: Binding(get: { alarm.isEnabled }, set: { _ in Task { await store.toggle(alarm) } }))
                                .labelsHidden().accessibilityLabel(L10n.format("alarm.enable", alarm.timeText))
                        }
                            if missing != nil { syncButton }
                        }.padding(.vertical, 6)
                        .swipeActions { Button(L10n.tr("删除"), role: .destructive) { Task { await store.delete(alarm) } } }
                    }
                }
                Section {
                    Label(L10n.tr("离线规则 · 系统级提醒"), systemImage: "checkmark.shield")
                    Text(L10n.tr("180 天和 360 次是应用预排预算，不是系统保证。请定期打开应用补排。"))
                        .font(.footnote).foregroundStyle(.secondary)
                    if store.reachedSystemAlarmLimit {
                        Text(L10n.tr("已达到系统闹钟容量，部分日期尚未排程。"))
                            .font(.footnote).foregroundStyle(.orange)
                    }
                    if let last = store.futureScheduled.last {
                        Text(L10n.format("alarm.last", last.date.formatted(.dateTime.year().month().day().hour().minute().locale(L10n.locale)))).font(.footnote)
                    }
                    if let summary = store.syncSummary { Text(summary).font(.footnote) }
                    syncButton
                }
            }
            .navigationTitle(L10n.tr("假日闹钟"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("放假模式"), systemImage: "sun.max") { showingVacation = true }.accessibilityIdentifier("openVacation")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("新建闹钟"), systemImage: "plus") {
                        guard store.alarms.count < store.alarmLimit else {
                            store.errorMessage = L10n.format("edition.alarmLimit", store.alarmLimit)
                            return
                        }
                        editing = SmartAlarm()
                        editing?.label = L10n.tr("早起通勤")
                    }
                        .accessibilityIdentifier("addAlarm")
                }
                if store.isBusy && !isManuallySyncing { ToolbarItem(placement: .topBarLeading) { ProgressView() } }
            }
            .disabled(store.isBusy || store.loadFailed)
            .editorSavingOverlay(isManuallySyncing, label: "重新同步系统闹钟", identifier: "alarmSyncProgress")
            .sheet(isPresented: $showingVacation) { VacationView(store: store) }
            .sheet(item: $editing) { AlarmEditorView(store: store, draft: $0) }
            .alert(L10n.tr("同步完成"), isPresented: $syncResult) {
                Button(L10n.tr("确定"), role: .cancel) { }
            } message: {
                Text((store.syncSummary ?? L10n.format("alarm.queued", store.futureScheduled.count)) + (store.reachedSystemAlarmLimit ? "\n" + L10n.tr("已达到系统闹钟容量，部分日期尚未排程。") : ""))
            }
        }
    }

    private var syncButton: some View {
        Button(L10n.tr("重新同步系统闹钟")) {
            guard !isManuallySyncing, !store.isBusy, !store.loadFailed else { return }
            isManuallySyncing = true
            Task {
                defer { isManuallySyncing = false }
                guard !store.isBusy, !store.loadFailed else { return }
                await store.refresh(requestPermission: true)
                syncResult = store.didVerifySchedule && store.errorMessage == nil
            }
        }.buttonStyle(.borderless)
    }
}
