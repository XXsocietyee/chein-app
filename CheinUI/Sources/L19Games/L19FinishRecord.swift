import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// The play result read back from the server (L07): `GET /api/play/player-journey/report` for the play's
// activity / topic, the same run report the old settle page read. The app maps it in
// `App/CheinDataL19FinishLive.swift`. Reading it never finishes a run, grants a reward or ranks anyone, and the
// same run reads the same on every device. Unknown values stay nil and are left out, never shown as 0.

/// One station the run completed, as the server lists it.
public struct L19FinishStamp: Sendable, Equatable {
    public let id: String
    public let name: String
    /// How the server says the station was finished; nil when it does not say (a station without a puzzle).
    public let way: Way?
    /// Puzzle score out of 100; nil when the station is not scored, never 0.
    public let score: Int?

    public enum Way: Sendable, Equatable {
        case solved, revealed, skipped
    }

    public init(id: String, name: String, way: Way?, score: Int?) {
        self.id = id
        self.name = name
        self.way = way
        self.score = score
    }

    public init(id: String, name: String, assisted: Bool) {
        self.init(id: id, name: name, way: assisted ? .revealed : .solved, score: nil)
    }

    /// 解开 · 70/100, with only the parts the server sent; empty when it sent neither.
    func result(_ lang: CheinLang) -> String {
        let word: CheinCopy?
        switch way {
        case .solved: word = L19LiveCopy.solved
        case .revealed: word = L19FinishCopy.revealed
        case .skipped: word = L19FinishCopy.skipped
        case nil: word = nil
        }
        return [word?.text(lang), score.map { "\($0)/100" }].compactMap { $0 }.joined(separator: " · ")
    }
}

public struct L19FinishRecord: Sendable, Equatable {
    public enum Outcome: Sendable, Equatable {
        case cleared, assisted, ended, inProgress
    }

    public let outcome: Outcome
    public let dateText: String?
    /// "3/5" completed stations.
    public let stationsText: String?
    public let elapsedText: String?
    public let score: Int?
    public let rank: Int?
    /// Completion XP from the server's award row; nil while the report does not carry it.
    public let earnedXP: Int?
    public let medalName: String?
    public let endingQuote: String?
    public let stamps: [L19FinishStamp]
    public let topicID: Int?

    public init(outcome: Outcome, dateText: String?, stationsText: String?, elapsedText: String?, score: Int?, rank: Int?,
                earnedXP: Int?, medalName: String?, endingQuote: String?, stamps: [L19FinishStamp], topicID: Int?) {
        self.outcome = outcome
        self.dateText = dateText
        self.stationsText = stationsText
        self.elapsedText = elapsedText
        self.score = score
        self.rank = rank
        self.earnedXP = earnedXP
        self.medalName = medalName
        self.endingQuote = endingQuote
        self.stamps = stamps
        self.topicID = topicID
    }
}

extension L19FinishRecord {
    /// `finish(ended)` shows the lit count alone: "3/5" → "3"; a text without a total stays as it is.
    var litText: String? {
        guard let stationsText else { return nil }
        let count = stationsText.prefix { $0 != "/" }.trimmingCharacters(in: .whitespaces)
        return count.isEmpty ? stationsText : count
    }
}

@MainActor
public protocol L19FinishRecordData: AnyObject {
    /// `.empty`: the server has no result for this play; `.failed`: network or server trouble, retryable.
    func l19FinishRecord(scope: L19PlayScope) async -> CheinLoad<L19FinishRecord>
}

/// play-session 通关 / 已结束 for a live play: the server record, not the embedded game's local score, in the order of
/// play-session.js `finish(ended)` with only the parts the record carries (no map, distance, best, rank, quotes or
/// next trip). Without a provider or a record it keeps the read's one-line summary.
struct L19FinishRecordView: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    let ended: Bool
    let summary: String
    /// CheinHost samples only (L19LiveSamples): a fixed record and a bundled picture; nothing is read.
    var sample: L19FinishRecord? = nil
    var samplePicture: String? = nil
    @State private var phase: CheinLoad<L19FinishRecord> = .loading
    @State private var ending: CheinLoad<L19FinishEnding> = .loading
    @State private var route: CheinLoad<L19FinishRoute> = .loading
    @State private var replay = L19ReplayOffer.hidden
    @State private var canPost = false
    /// The open part of the ending (the app's own page).
    @State private var opened: L19FinishSheetRef?
    /// 旅程手记, the run's own page from the tools of the play.
    @State private var openedTool: L19LiveTool?
    /// The letter's 去广场: the square opens once the letter has gone.
    @State private var squareWanted = false
    @State private var askingReplay = false
    /// The result picture did not reach Photos: post without it, or not at all.
    @State private var askingPlainPost = false

    var body: some View {
        Group {
            switch phase {
            case .loading:
                ZStack(alignment: .topLeading) {
                    VStack(spacing: CheinSpace.cardGap) {
                        L19BlockSkeleton(height: CheinSpace.rowHeight * 3)
                        L19BlockSkeleton(height: CheinSpace.rowHeight * 2)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(L19LiveCopy.loading.text(lang)))
                    .padding(CheinSpace.side)
                    .padding(.top, CheinSpace.rowHeight)
                    CheinBackButton { model.back() }
                        .padding(CheinSpace.side)
                }
            case .loaded(let record):
                content(record)
            case .empty:
                mask(retry: false)
            case .failed:
                mask(retry: true)
            }
        }
        // Every state above draws something, so the reads always run (never on a part that is not there yet).
        .task(id: L19PlayScope.from(params: model.routeParams)) { await load() }
        .task(id: L19PlayScope.from(params: model.routeParams)) { await loadEnding() }
        .task(id: L19PlayScope.from(params: model.routeParams)) { await loadRoute() }
        .task(id: L19PlayScope.from(params: model.routeParams)) { await loadReplay() }
        .sheet(item: $opened, onDismiss: sheetClosed) { ref in
            L19FinishSheet(ref: ref) { opened = nil }
        }
        .sheet(item: $openedTool) { tool in
            if let scope = model.livePlay?.scope {
                L19FinishToolSheet(scope: scope, tool: tool) { openedTool = nil }
                    .environmentObject(model)
            }
        }
        .alert(L19FinishCopy.replayTitle.text(lang), isPresented: $askingReplay) {
            Button(L19FinishCopy.replayStart.text(lang)) { Task { await playAgain() } }
            Button(L19FinishCopy.cancel.text(lang), role: .cancel) {}
        } message: {
            Text(L19FinishCopy.replayMessage.text(lang))
        }
        .alert(L19FinishCopy.pictureNotSaved.text(lang), isPresented: $askingPlainPost) {
            Button(L19FinishCopy.postPlain.text(lang)) { model.go("post-compose") }
            Button(L19FinishCopy.cancel.text(lang), role: .cancel) {}
        }
    }

    /// The live data and the play it is asked about; nil on the samples and without a provider.
    private var live: (data: L19GamesData, scope: L19PlayScope)? {
        guard sample == nil, let scope = L19PlayScope.from(params: model.routeParams), let data = CheinData.resolve(L19GamesData.self) else { return nil }
        return (data, scope)
    }

    private func loadEnding() async {
        guard let live else { ending = .empty; return }
        ending = .loading
        let next = await live.data.l19FinishEnding(scope: live.scope)
        guard !Task.isCancelled, L19PlayScope.from(params: model.routeParams) == live.scope else { return }
        ending = next
    }

    private func loadRoute() async {
        guard let live else { route = sampleRoute; return }
        route = .loading
        let next = await live.data.l19FinishRoute(scope: live.scope)
        guard !Task.isCancelled, L19PlayScope.from(params: model.routeParams) == live.scope else { return }
        route = next
    }

    private func loadReplay() async {
        guard let live else {
            canPost = sample != nil
            replay = sample != nil ? .offered : .hidden
            return
        }
        canPost = live.data.l19CanPost
        let next = await live.data.l19ReplayOffer(scope: live.scope)
        guard !Task.isCancelled, L19PlayScope.from(params: model.routeParams) == live.scope else { return }
        replay = next
    }

    private func playAgain() async {
        await model.playAgain()
        if model.replayNote != .started { await loadReplay() }
    }

    /// CheinHost samples only: the design's 附近下一程.
    private var sampleRoute: CheinLoad<L19FinishRoute> {
        #if DEBUG
        guard sample != nil, CheinData.samplesAllowed else { return .empty }
        return .loaded(L19FinishRoute(target: .topic(9913601), title: lang == .en ? "Seven Letters" : "七封信",
                                      detail: lang == .en ? "Shanghai · 100 min" : "上海 · 100 分钟", cover: nil))
        #else
        return .empty
        #endif
    }

    private func open(_ part: L19FinishPart) {
        guard let live, let page = live.data.l19FinishPage(scope: live.scope, part: part, toSquare: { squareWanted = true }) else {
            model.report(L19FinishCopy.endingFailed, haptic: .error)
            return
        }
        opened = L19FinishSheetRef(part: part, page: page)
    }

    private func sheetClosed() {
        guard squareWanted else { return }
        squareWanted = false
        model.go("square")
    }

    /// 发到广场: the result picture goes to Photos first (the page's own export and its permission question), then the
    /// post editor opens at its photo picker, so the player adds it there. Nothing is posted from here.
    private func post(_ picture: L19SharePicture.Made?) {
        guard !model.savingPicture else { return }
        #if os(iOS)
        guard let png = picture?.png else { askingPlainPost = true; return }
        model.savingPicture = true
        Task { @MainActor in
            let saved = await L19GamePicture.save(png)
            model.savingPicture = false
            if saved == .saved { model.go("post-compose", params: ["photo": "1"]) } else { askingPlainPost = true }
        }
        #else
        askingPlainPost = true
        #endif
    }

    private func load() async {
        if let sample {
            phase = .loaded(sample)
            return
        }
        guard let scope = L19PlayScope.from(params: model.routeParams),
              let data = CheinData.resolve(L19FinishRecordData.self) else {
            phase = .empty
            return
        }
        phase = .loading
        let next = await data.l19FinishRecord(scope: scope)
        guard !Task.isCancelled, L19PlayScope.from(params: model.routeParams) == scope else { return }
        phase = next
    }

    private func mask(retry: Bool) -> some View {
        L19Mask(
            message: summary,
            primary: L19Copy.myHistory.text(lang),
            primaryAction: { model.go("participation-list") },
            secondary: (retry ? L19Copy.reload : L19Copy.back).text(lang),
            secondaryAction: { if retry { Task { await load() } } else { model.back() } },
            back: { model.back() }
        )
    }

    private func content(_ record: L19FinishRecord) -> some View {
        let title = model.livePlay?.title.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let link = shareLink(record)
        let outcome = outcomeCopy(record.outcome).text(lang)
        let key = [title, outcome, record.stationsText ?? "", record.elapsedText ?? "", record.score.map { "\($0)" } ?? ""].joined(separator: "|")
        return L19CardPicture(key: key, ground: CheinColor.ground) {
            L19FinishResultCard(title: title, outcome: outcome, record: record)
        } content: { picture in
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    topBar(title: title, picture: picture, link: link)
                    lastChapterPicture
                    pictureRow(title: title, picture: picture, link: link)
                    heading(record, title: title, outcome: outcome)
                    L19FinishNumbers(record: record)
                    if let scope = model.livePlay?.scope, let card = L19LiveTools.page(scope, .xmasCard) { card }
                    if let scope = model.livePlay?.scope, let tags = L19LiveTools.page(scope, .lifeTags) { tags }
                    if let scope = model.livePlay?.scope, let score = L19LiveTools.page(scope, .score) { score }
                    details(record)
                    // Every chapter the run opened, to read again (its cover: L19LivePlayGate).
                    L19ChapterSection(chapters: Self.readable(model.livePlay?.chapters ?? []), showsDone: false)
                    readState
                    actions(picture: picture)
                    if case .loaded(let next) = route {
                        L19FinishRouteCard(route: next)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
            }
            .background(CheinColor.settingsGround)
            .safeAreaInset(edge: .bottom, spacing: 0) { dock }
        }
    }

    /// `finish(ended)` top: back on the left, share on the right.
    private func topBar(title: String, picture: L19SharePicture.Made?, link: String?) -> some View {
        CheinPageRow {
            shareButton(title: title, picture: picture, link: link, glass: false)
        } row: {
            HStack {
                CheinBackButton { model.back() }
                    .background(.ultraThinMaterial, in: Circle())
                Spacer(minLength: CheinSpace.side)
                shareButton(title: title, picture: picture, link: link, glass: true)
            }
            .frame(minHeight: CheinSpace.rowHeight)
        }
    }

    /// `glass`: the drawn row's own circle; in the system bar the system draws the glass.
    private func shareButton(title: String, picture: L19SharePicture.Made?, link: String?, glass: Bool) -> some View {
        L19FinishShareButton(preview: title, picture: picture, link: link) {
            Image(systemName: "square.and.arrow.up")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background { if glass { Circle().fill(.ultraThinMaterial) } }
        }
        .buttonStyle(L19Press())
        .accessibilityLabel(Text(L19Copy.share.text(lang)))
    }

    /// The last chapter's picture as the card, only when there is one.
    @ViewBuilder
    private var lastChapterPicture: some View {
        if let samplePicture {
            pictureFrame(CheinPicture(samplePicture))
        } else if let url = model.livePlay?.lastChapterPicture {
            pictureFrame(CheinRemotePicture(url: url, fill: CheinColor.raised, ink: CheinColor.textSecondary))
        }
    }

    private func pictureFrame(_ image: some View) -> some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: L19LiveMetric.finishPictureHeight)
            .overlay { image }
            .clipShape(CheinRadius.continuous(L19LiveMetric.cardRadius))
            .accessibilityHidden(true)
    }

    /// 保存图片 | 分享: the result card as a picture (L19FinishResultCard), the share with the topic link when there is one.
    private func pictureRow(title: String, picture: L19SharePicture.Made?, link: String?) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinSpace.side))
            : AnyLayout(HStackLayout(spacing: CheinSpace.side))
        return layout {
            CheinButton(L19Copy.saveImage.text(lang), kind: .secondary, enabled: !model.savingPicture, haptic: .light,
                        identifier: "play.finish.save") {
                model.savePicture(picture)
            }
            L19FinishShareButton(preview: title, picture: picture, link: link) {
                Text(L19Copy.share.text(lang))
            }
            .buttonStyle(L19CapsuleStyle())
            .accessibilityIdentifier("play.finish.share")
        }
    }

    /// date · play title, then the large title with the pill 已通关 / 已结束.
    private func heading(_ record: L19FinishRecord, title: String, outcome: String) -> some View {
        let line = [record.dateText, title.isEmpty ? nil : title].compactMap { $0 }.joined(separator: " · ")
        let cleared = record.outcome == .cleared || record.outcome == .assisted
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinSpace.side / 2))
            : AnyLayout(HStackLayout(alignment: .lastTextBaseline, spacing: CheinSpace.side))
        return VStack(alignment: .leading, spacing: CheinSpace.side / 2) {
            if !line.isEmpty {
                L19Text(text: line, style: .footnote, color: CheinColor.textSecondary)
            }
            layout {
                L19Text(text: title.isEmpty ? outcome : title, style: .title1, weight: .bold)
                    .accessibilityAddTraits(.isHeader)
                Text(outcome)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(cleared ? CheinColor.primaryText : CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, L19LiveMetric.pillSide)
                    .frame(minHeight: L19LiveMetric.barPillHeight)
                    .background(cleared ? CheinColor.primaryFill : CheinColor.raised,
                                in: CheinRadius.continuous(L19LiveMetric.pillRadius))
                    .accessibilityIdentifier("play.finish.outcome")
            }
        }
        .padding(.top, CheinSpace.side / 2)
    }

    /// 本局结局, 每一站 and 城市探索, each only when the record carries it.
    @ViewBuilder
    private func details(_ record: L19FinishRecord) -> some View {
        if let quote = record.endingQuote {
            L19Card {
                L19Text(text: L19Copy.thisEnding.text(lang), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                L19Text(text: quote, style: .body)
            }
        }
        if !record.stamps.isEmpty {
            L19SectionTitle(text: L19Copy.everyStop.text(lang))
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(record.stamps, id: \.id) { stamp in
                    L19FinishRow(name: stamp.name, value: stamp.result(lang))
                }
            }
        }
        let xp = record.earnedXP.flatMap { $0 > 0 ? $0 : nil }
        if xp != nil || record.medalName != nil {
            L19SectionTitle(text: L19Copy.cityExplore.text(lang))
                .accessibilityAddTraits(.isHeader)
            L19Card {
                if let xp {
                    L19Text(text: L19LiveCopy.explore(xp, lang: lang), style: .body, weight: .semibold)
                }
                if let medal = record.medalName {
                    L19Text(text: "\(L19LiveCopy.medal.text(lang)) · \(medal)", style: .footnote, color: CheinColor.textSecondary)
                }
            }
        }
    }

    /// Reading the ending and the next route, and what could not be read, each with its own 重试.
    @ViewBuilder
    private var readState: some View {
        if isLoading(ending) || isLoading(route) {
            HStack(spacing: CheinSpace.side) {
                ProgressView()
                L19Text(text: L19FinishCopy.reading.text(lang), style: .footnote, color: CheinColor.textSecondary)
            }
            .frame(minHeight: CheinHit.minimum)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("play.finish.reading")
        }
        if endingFailed {
            L19Banner(text: failure(L19FinishCopy.endingFailed), tone: CheinColor.destructive, icon: "exclamationmark.triangle",
                      actionTitle: L19Copy.retry.text(lang)) { Task { await loadEnding() } }
                .accessibilityIdentifier("play.finish.ending.failed")
        }
        if case .failed = route {
            L19Banner(text: failure(L19FinishCopy.routeFailed), tone: CheinColor.destructive, icon: "exclamationmark.triangle",
                      actionTitle: L19Copy.retry.text(lang)) { Task { await loadRoute() } }
                .accessibilityIdentifier("play.finish.route.failed")
        }
    }

    private func isLoading<Value>(_ load: CheinLoad<Value>) -> Bool {
        if case .loading = load { return true }
        return false
    }

    private var endingFailed: Bool {
        switch ending {
        case .failed: return true
        case .loaded(let value): return value.letterFailed
        case .loading, .empty: return false
        }
    }

    /// Without a network the run itself is the last good read, so that is the reason given.
    private func failure(_ copy: CheinCopy) -> String {
        (model.livePlay?.showsLastGoodRead == true ? L19FinishCopy.offline : copy).text(lang)
    }

    /// `ui.group`: the ending's pages, 我的游玩记录, 发到广场 and 再玩一次, each only when it can be opened.
    private func actions(picture: L19SharePicture.Made?) -> some View {
        VStack(spacing: 0) {
            if case .loaded(let value) = ending {
                if value.letter { row(L19FinishCopy.letter, detail: L19FinishCopy.letterDetail, id: "play.finish.letter") { open(.letter) } }
                if value.record { row(L19FinishCopy.record, id: "play.finish.record") { open(.record) } }
                if value.archive { row(L19FinishCopy.archive, id: "play.finish.archive") { open(.archive) } }
            }
            if let journal {
                row(journal.title, detail: journal.subtitle, id: "play.finish.journal") { openedTool = journal }
            }
            if canPost {
                row(L19FinishCopy.post, detail: L19FinishCopy.postDetail, id: "play.finish.post") { post(picture) }
                    .disabled(model.savingPicture)
            }
            CheinRow(L19Copy.myHistory.text(lang)) { model.go("participation-list") }
                .accessibilityIdentifier("play.finish.history")
            replayRow
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.top, CheinSpace.side)
    }

    /// A row with its hairline under it; 我的游玩记录 always follows.
    private func row(_ title: CheinCopy, detail: CheinCopy? = nil, id: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            CheinRow(title.text(lang), subtitle: detail?.text(lang), action: action)
                .accessibilityIdentifier(id)
            hairline
        }
    }

    private var hairline: some View {
        CheinColor.separator.frame(height: 1).padding(.leading, CheinSpace.side).accessibilityHidden(true)
    }

    @ViewBuilder
    private var replayRow: some View {
        if model.replayBusy {
            hairline
            HStack(spacing: CheinSpace.side) {
                ProgressView()
                L19Text(text: L19FinishCopy.replayBusy.text(lang), style: .body, color: CheinColor.textSecondary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .accessibilityElement(children: .combine)
        } else if model.replayNote == .started {
            // The server confirmed the new run, but this read still shows the finished one.
            hairline
            CheinRow(L19FinishCopy.replayStarted.text(lang), subtitle: L19Copy.reload.text(lang)) { Task { await model.loadLivePlay() } }
                .accessibilityIdentifier("play.finish.replay.open")
        } else if replay == .unconfirmed || model.replayNote == .unconfirmed {
            hairline
            CheinRow(L19FinishCopy.replayUnconfirmed.text(lang), subtitle: L19FinishCopy.replayCheck.text(lang)) { Task { await playAgain() } }
                .accessibilityIdentifier("play.finish.replay.check")
        } else if replay == .offered {
            hairline
            CheinRow(L19Copy.playAgain.text(lang), subtitle: model.replayNote == .failed ? L19FinishCopy.replayFailed.text(lang) : nil) { askingReplay = true }
                .accessibilityIdentifier("play.finish.replay")
        } else if model.replayNote == .failed {
            hairline
            L19Text(text: L19FinishCopy.replayFailed.text(lang), style: .footnote, color: CheinColor.textSecondary)
                .padding(CheinSpace.side)
        }
    }

    /// The chapters worth opening after the run: open, with more than a name.
    nonisolated static func readable(_ chapters: [L19PlayChapter]) -> [L19PlayChapter] {
        chapters.filter { $0.open && $0.canBeRead }
    }

    /// 旅程手记 while the run has stops to show; read in the body, as the tools sheet of the play reads it.
    private var journal: L19LiveTool? {
        guard live != nil, let scope = model.livePlay?.scope else { return nil }
        return L19LiveTools.tools(scope, registration: nil).first { $0.id == .journal }
    }

    /// What 查看成绩 hands to journey-report: this play's own id, and the registration when the opener knew it
    /// (its 同行席位 row).
    nonisolated static func reportParams(_ params: [String: String]) -> [String: String] {
        params.filter { ["activityId", "topicId", "registrationId"].contains($0.key) }
    }

    /// `finish(ended)`'s dock. Cleared: 查看成绩 (journey-report for this play's own id) over a plain 继续 (back).
    /// Ended, or no play to report on: 继续 alone.
    private var dock: some View {
        let report = Self.reportParams(model.routeParams)
        let scoped = L19PlayScope.from(params: model.routeParams) != nil || sample != nil
        return VStack(spacing: CheinSpace.side / 2) {
            if scoped, !ended {
                CheinButton(L19Copy.viewScore.text(lang), haptic: .light, identifier: "play.finish.report") {
                    model.go("journey-report", params: report)
                }
                Button { model.back() } label: {
                    Text(L19Copy.continueWalk.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L19Press())
                .accessibilityIdentifier("play.finish.continue")
            } else {
                CheinButton(L19Copy.continueWalk.text(lang), haptic: .light, identifier: "play.finish.continue") {
                    model.back()
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.side / 2)
        // K3: the kit fade behind the dock; it covers the dock's own top padding first.
        .cheinBottomFade(overlapping: CheinSpace.side / 2)
    }

    private func outcomeCopy(_ outcome: L19FinishRecord.Outcome) -> CheinCopy {
        switch outcome {
        case .cleared: return L19Copy.cleared
        case .assisted: return CheinCopy(zh: "提示通关", en: "Cleared with help")
        case .ended, .inProgress: return ended || outcome == .ended ? L19Copy.ended : CheinCopy(zh: "进行中", en: "In progress")
        }
    }

    /// Topic link from `QUESTIFY_SHARE_BASE_URL`; nil (no share button) while unset. Carries no run, place or phone.
    private func shareLink(_ record: L19FinishRecord) -> String? {
        var scoped: Int?
        if case .topic(let id) = L19PlayScope.from(params: model.routeParams) { scoped = id }
        guard let topic = record.topicID ?? scoped else { return nil }
        return CheinShareLink.link("pages/topic/index/index?id=\(topic)")
    }
}

/// What the last 再玩一次 came to (`L19Session.playAgain`).
enum L19ReplayNote: Equatable {
    case started, unconfirmed, failed
}

/// One open part of the ending with the app's page for it.
struct L19FinishSheetRef: Identifiable {
    let part: L19FinishPart
    let page: AnyView
    var id: String { part.rawValue }
}

/// The app's page for one part of the ending. The letter brings its own stack and 完成; the others get a bar with Close.
/// The ticket card (`L19LivePlayGate`) opens the kept chapters in it too.
struct L19FinishSheet: View {
    let ref: L19FinishSheetRef
    let close: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            if ref.part == .letter {
                ref.page
            } else {
                CheinNavigationRoot {
                    ref.page
                        .navigationTitle((ref.part == .archive ? L19FinishCopy.archive : L19FinishCopy.record).text(lang))
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { L19FinishClose(close: close) }
                        }
                }
            }
        }
        .cheinOwnsNavigation()
        .presentationDetents([.large])
    }
}

/// One of the play's own tool pages over the finish page, in a stack with Close.
struct L19FinishToolSheet: View {
    let scope: L19PlayScope
    let tool: L19LiveTool
    let close: () -> Void

    var body: some View {
        CheinNavigationRoot {
            L19LiveToolPage(scope: scope, tool: tool.id, title: tool.title)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { L19FinishClose(close: close) }
                }
        }
        .cheinOwnsNavigation()
        .presentationDetents([.large])
    }
}

struct L19FinishClose: View {
    let close: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            Button(role: .close, action: close)
        } else {
            Button(L19LiveCopy.close.text(lang), action: close)
        }
    }
}

/// `finish(ended)`'s 附近下一程: the route's own page through the router (topic-detail or activity-detail). It shows no
/// price; the page it opens does.
struct L19FinishRouteCard: View {
    let route: L19FinishRoute
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    /// `finish(ended)`: the 84 pt cover, 12 pt corners.
    private let coverSide: CGFloat = 84

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            L19SectionTitle(text: L19FinishCopy.next(route.target).text(lang))
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, CheinSpace.side / 2)
            Button {
                let target = Self.page(route.target)
                model.go(target.id, params: target.params)
            } label: {
                card
            }
            .buttonStyle(L19Press())
            .accessibilityIdentifier("play.finish.route")
        }
    }

    static func page(_ target: L19FinishRoute.Target) -> (id: String, params: [String: String]) {
        switch target {
        case .topic(let id): return ("topic-detail", ["id": String(id)])
        case .activity(let id): return ("activity-detail", ["id": String(id)])
        }
    }

    private var card: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: L19LiveMetric.pillSide))
            : AnyLayout(HStackLayout(alignment: .center, spacing: L19LiveMetric.pillSide))
        return layout {
            if let cover = route.cover {
                CheinRemotePicture(url: cover, fill: CheinColor.raised, ink: CheinColor.textSecondary)
                    .frame(width: coverSide, height: coverSide)
                    .clipShape(CheinRadius.continuous(L19LiveMetric.pillRadius))
            }
            VStack(alignment: .leading, spacing: L19LiveMetric.lineGap) {
                L19Text(text: route.title ?? L19FinishCopy.untitled.text(lang), style: .body, weight: .semibold)
                if let detail = route.detail {
                    L19Text(text: detail, style: .footnote, color: CheinColor.textSecondary)
                }
                if let meters = route.distanceMeters, let line = L19FinishCopy.distance(meters) {
                    L19Text(text: line.text(lang), style: .footnote, color: CheinColor.textSecondary)
                }
            }
            if !typeSize.isAccessibilitySize {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .contentShape(CheinRadius.continuous(CheinRadius.card))
        .accessibilityElement(children: .combine)
    }
}

enum L19FinishCopy {
    static let reading = CheinCopy(zh: "正在读取结局和下一条路线", en: "Loading the ending and next route")
    static let endingFailed = CheinCopy(zh: "结局加载失败", en: "Couldn't load the ending")
    static let routeFailed = CheinCopy(zh: "下一条路线加载失败", en: "Couldn't load the next route")
    static let offline = CheinCopy(zh: "当前没有网络", en: "You're offline")
    static let letter = CheinCopy(zh: "你的城市故事", en: "Your city story")
    static let letterDetail = CheinCopy(zh: "阅读结局，保存足迹卡", en: "Read the ending and keep its card")
    static let record = CheinCopy(zh: "旅程结局", en: "Journey ending")
    static let archive = CheinCopy(zh: "故事存档", en: "Story archive")
    static let readChapters = CheinCopy(zh: "查看已解锁章节", en: "Read unlocked chapters")
    static let post = CheinCopy(zh: "发到广场", en: "Post the result")
    static let postDetail = CheinCopy(zh: "成绩图先存到相册，再在编辑器里添加", en: "Saves the result picture to Photos so you can add it")
    static let pictureNotSaved = CheinCopy(zh: "成绩图未保存到相册", en: "The result picture wasn't saved")
    static let postPlain = CheinCopy(zh: "不带图片发帖", en: "Post without it")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let replayTitle = CheinCopy(zh: "再玩一次？", en: "Play again?")
    static let replayMessage = CheinCopy(zh: "将开始新的一局，本局记录会保留。", en: "This starts a new run. The record of this one is kept.")
    static let replayStart = CheinCopy(zh: "开始新一局", en: "Start a new run")
    static let replayBusy = CheinCopy(zh: "正在开始新的一局", en: "Starting a new run")
    static let replayStarted = CheinCopy(zh: "新的一局已开始", en: "Your new run has started")
    static let replayUnconfirmed = CheinCopy(zh: "新的一局待确认", en: "New run not confirmed yet")
    static let replayCheck = CheinCopy(zh: "查询结果", en: "Check again")
    static let replayFailed = CheinCopy(zh: "未能开始，请稍后重试", en: "Couldn't start. Try again later")
    static let revealed = CheinCopy(zh: "看了答案", en: "Answer shown")
    static let skipped = CheinCopy(zh: "跳过", en: "Skipped")
    static let untitled = CheinCopy(zh: "推荐路线", en: "Suggested route")

    static func next(_ target: L19FinishRoute.Target) -> CheinCopy {
        switch target {
        case .topic: return CheinCopy(zh: "下一条路线", en: "Next route")
        case .activity: return CheinCopy(zh: "附近下一程", en: "Another route nearby")
        }
    }

    /// Measured from the run's last located stop, never from the phone.
    static func distance(_ meters: Double) -> CheinCopy? {
        guard meters.isFinite, meters >= 0, meters < 1e7 else { return nil }
        if meters >= 1000 {
            let km = String(format: "%.1f", meters / 1000)
            return CheinCopy(zh: "离最后一站 \(km) 公里", en: "\(km) km from your last stop")
        }
        let whole = Int(meters.rounded())
        return CheinCopy(zh: "离最后一站 \(whole) 米", en: "\(whole) m from your last stop")
    }
}
