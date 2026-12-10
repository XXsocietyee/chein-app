import SwiftUI
import CoreLocation
import UIKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// 边走边听 walk mode (wave 2 parity with the prototype `walk.js`; the mini-program games lane left it as an L item).
// A quiet, dark screen for walking with the phone in hand: the chapter plate, the run's progress, the next stop with
// its distance, an arrow and the walking minutes, and the chapter's (or stop's) recorded narration. Owner rules: no UI
// sound — the prototype's panned direction ping and arrival chime become haptics (one `.success` when the next stop
// comes within the arrival radius); recorded voice instead of TTS; no ambience.

/// Pure walk-mode rules (unit-tested).
enum PlayWalkMode {
    /// Within this many metres the next stop counts as reached (one arrival haptic).
    static let arrivalRadius: Double = 30
    /// Walking pace used for 「约 N 分钟」 (metres per minute, about 4.8 km/h).
    static let metresPerMinute: Double = 80

    /// Whole minutes to walk `meters` (at least 1), nil when unknown.
    static func minutes(_ meters: Double?) -> Int? {
        guard let meters, meters.isFinite, meters >= 0 else { return nil }
        return max(1, Int((meters / metresPerMinute).rounded(.up)))
    }

    /// True once per stop: the first reading inside the radius for a stop not yet pinged.
    static func shouldPing(stopID: Int, distance: Double?, pinged: Set<Int>) -> Bool {
        guard let distance, distance.isFinite, distance <= arrivalRadius else { return false }
        return !pinged.contains(stopID)
    }

    /// Progress 0…1 of done / total (0 when there is no total).
    static func progress(done: Int, total: Int) -> Double {
        guard total > 0 else { return 0 }
        return min(1, max(0, Double(done) / Double(total)))
    }
}

/// The chapter plate facts (number of total, title) for the stop being walked to.
struct PlayWalkChapter: Equatable {
    let number: Int
    let total: Int
    let title: String
    let audioURL: String?

    static func of(node: PlayNode?, snapshot: PlaySnapshot) -> PlayWalkChapter? {
        let chapters = snapshot.result.chapters
        guard !chapters.isEmpty else { return nil }
        let index = node?.chapterID.flatMap { id in chapters.firstIndex { $0.id == id } } ?? 0
        let chapter = chapters[index]
        let title = chapter.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return PlayWalkChapter(number: index + 1, total: chapters.count, title: title, audioURL: chapter.audioURL)
    }
}

@MainActor struct PlayWalkModeView: View {
    let snapshot: PlaySnapshot
    let node: PlayNode?
    let elapsedSeconds: Int
    /// The stop's own recording (`PlayNodeExtras.audioURL`) wins over the chapter narration.
    var stopAudioURL: String? = nil
    let mediaScope: UUID
    var makeAudio: (@MainActor () -> PlatformAudioPlayback)? = nil
    let onClose: () -> Void

    @State private var heading = PlayHUDHeadingSource()
    @State private var pinged: Set<Int> = []
    @State private var arrivals = 0
    @Environment(\.cyThemeLook) private var look
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase

    private var chinese: Bool { locale.language.languageCode?.identifier == "zh" }
    private var accent: Color { look?.colors.a.swiftUIColor ?? CYNight.lantern }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 2)) { _ in
            let stop = node.map {
                PlayHUDReading.nextStop(node: $0, snapshot: snapshot, elapsedSeconds: elapsedSeconds, heading: heading.heading,
                                        fix: SessionBackgroundLocationTracker.shared.freshFix(maxAge: 10), chinese: chinese,
                                        unnamed: appLocalized("playRoute.unnamedStop", locale: locale))
            }
            content(stop)
                .onChange(of: stop?.distanceMeters) { _, distance in noteArrival(distance) }
        }
        .background(Color.black.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .cyHaptic(.success, trigger: arrivals)
        .onAppear { heading.start(); UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { heading.stop(); UIApplication.shared.isIdleTimerDisabled = false }
        .onChange(of: scenePhase) { _, phase in if phase == .active { heading.start() } else { heading.stop() } }
        .accessibilityIdentifier("play.walkMode")
    }

    private func noteArrival(_ distance: Double?) {
        guard let id = node?.id, PlayWalkMode.shouldPing(stopID: id, distance: distance, pinged: pinged) else { return }
        pinged.insert(id)
        arrivals += 1
    }

    @ViewBuilder private func content(_ stop: PlayHUDNextStop?) -> some View {
        let chapter = PlayWalkChapter.of(node: node, snapshot: snapshot)
        let summary = PlayTaskSummaryPresentation(snapshot: snapshot)
        let done = summary.completed ?? 0, total = summary.total ?? 0
        VStack(alignment: .leading, spacing: CYSpacing.xl) {
            Text("play.walk.title").cyText(.caption).foregroundStyle(CYDS.Tone.onMedia.opacity(0.6))
            if let chapter { plate(chapter) }
            if total > 0 {
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    ProgressView(value: PlayWalkMode.progress(done: done, total: total))
                        .tint(accent)
                        .accessibilityHidden(true)
                    Text("play.walk.progress \(done) \(total)").cyText(.meta, monospacedDigit: true).foregroundStyle(CYDS.Tone.onMedia.opacity(0.7))
                }
                .accessibilityElement(children: .combine)
            }
            Spacer(minLength: 0)
            if let stop { nextStop(stop) } else {
                Text("play.walk.noStop").cyText(.body).foregroundStyle(CYDS.Tone.onMedia.opacity(0.7))
            }
            if let url = (stopAudioURL?.isEmpty == false ? stopAudioURL : chapter?.audioURL), !url.isEmpty {
                PlatformAudioHost(rawURL: url, scope: mediaScope, makeModel: makeAudio)
                    .foregroundStyle(CYDS.Tone.onMedia)
            }
            Button(action: onClose) { Text("play.walk.close") }
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("play.walk.close")
        }
        .padding(CYSpacing.xl)
        .frame(maxWidth: 560, maxHeight: .infinity, alignment: .topLeading)
        .frame(maxWidth: .infinity)
    }

    private func plate(_ chapter: PlayWalkChapter) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Text("chapterFlip.meta \(chapter.number) \(max(chapter.total, 1))").cyText(.caption).foregroundStyle(accent)
            if !chapter.title.isEmpty {
                Text(verbatim: chapter.title).cyText(.pageTitle).foregroundStyle(CYDS.Tone.onMedia)
                    .fontDesign(look?.titleDesign ?? .default)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .padding(CYSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ColorCYDS.Tone.onMedia.opacity(0.06), in: RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous))
    }

    private func nextStop(_ stop: PlayHUDNextStop) -> some View {
        let arrived = node.map { pinged.contains($0.id) } ?? false
        return VStack(alignment: .leading, spacing: CYSpacing.sm) {
            Text(arrived ? "play.walk.arrived" : "playHUD.next").cyText(.meta).foregroundStyle(arrived ? accent : CYDS.Tone.onMedia.opacity(0.6))
            Text(verbatim: stop.name).cyText(.sheetTitle).foregroundStyle(CYDS.Tone.onMedia).lineLimit(3)
            HStack(alignment: .firstTextBaseline, spacing: CYSpacing.md) {
                if let degrees = stop.arrowDegrees {
                    Image(systemName: "location.north.fill")
                        .cyText(.sheetTitle)
                        .foregroundStyle(accent)
                        .rotationEffect(.degrees(degrees))
                        .animation(CYMotion.smooth, value: degrees)
                        .accessibilityHidden(true)
                }
                if let distance = stop.distanceText {
                    Text(verbatim: distance).cyText(.dataXL, monospacedDigit: true).foregroundStyle(CYDS.Tone.onMedia)
                }
                if let minutes = PlayWalkMode.minutes(stop.distanceMeters) {
                    Text("play.walk.minutes \(minutes)").cyText(.meta, monospacedDigit: true).foregroundStyle(CYDS.Tone.onMedia.opacity(0.7))
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("play.walk.next")
    }
}
