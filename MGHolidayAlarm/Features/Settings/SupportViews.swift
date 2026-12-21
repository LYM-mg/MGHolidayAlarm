import SwiftUI
import WebKit

struct AppAboutView: View {
    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—" }
    private var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—" }

    var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    if let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any],
                       let icon = icons["CFBundlePrimaryIcon"] as? [String: Any],
                       let name = (icon["CFBundleIconFiles"] as? [String])?.last,
                       let image = UIImage(named: name) {
                        Image(uiImage: image).resizable().frame(width: 72, height: 72).clipShape(RoundedRectangle(cornerRadius: 16))
                    } else {
                        Image(systemName: "alarm.fill").font(.largeTitle).foregroundStyle(.green).frame(width: 72, height: 72)
                    }
                    Text(L10n.tr("假日闹钟")).font(.title2.bold())
                    Text("\(version) (\(build))").foregroundStyle(.secondary).accessibilityIdentifier("appVersion")
                    Link(L10n.tr("检查更新"), destination: URL(string: "https://github.com/LYM-mg/MGHolidayAlarm/releases")!)
                }.frame(maxWidth: .infinity).padding(.vertical, 16)
            }
            NavigationLink(L10n.tr("去评分")) { FeedbackView(rating: true) }
            NavigationLink(L10n.tr("功能介绍")) { ReleaseHistoryView() }
            NavigationLink(L10n.tr("条款与规则")) { AppTermsView().navigationTitle(L10n.tr("条款与规则")) }
        }.navigationTitle(L10n.tr("关于假日闹钟"))
    }
}

struct FeedbackView: View {
    let rating: Bool
    @State private var stars = 0
    @State private var message = ""
    @State private var mailUnavailable = false
    @Environment(\.openURL) private var openURL
    private var title: String { L10n.tr(rating ? "去评分" : "反馈") }

    var body: some View {
        Form {
            if rating {
                HStack {
                    ForEach(1...5, id: \.self) { value in
                        Button { stars = value } label: {
                            Image(systemName: value <= stars ? "star.fill" : "star").font(.title2).foregroundStyle(.orange)
                        }.buttonStyle(.borderless).accessibilityLabel("\(value) / 5")
                            .accessibilityAddTraits(stars == value ? .isSelected : [])
                    }
                }
            }
            TextField(L10n.tr("反馈内容"), text: $message, axis: .vertical).lineLimit(4...10)
            Button(L10n.tr("打开邮件草稿")) {
                var url = URLComponents()
                url.scheme = "mailto"
                url.path = "1292043630@qq.com"
                url.queryItems = [URLQueryItem(name: "subject", value: title),
                                  URLQueryItem(name: "body", value: rating ? "\(stars)/5 ⭐\n\n\(message)" : message)]
                if let destination = url.url { openURL(destination) { accepted in mailUnavailable = !accepted } }
            }.disabled(rating ? stars == 0 : message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Text("1292043630@qq.com").textSelection(.enabled).font(.footnote)
        }.navigationTitle(title)
            .alert(L10n.tr("无法打开邮件应用"), isPresented: $mailUnavailable) { Button(L10n.tr("确定")) {} }
    }
}

struct AppHelpView: View {
    var body: some View {
        List {
            Label(L10n.tr("新建闹钟后选择时间与重复方式，再允许系统闹钟权限。"), systemImage: "alarm")
            Label(L10n.tr("在日历中查看休假、补班与已登记的系统排程。"), systemImage: "calendar")
            Label(L10n.tr("可先到铃声库导入音乐或录音。贪睡倒计时支持锁屏与灵动岛展示。"), systemImage: "waveform")
            Label(L10n.tr("长按桌面，添加“假日清晨”小组件。支持小、中、大号，显示下一次响铃和假期倒计时。"), systemImage: "square.grid.2x2")
        }.navigationTitle(L10n.tr("帮助"))
    }
}

struct AppTermsView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView()
        let title = L10n.tr("条款与规则")
        let terms = L10n.tr("闹钟依赖系统权限与设备设置；重要事项请使用备用提醒。假期数据仅供参考。只导入有权使用的音频。录音和铃声保存在本机；仅在你主动发送邮件时，反馈内容才会离开应用。")
        view.loadHTMLString("""
        <!doctype html><html lang="\(L10n.language)"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><style>:root{color-scheme:light dark}body{font: -apple-system-body; line-height:1.6; margin:24px}</style><h1>\(title)</h1><p>\(terms)</p></html>
        """, baseURL: nil)
        return view
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
