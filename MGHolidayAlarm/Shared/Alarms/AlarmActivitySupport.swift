import AlarmKit
import ActivityKit
import AppIntents
import Foundation
import WidgetKit

nonisolated struct AlarmDetails: AlarmMetadata {
    var label: String?
    var scheduledTime: Date?
}

struct StopHolidayAlarmIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "停止假日闹钟"
    @Parameter(title: "系统闹钟 ID") var alarmID: String

    init() { }
    init(alarmID: UUID) { self.alarmID = alarmID.uuidString }

    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: alarmID) else { return .result() }
        try AlarmManager.shared.stop(id: id)
        try? WidgetShared.writeAction(WidgetAlarmAction(alarmID: id, date: nil, label: ""))
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetShared.kind)
        return .result()
    }
}

/// AlarmKit performs the countdown behavior; this intent only mirrors its new date.
struct TrackHolidaySnoozeIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "同步贪睡时间"
    @Parameter(title: "系统闹钟 ID") var alarmID: String
    @Parameter(title: "闹钟名称") var alarmLabel: String
    @Parameter(title: "贪睡分钟数", default: 9) var snoozeMinutes: Int

    init() { }
    init(alarmID: UUID, label: String, minutes: Int = 9) {
        self.alarmID = alarmID.uuidString
        self.alarmLabel = label
        self.snoozeMinutes = min(60, max(1, minutes))
    }

    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: alarmID) else { return .result() }
        let systemFireDate = Activity<AlarmAttributes<AlarmDetails>>.activities.compactMap { activity -> Date? in
            guard activity.content.state.alarmID == id,
                  case .countdown(let countdown) = activity.content.state.mode else { return nil }
            return countdown.fireDate
        }.first
        // The system may deliver the intent before its countdown state update arrives.
        try? WidgetShared.writeAction(WidgetAlarmAction(alarmID: id,
            date: systemFireDate ?? .now.addingTimeInterval(TimeInterval(min(60, max(1, snoozeMinutes)) * 60)), label: alarmLabel))
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetShared.kind)
        return .result()
    }
}
