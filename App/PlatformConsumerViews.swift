import AVFoundation
import Combine
import SwiftUI

// Scoped to the live story station and its presented games. Other media consumers keep their own policy.
private struct StationAudioKey: EnvironmentKey { static let defaultValue = true }
extension EnvironmentValues {
    var stationAudioEnabled: Bool {
        get { self[StationAudioKey.self] }
        set { self[StationAudioKey.self] = newValue }
    }
}

/// Mount only for source-backed, unlocked topic/chapter audio. Owner creates a fresh model per view identity.
@MainActor struct PlatformAudioConsumerView: View {
    @Bindable var model: PlatformAudioPlayback
    let source: PlatformMediaSource?
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @State private var review = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("platform.audio.title", systemImage: "speaker.wave.2")
            Text(LocalizedStringKey("platform.audio." + String(describing: model.state))).accessibilityIdentifier("platform.audio.state")
            if model.state == .loading { CYSkeleton() }
            CYPillButton(model.state == .playing ? "platform.audio.pause" : "platform.audio.play", style: .secondary) {
                if model.state == .playing || model.state == .paused { model.toggle() } else { review = true }
            }.disabled(model.state == .gated || model.state == .disposed || model.state == .loading)
                .accessibilityIdentifier("platform.audio.toggle")
        }
        .cyRevolutConfirmModal(
            isPresented: $review,
            title: appLocalized("platform.audio.review", locale: locale),
            // Games lead 12-24: no host name in the confirmation (no technical lines on a player page).
            message: nil,
            primaryTitle: appLocalized("platform.audio.allow", locale: locale),
            secondaryTitle: appLocalized("platform.cancel", locale: locale),
            onPrimary: {
                review = false
                model.approveSelectedMedia()
                model.toggle()
            },
            onSecondary: {
                review = false
            }
        )
        .onAppear { model.select(source) }
        .onChange(of: source) { _, next in review = false; model.select(next) }
        .onChange(of: scenePhase) { _, next in if next != .active { review = false; model.suspend() } }
        .onDisappear { review = false; model.dispose() }
    }
}
@MainActor struct PlatformExternalMapButton: View {
    @Bindable var model: PlatformExternalMaps
    let destination: PlatformMapDestination
    /// Account/region scope: changing it clears a pending review and stale operation results.
    let scope: UUID
    @State private var review = false
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            CYPillButton("platform.map.open", style: .secondary) { model.refreshApps(); review = true }.disabled(model.state == .gated || model.state == .opening)
                .accessibilityIdentifier("platform.map.open")
            // P1-21: the driver is live now; the resting state needs no caption, only results do.
            if model.state != .idle {
                Text(LocalizedStringKey("platform.map." + String(describing: model.state))).cyText(.meta)
                    .accessibilityIdentifier("platform.map.state")
            }
            if model.state == .launchFailed || model.state == .copyFailed || model.state == .noCoordinates {
                CYPillButton("platform.map.copy", style: .tertiary) { model.copySelectedAddress() }.accessibilityIdentifier("platform.map.copy")
            }
        }
        .confirmationDialog(PlatformMapApp.reviewTitle(model.apps), isPresented: $review, titleVisibility: .visible) {
            ForEach(model.apps, id: \.self) { app in
                Button(PlatformMapApp.label(app, among: model.apps)) { open(in: app) }
            }
            Button("platform.cancel", role: .cancel) {}
        } message: { Text(verbatim: destination.copyText) }
        .onAppear { model.select(destination) }
        .onChange(of: destination) { _, next in review = false; model.select(next) }
        .onChange(of: scope) { _, _ in review = false; model.select(destination) }
        .onChange(of: scenePhase) { _, next in if next != .active { review = false; model.invalidate() } else { model.select(destination) } }
        .onDisappear { review = false; model.invalidate() }
    }
    private func open(in app: PlatformMapApp) {
        let selected = destination
        Task { await model.openReviewedDestination(selected, in: app) }
    }
}
/// P1-21: one wording for the map-app choice everywhere the review dialog appears.
extension PlatformMapApp {
    var titleKey: LocalizedStringKey {
        switch self {
        case .apple: return "platform.map.app.apple"
        case .amap: return "platform.map.app.amap"
        case .baidu: return "platform.map.app.baidu"
        }
    }
    /// Only Apple Maps installed keeps the old single "Open in Maps" button.
    static func label(_ app: PlatformMapApp, among apps: [PlatformMapApp]) -> LocalizedStringKey {
        apps.count > 1 ? app.titleKey : "platform.map.open"
    }
    static func reviewTitle(_ apps: [PlatformMapApp]) -> LocalizedStringKey {
        apps.count > 1 ? "platform.map.choose" : "platform.map.review"
    }
}

/// Additive host seam: a nil factory keeps application defaults dormant. Re-entry creates a fresh player.
@MainActor struct PlatformAudioHost: View {
    @Environment(\.stationAudioEnabled) private var audioEnabled
    let rawURL: String?
    let scope: UUID
    var makeModel: (@MainActor () -> PlatformAudioPlayback)? = nil
    @State private var model: PlatformAudioPlayback?
    private var source: PlatformMediaSource? {
        guard let rawURL, let url = URL(string: rawURL.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        return PlatformMediaSource(url: url, scope: scope)
    }
    /// games-1223 #5: a stop without sound draws nothing and makes no player.
    private var hasSound: Bool { rawURL?.isEmpty == false }
    var body: some View {
        // The lifecycle sits on one VStack that stays while the label is swapped for the player: on a Group the
        // label's onDisappear disposed the player just made. Each player gets its own view, so a fresh one selects.
        if hasSound && audioEnabled {
            VStack(alignment: .leading, spacing: 0) {
                if let model { PlatformAudioConsumerView(model: model, source: source).id(ObjectIdentifier(model)) }
                // Without a playback driver nothing is drawn: never the dead 音频播放暂不可用 line.
                else if makeModel != nil { Label("platform.audio.gated", systemImage: "speaker.slash") }
            }
            .onAppear { if model == nil { model = makeModel?() } }
            .onChange(of: scope) { _, _ in model?.dispose(); model = makeModel?() }
            .onDisappear { model?.dispose(); model = nil }
        }
    }
}
@MainActor struct PlatformExternalMapHost: View {
    let destination: PlatformMapDestination
    let scope: UUID
    var makeModel: (@MainActor () -> PlatformExternalMaps)? = nil
    @State private var model: PlatformExternalMaps?
    var body: some View {
        // games-1223 #5: on a Group the label's onDisappear invalidated the map model just made; one VStack stays.
        VStack(alignment: .leading, spacing: 0) {
            if let model { PlatformExternalMapButton(model: model, destination: destination, scope: scope).id(ObjectIdentifier(model)) }
            else { Label("platform.map.gated", systemImage: "map") }
        }
        .onAppear { if model == nil { model = makeModel?() } }
        .onChange(of: scope) { _, _ in model?.invalidate(); model = makeModel?() }
        .onDisappear { model?.invalidate() }
    }
}

/// Decision #20: node narration / voice. The player taps play; nothing starts on appear.
@MainActor struct NodeNarrationAVPlayer: View {
    @Environment(\.stationAudioEnabled) private var audioEnabled
    let rawURL: String
    @State private var player: AVPlayer?
    @State private var playing = false
    /// The sound could not load or stopped with an error: the button is back to 播放音频 and 加载失败 shows.
    @State private var failed = false

    /// Only an https address with a host can play; any other address draws no button (a tap would do nothing).
    static func playable(_ raw: String) -> Bool {
        guard let url = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)) else { return false }
        return url.scheme?.lowercased() == "https" && url.host != nil
    }

    var body: some View {
        if audioEnabled && Self.playable(rawURL) {
            VStack(alignment: .leading, spacing: 4) {
                Button(action: toggle) {
                    Label(playing ? "platform.audio.pause" : "platform.audio.play",
                          systemImage: playing ? "pause.fill" : "play.fill")
                }
                .accessibilityIdentifier("play.node.narration")
                if failed {
                    Text("mp.common.loadFailed").cyText(.caption).foregroundStyle(CYColor.dangerText)
                        .accessibilityIdentifier("play.node.narration.failed")
                }
            }
            .onDisappear { stop() }
            .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.didPlayToEndTimeNotification)) { note in
                if let item = note.object as? AVPlayerItem, item === player?.currentItem { playing = false }
            }
            .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.failedToPlayToEndTimeNotification)) { note in
                if let item = note.object as? AVPlayerItem, item === player?.currentItem { fail() }
            }
            // An item that never loads (404, unreadable file) only says so through its status.
            .task(id: player.map(ObjectIdentifier.init)) {
                guard let item = player?.currentItem else { return }
                for await status in item.publisher(for: \.status).values where status == .failed {
                    fail()
                    return
                }
            }
        }
    }

    private func toggle() {
        if playing {
            player?.pause()
            playing = false
            return
        }
        if player == nil {
            guard let url = URL(string: rawURL.trimmingCharacters(in: .whitespacesAndNewlines)),
                  url.scheme?.lowercased() == "https", url.host != nil else { return }
            player = AVPlayer(url: url) // native-ok: media playback
        }
        failed = false
        player?.play() // native-ok: media playback
        playing = player != nil
    }

    /// The next tap starts over with a new item.
    private func fail() {
        player?.pause()
        player = nil
        playing = false
        failed = true
    }

    private func stop() {
        player?.pause()
        player = nil
        playing = false
    }
}

/// Source chapter narration and node guide share ONE player, so selecting one stops the other.
/// Parent supplies a fresh authoritative snapshot projection, never a retained chapter object.
@MainActor struct PlatformChapterAudioHost: View {
    let selection: PlatformChapterAudioSelection?
    let scope: UUID
    var makeModel: (@MainActor () -> PlatformAudioPlayback)? = nil
    @State private var guide = false
    private var selectedURL: String? { guide ? selection?.guideURL : selection?.narrationURL }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // No playback driver: no source picker over two players that cannot play.
            if makeModel != nil, let selection, selection.narrationURL != nil || selection.guideURL != nil {
                Picker("platform.audio.source", selection: $guide) {
                    if selection.narrationURL != nil { Text("platform.audio.narration").tag(false) }
                    if selection.guideURL != nil { Text("platform.audio.guide").tag(true) }
                }.accessibilityIdentifier("platform.audio.source")
                PlatformAudioHost(rawURL: selectedURL, scope: scope, makeModel: makeModel)
            }
        }
        .onAppear { guide = selection?.narrationURL == nil }
        .onChange(of: selection) { _, next in guide = next?.narrationURL == nil }
    }
}
