//
//  ContentView.swift
//  MGHolidayAlarm
//
//  Created by 刘远明 on 2026/12/18.
//

import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var store = AlarmStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var store = store
        TabView {
            Tab("闹钟", systemImage: "alarm.fill") { AlarmListView(store: store) }
            Tab("日历", systemImage: "calendar") { HolidayCalendarView(store: store) }
            Tab("铃声", systemImage: "waveform") { RingtoneLibraryView(store: store) }
            Tab("设置", systemImage: "slider.horizontal.3") { SettingsView(store: store) }
        }
        .tint(.orange)
        .alert("需要注意", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
            Button("知道了") { store.errorMessage = nil }
        } message: { Text(store.errorMessage ?? "") }
        .task { await store.refresh() }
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
                    Text("可先到铃声库导入本地音频。首版不提供贪睡按钮。")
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

private struct HolidayCalendarView: View {
    @Bindable var store: AlarmStore
    @State private var selected = Date.now
    @State private var region = HolidayRegion.cn
    private var template: SmartAlarm { var alarm = SmartAlarm(); alarm.regions = [region]; return alarm }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("预览地区", selection: $region) {
                        ForEach(HolidayRegion.allCases) { Text($0.title).tag($0) }
                    }
                    DatePicker("选择日期", selection: $selected, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                }
                Section(selected.formatted(.dateTime.year().month().day().weekday())) {
                    let decision = store.engine.decision(on: selected, alarm: template, overrides: store.overrides)
                    Label(decision.isWorkday ? "班 · \(decision.reason)" : "休 · \(decision.reason)",
                          systemImage: decision.isWorkday ? "briefcase.fill" : "leaf.fill")
                        .foregroundStyle(decision.isWorkday ? .orange : .green)
                    if !decision.hasCoverage {
                        Label("该地区年份暂无数据，仅展示基础作息；智能闹钟不会排程此日期。", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.red).font(.footnote)
                    }
                    Button("这天休息，所有闹钟不响") { Task { await store.setOverride(.rest, date: selected) } }
                    Button("这天上班，所有闹钟照常响") { Task { await store.setOverride(.work, date: selected) } }
                    Button("恢复地区规则", role: .destructive) { Task { await store.setOverride(nil, date: selected) } }
                }
                Section {
                    Text("此处以双休作息预览地区日历。手动覆盖作用于所有闹钟；每个闹钟仍使用自己设定的响铃时间和地区。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("假期日历").disabled(store.isBusy || store.loadFailed)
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
                    Text("未接入内购、远程数据自动更新、桌面组件、灵动岛或录音。数据保存在本机，不上传音频。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }.navigationTitle("设置")
        }
    }
}

#Preview { ContentView() }
