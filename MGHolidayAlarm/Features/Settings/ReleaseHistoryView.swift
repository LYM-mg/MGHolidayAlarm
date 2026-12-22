import SwiftUI

private struct ReleaseEntry: Identifiable {
    var id: String
    var released: Bool
    var highlights: [String]

    static let history = [
        ReleaseEntry(id: "1.0.5", released: false, highlights: [
            "缺少年度假期安排时，日历仍显示中国大陆、香港、美国、德国及巴伐利亚州的常见节日名称。",
            "月历只提示一次缺少年度假期安排；应响但未登记的提醒单独标为未排程。",
            "节日名称仅供显示，不推断连休、补假或补班，也不改变闹钟排程。"
        ]),
        ReleaseEntry(id: "1.0.4", released: false, highlights: [
            "设置新增免费版与 Pro 体验切换，不收费且保留现有数据。",
            "免费版最多新建 2 个闹钟，Pro 体验最多 8 个，并显示皇冠徽章。",
            "改进系统排程恢复：重启后可核对登记记录并重试取消。",
            "首页显示首个未登记日期及原因，并可直接重新同步。",
            "保存和手动同步时显示居中加载指示器，设置页同步后显示结果。"
        ]),
        ReleaseEntry(id: "1.0.3", released: true, highlights: [
            "闹钟列表显示下一次已登记提醒和最近的排程缺口。",
            "同步保留未变更的提醒，并报告部分失败。",
            "保存放假计划或作息模板前可查看排程影响。"
        ]),
        ReleaseEntry(id: "1.0.2", released: true, highlights: [
            "放假模式：按日期范围暂停指定闹钟，结束后恢复原有规则。",
            "日历显示响铃或跳过原因；闹钟列表显示各自最后一条已核验的排程。",
            "多个闹钟可共用作息模板，支持双休、大小周、地区假期、手动覆盖及自定义轮班周期。",
            "可分别设置常规、补班日和休息日铃声；休息日响铃默认关闭。"
        ]),
        ReleaseEntry(id: "1.0.1", released: true, highlights: [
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
