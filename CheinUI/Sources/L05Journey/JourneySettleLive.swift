import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute
#if canImport(UIKit)
import UIKit
#endif

/// journey-settle on live data (`L05JourneySettleData`). Layout, order and texts are the approved page's
/// (`JourneySettlePage`: R4 summary → 排行榜 → 评价 → 分享); every value is the server's. A part the server did not
/// send is left out, never filled.
struct JourneySettleLivePage: View {
    let provider: any L05JourneySettleData
    let ask: JourneySettleAsk?
    /// The step the page opens on: `normal` in the app; the `@live` pictures open other steps.
    var start: Step = .normal
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var scenePhase
    @ScaledMetric(relativeTo: .title) private var starSize: CGFloat = 32
    @State private var run: (any L05SettleRun)?
    @State private var openedEpoch: Int?
    /// The app went to the background with this page open.
    @State private var left = false
    /// The server said 这一局还没结束: a read again that is on its way, or that fails, keeps the page.
    @State private var unfinished = false
    @State private var step: Step = .normal
    /// The steps gone through, for the way back.
    @State private var trail: [Step] = []
    @State private var thanksShown = false
    @State private var covers: [L05Cover] = []
    @State private var toast: CheinCopy?
    @State private var sealLanded = false
    @State private var sealTaps = 0
    @State private var shownScore = 0.0
    @State private var successes = 0
    @State private var warnings = 0

    // Rating draft. Cleared when the page reads another run or another account.
    @State private var stars = 0
    @State private var dims = [0, 0, 0]
    @State private var tags: Set<Int> = []
    @State private var spoiler = false
    @State private var review = ""
    @State private var missingNote: L05SettleReview.Missing?
    @State private var starTaps = 0
    @State private var pickTaps = 0
    @State private var toggleTaps = 0
    @FocusState private var reviewFocused: Bool

    // Share step.
    @State private var shareTab = 0
    @State private var cover: Image?
    @State private var coverFor: String?
    @State private var medal: Image?
    @State private var medalFor: String?
    @State private var issuing = false
    @State private var saving = false
    /// The link the last 分享 tap issued; it lives only as long as the share sheet shows it.
    @State private var issued: String?
    /// The rank board last shown, kept on screen while the next read runs.
    @State private var lastBoard: (key: String, entries: [L05SettleRankEntry])?

    enum Step: String {
        case normal, rank, rate, share

        /// `live-rank` / `live-share` / `live-rate-failed` (DEBUG pictures); every other state opens the summary.
        static func start(_ state: String) -> Step {
            switch state {
            case "live-rank": .rank
            case "live-share": .share
            case "live-rate-failed": .rate
            default: .normal
            }
        }
    }

    static let tagCopies: [CheinCopy] = [
        CheinCopy(zh: "故事好", en: "Good story"),
        CheinCopy(zh: "地点选得好", en: "Good places"),
        CheinCopy(zh: "谜题有意思", en: "Clever puzzle"),
        CheinCopy(zh: "路太远", en: "Too far to walk"),
        CheinCopy(zh: "提示不够", en: "Not enough hints"),
        CheinCopy(zh: "太难了", en: "Too hard")
    ]
    static let dimensionCopies: [CheinCopy] = [
        CheinCopy(zh: "故事氛围", en: "Story mood"),
        CheinCopy(zh: "互动玩法", en: "Interactive games"),
        CheinCopy(zh: "路线实景", en: "Route view")
    ]

    private var live: L05SettleLive {
        guard ask != nil else { return .missing }
        if let run { return Self.shown(run.l05Live, unfinished: unfinished) }
        // The run could not be opened (no reader in this build): never a loading for ever, and no retry that cannot help.
        return openedEpoch == nil ? .loading : .unavailable
    }

    /// 这一局还没结束 stays on screen while the run is read again and when that read fails; every real answer replaces it.
    static func shown(_ read: L05SettleLive, unfinished: Bool) -> L05SettleLive {
        unfinished && (read == .loading || read == .failed) ? .notFinished : read
    }

    /// The run's own last answer: only it decides whether 这一局还没结束 is kept.
    private func noteUnfinished(_ read: L05SettleLive?) {
        guard let read, read != .loading, read != .failed else { return }
        unfinished = read == .notFinished
    }

    private var rank: L05SettleRank { run?.l05Rank ?? L05SettleRank() }
    /// A run without a board to read (an event link that names no route, no team) has no way in to 排行榜: the board could
    /// only say 榜单还没有人, which the server never answered.
    private var hasBoard: Bool { Self.hasBoard(rank) }
    static func hasBoard(_ rank: L05SettleRank) -> Bool { !rank.tabs.isEmpty }
    private var rate: L05SettleRate { run?.l05Rate ?? .idle }
    private var signInShown: Bool { run?.l05SignInShown ?? false }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "结算", en: "Results"), stepBack: inSteps ? { goBack() } : nil) {
            if case .ready(let content) = live {
                ScrollView {
                    readyBody(content)
                        .padding(.top, 4)
                }
                .scrollDismissesKeyboard(.interactively)
                .modifier(L05SettleRankRefresh(on: step == .rank) { await refreshRank() })
                .safeAreaInset(edge: .bottom, spacing: 0) { cta(content) }
            } else {
                ScrollView { blockedBody }
                    .modifier(L05SettleRankRefresh(on: Self.waitsForResult(live)) { await refreshResult() })
            }
        }
        // Back is one step back inside 结算 (the rating draft stays), as in the mini-program; from the summary it leaves.
        .navigationBarBackButtonHidden(inSteps)
        .cheinSystemSwipeBack(inSteps ? false : nil)
        .overlay {
            if thanksShown {
                L05RptThanks { go(.share) }
                    .transition(.opacity)
            }
        }
        .animation(reduce ? nil : CheinMotion.glass, value: thanksShown)
        .overlay {
            L05SheetStack(covers: $covers) { sheet in
                if sheet.kind == "share", case .ready(let content) = live {
                    shareSheet(content)
                }
            }
        }
        .l05Toast($toast, haptic: nil)
        .cheinHaptic(.selection, trigger: starTaps)
        .cheinHaptic(.selection, trigger: pickTaps)
        .cheinHaptic(.selection, trigger: toggleTaps)
        .cheinHaptic(.success, trigger: sealTaps)
        .cheinHaptic(.success, trigger: successes)
        .cheinHaptic(.warning, trigger: warnings)
        .onAppear { open(epoch: provider.l05SettleAccountEpoch) }
        // Another account (or a sign-out): nothing of the last one stays on screen; the run is read again.
        .onChange(of: provider.l05SettleAccountEpoch) { _, epoch in open(epoch: epoch) }
        // The same person is back after an expired sign-in: the step and the rating draft stay; the run is read again.
        .onChange(of: provider.l05SettleReadAgain) { _, _ in reload() }
        // As the old screen: once the sign-in sheet closes, the run is read again (signed in or not).
        .onChange(of: signInShown) { was, now in
            if was && !now {
                closeShare()
                run?.l05Load()
            }
        }
        // 这一局还没结束: back from another app the result may be ready. (iOS comes back by way of `.inactive`.)
        .onChange(of: scenePhase) { _, now in
            if now == .background { left = true }
            if now == .active && left {
                left = false
                if live == .notFinished { Task { await refreshResult() } }
            }
        }
        .onChange(of: run?.l05Live) { _, now in noteUnfinished(now) }
        .onChange(of: rate) { was, now in
            if now == .thanks && was != .thanks && step == .rate { thanksShown = true; successes += 1 }
            if case .failed = now, was == .busy { warnings += 1 }
        }
        .onChange(of: rank) { _, now in keepBoard(now) }
        .task(id: Self.coverKey(live)) { await loadCover() }
        .task(id: Self.medalKey(live)) { await loadMedal() }
    }

    // MARK: Opening

    private func open(epoch: Int) {
        guard openedEpoch != epoch else { return }
        openedEpoch = epoch
        clearDraft()
        step = start
        trail = []
        #if DEBUG
        // `journey-settle@live-rate-failed` (CheinHost only): the kept draft the note speaks of, as the HTML state shows.
        if start == .rate {
            stars = 4
            dims = [4, 4, 4]
            review = "钟楼亮灯那一站最好"
        }
        #endif
        thanksShown = false
        covers = []
        issued = nil
        lastBoard = nil
        shownScore = 0
        unfinished = false
        guard let ask else { run = nil; return }
        run = provider.l05OpenSettle(ask)
        run?.l05Load()
    }

    /// 重新加载: the run again, or a new open when the first one could not be made.
    private func reload() {
        // A read again turns the page to loading: an open share sheet would go blank, so it closes first.
        closeShare()
        if let run {
            run.l05Load()
        } else if let ask {
            run = provider.l05OpenSettle(ask)
            run?.l05Load()
        }
    }

    /// 这一局还没结束 can be pulled to read again; the pull stays while that read is on its way.
    static func waitsForResult(_ live: L05SettleLive) -> Bool {
        live == .notFinished || live == .loading
    }

    /// Reads a run that was not finished again (pull, or back from another app): one read, ending with its answer (at
    /// most 15 s). No answer keeps the page and says so once.
    private func refreshResult() async {
        guard let run else { return }
        noteUnfinished(run.l05Live)
        if run.l05Live != .loading { run.l05Load() }
        for _ in 0..<150 {
            guard run.l05Live == .loading, !Task.isCancelled else { break }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        guard !Task.isCancelled, unfinished, run === self.run, run.l05Live == .loading || run.l05Live == .failed else { return }
        toast = CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")
        warnings += 1
    }

    private func closeShare() {
        covers.removeAll { $0.kind == "share" }
        issued = nil
    }

    private func clearDraft() {
        stars = 0
        dims = [0, 0, 0]
        tags = []
        spoiler = false
        review = ""
        missingNote = nil
        reviewFocused = false
    }

    /// On 排行榜, 评价 or 分享 of a run that is shown; every other state keeps the plain back.
    private var inSteps: Bool {
        guard case .ready = live else { return false }
        return step != .normal
    }

    private func goBack() {
        reviewFocused = false
        thanksShown = false
        step = trail.popLast() ?? .normal
    }

    private func go(_ next: Step) {
        reviewFocused = false
        thanksShown = false
        // A rating the server took is done: the way back passes over its form.
        if step != next && !(step == .rate && rate == .thanks) { trail.append(step) }
        step = next
        if next == .rank { run?.l05LoadRank() }
    }

    /// The approved page's state for what is on screen (`Catalog.swift`).
    static func htmlState(_ live: L05SettleLive, step: Step, rate: L05SettleRate) -> String {
        switch live {
        case .loading: return "loading"
        case .missing: return "missing-param"
        case .signedOut: return "signed-out"
        case .notFinished: return "not-ended"
        case .failed, .gone, .unavailable: return "error"
        case .ready:
            guard step == .rate else { return step.rawValue }
            switch rate {
            case .thanks: return "rated"
            case .failed(.kept): return "rate-failed"
            case .failed(.blocked): return "rate-blocked"
            case .failed: return "rate-denied"
            case .idle, .busy: return "rate"
            }
        }
    }

    // MARK: States

    @ViewBuilder
    private var blockedBody: some View {
        switch live {
        case .loading, .ready:
            L05RptDetailSkeleton()
        case .missing:
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back"), boxed: true) { l05.back() }
        case .signedOut:
            L05Status(symbol: "person", title: CheinCopy(zh: "登录后查看结算", en: "Sign in to see your results"), actionTitle: CheinCopy(zh: "登录", en: "Sign in"), boxed: true) { run?.l05SignIn() }
        case .unavailable:
            L05Unavailable()
        case .notFinished:
            L05Status(symbol: "clock", title: CheinCopy(zh: "这一局还没结束", en: "This run isn't over yet"), boxed: true)
        case .gone:
            // No HTML state: the report's own sentence and one way back.
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "这一局不存在或无权查看", en: "This run doesn't exist or you can't view it"), actionTitle: CheinCopy(zh: "返回", en: "Back"), boxed: true) { l05.back() }
        case .failed:
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "结算暂未加载", en: "Couldn't load your results"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), boxed: true) { reload() }
        }
    }

    @ViewBuilder
    private func readyBody(_ content: L05SettleContent) -> some View {
        VStack(spacing: 0) {
            switch step {
            case .normal: summaryBody(content)
            case .rank: rankBody(content)
            case .rate: rateBody
            case .share: shareBody(content)
            }
        }
        .padding(.bottom, step == .rate || step == .share ? 0 : CheinSpace.side)
    }

    // MARK: normal

    static func title(_ content: L05SettleContent) -> CheinCopy {
        if let name = JourneyReportLiveMapping.text(content.title) { return CheinCopy(zh: name, en: name) }
        return CheinCopy(zh: "本局", en: "This run")
    }

    static func resultCopy(_ result: L05SettleResult?) -> CheinCopy? {
        switch result {
        case .cleared: CheinCopy(zh: "已通关", en: "Cleared")
        case .assisted: CheinCopy(zh: "辅助完成", en: "Completed with help")
        case .ended: CheinCopy(zh: "已结束", en: "Ended")
        case nil: nil
        }
    }

    /// `已通关 · 12月10日`: each half only when the server sent it.
    static func kicker(_ content: L05SettleContent) -> CheinCopy {
        let result = resultCopy(content.result)
        let date = L05Day.copy(content.dateText)
        let zh = [result?.zh, date?.zh].compactMap { $0 }.joined(separator: " · ")
        let en = [result?.en, date?.en].compactMap { $0 }.joined(separator: " · ")
        return CheinCopy(zh: zh, en: en)
    }

    /// 分数 · 节点 · 本关 N 名, each one only when the server sent it.
    private func stats(_ content: L05SettleContent) -> [L05RptStatItem] {
        var items: [L05RptStatItem] = []
        if content.score != nil {
            items.append(L05RptStatItem(value: "\(Int(shownScore.rounded()))", label: CheinCopy(zh: "分数", en: "Score")))
        }
        if let nodes = JourneyReportLiveMapping.text(content.nodesText) {
            items.append(L05RptStatItem(value: nodes, label: CheinCopy(zh: "节点", en: "Stops")))
        }
        if let place = content.rank, place > 0 {
            let open: (() -> Void)? = hasBoard ? { go(.rank) } : nil
            items.append(L05RptStatItem(value: "\(place)", unit: CheinCopy(zh: "名", en: L05Ordinal.suffix(place)), label: CheinCopy(zh: "本关", en: "Rank"), action: open))
        }
        return items
    }

    private func summaryBody(_ content: L05SettleContent) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            finishMark(content)
                .modifier(L05RptDrop(index: 0, landed: sealLanded))
                .frame(maxWidth: .infinity)
                .padding(.top, 18)
                .padding(.bottom, 22)
            L05RptMoment(title: Self.title(content), kicker: Self.kicker(content))
            let items = stats(content)
            if !items.isEmpty {
                L05RptBigStats(items: items)
                    .padding(.top, 22)
            }
            CheinPaperGroupHeader(CheinCopy(zh: "本局", en: "This run").text(lang))
            CheinPlayGroup {
                if let cover {
                    L05RptRow(action: { go(.share) }) {
                        HStack(spacing: 14) {
                            cover
                                .resizable()
                                .scaledToFill()
                                .frame(width: 44, height: 44)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                L05Text(copy: CheinCopy(zh: "纪念票根", en: "Keepsake stub"), style: .body, weight: .medium, color: CheinPaper.ink)
                                L05Text(copy: CheinCopy(zh: "保存或分享", en: "Save or share"), style: .subhead, color: CheinPaper.ink2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink.opacity(0.38))
                                .accessibilityHidden(true)
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 18)
                        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                        .contentShape(Rectangle())
                        .accessibilityElement(children: .combine)
                    }
                } else {
                    // No cover picture: the icon tile of the rows below, so the titles stay in one line.
                    L05RptPaperRow(lead: .icon("ticket"), title: CheinCopy(zh: "纪念票根", en: "Keepsake stub"),
                                   subtitle: CheinCopy(zh: "保存或分享", en: "Save or share")) { go(.share) }
                }
                if hasBoard {
                    L05RptPaperRow(
                        lead: .icon("medal"),
                        title: CheinCopy(zh: "排行榜", en: "Leaderboard"),
                        value: JourneyReportLiveMapping.rank(content.rank),
                        divider: true
                    ) { go(.rank) }
                }
                // What the old screen showed and the approved page has no cell for: plain rows of the same list.
                if content.assistedCount > 0 {
                    L05RptPaperRow(lead: .icon("hand.raised"), title: CheinCopy(zh: "辅助完成", en: "Completed with help"),
                                   value: CheinCopy(zh: "\(content.assistedCount) 站", en: content.assistedCount == 1 ? "1 stop" : "\(content.assistedCount) stops"),
                                   divider: true)
                }
                if content.flawless {
                    L05RptPaperRow(lead: .icon("sparkles"), title: CheinCopy(zh: "零提示", en: "No hints"),
                                   value: CheinCopy(zh: "全站满分", en: "Full marks at every stop"), divider: true)
                }
                if let start = content.start {
                    L05RptPaperRow(lead: .icon("flag"), title: CheinCopy(zh: "开局", en: "Start"), value: Self.startCopy(start), divider: true)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .task(id: step) { await landSeal(content) }
    }

    /// The route's own finish medal; the seal until its picture is in, and where the route has none.
    @ViewBuilder
    private func finishMark(_ content: L05SettleContent) -> some View {
        if let medal {
            medal
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)
                .accessibilityLabel(Text(JourneyReportLiveMapping.text(content.medalName) ?? CheinCopy(zh: "勋章", en: "Badge").text(lang)))
        } else {
            CheinPlaySeal("印", size: 96, state: .on)
                .accessibilityHidden(true)
        }
    }

    static func startCopy(_ start: L05SettleStart) -> CheinCopy {
        switch start {
        case .desk: CheinCopy(zh: "桌面完成", en: "Finished at the desk")
        case .alternate: CheinCopy(zh: "替代站开局", en: "Started at an alternate stop")
        case .other(let label): CheinCopy(zh: label, en: label)
        }
    }

    private func landSeal(_ content: L05SettleContent) async {
        sealLanded = false
        guard step == .normal else { return }
        try? await Task.sleep(nanoseconds: 120_000_000)
        guard !Task.isCancelled else { return }
        sealLanded = true
        sealTaps += 1
        // `data-count`: 0 → score over 1.2 s, ease-out cubic (one value under Reduce Motion).
        guard let score = content.score else { return }
        await L05RptTween.run(seconds: 1.2, reduce: reduce) { k in
            shownScore = Double(score) * L05RptTween.easeOutCubic(k)
        }
    }

    // MARK: rank

    private func rankBody(_ content: L05SettleContent) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L05Text(copy: Self.title(content), style: .title3, weight: .bold)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, CheinRadius.s)
            L05SettleRankBoard(rank: rank, kept: keptEntries, onScope: { run?.l05SelectRankScope($0) },
                               onPeriod: { run?.l05SelectRankPeriod($0) }, onRetry: { run?.l05LoadRank() })
        }
        .padding(CheinSpace.side + 2)
        .frame(maxWidth: .infinity, alignment: .top)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinRadius.s)
        .l05RptStagger(0)
    }

    static func boardKey(_ rank: L05SettleRank) -> String {
        "\(rank.scope?.rawValue ?? "-")|\(rank.period.rawValue)"
    }

    /// The board shown before this read, for the same tab and period: kept while it reads and when the read fails
    /// (a failed refresh keeps what is shown). A first read that fails has nothing kept and shows the error box.
    private var keptEntries: [L05SettleRankEntry]? {
        Self.kept(rank, last: lastBoard)
    }

    static func kept(_ rank: L05SettleRank, last: (key: String, entries: [L05SettleRankEntry])?) -> [L05SettleRankEntry]? {
        guard rank.phase == .loading || rank.phase == .failed, let last, last.key == boardKey(rank) else { return nil }
        return last.entries
    }

    /// Pull to refresh: a failed read says so once; a sign-in that is gone reads the run again (登录后查看结算).
    private func refreshRank() async {
        guard let run else { return }
        let answer = await run.l05RefreshRank()
        // A pull the player left (the board went away, the task was cancelled) says nothing.
        guard Self.refreshSpeaks(answer, cancelled: Task.isCancelled) else {
            if answer == .signedOut && !Task.isCancelled { run.l05Load() }
            return
        }
        switch answer {
        case .done, .cancelled, .signedOut: break
        case .failed:
            toast = CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")
            warnings += 1
        }
    }

    /// Only a refresh that really failed, and was not left by the player, says 刷新失败.
    static func refreshSpeaks(_ answer: L05SettleRefresh, cancelled: Bool) -> Bool {
        answer == .failed && !cancelled
    }

    private func keepBoard(_ now: L05SettleRank) {
        if case .ready(let entries) = now.phase { lastBoard = (Self.boardKey(now), entries) }
        if now.phase == .empty || now.phase == .membersOnly { lastBoard = nil }
    }

    // MARK: rate

    private var rateNote: CheinCopy? {
        if let missingNote {
            return missingNote == .stars ? CheinCopy(zh: "先选星级", en: "Pick a star rating first") : CheinCopy(zh: "写一句再提交", en: "Write a line before submitting")
        }
        guard case .failed(let note) = rate else { return nil }
        switch note {
        case .kept: return CheinCopy(zh: "网络异常，星级和文字已保留，请重试", en: "Network error. Your stars and text are kept. Try again.")
        case .blocked: return CheinCopy(zh: "这一局暂时不能评价", en: "This run can't be reviewed right now")
        case .denied: return Self.rateDenied
        case .server(let text): return L05ServerLine.copy(text, or: Self.rateDenied)
        }
    }

    private static let rateDenied = CheinCopy(zh: "评价暂时无法提交", en: "The review can't be submitted right now")

    private var rateBody: some View {
        VStack(spacing: 0) {
            if let rateNote {
                L05NoteBanner(copy: rateNote)
                    // `§msg` keeps the page's 16 px side, the column under it 24.
                    .padding(.horizontal, CheinSpace.side - CheinSpace.titleToContent)
                    .padding(.bottom, CheinRadius.s)
            }
            L05Text(copy: CheinCopy(zh: "这一局怎么样？", en: "How was this run?"), style: .title2, weight: .heavy, align: .center)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, CheinRadius.s - 2)
            starRow
                .padding(.vertical, CheinSpace.side)
            if stars > 0 {
                VStack(spacing: 0) {
                    ForEach(Array(Self.dimensionCopies.enumerated()), id: \.offset) { index, copy in
                        dimensionRow(index, copy)
                    }
                    L05RptFlow(spacing: CheinRadius.xs) {
                        ForEach(Array(Self.tagCopies.enumerated()), id: \.offset) { index, copy in
                            tagButton(index, copy)
                        }
                    }
                    .padding(.vertical, CheinRadius.s - 2)
                }
                .transition(.opacity)
            }
            spoilerRow
                .padding(.vertical, CheinRadius.xs - 2)
            reviewField
                .padding(.vertical, CheinRadius.xs)
        }
        .padding(.horizontal, CheinSpace.titleToContent)
        .animation(reduce ? nil : CheinMotion.glass, value: stars > 0)
    }

    private var starRow: some View {
        HStack(spacing: CheinRadius.s - 2) {
            ForEach(1...5, id: \.self) { mark in
                Button {
                    // MP `pickStar`: the overall star also fills every dimension still unrated.
                    stars = mark
                    dims = dims.map { $0 > 0 ? $0 : mark }
                    missingNote = nil
                    starTaps += 1
                } label: {
                    Image(systemName: "star.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: min(starSize, CheinHit.minimum), height: min(starSize, CheinHit.minimum))
                        .foregroundStyle(mark <= stars ? CheinColor.warning : CheinColor.textPrimary.opacity(0.25))
                        .scaleEffect(mark <= stars ? 1.1 : 1)
                        .animation(reduce ? nil : CheinMotion.pop, value: stars)
                        .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L05PressStyle())
                .accessibilityLabel(Text(lang == .en ? (mark == 1 ? "1 star" : "\(mark) stars") : "\(mark)星"))
                .accessibilityAddTraits(mark <= stars ? [.isSelected, .isButton] : [.isButton])
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func dimensionRow(_ index: Int, _ copy: CheinCopy) -> some View {
        let dot = CheinSpace.titleToContent + CheinRadius.xs * 0.75
        let scores = HStack(spacing: 0) {
            ForEach(1...5, id: \.self) { mark in
                let on = dims[index] == mark
                Button {
                    dims[index] = mark
                    pickTaps += 1
                } label: {
                    Text("\(mark)")
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textSecondary)
                        .frame(width: dot, height: dot)
                        .background(on ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.1), in: Circle())
                        .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L05PressStyle())
                .accessibilityLabel(Text(lang == .en ? "\(copy.en) \(mark)" : "\(copy.zh) \(mark)"))
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : [.isButton])
            }
        }
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                L05Text(copy: copy, style: .footnote)
                    .frame(maxWidth: .infinity, alignment: .leading)
                scores
            }
            VStack(alignment: .leading, spacing: 0) {
                L05Text(copy: copy, style: .footnote)
                scores
            }
        }
    }

    private func tagButton(_ index: Int, _ copy: CheinCopy) -> some View {
        let on = tags.contains(index)
        return Button {
            if on { tags.remove(index) } else { tags.insert(index) }
            missingNote = nil
            toggleTaps += 1
        } label: {
            Text(copy.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinRadius.s + 1)
                .frame(minHeight: CheinSpace.titleToContent + CheinRadius.xs)
                .background {
                    Capsule().fill(on ? CheinColor.primaryFill : Color.clear)
                }
                .overlay {
                    Capsule().stroke(on ? Color.clear : CheinColor.textPrimary.opacity(0.2), lineWidth: 0.5)
                }
                .frame(minHeight: CheinSpace.hit)
                .contentShape(Rectangle())
        }
        .buttonStyle(L05PressStyle())
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : [.isButton])
    }

    private var spoilerRow: some View {
        Button {
            spoiler.toggle()
            toggleTaps += 1
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.xs) {
                ZStack {
                    RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                        .fill(spoiler ? CheinColor.primaryFill : Color.clear)
                    RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                        .stroke(spoiler ? CheinColor.primaryFill : CheinColor.textTertiary, lineWidth: 1.5)
                    Image(systemName: "checkmark")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .opacity(spoiler ? 1 : 0)
                }
                .frame(width: CheinSpace.titleToContent - CheinRadius.xs / 2, height: CheinSpace.titleToContent - CheinRadius.xs / 2)
                .animation(CheinMotion.press, value: spoiler)
                .accessibilityHidden(true)
                L05Text(copy: CheinCopy(zh: "含剧透", en: "Contains spoilers"), style: .footnote, color: CheinColor.textSecondary)
            }
            .frame(minHeight: CheinSpace.hit)
            .contentShape(Rectangle())
        }
        .buttonStyle(L05PressStyle())
        .accessibilityAddTraits(spoiler ? [.isSelected, .isButton] : [.isButton])
    }

    private var reviewField: some View {
        VStack(spacing: CheinRadius.xs) {
            TextField(
                "",
                text: $review,
                prompt: Text(CheinCopy(zh: "喜欢哪一站？", en: "Which stop did you like?").text(lang))
                    .foregroundStyle(CheinColor.textTertiary),
                axis: .vertical
            )
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .focused($reviewFocused)
            .lineLimit(2...8)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .topLeading)
            .padding(CheinSpace.side + 2)
            .background { L05FocusPad { reviewFocused = true } }
            .background {
                CheinRadius.continuous(CheinRadius.card)
                    .fill(CheinColor.surface)
                    .overlay {
                        CheinRadius.continuous(CheinRadius.card)
                            .fill(CheinColor.textPrimary.opacity(reviewFocused ? 0.12 : 0))
                    }
                    .animation(CheinMotion.glass, value: reviewFocused)
            }
            .accessibilityLabel(Text(CheinCopy(zh: "评价", en: "Review").text(lang)))
            .onChange(of: review) { _, value in
                if value.count > L05SettleReview.textLimit { review = String(value.prefix(L05SettleReview.textLimit)) }
                missingNote = nil
            }
            HStack {
                Spacer(minLength: 0)
                Text("\(min(review.count, L05SettleReview.textLimit)) / \(L05SettleReview.textLimit)")
                    .font(.chein(.caption))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinRadius.xs - 2)
        }
    }

    /// The draft as the server gets it: tags in the page's order and language.
    private var draft: L05SettleReview {
        L05SettleReview(stars: stars, dims: dims, spoiler: spoiler,
                        tags: Self.tagCopies.indices.filter { tags.contains($0) }.map { Self.tagCopies[$0].text(lang) },
                        text: review)
    }

    static func submitBlocked(_ rate: L05SettleRate) -> Bool { rate == .failed(.blocked) }

    /// `rateSubmit`: 先选星级, then 写一句再提交; one write at a time; a rated run only shows 谢谢 again.
    private func submit() {
        if rate == .thanks { thanksShown = true; return }
        if rate == .busy { return }
        if rate == .failed(.blocked) { return }
        let review = draft
        if let missing = review.missing {
            missingNote = missing
            warnings += 1
            return
        }
        reviewFocused = false
        missingNote = nil
        run?.l05Submit(review)
    }

    // MARK: share

    private func shareBody(_ content: L05SettleContent) -> some View {
        VStack(spacing: 0) {
            L05RptTabs(
                titles: [CheinCopy(zh: "帖文", en: "Posts"), CheinCopy(zh: "故事", en: "Story")],
                index: $shareTab
            )
            .padding(.horizontal, CheinSpace.side)
            Group {
                if shareTab == 1 {
                    L05SettleTicket(content: content, cover: cover, medal: medal, story: true)
                } else {
                    L05SettleTicket(content: content, cover: cover, medal: medal, story: false)
                }
            }
            .padding(.vertical, CheinSpace.side)
            .frame(maxWidth: .infinity)
            posterSave(content)
        }
    }

    private func ticket(_ content: L05SettleContent) -> some View {
        L05SettleTicket(content: content, cover: cover, medal: medal, story: shareTab == 1)
            .environment(\.cheinLang, lang)
    }

    private func posterSave(_ content: L05SettleContent) -> some View {
        L05HitButton(haptic: .medium) {
            guard !saving else { return }
            saving = true
            Task { @MainActor in
                let saved = await CheinPhotoSave.save(ticket(content))
                saving = false
                if saved { successes += 1 } else { warnings += 1 }
                // Refused access to Photos never gets better by trying again: the kit's line names Settings.
                toast = saved ? CheinCopy(zh: "纪念海报已保存", en: "Souvenir poster saved") : CheinPhotoSave.denied
            }
        } label: {
            HStack(spacing: CheinRadius.xs) {
                L05Text(copy: CheinCopy(zh: "保存纪念海报", en: "Save commemorative poster"), style: .subhead, align: .center)
                if saving {
                    ProgressView().controlSize(.small).tint(CheinColor.textPrimary)
                }
            }
            .frame(minHeight: CheinSpace.hit)
            .padding(.horizontal, CheinRadius.xs)
            .contentShape(Rectangle())
        }
        .disabled(saving)
    }

    /// 分享: the link is issued on the tap (it carries a referral token) and goes straight into the sheet.
    private func share() {
        guard !issuing, let asked = run else { return }
        issuing = true
        let epoch = openedEpoch
        Task { @MainActor in
            let link = await asked.l05IssueShareLink()
            issuing = false
            // Only for the run, account and step it was asked on: a link of an earlier account or run is dropped.
            guard Self.shareStillWanted(askedOn: epoch, asked: ObjectIdentifier(asked), now: openedEpoch,
                                        run: run.map { ObjectIdentifier($0) }, step: step) else { return }
            issued = link
            covers.append(L05Cover(kind: "share", full: false, title: CheinCopy(zh: "分享", en: "Share")))
        }
    }

    static func shareStillWanted(askedOn epoch: Int?, asked: ObjectIdentifier, now: Int?, run: ObjectIdentifier?, step: Step) -> Bool {
        epoch == now && run == asked && step == .share
    }

    @ViewBuilder
    private func shareSheet(_ content: L05SettleContent) -> some View {
        let name = Self.title(content).text(lang)
        L05SettleShareTargets(name: name, link: issued, image: rendered(content)) {
            toast = $0
            successes += 1
        }
            .onDisappear { issued = nil }
    }

    private func rendered(_ content: L05SettleContent) -> Image? {
        #if canImport(UIKit)
        let renderer = ImageRenderer(content: ticket(content))
        renderer.scale = 3
        return renderer.uiImage.map { Image(uiImage: $0) }
        #else
        return nil
        #endif
    }

    // MARK: cover picture

    private static func coverKey(_ live: L05SettleLive) -> String {
        if case .ready(let content) = live { return JourneyReportLiveMapping.https(content.coverURL) ?? "" }
        return ""
    }

    /// The route cover, read once per address so the ticket on screen and the saved or shared picture are the same.
    private func loadCover() async {
        let key = Self.coverKey(live)
        guard key != coverFor else { return }
        cover = nil
        // Marked as read only once the picture is in: a read cut short (the page covered) is tried again later.
        guard !key.isEmpty, let url = URL(string: key) else { coverFor = key; return }
        #if canImport(UIKit)
        var request = URLRequest(url: url)
        request.timeoutInterval = 5
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200, !Task.isCancelled,
              let image = UIImage(data: data), Self.coverKey(live) == key else { return }
        cover = Image(uiImage: image)
        coverFor = key
        #endif
    }

    private static func medalKey(_ live: L05SettleLive) -> String {
        if case .ready(let content) = live { return JourneyReportLiveMapping.https(content.medalURL) ?? "" }
        return ""
    }

    /// Read as the cover is: once per address, tried again when a read was cut short.
    private func loadMedal() async {
        let key = Self.medalKey(live)
        guard key != medalFor else { return }
        medal = nil
        guard !key.isEmpty, let url = URL(string: key) else { medalFor = key; return }
        #if canImport(UIKit)
        var request = URLRequest(url: url)
        request.timeoutInterval = 5
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200, !Task.isCancelled,
              let image = UIImage(data: data), Self.medalKey(live) == key else { return }
        medal = Image(uiImage: image)
        medalFor = key
        #endif
    }

    // MARK: CTA

    @ViewBuilder
    private func cta(_ content: L05SettleContent) -> some View {
        switch step {
        case .rank:
            L05RptCTA {
                CheinButton(CheinCopy(zh: "评价与分享", en: "Rate and share").text(lang)) { go(.rate) }
                L05LinkButton(title: CheinCopy(zh: "完成", en: "Done")) { l05.back() }
            }
        case .rate:
            L05RptCTA {
                // 这一局暂时不能评价: the whole button at 38 % and no tap; 跳过 stays.
                L05RptPrimary(
                    title: CheinCopy(zh: "提交", en: "Submit"),
                    busyTitle: CheinCopy(zh: "正在提交", en: "Submitting"),
                    busy: rate == .busy
                ) { submit() }
                .disabled(Self.submitBlocked(rate))
                .opacity(Self.submitBlocked(rate) ? 0.38 : 1)
                L05LinkButton(title: CheinCopy(zh: "跳过", en: "Skip")) { go(.share) }
            }
        case .share:
            L05RptCTA(vertical: false) {
                // Busy while the link is issued (it can take seconds); a second tap does nothing.
                L05RptPrimary(title: CheinCopy(zh: "分享", en: "Share"), busy: issuing) { share() }
                CheinButton(CheinCopy(zh: "完成", en: "Done").text(lang), kind: .secondary) { l05.back() }
            }
        case .normal:
            L05RptCTA {
                Button(CheinCopy(zh: "评价与分享", en: "Rate and share").text(lang)) { go(.rate) }
                    .buttonStyle(CheinPaperButtonStyle(prominent: true))
                L05LinkButton(title: CheinCopy(zh: "完成", en: "Done"), weight: .medium) { l05.back() }
            }
        }
    }
}

/// Pull to refresh only where the server's answer changes: the board step (the board stays on screen) and a run that is
/// not finished yet.
private struct L05SettleRankRefresh: ViewModifier {
    let on: Bool
    let refresh: () async -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if on {
            content.refreshable { await refresh() }
        } else {
            content
        }
    }
}

/// The share sheet of the live page: the system share with the ticket picture and the issued link, and copy link.
/// Never the prototype's targets (those stay with the sample page).
private struct L05SettleShareTargets: View {
    let name: String
    let link: String?
    let image: Image?
    var onOutcome: (CheinCopy) -> Void
    @Environment(\.l05DismissSheet) private var dismissSheet

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            CheinShareTargets(title: name, text: name, link: link, image: image) {
                dismissSheet()
                onOutcome(CheinShareTargets.copied)
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinSpace.sectionTop)
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

/// `§ticket` with live values: the cover (left out when none), ADMIT ONE, the title, the finish medal and the closing
/// line of the route (MP share-card.js), place · score · day.
/// Story: the cover with 我在…拿了第 N 名 (only with a place). The same view is saved and shared.
struct L05SettleTicket: View {
    let content: L05SettleContent
    let cover: Image?
    /// The finish medal once its picture is in; its name stands alone until then.
    let medal: Image?
    let story: Bool
    @Environment(\.cheinLang) private var lang

    private var title: CheinCopy { JourneySettleLivePage.title(content) }

    var body: some View {
        if story { storyTicket } else { postTicket }
    }

    private var facts: [CheinCopy] {
        var items: [CheinCopy] = []
        if let rank = JourneyReportLiveMapping.rank(content.rank) { items.append(rank) }
        if let score = content.score { items.append(CheinCopy(zh: "\(score) 分", en: "\(score) pts")) }
        if let day = L05Day.short(content.dateText) { items.append(day) }
        return items
    }

    /// MP share-card.js `cardLines`: the medal's name, cut to 16 characters.
    static func medalLine(_ content: L05SettleContent) -> CheinCopy? {
        guard let name = JourneyReportLiveMapping.text(content.medalName) else { return nil }
        let line = String(name.prefix(16))
        return CheinCopy(zh: line, en: line)
    }

    /// “…”: the closing line as the server wrote it, in both languages.
    static func quoteLine(_ content: L05SettleContent) -> CheinCopy? {
        JourneyReportLiveMapping.text(content.quote).map { CheinCopy(zh: "“\($0)”", en: "“\($0)”") }
    }

    @ViewBuilder
    private func medalRow(_ color: Color) -> some View {
        let name = Self.medalLine(content)
        if medal != nil || name != nil {
            HStack(spacing: CheinRadius.xs) {
                if let medal {
                    medal
                        .resizable()
                        .scaledToFit()
                        .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                        .accessibilityHidden(true)
                }
                if let name {
                    L05Text(copy: name, style: .footnote, weight: .semibold, color: color)
                }
            }
            .padding(.vertical, CheinRadius.xs / 2)
        }
    }

    @ViewBuilder
    private func quoteRow(_ color: Color) -> some View {
        if let quote = Self.quoteLine(content) {
            L05Text(copy: quote, style: .footnote, color: color)
        }
    }

    private var postTicket: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let cover {
                cover
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: CheinSpace.rowHeight * 3 + CheinSpace.sectionTop + CheinRadius.xs / 2)
                    .clipped()
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L05Text(copy: CheinCopy(zh: "ADMIT ONE · 城瘾", en: "ADMIT ONE · Chein"), style: .caption, color: CheinColor.primaryText.opacity(0.5))
                L05Text(copy: title, style: .title3, weight: .heavy, color: CheinColor.primaryText)
                medalRow(CheinColor.primaryText)
                quoteRow(CheinColor.primaryText.opacity(0.7))
                if !facts.isEmpty {
                    HStack {
                        ForEach(Array(facts.enumerated()), id: \.offset) { index, fact in
                            if index > 0 { Spacer(minLength: CheinRadius.xs) }
                            L05Text(copy: fact, style: .caption, color: CheinColor.primaryText)
                                .monospacedDigit()
                        }
                    }
                    .padding(.top, CheinRadius.xs - 2)
                }
            }
            .padding(CheinRadius.s + 2)
            // The ticket is a picture of a fixed width: above this place, score and day broke into single characters.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .frame(width: CheinSpace.rowHeight * 4 + CheinSpace.titleToContent + CheinRadius.xs)
        .background(L05RptPaper(warmth: 0.07))
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .shadow(color: CheinColor.settingsGround.opacity(0.5), radius: CheinSpace.side + CheinRadius.xs / 2, y: CheinSpace.side + CheinRadius.xs / 2)
        .accessibilityElement(children: .combine)
    }

    /// 我在…拿了第 N 名 with a place; the run's title without one (never an empty story card).
    static func storyText(_ content: L05SettleContent) -> CheinCopy {
        let title = JourneySettleLivePage.title(content)
        guard let rank = content.rank, rank > 0 else { return title }
        return CheinCopy(zh: "我在\(title.zh)拿了第 \(rank) 名", en: "I got No. \(rank) in \(title.en)")
    }

    static func storySpeech(_ content: L05SettleContent) -> CheinCopy {
        let lines = [medalLine(content), storyText(content), quoteLine(content)].compactMap { $0 }
        return CheinCopy(zh: lines.map(\.zh).joined(separator: "，"), en: lines.map(\.en).joined(separator: ", "))
    }

    private var storyTicket: some View {
        ZStack(alignment: .bottomLeading) {
            if let cover {
                cover
                    .resizable()
                    .scaledToFill()
                    .accessibilityHidden(true)
            } else {
                CheinColor.surface
            }
            // Without a place the title stands there, so the saved or shared picture is never an empty card.
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                medalRow(CheinColor.textPrimary)
                L05Text(copy: Self.storyText(content), style: .title3, weight: .heavy)
                quoteRow(CheinColor.textPrimary)
            }
            // The card is a picture of a fixed size: above this a longer route name ran out of it.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .shadow(color: CheinColor.settingsGround, radius: CheinRadius.xs, y: 2)
            .padding(CheinSpace.side)
        }
        .frame(
            width: CheinSpace.rowHeight * 3 + CheinSpace.sectionTop + CheinRadius.xs / 2,
            height: CheinSpace.rowHeight * 6 + CheinSpace.side + 2
        )
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .shadow(color: CheinColor.settingsGround.opacity(0.5), radius: CheinSpace.side + CheinRadius.xs / 2, y: CheinSpace.side + CheinRadius.xs / 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(Self.storySpeech(content).text(lang)))
    }
}

/// RJ.rankBoard with live rows: 全体 / 队内 tabs (only the tabs the run has; the report adds 队伍 and 更多), 累计 / 本周 in
/// the head's menu, what the score counts, podium 2 · 1 · 3 when three places are known, the rows after them, and my own row pinned below.
struct L05SettleRankBoard: View {
    let rank: L05SettleRank
    /// The last board of this tab and period, shown while it is read again.
    let kept: [L05SettleRankEntry]?
    let onScope: (L05SettleRankKind) -> Void
    let onPeriod: (L05SettleRankPeriod) -> Void
    let onRetry: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    private var entries: [L05SettleRankEntry]? {
        if case .ready(let rows) = rank.phase { return rows }
        return kept
    }

    private var inMore: Bool { rank.scope.map { rank.more.contains($0) } ?? false }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Also over a board of 更多: the one tab is then the way back to 全体.
            if rank.tabs.count > 1 || (inMore && !rank.tabs.isEmpty) {
                L05RptTabs(titles: rank.tabs.map(Self.tabCopy), index: Binding(
                    // A board of 更多 is none of the tabs.
                    get: { rank.scope.flatMap { rank.tabs.firstIndex(of: $0) } ?? (inMore ? -1 : 0) },
                    set: { index in if rank.tabs.indices.contains(index) { onScope(rank.tabs[index]) } }
                ))
                .padding(.horizontal, CheinSpace.side)
            }
            if rank.hasPeriod || !rank.more.isEmpty {
                HStack(spacing: CheinSpace.side) {
                    if !rank.more.isEmpty { moreMenu }
                    Spacer(minLength: 0)
                    if rank.hasPeriod { periodMenu }
                }
                .padding(.leading, CheinSpace.side)
            }
            if let place = rank.myPlace, place > 0, entries?.isEmpty == false { ownPlace(place) }
            if entries?.isEmpty == false { headRow }
            if let entries {
                if entries.isEmpty {
                    emptyState
                } else if rank.scope == .team {
                    Color.clear.frame(height: CheinRadius.s - 2)
                    rowsGroup(entries)
                } else {
                    everyone(entries)
                }
            } else {
                switch rank.phase {
                case .loading, .ready:
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3)
                        .accessibilityLabel(Text(CheinCopy(zh: "加载中", en: "Loading").text(lang)))
                case .empty:
                    emptyState
                case .membersOnly:
                    L05Status(symbol: "lock", title: CheinCopy(zh: "队内榜仅本队成员可看", en: "Only members of this team can see the in-team board"))
                case .failed:
                    L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "榜单暂未加载", en: "The leaderboard hasn't loaded yet"),
                              actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), action: onRetry)
                }
            }
        }
    }

    /// 我 · 第 57 名 · 前 12%: also for a player below the rows the server sends.
    /// 队伍 ranks teams: the place is the one of my team.
    static func ownPlaceCopy(_ place: Int, percent: Int?, team: Bool = false) -> CheinCopy {
        let who = mineCopy(team: team)
        var zh = "\(who.zh) · 第 \(place) 名"
        var en = "\(who.en) · No. \(place)"
        if let percent, (1...100).contains(percent) {
            zh += " · 前 \(percent)%"
            en += " · Top \(percent)%"
        }
        return CheinCopy(zh: zh, en: en)
    }

    static func mineCopy(team: Bool) -> CheinCopy {
        team ? CheinCopy(zh: "我的队伍", en: "My team") : CheinCopy(zh: "我", en: "Me")
    }

    private func ownPlace(_ place: Int) -> some View {
        L05Text(copy: Self.ownPlaceCopy(place, percent: rank.topPercent, team: rank.scope == .teams), style: .subhead, weight: .semibold)
            .monospacedDigit()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.xs)
    }

    /// 完成节点数 · 12月21日 – 12月27日 over the rows (MP rank-board `rb-row--head`), each half only when the server sent it.
    @ViewBuilder
    private var headRow: some View {
        let parts = [rank.basis.map(Self.basisCopy), Self.windowCopy(rank.windowText)].compactMap { $0 }
        if !parts.isEmpty {
            let line = CheinCopy(zh: parts.map(\.zh).joined(separator: " · "), en: parts.map(\.en).joined(separator: " · "))
            L05Text(copy: line, style: .caption, color: CheinColor.textSecondary)
                .monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.xs / 2)
        }
    }

    static func basisCopy(_ basis: L05SettleRankBasis) -> CheinCopy {
        switch basis {
        case .stops: CheinCopy(zh: "完成节点数", en: "Completed stops")
        case .tasks: CheinCopy(zh: "完成任务数", en: "Completed tasks")
        case .teamTasks: CheinCopy(zh: "全队完成任务", en: "Team tasks completed")
        }
    }

    /// The server's week, each day as the pages write it; any other text stays as it is.
    static func windowCopy(_ raw: String?, thisYear: Int = L05Day.currentYear) -> CheinCopy? {
        guard let text = JourneyReportLiveMapping.text(raw) else { return nil }
        let days = text.components(separatedBy: " – ").compactMap { L05Day.copy($0, thisYear: thisYear) }
        return CheinCopy(zh: days.map(\.zh).joined(separator: " – "), en: days.map(\.en).joined(separator: " – "))
    }

    static func tabCopy(_ kind: L05SettleRankKind) -> CheinCopy {
        switch kind {
        case .everyone: CheinCopy(zh: "全体", en: "Everyone")
        case .team: CheinCopy(zh: "队内", en: "In team")
        case .teams: CheinCopy(zh: "队伍", en: "Teams")
        case .world: CheinCopy(zh: "世界榜", en: "World board")
        }
    }

    static func periodCopy(_ period: L05SettleRankPeriod) -> CheinCopy {
        switch period {
        case .all: CheinCopy(zh: "累计", en: "All time")
        case .week: CheinCopy(zh: "本周", en: "This week")
        }
    }

    /// 更多 (MP rank-board `rb-more`), named after its board while one of them is shown.
    private var moreMenu: some View {
        let shown: CheinCopy = inMore ? rank.scope.map(Self.tabCopy) ?? Self.moreCopy : Self.moreCopy
        return Menu {
            ForEach(rank.more, id: \.self) { kind in
                Button {
                    onScope(kind)
                } label: {
                    if kind == rank.scope {
                        Label(Self.tabCopy(kind).text(lang), systemImage: "checkmark")
                    } else {
                        Text(Self.tabCopy(kind).text(lang))
                    }
                }
            }
        } label: {
            menuLabel(shown)
        }
        .accessibilityLabel(Text(CheinCopy(zh: "更多榜单", en: "More boards").text(lang)))
        .accessibilityValue(Text(inMore ? shown.text(lang) : ""))
    }

    private static let moreCopy = CheinCopy(zh: "更多", en: "More")

    private func menuLabel(_ copy: CheinCopy) -> some View {
        HStack(spacing: CheinRadius.xs / 2) {
            L05Text(copy: copy, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            Image(systemName: "chevron.down")
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: CheinSpace.hit)
        .contentShape(Rectangle())
    }

    /// What the old board offered and the approved page has no control for: a menu in the board's head.
    private var periodMenu: some View {
        Menu {
            ForEach(L05SettleRankPeriod.allCases, id: \.self) { period in
                Button {
                    onPeriod(period)
                } label: {
                    if period == rank.period {
                        Label(Self.periodCopy(period).text(lang), systemImage: "checkmark")
                    } else {
                        Text(Self.periodCopy(period).text(lang))
                    }
                }
            }
        } label: {
            menuLabel(Self.periodCopy(rank.period))
        }
        .accessibilityLabel(Text(CheinCopy(zh: "榜单时段", en: "Leaderboard period").text(lang)))
        .accessibilityValue(Text(Self.periodCopy(rank.period).text(lang)))
    }

    private var emptyState: some View {
        L05Status(
            symbol: "medal",
            title: CheinCopy(zh: "榜单还没有人", en: "Nobody on the leaderboard yet"),
            detail: CheinCopy(zh: "完成这一局就能上榜", en: "Finish this run to make the leaderboard")
        )
    }

    /// Podium when places 1, 2 and 3 are all known; then the rest in the server's order; my row pinned below.
    @ViewBuilder
    private func everyone(_ entries: [L05SettleRankEntry]) -> some View {
        // No podium at the accessibility sizes: a third of the width breaks a name into letters. Everyone is a row.
        let top = typeSize.isAccessibilitySize ? nil : Self.podium(entries)
        let rest = top == nil ? entries : Self.below(entries)
        let me = entries.first(where: \.mine)
        VStack(spacing: 0) {
            if let top {
                HStack(alignment: .bottom, spacing: CheinRadius.xs) {
                    podiumColumn(top.1, place: 2, block: CheinSpace.rowHeight + CheinRadius.xs, ring: CheinColor.textSecondary)
                    podiumColumn(top.0, place: 1, block: CheinSpace.rowHeight + CheinSpace.titleToContent + CheinRadius.s + 2, ring: CheinColor.warning)
                    podiumColumn(top.2, place: 3, block: CheinSpace.fieldHeight - CheinRadius.xs / 2, ring: CheinColor.textTertiary.opacity(0.8))
                }
                .padding(.top, CheinRadius.s - 2)
                .padding(.bottom, CheinRadius.s + 2)
            }
            if !rest.isEmpty {
                rowsGroup(rest.filter { !$0.mine })
            }
            if let me {
                meRow(me)
                    .padding(.top, CheinRadius.s - 2)
                    .padding(.horizontal, typeSize.isAccessibilitySize ? 0 : CheinSpace.side)
            }
        }
    }

    static func podium(_ entries: [L05SettleRankEntry]) -> (L05SettleRankEntry, L05SettleRankEntry, L05SettleRankEntry)? {
        guard let first = entries.first(where: { $0.place == 1 }),
              let second = entries.first(where: { $0.place == 2 }),
              let third = entries.first(where: { $0.place == 3 }) else { return nil }
        return (first, second, third)
    }

    /// The rows under the podium: everyone who does not stand on it. A second player on the same place stays in the list.
    static func below(_ entries: [L05SettleRankEntry]) -> [L05SettleRankEntry] {
        guard let top = podium(entries) else { return entries }
        let standing: Set<String> = [top.0.id, top.1.id, top.2.id]
        return entries.filter { !standing.contains($0.id) }
    }

    @ViewBuilder
    private func rowsGroup(_ rows: [L05SettleRankEntry]) -> some View {
        if !rows.isEmpty {
            VStack(spacing: 0) {
                ForEach(rows) { entry in row(entry) }
            }
            .padding(.vertical, CheinRadius.xs - 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            // The list stands 16 px inside the board's card; the largest text needs that room for the names.
            .padding(.horizontal, typeSize.isAccessibilitySize ? 0 : CheinSpace.side)
        }
    }

    private func name(_ entry: L05SettleRankEntry) -> CheinCopy {
        if let name = JourneyReportLiveMapping.text(entry.name) { return CheinCopy(zh: name, en: name) }
        return rank.scope == .teams ? CheinCopy(zh: "队伍", en: "Team") : CheinCopy(zh: "玩家", en: "Player")
    }

    private func speech(_ entry: L05SettleRankEntry) -> String {
        let who = name(entry).text(lang)
        if let place = entry.place {
            return lang == .en ? "No. \(place), \(who), \(entry.score)" : "第 \(place) 名，\(who)，\(entry.score)"
        }
        return lang == .en ? "\(who), \(entry.score)" : "\(who)，\(entry.score)"
    }

    private func mineSpeech(_ entry: L05SettleRankEntry) -> String {
        let who = Self.mineCopy(team: rank.scope == .teams).text(lang)
        let said = speech(entry)
        return lang == .en ? "\(who), \(said)" : "\(who)，\(said)"
    }

    private func podiumColumn(_ entry: L05SettleRankEntry, place: Int, block: CGFloat, ring: Color) -> some View {
        VStack(spacing: CheinRadius.xs - 2) {
            L05SettleAvatar(entry: entry, size: place == 1 ? CheinSpace.rowHeight + CheinRadius.s - 2 : CheinSpace.fieldHeight, ring: ring)
            L05Text(copy: name(entry), style: .footnote, weight: .bold, align: .center)
            L05Text(copy: CheinCopy(zh: entry.score, en: entry.score), style: .caption, color: CheinColor.textSecondary, align: .center)
            Text("\(place)")
                .font(.chein(.title1, weight: .black))
                .italic()
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(minHeight: block)
                .background {
                    UnevenRoundedRectangle(
                        cornerRadii: RectangleCornerRadii(topLeading: CheinRadius.s, bottomLeading: 0, bottomTrailing: 0, topTrailing: CheinRadius.s),
                        style: .continuous
                    )
                    .fill(LinearGradient(colors: [ring.opacity(0.4), ring.opacity(0)], startPoint: .top, endPoint: .bottom))
                }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(speech(entry)))
    }

    private var scored: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))
            : AnyLayout(HStackLayout(spacing: CheinSpace.side))
    }

    /// My name with the 我 mark beside it, under it at the accessibility sizes.
    private func meName(_ entry: L05SettleRankEntry) -> some View {
        let pair = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))
            : AnyLayout(HStackLayout(spacing: CheinRadius.xs / 2))
        return pair {
            L05Text(copy: name(entry), style: .body, weight: .medium)
            Text(Self.mineCopy(team: rank.scope == .teams).text(lang))
                .font(.chein(.caption, weight: .medium))
                .foregroundStyle(CheinColor.primaryText)
                .padding(.horizontal, CheinRadius.xs + 1)
                .padding(.vertical, CheinRadius.xs / 2 - 1)
                .background(CheinColor.warning, in: Capsule())
        }
    }

    private func row(_ entry: L05SettleRankEntry) -> some View {
        HStack(spacing: CheinSpace.side) {
            Text(entry.place.map { "\($0)" } ?? "–")
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(rank.scope == .team ? CheinColor.textPrimary : CheinColor.textTertiary)
                .monospacedDigit()
                .frame(minWidth: CheinSpace.titleToContent - 2, alignment: .leading)
            L05SettleAvatar(entry: entry, size: CheinSpace.fieldHeight - CheinSpace.titleToContent)
            // The score goes under the name at the accessibility sizes: beside it the name had some 60 pt left.
            scored {
                L05Text(copy: name(entry), style: .body, weight: .medium)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(entry.score)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textTertiary)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(speech(entry)))
    }

    private func meRow(_ entry: L05SettleRankEntry) -> some View {
        HStack(spacing: CheinSpace.side) {
            Text(entry.place.map { "\($0)" } ?? "–")
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .monospacedDigit()
                .frame(minWidth: CheinSpace.titleToContent - 2, alignment: .leading)
            L05SettleAvatar(entry: entry, size: CheinSpace.fieldHeight - CheinSpace.titleToContent)
            scored {
                meName(entry)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(entry.score)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.warning)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(mineSpeech(entry)))
    }
}

/// The player's picture (https only) or the first letter of the name on a white disc.
private struct L05SettleAvatar: View {
    let entry: L05SettleRankEntry
    let size: CGFloat
    var ring: Color? = nil

    var body: some View {
        ZStack {
            Circle().fill(CheinColor.primaryFill)
            if let raw = JourneyReportLiveMapping.https(entry.avatarURL), let url = URL(string: raw) {
                CheinRemotePicture(url: url, mode: .fill, fill: CheinColor.secondaryFill, ink: CheinColor.textSecondary)
                    .clipShape(Circle())
            } else if let letter = JourneyReportLiveMapping.text(entry.name)?.prefix(1) {
                Text(String(letter))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
            }
        }
        .frame(width: size, height: size)
        .overlay {
            if let ring {
                Circle()
                    .stroke(ring, lineWidth: CheinRadius.s / 4)
                    .padding(-CheinRadius.s / 8)
            }
        }
        .accessibilityHidden(true)
    }
}

/// English place endings: 1st, 2nd, 3rd, 4th, 11th, 12th, 13th, 21st, 102nd.
enum L05Ordinal {
    static func suffix(_ n: Int) -> String {
        let tens = abs(n) % 100
        if (11...13).contains(tens) { return "th" }
        switch abs(n) % 10 {
        case 1: return "st"
        case 2: return "nd"
        case 3: return "rd"
        default: return "th"
        }
    }
}
