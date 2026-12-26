import CheinAssets
import CheinDesign
import SwiftUI
#if canImport(MapKit)
import MapKit
#endif
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// The parts of the real play page (L19LivePlay) and its finish page (L19FinishRecordView) in the approved design
// (proto/pages/gameplay/play-session.js: `hud`, `stream(ci)`, `nodeCard`, `ui.error`, `finish(ended)`). Each part draws
// only what the server read carries; a part without data is left out.

/// play-session.js / _common.js measures (CSS px = pt) that have no CheinDesign token.
enum L19LiveMetric {
    /// `stream(ci)`: the chapter picture, 200 pt high with 22 pt corners.
    static let pictureHeight: CGFloat = 200
    /// `.gameplay-nx` and the chapter picture: 22 pt corners.
    static let cardRadius: CGFloat = 22
    /// `.gameplay-nx .m`: the map thumbnail, 116 × 132 pt.
    static let mapWidth: CGFloat = 116
    static let mapHeight: CGFloat = 132
    /// About three streets around the station.
    static let mapSpan: Double = 500
    /// `finish(ended)`: the last chapter's picture, 220 pt high.
    static let finishPictureHeight: CGFloat = 220
    /// `finish(ended)`: the 1.4fr column of the lit count; 用时 and 解谜分 share the rest, 6 pt apart.
    static let finishLitWidth: CGFloat = 150
    static let finishGap: CGFloat = 6
    /// The slant of the lit count: the browser's synthetic italic, 14 degrees (its tangent).
    static let finishSlant: CGFloat = 0.25
    /// `.gameplay-nx .b`: 3 pt between the lines of a station card.
    static let lineGap: CGFloat = 3
    /// `.gameplay-pill`: 12 pt corners, 30 pt high on a card (`到了，开始`), 28 pt in the top bar; 12 pt inside.
    static let pillRadius: CGFloat = 12
    static let cardPillHeight: CGFloat = 30
    static let barPillHeight: CGFloat = 28
    static let pillSide: CGFloat = 12
}

/// What a plain stop asks for beyond `L19PlayStation`, as the app's own views on the run's coordinator. Every part is nil
/// when the server sends nothing for it. Nothing is registered in previews and CheinHost, so nothing is drawn there.
@MainActor public protocol L19StopTaskData: AnyObject {
    /// The stop's picture, distance, hours, rules and materials, or that the captain has not released its chapter.
    func l19StopFacts(scope: L19PlayScope, stationID: Int) -> AnyView?
    /// The question's picture and sound, and the reference picture of a place that is blocked off.
    func l19StopQuestion(scope: L19PlayScope, stationID: Int) -> AnyView?
    /// What the next answer costs and how long the server still waits after a wrong one.
    func l19AnswerNote(scope: L19PlayScope, stationID: Int) -> AnyView?
    /// 换个方式开局 on the first stop: another start station or 桌面完成. `refused`: this sheet shows a refusal.
    func l19AnotherStart(scope: L19PlayScope, stationID: Int, refused: Bool, changed: @escaping () -> Void) -> AnyView?
}

extension L19LiveCopy {
    static let goOn = CheinCopy(zh: "继续", en: "Continue")
    static let errorTitle = CheinCopy(zh: "加载失败", en: "Couldn't load")
    static let progress = CheinCopy(zh: "已点亮", en: "Lit")
    static let solved = CheinCopy(zh: "解开", en: "Solved")
    static let assisted = CheinCopy(zh: "提示完成", en: "With a hint")
    static let medal = CheinCopy(zh: "勋章", en: "Badge")

    /// Reached, at a stop whose next step is not an answer (a photo, a scan, a special game).
    static let reached = CheinCopy(zh: "已到达", en: "You're here")

    static func arrivedLine(_ station: L19PlayStation) -> CheinCopy {
        station.task == .answer && !station.kit ? arrived : reached
    }

    /// The server's own sentence on a Chinese page; our line on an English one, and where the server sent none.
    static func serverLine(_ sent: String, own: CheinCopy, lang: CheinLang) -> String {
        lang == .en || sent.isEmpty ? own.text(lang) : sent
    }

    static func chapterStops(_ count: Int, lang: CheinLang) -> String {
        lang == .en ? (count == 1 ? "1 stop in this chapter" : "\(count) stops in this chapter") : "本章 \(count) 站"
    }

    /// `nodeCard`'s small line: 下一站 · 第 n 站 / 第 n 站 · 已完成 / 第 n 站.
    static func stationMark(_ number: Int, done: Bool, next: Bool, lang: CheinLang) -> String {
        let stop = L19ChapterWords.stop(number, lang: lang)
        if done { return lang == .en ? "\(stop) · Done" : "\(stop) · 已完成" }
        if next { return lang == .en ? "Next · \(stop)" : "下一站 · \(stop)" }
        return stop
    }

    /// The station sheet's header: 第 n 站 · 就在前方 while the station is still ahead.
    static func sheetMark(_ number: Int, station: L19PlayStation, lang: CheinLang) -> String {
        let stop = L19ChapterWords.stop(number, lang: lang)
        if station.done { return lang == .en ? "\(stop) · Done" : "\(stop) · 已完成" }
        if station.locked || station.closed || station.arrived { return stop }
        return lang == .en ? "\(stop) · Just ahead" : "\(stop) · 就在前方"
    }

    static func explore(_ xp: Int, lang: CheinLang) -> String {
        lang == .en ? "Explore +\(xp)" : "探索值 +\(xp)"
    }
}

extension L19PlayStation {
    /// Open and not reached yet: the stop sheet offers the way there.
    var awaitsWalk: Bool { !done && !locked && !closed && !arrived }
}

extension L19PlayRead {
    /// The chapter the run is in: the first open chapter with an unfinished station, else the last open one.
    var currentChapter: L19PlayChapter? {
        let open = chapters.filter(\.open)
        return open.first(where: { chapter in stations.contains { $0.chapterID == chapter.id && !$0.done } }) ?? open.last
    }

    func stationCount(in chapter: L19PlayChapter) -> Int {
        stations.filter { $0.chapterID == chapter.id }.count
    }

    /// 1-based position in the server's order (第 n 站).
    func number(of station: L19PlayStation) -> Int {
        (stations.firstIndex { $0.id == station.id } ?? 0) + 1
    }

    /// The next station to play: the first one that is not done, locked or closed.
    var nextStation: L19PlayStation? {
        stations.first { !$0.done && !$0.locked && !$0.closed }
    }

    /// The top bar's title: the play, then the current chapter's name when the server sends one.
    var barTitle: String {
        let play = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let chapter = currentChapter?.title, !chapter.isEmpty else { return play }
        return play.isEmpty ? chapter : "\(play) · \(chapter)"
    }

    /// The finish page's card: the last open chapter, when it has a picture.
    var lastChapterPicture: URL? {
        chapters.last(where: \.open)?.pictureURL
    }
}

// MARK: - Running play

/// `hud(title)`: the round back button, the centred title, then the progress pill on its own row.
struct L19LiveTopBar: View {
    let title: String
    let done: Int
    let total: Int
    /// A running play shows the system Close, so its title belongs in that bar (`CheinPageRow`); the pill stays here.
    var inBar = false
    /// The run whose tools the ⋯ button opens (L19LiveTools.swift); a run without tools has no button.
    var scope: L19PlayScope? = nil
    var openTools: () -> Void = {}
    let back: () -> Void
    @Environment(\.cheinLang) private var lang

    /// Read in the body, so the button comes and goes with the run's tools.
    private var hasTools: Bool { !L19LiveTools.tools(scope, registration: registration).isEmpty }
    @Environment(\.l19PlayRegistration) private var registration

    var body: some View {
        VStack(alignment: .trailing, spacing: CheinSpace.side / 2) {
            CheinPageRow(title: title, inBar: inBar, showsTrailing: hasTools, trailing: { L19LiveToolsButton(inBar: true, open: openTools) }) { row }
            Text(verbatim: "\(done)/\(total)")
                .font(.chein(.footnote, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, L19LiveMetric.pillSide)
                .frame(minHeight: L19LiveMetric.barPillHeight)
                .background(CheinColor.raised, in: CheinRadius.continuous(L19LiveMetric.pillRadius))
                .accessibilityLabel(Text(verbatim: "\(L19LiveCopy.progress.text(lang)) \(done)/\(total)"))
                .accessibilityIdentifier("play.live.progress")
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var row: some View {
        ZStack {
            if !title.isEmpty {
                L19Text(text: title, style: .subhead, weight: .semibold, align: .center)
                    .padding(.horizontal, CheinSpace.rowHeight)
                    .accessibilityAddTraits(.isHeader)
            }
            HStack(spacing: CheinSpace.side) {
                CheinBackButton(action: back)
                    .background(.ultraThinMaterial, in: Circle())
                Spacer(minLength: CheinSpace.side)
                if hasTools { L19LiveToolsButton(open: openTools) }
            }
        }
        .frame(minHeight: CheinSpace.rowHeight)
    }
}

/// `stream(ci)` head: the current chapter (picture only when the server sends one, 第 n 章, its name, 本章 n 站, its text);
/// a play without chapters starts with its title and summary.
struct L19LiveOpening: View {
    let read: L19PlayRead
    /// CheinHost samples only (L19LiveSamples): a bundled picture for the chapter.
    var samplePicture: String?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let chapter = read.currentChapter {
                picture(chapter)
                L19Text(text: L19ChapterCopy.mark(chapter.number, lang: lang), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                L19Text(text: chapter.title ?? L19ChapterCopy.mark(chapter.number, lang: lang), style: .title1, weight: .bold)
                    .padding(.top, CheinSpace.side / 2)
                    .accessibilityAddTraits(.isHeader)
                L19Text(text: L19LiveCopy.chapterStops(read.stationCount(in: chapter), lang: lang), style: .footnote, color: CheinColor.textSecondary)
                    .padding(.top, CheinSpace.side / 2)
                ForEach(Array(chapter.paragraphs.enumerated()), id: \.offset) { _, paragraph in
                    L19Text(text: paragraph, style: .body)
                        .lineSpacing(CheinSpace.side / 2)
                        .padding(.top, CheinSpace.side)
                }
                L19ChapterReadButton(chapter: chapter)
            } else {
                if !read.title.isEmpty {
                    L19Text(text: read.title, style: .title1, weight: .bold)
                        .accessibilityAddTraits(.isHeader)
                }
                if !read.summary.isEmpty {
                    L19Text(text: read.summary, style: .body, color: CheinColor.textSecondary)
                        .lineSpacing(CheinSpace.side / 2)
                        .padding(.top, CheinSpace.side / 2)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func picture(_ chapter: L19PlayChapter) -> some View {
        if let samplePicture {
            frame(CheinPicture(samplePicture))
        } else if let url = chapter.pictureURL {
            frame(CheinRemotePicture(url: url, fill: CheinColor.raised, ink: CheinColor.textSecondary))
        }
    }

    private func frame(_ image: some View) -> some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: L19LiveMetric.pictureHeight)
            .overlay { image }
            .clipShape(CheinRadius.continuous(L19LiveMetric.cardRadius))
            .padding(.bottom, CheinSpace.side)
            .accessibilityHidden(true)
    }
}

/// `.gameplay-nx .b`: the small line, the name in bold, the address, the server's status where it says more than the
/// small line, and on the next station the white pill 到了，开始 (part of the card: a tap anywhere opens the station).
struct L19LiveStationText: View {
    let station: L19PlayStation
    let status: String
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let read = model.livePlay
        let next = read?.nextStation?.id == station.id
        VStack(alignment: .leading, spacing: L19LiveMetric.lineGap) {
            L19Text(text: L19LiveCopy.stationMark(read?.number(of: station) ?? 1, done: station.done, next: next, lang: lang),
                    style: .caption, weight: .semibold, color: CheinColor.textSecondary)
            L19Text(text: station.name, style: .subhead, weight: .bold, color: station.done ? CheinColor.textSecondary : CheinColor.textPrimary)
            if !station.address.isEmpty {
                L19Text(text: station.address, style: .footnote, color: CheinColor.textSecondary)
            }
            if !station.done, status != L19LiveCopy.open.text(lang) {
                L19Text(text: status, style: .caption, weight: .semibold, color: CheinColor.textSecondary)
            }
            if next {
                Text(L19Copy.imHere.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, L19LiveMetric.pillSide)
                    .frame(minHeight: L19LiveMetric.cardPillHeight)
                    .background(CheinColor.primaryFill, in: CheinRadius.continuous(L19LiveMetric.pillRadius))
                    .padding(.top, CheinSpace.side / 2)
            }
        }
    }
}

/// `.gameplay-nx`: the card around a station's tap target. The map thumbnail and 开始导航 are drawn only for a station
/// that is open (not done, locked or closed) and whose place the server sent (or, in a CheinHost sample, with the
/// design's bundled map). At accessibility sizes the map sits above the text.
struct L19LiveStationFrame<Card: View>: View {
    let station: L19PlayStation
    @ObservedObject var maps: L19LiveMapShots
    /// CheinHost samples only (L19LiveSamples): the design's bundled map picture; 开始导航 then only taps.
    var sampleMap: String? = nil
    @ViewBuilder let card: () -> Card
    @Environment(\.dynamicTypeSize) private var typeSize

    private var open: Bool { !station.done && !station.locked && !station.closed }
    private var mapped: Bool { open && (station.place != nil || sampleMap != nil) }

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        layout {
            if mapped {
                L19LiveMapThumb(station: station, maps: maps, sampleMap: sampleMap)
                    .frame(width: stacked ? nil : L19LiveMetric.mapWidth, height: L19LiveMetric.mapHeight)
                    .frame(maxWidth: stacked ? CGFloat.infinity : nil)
            }
            VStack(alignment: .leading, spacing: 0) {
                card()
                if mapped {
                    L19LiveNavButton(place: sampleMap == nil ? station.place : nil)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinSpace.side / 2)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(L19LiveMetric.cardRadius))
        .clipShape(CheinRadius.continuous(L19LiveMetric.cardRadius))
        .opacity(station.locked ? 0.6 : 1)
    }
}

/// The station's map thumbnail: a still picture (MKMapSnapshotter, dark, `mapWidth` × `mapHeight`), made once per station
/// place and kept while the page lives (`L19LiveMapShots`); `CheinColor.raised` until it is ready or when it fails.
/// Decoration, hidden from VoiceOver.
struct L19LiveMapThumb: View {
    let station: L19PlayStation
    @ObservedObject var maps: L19LiveMapShots
    var sampleMap: String? = nil

    var body: some View {
        ZStack {
            CheinColor.raised
            if let sampleMap {
                CheinPicture(sampleMap)
                pin
            } else if let picture = maps.picture(for: station) {
                picture
                    .resizable()
                    .scaledToFill()
                pin
            }
        }
        .clipped()
        .accessibilityHidden(true)
        .task(id: station.place.map(L19LiveMapShots.key)) {
            guard sampleMap == nil else { return }
            await maps.make(for: station)
        }
    }

    /// The station sits at the picture's centre.
    private var pin: some View {
        Image(systemName: "mappin.circle.fill")
            .font(.chein(.title3, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
    }
}

/// The run page's map pictures, one per station place, made on the main actor and kept in memory while the page lives.
/// A failed picture is not asked again (the thumbnail stays `CheinColor.raised`).
@MainActor
final class L19LiveMapShots: ObservableObject {
    @Published private(set) var pictures: [String: Image] = [:]
    private var asked: Set<String> = []

    nonisolated static func key(_ place: L19MapStop) -> String {
        "\(place.latitude),\(place.longitude)"
    }

    func picture(for station: L19PlayStation) -> Image? {
        station.place.flatMap { pictures[Self.key($0)] }
    }

    func make(for station: L19PlayStation) async {
        guard let place = station.place else { return }
        let key = Self.key(place)
        guard !asked.contains(key) else { return }
        asked.insert(key)
        if let picture = await Self.snapshot(place) {
            pictures[key] = picture
        }
    }

    private static func snapshot(_ place: L19MapStop) async -> Image? {
        #if canImport(MapKit)
        let options = MKMapSnapshotter.Options()
        options.region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude),
                                            latitudinalMeters: L19LiveMetric.mapSpan, longitudinalMeters: L19LiveMetric.mapSpan)
        options.size = CGSize(width: L19LiveMetric.mapWidth, height: L19LiveMetric.mapHeight)
        options.pointOfInterestFilter = .excludingAll
        #if os(iOS)
        options.traitCollection = UITraitCollection(userInterfaceStyle: .dark)
        #elseif os(macOS)
        options.appearance = NSAppearance(named: .darkAqua)
        #endif
        let snapshotter = MKMapSnapshotter(options: options)
        guard let shot = try? await snapshotter.start() else { return nil }
        #if os(iOS)
        return Image(uiImage: shot.image)
        #elseif os(macOS)
        return Image(nsImage: shot.image)
        #else
        return nil
        #endif
        #else
        return nil
        #endif
    }
}

/// 开始导航: Apple Maps, walking directions to the station (L19GameMaps), at most once per `repeatInterval`.
struct L19LiveNavButton: View {
    /// Nil in a CheinHost sample: the tap gives its light haptic and opens nothing.
    let place: L19MapStop?
    @Environment(\.cheinLang) private var lang
    @State private var last: Date?
    @State private var taps = 0

    var body: some View {
        Button(action: open) {
            Text(L19Copy.startNav.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(L19Press())
        .cheinHaptic(.light, trigger: taps)
        .accessibilityIdentifier("play.live.navigate")
    }

    private func open() {
        let now = Date()
        guard L19GameMaps.mayOpen(now: now, last: last) else { return }
        last = now
        taps += 1
        #if canImport(MapKit)
        if let place { L19GameMaps.openInAppleMaps(place) }
        #endif
    }
}

// MARK: - Station sheet

/// The stop sheet's two buttons: 还在路上 (secondary, closes the sheet) and 我到了 (sends the arrive command).
/// Side by side, stacked at accessibility sizes.
struct L19LiveArriveRow: View {
    let busy: Bool
    let notYet: () -> Void
    let arrive: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinSpace.side))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CheinSpace.side))
        layout {
            CheinButton(L19Copy.stillOnTheWay.text(lang), kind: .secondary, haptic: .light, identifier: "play.live.notYet", action: notYet)
            CheinButton(L19LiveCopy.arrive.text(lang), enabled: !busy, haptic: .light, identifier: "play.live.arrive", action: arrive)
        }
    }
}

// MARK: - Gates

/// `ui.error` under the page's bar: the play's title when the page knows it, the error title, one short line,
/// 重新加载 and 返回.
struct L19LiveErrorPage: View {
    let title: String
    let reload: () -> Void
    let back: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 0) {
            CheinPageRow(title: title) {
                ZStack {
                    if !title.isEmpty {
                        L19Text(text: title, style: .subhead, weight: .semibold, align: .center)
                            .padding(.horizontal, CheinSpace.rowHeight)
                    }
                    HStack {
                        CheinBackButton(action: back)
                        Spacer(minLength: CheinSpace.side)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
            }
            ScrollView {
                VStack(spacing: L19StateMetric.gap) {
                    L19StateGlyph(icon: "exclamationmark.triangle")
                        .padding(.bottom, L19StateMetric.glyphBottom)
                    L19Text(text: L19LiveCopy.errorTitle.text(lang), style: .title3, weight: .bold, align: .center)
                        .accessibilityAddTraits(.isHeader)
                    L19Text(text: L19LiveCopy.failed.text(lang), style: .subhead, color: CheinColor.textSecondary, align: .center)
                    VStack(spacing: CheinSpace.side) {
                        CheinButton(L19Copy.reload.text(lang), haptic: .light, identifier: "play.live.reload", action: reload)
                        CheinButton(L19Copy.back.text(lang), kind: .secondary, haptic: .light, action: back)
                    }
                    .padding(.top, L19StateMetric.actionTop)
                }
                .padding(.horizontal, L19StateMetric.side)
                .padding(.top, L19StateMetric.top)
                .padding(.bottom, L19StateMetric.bottom)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.settingsGround.ignoresSafeArea())
    }
}

// MARK: - Finish

/// The result card that 保存图片 and 分享 turn into a picture: title, outcome, lit stations, time and score, each only
/// when the record has it.
struct L19FinishResultCard: View {
    let title: String
    let outcome: String
    let record: L19FinishRecord
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L19Card {
            L19Text(text: outcome, style: .caption, weight: .semibold, color: CheinColor.textSecondary, align: .center)
            if !title.isEmpty {
                L19Text(text: title, style: .title3, weight: .bold, align: .center)
            }
            HStack(alignment: .top, spacing: CheinSpace.side) {
                if let stations = record.stationsText {
                    L19Stat(value: stations, label: L19Copy.litStops.text(lang))
                }
                if let elapsed = record.elapsedText {
                    L19Stat(value: elapsed, label: L19Copy.timeTaken.text(lang))
                }
                if let score = record.score {
                    L19Stat(value: "\(score)", label: L19Copy.puzzleScore.text(lang))
                }
            }
        }
    }
}

/// `finish(ended)`'s numbers: the large count of lit stations, then 用时 and 解谜分 beside it (stacked at accessibility
/// sizes). The count has a width of its own: its label fills the row, so a layout priority on it left the other two no
/// room at all.
struct L19FinishNumbers: View {
    let record: L19FinishRecord
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    /// `font: italic 800 96px/0.9 var(--cond)`.
    @ScaledMetric(relativeTo: .largeTitle) private var litSize: CGFloat = 96

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinSpace.side))
            : AnyLayout(HStackLayout(alignment: .bottom, spacing: L19LiveMetric.finishGap))
        layout {
            if let lit = record.litText {
                VStack(alignment: .leading, spacing: 0) {
                    Text(lit)
                        // native-ok: litSize is a @ScaledMetric, so it grows with the text size; the kit's figure font has no italic
                        .font(.system(size: litSize, weight: .heavy).width(.condensed).monospacedDigit())
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        // The condensed system font has no italic face, so `.italic()` drew it upright: slanted about
                        // the baseline instead, as the browser does for the page's `italic`.
                        .transformEffect(CGAffineTransform(a: 1, b: 0, c: -L19LiveMetric.finishSlant, d: 1,
                                                           tx: L19LiveMetric.finishSlant * litSize, ty: 0))
                    L19Text(text: L19Copy.litStops.text(lang), style: .footnote, color: CheinColor.textSecondary)
                }
                .frame(width: stacked ? nil : L19LiveMetric.finishLitWidth, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(L19Copy.litStops.text(lang)))
                .accessibilityValue(Text(record.stationsText ?? lit))
            }
            if let elapsed = record.elapsedText {
                stat(elapsed, label: L19Copy.timeTaken.text(lang))
            }
            if let score = record.score {
                stat("\(score)", label: L19Copy.puzzleScore.text(lang))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// `.gameplay-stat`: 24 px bold condensed over a 12 px label.
    private func stat(_ value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: L19LiveMetric.lineGap) {
            Text(value)
                .font(.chein(.title2, weight: .bold).width(.condensed).monospacedDigit())
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            L19Text(text: label, style: .caption, color: CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// `.gameplay-kv`: a name on the left, a short value on the right; stacked at accessibility sizes.
struct L19FinishRow: View {
    let name: String
    let value: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinSpace.side / 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CheinSpace.side))
        VStack(spacing: 0) {
            layout {
                L19Text(text: name, style: .footnote, color: CheinColor.textSecondary)
                Text(value)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, L19LiveMetric.pillSide)
            Divider()
                .overlay(CheinColor.separator)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The share of the result: the picture, and the topic link with it when there is one. Without a picture it shares the
/// link alone; only with neither does it say the picture could not be made.
struct L19FinishShareButton<Face: View>: View {
    let preview: String
    let picture: L19SharePicture.Made?
    let link: String?
    @ViewBuilder let label: () -> Face
    @EnvironmentObject private var model: L19Session

    var body: some View {
        if let picture {
            ShareLink(item: picture.image, message: link.map { Text(verbatim: $0) },
                      preview: SharePreview(preview, image: picture.image)) {
                label()
            }
        } else if let link, let url = URL(string: link) {
            ShareLink(item: url, preview: SharePreview(preview)) {
                label()
            }
        } else {
            Button { model.report(L19GamePicture.failed, haptic: .error) } label: { label() }
        }
    }
}
