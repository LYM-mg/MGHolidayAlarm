import SwiftUI

struct AlarmListView: View {
    @Bindable var store: AlarmStore
    @State private var editing: SmartAlarm?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Label(L10n.tr("让假期，自然醒"), systemImage: "sun.horizon.fill").font(.headline).foregroundStyle(.orange)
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
                    ForEach(store.alarms) { alarm in
                        HStack {
                            Button { editing = alarm } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(alarm.timeText).font(.system(size: 42, weight: .light, design: .rounded))
                                    Text(alarm.label.isEmpty ? L10n.tr("闹钟") : alarm.label).font(.headline)
                                    Label(L10n.tr(alarm.skipsHolidays ? "智能跳过假期 · 含补班" : "按每周作息响铃"), systemImage: "leaf")
                                        .font(.caption).foregroundStyle(.secondary)
                                    let queued = store.futureScheduled.filter { $0.alarmID == alarm.id }.count
                                    Text(alarm.isEnabled ? L10n.format("alarm.queued", queued) : L10n.tr("已关闭")).font(.caption).foregroundStyle(.orange)
                                }.frame(maxWidth: .infinity, alignment: .leading)
                            }.buttonStyle(.plain)
                            Toggle(L10n.tr("启用闹钟"), isOn: Binding(get: { alarm.isEnabled }, set: { _ in Task { await store.toggle(alarm) } }))
                                .labelsHidden().accessibilityLabel(L10n.format("alarm.enable", alarm.timeText))
                        }.padding(.vertical, 6)
                        .swipeActions { Button(L10n.tr("删除"), role: .destructive) { Task { await store.delete(alarm) } } }
                    }
                }
                Section {
                    Label(L10n.tr("离线规则 · 系统级提醒"), systemImage: "checkmark.shield")
                    Text(L10n.tr("最多预排未来 60 天内的 28 次提醒，由已开启闹钟均分。请在排程用完前打开应用补充；未覆盖年份不会自动排程。"))
                        .font(.footnote).foregroundStyle(.secondary)
                    if let last = store.futureScheduled.last {
                        Text(L10n.format("alarm.last", last.date.formatted(.dateTime.year().month().day().hour().minute().locale(L10n.locale)))).font(.footnote)
                    }
                    Button(L10n.tr("重新同步系统闹钟")) { Task { await store.refresh(requestPermission: true) } }
                }
            }
            .navigationTitle(L10n.tr("假日闹钟"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("新建闹钟"), systemImage: "plus") { editing = SmartAlarm(); editing?.label = L10n.tr("早起通勤") }
                        .accessibilityIdentifier("addAlarm")
                }
                if store.isBusy { ToolbarItem(placement: .topBarLeading) { ProgressView() } }
            }
            .disabled(store.isBusy || store.loadFailed)
            .sheet(item: $editing) { AlarmEditorView(store: store, draft: $0) }
        }
    }
}
