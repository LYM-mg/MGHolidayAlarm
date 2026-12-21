import SwiftUI
import UniformTypeIdentifiers

struct RingtoneLibraryView: View {
    @Bindable var store: AlarmStore
    @State private var importing = false
    @State private var recording = false
    @State private var recordedURL: URL?
    @State private var selection: AudioImportSelection?
    @State private var editMode: EditMode = .inactive

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label(L10n.tr("你的音乐，你的清晨"), systemImage: "waveform.circle.fill").font(.title3.bold())
                    Text(L10n.tr("导入 MP3、FLAC、M4A 或 WAV，也可从语音备忘录存到文件后导入。只使用你有权使用的音频。"))
                        .font(.footnote).foregroundStyle(.secondary)
                    Button(L10n.tr("从文件导入音频"), systemImage: "square.and.arrow.down") { importing = true }
                        .accessibilityIdentifier("importAudio")
                    Button(L10n.tr("录制新铃声"), systemImage: "mic.fill") { store.stopPreview(); recording = true }
                        .accessibilityIdentifier("openRecorder")
                }
                Section(L10n.tr("可用铃声")) {
                    Label(L10n.tr("系统默认"), systemImage: "bell.fill")
                    ForEach(store.ringtones) { sound in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(sound.name)
                                Text(L10n.format("audio.caf", sound.duration)).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(L10n.tr("试听"), systemImage: "play.circle") { store.preview(sound) }.labelStyle(.iconOnly)
                        }
                    }.onMove { store.moveRingtones(from: $0, to: $1) }
                }
            }.navigationTitle(L10n.tr("铃声库"))
                .environment(\.editMode, $editMode)
                .toolbar {
                    if store.ringtones.count > 1 {
                        Button(L10n.tr(editMode.isEditing ? "确定" : "排序")) {
                            withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                        }
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    if let name = store.previewName {
                        HStack(spacing: 16) {
                            Label(name, systemImage: "waveform").lineLimit(1)
                            Spacer(minLength: 0)
                            Button(L10n.tr(store.previewPaused ? "继续" : "暂停"), systemImage: store.previewPaused ? "play.fill" : "pause.fill") {
                                store.togglePreviewPause()
                            }.labelStyle(.iconOnly)
                            Button(L10n.tr("停止试听"), systemImage: "stop.fill") { store.stopPreview() }.labelStyle(.iconOnly)
                        }.padding().background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18)).padding(.horizontal)
                    }
                }
                .disabled(store.isBusy || store.loadFailed)
                .fileImporter(isPresented: $importing, allowedContentTypes: [.audio]) { result in
                    switch result {
                    case .success(let url): store.stopPreview(); selection = AudioImportSelection(url: url)
                    case .failure(let error): store.errorMessage = error.localizedDescription
                    }
                }
                .sheet(item: $selection) { AudioTrimView(store: store, selection: $0) }
                .sheet(isPresented: $recording, onDismiss: {
                    if let recordedURL { selection = AudioImportSelection(url: recordedURL, removesSource: true); self.recordedURL = nil }
                }) { RecorderView { recordedURL = $0 } }
                .onDisappear { store.stopPreview() }
        }
    }
}
