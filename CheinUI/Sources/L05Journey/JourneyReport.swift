import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute
#if canImport(UIKit)
import UIKit
#endif

/// RJ.rankBoard — 全体 / 队内 fill tabs; podium (2 · 1 · 3) + rows 4…7 + my pinned row; team pane lists the crew.
struct L05RankBoard: View {
    var empty: Bool = false
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var tab = 0

    private let crew = CheinCopy(zh: "外滩夜行小队", en: "Bund Night Walk crew")

    var body: some View {
        if empty || L05Roster.people.count < 3 {
            L05Status(
                symbol: "medal",
                title: CheinCopy(zh: "榜单还没有人", en: "Nobody on the leaderboard yet"),
                detail: CheinCopy(zh: "完成这一局就能上榜", en: "Finish this run to make the leaderboard")
            )
        } else {
            VStack(alignment: .leading, spacing: 0) {
                L05RptTabs(
                    titles: [CheinCopy(zh: "全体", en: "Everyone"), CheinCopy(zh: "队内", en: "In team")],
                    index: $tab
                )
                .padding(.horizontal, CheinSpace.side)
                if tab == 1 {
                    teamPane
                } else {
                    everyonePane
                }
            }
        }
    }

    private var everyonePane: some View {
        VStack(spacing: 0) {
            podium
                .padding(.top, CheinRadius.s - 2)
                .padding(.bottom, CheinRadius.s + 2)
            rowsGroup {
                ForEach(Array(L05Roster.people.dropFirst(3).enumerated()), id: \.offset) { index, person in
                    personRow(person, place: index + 4, subtitle: nil, dimPlace: true)
                }
            }
            meRow
                .padding(.top, CheinRadius.s - 2)
        }
    }

    private var teamPane: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: CheinRadius.s - 2)
            rowsGroup {
                ForEach(Array(L05Roster.people.prefix(3).enumerated()), id: \.offset) { index, person in
                    personRow(person, place: index + 1, subtitle: crew, dimPlace: false)
                }
            }
        }
    }

    private func rowsGroup<Rows: View>(@ViewBuilder _ rows: () -> Rows) -> some View {
        VStack(spacing: 0) { rows() }
            .padding(.vertical, CheinRadius.xs - 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .clipShape(CheinRadius.continuous(CheinRadius.card))
    }

    private var podium: some View {
        HStack(alignment: .bottom, spacing: CheinRadius.xs) {
            podiumColumn(L05Roster.second, place: 2, block: CheinSpace.rowHeight + CheinRadius.xs, ring: CheinColor.textSecondary)
            podiumColumn(L05Roster.first, place: 1, block: CheinSpace.rowHeight + CheinSpace.titleToContent + CheinRadius.s + 2, ring: CheinColor.warning)
            podiumColumn(L05Roster.third, place: 3, block: CheinSpace.fieldHeight - CheinRadius.xs / 2, ring: CheinColor.textTertiary.opacity(0.8))
        }
    }

    private func podiumColumn(_ person: L05Person, place: Int, block: CGFloat, ring: Color) -> some View {
        Group {
            VStack(spacing: CheinRadius.xs - 2) {
                L05RptAvatar(
                    person: person,
                    size: place == 1 ? CheinSpace.rowHeight + CheinRadius.s - 2 : CheinSpace.fieldHeight,
                    ring: ring
                )
                L05Text(copy: person.name, style: .footnote, weight: .bold, align: .center)
                    .lineLimit(1)
                L05Text(copy: CheinCopy(zh: "\(person.score) 分", en: "\(person.score) pts"), style: .caption, color: CheinColor.textSecondary, align: .center)
                Text("\(place)")
                    .font(.chein(.title1, weight: .black))
                    .italic()
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: block)
                    .background {
                        UnevenRoundedRectangle(
                            cornerRadii: RectangleCornerRadii(topLeading: CheinRadius.s, bottomLeading: 0, bottomTrailing: 0, topTrailing: CheinRadius.s),
                            style: .continuous
                        )
                        .fill(LinearGradient(colors: [ring.opacity(0.4), ring.opacity(0)], startPoint: .top, endPoint: .bottom))
                    }
            }
            .frame(maxWidth: .infinity)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(lang == .en ? "No. \(place), \(person.name.en), \(person.score) pts" : "第 \(place) 名，\(person.name.zh)，\(person.score) 分"))
    }

    private func personRow(_ person: L05Person, place: Int, subtitle: CheinCopy?, dimPlace: Bool) -> some View {
        L05RptRow(action: { l05.open(CheinLink.to("friend-profile")) }) {
            HStack(spacing: CheinSpace.side) {
                Text("\(place)")
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(dimPlace ? CheinColor.textTertiary : CheinColor.textPrimary)
                    .monospacedDigit()
                    .frame(width: CheinSpace.titleToContent - 2, alignment: .leading)
                L05RptAvatar(person: person, size: CheinSpace.fieldHeight - CheinSpace.titleToContent)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    L05Text(copy: person.name, style: .body, weight: .medium)
                    if let subtitle {
                        L05Text(copy: subtitle, style: .subhead, color: CheinColor.textTertiary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(person.score)")
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textTertiary)
                    .monospacedDigit()
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
    }

    private var meRow: some View {
        let me = L05Roster.people.first(where: { $0.isMe }) ?? L05Roster.third
        return HStack(spacing: CheinSpace.side) {
            Text("3")
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.titleToContent - 2, alignment: .leading)
            L05RptAvatar(person: me, size: CheinSpace.fieldHeight - CheinSpace.titleToContent)
            HStack(spacing: CheinRadius.xs / 2) {
                L05Text(copy: me.name, style: .body, weight: .medium)
                Text(CheinCopy(zh: "我", en: "Me").text(lang))
                    .font(.chein(.caption, weight: .medium))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinRadius.xs + 1)
                    .padding(.vertical, CheinRadius.xs / 2 - 1)
                    .background(CheinColor.warning, in: Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(me.score)")
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.warning)
                .monospacedDigit()
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .combine)
    }
}

struct JourneyReportPage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var state: String
    /// The run's stops, coordinates, saved track and memory times. Live data fills it; previews use the DEBUG sample.
    /// Nil (or no coordinates) → no map: the page starts with the title and the three numbers.
    var route: JourneyReportRoute? = JourneyReportRoute.fixture
    /// C1 你走过的路 + C2 附近还有一条 (JourneyReportExtras.swift); nil or empty hides them.
    var extras: JourneyReportExtras? = JourneyReportExtras.fixture
    /// Link params (`activityId` / `topicId` / `runId`). Read only when live data (`JourneyReportData`) is
    /// registered; then `route` / `extras` above are ignored and every value comes from the provider.
    var params: [String: String] = [:]
    @State private var live = JourneyReportLiveState()
    /// Scrolled past the hero map: the bar shows the run's title (reference: the title comes into the bar).
    @State private var pastHero = false
    /// One refresh at a time; the shown report stays while it runs.
    @State private var refreshing = false
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var covers: [L05Cover] = []
    @State private var toast: CheinCopy?
    @State private var successes = 0
    @State private var warnings = 0
    /// The link of the last live 分享 tap is on its way.
    @State private var issuing = false
    /// That link; it lives only as long as the share sheet shows it.
    @State private var issued: String?
    /// `nodephoto`: the full-screen photo of a stop.
    @State private var photoShown = false
    @State private var walkingLegs: [[JourneyReportPoint]]?
    /// Held, not observed: only `JourneyReportHero` re-renders while the ruler moves, so a drag never rebuilds the page.
    @State private var ruler = JourneyReportRulerModel()
    /// Built only when the route, the shown stops or the walking legs change (never per ruler frame).
    @State private var builtPath: JourneyReportPath?

    private func present(_ kind: String, full: Bool, title: CheinCopy?) {
        covers.append(L05Cover(kind: kind, full: full, title: title))
    }

    private func presentShare() {
        present("share", full: false, title: CheinCopy(zh: "分享", en: "Share"))
    }

    private func presentRank() {
        present("rank", full: true, title: CheinCopy(zh: "榜单", en: "Leaderboard"))
    }

    private var pageTitle: CheinCopy { CheinCopy(zh: "本局战报", en: "This run's recap") }
    private var inProgress: Bool { state == "in-progress" }
    private var legacy: Bool { state == "legacy" }
    private var opensMemory: Bool {
        switch state {
        case "memory-loading", "memory-empty", "memory-fail":
            return true
        default:
            return false
        }
    }
    private static let blockingStates = ["loading", "missing-param", "signed-out", "gone", "no-permission", "error", "unavailable"]
    /// Live: no report yet (or one of another account) reads as loading, never as an empty 通关 page.
    private var blockedState: String? {
        if Self.blockingStates.contains(state) { return state }
        if isLive && report == nil { return "loading" }
        return nil
    }
    private var blocked: Bool { blockedState != nil }

    private var provider: JourneyReportData? { CheinData.resolve(JourneyReportData.self) }
    private var isLive: Bool { provider != nil }
    private var accountEpoch: Int { provider?.journeyReportAccountEpoch ?? 0 }
    /// The live report, only while it belongs to the signed-in account.
    private var report: JourneyReportLive? {
        guard let report = live.report, report.account == provider?.journeyReportAccount else { return nil }
        return report
    }
    private var shownRoute: JourneyReportRoute? { isLive ? (report == nil ? nil : live.route) : route }
    private var shownExtras: JourneyReportExtras? { isLive ? (report == nil ? nil : live.extras) : extras }

    /// The stops reached so far (in progress: the first three in the sample), with their route facts.
    /// Live: the stops the report lists.
    private var stops: [JourneyReportStop] {
        if isLive { return shownRoute?.stops ?? [] }
        return Array((route?.stops ?? []).prefix(doneCount))
    }

    /// What the path depends on; the path is rebuilt only when this changes.
    private struct PathInput: Equatable {
        var route: JourneyReportRoute?
        var legs: [[JourneyReportPoint]]?
    }

    private var pathInput: PathInput {
        guard !blocked, var shown = shownRoute else { return PathInput(route: nil, legs: nil) }
        shown.stops = stops
        return PathInput(route: shown, legs: walkingLegs)
    }

    /// Saved track → walking route between the stops → stops only; nil when no stop has a coordinate.
    private func rebuildPath() {
        let input = pathInput
        builtPath = input.route.flatMap { JourneyReportPath.build($0, walkingLegs: input.legs) }
    }

    /// Located stops that need walking directions (no saved track).
    private var walkingKey: [JourneyReportPoint] {
        guard let route = shownRoute, route.track.count < 2 else { return [] }
        return stops.compactMap(\.point)
    }

    var body: some View {
        let hero = builtPath
        L05Screen(
            title: hero != nil && pastHero && !blocked ? titleCopy : pageTitle,
            showsLargeTitle: false,
            overImage: hero != nil && !pastHero,
            // Live: 分享 in the bar and at the bottom issue the run's link on the tap and open the share sheet with it.
            trailing: barAction
        ) {
            ScrollView {
                VStack(spacing: 0) {
                    if blocked {
                        blockedBody
                    } else {
                        reportBody(hero)
                    }
                }
                .padding(.bottom, CheinSpace.side)
                .background(alignment: .top) {
                    GeometryReader { proxy in
                        Color.clear.preference(key: JourneyReportScrollKey.self,
                                               value: proxy.frame(in: .named(JourneyReportScrollKey.space)).minY)
                    }
                }
            }
            .coordinateSpace(name: JourneyReportScrollKey.space)
            // A running report changes on the server: pull to read it again. The shown report stays while reading,
            // and a failure says so once (`refreshNow`).
            .refreshable {
                guard isLive, report != nil, !refreshing else { return }
                refreshing = true
                await refreshNow()
                refreshing = false
            }
            .onPreferenceChange(JourneyReportScrollKey.self) { top in
                let past = hero != nil && top < -(JourneyReportHero.mapHeight - CheinSpace.hit * 2)
                if past != pastHero { pastHero = past }
            }
            // `play-modules` (CheinHost): the sample report scrolled to its end, C1 你走过的路 and C2 附近还有一条.
            .defaultScrollAnchor(state == "play-modules" ? .bottom : nil)
            .ignoresSafeArea(.container, edges: hero != nil ? .top : [])
            .background {
                JourneyReportPalette.ground.ignoresSafeArea()
            }
            .overlay(alignment: .top) {
                // The page runs up behind the clock and the bar (hero map). Scrolled down, the rows met the clock
                // with nothing behind it (journey-report@play-modules): the reference's dark fade under the bar.
                if hero != nil && !blocked { JourneyReportTopFade() }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // Live and finished without a share link and without a settle: no empty bar. A run of an activity
                // without a topic has no share link, and its 结算 still opens.
                if !blocked && (!isLive || inProgress || report?.shareURL != nil || settleLink != nil) { cta }
            }
        }
        .overlay {
            L05SheetStack(covers: $covers) { cover in
                switch cover.kind {
                case "share":
                    shareSheet
                case "rank", "memory":
                    sheetBody(cover.kind)
                default:
                    EmptyView()
                }
            }
        }
        .cheinCover(isPresented: $photoShown) { photoViewer }
        .l05Toast($toast, haptic: nil)
        .cheinHaptic(.success, trigger: successes)
        .cheinHaptic(.warning, trigger: warnings)
        .onAppear {
            rebuildPath()
            ruler.configure(count: stops.count)
            openMemorySheet()
        }
        .onChange(of: pathInput) { _, _ in rebuildPath() }
        .onChange(of: stops.count) { _, count in ruler.configure(count: count) }
        .onChange(of: state) { _, _ in
            ruler.configure(count: stops.count)
            openMemorySheet()
        }
        .task(id: walkingKey) { await loadWalking() }
        .task(id: live.loadKey(JourneyReportAsk.from(params))) { await loadLive() }
        .onAppear { dropForeignAccount() }
        .onChange(of: accountEpoch) { _, _ in dropForeignAccount() }
    }

    // MARK: Live data

    /// Head first; memory + play, then nearby, each alone. Nothing waits for the map.
    private func loadLive() async {
        guard let provider else {
            // No provider: previews / CheinHost keep the sample. A release build never shows it.
            if !CheinData.samplesAllowed { state = JourneyReportFailure.missing.rawValue }
            return
        }
        guard let ask = JourneyReportAsk.from(params) else {
            live = JourneyReportLiveState(reload: live.reload)
            state = JourneyReportFailure.missing.rawValue
            return
        }
        // Before the sign-in: nobody signs in for a page that cannot be read here.
        guard !L05JourneyLive.runsClosed else {
            live = JourneyReportLiveState(reload: live.reload)
            state = JourneyReportFailure.unavailable.rawValue
            return
        }
        guard let account = provider.journeyReportAccount else {
            live = JourneyReportLiveState(reload: live.reload)
            state = JourneyReportFailure.signedOut.rawValue
            return
        }
        live = JourneyReportLiveState(reload: live.reload)
        state = "loading"
        let head = await provider.journeyReport(ask)
        guard !Task.isCancelled else { return }
        guard provider.journeyReportAccount == account else {
            accountLeft(provider)
            return
        }
        switch head {
        case .loaded(let value) where value.account == account:
            live.report = value
            live.route = JourneyReportLiveMapping.route(report: value, play: nil, memory: nil)
            state = JourneyReportLiveMapping.state(value)
        case .loaded:
            // Read for another account: never shown.
            state = JourneyReportFailure.gone.rawValue
            return
        case .failed(let message):
            live.refusal = JourneyReportFailure.refusal(message)
            state = JourneyReportFailure.state(message)
            return
        case .empty, .loading:
            state = JourneyReportFailure.gone.rawValue
            return
        }
        guard let value = live.report else { return }
        await loadParts(provider, ask: ask, report: value, account: account, keepOnFailure: false)
    }

    /// Memory + play together, then nearby (finished runs only). On a refresh (`keepOnFailure`) a part that fails
    /// keeps what was already shown.
    private func loadParts(_ provider: JourneyReportData, ask: JourneyReportAsk, report value: JourneyReportLive,
                           account: String, keepOnFailure: Bool) async {
        async let memory = provider.journeyReportMemory(ask, runID: value.runID)
        async let play = provider.journeyReportPlay(ask, runID: value.runID)
        let (memoryLoad, playLoad) = await (memory, play)
        guard !Task.isCancelled, provider.journeyReportAccount == account, live.report == value else { return }
        let nextMemory = JourneyReportLiveState.Memory(memoryLoad)
        if !(keepOnFailure && nextMemory == .failed && live.memory.value != nil) { live.memory = nextMemory }
        if case .loaded(let read) = playLoad {
            live.play = read
        } else if !keepOnFailure {
            live.play = nil
        }
        live.route = JourneyReportLiveMapping.route(report: value, play: live.play, memory: live.memory.value)
        // Choices now; on a refresh the nearby card already shown stays until the new read answers.
        var extras = JourneyReportLiveMapping.extras(play: live.play, nearby: nil) ?? JourneyReportExtras()
        extras.nearby = keepOnFailure ? live.extras?.nearby : nil
        live.extras = extras.choices.isEmpty && extras.nearby == nil ? nil : extras
        guard value.finished, !value.inProgress else { return }
        let nearby = await provider.journeyReportNearby(ask, report: value, play: live.play)
        guard !Task.isCancelled, provider.journeyReportAccount == account, live.report == value else { return }
        live.extras = JourneyReportLiveMapping.extras(play: live.play, nearby: nearby)
    }

    /// 刷新结果: read the head again while the shown report stays. A new head for the same account replaces it;
    /// a failed read keeps the page as it is and says so once.
    private func refreshLive() {
        guard !refreshing, report != nil else { return }
        refreshing = true
        Task {
            await refreshNow()
            refreshing = false
        }
    }

    private func refreshNow() async {
        guard let provider, let ask = JourneyReportAsk.from(params), let account = provider.journeyReportAccount else {
            sayRefreshFailed()
            return
        }
        let head = await provider.journeyReport(ask)
        guard provider.journeyReportAccount == account else { return }
        guard live.applyRefresh(head, account: account), let value = live.report else {
            sayRefreshFailed()
            return
        }
        state = JourneyReportLiveMapping.state(value)
        await loadParts(provider, ask: ask, report: value, account: account, keepOnFailure: true)
    }

    private func sayRefreshFailed() {
        toast = Self.refreshFailed
        warnings += 1
    }

    private func said(_ outcome: CheinCopy) {
        toast = outcome
        successes += 1
    }

    /// 分享, live: the link is issued on the tap (one at a time) and goes straight into the sheet.
    private func shareLive() {
        guard !issuing, let provider, let asked = report else { return }
        issuing = true
        Task { @MainActor in
            let link = await provider.journeyReportShareLink(asked)
            issuing = false
            // Only for the run and account it was asked for.
            guard let link, let now = report, now.account == asked.account, now.runID == asked.runID else { return }
            guard !covers.contains(where: { $0.kind == "share" }) else { return }
            issued = link
            presentShare()
        }
    }

    @ViewBuilder
    private var shareSheet: some View {
        if !isLive {
            L05ShareSheet { said($0) }
        } else if let issued {
            L05ShareSheet(name: titleCopy, link: issued) { said($0) }
                .onDisappear { self.issued = nil }
        }
    }

    private static let refreshFailed = CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")

    /// The memory sheet's 重试: reads only the memory again.
    private func retryMemory() {
        guard let provider, let ask = JourneyReportAsk.from(params), let account = provider.journeyReportAccount,
              let value = report else { return }
        live.memory = .loading
        Task {
            let load = await provider.journeyReportMemory(ask, runID: value.runID)
            guard provider.journeyReportAccount == account, live.report == value else { return }
            live.memory = JourneyReportLiveState.Memory(load)
            live.route = JourneyReportLiveMapping.route(report: value, play: live.play, memory: live.memory.value)
        }
    }

    /// The account ended or changed while the head was read: that answer is not shown, and the page never stays on
    /// 加载中. Signed out shows 登录; another account reads the run again.
    private func accountLeft(_ provider: JourneyReportData) {
        live = JourneyReportLiveState(reload: live.reload)
        if provider.journeyReportAccount == nil { state = JourneyReportFailure.signedOut.rawValue } else { reloadLive() }
    }

    /// Signed out or switched account while the page was away: drop what was read and read again.
    /// Back from 登录 while signed out: read again.
    private func dropForeignAccount() {
        guard isLive else { return }
        if let loaded = live.report, loaded.account != provider?.journeyReportAccount {
            // Nothing of the last account stays open over the page.
            covers.removeAll()
            issued = nil
            photoShown = false
            live = JourneyReportLiveState(reload: live.reload + 1)
        } else if live.report == nil, state == JourneyReportFailure.signedOut.rawValue, provider?.journeyReportAccount != nil {
            reloadLive()
        }
    }

    private func reloadLive() {
        live.reload += 1
    }

    private func loadWalking() async {
        walkingLegs = nil
        #if canImport(MapKit)
        let points = walkingKey
        guard points.count >= 2 else { return }
        walkingLegs = await JourneyReportWalking.legs(between: points)
        #endif
    }

    private func openMemorySheet() {
        guard opensMemory else { return }
        guard !covers.contains(where: { $0.kind == "memory" }) else { return }
        present("memory", full: true, title: CheinCopy(zh: "本局回忆", en: "This run's memories"))
    }

    @ViewBuilder
    private var blockedBody: some View {
        switch blockedState ?? state {
        case "loading":
            JourneyReportSkeleton()
        case "missing-param":
            reportStatus(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { l05.back() }
        case "signed-out":
            reportStatus(symbol: "person.fill", title: CheinCopy(zh: "登录后查看战报", en: "Sign in to view the recap"), actionTitle: CheinCopy(zh: "登录", en: "Sign in")) { l05.open(CheinLink.to("login")) }
        case "gone":
            reportStatus(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "这一局不存在或无权查看", en: "This run doesn't exist or you can't view it"))
        case "no-permission":
            reportStatus(symbol: "lock", title: Self.refusalCopy(live.refusal))
        case "error":
            reportStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "战报暂未加载", en: "Recap hasn't loaded"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), busy: true) {
                if isLive { reloadLive() } else { state = "normal" }
            }
        case "unavailable":
            reportStatus(symbol: "lock", title: L05Unavailable.title)
        default:
            EmptyView()
        }
    }

    /// A refused run: the server's reason in Chinese, the page's own line in English and where no reason came.
    static func refusalCopy(_ reason: String?) -> CheinCopy {
        L05ServerLine.copy(reason, or: CheinCopy(zh: "暂时不能查看", en: "Can't view right now"))
    }

    private func reportStatus(
        symbol: String, title: CheinCopy, actionTitle: CheinCopy? = nil,
        busy: Bool = false, action: (() -> Void)? = nil
    ) -> some View {
        // `jstate`: a plain grey 28 px glyph, the title and the capsule, 14 px apart, in the middle of 560 px.
        VStack(spacing: CheinRadius.s + 2) {
            Image(systemName: symbol)
                .symbolVariant(.fill)
                .font(.chein(.title1))
                .foregroundStyle(JourneyReportPalette.tickMajor)
                .accessibilityHidden(true)
            L05Text(copy: title, style: .title3, weight: .bold, align: .center)
            if let actionTitle, let action {
                if busy {
                    L05BusyButton(title: actionTitle, compact: true, action: action)
                } else {
                    L05HitButton(haptic: .medium, action: action) {
                        L05Text(copy: actionTitle, weight: .semibold, color: CheinColor.primaryText, align: .center)
                            .padding(.horizontal, CheinSpace.cta / 2)
                            .frame(minHeight: CheinSpace.hit)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side * 2)
        .frame(maxWidth: .infinity, minHeight: 560)
    }

    /// ui-1 run-report (design/ui1-1222 C1 → C2): map + ruler (or the title alone when there is no coordinate),
    /// the three numbers, 名次 / 提示扣减 / 主题背包 / 本局回忆 / 同行席位, then 节点 with photos.
    private func reportBody(_ hero: JourneyReportPath?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let hero {
                JourneyReportHero(path: hero, stops: stops, pill: pill, title: titleCopy, subtitle: subtitle(hero), ruler: ruler)
            } else {
                JourneyReportTitleBlock(pill: pill, title: titleCopy, subtitle: subtitle(nil), onMap: false)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, JourneyReportSkeleton.top)
            }
            if !numbers.isEmpty {
                JourneyReportNumbers(items: numbers)
                    .padding(.top, hero == nil ? CheinRadius.s + 2 : CheinRadius.m)
            }
            if let report {
                liveRows(report)
                    .padding(.top, CheinRadius.s)
                liveNodes(report)
            } else {
                sampleRows
            }
            JourneyReportExtrasView(extras: shownExtras, finished: !inProgress)
        }
    }

    /// Live rows: each only when the server sent its value. 名次 opens 榜单 where the run names the route of its board;
    /// 同行席位 (batch 28) only when the link names the registration and the live lobby can open it; it has no value
    /// (the report sends no seat count), as in the approved page.
    private func liveRows(_ report: JourneyReportLive) -> some View {
        // A finished run without a place still opens its board, as in the mini-program: 暂无名次.
        let noPlace: CheinCopy? = rankAsk == nil ? nil : CheinCopy(zh: "暂无名次", en: "No rank yet")
        let rank = inProgress ? nil : JourneyReportLiveMapping.rank(report.rank) ?? noPlace
        let penalty = JourneyReportLiveMapping.penalty(report.penaltyText)
        let backpack = legacy ? nil : JourneyReportLiveMapping.backpack(report.backpackItems)
        let memory = !legacy
        let seats = JourneyReportLiveMapping.seatsPage(params, open: CheinData.resolve(L05JourneySeatsData.self) != nil)
        return Group {
            if rank != nil || penalty != nil || backpack != nil || memory || seats != nil {
                JourneyReportGroup {
                    if let rank {
                        JourneyReportRow(title: CheinCopy(zh: "名次", en: "Rank"), value: rank, strong: true, divider: false,
                                         action: rankAsk == nil ? nil : { presentRank() })
                    }
                    if let penalty {
                        JourneyReportRow(title: CheinCopy(zh: "提示扣减", en: "Hint deduction"), value: penalty, divider: rank != nil)
                    }
                    if let backpack {
                        JourneyReportRow(title: CheinCopy(zh: "主题背包", en: "Theme backpack"), value: backpack, divider: rank != nil || penalty != nil)
                    }
                    if memory {
                        JourneyReportRow(title: CheinCopy(zh: "本局回忆", en: "This run's memories"), divider: rank != nil || penalty != nil || backpack != nil) {
                            present("memory", full: true, title: CheinCopy(zh: "本局回忆", en: "This run's memories"))
                        }
                    }
                    if let seats {
                        JourneyReportRow(title: CheinCopy(zh: "同行席位", en: "Companion seats"), divider: rank != nil || penalty != nil || backpack != nil || memory) {
                            l05.open(CheinLink.to(seats))
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func liveNodes(_ report: JourneyReportLive) -> some View {
        if !report.nodes.isEmpty {
            Text(CheinCopy(zh: "节点", en: "Stops").text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(JourneyReportPalette.ink)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side + 6)
                .accessibilityAddTraits(.isHeader)
            JourneyReportGroup {
                ForEach(Array(report.nodes.enumerated()), id: \.offset) { index, node in
                    JourneyReportNodeRow(
                        number: index + 1,
                        name: JourneyReportLiveMapping.copy(node.name) ?? JourneyReportLiveMapping.stopName(index),
                        kind: JourneyReportLiveMapping.kind(node.assist),
                        score: node.score,
                        photo: JourneyReportLiveMapping.photo(node.photoURL),
                        divider: index > 0,
                        // The full-size viewer loads https photos only.
                        action: photoAction(node, at: index)
                    )
                }
            }
            .padding(.top, CheinRadius.s)
        }
    }

    private func photoAction(_ node: JourneyReportLiveNode, at index: Int) -> (() -> Void)? {
        guard JourneyReportLiveMapping.https(node.photoURL) != nil else { return nil }
        return { presentPhoto(index) }
    }

    private func presentPhoto(_ stop: Int) {
        live.photo = stop
        photoShown = true
    }

    private var titleCopy: CheinCopy {
        guard isLive else { return L05ReportData.theme }
        return JourneyReportLiveMapping.copy(live.play?.topicName) ?? pageTitle
    }

    /// The prototype's rows and stops (previews / CheinHost only).
    private var sampleRows: some View {
        VStack(alignment: .leading, spacing: 0) {
            JourneyReportGroup {
                if !inProgress {
                    JourneyReportRow(title: CheinCopy(zh: "名次", en: "Rank"), value: CheinCopy(zh: "第 3 名", en: "3rd place"), strong: true, divider: false, action: presentRank)
                }
                JourneyReportRow(title: CheinCopy(zh: "提示扣减", en: "Hint deduction"), value: L05ReportData.hintCost, divider: !inProgress)
                if !legacy {
                    JourneyReportRow(title: CheinCopy(zh: "主题背包", en: "Theme backpack"), value: L05ReportData.backpack)
                    JourneyReportRow(title: CheinCopy(zh: "本局回忆", en: "This run's memories")) {
                        present("memory", full: true, title: CheinCopy(zh: "本局回忆", en: "This run's memories"))
                    }
                }
                JourneyReportRow(title: CheinCopy(zh: "同行席位", en: "Companion seats"), value: CheinCopy(zh: "3 人", en: "3 people")) {
                    l05.open(CheinLink.to("journey-seats"))
                }
            }
            .padding(.top, CheinRadius.s)
            Text(CheinCopy(zh: "节点", en: "Stops").text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(JourneyReportPalette.ink)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side + 6)
                .accessibilityAddTraits(.isHeader)
            JourneyReportGroup {
                ForEach(Array(visibleNodes.enumerated()), id: \.offset) { index, node in
                    JourneyReportNodeRow(
                        number: index + 1,
                        name: node.name,
                        kind: node.kind,
                        score: node.score,
                        photo: node.picture,
                        divider: index > 0,
                        action: node.picture == nil ? nil : { photoShown = true }
                    )
                }
            }
            .padding(.top, CheinRadius.s)
        }
    }

    private var pill: CheinCopy? {
        if let report { return JourneyReportLiveMapping.pill(report) }
        if inProgress { return CheinCopy(zh: "进行中", en: "In progress") }
        if legacy { return CheinCopy(zh: "主题记录", en: "Theme record") }
        return CheinCopy(zh: "通关", en: "Cleared")
    }

    /// Date · place, plus the walked distance only when the run saved a track and the server sent its length.
    private func subtitle(_ hero: JourneyReportPath?) -> CheinCopy {
        let base: CheinCopy = isLive ? (report.flatMap { JourneyReportLiveMapping.date($0) } ?? CheinCopy(zh: "", en: "")) : L05ReportData.event
        guard hero?.source == .track, !inProgress, let meters = shownRoute?.walkedMeters else { return base }
        let km = String(format: "%.2f", meters / 1000)
        let join = base.zh.isEmpty ? "" : " · "
        return CheinCopy(zh: "\(base.zh)\(join)\(km) 公里", en: "\(base.en)\(join)\(km) km")
    }

    private var doneCount: Int {
        if isLive { return report?.nodes.count ?? 0 }
        return inProgress ? 3 : L05ReportData.nodes.count
    }

    private var visibleNodes: [L05Node] {
        Array(L05ReportData.nodes.prefix(doneCount))
    }

    /// 完成节点 · 用时 · 解谜分 (C1/C2 order). A value the run has not produced yet is left out, never "—".
    private var numbers: [JourneyReportNumber] {
        if isLive { return report.map(JourneyReportLiveMapping.numbers) ?? [] }
        let total = L05ReportData.nodes.count
        var items = [JourneyReportNumber(value: "\(doneCount) / \(total)", label: CheinCopy(zh: "完成节点", en: "Stops done"))]
        if !inProgress { items.append(JourneyReportNumber(value: "1:42", label: CheinCopy(zh: "用时", en: "Time"))) }
        items.append(JourneyReportNumber(value: inProgress ? "420" : "905", label: CheinCopy(zh: "解谜分", en: "Puzzle points")))
        return items
    }

    /// The live settle of the shown run: only with the settle provider, a finished run and plain ids.
    private var settleLink: String? { settleAsk?.link }

    /// The run whose 全体 board 名次 opens: the board is the route's, so the report must name it.
    private var rankAsk: JourneySettleAsk? { settleAsk?.topicID == nil ? nil : settleAsk }

    /// 分享 in the bar, as the approved page: the server's link of the shown report, else no button.
    private var barShare: URL? { isLive && !blocked ? report?.shareURL : nil }

    /// The bar's 分享: the share sheet; none over a state without a report.
    private var barAction: L05BarAction? {
        let share = CheinCopy(zh: "分享", en: "Share")
        if isLive {
            return barShare == nil ? nil : L05BarAction(symbol: "square.and.arrow.up", label: share, action: shareLive)
        }
        return blocked ? nil : L05BarAction(symbol: "square.and.arrow.up", label: share, action: presentShare)
    }

    private var settleAsk: JourneySettleAsk? {
        guard isLive, CheinData.resolve(L05JourneySettleData.self) != nil, let report, report.finished, !report.inProgress,
              let ask = JourneySettleAsk.from(L05Frame.parse(JourneySettleAsk(activityID: report.activityID, topicID: report.topicID,
                                                                               runID: report.runID).link).params) else { return nil }
        return ask
    }

    private var cta: some View {
        L05RptCTA(vertical: typeSize.isAccessibilitySize || inProgress) {
            if inProgress {
                L05BusyButton(title: CheinCopy(zh: "刷新结果", en: "Refresh results"), kind: .secondary) {
                    if isLive { refreshLive() } else { said(CheinCopy(zh: "已是最新结果", en: "Results are up to date")) }
                }
            } else if isLive {
                // batch 28: 结算 opens the live journey-settle of this run (its ids only), once the run has ended.
                if let settle = settleLink {
                    Button(CheinCopy(zh: "结算", en: "Results").text(lang)) {
                        l05.open(CheinLink.to(settle))
                    }
                    .buttonStyle(JourneyReportCapsuleStyle(prominent: false))
                }
                if report?.shareURL != nil {
                    Button(action: shareLive) {
                        HStack(spacing: CheinRadius.xs) {
                            Text(CheinCopy(zh: "分享", en: "Share").text(lang))
                            if issuing {
                                ProgressView()
                                    .controlSize(.small)
                                    .tint(JourneyReportPalette.onInk)
                            }
                        }
                    }
                    .buttonStyle(JourneyReportCapsuleStyle(prominent: true))
                }
            } else {
                Button(CheinCopy(zh: "结算", en: "Results").text(lang)) {
                    l05.open(CheinLink.to("journey-settle"))
                }
                .buttonStyle(JourneyReportCapsuleStyle(prominent: false))
                Button(CheinCopy(zh: "分享", en: "Share").text(lang), action: presentShare)
                    .buttonStyle(JourneyReportCapsuleStyle(prominent: true))
            }
        }
    }

    @ViewBuilder
    private func sheetBody(_ kind: String) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                switch kind {
                case "rank":
                    if let ask = rankAsk, let settle = CheinData.resolve(L05JourneySettleData.self) {
                        JourneyReportLiveRank(provider: settle, ask: ask)
                    } else if !isLive {
                        L05RankBoard()
                    }
                default:
                    if isLive { liveMemorySheet } else { memorySheet }
                }
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.bottom, CheinSpace.titleToContent - 2)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    /// `nodephoto` (`cover: true`): the photo on black over the whole screen, 110 px from its top; × closes it.
    /// Live, the photos of the other stops are a swipe away.
    private var photoViewer: some View {
        Group {
            if isLive {
                JourneyReportPhotoPager(photos: JourneyReportLiveMapping.photos(report), start: live.photo ?? 0)
            } else {
                JourneyReportPhotoPage {
                    CheinPicture(L05Pic.cover(0), mode: .fit)
                        .aspectRatio(L05RptPhotoRatio.value(L05Pic.cover(0)), contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
                        .accessibilityElement()
                        .accessibilityLabel(Text(CheinCopy(zh: "节点照片", en: "Stop photo").text(lang)))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(JourneyReportPalette.ground.ignoresSafeArea())
    }

    @ViewBuilder
    private var memorySheet: some View {
        switch state {
        case "memory-loading":
            L05Skeleton()
        case "memory-empty":
            L05Text(
                copy: CheinCopy(zh: "这一局还没有回忆", en: "This run has no memories yet"),
                style: .body,
                weight: .bold,
                align: .center
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, CheinSpace.sectionTop)
        case "memory-fail":
            VStack(spacing: CheinSpace.side) {
                L05Text(
                    copy: CheinCopy(zh: "回忆暂未加载", en: "Memories haven't loaded"),
                    style: .body,
                    weight: .bold,
                    align: .center
                )
                .frame(maxWidth: .infinity)
                L05BusyButton(title: CheinCopy(zh: "重试", en: "Retry")) { state = "normal" }
            }
            .padding(.vertical, CheinSpace.sectionTop)
        default:
            L05Text(copy: CheinCopy(zh: "探索者 · 阿柚 · 小北", en: "Explorer · A-You · Xiao Bei"), style: .footnote, color: CheinColor.textSecondary)
                .padding(.bottom, CheinRadius.s)
            ForEach(Array(L05Memories.beats.enumerated()), id: \.offset) { index, beat in
                memoryRow(beat)
                    .l05RptStagger(index)
            }
        }
    }

    /// 本局回忆 from the server: own stops and own photos (companions' photos only with the server's consent fact).
    @ViewBuilder
    private var liveMemorySheet: some View {
        switch live.memory {
        case .loading:
            L05Skeleton()
        case .empty:
            L05Text(copy: CheinCopy(zh: "这一局还没有回忆", en: "This run has no memories yet"), style: .body, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, CheinSpace.sectionTop)
        case .failed:
            VStack(spacing: CheinSpace.side) {
                L05Text(copy: CheinCopy(zh: "回忆暂未加载", en: "Memories haven't loaded"), style: .body, weight: .bold, align: .center)
                    .frame(maxWidth: .infinity)
                L05BusyButton(title: CheinCopy(zh: "重试", en: "Retry")) { retryMemory() }
            }
            .padding(.vertical, CheinSpace.sectionTop)
        case .ready(let memory):
            if let participants = memory.participants, participants > 0 {
                L05Text(copy: CheinCopy(zh: "\(participants) 人同行", en: participants == 1 ? "1 person" : "\(participants) people"), style: .footnote, color: CheinColor.textSecondary)
                    .padding(.bottom, CheinRadius.s)
            }
            ForEach(Array(memory.moments.enumerated()), id: \.offset) { index, moment in
                liveMemoryRow(moment)
                    .l05RptStagger(index)
            }
        }
    }

    private func liveMemoryRow(_ moment: JourneyReportLiveMoment) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let day = L05Day.copy(moment.dayText) {
                L05Text(copy: day, style: .caption, color: CheinColor.textTertiary)
                    .padding(.vertical, CheinRadius.xs - 2)
            }
            HStack(alignment: .top, spacing: CheinRadius.s) {
                Circle()
                    .fill(JourneyReportPalette.ink)
                    .frame(width: CheinRadius.s - 2, height: CheinRadius.s - 2)
                    .padding(.top, CheinRadius.xs - 2)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    HStack(alignment: .firstTextBaseline) {
                        if let place = JourneyReportLiveMapping.copy(moment.place) {
                            L05Text(copy: place, style: .body, weight: .bold)
                        }
                        Spacer(minLength: CheinRadius.xs)
                        if let time = JourneyReportLiveMapping.text(moment.timeText) {
                            Text(time)
                                .font(.chein(.caption))
                                .monospacedDigit()
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                    }
                    if let note = JourneyReportLiveMapping.copy(moment.text) {
                        L05Text(copy: note, style: .footnote, color: CheinColor.textSecondary)
                    }
                    if let url = moment.pictureURL, url.scheme == "https" {
                        AsyncImage(url: url) { image in
                            image.resizable().aspectRatio(contentMode: .fill)
                        } placeholder: {
                            JourneyReportPalette.line
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: CheinSpace.rowHeight * 2 + CheinSpace.side / 2 - 2)
                        .clipShape(RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous))
                        .padding(.top, CheinRadius.xs / 2)
                        .accessibilityHidden(true)
                    }
                }
            }
            .padding(.bottom, CheinRadius.s + 2)
        }
        .accessibilityElement(children: .combine)
    }

    private func memoryRow(_ beat: L05Memory) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let day = beat.day {
                L05Text(copy: day, style: .caption, color: CheinColor.textTertiary)
                    .padding(.vertical, CheinRadius.xs - 2)
            }
            HStack(alignment: .top, spacing: CheinRadius.s) {
                Circle()
                    .fill(JourneyReportPalette.ink)
                    .frame(width: CheinRadius.s - 2, height: CheinRadius.s - 2)
                    .padding(.top, CheinRadius.xs - 2)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    HStack(alignment: .firstTextBaseline) {
                        L05Text(copy: beat.place, style: .body, weight: .bold)
                        Spacer(minLength: CheinRadius.xs)
                        Text(beat.time)
                            .font(.chein(.caption))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    if let note = beat.note {
                        L05Text(copy: note, style: .footnote, color: CheinColor.textSecondary)
                    }
                    if let picture = beat.picture {
                        CheinPicture(picture)
                            .frame(maxWidth: .infinity)
                            .frame(height: CheinSpace.rowHeight * 2 + CheinSpace.side / 2 - 2)
                            .clipShape(RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous))
                            .padding(.top, CheinRadius.xs / 2)
                            .accessibilityHidden(true)
                    }
                }
            }
            .padding(.bottom, CheinRadius.s + 2)
        }
        .accessibilityElement(children: .combine)
    }
}

/// One page of the photo viewer: the picture 110 px from the top, scrolled only when it is taller than the screen.
private struct JourneyReportPhotoPage<Picture: View>: View {
    @ViewBuilder var picture: () -> Picture

    var body: some View {
        ScrollView {
            picture()
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.hit + CheinRadius.s)
                .padding(.bottom, CheinSpace.titleToContent)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

/// The stop photos of a live report: opens on the tapped stop, the others by swiping sideways.
private struct JourneyReportPhotoPager: View {
    let photos: [JourneyReportStopPhoto]
    @State private var shown: Int
    @Environment(\.cheinLang) private var lang

    init(photos: [JourneyReportStopPhoto], start: Int) {
        self.photos = photos
        _shown = State(initialValue: start)
    }

    var body: some View {
        TabView(selection: $shown) {
            ForEach(photos) { photo in
                JourneyReportPhotoPage { picture(photo) }
                    .tag(photo.id)
            }
        }
        .journeyReportPaged()
    }

    private func picture(_ photo: JourneyReportStopPhoto) -> some View {
        AsyncImage(url: photo.url) { phase in
            switch phase {
            case .success(let image):
                image.resizable().aspectRatio(contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
                    .accessibilityElement()
                    .accessibilityLabel(Text(Self.label(photo).text(lang)))
            case .failure:
                L05Text(copy: CheinCopy(zh: "照片加载失败", en: "Couldn't load the photo"), style: .footnote, color: CheinColor.textSecondary, align: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3)
            case .empty:
                waiting
            @unknown default:
                waiting
            }
        }
    }

    private var waiting: some View {
        ProgressView()
            .tint(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3)
    }

    static func label(_ photo: JourneyReportStopPhoto) -> CheinCopy {
        CheinCopy(zh: photo.name.zh + "，节点照片", en: photo.name.en + ", stop photo")
    }
}

private extension View {
    /// Sideways pages without dots; the page style is iOS only (the package also builds for macOS).
    @ViewBuilder
    func journeyReportPaged() -> some View {
        #if os(iOS)
        tabViewStyle(.page(indexDisplayMode: .never))
        #else
        self
        #endif
    }
}

/// `nodephoto` shows the whole picture at its own aspect (`width:100%`, natural height).
enum L05RptPhotoRatio {
    static func value(_ path: String) -> CGFloat {
        #if canImport(UIKit)
        if let size = CheinAssets.pixelSize(path) {
            return size.width / size.height
        }
        #endif
        return 4.0 / 3.0
    }
}

/// What the live page has read so far. Each part is nil / `.loading` until it arrives and stays so on failure.
struct JourneyReportLiveState: Equatable {
    enum Memory: Equatable {
        case loading, empty, failed
        case ready(JourneyReportLiveMemory)

        var value: JourneyReportLiveMemory? {
            if case .ready(let memory) = self { return memory }
            return nil
        }
    }

    var reload = 0
    var report: JourneyReportLive?
    var route: JourneyReportRoute?
    var play: JourneyReportLivePlay?
    var extras: JourneyReportExtras?
    var memory: Memory = .loading
    /// The stop (its place in the report) whose photo the viewer opens on.
    var photo: Int?
    /// Why the server refused the run, in its own Chinese words; nil without a reason.
    var refusal: String?

    struct LoadKey: Hashable {
        var ask: JourneyReportAsk?
        var reload: Int
    }

    func loadKey(_ ask: JourneyReportAsk?) -> LoadKey { LoadKey(ask: ask, reload: reload) }

    /// A refresh result. Only a new report for the same account replaces the shown one (and its route, keeping the
    /// play and memory already read); a failure, an empty answer or another account's report leaves everything as it
    /// is. Returns whether it replaced.
    mutating func applyRefresh(_ head: CheinLoad<JourneyReportLive>, account: String) -> Bool {
        guard report != nil, case .loaded(let value) = head, value.account == account else { return false }
        report = value
        route = JourneyReportLiveMapping.route(report: value, play: play, memory: memory.value)
        return true
    }
}

extension JourneyReportLiveState.Memory {
    init(_ load: CheinLoad<JourneyReportLiveMemory>) {
        switch load {
        case .loaded(let memory): self = memory.moments.isEmpty && memory.participants == nil ? .empty : .ready(memory)
        case .empty: self = .empty
        case .failed, .loading: self = .failed
        }
    }
}

/// `journey-report@loading`: 300 px map block, 70 px numbers block, then the list skeleton.
struct JourneyReportSkeleton: View {
    /// `padding: 108px 16px 0` of the loading state and of a report without a map.
    static let top: CGFloat = 108
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: CheinRadius.s + 2) {
            L05RptShimmer(height: 300, radius: CheinRadius.m)
            L05RptShimmer(height: 70, radius: CheinRadius.m)
            L05InvSkeleton(kind: .list)
                .padding(.horizontal, -CheinSpace.side)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, Self.top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "加载中", en: "Loading").text(lang)))
    }
}

/// 榜单 of the live report: the board journey-settle shows for the same run (`L05SettleRankBoard`, the same reads).
private struct JourneyReportLiveRank: View {
    let provider: any L05JourneySettleData
    let ask: JourneySettleAsk
    @State private var run: (any L05SettleRun)?
    @State private var opened = false
    @Environment(\.cheinLang) private var lang

    private var live: L05SettleLive {
        if let run { return run.l05Live }
        return opened ? .unavailable : .loading
    }

    private var signInShown: Bool { run?.l05SignInShown ?? false }

    var body: some View {
        Group {
            switch live {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3)
                    .accessibilityLabel(Text(CheinCopy(zh: "加载中", en: "Loading").text(lang)))
            case .ready:
                board
            case .signedOut:
                L05Status(symbol: "person", title: CheinCopy(zh: "登录后查看", en: "Sign in to view"), actionTitle: CheinCopy(zh: "登录", en: "Sign in")) { run?.l05SignIn() }
            case .missing, .unavailable:
                L05Unavailable()
            case .gone, .notFinished, .failed:
                L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "榜单暂未加载", en: "The leaderboard hasn't loaded yet"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload")) { run?.l05Load() }
            }
        }
        .onAppear {
            guard !opened else { return }
            opened = true
            run = provider.l05OpenSettle(ask)
            run?.l05Load()
        }
        .onChange(of: live) { _, now in
            if case .ready = now { run?.l05LoadRank() }
        }
        .onChange(of: signInShown) { was, now in
            if was && !now { run?.l05Load() }
        }
    }

    @ViewBuilder
    private var board: some View {
        if let run, JourneySettleLivePage.hasBoard(run.l05Rank) {
            L05SettleRankBoard(rank: run.l05Rank, kept: nil, onScope: { run.l05SelectRankScope($0) },
                               onPeriod: { run.l05SelectRankPeriod($0) }, onRetry: { run.l05LoadRank() })
        } else {
            L05Unavailable()
        }
    }
}

/// The dark fade behind the clock and the bar buttons of 本局战报 (reference `.jr1-fd`: 62 % → 34 % at 70 % of the
/// bar → clear 40 px under it). The only dark at the top: the map's own fade starts lower.
/// Drawn over the scrolling page, so rows scrolled up under the bar fade out instead of meeting the clock.
private struct JourneyReportTopFade: View {
    var body: some View {
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top
            let height = top + 40
            LinearGradient(
                stops: [
                    .init(color: JourneyReportPalette.ground.opacity(0.62), location: 0),
                    .init(color: JourneyReportPalette.ground.opacity(0.34), location: 0.7 * top / height),
                    .init(color: JourneyReportPalette.ground.opacity(0), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(width: geo.size.width, height: height)
            .offset(y: -top)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The top of the report's scrolling content, in the scroll view's space (negative once scrolled).
private struct JourneyReportScrollKey: PreferenceKey {
    static let space = "journey-report-scroll"
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}
