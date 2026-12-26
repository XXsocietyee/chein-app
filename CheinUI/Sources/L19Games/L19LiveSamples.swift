import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - CheinHost states of the real play (play-session live*)

/// `--page play-session --state live|live-pending|live-readonly|live-stop|live-error|live-finish|live-ended`: the real
/// play's pages (L19LivePlay, L19LiveStopSheet, the error page, L19FinishRecordView) on the design's sample (theme
/// 一猫三主), for the review app's pictures. Samples exist only in a Debug build and only where `CheinData.samplesAllowed`
/// (CheinHost, previews); everywhere else these states show 链接已失效 and a released build never draws them.
struct L19LiveSampleHost: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var stopOpened = false

    static let states: Set<String> = ["live", "live-pending", "live-readonly", "live-stop", "live-error", "live-finish", "live-ended"]

    /// play-session draws this host instead of its own page: Debug, samples allowed, one of `states`.
    static func shows(_ state: String) -> Bool {
        #if DEBUG
        return CheinData.samplesAllowed && states.contains(state)
        #else
        return false
        #endif
    }

    var body: some View {
        #if DEBUG
        if CheinData.samplesAllowed {
            sample
        } else {
            unavailable
        }
        #else
        unavailable
        #endif
    }

    private var unavailable: some View {
        L19Empty(title: L19Copy.linkExpired.text(lang), detail: "", actionTitle: L19Copy.back.text(lang), icon: "link") {
            model.back(quietly: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground.ignoresSafeArea())
    }

    #if DEBUG
    @ViewBuilder private var sample: some View {
        switch model.state {
        case "live-error":
            L19LiveErrorPage(title: "", reload: { model.pulse(.light) }, back: { model.back() })
        case "live-finish", "live-ended":
            L19FinishRecordView(ended: model.state == "live-ended", summary: "",
                                sample: L19LiveSamples.record(ended: model.state == "live-ended", lang: lang),
                                samplePicture: L19LiveSamples.finishPicture)
                .task(id: lang) { apply() }
        default:
            // L19LivePlay draws nothing without a read, and a view without content never runs its `.task`: the ground
            // carries it, so the sample is read (the pictures of 27 were black).
            ZStack {
                CheinColor.settingsGround.ignoresSafeArea()
                L19LivePlay(samplePicture: L19LiveSamples.chapterPicture, sampleMap: L19LiveSamples.stationMap)
            }
            .task(id: lang) { apply() }
            // Pull to refresh and closing the station sheet read again; with no provider that clears the read.
            .onChange(of: model.livePlay == nil) { _, cleared in
                if cleared { apply() }
            }
        }
    }

    private func apply() {
        let read = L19LiveSamples.read(model.state, lang: lang)
        model.showLiveSample(read)
        if model.state == "live-stop", !stopOpened, let next = read.nextStation {
            stopOpened = true
            model.liveStop = L19LiveStopRef(id: next.id)
        }
    }
    #endif
}

#if DEBUG
/// The design's sample run (proto/pages/gameplay/play-session.js, theme 一猫三主) built from the lane's own content
/// (`L19Content`): 3 chapters, 8 stations, 3 done. No place is given: the open stations show the design's bundled map
/// picture and 开始导航 only taps. Debug only, never app data.
enum L19LiveSamples {
    static let themeID = "9914601"
    /// Bundled pictures (CheinAssets): the second chapter's still for the run, the third one's for the finish.
    static let chapterPicture = L19Media.path("ch-9914612")
    static let finishPicture = L19Media.path("ch-9914613")
    /// The design's own map picture (`nodeCard`), for the open stations' thumbnails; no coordinates.
    static let stationMap = L19Media.path(L19Media.map)
    /// Stations done in a running sample.
    static let doneInRun = 3

    static var theme: L19Theme? {
        L19Content.builtInThemes.first { $0.id == themeID }
    }

    static func read(_ state: String, lang: CheinLang) -> L19PlayRead {
        let finished = state == "live-finish" || state == "live-ended"
        let all = state == "live-finish"
        let playable = theme?.playable ?? []
        let stops = theme?.orderedStops ?? []
        let done = all ? stops.count : doneInRun
        // The third chapter stays locked while the run is in the second one.
        let openChapters = finished ? playable.count : 2
        let chapters: [L19PlayChapter] = playable.enumerated().map { index, chapter in
            let text = chapter.blocks.compactMap { block -> String? in
                if case .text(let copy) = block { return copy.text(lang) }
                return nil
            }.joined(separator: "\n")
            return L19PlayChapter(id: index + 1, number: index + 1, title: chapter.name.text(lang), text: text,
                                  pictureURL: nil, narration: nil, open: index < openChapters)
        }
        let stations: [L19PlayStation] = stops.enumerated().map { index, stop in
            let chapter = (playable.firstIndex { $0.id == stop.chapterID }).map { $0 + 1 }
            let locked = !finished && (chapter ?? 1) > openChapters
            return L19PlayStation(
                id: index + 1, name: stop.name.text(lang), address: stop.address.text(lang), story: stop.story.text(lang),
                passed: stop.passed.text(lang), done: index < done, locked: locked, lockReason: nil,
                task: .answer, needsArrival: true, arrived: false, chapterID: chapter
            )
        }
        let pendingID = stations.first { !$0.done && !$0.locked }?.id
        let availability: L19PlayAvailability = state == "live-finish" ? .completed : (state == "live-ended" ? .unavailable : .active)
        return L19PlayRead(
            scope: .topic(Int(themeID) ?? 1),
            title: theme?.name.text(lang) ?? "",
            summary: theme?.subtitle.text(lang) ?? "",
            mode: .story,
            availability: availability,
            stations: stations,
            doneCount: done,
            activityID: nil,
            canSubmit: state != "live-readonly",
            submission: state == "live-pending" ? pendingID.map { L19Submission.pending(stationID: $0) } : nil,
            retryAllowed: state == "live-pending",
            // Their line stands under the chapter's text: without it the line is on the first screen, where a picture shows it.
            chapters: ["live-pending", "live-readonly"].contains(state) ? [] : chapters
        )
    }

    /// The design's finish numbers (1:42, 480, 探索值 +48) and its ending; the ended run lit 3 of 8.
    static func record(ended: Bool, lang: CheinLang) -> L19FinishRecord {
        let stops = theme?.orderedStops ?? []
        let done = ended ? doneInRun : stops.count
        let ending = theme?.chapters.first { $0.isEnding }
        let stamps = stops.prefix(done).enumerated().map { index, stop in
            L19FinishStamp(id: String(index + 1), name: stop.name.text(lang), assisted: index == 1)
        }
        return L19FinishRecord(
            outcome: ended ? .ended : .cleared,
            dateText: lang == .en ? "Wed, Dec 23" : "12月23日 周三",
            stationsText: "\(done)/\(stops.count)",
            elapsedText: ended ? "0:58" : "1:42",
            score: ended ? 210 : 480,
            rank: nil,
            earnedXP: ended ? nil : 48,
            medalName: nil,
            endingQuote: ended ? nil : ending?.detail.text(lang),
            stamps: stamps,
            topicID: nil
        )
    }
}
#endif
