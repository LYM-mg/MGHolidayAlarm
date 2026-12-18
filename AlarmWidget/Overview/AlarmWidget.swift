//
//  AlarmWidget.swift
//  AlarmWidget
//
//  Created by Nicky on 2026/12/18.
//

import WidgetKit
import SwiftUI

struct AlarmWidgetEntry: TimelineEntry {
    var date: Date
    var snapshot: WidgetSnapshot?
}

struct AlarmWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> AlarmWidgetEntry {
        AlarmWidgetEntry(date: .now, snapshot: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (AlarmWidgetEntry) -> Void) {
        completion(AlarmWidgetEntry(date: .now, snapshot: context.isPreview ? .preview : WidgetShared.read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AlarmWidgetEntry>) -> Void) {
        let snapshot = WidgetShared.read()
        let now = Date.now
        var dates: Set<Date> = [now]
        if let expires = snapshot?.updatedAt.addingTimeInterval(86401), expires > now { dates.insert(expires) }
        // Precompute expiry and midnight entries. No background app execution is required.
        for alarm in snapshot?.alarms ?? [] where alarm.date > now {
            dates.insert(alarm.date.addingTimeInterval(1))
        }
        let calendar = Calendar.current
        for offset in 1...14 {
            if let midnight = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) {
                dates.insert(midnight)
            }
        }
        let entries = dates.sorted().map { AlarmWidgetEntry(date: $0, snapshot: snapshot) }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(30 * 60))))
    }
}

struct AlarmWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: AlarmWidgetEntry
    private let cream = Color(red: 0.99, green: 0.97, blue: 0.9)
    private var next: WidgetAlarm? { entry.snapshot?.nextAlarm(at: entry.date) }
    private var holiday: WidgetHoliday? { entry.snapshot?.nextHoliday(at: entry.date) }
    private var countdown: Int? { entry.snapshot?.daysUntilHoliday(at: entry.date) }
    private var large: Bool { family == .systemLarge }

    var body: some View {
        VStack(alignment: .leading, spacing: large ? 18 : 10) {
            HStack {
                Label(L10n.tr("假日闹钟"), systemImage: "sun.horizon.fill")
                    .font(.system(size: 12, weight: .semibold))
                Spacer(minLength: 0)
                if family != .systemSmall {
                    Text(entry.date, format: .dateTime.month().day().weekday()).font(.system(size: 10))
                }
            }.foregroundStyle(cream.opacity(0.8))

            if family == .systemSmall {
                alarmContent
                Spacer(minLength: 0)
                HStack(spacing: 5) {
                    Image(systemName: "leaf.fill")
                    if let countdown, let holiday {
                        Text(countdown == 0 ? L10n.format("holiday.today", L10n.tr(holiday.name)) : L10n.format("holiday.countdown", L10n.tr(holiday.name), countdown))
                    } else { Text(L10n.tr("打开应用查看假期")) }
                }.font(.system(size: 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
            } else {
                HStack(alignment: .center, spacing: 16) {
                    Link(destination: URL(string: "holidayalarm://alarms")!) {
                        alarmContent.frame(maxWidth: .infinity, alignment: .leading)
                    }
                    RoundedRectangle(cornerRadius: 1).fill(cream.opacity(0.18)).frame(width: 1, height: 75)
                    Link(destination: URL(string: "holidayalarm://calendar")!) {
                        holidayContent.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                if large {
                    upcomingList
                    Spacer(minLength: 0)
                    HStack {
                        Image(systemName: "leaf")
                        Text(L10n.regionName(code: entry.snapshot?.regionCode, fallback: entry.snapshot?.regionName ?? "请先打开应用同步"))
                        Spacer()
                    }.font(.caption2).foregroundStyle(cream.opacity(0.65))
                }
                Spacer(minLength: 0)
                statusLine
            }
        }
        .foregroundStyle(cream)
        .environment(\.locale, L10n.locale)
        .widgetURL(URL(string: "holidayalarm://alarms"))
        .containerBackground(for: .widget) {
            ZStack(alignment: .topTrailing) {
                LinearGradient(colors: [Color(red: 0.32, green: 0.49, blue: 0.41), Color(red: 0.13, green: 0.28, blue: 0.23)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle().strokeBorder(.white.opacity(0.045), lineWidth: 24).frame(width: 180, height: 180).offset(x: 55, y: -70)
                Image(systemName: "leaf.fill").font(.system(size: 100)).rotationEffect(.degrees(-25))
                    .foregroundStyle(.white.opacity(0.035)).offset(x: 20, y: 40)
            }
        }
    }

    private var alarmContent: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L10n.tr(entry.snapshot?.needsSync(at: entry.date) == false ? (next == nil ? "暂无后续排程" : "下一次响铃 · 上次确认") : "排程待同步"))
                .font(.system(size: 10)).foregroundStyle(cream.opacity(0.65)).lineLimit(1)
            if let next {
                Text(next.date, format: .dateTime.hour().minute())
                    .font(.system(size: family == .systemSmall ? 36 : 42, weight: .light, design: .rounded))
                    .monospacedDigit().minimumScaleFactor(0.6).lineLimit(1)
                Text(next.date, format: .dateTime.month().day().weekday())
                    .font(.system(size: 11)).lineLimit(1)
            } else {
                Text("— : —").font(.system(size: 34, weight: .light, design: .rounded))
                Text(L10n.tr(entry.snapshot?.authorized == false ? "请授权系统闹钟" : "打开应用设置闹钟"))
                    .font(.system(size: 10)).lineLimit(1)
            }
        }
    }

    private var holidayContent: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(L10n.tr("距离下个假期"), systemImage: "leaf.fill").font(.system(size: 10)).foregroundStyle(cream.opacity(0.7))
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(countdown.map(String.init) ?? "—")
                    .font(.system(size: 42, weight: .light, design: .rounded)).monospacedDigit()
                Text(L10n.tr("天")).font(.caption)
            }
            Text(holiday.map { countdown == 0 ? L10n.format("holiday.today", L10n.tr($0.name)) : L10n.tr($0.name) } ?? L10n.tr("假期数据待更新"))
                .font(.system(size: 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
        }
    }

    private var upcomingList: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider().overlay(cream.opacity(0.1))
            Text(L10n.tr("接下来的清晨")).font(.caption).foregroundStyle(cream.opacity(0.6))
            let alarms = entry.snapshot?.alarms.filter { $0.date > entry.date }.sorted { $0.date < $1.date } ?? []
            if entry.snapshot?.verified == true, entry.snapshot?.timeZoneID == TimeZone.current.identifier {
                if alarms.isEmpty {
                    Text(L10n.tr("暂无后续排程，打开应用设置或补充。")).font(.caption).foregroundStyle(cream.opacity(0.7))
                }
                ForEach(Array(alarms.prefix(3))) { alarm in
                    HStack {
                        Text(alarm.date, format: .dateTime.month().day().weekday()).font(.caption)
                        Spacer()
                        Text(alarm.label).font(.caption2).lineLimit(1).foregroundStyle(cream.opacity(0.7))
                        Text(alarm.date, format: .dateTime.hour().minute()).font(.system(.body, design: .rounded)).monospacedDigit()
                    }
                }
            } else { Text(L10n.tr("打开应用，确认你的下一次清晨。")).font(.caption) }
        }
    }

    private var statusLine: some View {
        HStack(spacing: 4) {
            Image(systemName: next != nil && entry.snapshot?.needsSync(at: entry.date) == false ? "checkmark.shield" : "arrow.clockwise")
            Text(L10n.tr(entry.snapshot?.alarmStatus(at: entry.date) ?? "请先打开应用设置并同步"))
        }.font(.system(size: 9)).foregroundStyle(cream.opacity(0.6)).lineLimit(1).minimumScaleFactor(0.7)
    }
}

struct AlarmWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShared.kind, provider: AlarmWidgetProvider()) { entry in
            AlarmWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("假日清晨")
        .description("下一次响铃、假期倒计时，把安心留给清晨。假期地区可在应用设置中选择。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

#Preview("小号", as: .systemSmall) { AlarmWidget() } timeline: {
    AlarmWidgetEntry(date: .now, snapshot: .preview)
}
#Preview("中号", as: .systemMedium) { AlarmWidget() } timeline: {
    AlarmWidgetEntry(date: .now, snapshot: .preview)
}
#Preview("大号", as: .systemLarge) { AlarmWidget() } timeline: {
    AlarmWidgetEntry(date: .now, snapshot: .preview)
}
