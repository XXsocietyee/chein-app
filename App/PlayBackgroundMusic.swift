import AVFoundation
import Foundation
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// PLAY-r11-1: theme and station background music (MP `pages/play/index.js:42-43` volumes, `_startThemeBgm` :4119-4128,
/// `_syncStationBgm` :4175-4192, `_duckBgm` :4092-4098). One page-wide channel: the theme track loops at 0.25 and a station
/// track that differs (same file = same URL without the query) pauses it and loops at 0.35. Narration ducks both.
/// Follows `PlatformBGMPreference`; the player never reads or writes any game fact. Only author media on the run's
/// approved artwork hosts plays (MP `secureOwnMedia`: own media only).
@MainActor final class PlayBackgroundMusic {
    static let shared = PlayBackgroundMusic()
    private static let volume = (theme: Float(0.25), station: Float(0.35))
    private static let ducked = (theme: Float(0.1), station: Float(0.14))

    private var themeURL: URL?
    private var themePlayer: AVQueuePlayer?
    private var themeLooper: AVPlayerLooper?
    private var stationURL: URL?
    private var stationPlayer: AVQueuePlayer?
    private var stationLooper: AVPlayerLooper?
    private var duckSources = Set<String>()
    /// The play page that started the music; a released older page cannot stop a newer one.
    private var owner: UUID?

    func release(owner value: UUID) {
        guard owner == value else { return }
        owner = nil
        stopAll()
    }

    /// MP `secureOwnMedia`: author media upgrades to https; anything else is not played.
    nonisolated static func playableURL(_ raw: String?, approvedHosts: Set<String>) -> URL? {
        guard var text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        if text.lowercased().hasPrefix("http://") { text = "https://" + text.dropFirst("http://".count) }
        guard let url = URL(string: text), url.scheme?.lowercased() == "https", url.host?.isEmpty == false,
              url.user == nil, url.password == nil,
              let host = url.host?.lowercased(), approvedHosts.contains(host) else { return nil }
        return url
    }
    /// MP `sameFile`: compare without the signed query.
    nonisolated static func sameFile(_ a: URL?, _ b: URL?) -> Bool {
        guard let a, let b, var ca = URLComponents(url: a, resolvingAgainstBaseURL: false),
              var cb = URLComponents(url: b, resolvingAgainstBaseURL: false) else { return false }
        ca.query = nil; cb.query = nil; ca.fragment = nil; cb.fragment = nil
        return ca.url == cb.url
    }

    private var isDucked: Bool { !duckSources.isEmpty }

    private func makeLoop(_ url: URL, volume: Float) -> (AVQueuePlayer, AVPlayerLooper) {
        let item = AVPlayerItem(url: url)
        let player = AVQueuePlayer()
        let looper = AVPlayerLooper(player: player, templateItem: item)
        player.volume = volume
        return (player, looper)
    }

    /// Started once the run is open and the preference is on (MP starts on 开始游戏 / 撕卡包).
    func startTheme(rawURL: String?, enabled: Bool, approvedHosts: Set<String>, owner value: UUID) {
        owner = value
        guard enabled, let url = Self.playableURL(rawURL, approvedHosts: approvedHosts) else { stopAll(); return }
        if themePlayer != nil, Self.sameFile(themeURL, url) {
            if stationPlayer == nil { themePlayer?.play() }
            return
        }
        stopTheme()
        let (player, looper) = makeLoop(url, volume: isDucked ? Self.ducked.theme : Self.volume.theme)
        themeURL = url; themePlayer = player; themeLooper = looper
        if stationPlayer == nil { player.play() }
    }

    /// Station `playKit.backgroundMusic` (`{audioUrl, loop}`). The same file as the theme keeps the theme going.
    func syncStation(rawURL: String?, loop: Bool, enabled: Bool, approvedHosts: Set<String>) {
        guard enabled, let url = Self.playableURL(rawURL, approvedHosts: approvedHosts) else { stopStation(); return }
        if Self.sameFile(url, themeURL) { stopStation(); themePlayer?.play(); return }
        if stationPlayer != nil, Self.sameFile(stationURL, url) { return }
        stopStation()
        themePlayer?.pause()
        let volume = isDucked ? Self.ducked.station : Self.volume.station
        if loop {
            let (player, looper) = makeLoop(url, volume: volume)
            stationPlayer = player; stationLooper = looper
        } else {
            let player = AVQueuePlayer(items: [AVPlayerItem(url: url)])
            player.volume = volume
            stationPlayer = player
        }
        stationURL = url
        stationPlayer?.play()
    }

    /// A phone call or the background pauses the players and nothing starts them again by itself.
    func resume(owner value: UUID) {
        guard owner == value else { return }
        (stationPlayer ?? themePlayer)?.play()
    }

    func stopStation() {
        guard stationPlayer != nil else { return }
        stationPlayer?.pause(); stationLooper?.disableLooping()
        stationPlayer = nil; stationLooper = nil; stationURL = nil
        themePlayer?.play()
    }

    private func stopTheme() {
        themePlayer?.pause(); themeLooper?.disableLooping()
        themePlayer = nil; themeLooper = nil; themeURL = nil
    }

    func stopAll() {
        stationPlayer?.pause(); stationLooper?.disableLooping()
        stationPlayer = nil; stationLooper = nil; stationURL = nil
        stopTheme()
    }

    /// Counted by source so two alternating narrations do not lift the music early (MP `_duckBgm`).
    func duck(_ source: String, _ on: Bool) {
        if on { duckSources.insert(source) } else { duckSources.remove(source) }
        themePlayer?.volume = isDucked ? Self.ducked.theme : Self.volume.theme
        stationPlayer?.volume = isDucked ? Self.ducked.station : Self.volume.station
    }
}

/// Ties the music to the play page's lifetime (not to `onDisappear`, which also fires when a station is pushed).
@MainActor final class PlayBackgroundMusicLifetime: ObservableObject {
    let id = UUID()
    deinit {
        let id = id
        Task { @MainActor in PlayBackgroundMusic.shared.release(owner: id) }
    }
}

/// MP pages/play/utils/sound-prefs.js: the two play sound switches (旁白 / 背景音乐) for the signed-in account on this
/// device. One shared, observable copy so the tools sheet, the theme music and the story reader agree.
@MainActor @Observable final class PlaySoundSettings {
    static let shared = PlaySoundSettings()
    private(set) var member: String?
    private(set) var voiceOn = true
    private(set) var musicOn = true
    @ObservationIgnored private var loaded = false

    /// Rereads when the account changes (MP `_syncSoundPrefs`).
    func sync(member: String?) {
        guard !loaded || member != self.member else { return }
        let prefs = PlaySoundPreferences.read(member: member)
        self.member = member; voiceOn = prefs.voiceOn; musicOn = prefs.musicOn; loaded = true
    }
    func setVoice(_ on: Bool) {
        voiceOn = on
        PlaySoundPreferences.write(member: member, music: false, on: on)
    }
    func setMusic(_ on: Bool) {
        musicOn = on
        PlaySoundPreferences.write(member: member, music: true, on: on)
        if !on { PlayBackgroundMusic.shared.stopAll() }
    }
    var voiceBinding: Binding<Bool> { Binding(get: { self.voiceOn }, set: { self.setVoice($0) }) }
    var musicBinding: Binding<Bool> { Binding(get: { self.musicOn }, set: { self.setMusic($0) }) }
}

/// MP story-narration.js on one dedicated player: each paragraph's `voice` is read once when it comes into view, in
/// display order; while it speaks the music is lowered (theme 0.1 / station 0.14 via `PlayBackgroundMusic.duck`, the
/// chapter music clip to 0.3 through `ducked`), never paused. Follows 旁白. Leaving the page or going to the background
/// stops it and nothing resumes. A line that cannot play is skipped silently.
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
                                        duck: { [weak self] in self?.setDucked($0) },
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
    private func setDucked(_ on: Bool) {
        ducked = on
        PlayBackgroundMusic.shared.duck("storyVoice", on)
    }
}
