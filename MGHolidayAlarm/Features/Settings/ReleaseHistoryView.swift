import SwiftUI

private struct ReleaseEntry: Identifiable {
    var id: String
    var released: Bool
    var highlights: [String]

    static let history = [
        ReleaseEntry(id: "1.0.1", released: false, highlights: [
            "一次性闹钟、大小周、排程优化与同步反馈。", "农历月历、角标与快速日期跳转。",
            "自定义铃声排序及浮动试听控制。", "帮助、邮件反馈、评分与版本记录。"
        ]),
        ReleaseEntry(id: "1.0.0", released: true, highlights: [
            "AlarmKit 假期闹钟、自定义贪睡与离线地区日历。", "铃声导入、录音、波形裁剪与试听。",
            "桌面组件、灵动岛，以及三语与主题设置。"
        ])
    ]
}

struct ReleaseHistoryView: View {
    var body: some View {
        List(ReleaseEntry.history) { release in
            Section {
                ForEach(release.highlights, id: \.self) { Text(L10n.tr($0)) }
            } header: {
                Text("v\(release.id) · \(L10n.tr(release.released ? "已发布" : "开发中"))")
            }
        }.navigationTitle(L10n.tr("功能介绍"))
    }
}
