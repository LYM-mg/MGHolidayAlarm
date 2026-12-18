import AVFoundation
import Foundation
import SwiftUI
import Testing
@testable import MGHolidayAlarm

@MainActor
struct LocalizationAudioTests {
    @Test func preferenceDefaultsAndValidation() {
        #expect(L10n.resolvedLanguage(nil) == "zh-Hans")
        #expect(L10n.resolvedLanguage("unsupported") == "zh-Hans")
        for language in L10n.supportedLanguages { #expect(L10n.resolvedLanguage(language) == language) }
        #expect(AppAppearance.resolve(nil) == .system)
        #expect(AppAppearance.resolve("unsupported") == .system)
        #expect(AppAppearance.system.colorScheme == nil)
        #expect(AppAppearance.light.colorScheme == .light)
        #expect(AppAppearance.dark.colorScheme == .dark)
    }

    @Test(arguments: L10n.supportedLanguages)
    func localizedNavigationAndPermissions(_ language: String) throws {
        let expected = ["zh-Hans": "闹钟", "zh-Hant": "鬧鐘", "en": "Alarms"]
        #expect(L10n.tr("闹钟", language: language) == expected[language])
        let themes = ["zh-Hans": ["跟随系统", "浅色", "深色"],
                      "zh-Hant": ["跟隨系統", "淺色", "深色"],
                      "en": ["System", "Light", "Dark"]]
        #expect(AppAppearance.allCases.map { $0.title(language: language) } == themes[language])
        #expect(!L10n.tr("snooze.minutes", language: language).contains("snooze.minutes"))
        let directory = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
        let bundle = try #require(Bundle(path: directory))
        let microphone = bundle.localizedString(forKey: "NSMicrophoneUsageDescription", value: nil, table: "InfoPlist")
        #expect(microphone != "NSMicrophoneUsageDescription")
    }

    @Test func allLocalesHaveIdenticalKeysAndFormatSpecifiers() throws {
        var tables: [[String: String]] = []
        for language in L10n.supportedLanguages {
            let directory = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
            let path = URL(fileURLWithPath: directory).appendingPathComponent("Localizable.strings")
            tables.append(try #require(PropertyListSerialization.propertyList(from: Data(contentsOf: path), format: nil) as? [String: String]))
        }
        let reference = try #require(tables.first)
        #expect(reference.count >= 200)
        let expression = try NSRegularExpression(pattern: #"%(?:\d+\$)?[-+#0 ]*(?:\d+)?(?:\.\d+)?(?:hh|ll|[hljztL])?[@diuoxXfFeEgGaAcCsSp]"#)
        func specifiers(_ value: String) -> [String] {
            expression.matches(in: value, range: NSRange(value.startIndex..., in: value)).map {
                String(value[Range($0.range, in: value)!])
            }.sorted()
        }
        for table in tables {
            #expect(Set(table.keys) == Set(reference.keys))
            for (key, value) in reference {
                let translation = try #require(table[key])
                #expect(!translation.isEmpty)
                #expect(specifiers(value) == specifiers(translation))
            }
        }
    }

    @Test func oldAlarmWithoutSnoozeStillDecodesWithNineMinutes() throws {
        let alarm = SmartAlarm()
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(alarm)) as? [String: Any])
        json.removeValue(forKey: "snoozeMinutes")
        let migrated = try JSONDecoder().decode(SmartAlarm.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(migrated.snoozeMinutes == 9)
        #expect(migrated.regions == [.cn])
        #expect(migrated.id == alarm.id)
    }

    @Test func customSnoozeRoundTripsAndChangesFingerprint() throws {
        var alarm = SmartAlarm()
        let fingerprint = alarm.schedulingFingerprint
        alarm.snoozeMinutes = 17
        let restored = try JSONDecoder().decode(SmartAlarm.self, from: JSONEncoder().encode(alarm))
        #expect(restored.snoozeMinutes == 17)
        #expect(restored.schedulingFingerprint != fingerprint)
        alarm.snoozeMinutes = -1
        #expect(alarm.effectiveSnoozeMinutes == 1)
        alarm.snoozeMinutes = 999
        #expect(alarm.effectiveSnoozeMinutes == 60)
    }

    @Test func audioRangeRejectsInvalidValuesAndCapsAtThirtySeconds() throws {
        #expect(try AudioProcessor.validate(start: 10, duration: 70, total: 120) == 30)
        #expect(try AudioProcessor.validate(start: 119, duration: 30, total: 120) == 1)
        #expect(throws: AudioProcessingError.self) { try AudioProcessor.validate(start: .nan, duration: 5, total: 10) }
        #expect(throws: AudioProcessingError.self) { try AudioProcessor.validate(start: 10, duration: 5, total: 10) }
        #expect(throws: AudioProcessingError.self) { try AudioProcessor.validate(start: -1, duration: 5, total: 10) }
    }

    @Test(arguments: [0.02, 0.05, 0.1, 2.0])
    func shortAudioSelectionStaysInsideSource(_ total: Double) {
        let model = AudioTrimModel()
        model.duration = total
        model.setStart(0.001, total: total)
        #expect(model.start == 0)
        model.setDuration(30, total: total)
        #expect(model.duration == total)
        model.setDuration(0, total: total)
        #expect(model.duration == min(0.1, total))
        model.setStart(total, total: total)
        model.setDuration(30, total: total)
        #expect(model.start >= 0)
        #expect(model.start + model.duration <= total + 0.000001)
    }

    @Test func widgetRegionUsesCodeAfterLanguageSwitch() {
        #expect(L10n.regionName(code: "CN", fallback: "Mainland China", language: "zh-Hant") == "中國大陸 · 含調休")
        #expect(L10n.regionName(code: "HK", fallback: "香港", language: "en") == "Hong Kong · general holidays")
    }

    @Test func closedRecorderCannotRequestPermissionOrStartRecording() {
        let model = AudioRecorderModel()
        model.invalidate()
        model.start()
        #expect(!model.isRequesting)
        #expect(!model.isRecording)
    }

    @Test func cancelledAudioLoadDoesNotLeaveCachedFile() async throws {
        let source = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        try Data(repeating: 0, count: 4096).write(to: source)
        defer { try? FileManager.default.removeItem(at: source) }
        let model = AudioTrimModel()
        let task = Task { await model.load(source) }
        await Task.yield()
        model.cleanup()
        task.cancel()
        await task.value
        if let cache = model.cachedURL { #expect(!FileManager.default.fileExists(atPath: cache.path)) }
    }

    @Test func waveformAndExportProduceSharedAndSystemSounds() async throws {
        let source = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        let filename = UUID().uuidString + ".caf"
        let canonical = try AudioProcessor.sharedSounds.appendingPathComponent(filename)
        let mirror = AudioProcessor.systemSounds.appendingPathComponent(filename)
        defer { for url in [source, canonical, mirror] { try? FileManager.default.removeItem(at: url) } }
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1))
        let frames: AVAudioFrameCount = 88200
        do {
            let file = try AVAudioFile(forWriting: source, settings: format.settings)
            let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
            buffer.frameLength = frames
            let channel = try #require(buffer.floatChannelData?[0])
            for index in 0..<Int(frames) { channel[index] = Float(sin(Double(index) / 44100 * 440 * .pi * 2)) * 0.4 }
            try file.write(from: buffer)
        }
        let info = try AudioProcessor.inspect(source)
        #expect(abs(info.duration - 2) < 0.01)
        #expect(info.peaks.count == 240)
        #expect(info.peaks.max() == 1)
        #expect(info.peaks.filter { $0 > 0.8 }.count > 220)
        let seconds = try await AudioProcessor.export(source, start: 0.5, duration: 1, total: info.duration, filename: filename)
        #expect(seconds == 1)
        #expect(FileManager.default.fileExists(atPath: canonical.path))
        #expect(FileManager.default.fileExists(atPath: mirror.path))
        let exported = try AudioProcessor.inspect(canonical)
        #expect(abs(exported.duration - 1) < 0.1)
        #expect(try Data(contentsOf: canonical) == Data(contentsOf: mirror))
    }
}
