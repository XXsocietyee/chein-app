import AVFoundation
import SRStory
import CheinDesign
import Combine
import SwiftUI
#if os(iOS)
import MediaPlayer
import UIKit
#endif

// ui-1 play-story, phone A2 (design/ui1-1222 `ui1-play/index.html` · 这一章的旁白).
// The chapter's own recording (`audioUrl`). The bar exists only when the chapter has a URL. It starts only when the
// player taps (owner: never autoplay, no background music). AVPlayer, `.playback` + `.spokenAudio`; an interruption
// pauses and never resumes by itself; lock screen play / pause / position; speeds 1×, 1.25×, 1.5×; it stops when the
// chapter closes; one player at a time. No sentence highlighting: the server sends no sentence times.
// No background audio mode is added to Info.plist (listed in the PR under "Needs a decision").

/// One chapter recording as the page needs it. Only an https URL is kept; anything else means "no bar".
public struct L19ChapterNarration: Sendable, Equatable, Identifiable {
    public let id: Int
    public let title: String
    public let url: URL
    /// The recording's length when the server sends it (seconds); nil until the file itself tells it.
    public let seconds: Double?
    public let followsStoryAudio: Bool

    public init?(id: Int, title: String, rawURL: String?, seconds: Double? = nil, followsStoryAudio: Bool = true) {
        guard let raw = rawURL?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty,
              let url = URL(string: raw), url.scheme?.lowercased() == "https", url.host?.isEmpty == false else { return nil }
        self.id = id
        self.title = title
        self.url = url
        self.followsStoryAudio = followsStoryAudio
        self.seconds = seconds.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
    }
}

/// The one narration player of the app. A new chapter's `play` stops the previous one first.
@MainActor final class L19NarrationPlayer: ObservableObject {
    static let rates: [Float] = [1, 1.25, 1.5]
    /// One player at a time.
    private static weak var current: L19NarrationPlayer?
    /// ui-1 play-chapter: a narration is playing now (a chapter never opens by itself over it).
    static var anyPlaying: Bool { current?.playing == true }

    @Published private(set) var playing = false
    @Published private(set) var position: Double = 0
    @Published private(set) var duration: Double?
    @Published private(set) var rate: Float = 1
    @Published private(set) var failed = false
    /// The player tapped play and the sound is not there yet (slow or no network).
    @Published private(set) var waiting = false
    /// The best length known so far: the server's, else the one the file told (`loadLength`, a tick). A dropped
    /// player (stop, a failed start) falls back to it, so the bar keeps its length and position line.
    private var knownLength: Double?

    let narration: L19ChapterNarration
    private var player: AVPlayer?
    private var timeObserver: Any?
    /// Observers of the current item; dropped with it.
    private var itemObservers: [NSObjectProtocol] = []
    private var statusObservation: NSKeyValueObservation?
    private var waitingObservation: NSKeyValueObservation?
    /// The audio session interruption observer and the lock screen commands; kept until `stop`.
    private var sessionObservers: [NSObjectProtocol] = []
    private var commandTargets: [Any] = []

    init(narration: L19ChapterNarration) {
        self.narration = narration
        knownLength = narration.seconds
        duration = knownLength
    }

    /// Reads the recording's length from the file without playing it, so the bar shows the length and the position
    /// line as soon as the page opens (before, both waited for the first tap on play). Nothing is played or kept.
    func loadLength() async {
        guard duration == nil else { return }
        let asset = AVURLAsset(url: narration.url)
        guard let time = try? await asset.load(.duration) else { return }
        if duration == nil { recordLength(time.seconds) }
    }

    /// Takes a length the file told, when it is usable; it stays known after the player is dropped.
    func recordLength(_ seconds: Double) {
        guard seconds.isFinite, seconds > 0 else { return }
        knownLength = seconds
        duration = seconds
    }

    func toggle() { playing ? pause() : play() }

    func play() {
        guard !narration.followsStoryAudio || UserDefaults.standard.object(forKey: StoryWalkingVoice.preference) as? Bool != false else { return }
        if Self.current !== self { Self.current?.stop() }
        Self.current = self
        // A failed item never plays again: start over with a new one. `failed` also covers an item that failed while
        // playing (FailedToPlayToEndTime), whose status can still read .readyToPlay.
        let wasFailed = failed
        failed = false
        activateSession()
        if wasFailed || player?.currentItem?.status == .failed {
            // A recording that broke off goes on where it stopped.
            let place = position
            discardPlayer()
            position = place
        }
        installSessionObservers()
        let fresh = self.player == nil
        let player = self.player ?? makePlayer()
        // The position line can be moved before the first play, and a new item takes over a failed one's place.
        if fresh, position > 0 {
            player.seek(to: CMTime(seconds: position, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        }
        player.playImmediately(atRate: rate)
        playing = true
        readWaiting()
        publishNowPlaying()
    }

    func pause() {
        player?.pause()
        playing = false
        waiting = false
        publishNowPlaying()
    }

    func seek(to seconds: Double) {
        let target = max(0, min(seconds, duration ?? seconds))
        position = target
        player?.seek(to: CMTime(seconds: target, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        publishNowPlaying()
    }

    func cycleRate() {
        let index = Self.rates.firstIndex(of: rate) ?? 0
        rate = Self.rates[(index + 1) % Self.rates.count]
        if playing { player?.rate = rate }
        publishNowPlaying()
    }

    /// The chapter closed: release everything, the lock screen controls included.
    func stop() {
        discardPlayer()
        playing = false
        position = 0
        sessionObservers.forEach(NotificationCenter.default.removeObserver)
        sessionObservers.removeAll()
        removeRemoteCommands()
        #if os(iOS)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
        if Self.current === self { Self.current = nil }
    }

    private func makePlayer() -> AVPlayer {
        let item = AVPlayerItem(url: narration.url)
        let player = AVPlayer(playerItem: item)
        self.player = player
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main) { [weak self] time in
            Task { @MainActor in self?.tick(time, item: item) }
        }
        let center = NotificationCenter.default
        itemObservers.append(center.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.playing = false
                self?.seek(to: 0)
            }
        })
        itemObservers.append(center.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.fail() }
        })
        // An item that never loads (404, unreadable file) only reports through its status.
        statusObservation = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            guard item.status == .failed else { return }
            Task { @MainActor in self?.fail() }
        }
        waitingObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.readWaiting() }
        }
        return player
    }

    private func readWaiting() {
        waiting = playing && player?.timeControlStatus == .waitingToPlayAtSpecifiedRate
    }

    private func fail() {
        failed = true
        playing = false
        waiting = false
        player?.pause()
        publishNowPlaying()
    }

    /// Drops the player and its item (and their observers); the next `play` builds a new item.
    private func discardPlayer() {
        player?.pause()
        if let timeObserver { player?.removeTimeObserver(timeObserver) }
        timeObserver = nil
        statusObservation?.invalidate()
        statusObservation = nil
        waitingObservation?.invalidate()
        waitingObservation = nil
        waiting = false
        itemObservers.forEach(NotificationCenter.default.removeObserver)
        itemObservers.removeAll()
        player = nil
        duration = knownLength
        position = 0
    }

    private func installSessionObservers() {
        guard sessionObservers.isEmpty else { return }
        #if os(iOS)
        // An interruption (a call, another app) pauses. We never resume by ourselves, even with `.shouldResume`.
        sessionObservers.append(NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let began = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.began.rawValue
            guard began else { return }
            Task { @MainActor in self?.pause() }
        })
        #endif
        if commandTargets.isEmpty { installRemoteCommands() }
    }

    private func tick(_ time: CMTime, item: AVPlayerItem) {
        // A tick queued before `stop()` / a new item must not put the chapter back on the lock screen.
        guard player?.currentItem === item else { return }
        let seconds = time.seconds
        if seconds.isFinite { position = seconds }
        let total = item.duration.seconds
        if total.isFinite, total > 0, duration != total {
            recordLength(total)
            publishNowPlaying()
        }
        if playing, player?.rate == 0, player?.timeControlStatus == .paused { playing = false }
    }

    private func activateSession() {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio)
        try? session.setActive(true)
        #endif
    }

    private func installRemoteCommands() {
        #if os(iOS)
        let center = MPRemoteCommandCenter.shared()
        commandTargets.append(center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.play() }
            return .success
        })
        commandTargets.append(center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        })
        commandTargets.append(center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggle() }
            return .success
        })
        commandTargets.append(center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let target = event.positionTime
            Task { @MainActor in self?.seek(to: target) }
            return .success
        })
        #endif
    }

    private func removeRemoteCommands() {
        #if os(iOS)
        let center = MPRemoteCommandCenter.shared()
        for target in commandTargets {
            center.playCommand.removeTarget(target)
            center.pauseCommand.removeTarget(target)
            center.togglePlayPauseCommand.removeTarget(target)
            center.changePlaybackPositionCommand.removeTarget(target)
        }
        #endif
        commandTargets.removeAll()
    }

    private func publishNowPlaying() {
        #if os(iOS)
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: narration.title,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: position,
            MPNowPlayingInfoPropertyPlaybackRate: playing ? Double(rate) : 0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
        ]
        if let duration { info[MPMediaItemPropertyPlaybackDuration] = duration }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        #endif
    }
}

/// The bar at the bottom of a chapter (phone A2 `.nar`): play / pause, 听这一章 + time, a position slider, speed.
/// Draw it only when the chapter has a narration; the caller passes nil otherwise and nothing is drawn.
struct L19NarrationBar: View {
    let narration: L19ChapterNarration
    @AppStorage(StoryWalkingVoice.preference) private var audioEnabled = true
    @StateObject private var player: L19NarrationPlayer
    @Environment(\.cheinLang) private var lang
    @State private var scrub: Double?
    /// The accessibility text sizes: two rows (play, title, speed; then the slider and the time) on a rounded card.
    @Environment(\.dynamicTypeSize) private var typeSize

    init(narration: L19ChapterNarration) {
        self.narration = narration
        _player = StateObject(wrappedValue: L19NarrationPlayer(narration: narration))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
        HStack(spacing: 12) {
            Button(action: player.toggle) {
                symbol
                    .frame(width: 48, height: 48)
                    .background(CheinColor.primaryFill, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(narration.followsStoryAudio && !audioEnabled)
            .accessibilityLabel(player.playing ? L19NarrationCopy.pause.text(lang) : L19NarrationCopy.play.text(lang))
            .accessibilityValue(player.waiting ? L19NarrationCopy.loading.text(lang) : "")
            .cheinHaptic(.selection, trigger: player.playing)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    L19Text(text: L19NarrationCopy.listen.text(lang), style: .subhead, weight: .semibold)
                    Spacer(minLength: 8)
                    if !twoRows { time }
                }
                if !twoRows {
                    slider
                    failure
                }
            }
            Button(action: player.cycleRate) {
                Text(Self.rateText(player.rate))
                    .font(.chein(.subhead, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L19NarrationCopy.speed.text(lang))
            .accessibilityValue(Self.rateText(player.rate))
        }
        if twoRows {
            HStack(spacing: 12) {
                slider
                time
            }
            failure
        }
        }
        .padding(.leading, 9)
        .padding(.trailing, 16)
        .padding(.vertical, 9)
        .background(CheinColor.raised, in: twoRows ? AnyShape(CheinRadius.continuous(CheinRadius.card)) : AnyShape(Capsule()))
        .padding(.horizontal, 12)
        .task { await player.loadLength() }
        .onChange(of: audioEnabled, initial: true) { _, on in if narration.followsStoryAudio, !on { player.pause() } }
        .onDisappear { player.stop() }
        .onChange(of: player.failed) { _, failed in
            if failed { AccessibilityNotification.Announcement(L19NarrationCopy.failed.text(lang)).post() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("play.story.narration")
    }

    private var twoRows: Bool { typeSize.isAccessibilitySize }

    /// The spinner stands in while the sound is on its way; a tap still pauses. The round button keeps its 48 pt, so
    /// the symbol stops growing before it would reach over the edge.
    @ViewBuilder
    private var symbol: some View {
        if player.waiting {
            ProgressView().tint(CheinColor.primaryText)
        } else {
            Image(systemName: player.playing ? "pause.fill" : "play.fill")
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
    }

    private var time: some View {
        Text(timeText)
            .font(.chein(.caption))
            .monospacedDigit()
            .foregroundStyle(CheinColor.textSecondary)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var slider: some View {
        if let duration = player.duration {
            Slider(value: Binding(get: { scrub ?? player.position }, set: { scrub = $0 }), in: 0...duration) { editing in
                if !editing, let value = scrub {
                    player.seek(to: value)
                    scrub = nil
                }
            }
            .tint(CheinColor.textPrimary)
            .accessibilityLabel(L19NarrationCopy.position.text(lang))
            .accessibilityValue("\(Self.clock(player.position)) / \(Self.clock(duration))")
        }
    }

    @ViewBuilder
    private var failure: some View {
        if player.failed {
            L19Text(text: L19NarrationCopy.failed.text(lang), style: .caption, color: CheinColor.destructive)
        }
    }

    private var timeText: String {
        guard let duration = player.duration else { return "" }
        return player.position > 0 ? "\(Self.clock(player.position)) / \(Self.clock(duration))" : Self.clock(duration)
    }

    static func clock(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        return "\(total / 60):" + String(format: "%02d", total % 60)
    }

    static func rateText(_ rate: Float) -> String {
        rate == 1 ? "1×" : (rate == 1.5 ? "1.5×" : "1.25×")
    }
}

enum L19NarrationCopy {
    static let listen = CheinCopy(zh: "听这一章", en: "Listen to this chapter")
    static let play = CheinCopy(zh: "播放旁白", en: "Play narration")
    static let pause = CheinCopy(zh: "暂停旁白", en: "Pause narration")
    static let speed = CheinCopy(zh: "播放速度", en: "Playback speed")
    static let position = CheinCopy(zh: "播放位置", en: "Position")
    static let loading = CheinCopy(zh: "正在加载", en: "Loading")
    static let failed = CheinCopy(zh: "录音暂时无法播放", en: "Recording unavailable")
}
