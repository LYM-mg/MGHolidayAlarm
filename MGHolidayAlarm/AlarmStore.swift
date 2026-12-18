import Foundation
import SwiftUI
import Observation
import AlarmKit
import ActivityKit
import AVFoundation
import WidgetKit

struct Ringtone: Codable, Identifiable {
    var id: UUID
    var name: String
    var filename: String
    var duration: Double
}

struct ScheduledOccurrence: Codable, Identifiable {
    var id: UUID
    var alarmID: UUID
    var date: Date
    var fingerprint: String
}

private struct SavedState: Codable {
    var alarms: [SmartAlarm] = []
    var overrides: [String: DayOverride] = [:]
    var ringtones: [Ringtone] = []
    var scheduled: [ScheduledOccurrence] = []
}

enum AlarmAppError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let text): text }
    }
}

@MainActor @Observable
final class AlarmStore {
    private var state = SavedState()
    private(set) var engine = HolidayEngine(datasets: [])
    private(set) var isBusy = false
    private(set) var authorized = false
    private(set) var didVerifySchedule = false
    private(set) var loadFailed = false
    private(set) var widgetRegion: HolidayRegion = .cn
    private(set) var widgetSyncError: String?
    var errorMessage: String?
    private var player: AVAudioPlayer?
    private let manager = AlarmManager.shared
    private let fileURL: URL
    private var handledActionIDs: Set<UUID> = []

    var alarms: [SmartAlarm] { state.alarms }
    var overrides: [String: DayOverride] { state.overrides }
    var ringtones: [Ringtone] { state.ringtones }
    var scheduled: [ScheduledOccurrence] { state.scheduled.sorted { $0.date < $1.date } }
    var futureScheduled: [ScheduledOccurrence] { scheduled.filter { $0.date > .now } }

    init() {
        fileURL = URL.applicationSupportDirectory.appending(path: "holiday-alarm.json")
        do {
            engine = try HolidayEngine.bundled()
            if FileManager.default.fileExists(atPath: fileURL.path) {
                state = try JSONDecoder().decode(SavedState.self, from: Data(contentsOf: fileURL))
            }
        } catch {
            loadFailed = true
            errorMessage = "本地数据读取失败，为保护原文件已停止写入：\(error.localizedDescription)"
        }
        authorized = manager.authorizationState == .authorized
        widgetRegion = HolidayRegion(rawValue: UserDefaults.standard.string(forKey: "widgetHolidayRegion") ?? "CN") ?? .cn
        handledActionIDs = WidgetShared.read()?.handledActionIDs ?? []
        if loadFailed { publishWidgetSnapshot() }
    }

    func setWidgetRegion(_ region: HolidayRegion) {
        widgetRegion = region
        UserDefaults.standard.set(region.rawValue, forKey: "widgetHolidayRegion")
        publishWidgetSnapshot()
    }

    private func publishWidgetSnapshot() {
        let outlook = engine.holidayOutlook(region: widgetRegion, from: .now)
        let snapshot = WidgetSnapshot(updatedAt: .now, timeZoneID: TimeZone.current.identifier,
            authorized: authorized, verified: didVerifySchedule && !loadFailed,
            alarms: futureScheduled.map { occurrence in
                WidgetAlarm(id: occurrence.id, date: occurrence.date,
                    label: alarms.first { $0.id == occurrence.alarmID }?.label ?? "假日闹钟")
            }, holidays: outlook.holidays, regionName: widgetRegion.title,
            holidayCoverageEnd: outlook.coverageEnd, handledActionIDs: handledActionIDs)
        do {
            try WidgetShared.write(snapshot)
            widgetSyncError = nil
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetShared.kind)
        } catch {
            widgetSyncError = "组件数据写入失败，请检查 App Group 签名配置：\(error.localizedDescription)"
        }
    }

    func observeSystemAlarms() async {
        for await _ in manager.alarmUpdates {
            if Task.isCancelled { return }
            if !isBusy { await refresh() }
        }
    }

    private func persist() throws {
        guard !loadFailed else { throw AlarmAppError.message("数据读取失败，请先备份并修复本地数据。") }
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(state).write(to: fileURL, options: .atomic)
    }

    func save(_ alarm: SmartAlarm) async {
        await mutate {
            if let index = self.state.alarms.firstIndex(where: { $0.id == alarm.id }) {
                self.state.alarms[index] = alarm
            } else {
                guard self.state.alarms.count < 8 else { throw AlarmAppError.message("体验版最多保存 8 个闹钟。") }
                self.state.alarms.append(alarm)
            }
        }
    }

    func toggle(_ alarm: SmartAlarm) async {
        var updated = alarm
        updated.isEnabled.toggle()
        await save(updated)
    }

    func delete(_ alarm: SmartAlarm) async {
        await mutate { self.state.alarms.removeAll { $0.id == alarm.id } }
    }

    func setOverride(_ value: DayOverride?, date: Date) async {
        await mutate { self.state.overrides[self.engine.key(for: date)] = value }
    }

    private func mutate(_ operation: () throws -> Void) async {
        guard !isBusy, !loadFailed else { return }
        isBusy = true
        defer { isBusy = false; publishWidgetSnapshot() }
        let previous = state
        do {
            try operation()
            do { try persist() } catch { state = previous; throw error }
            try await reconcile(requestPermission: state.alarms.contains(where: \.isEnabled))
        } catch {
            errorMessage = "操作未能全部完成，请检查设置及系统排程后重新同步。\n\(error.localizedDescription)"
        }
    }

    func refresh(requestPermission: Bool = false) async {
        guard !isBusy, !loadFailed else { return }
        isBusy = true
        defer { isBusy = false; publishWidgetSnapshot() }
        do { try await reconcile(requestPermission: requestPermission) }
        catch { errorMessage = error.localizedDescription }
    }

    private func reconcile(requestPermission: Bool) async throws {
        didVerifySchedule = false
        if manager.authorizationState == .notDetermined, requestPermission {
            _ = try await manager.requestAuthorization()
        }
        authorized = manager.authorizationState == .authorized
        guard authorized else {
            if requestPermission { throw AlarmAppError.message("尚未获得闹钟权限，请在系统设置中允许本应用使用闹钟。") }
            return
        }
        let now = Date.now
        let observedActions = WidgetShared.actions()
        let actual = try manager.alarms
        let actualIDs = Set(actual.map(\.id))
        let activeIDs = Set(actual.filter { $0.state != .scheduled }.map(\.id))
        let mirrored = WidgetShared.read()
        for index in state.scheduled.indices {
            let id = state.scheduled[index].id
            guard activeIDs.contains(id) else { continue }
            let systemDate = Activity<AlarmAttributes<AlarmDetails>>.activities.compactMap { activity -> Date? in
                guard activity.content.state.alarmID == id,
                      case .countdown(let countdown) = activity.content.state.mode else { return nil }
                return countdown.fireDate
            }.first
            if let date = systemDate ?? mirrored?.alarms.first(where: { $0.id == id })?.date, date > now {
                state.scheduled[index].date = date
            }
        }
        state.scheduled.removeAll { !actualIDs.contains($0.id) || ($0.date <= now && !activeIDs.contains($0.id)) }
        let enabled = alarms.filter(\.isEnabled)
        // App policy, not an asserted AlarmKit limit. Divide the budget fairly.
        let perAlarm = max(1, 28 / max(1, enabled.count))
        var desired: [(SmartAlarm, Date, String)] = []
        for alarm in enabled {
            let fingerprint = "activity-v1|" + alarm.schedulingFingerprint
            let activeCount = state.scheduled.filter { $0.alarmID == alarm.id && activeIDs.contains($0.id) }.count
            for date in engine.occurrences(for: alarm, after: now, overrides: overrides).prefix(max(0, perAlarm - activeCount)) {
                desired.append((alarm, date, fingerprint))
            }
        }
        let keep = state.scheduled.filter { entry in
            (activeIDs.contains(entry.id) && enabled.contains { $0.id == entry.alarmID && "activity-v1|" + $0.schedulingFingerprint == entry.fingerprint }) ||
                desired.contains { $0.0.id == entry.alarmID && $0.1 == entry.date && $0.2 == entry.fingerprint }
        }
        let keepIDs = Set(keep.map(\.id))
        // AlarmManager exposes only this app's alarms. Remove stale and crash-orphaned entries.
        for id in actualIDs.subtracting(keepIDs) { try manager.cancel(id: id) }
        state.scheduled = keep
        try persist()
        for (alarm, date, fingerprint) in desired.sorted(by: { $0.1 < $1.1 }) {
            if state.scheduled.contains(where: { $0.alarmID == alarm.id && $0.date == date && $0.fingerprint == fingerprint }) { continue }
            let entry = ScheduledOccurrence(id: UUID(), alarmID: alarm.id, date: date, fingerprint: fingerprint)
            let presentation = AlarmPresentation(alert: AlarmPresentation.Alert(
                title: LocalizedStringResource(stringLiteral: alarm.label.isEmpty ? "起床时间到了" : alarm.label),
                stopButton: AlarmButton(text: "停止", textColor: .white, systemImageName: "stop.fill"),
                secondaryButton: AlarmButton(text: "稍后 9 分钟", textColor: .white, systemImageName: "zzz"),
                secondaryButtonBehavior: .countdown),
                countdown: AlarmPresentation.Countdown(title: "再休息一会儿"),
                paused: AlarmPresentation.Paused(title: "闹钟已暂停", resumeButton: AlarmButton(text: "继续", textColor: .white, systemImageName: "play.fill")))
            let attributes = AlarmAttributes(presentation: presentation,
                metadata: AlarmDetails(label: alarm.label, scheduledTime: date), tintColor: Color(red: 0.39, green: 0.61, blue: 0.49))
            let ringtone = ringtones.first { $0.id == alarm.soundID }
            if let ringtone, !FileManager.default.fileExists(atPath: Self.soundsDirectory.appending(path: ringtone.filename).path) {
                throw AlarmAppError.message("铃声文件丢失：\(ringtone.name)，请重新导入或选择系统铃声。")
            }
            let configuration = AlarmManager.AlarmConfiguration(
                countdownDuration: Alarm.CountdownDuration(preAlert: nil, postAlert: 9 * 60),
                schedule: .fixed(date), attributes: attributes,
                secondaryIntent: TrackHolidaySnoozeIntent(alarmID: entry.id, label: alarm.label),
                sound: ringtone.map { .named($0.filename) } ?? .default)
            _ = try await manager.schedule(id: entry.id, configuration: configuration)
            state.scheduled.append(entry)
            try persist()
        }
        handledActionIDs = Set(observedActions.map(\.id))
        didVerifySchedule = true
    }

    static var soundsDirectory: URL { URL.libraryDirectory.appending(path: "Sounds", directoryHint: .isDirectory) }

    func importAudio(url: URL, start: Double, duration: Double) {
        guard !loadFailed, !isBusy else { return }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let id = UUID()
        let filename = "\(id.uuidString).caf"
        let destination = Self.soundsDirectory.appending(path: filename)
        do {
            let input = try AVAudioFile(forReading: url)
            let format = input.processingFormat
            let available = Double(input.length) / format.sampleRate
            guard start.isFinite, duration.isFinite, start >= 0, start < available, duration > 0 else {
                throw AlarmAppError.message("裁剪起点必须小于音频总时长。")
            }
            let seconds = min(30, duration, available - start)
            try FileManager.default.createDirectory(at: Self.soundsDirectory, withIntermediateDirectories: true)
            let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: format.sampleRate, AVNumberOfChannelsKey: format.channelCount,
                AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false]
            let output = try AVAudioFile(forWriting: destination, settings: settings,
                                         commonFormat: format.commonFormat, interleaved: format.isInterleaved)
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4096) else {
                throw AlarmAppError.message("无法创建音频缓冲区。")
            }
            input.framePosition = AVAudioFramePosition(start * format.sampleRate)
            var remaining = AVAudioFramePosition(seconds * format.sampleRate)
            while remaining > 0 {
                try input.read(into: buffer, frameCount: AVAudioFrameCount(min(remaining, 4096)))
                guard buffer.frameLength > 0 else { break }
                try output.write(from: buffer)
                remaining -= AVAudioFramePosition(buffer.frameLength)
            }
            state.ringtones.append(Ringtone(id: id, name: url.deletingPathExtension().lastPathComponent,
                                            filename: filename, duration: seconds))
            do { try persist() } catch { state.ringtones.removeAll { $0.id == id }; throw error }
        } catch {
            try? FileManager.default.removeItem(at: destination)
            errorMessage = "音频导入失败（不支持 DRM 保护音乐）：\(error.localizedDescription)"
        }
    }

    func preview(_ ringtone: Ringtone) {
        do {
            player?.stop()
            try AVAudioSession.sharedInstance().setCategory(.playback)
            try AVAudioSession.sharedInstance().setActive(true)
            player = try AVAudioPlayer(contentsOf: Self.soundsDirectory.appending(path: ringtone.filename))
            player?.play()
        } catch { errorMessage = error.localizedDescription }
    }

    func stopPreview() {
        player?.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
