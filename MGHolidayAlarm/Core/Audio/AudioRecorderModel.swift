import AVFoundation
import Foundation
import Observation

@MainActor @Observable
final class AudioRecorderModel: NSObject, AVAudioRecorderDelegate {
    private(set) var isRecording = false
    private(set) var isRequesting = false
    private(set) var hasRecording = false
    private(set) var started = Date.now
    var error: String?
    private var recorder: AVAudioRecorder?
    private var permissionTask: Task<Void, Never>?
    private var isActive = true
    private var transferred = false
    private let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")

    func start() {
        guard isActive, !isRequesting, !isRecording else { return }
        isRequesting = true
        permissionTask = Task { [weak self] in
            let allowed = await AVAudioApplication.requestRecordPermission()
            guard let self, self.isActive, !Task.isCancelled else { return }
            self.isRequesting = false
            guard allowed else {
                self.error = L10n.tr("麦克风权限未开启，请在系统设置中允许录音。")
                return
            }
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
                try session.setActive(true)
                let recorder = try AVAudioRecorder(url: self.url, settings: [AVFormatIDKey: kAudioFormatMPEG4AAC,
                    AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1, AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue])
                recorder.delegate = self
                self.recorder = recorder
                guard recorder.record(forDuration: 300) else { throw AudioProcessingError.invalidAudio }
                self.started = .now
                self.isRecording = true
            } catch {
                self.error = error.localizedDescription
                self.stop()
            }
        }
    }

    func stop() {
        permissionTask?.cancel()
        isRequesting = false
        recorder?.stop()
        isRecording = false
        hasRecording = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue ?? 0 > 0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func takeRecording() -> URL? {
        stop()
        guard hasRecording else { return nil }
        transferred = true
        return url
    }

    func invalidate() {
        isActive = false
        stop()
        if !transferred { try? FileManager.default.removeItem(at: url) }
    }

    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard let self, self.isActive else { return }
            self.isRecording = false
            self.hasRecording = flag
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}