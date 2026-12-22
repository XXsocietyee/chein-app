import AVFoundation
import SwiftUI

/// Live `AVAudioRecorder` driver backing `audio_clip` node sensors.
@MainActor final class PlayNativeAudioClipCapturer: NSObject, PlayAudioClipCapturing, AVAudioRecorderDelegate {
    private let lifecycle = NativeAudioLifecycleObservation(notifications: .default)
    private var recorder: AVAudioRecorder?
    private var recordingURL: URL?
    private var voiceSession: NativeVoiceSession?
    private var generation = 0
    private var onInterruption: (() -> Void)?

    func startRecording(onInterruption: @escaping () -> Void) async throws {
        cancelRecording()
        let stamp = generation
        let session = AVAudioSession.sharedInstance()
        let allowed: Bool
        switch AVAudioApplication.shared.recordPermission {
        case .granted: allowed = true
        case .denied: allowed = false
        default:
            allowed = await withCheckedContinuation { continuation in
                session.requestRecordPermission { continuation.resume(returning: $0) }
            }
        }
        guard allowed, stamp == generation, !Task.isCancelled else { throw PlayExperienceError.disabled }
        voiceSession = try NativeVoiceSession(session, recording: true)
        defer { if recorder == nil { cleanupFilesAndSession() } }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("play-audio-clip", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.complete])
        let target = directory.appendingPathComponent(UUID().uuidString + ".m4a")
        recordingURL = target
        let value = try AVAudioRecorder(
            url: target,
            settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 16_000,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: 48_000,
            ]
        )
        value.delegate = self
        guard value.record(forDuration: 60) else { throw PlayExperienceError.invalidAction }
        recorder = value
        self.onInterruption = onInterruption
        lifecycle.observe { [weak self] signal in
            guard let self else { return }
            if self.voiceSession == nil && signal == .routeCategoryChange { return }
            if PlatformAudioLifecyclePolicy.action(for: signal, ownsConfiguration: self.voiceSession?.ownsConfiguration == true) == .stop {
                self.onInterruption?()
            }
        }
    }

    func stopRecording() async throws -> PlayRecordedAudioClip {
        guard let recorder, let url = recordingURL else { throw PlayExperienceError.invalidAction }
        recorder.delegate = nil
        recorder.stop()
        lifecycle.invalidate()
        onInterruption = nil
        defer { cleanupFilesAndSession() }
        let audio = try AVAudioFile(forReading: url)
        let sampleRate = max(1, audio.fileFormat.sampleRate)
        let seconds = max(1, min(60, Int((Double(audio.length) / sampleRate).rounded())))
        let data = try Data(contentsOf: url)
        return try PlayRecordedAudioClip(bytes: data, mimeType: "audio/m4a", durationSeconds: seconds)
    }

    func cancelRecording() {
        generation += 1
        recorder?.delegate = nil
        recorder?.stop()
        lifecycle.invalidate()
        onInterruption = nil
        cleanupFilesAndSession()
    }

    private func cleanupFilesAndSession() {
        recorder = nil
        if let url = recordingURL {
            try? FileManager.default.removeItem(at: url)
            recordingURL = nil
        }
        voiceSession?.release()
        voiceSession = nil
    }

    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard let self, self.recorder === recorder else { return }
            guard flag else { self.onInterruption?(); return }
            // At the 60 s cap keep the take for the explicit submit button, not the microphone.
            self.voiceSession?.release()
            self.voiceSession = nil
        }
    }

    nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        Task { @MainActor [weak self] in
            guard let self, self.recorder === recorder else { return }
            self.onInterruption?()
        }
    }
}

/// Interactive audio-clip sensor recorder view for `node.sensorType == "audio_clip"`.
@MainActor struct PlayAudioClipStreamView: View {
    @State private var model: PlayAudioClipModel
    let canWrite: Bool
    let uploadAudio: (Data, String) async throws -> String
    let onSubmit: ([String: PlayWireValue]) -> Void

    init(
        configuration: PlayAudioClipConfiguration,
        canWrite: Bool,
        uploadAudio: @escaping (Data, String) async throws -> String,
        onSubmit: @escaping ([String: PlayWireValue]) -> Void
    ) {
        self._model = State(initialValue: PlayAudioClipModel(configuration: configuration, capturer: PlayNativeAudioClipCapturer()))
        self.canWrite = canWrite
        self.uploadAudio = uploadAudio
        self.onSubmit = onSubmit
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                Text("playx.audioClip.title").cyText(.label).foregroundStyle(CYDS.Tone.text2)
                CYGroupedCard {
                    LabeledContent("playx.audioClip.minimum") {
                        Text(verbatim: "\(model.configuration.minDurationSeconds) s")
                    }
                    .accessibilityIdentifier("playx.audioClip.minimum")
                    LabeledContent("playx.audioClip.elapsed") {
                        Text(verbatim: "\(model.elapsedSeconds) s")
                    }
                    .accessibilityIdentifier("playx.audioClip.elapsed")
                    CYStatusChip(
                        LocalizedStringKey(phaseKey),
                        tone: statusTone,
                        systemImage: statusIcon
                    )
                    .accessibilityIdentifier("playx.audioClip.phase")
                }
                if model.phase == .failed {
                    Text("playx.audioClip.retryHint")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("playx.audioClip.retryHint")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
        }
        .cyLiquidCanvas()
        .cyBottomCTA {
            VStack(spacing: CYDS.Space.x3) {
                switch model.phase {
                case .idle, .failed:
                    Button { Task { await model.start() } } label: { Text("playx.audioClip.start") }
                        .buttonStyle(CYDSButtonStyle(kind: .primary))
                        .disabled(!canWrite)
                        .accessibilityLabel(Text("playx.audioClip.start"))
                        .accessibilityHint(Text("playx.audioClip.start.hint"))
                        .accessibilityIdentifier("playx.audioClip.start")
                case .recording:
                    Button { Task { await model.stopAndUpload(using: uploadAudio) } } label: { Text("playx.audioClip.stopAndUpload") }
                        .buttonStyle(CYDSButtonStyle(kind: .primary))
                        .disabled(!canWrite || !model.meetsMinimumDuration)
                        .accessibilityLabel(Text("playx.audioClip.stopAndUpload"))
                        .accessibilityHint(Text("playx.audioClip.stop.hint"))
                        .accessibilityIdentifier("playx.audioClip.stop")
                    Button(role: .cancel) { model.reset() } label: { Text("playx.audioClip.cancel") }
                        .buttonStyle(CYDSButtonStyle(kind: .secondary))
                        .accessibilityLabel(Text("playx.audioClip.cancel"))
                        .accessibilityIdentifier("playx.audioClip.cancel")
                case .uploading:
                    Button {} label: { Text("playx.loading") }
                        .buttonStyle(CYDSButtonStyle(kind: .primary, isLoading: true))
                        .disabled(true)
                        .accessibilityIdentifier("playx.audioClip.uploading")
                case .completed:
                    if let payload = model.sourcePayload {
                        Button { onSubmit(payload) } label: { Text("playx.review") }
                            .buttonStyle(CYDSButtonStyle(kind: .primary))
                            .disabled(!canWrite)
                            .accessibilityLabel(Text("playx.review"))
                            .accessibilityIdentifier("playx.audioClip.review")
                    }
                }
            }
        }
        .cyPageTitle("playx.audioClip.title")
        .onChange(of: model.phase) { _, phase in
            UIKitHapticsDriver.ensureInstalled()
            switch phase {
            case .recording:
                HapticsService.shared.play(.selection)
            case .completed:
                HapticsService.shared.play(.sensorShoutComplete)
            case .failed:
                HapticsService.shared.play(.wrongAnswer)
            case .idle, .uploading:
                break
            }
        }
        .onDisappear { model.reset() }
    }

    private var statusTone: CYStatusTone {
        switch model.phase {
        case .completed: return .success
        case .failed: return .danger
        case .recording, .uploading: return .info
        case .idle: return .neutral
        }
    }

    private var phaseKey: String {
        switch model.phase {
        case .idle: return "playx.audioClip.phase.idle"
        case .recording: return "playx.audioClip.phase.recording"
        case .uploading: return "playx.audioClip.phase.uploading"
        case .completed: return "playx.audioClip.phase.completed"
        case .failed: return "playx.audioClip.phase.failed"
        }
    }

    private var statusIcon: String {
        switch model.phase {
        case .completed: return "checkmark.circle.fill"
        case .failed: return "exclamationmark.triangle.fill"
        case .recording: return "mic.fill"
        case .uploading: return "arrow.up.circle.fill"
        case .idle: return "waveform"
        }
    }
}
