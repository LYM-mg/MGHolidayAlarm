import SwiftUI

struct SettingsView: View {
    @Bindable var store: AlarmStore
    @Environment(\.openURL) private var openURL
    @AppStorage(L10n.languageKey, store: L10n.preferences) private var language = "zh-Hans"
    @AppStorage(AppAppearance.storageKey) private var appearance = "system"
    @State private var isSyncingAlarms = false
    @State private var showingSyncResult = false
    @State private var syncResult = ""

    private func sourcePage(region: HolidayRegion, year: Int) -> URL? {
        switch region {
        case .cn: URL(string: "https://www.gov.cn/zhengce/zhengcewenjianku/")
        case .hk: URL(string: "https://www.gov.hk/en/about/abouthk/holiday/\(year).htm")
        case .us: URL(string: "https://www.opm.gov/policy-data-oversight/pay-leave/federal-holidays/")
        case .germany: URL(string: "https://date.nager.at/api/v3/PublicHolidays/\(year)/DE")
        case .bavaria: URL(string: "https://www.gesetze-bayern.de/Content/Document/BayFTG")
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section(L10n.tr("版本体验")) {
                    Toggle(L10n.tr("Pro 体验"), isOn: $store.isProPreview)
                        .accessibilityIdentifier("proPreview")
                    HStack {
                        Text(L10n.tr(store.isProPreview ? "当前：Pro 版" : "当前：免费版"))
                        Spacer()
                        if store.isProPreview { VIPBadge() }
                    }
                    Text(L10n.tr("仅用于本机体验，不收费。切换版本不会删除数据或取消现有闹钟。"))
                        .font(.footnote).foregroundStyle(.secondary)
                    Text(L10n.tr("免费版支持 2 个闹钟、单地区假期和 1 个自定义铃声。Pro 支持 8 个闹钟、多地区、轮班与模板、批量放假和分日铃声。"))
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section(L10n.tr("个性化")) {
                    Picker(L10n.tr("语言"), selection: Binding(
                        get: { L10n.resolvedLanguage(language) }, set: { language = $0 })) {
                        Text("简体中文").tag("zh-Hans")
                        Text("繁體中文").tag("zh-Hant")
                        Text("English").tag("en")
                    }.accessibilityIdentifier("appLanguage")
                    Picker(L10n.tr("外观主题"), selection: Binding(
                        get: { AppAppearance.resolve(appearance).rawValue }, set: { appearance = $0 })) {
                        ForEach(AppAppearance.allCases, id: \.rawValue) { theme in
                            Text(verbatim: theme.title(language: L10n.resolvedLanguage(language)))
                                .tag(theme.rawValue)
                                .accessibilityIdentifier("appearance-\(theme.rawValue)")
                        }
                    }.id(language).accessibilityIdentifier("appAppearance")
                    Text(L10n.tr("语言应用于界面和组件；系统权限提示与桌面名称由 iOS 语言设置决定。"))
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section(L10n.tr("系统闹钟")) {
                    Label(L10n.tr(store.authorized ? "已获得闹钟权限" : "未获得闹钟权限"), systemImage: store.authorized ? "checkmark.shield.fill" : "exclamationmark.shield")
                    Button(L10n.tr("授权并同步")) { authorizeAndSync() }
                        .disabled(isSyncingAlarms || store.isBusy || store.loadFailed)
                    Button(L10n.tr("打开系统设置")) { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }
                    Text(L10n.tr("已登记的系统闹钟由 AlarmKit 管理，不依赖应用后台保活。滚动排程的补充需要重新打开应用，系统后台刷新不能保证执行。"))
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section(L10n.tr("桌面组件与灵动岛")) {
                    Picker(L10n.tr("假期倒计时地区"), selection: Binding(get: { store.widgetRegion }, set: { store.setWidgetRegion($0) })) {
                        ForEach(HolidayRegion.allCases) { Text($0.title).tag($0) }
                    }
                    Text(L10n.tr("长按桌面，添加“假日清晨”小组件。支持小、中、大号，显示下一次响铃和假期倒计时。"))
                        .font(.footnote).foregroundStyle(.secondary)
                    Text(L10n.tr("灵动岛与锁屏活动在贪睡倒计时阶段显示。需允许实时活动且设备支持；组件刷新由系统决定，不用于后台补排。"))
                        .font(.footnote).foregroundStyle(.secondary)
                    if let error = store.widgetSyncError { Label(error, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.red) }
                }
                NavigationLink(L10n.tr("作息模板")) { WorkTemplatesView(store: store).toolbarVisibility(.hidden, for: .tabBar) }
                Section(L10n.tr("帮助与关于")) {
                    NavigationLink(L10n.tr("帮助")) { AppHelpView().toolbarVisibility(.hidden, for: .tabBar) }
                    NavigationLink(L10n.tr("反馈")) { FeedbackView(rating: false).toolbarVisibility(.hidden, for: .tabBar) }
                    NavigationLink(L10n.tr("关于假日闹钟")) { AppAboutView().toolbarVisibility(.hidden, for: .tabBar) }
                }
                Section(L10n.tr("离线数据与来源")) {
                    ForEach(HolidayRegion.allCases) { region in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(region.title).font(.headline)
                            let data = store.engine.datasets.filter { $0.region == region && $0.year >= 2020 }.sorted { $0.year < $1.year }
                            Text(L10n.format("settings.years", data.map { String($0.year) }.joined(separator: ", "))).font(.caption).foregroundStyle(.secondary)
                            ForEach(data, id: \.year) { item in
                                if let first = item.source.split(separator: " ").first, let url = URL(string: String(first)) {
                                    Link(L10n.format("settings.source", String(item.year)), destination: url).font(.caption)
                                }
                            }
                            let nextYear = L10n.displayCalendar.component(.year, from: .now) + 1
                            if !data.contains(where: { $0.year == nextYear }), let url = sourcePage(region: region, year: nextYear) {
                                Link(destination: url) {
                                    Text(L10n.format("settings.source", String(nextYear)) + " · " + L10n.tr("尚未内置"))
                                }.font(.caption)
                            }
                        }.padding(.vertical, 4)
                    }
                    Text(L10n.tr("香港为公众假期，不等同于法定假日。美国为全国公共假日；德国支持全国与巴伐利亚州示例，不代表全欧洲。请以官方公告及雇主安排为准。"))
                        .font(.footnote).foregroundStyle(.secondary)
                    Link(L10n.tr("节气来源：香港天文台（2020–2030）"), destination: URL(string: "https://www.hko.gov.hk/en/gts/time/conversion.htm")!)
                        .font(.caption)
                }
            }.navigationTitle(L10n.tr("设置"))
        }
        .editorSavingOverlay(isSyncingAlarms, label: "授权并同步", identifier: "settingsAlarmSyncProgress")
        .alert(L10n.tr("同步完成"), isPresented: $showingSyncResult) {
            Button(L10n.tr("确定"), role: .cancel) { }
        } message: {
            Text(syncResult)
        }
    }

    private func authorizeAndSync() {
        guard !isSyncingAlarms, !store.isBusy, !store.loadFailed else { return }
        isSyncingAlarms = true
        Task {
            defer { isSyncingAlarms = false }
            guard !store.isBusy, !store.loadFailed else { return }
            await store.refresh(requestPermission: true)
            // Errors are presented by ContentView's shared alert.
            guard store.didVerifySchedule, store.errorMessage == nil else { return }
            syncResult = store.syncSummary ?? L10n.format("alarm.queued", store.futureScheduled.count)
            if store.reachedSystemAlarmLimit {
                syncResult += "\n" + L10n.tr("已达到系统闹钟容量，部分日期尚未排程。")
            }
            showingSyncResult = true
        }
    }
}
