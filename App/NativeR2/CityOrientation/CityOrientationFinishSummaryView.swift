import SwiftUI
import MapKit

/// S12/S14 finish summary (Fitness workout summary) with the run ranking.
/// Same reads as the medal screen it replaces: the run snapshot, the reward medals, the server
/// result word (U08-01, passed in as `titleKey`) and the existing ending/leaderboard read.
/// fix-1128b #16 (P30): the ranking is a preview read once when the screen opens, with the player's row pinned; a
/// failed read is a quiet retry row (MP board `error`), never an error page.
@MainActor struct CityOrientationFinishSummaryView: View {
    @Bindable var model: PlayExperienceCoordinator
    let titleKey: String
    let subtitle: String
    let medals: [CYMedalItem]
    let shareText: String
    /// mp-nav r3: MP settle `onShareAppMessage` fallback path `/pages/topic/index/index?id=` (no referral issued here).
    /// Nil shares the text alone.
    var shareURL: URL? = nil
    let walkedMeters: Double
    var reportDestination: AnyView? = nil
    /// mp-journey r3: MP finsheet 本局成绩 (`finish-journal-entry`, chapter finish of a mode 1 run with an orient session),
    /// right before 本局战报. Nil hides the row.
    var scoreDestination: AnyView? = nil
    /// MP `fje-v`: 暂列第 N 名 / 第 N 名 on the 本局成绩 row; nil shows the row without a value.
    var scoreRank: CityOrientationScoreRank? = nil
    /// The MP badge collection for the first medal earned here (P8: "see the collection"); nil hides the link.
    var collectionDestination: AnyView? = nil
    /// MP index.wxml:1492-1496 本局结局: the player game module's story ending (title + summary); nil hides it.
    var gameEnding: PlayFinishGameEnding? = nil
    /// MP index.wxml:1498-1505 他们怎么看你: the cast ending section (cast routes only); nil hides it.
    var castEnding: AnyView? = nil
    /// MP index.wxml:1614-1620 回看旅程手记 (the 旅程手记 rows); nil hides the row.
    var journalRows: [PlayJournalRow]? = nil
    var journalAttributes: [PlayRouteAttribute] = []
    /// r17 L12: server finish loop (next route, rating, result grid, ending gallery). Nil until the report reads.
    var finishLoop: PostGameFinishLoop? = nil
    var routeDestination: ((Int) -> AnyView)? = nil
    let onClose: () -> Void
    @State private var loadingBoard = false
    /// P-059: the route draws itself on the thumbnail and the metrics roll up from zero once, on appear.
    @State private var draw = NativeR2DrawOn()
    @State private var revealed = false
    /// cloud-1209 (design v3 §10.3 / §10.4): the run-end reward moment goes through the app celebration queue
    /// (`.cyCelebrationRoot()`), one at a time and deduped by id; no confetti or particles. Nil in previews.
    @Environment(\.cyCelebrationCenter) private var celebrations
    /// design-r2-play P16: when the finish screen opened, for the record's "date · place" line.
    @State private var finishedAt = Date()
    @State private var recapShareText: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    private struct Metric: Identifiable {
        let id: String
        let value: String
        /// mp-journey-b r3: MP `fst__sub` under 解谜分 (个人最佳 N); nil shows nothing.
        var personalBest: Int? = nil
    }

    private var route: PlayRouteMapPresentation? {
        guard let snapshot = model.snapshot else { return nil }
        return PlayRouteMapPresentation(snapshot: snapshot)
    }

    /// Only values the run can read. A missing value drops its cell instead of showing a guess.
    /// mp-journey r3: MP finsheet grid order (mode 1) — 点亮站点 (done count, > 0), 用时, 距离, 解谜分. The rank and
    /// score stay in the ranking section below, as in MP.
    private var metrics: [Metric] {
        var items: [Metric] = []
        if let snapshot = model.snapshot {
            let done = snapshot.visibleNodes.filter { snapshot.isDone($0) }.count
            if done > 0 { items.append(.init(id: "playx.finish.lit", value: String(done))) }
        }
        let seconds = model.clock.elapsedSeconds
        if seconds > 0 { items.append(.init(id: "medalScreen.stat.time", value: PlayRunElapsedText.format(seconds))) }
        if walkedMeters > 0 { items.append(.init(id: "nativeR2.city.metric.distance", value: CityOrientationFormat.distance(walkedMeters, locale: locale))) }
        if let snapshot = model.snapshot {
            let puzzle = PlayPuzzleSummary(snapshot: snapshot)
            if puzzle.count > 0 {
                let best = PlayPuzzleSummary.personalBest(result: snapshot.result, receipt: model.reward)
                items.append(.init(id: "playx.finish.puzzleScore", value: String(puzzle.score), personalBest: best))
            }
        }
        return items
    }

    /// P16 record title: the route's name (MP topicName); the server result word stays the nav title.
    private var recordTitle: String? {
        let name = model.snapshot?.result.topicName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? nil : name
    }
    /// MP index.wxml:26 `finishHeader` eyebrow: the date only (the topic is the title of a finished run).
    private var dateAndPlace: String {
        finishedAt.formatted(.dateTime.month(.abbreviated).day().hour().minute().locale(locale))
    }
    /// MP index.wxml:28 `finsheet__result`: the result word under the title; nil when it is the title already.
    private var resultWord: String? {
        guard recordTitle != nil, !titleKey.isEmpty else { return nil }
        let word = appLocalized(String.LocalizationValue(titleKey), locale: locale)
        return word.isEmpty || word == recordTitle ? nil : word
    }
    /// 2 columns for 2 or 4 values, otherwise 3; one column at accessibility sizes (P12).
    private func metricColumns(_ count: Int, accessibility: Bool) -> [GridItem] {
        let n = accessibility ? 1 : (count == 2 || count == 4 ? 2 : min(3, max(1, count)))
        return Array(repeating: GridItem(.flexible(), alignment: .leading), count: n)
    }
    @Environment(\.dynamicTypeSize) private var typeSize
    private func metricAccessibilityValue(_ metric: Metric) -> Text {
        guard let best = metric.personalBest else { return Text(verbatim: metric.value) }
        return Text(verbatim: metric.value + ", ") + Text("playx.finish.puzzleBest \(best)")
    }

    private var doneCount: Int {
        guard let snapshot = model.snapshot else { return 0 }
        return snapshot.visibleNodes.filter { snapshot.isDone($0) }.count
    }
    private var totalCount: Int { model.snapshot?.visibleNodes.count ?? 0 }

    var body: some View {
        NavigationStack {
            List {
                // design-r2-play P16: a finished run is a named record. Route on the map first, then the title,
                // "date · place", the stats grid; share + Done stay in the top bar.
                if let route, !route.mappedStops.isEmpty {
                    Section {
                        routeThumbnail(route)
                        replayLink(route)
                    }
                }
                Section {
                    // MP index.wxml:25-29 order: date eyebrow → title → result word.
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: dateAndPlace).font(.subheadline).foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("nativeR2.city.finish.datePlace")
                        Text(verbatim: recordTitle ?? appLocalized(String.LocalizationValue(titleKey), locale: locale))
                            .font(.title2.bold())
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        if let resultWord {
                            Text(verbatim: resultWord).font(.headline).foregroundStyle(.tint)
                                .accessibilityIdentifier("nativeR2.city.finish.result")
                        }
                        if !subtitle.isEmpty {
                            Text(verbatim: subtitle).font(.subheadline).foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                    .padding(.vertical, 4)
                }
                // r17 L12: the next route sits right under the title and share action (top toolbar), as on the mini program.
                if let finishLoop { PlayFinishLoopSections(loop: finishLoop, routeDestination: routeDestination) }
                if !metrics.isEmpty {
                    Section {
                        LazyVGrid(columns: metricColumns(metrics.count, accessibility: typeSize.isAccessibilitySize),
                                  alignment: .leading, spacing: 12) {
                            ForEach(metrics) { metric in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(LocalizedStringKey(metric.id)).font(.caption).foregroundStyle(CYDS.Tone.text2)
                                    Text(verbatim: revealed ? metric.value : Self.zeroed(metric.value))
                                        .font(.title2.bold().monospacedDigit())
                                        .lineLimit(1).minimumScaleFactor(0.7)
                                        .nativeR2RollingNumber(revealed ? 1 : 0)
                                    if let best = metric.personalBest {
                                        Text("playx.finish.puzzleBest \(best)").font(.caption).foregroundStyle(CYDS.Tone.text2).monospacedDigit()
                                    }
                                }
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(Text(LocalizedStringKey(metric.id)))
                                .accessibilityValue(metricAccessibilityValue(metric))
                            }
                        }
                        .padding(.vertical, 4)
                        .accessibilityIdentifier("nativeR2.city.finish.metrics")
                    }
                }
                if let gameEnding {
                    Section("playx.finish.gameEnding") {
                        VStack(alignment: .leading, spacing: 4) {
                            if let title = gameEnding.title { Text(verbatim: title).font(.headline) }
                            if let summary = gameEnding.summary {
                                Text(verbatim: summary).font(.body).foregroundStyle(CYDS.Tone.text2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("playx.finish.gameEnding")
                    }
                }
                if let castEnding { castEnding }
                // Motion r2 R8/R11/R12: mood hero + completion flame at the finish line (P7 moment, under the record).
                MotionR2FinishHeroSection(walkedMeters: walkedMeters, elapsedSeconds: model.clock.elapsedSeconds,
                                          doneCount: doneCount, total: totalCount)
                if let route { CityOrientationLegsSection(route: route) }
                if !medals.isEmpty {
                    // Design pass roam (P8 rewards are objects you keep): each medal is a tile with its name and the
                    // fact behind it, a share exit on the row, and one link to the whole collection below.
                    // MP index.wxml:1511-1513: section 「成就」 opens with the stacked deck 「本次获得 · N 枚」.
                    Section("nativeR2.city.finish.medals") {
                        CYMedalDeck(items: medals)
                            .padding(.vertical, 4)
                            .accessibilityIdentifier("nativeR2.city.finish.medalDeck")
                        ForEach(medals) { medal in medalRow(medal) }
                        if let collectionDestination {
                            NavigationLink { collectionDestination } label: {
                                Label("design.roam.medals.collection", systemImage: "square.grid.2x2")
                            }
                            .accessibilityIdentifier("nativeR2.city.finish.collection")
                        }
                        // c1-P2-13: MP 收尾页成就区「去徽章墙 ›」, when the collection link above is not already shown.
                        if collectionDestination == nil {
                            NavigationLink { FinishBadgeWallDestination() } label: {
                                Label("finish.openBadgeWall", systemImage: "medal")
                            }
                            .accessibilityIdentifier("nativeR2.city.finish.badgeWall")
                        }
                    }
                }
                rankingSection
                // MP pages/play/index.wxml:1457-1474 城市探索: the cumulative-theme milestone rail; no read, no rail.
                if let milestone = model.milestone { PlayMilestoneSection(milestone: milestone) }
                branchPathSection
                photosSection
                if let journalRows, journalRows.contains(where: { $0.opensStory }), doneCount > 0 {
                    // MP index.wxml:1614-1620, recap.js:8: shown once a stop is done.
                    Section {
                        NavigationLink {
                            PlayJournalListView(rows: journalRows, attributes: journalAttributes)
                        } label: {
                            Label("playx.finish.replayJournal", systemImage: "book.pages")
                        }
                        .accessibilityIdentifier("playx.finish.replayJournal")
                    }
                }
                if let scoreDestination {
                    Section {
                        NavigationLink { scoreDestination } label: {
                            LabeledContent {
                                if let scoreRank {
                                    if scoreRank.provisional {
                                        Text("playx.finish.rankProvisional \(scoreRank.rank)").monospacedDigit()
                                    } else {
                                        Text("playTools.boardRank \(scoreRank.rank)").monospacedDigit()
                                    }
                                }
                            } label: {
                                Label("playx.finish.sessionScore", systemImage: "list.number")
                            }
                        }
                        .accessibilityIdentifier("playx.finish.sessionScore")
                    }
                }
                if let reportDestination {
                    Section {
                        NavigationLink { reportDestination } label: {
                            Label("mp.entry.journeyReport", systemImage: "flag.checkered")
                        }
                        .accessibilityIdentifier("medalScreen.secondary")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .cyLiquidCanvas()
            .task { await model.loadMilestone() }
            .navigationTitle(Text(LocalizedStringKey(titleKey)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    shareButton(text: shareText) { Label("nativeR2.city.finish.share", systemImage: "square.and.arrow.up") }
                        .accessibilityIdentifier("medalScreen.share")
                }
                ToolbarItem(placement: .confirmationAction) {
                    CYTextPill("nativeR2.city.done", action: onClose)
                        .accessibilityIdentifier("medalScreen.back")
                }
            }
        }
        .accessibilityIdentifier("medalScreen")
        // G11: the finish summary is plain player black, shown from theme play.
        .cyPlainPlayer()
        .motionR2EdgeGlowOnAppear()
        // P30: the finish moment fires one success haptic when the record is revealed (also under Reduce Motion,
        // where the reveal is instant).
        .cyHaptic(.success, trigger: revealed, where: CYHapticTransition.turnedOn)
        .task { await reveal() }
        .task { await loadBoardOnce() }
        .cySheet(isPresented: Binding(get: { recapShareText != nil }, set: { if !$0 { recapShareText = nil } })) {
            if let recapShareText {
                PlayerShareCardSheet(
                    content: recapCard(recapShareText),
                    titleKey: "playerShare.recapEyebrow",
                    saveKey: "playerShare.session.save",
                    backKey: "nativeR2.city.done"
                )
                .cySheet(detents: [.large])
            }
        }
    }

    /// MP index.wxml:1552-1566 你走过的路: the branch decisions of this run (from → to, time); no record, no block.
    @ViewBuilder private var branchPathSection: some View {
        if let snapshot = model.snapshot {
            let path = PlayBranchHistoryPresentation(snapshot: snapshot)
            if path.state == .recorded {
                Section("playx.finish.branchPath") {
                    ForEach(path.rows) { row in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                if let from = row.fromName {
                                    Text(verbatim: from)
                                    Image(systemName: "arrow.right").font(.caption).foregroundStyle(CYDS.Tone.text2).accessibilityHidden(true)
                                }
                                Text(verbatim: row.toName ?? "—")
                            }
                            if let time = row.time { Text(verbatim: time).font(.caption).foregroundStyle(CYDS.Tone.text2).monospacedDigit() }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .accessibilityIdentifier("playx.finish.branchPath")
            }
        }
    }

    /// MP index.wxml:1599-1605, recap.js:4-7 我的旅途照片: the done stops' photos (at most 12), each with a check.
    @ViewBuilder private var photosSection: some View {
        let photos = model.snapshot.map { Array(PlayRunKeepsakes.photos(in: $0).prefix(12)) } ?? []
        if !photos.isEmpty {
            Section("playx.finish.photos") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CYSpacing.sm) {
                        ForEach(photos) { photo in
                            PlayStationArtwork(image: PlayStationImage(source: photo.url, tier: .station), title: photo.title ?? "",
                                               aspectRatio: 1, cornerRadius: CYRadius.sm)
                                .frame(width: 88, height: 88)
                                .overlay(alignment: .bottomTrailing) {
                                    Image(systemName: "checkmark.circle.fill").symbolRenderingMode(.multicolor)
                                        .padding(4).accessibilityHidden(true)
                                }
                                .accessibilityElement()
                                .accessibilityLabel(Text(verbatim: photo.title ?? ""))
                        }
                    }
                    .padding(.vertical, 4)
                }
                .accessibilityIdentifier("playx.finish.photos")
            }
        }
    }

    /// fix-1128b #16: one automatic ranking read per open; the retry row covers a failure.
    private func loadBoardOnce() async {
        guard model.leaderboard == nil, !loadingBoard else { return }
        loadingBoard = true
        await model.loadEndingAndLeaderboard()
        loadingBoard = false
    }

    /// Recap image card. MP `subpackageJourney/utils/share-card.js` and the play medal-screen 分享战报.
    /// The topic URL is the QR when it is camera-scannable. This screen does not issue a referral token.
    @ViewBuilder private func shareButton<Content: View>(text: String, @ViewBuilder label: () -> Content) -> some View {
        Button { recapShareText = text } label: { label() }
    }

    private func recapCard(_ text: String) -> CYShareCardContent {
        let scan = shareURL.flatMap { PlayerShareScanLink.accepts($0) ? $0 : nil }
        return CYShareCardContent(
            kind: .medal,
            eyebrow: appLocalized("playerShare.recapEyebrow", locale: locale),
            title: text,
            showsPlace: false,
            stats: metrics.map { CYShareStat(appLocalized(String.LocalizationValue($0.id), locale: locale), $0.value) },
            artSeed: text,
            artSymbol: "flag.checkered",
            brand: appLocalized("share.card.brand", locale: locale),
            mpRouteArt: true,
            scanURL: scan
        )
    }

    private func medalRow(_ medal: CYMedalItem) -> some View {
        HStack(spacing: CYSpacing.md) {
            Group {
                if let art = medal.mpDefault, !art.isSprite {
                    art.image.resizable().scaledToFit()
                } else {
                    Image(systemName: medal.systemImage)
                        .font(.title2)
                        .foregroundStyle(.tint)
                        .symbolEffect(.bounce, value: revealed && !reduceMotion)
                }
            }
            .frame(width: 44, height: 44)
            .background(Circle().fill(.tint.opacity(0.12)))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: medal.name).font(.headline)
                if let subtitle = medal.subtitle, !subtitle.isEmpty {
                    Text(verbatim: subtitle).font(.subheadline).foregroundStyle(CYDS.Tone.text2)
                }
            }
            Spacer(minLength: CYSpacing.sm)
            shareButton(text: medal.name + " · " + shareText) {
                Label("nativeR2.city.finish.share", systemImage: "square.and.arrow.up")
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("nativeR2.city.finish.share") + Text(verbatim: " " + medal.name))
            .accessibilityIdentifier("nativeR2.city.finish.medal.share.\(medal.id)")
        }
        .padding(.vertical, 2)
    }

    /// Reduce Motion (or the motion flag off): final values and the whole route at once.
    private func reveal() async {
        guard !revealed else { return }
        celebrateMedals()
        guard NativeR2Flags.motion, !reduceMotion else { revealed = true; await draw.run(reduceMotion: true); return }
        withAnimation(CYMotion.reveal) { revealed = true }
        await draw.run(reduceMotion: reduceMotion)
    }

    /// The finish medals this screen lists, queued once each. Theme badges (`badge-…`) are already queued by the play
    /// screen when the reward receipt lands (`PlayRewardMoments`), so they are skipped here. The id carries the topic,
    /// so reopening the summary never replays a medal (the queue dedupes by id).
    private func celebrateMedals() {
        guard let celebrations else { return }
        let topic = model.snapshot?.result.topicID.map(String.init) ?? "0"
        for medal in medals where !medal.id.hasPrefix("badge-") {
            let art = medal.imageURL.flatMap { $0.hasPrefix("https://") ? $0 : nil }
            celebrations.enqueue(.badge(CYBadgePayload(id: "orient-\(topic)-\(medal.id)", name: medal.name,
                                                       symbol: medal.systemImage, artURL: art)))
        }
    }

    /// The starting frame of a rolling value: every digit reads 0 ("00:12:40" → "00:00:00", "3/8" → "0/8" keeps the total).
    static func zeroed(_ value: String) -> String {
        if let slash = value.firstIndex(of: "/") {
            return zeroed(String(value[..<slash])) + String(value[slash...])
        }
        return String(value.map { $0.isNumber ? "0" : $0 })
    }

    private func routeThumbnail(_ route: PlayRouteMapPresentation) -> some View {
        let points = route.mappedStops.compactMap(\.coordinate).map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
        return Map(initialPosition: .region(CYMapRegion.boundingRegion(coordinates: points)), interactionModes: []) {
            ForEach(route.segments) { segment in
                MapPolyline(coordinates: NativeR2RoutePath.leg(
                    CLLocationCoordinate2D(latitude: segment.start.latitude, longitude: segment.start.longitude),
                    CLLocationCoordinate2D(latitude: segment.end.latitude, longitude: segment.end.longitude),
                    index: route.segments.firstIndex(where: { $0.id == segment.id }) ?? 0,
                    count: route.segments.count, progress: draw.progress))
                    .stroke(CYColor.brand, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
            ForEach(route.mappedStops) { stop in
                if let point = stop.coordinate {
                    Marker(String(stop.order), systemImage: stop.state.symbol,
                           coordinate: CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude))
                }
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .frame(height: 180)
        .listRowInsets(EdgeInsets())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("nativeR2.city.finish.route"))
        .accessibilityAddTraits(.isImage)
    }

    /// Motion r1: the walked legs replayed with draw-on and rolling counters.
    @ViewBuilder private func replayLink(_ route: PlayRouteMapPresentation) -> some View {
        let legs = NativeR2RouteLeg.walked(in: route, locale: locale)
        if NativeR2Flags.motion, !legs.isEmpty {
            NavigationLink {
                NativeR2RouteReplayView(legs: legs, totalSeconds: model.clock.elapsedSeconds, walkedMeters: walkedMeters)
            } label: {
                Label("nativeR2.motion.replay", systemImage: "play.circle")
            }
            .accessibilityIdentifier("nativeR2.motion.replay.open")
        }
    }

    /// S14 ranking (Game Center leaderboard rows): my row pinned first, then the list.
    @ViewBuilder private var rankingSection: some View {
        if let board = model.leaderboard {
            Section("nativeR2.city.finish.me") {
                rankRow(rank: board.me.rank, name: nil, score: board.me.score, mine: true)
            }
            Section("playx.leaderboard") {
                if board.entries.isEmpty {
                    CYEmptyState(systemImage: "list.number", "nativeR2.city.finish.boardEmpty")
                }
                ForEach(board.entries) { row in
                    rankRow(rank: row.rank, name: row.name, score: row.score, mine: row.id == board.me.id)
                }
            }
            .motionR2RankMoves(board.entries.map(\.id))
            .accessibilityIdentifier("nativeR2.city.finish.board")
        } else {
            Section {
                if model.leaderboardUnavailable, !loadingBoard {
                    Text("playx.leaderboard.unavailable")
                        .font(.footnote)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("playx.leaderboard.unavailable")
                }
                Button {
                    loadingBoard = true
                    Task { await model.loadEndingAndLeaderboard(); loadingBoard = false }
                } label: {
                    HStack {
                        if model.leaderboardUnavailable, !loadingBoard { Label("action.retry", systemImage: "arrow.clockwise") }
                        else { Label("playx.results.load", systemImage: "list.number") }
                        Spacer()
                        if loadingBoard { ProgressView() }
                    }
                }
                .disabled(loadingBoard)
                .accessibilityIdentifier("playx.results.load")
            }
        }
    }

    private func rankRow(rank: Int?, name: String?, score: Int, mine: Bool) -> some View {
        HStack {
            Group {
                if NativeR2Flags.motion2 {
                    MotionR2RankText(rank: rank) // R14
                } else {
                    Text(verbatim: rank.map(String.init) ?? "—").monospacedDigit()
                }
            }
            .frame(minWidth: 32, alignment: .leading)
            if mine, name == nil {
                Text("playx.leaderboard.me")
            } else if let name, !name.isEmpty {
                Text(verbatim: name)
            } else {
                Text("playx.player.unnamed")
            }
            if mine { Image(systemName: "person.fill").foregroundStyle(.tint).accessibilityHidden(true) }
            Spacer()
            Text(verbatim: String(score)).monospacedDigit().foregroundStyle(CYDS.Tone.text2)
        }
    }
}

/// mp-journey r3: the 本局成绩 rank on the finish sheet (MP `sessStats.rank` / `provisional`).
struct CityOrientationScoreRank: Equatable {
    let rank: Int
    let provisional: Bool
}

/// MP play-milestone.js + pages/play/index.wxml:1461-1473: 「你已完成第 N 个主题」, the next-tier line and a rail over
/// 1 / 5 / 10 / 30 / 100 with past / current / future tiers.
@MainActor struct PlayMilestoneSection: View {
    let milestone: PlayMilestone
    @Environment(\.locale) private var locale
    var body: some View {
        Section("playMilestone.section") {
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                Text(verbatim: milestone.title).font(.body.weight(.medium))
                Text(verbatim: milestone.nextText).font(.subheadline).foregroundStyle(CYDS.Tone.text2)
                ProgressView(value: Double(milestone.progress), total: 100)
                    .tint(CYColor.brand)
                    .accessibilityHidden(true)
                HStack {
                    ForEach(milestone.tiers, id: \.value) { tier in
                        Text(verbatim: String(tier.value))
                            .font(.caption.weight(tier.state == .current ? .bold : .regular))
                            .monospacedDigit()
                            .foregroundStyle(tier.state == .future ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.primary))
                        if tier.value != milestone.tiers.last?.value { Spacer(minLength: 0) }
                    }
                }
                .accessibilityHidden(true)
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: appJoinedPair(milestone.title, milestone.nextText, locale: locale)))
            .accessibilityIdentifier("playMilestone.rail")
        }
    }
}

/// MP pages/play/index.wxml:1492-1496 `gameModule.story.ending`: the 本局结局 title and summary.
struct PlayFinishGameEnding: Equatable {
    let title: String?
    let summary: String?
    init?(story: PlayWireValue?) {
        guard let ending = story?["ending"].object else { return nil }
        let title = ending["title"]?.text?.trimmingCharacters(in: .whitespacesAndNewlines)
        let summary = (ending["summary"]?.text ?? ending["text"]?.text)?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.title = title?.isEmpty == false ? title : nil
        self.summary = summary?.isEmpty == false ? summary : nil
        if self.title == nil && self.summary == nil { return nil }
    }
}

/// c1-P2-13: the same badge wall the POI medal screen opens (`ObjectBadgeWallView`), read through the session.
@MainActor private struct FinishBadgeWallDestination: View {
    @EnvironmentObject private var session: AppSession
    var body: some View {
        ObjectBadgeWallView(reader: session.profileReader, media: session.makeObjectCardImageLoader(), focusBadgeCode: nil)
    }
}
