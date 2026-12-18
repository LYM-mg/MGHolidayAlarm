import SwiftUI

struct AlarmEditorView: View {
    @Bindable var store: AlarmStore
    @State var draft: SmartAlarm
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker(L10n.tr("响铃时间"), selection: Binding(get: {
                        Calendar.current.date(from: DateComponents(hour: draft.hour, minute: draft.minute)) ?? .now
                    }, set: {
                        draft.hour = Calendar.current.component(.hour, from: $0)
                        draft.minute = Calendar.current.component(.minute, from: $0)
                    }), displayedComponents: .hourAndMinute).datePickerStyle(.wheel).labelsHidden()
                    TextField(L10n.tr("闹钟名称"), text: $draft.label).accessibilityIdentifier("alarmLabel")
                    Toggle(L10n.tr("开启闹钟"), isOn: $draft.isEnabled).accessibilityIdentifier("alarmEnabled")
                }
                Section(L10n.tr("每周作息")) {
                    ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                        Toggle(L10n.weekday(day), isOn: Binding(get: { draft.weekdays.contains(day) }, set: { on in
                            if on { draft.weekdays.insert(day) } else { draft.weekdays.remove(day) }
                        }))
                    }
                }
                Section {
                    Toggle(L10n.tr("节假日不响，补班日响"), isOn: $draft.skipsHolidays)
                    if draft.skipsHolidays {
                        ForEach(HolidayRegion.allCases) { region in
                            Toggle(region.title, isOn: Binding(get: { draft.regions.contains(region) }, set: { on in
                                if on { draft.regions.insert(region) } else { draft.regions.remove(region) }
                            }))
                        }
                    }
                } header: { Text(L10n.tr("假期规则")) } footer: {
                    Text(L10n.tr("多地区：任一地区放假则休息。手动日期覆盖优先于假期。时间与日期均以设备当前时区解释，旅行后请打开应用重新同步。"))
                }
                Section(L10n.tr("贪睡")) {
                    Picker(L10n.tr("贪睡时长"), selection: $draft.snoozeMinutes) {
                        ForEach(1...60, id: \.self) { Text(L10n.format("snooze.minutes", $0)).tag($0) }
                    }.accessibilityIdentifier("snoozeMinutes")
                    Text(L10n.tr("默认 9 分钟。修改只影响后续响铃，不中断当前贪睡。"))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section(L10n.tr("铃声")) {
                    Picker(L10n.tr("闹钟铃声"), selection: $draft.soundID) {
                        Text(L10n.tr("系统默认")).tag(UUID?.none)
                        ForEach(store.ringtones) { Text($0.name).tag(Optional($0.id)) }
                    }
                    Text(L10n.tr("可先到铃声库导入音乐或录音。贪睡倒计时支持锁屏与灵动岛展示。"))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section(L10n.tr("未来响铃 · 规则预览，保存后才排程")) {
                    let dates = store.engine.occurrences(for: draft, after: .now, overrides: store.overrides)
                    if dates.isEmpty { Text(L10n.tr("未来 60 天内无可排程日期，请检查作息与数据覆盖年份。")) }
                    ForEach(Array(dates.prefix(5)), id: \.self) { Text($0, format: .dateTime.month().day().weekday().hour().minute()) }
                }
            }
            .navigationTitle(L10n.tr("编辑闹钟")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L10n.tr("取消")) { dismiss() }.accessibilityIdentifier("cancelAlarm") }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("保存")) { Task { await store.save(draft); if store.errorMessage == nil { dismiss() } } }
                        .disabled(store.isBusy || (draft.skipsHolidays && draft.regions.isEmpty)).accessibilityIdentifier("saveAlarm")
                }
            }
            .interactiveDismissDisabled(store.isBusy).disabled(store.isBusy)
        }
    }
}