import AVFoundation
import SwiftUI
import CheinDesign

extension RadioSound {
    static func finale(for run: RadioRun) -> Self? {
        guard run.isValid, run.scene == 9, run.resolved,
              let name = run.ambience, let background = Ambience(rawValue: name),
              let cue = run.cue, let ending = run.ending else { return nil }
        return .ending(background, cue.branch == .voice ? .paper : .relay,
                       ending == .broadcast ? .broadcast : .letter)
    }

    var caption: String {
        switch self {
        case .ambience(let sound):
            switch sound {
            case .wind: return "风穿过树叶，轻响一阵高一阵低。"
            case .rain: return "细密的雨点里，偶尔夹着清脆的敲击。"
            case .traffic: return "两阵引擎声先后靠近，又慢慢远去。"
            }
        case .monitor:
            return "指针越靠近亮区，电流声越轻，报时声越清楚。"
        case .ending(let ambience, let lead, let finish):
            let detail = lead == .paper ? "纸套窸窣" : "开关轻响"
            let close = finish == .broadcast ? "三声报时" : "落笔、封信"
            return "\(ambience.rawValue) · \(detail) · \(close)"
        }
    }

    var playTitle: String {
        switch self {
        case .ambience: "试听环境声"
        case .monitor: "试听滤波"
        case .ending: "回听十七秒"
        }
    }
}

@MainActor struct RadioSoundEnding: View {
    let run: RadioRun

    var body: some View {
        if let sound = RadioSound.finale(for: run) {
            RadioSoundControl(sound: sound)
                .id(sound.caption)
        }
    }
}

@MainActor struct RadioSoundControl: View {
    let sound: RadioSound
    var position: () -> Double = { 0 }
    @Environment(\.scenePhase) private var phase
    @StateObject private var playback = RadioSoundPlayback()

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Button {
                if playback.listening { playback.stop() }
                else if phase == .active { playback.start(sound, position: position) }
            } label: {
                Label(playback.listening ? "停止播放" : sound.playTitle,
                      systemImage: playback.listening ? "stop.fill" : "speaker.wave.2.fill")
            }
            .buttonStyle(.cheinSecondary)
            .accessibilityIdentifier(sound == .monitor ? "radio.filter.listen" : "radio.sound.replay")
            Text(verbatim: playback.failed ? "声音暂不可用。\(sound.caption)" : sound.caption)
                .font(.footnote).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onChange(of: phase) { _, new in if new != .active { playback.stop() } }
        .onDisappear { playback.stop() }
    }
}

@MainActor private final class RadioSoundPlayback: ObservableObject {
    @Published private(set) var listening = false
    @Published private(set) var failed = false
    private let lifecycle = NativeAudioLifecycleObservation(notifications: .default)
    private var task: Task<Void, Never>?
    private var engine: AVAudioEngine?
    private var generation = 0

    func start(_ sound: RadioSound, position: @escaping () -> Double) {
        guard !listening else { return }
        listening = true
        failed = false
        generation += 1
        let token = generation
        lifecycle.observe { [weak self] signal in
            let owns = AVAudioSession.sharedInstance().category == .ambient
            if PlatformAudioLifecyclePolicy.action(for: signal, ownsConfiguration: owns) == .stop {
                self?.stop()
            }
        }
        task = Task { [weak self] in
            let samples = await Task.detached(priority: .userInitiated) { sound.render() }.value
            guard !Task.isCancelled, let self, generation == token else { return }
            do {
                let filter = try play(samples, monitor: sound == .monitor, token: token)
                if let filter {
                    // Read the rendered SpriteKit cursor or the untimed stepper. The sound
                    // path never infers an answer or advances the station.
                    while !Task.isCancelled {
                        filter.frequency = RadioSound.cutoff(at: position(), band: RadioFilterRound.band)
                        try await Task.sleep(for: .milliseconds(40))
                    }
                }
            } catch {
                guard generation == token else { return }
                stop()
                failed = true
            }
        }
    }

    private func play(_ samples: [Float], monitor: Bool, token: Int) throws -> AVAudioUnitEQFilterParameters? {
        guard let buffer = RadioSound.buffer(samples) else { throw CocoaError(.fileReadCorruptFile) }
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.ambient, mode: .default)
        try session.setActive(true)
        let graph = AVAudioEngine()
        engine = graph
        let source = AVAudioPlayerNode()
        graph.attach(source)
        source.volume = monitor ? 0.34 : 0.74
        var filter: AVAudioUnitEQFilterParameters?
        if monitor {
            filter = RadioSound.attachReceiver(to: graph, source: source, format: buffer.format)
            source.scheduleBuffer(buffer, at: nil, options: .loops)
        } else {
            graph.connect(source, to: graph.mainMixerNode, format: buffer.format)
            source.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.generation == token else { return }
                    self.stop()
                }
            }
        }
        try graph.start()
        source.play()
        return filter
    }

    func stop() {
        generation += 1
        task?.cancel()
        task = nil
        lifecycle.invalidate()
        if let engine {
            engine.stop()
            self.engine = nil
            let session = AVAudioSession.sharedInstance()
            if session.category == .ambient {
                try? session.setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
        listening = false
    }
}
