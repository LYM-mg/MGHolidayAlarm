import ActivityKit
import AlarmKit
import AppIntents
import SwiftUI
import WidgetKit

struct AlarmLiveActivity: Widget {
    private let sage = Color(red: 0.62, green: 0.79, blue: 0.65)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<AlarmDetails>.self) { context in
            HStack(spacing: 16) {
                Image(systemName: "alarm.waves.left.and.right.fill")
                    .font(.title2).foregroundStyle(sage)
                    .padding(14).background(sage.opacity(0.13), in: Circle())
                VStack(alignment: .leading, spacing: 5) {
                    Text(context.attributes.metadata?.label ?? L10n.tr("假日闹钟")).font(.headline).lineLimit(1)
                    Text(L10n.tr(status(context.state))).font(.caption).foregroundStyle(.secondary)
                    AlarmActivityClock(state: context.state).font(.system(size: 30, weight: .light, design: .rounded))
                        .monospacedDigit().foregroundStyle(sage)
                }
                Spacer(minLength: 0)
                stopButton(context.state.alarmID)
            }
            .padding(18)
            .activityBackgroundTint(Color(red: 0.1, green: 0.2, blue: 0.16))
            .activitySystemActionForegroundColor(sage)
            .widgetURL(URL(string: "holidayalarm://alarms"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(L10n.tr("假日闹钟"), systemImage: "alarm.fill").font(.caption).foregroundStyle(sage)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(L10n.tr(status(context.state))).font(.caption).foregroundStyle(sage)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.metadata?.label ?? L10n.tr("安心休息，准时醒来"))
                        .font(.caption).lineLimit(1).foregroundStyle(.secondary)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        AlarmActivityClock(state: context.state)
                            .font(.system(size: 34, weight: .light, design: .rounded)).monospacedDigit()
                            .foregroundStyle(sage)
                        Spacer()
                        stopButton(context.state.alarmID)
                    }.padding(.top, 6)
                }
            } compactLeading: {
                Image(systemName: "alarm.fill").foregroundStyle(sage)
            } compactTrailing: {
                AlarmActivityClock(state: context.state).font(.caption.monospacedDigit())
                    .foregroundStyle(sage).frame(maxWidth: 68)
            } minimal: {
                Image(systemName: "alarm.fill").foregroundStyle(sage)
            }
            .keylineTint(sage)
            .widgetURL(URL(string: "holidayalarm://alarms"))
        }
    }

    private func stopButton(_ id: UUID) -> some View {
        Button(intent: StopHolidayAlarmIntent(alarmID: id)) {
            Label(L10n.tr("停止"), systemImage: "stop.fill").font(.caption.bold()).padding(.horizontal, 4)
        }.buttonStyle(.bordered).tint(sage).accessibilityLabel(L10n.tr("停止本次闹钟"))
    }

    private func status(_ state: AlarmPresentationState) -> String {
        switch state.mode {
        case .countdown: "再休息一会儿"
        case .paused: "倒计时已暂停"
        case .alert: "起床时间到了"
        @unknown default: "系统闹钟"
        }
    }
}

private struct AlarmActivityClock: View {
    let state: AlarmPresentationState

    var body: some View {
        switch state.mode {
        case .countdown(let countdown):
            Text(timerInterval: countdown.startDate...max(countdown.startDate, countdown.fireDate), countsDown: true)
                .multilineTextAlignment(.leading)
        case .paused:
            Text(L10n.tr("已暂停"))
        case .alert(let alert):
            Text(String(format: "%02d:%02d", alert.time.hour, alert.time.minute))
        @unknown default:
            Text(L10n.tr("闹钟"))
        }
    }
}
