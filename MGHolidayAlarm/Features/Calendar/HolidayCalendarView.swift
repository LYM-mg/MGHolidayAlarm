import SwiftUI

struct HolidayCalendarView: View {
    @Bindable var store: AlarmStore
    @State private var selected = Date.now
    @State private var month = Date.now
    @State private var region = HolidayRegion.cn
    @State private var alarmID: UUID?
    @State private var jumpDate = Date.now
    @State private var showingDatePicker = false
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
    private static let solarTerms: [String: String] = {
        guard let url = Bundle.main.url(forResource: "solar-terms", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
    }()
    private var calendar: Calendar { store.engine.calendar }
    private var template: SmartAlarm {
        if let alarm = store.alarms.first(where: { $0.id == alarmID }) { return alarm }
        var alarm = SmartAlarm()
        alarm.regions = [region]
        return alarm
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("查看规则", selection: $alarmID) {
                        Text("地区模板 · 双休").tag(UUID?.none)
                        ForEach(store.alarms) { alarm in
                            Text("\(alarm.timeText) \(alarm.label)").tag(Optional(alarm.id))
                        }
                    }
                    if alarmID == nil {
                        Picker("假期地区", selection: $region) {
                            ForEach(HolidayRegion.allCases) { Text($0.title).tag($0) }
                        }
                    }
                    monthGrid
                    HStack(spacing: 12) {
                        legend("休", color: .green)
                        legend("班", color: .orange)
                        Label("手动", systemImage: "pencil.circle.fill")
                        Label("已排程", systemImage: "circle.fill").foregroundStyle(.orange)
                    }.font(.caption2).foregroundStyle(.secondary)
                }

                Section(selected.formatted(.dateTime.year().month().day().weekday().locale(L10n.locale))) {
                    let result = store.engine.decision(on: selected, alarm: template, overrides: store.overrides(for: template), vacation: store.vacation)
                    Label(L10n.format("calendar.decision", L10n.tr(result.isWorkday ? "班" : "休"), result.reason),
                          systemImage: result.isWorkday ? "briefcase.fill" : "leaf.fill")
                        .font(.headline).foregroundStyle(result.isWorkday ? .orange : .green)
                    if !result.hasCoverage {
                        Label("该年份缺少假期数据，以下仅为基础作息，智能闹钟不会排程。", systemImage: "exclamationmark.triangle")
                            .font(.footnote).foregroundStyle(.red)
                    }
                    ForEach(store.alarms.filter { alarmID == nil || $0.id == alarmID }) { alarm in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(alarm.label.isEmpty ? L10n.tr("闹钟") : alarm.label).font(.subheadline.bold())
                            Text(scheduleExplanation(for: alarm)).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Button(L10n.format("calendar.rest", selected.formatted(.dateTime.month().day().locale(L10n.locale)))) { Task { await store.setOverride(.rest, date: selected) } }
                        .accessibilityIdentifier("markDayRest")
                    Button(L10n.format("calendar.work", selected.formatted(.dateTime.month().day().locale(L10n.locale)))) { Task { await store.setOverride(.work, date: selected) } }
                        .accessibilityIdentifier("markDayWork")
                    Button("恢复地区规则", role: .destructive) { Task { await store.setOverride(nil, date: selected) } }
                }

                Section {
                    Text("班/休表示所选规则的日期属性，不代表闹钟已开启。彩色圆点表示应用上次确认的系统排程；手动覆盖对全部闹钟生效。多地区以任一地区放假优先。")
                        .font(.footnote).foregroundStyle(.secondary)
                    if alarmID == nil {
                        Button("桌面组件使用此地区", systemImage: "square.grid.2x2") { store.setWidgetRegion(region) }
                        Text(L10n.format("calendar.region", store.widgetRegion.title)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("假期日历")
            .toolbar { Button("今天") { selected = .now; month = .now }.accessibilityIdentifier("calendarToday") }
            .disabled(store.isBusy || store.loadFailed)
            .sheet(isPresented: $showingDatePicker) {
                VStack {
                    HStack {
                        Button(L10n.tr("取消")) { showingDatePicker = false }.accessibilityIdentifier("calendarCancelJump")
                        Spacer()
                        Button(L10n.tr("确定")) {
                            selected = jumpDate
                            month = jumpDate
                            showingDatePicker = false
                        }.fontWeight(.semibold).accessibilityIdentifier("calendarConfirmJump")
                    }
                    DatePicker(L10n.tr("响铃日期"), selection: $jumpDate, displayedComponents: .date)
                        .datePickerStyle(.wheel).labelsHidden().accessibilityIdentifier("calendarJumpPicker")
                }.padding().presentationDetents([.medium])
            }
            .onAppear { region = store.widgetRegion }
            .onChange(of: store.alarms.map(\.id)) { _, ids in
                if let alarmID, !ids.contains(alarmID) { self.alarmID = nil }
            }
        }
    }

    private func scheduleExplanation(for alarm: SmartAlarm) -> String {
        let decision = store.engine.decision(on: selected, alarm: alarm, overrides: store.overrides(for: alarm), vacation: store.vacation)
        if let entry = store.confirmedSchedule(for: alarm.id).first(where: { calendar.isDate($0.date, inSameDayAs: selected) }) {
            let time = entry.date.formatted(.dateTime.hour().minute().locale(L10n.locale))
            return L10n.format("calendar.reasonRegistered", decision.reason, time)
        }
        if !alarm.isEnabled { return L10n.tr("已关闭") }
        if !decision.hasCoverage { return L10n.tr("缺少假期数据，未排程") }
        if store.vacation?.pauses(alarm.id, on: store.engine.key(for: selected)) == true || !store.engine.shouldRing(alarm, decision: decision) {
            if decision.reason.isEmpty { return L10n.tr("不是一次性闹钟的响铃日期") }
            return L10n.format("calendar.skipped", decision.reason)
        }
        guard let fire = calendar.date(bySettingHour: alarm.hour, minute: alarm.minute, second: 0, of: selected), fire > .now else {
            return L10n.tr("时间已过，无响铃记录")
        }
        return L10n.format("calendar.reasonPending", decision.reason, L10n.tr(store.authorized && store.didVerifySchedule ? "按规则应响，但系统尚未登记" : "按规则应响，但系统排程尚未核验"))
    }

    private var monthGrid: some View {
        VStack(spacing: 12) {
            HStack {
                Button("上个月", systemImage: "chevron.left") { moveMonth(-1) }.labelStyle(.iconOnly)
                    .accessibilityIdentifier("previousMonth")
                Spacer()
                Button {
                    jumpDate = selected
                    showingDatePicker = true
                } label: {
                    Text(month, format: .dateTime.year().month(.wide)).font(.title3.bold())
                }.accessibilityIdentifier("calendarJumpDate")
                Spacer()
                Button("下个月", systemImage: "chevron.right") { moveMonth(1) }.labelStyle(.iconOnly)
                    .accessibilityIdentifier("nextMonth")
            }.padding(.vertical, 8)
            if !uncoveredRegions(in: month).isEmpty {
                Text(L10n.tr("无该年度假期安排") + " · " + uncoveredRegions(in: month).map(\.title).joined(separator: " / "))
                    .font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                    Text(L10n.displayCalendar.veryShortStandaloneWeekdaySymbols[day - 1]).font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            let days = store.engine.monthDays(containing: month)
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(days.indices, id: \.self) { index in
                    if let day = days[index] { dayCell(day) }
                    else { Color.clear.frame(height: 64).accessibilityHidden(true) }
                }
            }
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance: 35).onEnded { value in
            guard abs(value.translation.width) > 55,
                  abs(value.translation.width) > abs(value.translation.height) * 1.3 else { return }
            withAnimation(.easeInOut(duration: 0.2)) { moveMonth(value.translation.width < 0 ? 1 : -1) }
        })
    }

    private func dayCell(_ day: Date) -> some View {
        let result = store.engine.decision(on: day, alarm: template, overrides: store.overrides(for: template), vacation: store.vacation)
        let isSelected = calendar.isDate(day, inSameDayAs: selected)
        let manual = store.overrides(for: template)[store.engine.key(for: day)] != nil
        let registered = store.authorized && store.didVerifySchedule && store.futureScheduled.contains {
            calendar.isDate($0.date, inSameDayAs: day) && (alarmID == nil || $0.alarmID == alarmID)
        }
        let tint: Color = result.isWorkday ? .orange : .green
        let key = store.engine.key(for: day)
        let records = store.engine.datasets.filter { template.regions.contains($0.region) && $0.year == calendar.component(.year, from: day) }.flatMap(\.days)
        let holiday = records.first { $0.date == key && $0.isOffDay }
        let makeup = records.contains { $0.date == key && !$0.isOffDay }
        let showBadge = store.vacation?.pauses(template.id, on: key) == true || alarmID == nil || manual || (template.oneTimeDate == nil && template.skipsHolidays && (holiday != nil || makeup))
        let expected = alarmID != nil && template.isEnabled && store.vacation?.pauses(template.id, on: key) != true && store.engine.shouldRing(template, decision: result) &&
            (calendar.date(bySettingHour: template.hour, minute: template.minute, second: 0, of: day) ?? .distantPast) > .now
        let pending = result.hasCoverage && expected && !registered && !showBadge
        let badge = pending ? L10n.tr("未排程") : showBadge && (result.hasCoverage || manual) ? L10n.tr(result.isWorkday ? "班" : "休") : ""
        let term = Self.solarTerms[key]
        let holidayName = holiday?.name ?? fixedFestival(on: day)
        let observance = calendarObservance(on: day)
        let subtitle = (holidayName ?? observance ?? term).map { L10n.tr($0) } ?? lunarLabel(day)
        let subtitleColor: Color = holidayName != nil ? .red : observance != nil ? .purple : term != nil ? .green : .secondary
        return Button { selected = day } label: {
            VStack(spacing: 3) {
                HStack(spacing: 2) {
                    Text("\(calendar.component(.day, from: day))").font(.system(.body, design: .rounded, weight: .semibold))
                    if manual { Image(systemName: "pencil.circle.fill").font(.system(size: 8)) }
                }
                Text(subtitle).font(.system(size: 9)).multilineTextAlignment(.center)
                    .lineLimit(holidayName != nil || observance != nil || term != nil ? 3 : 1)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(isSelected ? Color.white.opacity(0.85) : subtitleColor)
                Circle().fill(registered ? Color.orange : .clear).frame(width: 4, height: 4)
            }
            .frame(maxWidth: .infinity).frame(height: 64)
            .foregroundStyle(isSelected ? .white : .primary)
            .background(isSelected ? Color(red: 0.24, green: 0.43, blue: 0.36) : tint.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
            .overlay(alignment: .topTrailing) {
                Text(badge).font(.system(size: 8, weight: .semibold)).padding(3)
                    .foregroundStyle(isSelected ? .white : pending ? .secondary : tint)
            }
            .overlay {
                if calendar.isDateInToday(day) {
                    RoundedRectangle(cornerRadius: 12).strokeBorder(Color.orange.opacity(0.65), lineWidth: 1.5)
                }
            }
        }
        .accessibilityIdentifier("calendarDay-\(store.engine.key(for: day))")
        .accessibilityLabel([day.formatted(.dateTime.month().day().locale(L10n.locale)), badge, subtitle, result.reason,
            manual ? L10n.tr("手动覆盖") : "", registered ? L10n.tr("已有系统闹钟") : ""].filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func uncoveredRegions(in date: Date) -> [HolidayRegion] {
        let year = calendar.component(.year, from: date)
        return HolidayRegion.allCases.filter { region in
            template.regions.contains(region) && !store.engine.datasets.contains { $0.region == region && $0.year == year }
        }
    }

    // Display labels only; never used to determine workdays or schedule alarms.
    private func fixedFestival(on date: Date) -> String? {
        let components = calendar.dateComponents([.month, .day, .weekday, .weekdayOrdinal], from: date)
        var lunar = Calendar(identifier: .chinese)
        lunar.timeZone = calendar.timeZone
        let lunarParts = lunar.dateComponents([.month, .day], from: date)
        let term = Self.solarTerms[store.engine.key(for: date)]
        for region in uncoveredRegions(in: date) {
            switch (region, components.month, components.day) {
            case (_, 1, 1): return "元旦"
            case (.cn, 5, 1), (.hk, 5, 1), (.germany, 5, 1), (.bavaria, 5, 1): return "劳动节"
            case (.cn, 10, 1): return "国庆节"
            case (.hk, 10, 1): return "国庆日"
            case (.hk, 7, 1): return "香港特别行政区成立纪念日"
            case (.us, 6, 19): return "Juneteenth National Independence Day"
            case (.us, 7, 4): return "Independence Day"
            case (.us, 11, 11): return "Veterans Day"
            case (.germany, 10, 3), (.bavaria, 10, 3): return "German Unity Day"
            case (.bavaria, 1, 6): return "Epiphany"
            case (.bavaria, 11, 1): return "All Saints' Day"
            case (.hk, 12, 25), (.us, 12, 25), (.germany, 12, 25), (.bavaria, 12, 25): return "圣诞节"
            case (.germany, 12, 26), (.bavaria, 12, 26): return "St. Stephen's Day"
            default: break
            }
            if region == .cn || region == .hk {
                if term == "清明" { return "清明节" }
                if lunarParts.isLeapMonth != true {
                    switch (lunarParts.month, lunarParts.day) {
                    case (1, 1): return region == .cn ? "春节" : "农历年初一"
                    case (5, 5): return "端午节"
                    case (8, 15): return "中秋节"
                    default: break
                    }
                }
            }
            if region == .us {
                switch (components.month, components.weekday, components.weekdayOrdinal) {
                case (1, 2, 3): return "Martin Luther King, Jr. Day"
                case (2, 2, 3): return "Washington's Birthday"
                case (5, 2, _) where (components.day ?? 0) >= 25: return "Memorial Day"
                case (9, 2, 1): return "Labor Day"
                case (10, 2, 2): return "Columbus Day"
                case (11, 5, 4): return "Thanksgiving Day"
                default: break
                }
            }
        }
        return nil
    }

    private func calendarObservance(on date: Date) -> String? {
        let parts = calendar.dateComponents([.month, .day, .weekday, .weekdayOrdinal], from: date)
        if template.regions.contains(.cn) {
            switch (parts.month, parts.day) {
            case (5, 4): return "青年节"
            case (6, 1): return "儿童节"
            case (7, 1): return "建党节"
            case (8, 1): return "建军节"
            case (9, 10): return "教师节"
            default: break
            }
        }
        switch (parts.month, parts.day) {
        case (2, 14): return "情人节"
        case (3, 8): return "国际妇女节"
        case (4, 1): return "愚人节"
        case (10, 31): return "万圣夜"
        case (12, 24): return "平安夜"
        case (12, 31): return "跨年夜"
        default: break
        }
        if parts.weekday == 1 {
            if parts.month == 5 && parts.weekdayOrdinal == 2 { return "母亲节" }
            if parts.month == 6 && parts.weekdayOrdinal == 3 && !template.regions.isDisjoint(with: [.cn, .hk, .us]) { return "父亲节" }
        }
        guard !template.regions.isDisjoint(with: [.cn, .hk]) else { return nil }
        var lunar = Calendar(identifier: .chinese)
        lunar.timeZone = calendar.timeZone
        let lunarParts = lunar.dateComponents([.month, .day], from: date)
        guard lunarParts.isLeapMonth != true else { return nil }
        switch (lunarParts.month, lunarParts.day) {
        case (1, 15): return "元宵节"
        case (7, 7): return "七夕节"
        case (9, 9): return "重阳节"
        default: return nil
        }
    }

    private func lunarLabel(_ date: Date) -> String {
        var lunar = Calendar(identifier: .chinese)
        lunar.timeZone = calendar.timeZone
        let parts = lunar.dateComponents([.month, .day], from: date)
        let months = ["正月", "二月", "三月", "四月", "五月", "六月", "七月", "八月", "九月", "十月", "冬月", "腊月"]
        let days = ["初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十", "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十", "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"]
        guard let day = parts.day, (1...30).contains(day), let month = parts.month, (1...12).contains(month) else { return "" }
        if L10n.language == "en" { return day == 1 ? "M\(month)" : "D\(day)" }
        if day != 1 { return days[day - 1] }
        let leap = parts.isLeapMonth == true ? (L10n.language == "zh-Hant" ? "閏" : "闰") : ""
        return leap + (month == 12 && L10n.language == "zh-Hant" ? "臘月" : months[month - 1])
    }

    private func moveMonth(_ offset: Int) {
        guard let start = calendar.dateInterval(of: .month, for: month)?.start,
              let next = calendar.date(byAdding: .month, value: offset, to: start),
              let range = calendar.range(of: .day, in: .month, for: next) else { return }
        month = next
        selected = calendar.date(byAdding: .day, value: min(calendar.component(.day, from: selected), range.count) - 1, to: next) ?? next
    }

    private func legend(_ text: String, color: Color) -> some View {
        Text(L10n.tr(text)).fontWeight(.bold).foregroundStyle(color)
            .padding(.horizontal, 6).padding(.vertical, 3).background(color.opacity(0.1), in: Capsule())
    }
}
