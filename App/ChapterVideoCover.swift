import AVFoundation
import AVKit
import Combine
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// VIDEO-r11-1: one chapter video to show (MP `pages/play/chapter-video.js` F06). Both the film and the poster are
/// required, as on the MP (`!chapter.videoUrl || !chapter.videoPosterUrl` → no video).
struct ChapterVideoItem: Identifiable, Equatable {
    let id: String
    let video: URL
    let poster: URL
    /// Approved author-media hosts only; http upgrades to https (MP `secureOwnMedia`).
    static func make(chapterID: Int, video: String?, poster: String?, approvedHosts: Set<String>) -> ChapterVideoItem? {
        guard let video = PlayBackgroundMusic.playableURL(video, approvedHosts: approvedHosts),
              let poster = PlayBackgroundMusic.playableURL(poster, approvedHosts: approvedHosts) else { return nil }
        var file = URLComponents(url: video, resolvingAgainstBaseURL: false); file?.query = nil
        return ChapterVideoItem(id: "\(chapterID)|\(file?.url?.absoluteString ?? video.absoluteString)", video: video, poster: poster)
    }
}

/// Once per chapter video per app run (MP `_seenChapterVideos`).
@MainActor enum ChapterVideoSeen {
    private static var seen = Set<String>()
    static func claim(_ id: String) -> Bool { seen.insert(id).inserted }
}

/// The movie may continue silently after audio focus is lost. Only the sound button can unmute it.
struct ChapterVideoAudioState {
    var muted = true
    private(set) var interrupted = false

    mutating func receive(_ signal: PlatformAudioLifecycleSignal) {
        switch signal {
        case .interruptionBegan: interrupted = true
        case .interruptionEnded(let shouldResume):
            guard interrupted else { return }
            interrupted = false
            if !shouldResume { muted = true }
        case .routeOldDeviceUnavailable, .routeOther, .unknown: muted = true
        case .enteredBackground, .mediaServicesReset:
            interrupted = false
            muted = true
        case .routeNewDeviceAvailable, .routeCategoryChange: break
        }
    }
}

/// Full-screen muted autoplay with 跳过 and 开声音 / 关声音. Closes on end, on a playback error, or when the film is
/// not ready 5 s after opening (MP `_armChapterVideoTimeout`). Muted playback leaves music and narration alone; sound on
/// ducks the play music until the film closes.
@MainActor struct ChapterVideoCover: View {
    let item: ChapterVideoItem
    let onClose: () -> Void
    @State private var player: AVPlayer?
    @State private var audio = ChapterVideoAudioState()
    @State private var duckSource = "chapterVideo." + UUID().uuidString
    @State private var lifecycle = NativeAudioLifecycleObservation(notifications: .default)
    @State private var ready = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let player {
                ChapterVideoSurface(player: player).ignoresSafeArea()
            }
            if !ready {
                CYAsyncImage(url: item.poster) { image in
                    image.resizable().scaledToFit()
                } placeholder: { ProgressView().tint(CYDS.Tone.onMedia) }
                .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .topTrailing) {
            Button("chapterVideo.skip", action: close)
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .padding()
                .accessibilityIdentifier("chapterVideo.skip")
        }
        .overlay(alignment: .bottomTrailing) {
            Button(audio.muted ? LocalizedStringKey("chapterVideo.soundOn") : LocalizedStringKey("chapterVideo.soundOff"),
                   systemImage: audio.muted ? "speaker.slash" : "speaker.wave.2") {
                audio.muted.toggle()
                syncSound()
            }
            .buttonStyle(.cyGlassIcon)
            .padding()
            .accessibilityIdentifier("chapterVideo.sound")
        }
        .onAppear(perform: start)
        .onDisappear(perform: releasePlayer)
        .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.didPlayToEndTimeNotification)) { note in
            if let item = note.object as? AVPlayerItem, item === player?.currentItem { close() }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.failedToPlayToEndTimeNotification)) { note in
            if let item = note.object as? AVPlayerItem, item === player?.currentItem { close() }
        }
        .task(id: scenePhase == .active && !audio.interrupted) {
            guard scenePhase == .active, !audio.interrupted else {
                player?.pause()
                PlayBackgroundMusic.shared.duck(duckSource, false)
                return
            }
            syncSound()
            player?.play()
            // Poll readiness briefly; give up after 5 s like the MP.
            for _ in 0..<50 {
                try? await Task.sleep(nanoseconds: 100_000_000)
                if Task.isCancelled { return }
                if player?.currentItem?.status == .readyToPlay { ready = true; break }
                if player?.currentItem?.status == .failed { close(); return }
            }
            guard ready else { close(); return }
            // A stream may stall after the item becomes playable.
            var stalled = 0
            while let player, !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                stalled = player.timeControlStatus == .waitingToPlayAtSpecifiedRate ? stalled + 1 : 0
                if stalled >= 8 || player.currentItem?.status == .failed { close(); return }
            }
        }
    }

    private func syncSound() {
        player?.isMuted = audio.muted
        PlayBackgroundMusic.shared.duck(duckSource, player != nil && !audio.muted && !audio.interrupted && scenePhase == .active)
    }

    private func start() {
        guard player == nil else { return }
        let next = AVPlayer(url: item.video)
        player = next
        syncSound()
        lifecycle.observe { signal in
            guard player === next else { return }
            if signal == .mediaServicesReset { close(); return }
            audio.receive(signal)
            if audio.interrupted { next.pause() }
            syncSound()
            if signal == .routeOldDeviceUnavailable, !audio.interrupted, scenePhase == .active { next.play() }
        }
        if scenePhase == .active { next.play() }
    }

    private func releasePlayer() {
        lifecycle.invalidate()
        audio = ChapterVideoAudioState()
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        player = nil
        ready = false
        PlayBackgroundMusic.shared.duck(duckSource, false)
    }

    private func close() {
        guard player != nil else { return }
        releasePlayer()
        onClose()
    }
}

/// A film without playback controls (the MP `<video controls=false>`).
private struct ChapterVideoSurface: UIViewControllerRepresentable {
    let player: AVPlayer
    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = false
        controller.videoGravity = .resizeAspect
        return controller
    }
    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {
        if controller.player !== player { controller.player = player }
    }
}
