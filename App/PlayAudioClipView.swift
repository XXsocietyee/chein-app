import AVFoundation
import SwiftUI

/// Live `AVAudioRecorder` driver backing `audio_clip` node sensors.
@MainActor final class PlayNativeAudioClipCapturer: NSObject, PlayAudioClipCapturing, AVAudioRecorderDelegate {
    private let lifecycle = NativeAudioLifecycleObservation(notifications: .default)
    private var recorder: AVAudioRecorder?
    private var recordingURL: URL?
    private var sessionActive = false
    private var onInterruption: (() -> Void)?

    func startRecording(onInterruption: @escaping () -> Void) async throws {
        cancelRecording()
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
        guard allowed else { throw PlayExperienceError.disabled }
        try session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker])
        try session.setActive(true)
        sessionActive = true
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
        guard value.record(forDuration: 60) else {
            cancelRecording()
            throw PlayExperienceError.invalidAction
        }
        recorder = value
        self.onInterruption = onInterruption
        lifecycle.observe { [weak self] signal in
            guard let self else { return }
            if PlatformAudioLifecyclePolicy.action(for: signal, ownsConfiguration: AVAudioSession.sharedInstance().category == .playAndRecord) == .stop {
                self.onInterruption?()
            }
        }
    }

    func stopRecording() async throws -> PlayRecordedAudioClip {
        guard let recorder, let url = recordingURL else { throw PlayExperienceError.invalidAction }
        recorder.delegate = nil
        recorder.stop()
        lifecycle.invalidate()
        let audio = try AVAudioFile(forReading: url)
        let sampleRate = max(1, audio.fileFormat.sampleRate)
        let seconds = max(1, min(60, Int((Double(audio.length) / sampleRate).rounded())))
        let data = try Data(contentsOf: url)
        cleanupFilesAndSession()
        return try PlayRecordedAudioClip(bytes: data, mimeType: "audio/m4a", durationSeconds: seconds)
    }

    func cancelRecording() {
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
        if sessionActive {
            sessionActive = false
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        Task { @MainActor [weak self] in
            self?.onInterruption?()
        }
    }
}

/// Interactive audio-clip sensor recorder view for `node.sensorType == "audio_clip"`.
@MainActor struct PlayAudioClipStreamView: View {
    @State private var model: PlayAudioClipModel
    @State private var askDelete = false
    @Environment(\.openURL) private var openURL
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
                        Text(Duration.seconds(model.configuration.minDurationSeconds), format: .units(allowed: [.minutes, .seconds], width: .wide))
                    }
                    .accessibilityIdentifier("playx.audioClip.minimum")
                    LabeledContent("playx.audioClip.elapsed") {
                        Text(Duration.seconds(model.elapsedSeconds), format: .units(allowed: [.minutes, .seconds], width: .wide))
                    }
                    .accessibilityIdentifier("playx.audioClip.elapsed")
                    CYStatusChip(
                        LocalizedStringKey(phaseKey),
                        tone: statusTone,
                        systemImage: statusIcon
                    )
                    .accessibilityIdentifier("playx.audioClip.phase")
                }
                if model.canResend {
                    Text("playx.audioClip.kept")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("playx.audioClip.kept")
                } else if model.phase == .failed, Self.microphoneOff {
                    // A refused microphone is not a recording that went wrong: only Settings can change it.
                    Text("playkit.sensor.micDenied")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("playx.audioClip.micDenied")
                    if let settings = URL(string: UIApplication.openSettingsURLString) {
                        Button("playkit.media.openSettings") { openURL(settings) }
                            .buttonStyle(CYDSButtonStyle(kind: .secondary))
                            .accessibilityIdentifier("playx.audioClip.settings")
                    }
                } else if model.phase == .failed {
                    Text(LocalizedStringKey(Self.retryKey(failureReason: model.failureReason)))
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
                case .failed where model.canResend:
                    resendControls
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

    /// The upload failed: the recording is still here, to send again or to delete.
    @ViewBuilder private var resendControls: some View {
        Button { Task { await model.resend(using: uploadAudio) } } label: { Text("playx.audioClip.sendAgain") }
            .buttonStyle(CYDSButtonStyle(kind: .primary))
            .disabled(!canWrite)
            .accessibilityIdentifier("playx.audioClip.sendAgain")
        Button(role: .destructive) { askDelete = true } label: { Text("playx.audioClip.delete") }
            .buttonStyle(CYDSButtonStyle(kind: .secondary))
            .accessibilityIdentifier("playx.audioClip.delete")
            .confirmationDialog("playx.audioClip.deleteAsk", isPresented: $askDelete, titleVisibility: .visible) {
                Button("playx.audioClip.delete", role: .destructive) { model.reset() }
                Button("action.cancel", role: .cancel) {}
            }
    }

    private static var microphoneOff: Bool { AVAudioApplication.shared.recordPermission == .denied }

    /// Games lead 12-24: a too-short and an interrupted recording each say so in a short line; any other failure keeps
    /// the general line.
    nonisolated static func retryKey(failureReason: String?) -> String {
        switch failureReason {
        case "duration_below_minimum": return "playx.audioClip.retryShort"
        case "interrupted": return "playx.audioClip.retryInterrupted"
        default: return "playx.audioClip.retryHint"
        }
    }

    private var statusTone: CYStatusTone {
        switch model.phase {
        // Colour rule: grey; red only for the error.
        case .failed: return .danger
        case .completed, .recording, .uploading, .idle: return .neutral
        }
    }

    private var phaseKey: String {
        switch model.phase {
        case .idle: return "playx.audioClip.phase.idle"
        case .recording: return "playx.audioClip.phase.recording"
        case .uploading: return "playx.audioClip.phase.uploading"
        case .completed: return "playx.audioClip.phase.completed"
        case .failed: return model.canResend ? "playx.audioClip.phase.notSent" : "playx.audioClip.phase.failed"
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
