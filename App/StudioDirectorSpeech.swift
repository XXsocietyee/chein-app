#if DEBUG
import AVFoundation
import Speech
import SwiftUI

/// Speech is an optional keyboard substitute. No files or server fallback. The first
/// permission prompt never starts the microphone, even if the user accepts both dialogs.
@MainActor final class StudioDirectorSpeech: ObservableObject {
    @Published private(set) var listening = false
    @Published private(set) var message = ""
    private var stamp: UUID?
    private var engine: AVAudioEngine?
    private var recognition: SFSpeechRecognitionTask?
    private var deadline: Task<Void, Never>?
    private var text: Binding<String>?
    private var ownsSession = false
    private var prior: (AVAudioSession.Category, AVAudioSession.Mode, AVAudioSession.CategoryOptions)?

    static func allowed(purposes: Bool, local: Bool, microphone: Bool, speech: Bool, foreground: Bool) -> Bool {
        purposes && local && microphone && speech && foreground
    }

    func start(_ draft: Binding<String>) {
        guard !listening, UIApplication.shared.applicationState == .active else { return }
        cancel()
        let purposes = ["NSMicrophoneUsageDescription", "NSSpeechRecognitionUsageDescription"].allSatisfy {
            guard let value = Bundle.main.object(forInfoDictionaryKey: $0) as? String else { return false }
            return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        guard purposes, let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN")),
              recognizer.supportsOnDeviceRecognition else {
            message = "这台设备暂不能在本机听写，请键入问题。"
            return
        }
        let id = UUID()
        stamp = id
        if SFSpeechRecognizer.authorizationStatus() == .notDetermined {
            SFSpeechRecognizer.requestAuthorization { [weak self] status in
                Task { @MainActor in self?.permission(id, granted: status == .authorized) }
            }
            return
        }
        let speech = SFSpeechRecognizer.authorizationStatus() == .authorized
        if speech && AVAudioApplication.shared.recordPermission == .undetermined {
            AVAudioApplication.requestRecordPermission { [weak self] granted in
                Task { @MainActor in self?.permission(id, granted: granted) }
            }
            return
        }
        guard Self.allowed(purposes: purposes, local: recognizer.supportsOnDeviceRecognition,
                           microphone: AVAudioApplication.shared.recordPermission == .granted,
                           speech: speech, foreground: UIApplication.shared.applicationState == .active) else {
            message = "听写权限不可用，仍可键入问题。"
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        do {
            let audio = AVAudioSession.sharedInstance()
            let settings = (audio.category, audio.mode, audio.categoryOptions)
            try audio.setCategory(.record, mode: .measurement)
            prior = settings
            try audio.setActive(true)
            ownsSession = true
            let input = AVAudioEngine()
            let node = input.inputNode
            let format = node.outputFormat(forBus: 0)
            guard audio.isInputAvailable, format.sampleRate.isFinite, format.sampleRate > 0, format.channelCount > 0 else {
                cancel()
                message = "麦克风不可用，请键入问题。"
                return
            }
            Self.install(request, on: node)
            engine = input
            text = draft
            listening = true
            recognition = recognizer.recognitionTask(with: request) { @Sendable [weak self] result, error in
                let transcript = result.map { String($0.bestTranscription.formattedString.prefix(120)) }
                let finished = result?.isFinal == true || error != nil
                Task { @MainActor in
                    guard let self, self.stamp == id, self.listening,
                          UIApplication.shared.applicationState == .active else { return }
                    if let transcript, !transcript.isEmpty { self.text?.wrappedValue = transcript }
                    if finished { self.stop() }
                }
            }
            input.prepare()
            try input.start()
            deadline = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(12)) } catch { return }
                if let self, self.stamp == id { self.stop() }
            }
        } catch {
            cancel()
            message = "本机听写未能启动，请键入问题。"
        }
    }

    // The audio render thread must never enter a main-actor isolated closure.
    nonisolated private static func install(_ request: SFSpeechAudioBufferRecognitionRequest, on node: AVAudioInputNode) {
        node.installTap(onBus: 0, bufferSize: 1024, format: nil) { buffer, _ in request.append(buffer) }
    }

    private func permission(_ id: UUID, granted: Bool) {
        guard stamp == id else { return }
        stamp = nil
        message = granted ? "已获该项许可。再次点按以继续，尚未录音。" : "未获得许可，仍可键入问题。"
    }

    func stop() {
        cancel()
        message = "听写已停止。请核对文字，再决定是否追问。"
    }

    func cancel() {
        stamp = nil
        text = nil
        deadline?.cancel()
        deadline = nil
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
        recognition?.cancel()
        recognition = nil
        if let prior {
            let audio = AVAudioSession.sharedInstance()
            if audio.category == .record && audio.mode == .measurement {
                if ownsSession { try? audio.setActive(false, options: .notifyOthersOnDeactivation) }
                try? audio.setCategory(prior.0, mode: prior.1, options: prior.2)
            }
        }
        prior = nil
        ownsSession = false
        listening = false
        message = ""
    }
}
#endif
