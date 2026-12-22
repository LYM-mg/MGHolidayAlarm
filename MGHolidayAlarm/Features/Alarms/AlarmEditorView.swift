import SwiftUI

struct AlarmEditorView: View {
    @Bindable var store: AlarmStore
    @State var draft: SmartAlarm
    @State private var isSaving = false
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
                Section {
                    Picker(L10n.tr("重复方式"), selection: Binding(get: { draft.oneTimeDate != nil }, set: { once in
                        draft.oneTimeDate = once ? .now : nil
                    })) {
                        Text(L10n.tr("重复")).tag(false)
                        Text(L10n.tr("一次性")).tag(true)
                    }
                    if let date = draft.oneTimeDate {
                        DatePicker(L10n.tr("响铃日期"), selection: Binding(get: { draft.oneTimeDate ?? date }, set: { draft.oneTimeDate = $0 }), displayedComponents: .date)
                    }
                }
                if draft.oneTimeDate == nil {
                    Picker(L10n.tr("作息模板"), selection: $draft.templateID) {
                        Text(L10n.tr("独立作息")).tag(UUID?.none)
                        ForEach(store.templates) { Text($0.name).tag(Optional($0.id)) }
                    }
                }
                if draft.oneTimeDate == nil && draft.templateID == nil {
                Section(L10n.tr("每周作息")) {
                    Toggle(L10n.tr("大小周"), isOn: Binding(get: { draft.workingSaturdayAnchor != nil }, set: { enabled in
                        draft.workingSaturdayAnchor = enabled ? .now : nil
                    }))
                    if let anchor = draft.workingSaturdayAnchor {
                        DatePicker(L10n.tr("选择补班周内的一天"), selection: Binding(get: { draft.workingSaturdayAnchor ?? anchor }, set: { draft.workingSaturdayAnchor = $0 }), displayedComponents: .date)
                    }
                    ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                        if day != 7 || draft.workingSaturdayAnchor == nil {
                        Toggle(L10n.weekday(day), isOn: Binding(get: { draft.weekdays.contains(day) }, set: { on in
                            if on { draft.weekdays.insert(day) } else { draft.weekdays.remove(day) }
                        }))
                        }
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
                    if draft.oneTimeDate == nil {
                        soundPicker("补班日铃声", selection: $draft.makeupSoundID)
                        Toggle(L10n.tr("休息日也响铃"), isOn: Binding(get: { draft.ringsOnRestDays == true }, set: { draft.ringsOnRestDays = $0 }))
                        if draft.ringsOnRestDays == true { soundPicker("休息日铃声", selection: $draft.restSoundID) }
                    }
                    Text(L10n.tr("可先到铃声库导入音乐或录音。贪睡倒计时支持锁屏与灵动岛展示。"))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section(L10n.tr("未来响铃 · 规则预览，保存后才排程")) {
                    let dates = store.engine.occurrences(for: store.resolve(draft), after: .now, overrides: store.overrides(for: draft), vacation: store.vacation)
                    if dates.isEmpty { Text(L10n.tr("暂无可排程日期，请检查响铃时间、作息和假期数据。")) }
                    ForEach(Array(dates.prefix(5)), id: \.self) { Text($0, format: .dateTime.month().day().weekday().hour().minute()) }
                }
            }
            .navigationTitle(L10n.tr("编辑闹钟")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L10n.tr("取消")) { dismiss() }.accessibilityIdentifier("cancelAlarm") }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("保存")) {
                        guard !isSaving, !store.isBusy, !store.loadFailed else { return }
                        isSaving = true
                        Task {
                            defer { isSaving = false }
                            guard !store.isBusy, !store.loadFailed else { return }
                            await store.save(draft)
                            if store.errorMessage == nil { dismiss() }
                        }
                    }
                        .disabled(store.isBusy || (draft.oneTimeDate == nil && draft.templateID == nil && draft.skipsHolidays && draft.regions.isEmpty) ||
                            (draft.isEnabled && draft.oneTimeDate != nil && store.engine.occurrences(for: draft, after: .now, overrides: [:]).isEmpty))
                        .accessibilityIdentifier("saveAlarm")
                }
            }
            .interactiveDismissDisabled(store.isBusy).disabled(store.isBusy)
        }
        .editorSavingOverlay(isSaving)
    }
    private func soundPicker(_ title: String, selection: Binding<UUID?>) -> some View {
        Picker(L10n.tr(title), selection: selection) {
            Text(L10n.tr("沿用闹钟铃声")).tag(UUID?.none)
            ForEach(store.ringtones) { Text($0.name).tag(Optional($0.id)) }
        }
    }
}

extension View {
    func editorSavingOverlay(_ isSaving: Bool, label: String = "保存", identifier: String = "editorSavingProgress") -> some View {
        disabled(isSaving)
            .accessibilityHidden(isSaving)
            .interactiveDismissDisabled(isSaving)
            .overlay {
                if isSaving {
                    ZStack {
                        Color.black.opacity(0.2).ignoresSafeArea()
                        ProgressView()
                            .controlSize(.large)
                            .padding(24)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
                            .accessibilityLabel(L10n.tr(label))
                            .accessibilityIdentifier(identifier)
                    }
                }
            }
    }
}
