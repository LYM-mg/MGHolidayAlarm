import AVFoundation
import SwiftUI

struct RecorderView: View {
    var onRecorded: (URL) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var model = AudioRecorderModel()

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                Image(systemName: model.isRecording ? "waveform" : "mic.circle.fill").font(.system(size: 72)).foregroundStyle(.orange)
                Text(L10n.tr("录制你的起床声音")).font(.title2.bold())
                if model.isRecording {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(L10n.format("audio.recorded", min(300, context.date.timeIntervalSince(model.started))))
                            .font(.title.monospacedDigit())
                    }
                }
                Text(L10n.tr("最多录制 5 分钟，完成后可选取最长 30 秒作为铃声。"))
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                if let error = model.error { Text(error).font(.footnote).foregroundStyle(.red) }
                Button(model.isRecording || model.hasRecording ? L10n.tr("完成录音并裁剪") : L10n.tr("开始录音"), systemImage: model.isRecording ? "stop.fill" : "mic.fill") {
                    if model.isRecording || model.hasRecording {
                        guard let url = model.takeRecording() else { return }
                        onRecorded(url)
                        dismiss()
                    } else { model.start() }
                }.buttonStyle(.borderedProminent).tint(.orange).disabled(model.isRequesting).accessibilityIdentifier("recordAudio")
            }.padding(28)
                .navigationTitle(L10n.tr("录音"))
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L10n.tr("取消")) { dismiss() } } }
                .onDisappear { model.invalidate() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .background { model.stop() }
                }
                .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { _ in
                    model.stop()
                }
        }
    }

}
