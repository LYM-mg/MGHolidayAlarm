import AVFoundation
import SwiftUI

struct AudioImportSelection: Identifiable {
    let id = UUID()
    let url: URL
    var removesSource = false
}

@MainActor @Observable
final class AudioTrimModel {
    var inspection: AudioInspection?
    var start = 0.0
    var duration = 30.0
    var name = ""
    var error: String?
    var isSaving = false
    var isPlaying = false
    private(set) var cachedURL: URL?
    private var player: AVAudioPlayer?
    private var previewTask: Task<Void, Never>?
    private var loadTask: Task<AudioInspection, Error>?
    private var isActive = true

    func load(_ source: URL) async {
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(source.pathExtension)
        cachedURL = temporary
        name = source.deletingPathExtension().lastPathComponent
        do {
            let worker = Task.detached(priority: .userInitiated) {
                let access = source.startAccessingSecurityScopedResource()
                defer { if access { source.stopAccessingSecurityScopedResource() } }
                do {
                    try Task.checkCancellation()
                    try FileManager.default.copyItem(at: source, to: temporary)
                    return try AudioProcessor.inspect(temporary)
                } catch {
                    try? FileManager.default.removeItem(at: temporary)
                    throw error
                }
            }
            loadTask = worker
            let result = try await withTaskCancellationHandler(operation: { try await worker.value }, onCancel: { worker.cancel() })
            try Task.checkCancellation()
            guard isActive else { try? FileManager.default.removeItem(at: temporary); return }
            inspection = result
            duration = min(30, result.duration)
        } catch {
            try? FileManager.default.removeItem(at: temporary)
            if isActive, !(error is CancellationError) { self.error = error.localizedDescription }
        }
        loadTask = nil
    }

    func setStart(_ value: Double, total: Double) {
        stop()
        start = min(max(0, value), max(0, total - duration))
    }

    func setDuration(_ value: Double, total: Double) {
        stop()
        let remaining = max(0, total - start)
        duration = min(max(min(0.1, remaining), value), min(30, remaining))
    }

    func preview() {
        stop()
        guard let cachedURL else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback)
            try AVAudioSession.sharedInstance().setActive(true)
            player = try AVAudioPlayer(contentsOf: cachedURL)
            player?.currentTime = start
            player?.play()
            isPlaying = true
            previewTask = Task { [weak self] in
                guard let self else { return }
                while !Task.isCancelled, let player = self.player, player.isPlaying, player.currentTime < self.start + self.duration {
                    try? await Task.sleep(for: .milliseconds(50))
                }
                if !Task.isCancelled { self.stop() }
            }
        } catch { self.error = error.localizedDescription }
    }

    func stop() {
        let wasPlaying = isPlaying
        previewTask?.cancel()
        previewTask = nil
        player?.stop()
        isPlaying = false
        if wasPlaying { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
    }

    func cleanup() {
        isActive = false
        loadTask?.cancel()
        stop()
        if let cachedURL { try? FileManager.default.removeItem(at: cachedURL) }
    }
}

struct AudioTrimView: View {
    let store: AlarmStore
    let selection: AudioImportSelection
    @State private var model = AudioTrimModel()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                if let info = model.inspection {
                    Section {
                        TextField(L10n.tr("铃声名称"), text: $model.name).accessibilityIdentifier("ringtoneName")
                        Text(L10n.format("audio.total", info.duration)).font(.caption).foregroundStyle(.secondary)
                        waveform(info)
                        Text(L10n.tr("拖动两端选择片段，或移动起点寻找副歌。最长 30 秒。"))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Section(L10n.tr("裁剪选区")) {
                        Text(L10n.format("audio.start", model.start))
                        Slider(value: Binding(get: { model.start }, set: { model.setStart($0, total: info.duration) }), in: 0...max(0.001, info.duration - model.duration))
                            .disabled(info.duration <= model.duration)
                            .accessibilityLabel(L10n.tr("裁剪起点"))
                        Text(L10n.format("audio.duration", model.duration))
                        Slider(value: Binding(get: { model.duration }, set: { model.setDuration($0, total: info.duration) }), in: min(0.1, info.duration)...max(0.1, min(30, info.duration - model.start)))
                            .disabled(info.duration <= 0.1)
                            .accessibilityLabel(L10n.tr("片段时长"))
                        Button(model.isPlaying ? L10n.tr("停止试听") : L10n.tr("试听选区"), systemImage: model.isPlaying ? "stop.fill" : "play.fill") {
                            if model.isPlaying { model.stop() } else { model.preview() }
                        }
                    }
                    Section {
                        Text(L10n.tr("导出为 CAF，保存在共享容器，并同步系统铃声副本。Apple Music 订阅与其他 DRM 音频不支持导入。"))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                } else if model.error == nil {
                    ProgressView(L10n.tr("正在分析音频波形…"))
                }
                if let error = model.error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle(L10n.tr("裁剪铃声")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L10n.tr("取消")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("导出")) {
                        model.stop()
                        model.isSaving = true
                        Task {
                            if let url = model.cachedURL, let info = model.inspection,
                               await store.saveImportedAudio(url: url, name: model.name, start: model.start, duration: model.duration, total: info.duration) {
                                dismiss()
                            }
                            model.isSaving = false
                        }
                    }.disabled(model.inspection == nil || model.isSaving).accessibilityIdentifier("exportRingtone")
                }
            }
            .disabled(model.isSaving)
            .interactiveDismissDisabled(model.isSaving)
            .task { await model.load(selection.url) }
            .onChange(of: model.start) { _, _ in model.stop() }
            .onChange(of: model.duration) { _, _ in model.stop() }
            .onDisappear {
                model.cleanup()
                if selection.removesSource { try? FileManager.default.removeItem(at: selection.url) }
            }
        }
    }

    private func waveform(_ info: AudioInspection) -> some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let left = width * model.start / info.duration
            let right = width * (model.start + model.duration) / info.duration
            ZStack(alignment: .leading) {
                Canvas { context, size in
                    for (index, peak) in info.peaks.enumerated() {
                        let x = CGFloat(index) / CGFloat(info.peaks.count) * size.width
                        let height = max(3, CGFloat(peak) * size.height * 0.85)
                        let path = Path(roundedRect: CGRect(x: x, y: (size.height - height) / 2, width: max(1, size.width / 300), height: height), cornerRadius: 1)
                        context.fill(path, with: .color(x >= left && x <= right ? .orange : .secondary.opacity(0.35)))
                    }
                }
                RoundedRectangle(cornerRadius: 5).fill(.orange.opacity(0.1)).frame(width: max(2, right - left)).offset(x: left)
                handle.offset(x: max(0, left - 7)).gesture(DragGesture(coordinateSpace: .named("audioWaveform")).onChanged { value in
                    model.stop()
                    let end = model.start + model.duration
                    let start = min(end - min(0.1, end), max(max(0, end - 30), value.location.x / width * info.duration))
                    model.start = start
                    model.duration = end - start
                })
                handle.offset(x: min(width - 14, right - 7)).gesture(DragGesture(coordinateSpace: .named("audioWaveform")).onChanged { value in
                    model.stop()
                    let end = value.location.x / max(1, width) * info.duration
                    model.setDuration(end - model.start, total: info.duration)
                })
            }.coordinateSpace(name: "audioWaveform")
        }.frame(height: 130)
        .accessibilityElement(children: .ignore).accessibilityLabel(L10n.tr("音频波形"))
    }

    private var handle: some View {
        RoundedRectangle(cornerRadius: 5).fill(.orange).frame(width: 14, height: 130)
            .overlay { Capsule().fill(.white).frame(width: 3, height: 24) }
    }
}
