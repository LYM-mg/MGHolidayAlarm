import SwiftUI

struct SettingsView: View {
    @Bindable var store: AlarmStore
    @Environment(\.openURL) private var openURL
    @AppStorage(L10n.languageKey, store: L10n.preferences) private var language = "zh-Hans"
    @AppStorage(AppAppearance.storageKey) private var appearance = "system"

    var body: some View {
        NavigationStack {
            List {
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
                    Button(L10n.tr("授权并同步")) { Task { await store.refresh(requestPermission: true) } }.disabled(store.isBusy)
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
                Section(L10n.tr("离线数据与来源")) {
                    ForEach(HolidayRegion.allCases) { region in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(region.title).font(.headline)
                            let data = store.engine.datasets.filter { $0.region == region }.sorted { $0.year < $1.year }
                            Text(L10n.format("settings.years", data.map { String($0.year) }.joined(separator: ", "))).font(.caption).foregroundStyle(.secondary)
                            ForEach(data, id: \.year) { item in
                                if let first = item.source.split(separator: " ").first, let url = URL(string: String(first)) {
                                    Link(L10n.format("settings.source", String(item.year)), destination: url).font(.caption)
                                }
                            }
                        }.padding(.vertical, 4)
                    }
                    Text(L10n.tr("香港为公众假期，不等同于法定假日。美国为全国公共假日；德国支持全国与巴伐利亚州示例，不代表全欧洲。请以官方公告及雇主安排为准。"))
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section(L10n.tr("当前版本")) {
                    Text("\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"))")
                        .accessibilityIdentifier("appVersion")
                    Text(L10n.tr("iOS 26+ · 本地优先体验版"))
                    Text(L10n.tr("音频与录音只保存在本机共享容器，不上传。未接入内购或年度数据自动更新。"))
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }.navigationTitle(L10n.tr("设置"))
        }
    }
}
