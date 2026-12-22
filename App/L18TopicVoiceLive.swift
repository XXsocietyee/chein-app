import AVFoundation
import L18Publish
import UIKit

extension L18PublishLive: L18TopicVoiceProviding {
    func makeTopicVoice(current: @escaping () -> Bool) -> any L18TopicVoiceDevice {
        L18LocalVoiceDevice(current: current)
    }
}

/// A take lives only in this editor panel. The recorder owns its protected scratch file;
/// its cancel/finish paths unlink it. Never create an IM message or an upload operation.
@MainActor private final class L18LocalVoiceDevice: NSObject, L18TopicVoiceDevice, AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    private let current: () -> Bool
    private lazy var capture = IMVoiceDevice(enabled: { [weak self] in self?.active == true })
    private let lifecycle = NativeAudioLifecycleObservation(notifications: .default)
    private var session: NativeVoiceSession?
    private var player: AVAudioPlayer? // native-ok: plays back the author's own clip, not a UI sound (city-play port)
    private var speech: AVSpeechSynthesizer?
    private var take: Data?
    private var task: Task<Void, Never>?
    private var generation = UUID()
    private var receive: ((L18TopicVoiceEvent) -> Void)?
    private var active: Bool { current() && UIApplication.shared.applicationState == .active }

    init(current: @escaping () -> Bool) { self.current = current }

    func start(_ action: L18TopicVoiceAction, receive: @escaping (L18TopicVoiceEvent) -> Void) {
        cancel(erase: false)
        self.receive = receive
        guard active else { end(.unavailable); return }
        let id = generation
        if action == .record {
            guard take == nil, let usage = Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") as? String,
                  !usage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { end(.unavailable); return }
            task = Task { @MainActor [weak self] in await self?.record(id) }
            return
        }
        do {
            session = try NativeVoiceSession(AVAudioSession.sharedInstance(), recording: false)
            lifecycle.observe { [weak self] signal in
                guard let self, self.generation == id,
                      PlatformAudioLifecyclePolicy.action(for: signal, ownsConfiguration: self.session?.ownsConfiguration == true) == .stop
                else { return }
                self.end(.interrupted)
            }
            if case .speak(let line) = action {
                guard !line.isEmpty, line.utf8.count <= 4096,
                      let voice = AVSpeechSynthesisVoice(language: AIVoiceOut.voiceLanguage(for: line))
                else { end(.unavailable); return }
                let synthesizer = AVSpeechSynthesizer()
                speech = synthesizer
                synthesizer.delegate = self
                let utterance = AVSpeechUtterance(string: line)
                utterance.voice = voice
                synthesizer.speak(utterance)
                task = Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .seconds(5))
                    guard let self, !Task.isCancelled, self.generation == id else { return }
                    self.end(.unavailable)
                }
            } else {
                guard let take else { end(.unavailable); return }
                let output = try AVAudioPlayer(data: take) // native-ok: plays back the author's own clip, not a UI sound (city-play port)
                player = output
                output.delegate = self
                guard output.play() else { end(.unavailable); return }
                receive(.playing)
            }
        } catch { end(.unavailable) }
    }

    private func record(_ id: UUID) async {
        guard generation == id, !Task.isCancelled else { return }
        guard active else { end(.interrupted); return }
        switch AVAudioApplication.shared.recordPermission {
        case .denied: end(.permissionNeeded); return
        case .granted: break
        default:
            // A permission dialog can outlive the sheet or the foreground session.
            // Never start recording from its asynchronous callback.
            let granted = await AVAudioApplication.requestRecordPermission()
            guard generation == id, !Task.isCancelled else { return }
            end(granted ? .authorized : .permissionNeeded)
            return
        }
        do {
            try await capture.record(finished: { [weak self] result in
                guard let self, self.generation == id else { return }
                guard self.active, case .success(let clip) = result else { self.end(.unavailable); return }
                guard clip.durationMS >= 500 else { self.end(.tooShort); return }
                self.take = clip.bytes
                self.end(.recorded(milliseconds: clip.durationMS))
            }, interrupted: { [weak self] in
                guard let self, self.generation == id else { return }
                self.end(.interrupted)
            })
            guard generation == id else { return }
            guard active, !Task.isCancelled else { end(.interrupted); return }
            receive?(.recording)
        } catch {
            guard generation == id else { return }
            end(IMVoiceDevice.microphoneDenied ? .permissionNeeded : .unavailable)
        }
    }

    func finishRecording() {
        guard active else { end(.interrupted); return }
        capture.finish()
    }

    func cancel(erase: Bool) {
        generation = UUID()
        task?.cancel()
        task = nil
        receive = nil
        capture.cancel()
        lifecycle.invalidate()
        speech?.delegate = nil
        speech?.stopSpeaking(at: .immediate)
        speech = nil
        player?.delegate = nil
        player?.stop()
        player = nil
        session?.release()
        session = nil
        if erase { take = nil }
    }

    private func end(_ event: L18TopicVoiceEvent) {
        let callback = receive
        cancel(erase: !active)
        callback?(event)
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) { // native-ok: plays back the author's own clip, not a UI sound (city-play port)
        Task { @MainActor [weak self] in
            guard self?.player === player else { return }
            self?.end(flag ? .stopped : .unavailable)
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) { // native-ok: plays back the author's own clip, not a UI sound (city-play port)
        Task { @MainActor [weak self] in
            guard self?.player === player else { return }
            self?.end(.unavailable)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self, self.speech === synthesizer else { return }
            guard self.active else { self.end(.interrupted); return }
            self.task?.cancel()
            self.receive?(.speaking)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard self?.speech === synthesizer else { return }
            self?.end(.stopped)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard self?.speech === synthesizer else { return }
            self?.end(.interrupted)
        }
    }
}
