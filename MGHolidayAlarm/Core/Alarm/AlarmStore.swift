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
    var templates: [WorkTemplate]?
    var overrides: [String: DayOverride] = [:]
    var ringtones: [Ringtone] = []
    var scheduled: [ScheduledOccurrence] = []
    var pendingCancellation: Set<UUID>?
    var vacation: VacationPlan?
}

enum AlarmAppError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let text): text }
    }
}

@MainActor
struct AlarmScheduling {
    var authorization: () -> AlarmManager.AuthorizationState
    var requestAuthorization: () async throws -> Void
    var inventory: () throws -> [UUID: Bool]
    var cancel: (UUID) throws -> Void
    var schedule: (UUID, AlarmManager.AlarmConfiguration<AlarmDetails>) async throws -> Void

    static var system: Self {
        let manager = AlarmManager.shared
        return Self(authorization: { manager.authorizationState },
                    requestAuthorization: { _ = try await manager.requestAuthorization() },
                    inventory: { Dictionary(uniqueKeysWithValues: try manager.alarms.map { ($0.id, $0.state != .scheduled) }) },
                    cancel: { try manager.cancel(id: $0) },
                    schedule: { _ = try await manager.schedule(id: $0, configuration: $1) })
    }
}

@MainActor @Observable
final class AlarmStore {
    private var state = SavedState()
    private(set) var engine = HolidayEngine(datasets: [])
    private(set) var isBusy = false
    private(set) var authorized = false
    private(set) var didVerifySchedule = false
    private(set) var reachedSystemAlarmLimit = false
    private(set) var loadFailed = false
    private(set) var widgetRegion: HolidayRegion = .cn
    private(set) var widgetSyncError: String?
    var errorMessage: String?
    private var player: AVAudioPlayer?
    private var previewMonitor: Task<Void, Never>?
    private(set) var previewName: String?
    private(set) var previewPaused = false
    private let manager = AlarmManager.shared
    private let fileURL: URL
    private let scheduler: AlarmScheduling
    private let writeState: (Data, URL) throws -> Void
    private let publishesWidget: Bool
    private var handledActionIDs: Set<UUID> = []
    private var updatingHolidays = false
    private var cachedHolidays: [HolidayDataset] = []

    private(set) var scheduleFailures: [UUID: [Date: String]] = [:]
    private(set) var syncSummary: String?

    func expectedDates(for alarm: SmartAlarm, now: Date = .now) -> [Date] {
        engine.occurrences(for: alarm, after: now, overrides: overrides(for: alarm), vacation: vacation)
    }

    func impactPreview(vacation proposed: VacationPlan? = nil, template: WorkTemplate? = nil) -> String {
        let now = Date.now
        let affected = alarms.filter { alarm in
            alarm.isEnabled && (template.map { alarm.oneTimeDate == nil && alarm.templateID == $0.id }
                ?? (proposed?.alarmIDs.contains(alarm.id) == true || vacation?.alarmIDs.contains(alarm.id) == true))
        }
        var removed = 0
        var next: Date?
        for alarm in affected {
            let rule = template?.applying(to: alarm) ?? alarm
            let exceptions = template.map { $0.overrides.merging(overrides) { _, global in global } } ?? overrides(for: alarm)
            let dates = engine.occurrences(for: rule, after: now, overrides: exceptions, vacation: template == nil ? proposed : vacation)
            let allowed = Set(dates)
            removed += confirmedSchedule(for: alarm.id).filter { !allowed.contains($0.date) }.count
            let first = dates.first { date in proposed.map { engine.key(for: date) > $0.end } ?? true }
            if let first, next.map({ first < $0 }) ?? true { next = first }
        }
        let estimate = next.map { $0.formatted(.dateTime.month().day().weekday().hour().minute().locale(L10n.locale)) } ?? L10n.tr("暂无预计响铃")
        return L10n.format("schedule.impact", affected.count, removed, estimate)
    }

    var isProPreview = UserDefaults.standard.bool(forKey: "proPreview") {
        didSet { UserDefaults.standard.set(isProPreview, forKey: "proPreview") }
    }

    var alarmLimit: Int { isProPreview ? 8 : 2 }

    var vacation: VacationPlan? { state.vacation }

    func setVacation(_ plan: VacationPlan?) async {
        guard !isBusy, !loadFailed else { return }
        errorMessage = nil
        await mutate {
            if !self.isProPreview, let plan, plan.alarmIDs.count > 1, plan != self.vacation {
                throw AlarmAppError.message(L10n.tr("免费版放假计划只能选择一个闹钟。"))
            }
            self.state.vacation = plan
        }
    }

    var templates: [WorkTemplate] { state.templates ?? [] }
    var alarms: [SmartAlarm] { state.alarms.map(resolve) }

    func resolve(_ alarm: SmartAlarm) -> SmartAlarm {
        templates.first { $0.id == alarm.templateID }?.applying(to: alarm) ?? alarm
    }

    func overrides(for alarm: SmartAlarm) -> [String: DayOverride] {
        guard alarm.oneTimeDate == nil, let template = templates.first(where: { $0.id == alarm.templateID }) else { return overrides }
        return template.overrides.merging(overrides) { _, global in global }
    }

    func saveTemplate(_ template: WorkTemplate) async {
        errorMessage = nil
        await mutate {
            guard self.isProPreview else { throw AlarmAppError.message(L10n.tr("创建或修改作息模板需要 Pro。")) }
            var items = self.templates
            if let index = items.firstIndex(where: { $0.id == template.id }) { items[index] = template }
            else { items.append(template) }
            self.state.templates = items
        }
    }

    func deleteTemplate(_ template: WorkTemplate) async {
        errorMessage = nil
        await mutate {
            for index in self.state.alarms.indices where self.state.alarms[index].templateID == template.id {
                self.state.alarms[index] = template.applying(to: self.state.alarms[index])
                self.state.alarms[index].templateID = nil
            }
            self.state.templates = self.templates.filter { $0.id != template.id }
        }
    }

    var overrides: [String: DayOverride] { state.overrides }
    var ringtones: [Ringtone] { state.ringtones }
    var scheduled: [ScheduledOccurrence] { state.scheduled.sorted { $0.date < $1.date } }
    var pendingCancellationCount: Int { state.pendingCancellation?.count ?? 0 }
    var hasUnconfirmedCancellation: Bool {
        pendingCancellationCount > 0 || (!didVerifySchedule && !state.scheduled.isEmpty)
    }
    var futureScheduled: [ScheduledOccurrence] {
        scheduled.filter { $0.date > .now && state.pendingCancellation?.contains($0.id) != true }
    }

    func confirmedSchedule(for alarmID: UUID) -> [ScheduledOccurrence] {
        guard authorized, didVerifySchedule else { return [] }
        return futureScheduled.filter { $0.alarmID == alarmID }
    }

    init(fileURL: URL = URL.applicationSupportDirectory.appending(path: "holiday-alarm.json"),
         scheduler: AlarmScheduling? = nil,
         writeState: @escaping (Data, URL) throws -> Void = { try $0.write(to: $1, options: .atomic) }) {
        self.fileURL = fileURL
        self.scheduler = scheduler ?? .system
        self.writeState = writeState
        publishesWidget = scheduler == nil
        do {
            engine = try HolidayEngine.bundled()
            if let data = try? Data(contentsOf: HolidayUpdates.cache),
               let cached = try? JSONDecoder().decode([HolidayDataset].self, from: data) {
                cachedHolidays = cached
                engine.datasets = HolidayUpdates.merged(engine.datasets, with: cached)
            }
            if FileManager.default.fileExists(atPath: fileURL.path) {
                state = try JSONDecoder().decode(SavedState.self, from: Data(contentsOf: fileURL))
            }
        } catch {
            loadFailed = true
            errorMessage = L10n.format("error.load", error.localizedDescription)
        }
        authorized = self.scheduler.authorization() == .authorized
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
        guard publishesWidget else { return }
        let outlook = engine.holidayOutlook(region: widgetRegion, from: .now)
        let snapshot = WidgetSnapshot(updatedAt: .now, timeZoneID: TimeZone.current.identifier,
            authorized: authorized, verified: didVerifySchedule && !loadFailed,
            alarms: futureScheduled.map { occurrence in
                WidgetAlarm(id: occurrence.id, date: occurrence.date,
                    label: alarms.first { $0.id == occurrence.alarmID }?.label ?? "假日闹钟")
            }, holidays: outlook.holidays, regionName: widgetRegion.title,
            holidayCoverageEnd: outlook.coverageEnd, handledActionIDs: handledActionIDs, regionCode: widgetRegion.rawValue)
        do {
            try WidgetShared.write(snapshot)
            widgetSyncError = nil
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetShared.kind)
        } catch {
            widgetSyncError = L10n.format("error.widget", error.localizedDescription)
        }
    }

    func observeSystemAlarms() async {
        for await _ in manager.alarmUpdates {
            if Task.isCancelled { return }
            if !isBusy { await refresh() }
        }
    }

    private func persist() throws {
        guard !loadFailed else { throw AlarmAppError.message(L10n.tr("数据读取失败，请先备份并修复本地数据。")) }
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try writeState(JSONEncoder().encode(state), fileURL)
    }

    func save(_ alarm: SmartAlarm) async {
        guard !isBusy, !loadFailed else { return }
        errorMessage = nil
        await mutate {
            let existing = self.alarms.first { $0.id == alarm.id }
            if !self.isProPreview && !FreeEditionPolicy.permits(alarm, comparedTo: existing) {
                throw AlarmAppError.message(L10n.tr("多地区、大小周、轮班、共享模板和分日铃声需要 Pro。"))
            }
            if let index = self.state.alarms.firstIndex(where: { $0.id == alarm.id }) {
                self.state.alarms[index] = alarm
            } else {
                guard self.state.alarms.count < self.alarmLimit else { throw AlarmAppError.message(L10n.format("edition.alarmLimit", self.alarmLimit)) }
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
            errorMessage = L10n.format("error.operation", error.localizedDescription)
        }
    }

    func updateHolidays() async {
        guard !updatingHolidays, !loadFailed else { return }
        updatingHolidays = true
        defer { updatingHolidays = false }
        let updates = await HolidayUpdates.fetch(years: HolidayUpdates.years(at: .now, calendar: L10n.displayCalendar))
        guard !Task.isCancelled, !updates.isEmpty else { return }
        let previous = engine.datasets
        let merged = HolidayUpdates.merged(previous, with: updates)
        guard Set(previous) != Set(merged) else { return }
        do {
            let url = HolidayUpdates.cache
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let cache = HolidayUpdates.merged(cachedHolidays, with: updates)
            try JSONEncoder().encode(cache).write(to: url, options: .atomic)
            cachedHolidays = cache
            while isBusy { try await Task.sleep(for: .milliseconds(150)) }
            engine.datasets = merged
            await refresh()
        } catch { /* Keep the current offline dataset. */ }
    }

    func refresh(requestPermission: Bool = false) async {
        guard !isBusy, !loadFailed else { return }
        if requestPermission { errorMessage = nil }
        isBusy = true
        defer { isBusy = false; publishWidgetSnapshot() }
        do { try await reconcile(requestPermission: requestPermission) }
        catch { errorMessage = error.localizedDescription }
    }

    private func reconcile(requestPermission: Bool) async throws {
        didVerifySchedule = false
        syncSummary = nil
        scheduleFailures = [:]
        reachedSystemAlarmLimit = false
        if scheduler.authorization() == .notDetermined, requestPermission {
            try await scheduler.requestAuthorization()
        }
        authorized = scheduler.authorization() == .authorized
        guard authorized else {
            if requestPermission { throw AlarmAppError.message(L10n.tr("尚未获得闹钟权限，请在系统设置中允许本应用使用闹钟。")) }
            return
        }
        let now = Date.now
        let observedActions = WidgetShared.actions()
        let actual = try scheduler.inventory()
        let actualIDs = Set(actual.keys)
        let activeIDs = Set(actual.filter { $0.value }.keys).subtracting(state.pendingCancellation ?? [])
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
        state.scheduled.removeAll { !actualIDs.contains($0.id) }
        let enabled = alarms.filter(\.isEnabled)
        // Allocate first occurrences before second occurrences, without reserving unused slots.
        let enabledIDs = Set(enabled.map(\.id))
        let activeCount = state.scheduled.filter { activeIDs.contains($0.id) && enabledIDs.contains($0.alarmID) }.count
        let candidates = enabled.flatMap { alarm in
            let fingerprint = "activity-v3|" + L10n.language + "|" + [alarm.label, String(alarm.effectiveSnoozeMinutes)].joined(separator: "|")
            let activeDates = Set(state.scheduled.filter { $0.alarmID == alarm.id && activeIDs.contains($0.id) }.map(\.date))
            return engine.occurrences(for: alarm, after: now, overrides: overrides(for: alarm), vacation: vacation).filter { !activeDates.contains($0) }.enumerated().map { index, date in
                (round: index, alarm: alarm, date: date, fingerprint: fingerprint + "|" + (engine.soundID(for: alarm, on: date, overrides: overrides(for: alarm))?.uuidString ?? "default"))
            }
        }
        let desired = candidates.sorted {
            if $0.round != $1.round { return $0.round < $1.round }
            if $0.date != $1.date { return $0.date < $1.date }
            return $0.alarm.id.uuidString < $1.alarm.id.uuidString
        }.prefix(max(0, HolidayEngine.schedulingBudget - activeCount)).map { ($0.alarm, $0.date, $0.fingerprint) }
        let keep = state.scheduled.filter { entry in
            guard state.pendingCancellation?.contains(entry.id) != true else { return false }
            return (activeIDs.contains(entry.id) && enabledIDs.contains(entry.alarmID)) ||
                desired.contains { $0.0.id == entry.alarmID && $0.1 == entry.date && $0.2 == entry.fingerprint }
        }
        let keepIDs = Set(keep.map(\.id))
        // AlarmManager exposes only this app's alarms. Remove stale and crash-orphaned entries.
        var blocked = Set<UUID>()
        var orphanBlocked = false
        let toCancel = actualIDs.subtracting(keepIDs)
        if !toCancel.isEmpty {
            state.pendingCancellation = toCancel
            try persist()
        } else {
            state.pendingCancellation = nil
        }
        for id in toCancel {
            do {
                try scheduler.cancel(id)
                state.scheduled.removeAll { $0.id == id }
                state.pendingCancellation?.remove(id)
            } catch {
                if let stale = state.scheduled.first(where: { $0.id == id }) {
                    blocked.insert(stale.alarmID)
                    scheduleFailures[stale.alarmID, default: [:]][stale.date] = L10n.tr("旧提醒未能取消")
                } else {
                    orphanBlocked = true
                }
            }
        }
        try persist()
        for (alarm, date, fingerprint) in desired {
            if futureScheduled.contains(where: { $0.alarmID == alarm.id && $0.date == date && $0.fingerprint == fingerprint }) { continue }
            let cancellationBlocked = orphanBlocked || blocked.contains(alarm.id)
            if cancellationBlocked || reachedSystemAlarmLimit {
                scheduleFailures[alarm.id, default: [:]][date] = L10n.tr(cancellationBlocked ? "旧提醒未能取消" : "系统容量已满")
                continue
            }
            let entry = ScheduledOccurrence(id: UUID(), alarmID: alarm.id, date: date, fingerprint: fingerprint)
            let presentation = AlarmPresentation(alert: AlarmPresentation.Alert(
                title: LocalizedStringResource(stringLiteral: alarm.label.isEmpty ? L10n.tr("起床时间到了") : alarm.label),
                stopButton: AlarmButton(text: L10n.resource("停止"), textColor: .white, systemImageName: "stop.fill"),
                secondaryButton: AlarmButton(text: LocalizedStringResource(stringLiteral: L10n.format("snooze.button", alarm.effectiveSnoozeMinutes)), textColor: .white, systemImageName: "zzz"),
                secondaryButtonBehavior: .countdown),
                countdown: AlarmPresentation.Countdown(title: L10n.resource("再休息一会儿")),
                paused: AlarmPresentation.Paused(title: L10n.resource("闹钟已暂停"), resumeButton: AlarmButton(text: L10n.resource("继续"), textColor: .white, systemImageName: "play.fill")))
            let attributes = AlarmAttributes(presentation: presentation,
                metadata: AlarmDetails(label: alarm.label, scheduledTime: date), tintColor: Color(red: 0.39, green: 0.61, blue: 0.49))
            let soundID = engine.soundID(for: alarm, on: date, overrides: overrides(for: alarm))
            let ringtone = ringtones.first { $0.id == soundID }

            let configuration = AlarmManager.AlarmConfiguration(
                countdownDuration: Alarm.CountdownDuration(preAlert: nil, postAlert: TimeInterval(alarm.effectiveSnoozeMinutes * 60)),
                schedule: .fixed(date), attributes: attributes,
                secondaryIntent: TrackHolidaySnoozeIntent(alarmID: entry.id, label: alarm.label, minutes: alarm.effectiveSnoozeMinutes),
                sound: ringtone.map { .named($0.filename) } ?? .default)
            // Write the system ID before the side effect; an inventory read resolves interrupted writes.
            state.scheduled.append(entry)
            do { try persist() } catch {
                state.scheduled.removeAll { $0.id == entry.id }
                throw error
            }
            do {
                if let ringtone { _ = try AudioProcessor.ensureAvailable(ringtone.filename) }
                try await scheduler.schedule(entry.id, configuration)
            } catch AlarmManager.AlarmError.maximumLimitReached {
                state.scheduled.removeAll { $0.id == entry.id }
                reachedSystemAlarmLimit = true
                scheduleFailures[alarm.id, default: [:]][date] = L10n.tr("系统容量已满")
                continue
            } catch {
                // An ambiguous failure must not discard the write-ahead mapping.
                if try scheduler.inventory()[entry.id] != nil { continue }
                state.scheduled.removeAll { $0.id == entry.id }
                scheduleFailures[alarm.id, default: [:]][date] = error.localizedDescription
                continue
            }
        }
        try persist()
        handledActionIDs = Set(observedActions.map(\.id))
        didVerifySchedule = true
        let registered = desired.filter { alarm, date, fingerprint in
            futureScheduled.contains { $0.alarmID == alarm.id && $0.date == date && $0.fingerprint == fingerprint }
        }.count
        syncSummary = L10n.format("schedule.result", registered, candidates.count - registered, pendingCancellationCount)
    }

    static var soundsDirectory: URL { URL.libraryDirectory.appending(path: "Sounds", directoryHint: .isDirectory) }

    func saveImportedAudio(url: URL, name: String, start: Double, duration: Double, total: Double) async -> Bool {
        guard !loadFailed, !isBusy else { return false }
        guard isProPreview || ringtones.isEmpty else {
            errorMessage = L10n.tr("免费版最多添加一个自定义铃声。")
            return false
        }
        isBusy = true
        defer { isBusy = false }
        let id = UUID()
        let filename = "\(id.uuidString).caf"
        do {
            let seconds = try await Task.detached(priority: .userInitiated) {
                try await AudioProcessor.export(url, start: start, duration: duration, total: total, filename: filename)
            }.value
            state.ringtones.append(Ringtone(id: id, name: name.isEmpty ? L10n.tr("自定义铃声") : name,
                                            filename: filename, duration: seconds))
            do { try persist() } catch { state.ringtones.removeAll { $0.id == id }; throw error }
            return true
        } catch {
            if let shared = try? AudioProcessor.sharedSounds { try? FileManager.default.removeItem(at: shared.appendingPathComponent(filename)) }
            try? FileManager.default.removeItem(at: Self.soundsDirectory.appendingPathComponent(filename))
            errorMessage = L10n.format("error.audio", error.localizedDescription)
            return false
        }
    }

    func preview(_ ringtone: Ringtone) {
        stopPreview()
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback)
            try AVAudioSession.sharedInstance().setActive(true)
            player = try AVAudioPlayer(contentsOf: AudioProcessor.ensureAvailable(ringtone.filename))
            guard player?.play() == true else { throw CocoaError(.fileReadUnknown) }
            previewName = ringtone.name
            previewMonitor = Task { [weak self] in
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .milliseconds(200)) } catch { return }
                    guard let self else { return }
                    if !self.previewPaused && self.player?.isPlaying != true {
                        self.stopPreview()
                        return
                    }
                }
            }
        } catch { stopPreview(); errorMessage = error.localizedDescription }
    }

    func togglePreviewPause() {
        guard let player, previewName != nil else { return }
        if previewPaused {
            if player.play() { previewPaused = false } else { stopPreview() }
        } else {
            player.pause()
            previewPaused = true
        }
    }

    func moveRingtones(from offsets: IndexSet, to destination: Int) {
        guard !isBusy, !loadFailed else { return }
        let previous = state.ringtones
        state.ringtones.move(fromOffsets: offsets, toOffset: destination)
        do { try persist() }
        catch { state.ringtones = previous; errorMessage = error.localizedDescription }
    }

    func deleteRingtone(_ sound: Ringtone) async {
        guard !isBusy, !loadFailed else { return }
        stopPreview()
        errorMessage = nil
        await mutate {
            self.state.ringtones.removeAll { $0.id == sound.id }
            for index in self.state.alarms.indices {
                if self.state.alarms[index].soundID == sound.id { self.state.alarms[index].soundID = nil }
                if self.state.alarms[index].makeupSoundID == sound.id { self.state.alarms[index].makeupSoundID = nil }
                if self.state.alarms[index].restSoundID == sound.id { self.state.alarms[index].restSoundID = nil }
            }
        }
        guard didVerifySchedule, errorMessage == nil, !ringtones.contains(where: { $0.id == sound.id }),
              !state.scheduled.contains(where: { $0.fingerprint.contains(sound.id.uuidString) }) else { return }
        let urls = [try? AudioProcessor.sharedSounds, AudioProcessor.systemSounds]
        for folder in urls.compactMap({ $0 }) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(sound.filename))
        }
    }

    func stopPreview() {
        previewMonitor?.cancel()
        previewMonitor = nil
        player?.stop()
        player = nil
        previewName = nil
        previewPaused = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
