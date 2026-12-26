import Foundation
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// MP pages/play/utils/sound-prefs.js: 旁白 for the signed-in account on this device. One shared, observable copy so the
/// tools sheet and the story reader agree. Owner decision 57: the app has no background music.
@MainActor @Observable final class PlaySoundSettings {
    static let shared = PlaySoundSettings()
    private(set) var member: String?
    private(set) var voiceOn = true
    @ObservationIgnored private var loaded = false

    /// Rereads when the account changes (MP `_syncSoundPrefs`).
    func sync(member: String?) {
        guard !loaded || member != self.member else { return }
        let prefs = PlaySoundPreferences.read(member: member)
        self.member = member; voiceOn = prefs.voiceOn; loaded = true
    }
    func setVoice(_ on: Bool) {
        voiceOn = on
        PlaySoundPreferences.write(member: member, music: false, on: on)
    }
    var voiceBinding: Binding<Bool> { Binding(get: { self.voiceOn }, set: { self.setVoice($0) }) }
}

/// MP story-narration.js on one dedicated player: each paragraph's `voice` is read once when it comes into view, in
/// display order; while it speaks the chapter music clip is lowered to 0.3 through `ducked`, never paused. Follows 旁白.
/// Leaving the page or going to the background stops it and nothing resumes. A line that cannot play is skipped silently.
@MainActor @Observable final class PlayStoryNarrator {
    private(set) var ducked = false
    private(set) var playback: PlatformAudioPlayback?
    @ObservationIgnored private let makeAudio: @MainActor () -> PlatformAudioPlayback
    @ObservationIgnored private let scope: UUID
    @ObservationIgnored private var queue: PlayStoryNarrationQueue?
    @ObservationIgnored private var pending: [(order: Int, voice: ChapterStoryVoice)] = []
    @ObservationIgnored private var flushScheduled = false

    init(on: Bool, scope: UUID, makeAudio: @escaping @MainActor () -> PlatformAudioPlayback) {
        self.scope = scope; self.makeAudio = makeAudio
        queue = PlayStoryNarrationQueue(on: on, start: { [weak self] in self?.start($0) },
                                        halt: { [weak self] in self?.playback?.suspend() },
                                        duck: { [weak self] in self?.ducked = $0 },
                                        pausePlayer: { [weak self] in
                                            if self?.playback?.state == .playing { self?.playback?.toggle() } else { self?.playback?.suspend() }
                                        },
                                        resumePlayer: { [weak self] item in
                                            guard let self else { return false }
                                            if let player = self.playback, player.state == .paused,
                                               player.source?.url.absoluteString == item.url { player.toggle(); return true }
                                            self.start(item); return true
                                        })
    }

    var playbackState: PlatformAudioState? { playback?.state }
    var speakingKey: String? { queue?.current?.key }

    /// A paragraph with a voice came into view; nearby reveals in the same pass are read in display order.
    func reveal(_ voice: ChapterStoryVoice, order: Int) {
        pending.append((order, voice))
        guard !flushScheduled else { return }
        flushScheduled = true
        Task { @MainActor [weak self] in
            await Task.yield()
            guard let self else { return }
            self.flushScheduled = false
            let batch = self.pending.sorted { $0.order < $1.order }.map(\.voice)
            self.pending = []
            self.queue?.reveal(batch)
        }
    }
    /// The player reported the end (or a failure) of the current line.
    func playbackChanged(_ state: PlatformAudioState?) {
        if state == .ended || state == .failed { queue?.finished() }
    }
    func setOn(_ on: Bool) { queue?.setOn(on) }
    func stop() { pending = []; queue?.stop() }
    /// MP wave2: background pauses and keeps the line and queue; `resume()` continues them.
    @ObservationIgnored private var pausedAt: Date?
    func pause() { pending = []; pausedAt = Date(); queue?.pause() }
    /// MP index.js:889-893: only after a short hide (< 60 s) and while the flow is uncovered.
    func resume(covered: Bool) {
        guard let paused = pausedAt else { return }   // never paused (e.g. a brief inactive phase): nothing to do
        pausedAt = nil
        guard !covered, Date().timeIntervalSince(paused) < 60 else { queue?.stop(); return }
        queue?.resume()
    }
    func dispose() { stop(); playback?.dispose(); playback = nil }

    private func start(_ item: ChapterStoryVoice) {
        guard let url = URL(string: item.url) else { queue?.finished(); return }
        let player = playback ?? makeAudio()
        playback = player
        player.select(PlatformMediaSource(url: url, scope: scope))
        player.approveSelectedMedia()
        player.toggle()
        if player.state == .gated || player.state == .failed { queue?.finished() }
    }
}
