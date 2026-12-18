//
//  ContentView.swift
//  MGHolidayAlarm
//
//  Created by Nicky on 2026/12/18.
//

import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var store = AlarmStore()
    @State private var selectedTab = 0
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var store = store
        TabView(selection: $selectedTab) {
            Tab("闹钟", systemImage: "alarm.fill", value: 0) { AlarmListView(store: store) }
            Tab("日历", systemImage: "calendar", value: 1) { HolidayCalendarView(store: store) }
            Tab("铃声", systemImage: "waveform", value: 2) { RingtoneLibraryView(store: store) }
            Tab("设置", systemImage: "slider.horizontal.3", value: 3) { SettingsView(store: store) }
        }
        .tint(.orange)
        .alert("需要注意", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
            Button("知道了") { store.errorMessage = nil }
        } message: { Text(store.errorMessage ?? "") }
        .task { await store.refresh() }
        .task { await store.observeSystemAlarms() }
        .onOpenURL { url in
            guard url.scheme == "holidayalarm" else { return }
            selectedTab = url.host == "calendar" ? 1 : 0
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await store.refresh() } }
            else { store.stopPreview() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            Task { await store.refresh() }
        }
    }
}

private struct AlarmListView: View {
    @Bindable var store: AlarmStore
    @State private var editing: SmartAlarm?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("让假期，自然醒", systemImage: "sun.horizon.fill")
                            .font(.headline).foregroundStyle(.orange)
                        if store.authorized, store.didVerifySchedule, let next = store.futureScheduled.first {
                            Text(next.date, format: .dateTime.hour().minute()).font(.system(size: 48, weight: .light, design: .rounded))
                            Text("下一次系统闹钟 · \(next.date.formatted(.dateTime.month().day().weekday()))")
                                .foregroundStyle(.secondary)
                        } else {
                            Text("把安心留给清晨").font(.title2.bold())
                            Text(store.authorized ? "暂无已确认的系统排程" : "保存并开启闹钟时，将申请系统闹钟权限")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }.padding(.vertical, 12)
                }.listRowBackground(Color.orange.opacity(0.08))

                Section("我的闹钟") {
                    if store.alarms.isEmpty {
                        ContentUnavailableView("还没有闹钟", systemImage: "alarm", description: Text("点右上角 +，设置属于你的工作日清晨"))
                    }
                    ForEach(store.alarms) { alarm in
                        HStack(spacing: 16) {
                            Button { editing = alarm } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(alarm.timeText).font(.system(size: 42, weight: .light, design: .rounded))
                                        .foregroundStyle(alarm.isEnabled ? .primary : .secondary)
                                    Text(alarm.label.isEmpty ? "闹钟" : alarm.label).font(.headline)
                                    Label(alarm.skipsHolidays ? "智能跳过假期 · 含补班" : "按每周作息响铃", systemImage: "leaf")
                                        .font(.caption).foregroundStyle(.secondary)
                                    let queued = store.futureScheduled.filter { $0.alarmID == alarm.id }
                                    Text(alarm.isEnabled ? "系统已登记 \(queued.count) 次" : "已关闭")
                                        .font(.caption).foregroundStyle(.orange)
                                }.frame(maxWidth: .infinity, alignment: .leading)
                            }.buttonStyle(.plain)
                            Toggle("启用闹钟", isOn: Binding(get: { alarm.isEnabled }, set: { _ in Task { await store.toggle(alarm) } }))
                                .labelsHidden().accessibilityLabel("\(alarm.timeText) 启用闹钟")
                        }.padding(.vertical, 6)
                        .swipeActions { Button("删除", role: .destructive) { Task { await store.delete(alarm) } } }
                    }
                }
                Section {
                    Label("离线规则 · 系统级提醒", systemImage: "checkmark.shield")
                    Text("最多预排未来 60 天内的 28 次提醒，由已开启闹钟均分。请在排程用完前打开应用补充；未覆盖年份不会自动排程。")
                        .font(.footnote).foregroundStyle(.secondary)
                    if let last = store.futureScheduled.last {
                        Text("当前最远排程：\(last.date.formatted(date: .abbreviated, time: .shortened))")
                            .font(.footnote)
                    }
                    Button("重新同步系统闹钟") { Task { await store.refresh(requestPermission: true) } }
                }
            }
            .navigationTitle("假日闹钟")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("新建闹钟", systemImage: "plus") { editing = SmartAlarm() }
                        .accessibilityIdentifier("addAlarm")
                }
                if store.isBusy { ToolbarItem(placement: .topBarLeading) { ProgressView() } }
            }
            .disabled(store.isBusy || store.loadFailed)
            .sheet(item: $editing) { alarm in AlarmEditorView(store: store, draft: alarm) }
        }
    }
}

private struct AlarmEditorView: View {
    @Bindable var store: AlarmStore
    @State var draft: SmartAlarm
    @Environment(\.dismiss) private var dismiss
    private let week = [(2, "一"), (3, "二"), (4, "三"), (5, "四"), (6, "五"), (7, "六"), (1, "日")]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("响铃时间", selection: Binding(get: {
                        Calendar.current.date(from: DateComponents(hour: draft.hour, minute: draft.minute)) ?? .now
                    }, set: { date in
                        draft.hour = Calendar.current.component(.hour, from: date)
                        draft.minute = Calendar.current.component(.minute, from: date)
                    }), displayedComponents: .hourAndMinute).datePickerStyle(.wheel).labelsHidden()
                    TextField("闹钟名称", text: $draft.label).accessibilityIdentifier("alarmLabel")
                    Toggle("开启闹钟", isOn: $draft.isEnabled)
                }
                Section("每周作息") {
                    ForEach(week, id: \.0) { day in
                        Toggle("星期\(day.1)", isOn: Binding(get: { draft.weekdays.contains(day.0) }, set: { on in
                            if on { draft.weekdays.insert(day.0) } else { draft.weekdays.remove(day.0) }
                        }))
                    }
                }
                Section {
                    Toggle("节假日不响，补班日响", isOn: $draft.skipsHolidays)
                    if draft.skipsHolidays {
                        ForEach(HolidayRegion.allCases) { region in
                            Toggle(region.title, isOn: Binding(get: { draft.regions.contains(region) }, set: { on in
                                if on { draft.regions.insert(region) } else { draft.regions.remove(region) }
                            }))
                        }
                    }
                } header: { Text("假期规则") } footer: {
                    Text("多地区：任一地区放假则休息。手动日期覆盖优先于假期。时间与日期均以设备当前时区解释，旅行后请打开应用重新同步。")
                }
                Section("铃声") {
                    Picker("闹钟铃声", selection: $draft.soundID) {
                        Text("系统默认").tag(UUID?.none)
                        ForEach(store.ringtones) { sound in Text(sound.name).tag(Optional(sound.id)) }
                    }
                    Text("可先到铃声库导入本地音频。响铃时可稍后 9 分钟，贪睡倒计时支持锁屏与灵动岛展示。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("未来响铃 · 规则预览，保存后才排程") {
                    let dates = store.engine.occurrences(for: draft, after: .now, overrides: store.overrides)
                    if dates.isEmpty { Text("未来 60 天内无可排程日期，请检查作息与数据覆盖年份。") }
                    ForEach(Array(dates.prefix(5)), id: \.self) { date in
                        Text(date, format: .dateTime.month().day().weekday().hour().minute())
                    }
                }
            }
            .navigationTitle("编辑闹钟").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        Task { await store.save(draft); dismiss() }
                    }.disabled(store.isBusy || (draft.skipsHolidays && draft.regions.isEmpty))
                        .accessibilityIdentifier("saveAlarm")
                }
            }
            .interactiveDismissDisabled(store.isBusy)
            .disabled(store.isBusy)
        }
    }
}

private struct RingtoneLibraryView: View {
    @Bindable var store: AlarmStore
    @State private var importing = false
    @State private var start = 0.0
    @State private var duration = 30.0

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label("你的音乐，你的清晨", systemImage: "waveform.circle.fill").font(.title3.bold())
                    Text("导入你有权使用的本地音频，截取片段并转为 CAF。Apple Music 订阅歌曲与其他 DRM 音频不支持导入。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("导入前设置裁剪区间") {
                    HStack { Text("起点（秒）"); TextField("0", value: $start, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                    Stepper("片段时长：\(Int(duration)) 秒", value: $duration, in: 1...30)
                    Button("从文件导入音频", systemImage: "square.and.arrow.down") { importing = true }
                }
                Section("可用铃声") {
                    Label("系统默认", systemImage: "bell.fill")
                    ForEach(store.ringtones) { sound in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(sound.name)
                                Text("CAF · \(Int(sound.duration)) 秒").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("试听", systemImage: "play.circle") { store.preview(sound) }.labelStyle(.iconOnly)
                        }
                    }
                    Button("停止试听", systemImage: "stop.circle") { store.stopPreview() }
                }
            }
            .navigationTitle("铃声库")
            .disabled(store.isBusy || store.loadFailed)
            .fileImporter(isPresented: $importing, allowedContentTypes: [.audio]) { result in
                switch result {
                case .success(let url): store.importAudio(url: url, start: start, duration: duration)
                case .failure(let error): store.errorMessage = error.localizedDescription
                }
            }
            .onDisappear { store.stopPreview() }
        }
    }
}

private struct SettingsView: View {
    @Bindable var store: AlarmStore
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            List {
                Section("系统闹钟") {
                    Label(store.authorized ? "已获得闹钟权限" : "未获得闹钟权限", systemImage: store.authorized ? "checkmark.shield.fill" : "exclamationmark.shield")
                    Button("授权并同步") { Task { await store.refresh(requestPermission: true) } }.disabled(store.isBusy)
                    Button("打开系统设置") { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }
                    Text("已登记的系统闹钟由 AlarmKit 管理，不依赖应用后台保活。滚动排程的补充需要重新打开应用，系统后台刷新不能保证执行。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("桌面组件与灵动岛") {
                    Picker("假期倒计时地区", selection: Binding(get: { store.widgetRegion }, set: { store.setWidgetRegion($0) })) {
                        ForEach(HolidayRegion.allCases) { Text($0.title).tag($0) }
                    }
                    Text("长按桌面 → 添加小组件 → 假日闹钟，选择小号、中号或大号。组件显示下一次已确认排程及假期倒计时，点按可回到对应页面。")
                        .font(.footnote).foregroundStyle(.secondary)
                    Text("灵动岛与锁屏活动在系统闹钟的贪睡倒计时阶段显示，不会在数天前一直常驻；需允许实时活动，且设备支持相应展示。组件刷新由系统决定，不用于后台补排。")
                        .font(.footnote).foregroundStyle(.secondary)
                    if let error = store.widgetSyncError {
                        Label(error, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.red)
                    }
                }
                Section("离线数据与来源") {
                    ForEach(HolidayRegion.allCases) { region in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(region.title).font(.headline)
                            let data = store.engine.datasets.filter { $0.region == region }.sorted { $0.year < $1.year }
                            Text("覆盖年份：" + data.map { String($0.year) }.joined(separator: "、"))
                                .font(.caption).foregroundStyle(.secondary)
                            ForEach(data, id: \.year) { item in
                                if let first = item.source.split(separator: " ").first, let url = URL(string: String(first)) {
                                    Link("\(String(item.year)) 年数据来源 ↗", destination: url).font(.caption)
                                }
                            }
                        }.padding(.vertical, 4)
                    }
                    Text("香港为公众假期，不等同于法定假日。美国为全国公共假日；德国支持全国与巴伐利亚州示例，不代表全欧洲。请以官方公告及雇主安排为准。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("当前版本") {
                    Text("iOS 26+ · 本地优先体验版")
                    Text("未接入内购、远程数据自动更新或录音。数据保存在本机与应用共享容器，不上传音频。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }.navigationTitle("设置")
        }
    }
}

#Preview { ContentView() }
