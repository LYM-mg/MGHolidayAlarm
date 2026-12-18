import AVFoundation
import Foundation

nonisolated struct AudioInspection: Sendable {
    var duration: Double
    var peaks: [Float]
}

nonisolated enum AudioProcessor {
    static var sharedSounds: URL {
        get throws { try WidgetShared.fileURL().deletingLastPathComponent().appendingPathComponent("Sounds", isDirectory: true) }
    }
    static var systemSounds: URL { URL.libraryDirectory.appendingPathComponent("Sounds", isDirectory: true) }

    static func validate(start: Double, duration: Double, total: Double) throws -> Double {
        guard start.isFinite, duration.isFinite, total.isFinite, start >= 0, start < total, duration > 0 else {
            throw AudioProcessingError.invalidRange
        }
        return min(30, duration, total - start)
    }

    static func inspect(_ url: URL) throws -> AudioInspection {
        let file = try AVAudioFile(forReading: url)
        let total = Double(file.length) / file.processingFormat.sampleRate
        guard total > 0, let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 8192) else {
            throw AudioProcessingError.invalidAudio
        }
        var peaks = [Float](repeating: 0, count: 240)
        while file.framePosition < file.length {
            try Task.checkCancellation()
            let position = file.framePosition
            try file.read(into: buffer, frameCount: 8192)
            guard buffer.frameLength > 0, let channels = buffer.floatChannelData else { break }
            let step = max(1, min(16, Int(file.length / 240)))
            for frame in stride(from: 0, to: Int(buffer.frameLength), by: step) {
                var peak: Float = 0
                for channel in 0..<Int(buffer.format.channelCount) { peak = max(peak, abs(channels[channel][frame])) }
                let index = min(239, Int((Double(position) + Double(frame)) / Double(file.length) * 240))
                peaks[index] = max(peaks[index], peak)
            }
        }
        let maximum = max(peaks.max() ?? 1, 0.001)
        return AudioInspection(duration: total, peaks: peaks.map { max(0.03, $0 / maximum) })
    }

    static func export(_ url: URL, start: Double, duration: Double, total: Double, filename: String) async throws -> Double {
        let seconds = try validate(start: start, duration: duration, total: total)
        let asset = AVURLAsset(url: url)
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw AudioProcessingError.invalidAudio
        }
        let intermediate = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
        defer { try? FileManager.default.removeItem(at: intermediate) }
        session.timeRange = CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600),
                                        duration: CMTime(seconds: seconds, preferredTimescale: 600))
        try await session.export(to: intermediate, as: .m4a)
        try Task.checkCancellation()
        let canonical = try sharedSounds.appendingPathComponent(filename)
        let mirror = systemSounds.appendingPathComponent(filename)
        do {
            try FileManager.default.createDirectory(at: canonical.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: systemSounds, withIntermediateDirectories: true)
            try convertToCAF(intermediate, destination: canonical)
            try FileManager.default.copyItem(at: canonical, to: mirror)
            return seconds
        } catch {
            try? FileManager.default.removeItem(at: canonical)
            try? FileManager.default.removeItem(at: mirror)
            throw error
        }
    }

    private static func convertToCAF(_ url: URL, destination: URL) throws {
        let input = try AVAudioFile(forReading: url)
        let format = input.processingFormat
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: format.sampleRate, AVNumberOfChannelsKey: format.channelCount,
            AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false]
        let output = try AVAudioFile(forWriting: destination, settings: settings,
                                     commonFormat: format.commonFormat, interleaved: format.isInterleaved)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 8192) else { throw AudioProcessingError.invalidAudio }
        while input.framePosition < input.length {
            try Task.checkCancellation()
            try input.read(into: buffer, frameCount: 8192)
            guard buffer.frameLength > 0 else { break }
            try output.write(from: buffer)
        }
    }

    /// Old private-container sounds are migrated lazily without changing saved metadata.
    static func ensureAvailable(_ filename: String) throws -> URL {
        let canonical = try sharedSounds.appendingPathComponent(filename)
        let mirror = systemSounds.appendingPathComponent(filename)
        let files = FileManager.default
        if !files.fileExists(atPath: canonical.path), files.fileExists(atPath: mirror.path) {
            try files.createDirectory(at: canonical.deletingLastPathComponent(), withIntermediateDirectories: true)
            try files.copyItem(at: mirror, to: canonical)
        }
        if !files.fileExists(atPath: mirror.path), files.fileExists(atPath: canonical.path) {
            try files.createDirectory(at: systemSounds, withIntermediateDirectories: true)
            try files.copyItem(at: canonical, to: mirror)
        }
        guard files.fileExists(atPath: mirror.path) else { throw CocoaError(.fileNoSuchFile) }
        return canonical
    }
}

nonisolated enum AudioProcessingError: LocalizedError {
    case invalidRange, invalidAudio
    var errorDescription: String? {
        L10n.tr(self == .invalidRange ? "裁剪起点必须小于音频总时长。" : "无法读取音频。请使用未受 DRM 保护的 MP3、FLAC、M4A 或 WAV 文件。")
    }
}
