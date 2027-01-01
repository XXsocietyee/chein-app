import AVFoundation
import CheinDesign
import SRStory
import SwiftUI

public struct StoryAudioSwitch: View {
    @AppStorage(StoryWalkingVoice.preference) private var enabled = true
    @Environment(\.cheinLang) private var lang

    public init() {}
    public var body: some View {
        Toggle(lang == .en ? "Audio" : "音频", isOn: $enabled)
            .font(.body).frame(minHeight: 44)
            .sensoryFeedback(.selection, trigger: enabled)
            .accessibilityIdentifier("story.audio")
    }
}

struct StoryWalkingVoiceView: View {
    let hit: StoryWalkingVoice?, people: [StoryToolsPerson]
    @AppStorage(StoryWalkingVoice.preference) private var enabled = true
    @Environment(\.scenePhase) private var phase
    @Environment(\.storySkin) private var skin
    @State private var player: AVPlayer?
    @State private var showing = false
    @State private var last: String?

    var body: some View {
        VStack {
            if showing, let hit, !hit.text.isEmpty {
                let name = hit.name(in: people)
                VStack(alignment: .leading, spacing: 4) {
                    if !name.isEmpty { Text(verbatim: name).font(.headline) }
                    Text(verbatim: hit.text).font(.body)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding().foregroundStyle(skin.ink).background(skin.ground)
                .accessibilityElement(children: .combine)
                .transition(.opacity)
            }
        }
        .allowsHitTesting(false)
        .task(id: hit?.occurrence) {
            stop()
            guard let hit, last != hit.occurrence, phase == .active else { return }
            last = hit.occurrence
            showing = true
            let clock = ContinuousClock()
            let start = clock.now
            if let url = hit.playback(audioOn: enabled, foreground: phase == .active) {
                let clip = AVPlayer(url: url)
                player = clip
                clip.play()
            }
            guard (try? await Task.sleep(for: .seconds(hit.duration))) != nil else { return }
            while let player, player.timeControlStatus != .paused, player.status != .failed {
                if player.timeControlStatus == .waitingToPlayAtSpecifiedRate,
                   start.duration(to: clock.now) >= .seconds(15) { break }
                guard (try? await Task.sleep(for: .milliseconds(200))) != nil else { return }
            }
            stop()
        }
        .onChange(of: enabled) { _, value in if !value { player?.pause(); player = nil } }
        .onChange(of: phase) { _, state in if state != .active { stop() } }
        .onDisappear { stop() }
    }

    private func stop() {
        player?.pause()
        player = nil
        showing = false
    }
}
