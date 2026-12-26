import CheinRoute
import MapKit
import SwiftUI

@MainActor struct RoamHistoryView: View {
    let reader: any RoamExperienceReading
    var liveDestination: (() -> AnyView)? = nil
    /// 那年今日 / 月度回顾 reader; nil shows each tool's own "not configured" state.
    var toolsReader: (any RoamPassportToolsReading)? = nil
    /// Owner-only export; nil hides the 导出 tool.
    var privateToolsReader: (any RoamPrivateToolsServing)? = nil
    var anniversaryRouteDestination: ((String) -> AnyView)? = nil
    @State private var historyRead = RoamHistoryListRead()
    /// RHIST-3: empty / in-progress states offer the MP next step (出发第一次漫游 / 回到地图).
    @Environment(\.dismiss) private var dismissHistory
    @Environment(\.locale) private var historyLocale
    @Environment(\.dynamicTypeSize) private var historyTypeSize
    @State private var startFirstWalk = false
    @State private var liveEntry = RoamHistoryLiveEntry()
    @State private var localWalk = RoamHistoryLocalWalkState()
    @State private var historyTool: RoamHistoryToolDestination?
    @State private var historyToolTicket = UUID()
    @Namespace private var hero
    @ViewBuilder private var unreadableNotice: some View {
        CYSectionFailure {
            Text("roam.historyLocal.unreadable")
        } actions: {
            Button("action.retry", action: load).accessibilityIdentifier("roam.historyLocal.retry")
        }
    }
    var body: some View {
        let records = historyRead.records(for: reader)
        let error = historyRead.error(for: reader)
        let loaded = historyRead.loaded(for: reader)
        ScrollView {
            // vf 12-11: MP `.hs` blocks stack on 24rpx (12 pt) card margins, not a 16 pt grid.
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x3) {
                RoamExperienceNotice(offline: reader.isOfflineExample)
                    .padding(.horizontal, CYDS.Space.pageX)
                if let error {
                    CYGroupedSectionCard {
                        if RoamHistoryErrorPresentation.resolve(error: error) == .denied {
                            Label("roam.history.denied", systemImage: "lock")
                                .foregroundStyle(CYDS.Tone.text2)
                                .accessibilityIdentifier("roam.experience.history.denied")
                        } else { RoamExperienceIssue(error: error, retry: load, failureTitle: "roam.history.loadFailed") }
                    }
                }
                // MP history-loading: 正在读取漫游记录… in words (P10), not a bare spinner.
                else if !loaded {
                    CYGroupedSectionCard {
                        CYSkeleton(variant: .row, label: "roamSub.w208.history.loading")
                    }
                }
                else if records.isEmpty {
                    RoamHistoryRemoteStatusBanner()   // RHIST-2
                        .padding(.horizontal, CYDS.Space.pageX)
                    if toolsReader != nil {
                        RoamHistoryToolsRow(reader: toolsReader, privateTools: privateToolsReader, anniversaryRouteDestination: anniversaryRouteDestination, openTool: showHistoryTool)
                            .padding(.horizontal, CYDS.Space.pageX)
                    }
                    CYGroupedSectionCard {
                        if let keys = localWalk.noticeKeys(reader: reader) {
                            CYEmptyState(systemImage: "pause.circle", LocalizedStringKey(keys.title), detail: LocalizedStringKey(keys.hint),
                                         actionTitle: "roam.historyLocal.backToMap", actionIdentifier: "roam.history.backToMap",
                                         action: { dismissHistory() })
                                .accessibilityIdentifier("roam.experience.history.unfinished")
                        } else {
                            // MP scene-roam-history: cy-empty kind="empty" (MP illustration), 还没有漫游记录, no sub, 出发第一次漫游.
                            CYEmptyState(systemImage: "tray", "roam.experience.historyEmpty",
                                         actionTitle: "roamSub.w208.history.emptyCTA", actionIdentifier: "roam.history.startFirst",
                                         actionStyle: .primary,
                                         action: { if liveDestination != nil { startFirstWalk = true } else { dismissHistory() } })
                                // The 出发第一次漫游 destination is declared on the ScrollView below, never inside this lazy row.
                                .accessibilityElement(children: .contain)
                                .accessibilityIdentifier("roam.experience.history.empty")
                        }
                    }
                    if localWalk.failed(reader: reader) {
                        CYGroupedSectionCard { unreadableNotice }
                    }
                    if liveEntry.canOpen(reader: reader, hasDestination: liveDestination != nil) {
                        let presentationID = liveEntry.presentationID
                        Button("roam.experience.live", systemImage: "figure.walk") {
                            liveEntry.activate(reader: reader, hasDestination: liveDestination != nil, presentationID: presentationID)
                        }
                        .buttonStyle(.cy(.primary, fullWidth: true))
                        .padding(.horizontal, CYDS.Space.pageX)
                        .accessibilityIdentifier("roam.experience.history.live.open")
                    }
                } else {
                    // RHIST-7: the local-unreadable warning also shows above existing rows (MP index.wxml:7).
                    if localWalk.failed(reader: reader) {
                        CYGroupedSectionCard { unreadableNotice }
                    }
                    RoamHistoryRemoteStatusBanner()   // RHIST-2: server page unreadable, local rows only
                        .padding(.horizontal, CYDS.Space.pageX)
                    let summary = RoamHistorySummary(records)
                    // Mini-program order: total (big km, then trips and shops), tools, fog map, then run cards.
                    // vf 12-11: MP `.hs-total` sits on the page (no card): padding 8rpx 32rpx 32rpx, the km in
                    // data-2xl 900 italic with a body-600 tertiary unit (gap 12rpx), then the row 20rpx below.
                    VStack(alignment: .leading, spacing: VFHistoryMetric.totalRowTop) {
                        HStack(alignment: .firstTextBaseline, spacing: VFHistoryMetric.totalUnitGap) {
                            Group {
                                if let distance = summary.knownKilometers, summary.tripsWithDistance > 0 {
                                    Text(distance, format: .number.precision(.fractionLength(2)))
                                        .cyNumericRoll(distance)
                                } else { Text(verbatim: "—").accessibilityLabel(Text("growth.unknownValue")) }
                            }
                            .cyText(.data2XL, weight: .black, monospacedDigit: true)
                            .italic()
                            .foregroundStyle(CYColor.textPrimary)
                            .cyWrapText()
                            Text("roam.history.km").cyText(.bodyCompact, weight: .semibold).foregroundStyle(CYColor.textTertiary)
                        }
                        .accessibilityElement(children: .combine)
                        // 次漫游 · 家店 · 用时 columns under the total, as in the mini-program.
                        VFHistoryTotalStrip(records: records)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, CYDS.Space.x1)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.bottom, CYDS.Space.x1)
                    if toolsReader != nil {
                        RoamHistoryToolsRow(reader: toolsReader, privateTools: privateToolsReader, anniversaryRouteDestination: anniversaryRouteDestination, openTool: showHistoryTool)
                            .padding(.horizontal, CYDS.Space.pageX)
                    }
                    // pp11: MP hs-fogmap (已点亮区域 / 仍有迷雾) sits between the tools and the first RunCard.
                    PP11RoamHistoryFogMapCard(records: records)
                    ForEach(Array(records.enumerated()), id: \.element.id) { index, record in
                        if RoamHistoryMonthHead.isNewMonth(record, after: index > 0 ? records[index - 1] : nil), let date = record.recordedAt {
                            // vf 12-11: MP `.hs-month` label 700 text-tertiary, padding 16rpx 32rpx.
                            Text(date, format: .dateTime.year().month(.wide))
                                .cyText(.meta, weight: .bold).foregroundStyle(CYColor.textTertiary)
                                .accessibilityAddTraits(.isHeader)
                                .padding(.horizontal, CYDS.Space.pageX)
                                .padding(.top, CYDS.Space.x2)
                        }
                        // Mini-program RunCard: route sketch on top, then route icon + title with dateCard, three stats, badges.
                        NavigationLink { RoamHistoryDetailView(reader: reader, timestamp: record.ts, hero: hero) } label: {
                            // vf 12-11: MP `.rc` — margin 0 32rpx, radius-lg, bg-surface-subtle, overflow hidden: the
                            // 686×360rpx map fills the card's top edge to edge, then `.rc__body` padding 24/28/28rpx.
                            VStack(alignment: .leading, spacing: 0) {
                                RoamRouteThumbView(record: record) // ROAM-r11-10: real basemap when the track has coordinates
                                VStack(alignment: .leading, spacing: 0) {
                                    // a11y-dt r3: at accessibility sizes the date goes under the title instead of squeezing it.
                                    let titleLayout = historyTypeSize.isAccessibilitySize
                                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x1))
                                        : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CYDS.Space.x2))
                                    titleLayout {
                                        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                                            Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                                                .cyText(.label, weight: .semibold).foregroundStyle(CYDS.Tone.text).accessibilityHidden(true)
                                            RoamRunCardTitle(record: record, style: .cardTitle).foregroundStyle(CYDS.Tone.text).cyWrapText()
                                        }
                                        if !historyTypeSize.isAccessibilitySize { Spacer(minLength: CYDS.Space.x2) }
                                        RoamRunCardDateText(record: record)
                                    }
                                    .padding(.top, CYDS.Space.x3)
                                    VFRunCardStats(record: record)
                                        .padding(.top, VFHistoryMetric.statsTop)
                                }
                                .padding(.horizontal, VFHistoryMetric.cardBodyX)
                                .padding(.bottom, VFHistoryMetric.cardBodyX)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(CYColor.bgSurfaceSubtle)
                            .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                            .contentShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                            .padding(.horizontal, CYDS.Space.pageX)
                        }
                        // MP hover-class cy-pressed on `.rc`: the 0.97 press + light haptic.
                        .buttonStyle(.cyPressable)
                        .cyHeroSource(record.ts, in: hero)
                        .accessibilityLabel(record.portRunCardAccessibilityLabel(locale: historyLocale))
                        .accessibilityIdentifier("roam.experience.history.record")
                    }
                }
            }
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyPlainPlayer()
        // vf 12-11: MP cy-page-title 漫游记录 is the page's large left title (58rpx 800), not an inline bar title.
        .cyLargePageTitle("roam.experience.history").cyHideTabBar()
            .task(id: RoamHistoryLiveOwner(reader: reader)) { load() }
            .onAppear { liveEntry.appear() }
            .onDisappear { liveEntry.disappear() }
            .onChange(of: RoamHistoryLiveOwner(reader: reader)) { _, _ in
                liveEntry.retireIfOwnerChanged(reader: reader, hasDestination: liveDestination != nil)
            }
            .onChange(of: liveDestination != nil) { _, _ in
                liveEntry.retireIfOwnerChanged(reader: reader, hasDestination: liveDestination != nil)
            }
            .navigationDestination(item: $liveEntry.target) { target in
                if liveEntry.matches(target, reader: reader, hasDestination: liveDestination != nil), let liveDestination {
                    liveDestination()
                }
            }
            // A navigationDestination inside a lazy List row is re-registered whenever that row re-renders (e.g. the
            // appear/disappear presentationID change), which pops pushes made from sibling rows such as the 那年今日 tool.
            .navigationDestination(isPresented: $startFirstWalk) { liveDestination?() }
            .navigationDestination(item: $historyTool) { tool in historyToolPage(tool) }
            .modifier(RoamPassportHistoryNavigation(localReader: reader))
            .background {
                if error == nil, loaded, !records.isEmpty {
                    RoamHostedAccessibilityAnchor(identifier: "roam.experience.history.record")
                } else if error == nil, loaded, localWalk.noticeKeys(reader: reader) == nil {
                    RoamHostedAccessibilityAnchor(identifier: "roam.experience.history.empty")
                }
            }
            // A screen-level identifier is only exposed when the screen is an accessibility container (iOS 27 SwiftUI drops
            // it otherwise); `.contain` keeps every child element as it was.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("roam.experience.history")
    }
    private func showHistoryTool(_ tool: RoamHistoryToolDestination) {
        historyToolTicket = UUID()
        historyTool = tool
    }
    private func historyToolPage(_ tool: RoamHistoryToolDestination) -> some View {
        let ticket = historyToolTicket
        return Group {
            switch tool {
            case .anniversary:
                RoamAnniversaryView(reader: toolsReader, routeDestination: anniversaryRouteDestination)
            case .recap:
                RoamMonthlyRecapView(reader: toolsReader, routeDestination: anniversaryRouteDestination)
            case .export:
                RoamExplorationExportView(tools: privateToolsReader)
            }
        }
        .background(RoamHistoryToolPopSync {
            // A non-animated UIKit pop removes the hosting controller without clearing this selection, so the
            // history tools never return. Clear only the ticket that was popped.
            guard historyTool == tool, historyToolTicket == ticket else { return }
            historyTool = nil
        })
    }
    private func load() {
        localWalk.invalidate()
        let snapshot = liveEntry.beginRead(reader: reader)
        guard historyRead.load(reader: reader, expected: snapshot) else { return }
        let records = historyRead.records(for: reader)
        if records.isEmpty { localWalk.load(reader: reader) }
        liveEntry.acceptRead(isEmpty: records.isEmpty, snapshot: snapshot, reader: reader)
    }
}

/// Notices a UIKit `popViewController(animated: false)`. That pop never sets `isMovingFromParent`, and SwiftUI
/// keeps the history-tool selection, so the list's tools stay covered. The callback runs only after this page has left the stack.
@MainActor private struct RoamHistoryToolPopSync: UIViewControllerRepresentable {
    var onPop: () -> Void
    func makeUIViewController(context: Context) -> Controller { Controller(onPop: onPop) }
    func updateUIViewController(_ controller: Controller, context: Context) { controller.onPop = onPop }
    @MainActor final class Controller: UIViewController {
        var onPop: () -> Void
        private var wasInNavigation = false
        private var departing = false
        init(onPop: @escaping () -> Void) { self.onPop = onPop; super.init(nibName: nil, bundle: nil) }
        required init?(coder: NSCoder) { return nil }
        private var ancestry: [UIViewController] {
            var values: [UIViewController] = [], next: UIViewController? = self
            while let value = next { values.append(value); next = value.parent }
            return values
        }
        private func navigationHost() -> UIViewController? {
            var current: UIViewController? = self
            while let value = current {
                if let navigation = value.navigationController {
                    var node: UIViewController? = value
                    while let item = node {
                        if navigation.viewControllers.contains(where: { $0 === item }) { return item }
                        node = item.parent
                    }
                }
                current = value.parent
            }
            return nil
        }
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            if navigationHost() != nil { wasInNavigation = true }
            departing = false
        }
        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            if navigationHost() != nil { wasInNavigation = true }
            departing = ancestry.contains { $0.isMovingFromParent || $0.isBeingDismissed }
        }
        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            guard transitionCoordinator?.isCancelled != true else { return }
            notifyIfPopped()
            // The hosting controller can still be on the stack during viewDidDisappear. Recheck on the next turn.
            DispatchQueue.main.async { [weak self] in self?.notifyIfPopped() }
        }
        private func notifyIfPopped() {
            guard transitionCoordinator?.isCancelled != true else { return }
            let leaving = departing || ancestry.contains { $0.isMovingFromParent || $0.isBeingDismissed }
            let popped = wasInNavigation && navigationHost() == nil
            guard leaving || popped else { return }
            onPop()
        }
    }
}

/// Fence the list's summary, rows and errors immediately, before a replacement
/// SwiftUI task reloads. Like detail/local-walk state, a read belongs to one owner.
@MainActor struct RoamHistoryListRead {
    private var owner: RoamHistoryLiveOwner?
    private var values: [RoamHistoryRecord] = []
    private var failure: Error?
    private var didLoad = false

    @discardableResult mutating func load(reader: any RoamExperienceReading,
                                         expected: RoamHistoryLiveOwner) -> Bool {
        owner = nil; values = []; failure = nil; didLoad = false
        guard expected == RoamHistoryLiveOwner(reader: reader) else { return false }
        do {
            let result = try reader.history()
            guard expected == RoamHistoryLiveOwner(reader: reader) else { return false }
            owner = expected; values = result; didLoad = true
            return true
        } catch {
            guard expected == RoamHistoryLiveOwner(reader: reader) else { return false }
            owner = expected; failure = error
            return false
        }
    }
    func records(for reader: any RoamExperienceReading) -> [RoamHistoryRecord] {
        owner == RoamHistoryLiveOwner(reader: reader) ? values : []
    }
    func error(for reader: any RoamExperienceReading) -> Error? {
        owner == RoamHistoryLiveOwner(reader: reader) ? failure : nil
    }
    func loaded(for reader: any RoamExperienceReading) -> Bool {
        owner == RoamHistoryLiveOwner(reader: reader) && didLoad
    }
}

/// A local read result is visible only to the exact reader/account/epoch that produced it.
@MainActor struct RoamHistoryLocalWalkState {
    private var owner: RoamHistoryLiveOwner?
    private var status: RoamLocalWalkStatus = .unavailable
    private var readFailed = false
    mutating func invalidate() { owner = nil; status = .unavailable; readFailed = false }
    mutating func load(reader: any RoamExperienceReading) {
        invalidate()
        let captured = RoamHistoryLiveOwner(reader: reader)
        guard captured.scopeKey != nil else { return }
        do {
            let value = try reader.localWalkStatus()
            guard captured == RoamHistoryLiveOwner(reader: reader) else { return }
            owner = captured; status = value
        } catch {
            guard captured == RoamHistoryLiveOwner(reader: reader) else { return }
            owner = captured; readFailed = true
        }
    }
    func failed(reader: any RoamExperienceReading) -> Bool {
        owner == RoamHistoryLiveOwner(reader: reader) && readFailed
    }
    func noticeKeys(reader: any RoamExperienceReading) -> (title: String, hint: String)? {
        guard owner == RoamHistoryLiveOwner(reader: reader), !readFailed else { return nil }
        switch status {
        case .unfinished: return ("roam.historyLocal.unfinished", "roam.historyLocal.unfinishedHint")
        case .finishPending: return ("roam.historyLocal.finishPending", "roam.historyLocal.finishPendingHint")
        case .unavailable, .none: return nil
        }
    }
}

/// This only selects the already supplied live screen. It never creates or starts a roam session.
struct RoamHistoryLiveOwner: Equatable, Hashable {
    let readerID: ObjectIdentifier
    let scopeKey: String?
    let epoch: UInt64?
    let isConfigured: Bool
    @MainActor init(reader: any RoamExperienceReading) {
        let identity = reader.identity
        readerID = ObjectIdentifier(reader)
        // storageKey preserves the exact UTF-8 namespace, market, deployment and account bytes.
        scopeKey = identity?.scope.storageKey
        epoch = identity?.epoch
        isConfigured = reader.isConfigured
    }
    var isAuthorized: Bool { scopeKey != nil && isConfigured }
}
@MainActor struct RoamHistoryLiveEntry {
    struct Target: Hashable {
        let id = UUID()
        let owner: RoamHistoryLiveOwner
    }
    private var owner: RoamHistoryLiveOwner?
    private var successfulEmptyRead = false
    private var visible = false
    private(set) var presentationID = UUID()
    var target: Target?

    mutating func beginRead(reader: any RoamExperienceReading) -> RoamHistoryLiveOwner {
        invalidate()
        let snapshot = RoamHistoryLiveOwner(reader: reader)
        owner = snapshot
        return snapshot
    }
    mutating func acceptRead(isEmpty: Bool, snapshot: RoamHistoryLiveOwner, reader: any RoamExperienceReading) {
        successfulEmptyRead = isEmpty && owner == snapshot && snapshot == RoamHistoryLiveOwner(reader: reader)
    }
    mutating func appear() { visible = true; presentationID = UUID() }
    mutating func disappear() {
        // Pushing the live screen hides this view; retain its active destination until native Back.
        visible = false; presentationID = UUID()
    }
    func canOpen(reader: any RoamExperienceReading, hasDestination: Bool) -> Bool {
        visible && target == nil && hasDestination && successfulEmptyRead && owner?.isAuthorized == true
            && owner == RoamHistoryLiveOwner(reader: reader)
    }
    mutating func activate(reader: any RoamExperienceReading, hasDestination: Bool, presentationID: UUID) {
        guard self.presentationID == presentationID, canOpen(reader: reader, hasDestination: hasDestination), let owner else { return }
        target = Target(owner: owner)
    }
    func matches(_ target: Target, reader: any RoamExperienceReading, hasDestination: Bool) -> Bool {
        self.target == target && hasDestination && target.owner.isAuthorized
            && target.owner == RoamHistoryLiveOwner(reader: reader)
    }
    mutating func retireIfOwnerChanged(reader: any RoamExperienceReading, hasDestination: Bool) {
        if owner != RoamHistoryLiveOwner(reader: reader) || !hasDestination { invalidate() }
    }
    private mutating func invalidate() {
        target = nil; owner = nil; successfulEmptyRead = false; presentationID = UUID()
    }
}
@MainActor struct RoamHistoryDetailView: View {
    let reader: any RoamExperienceReading
    let timestamp: Int64
    /// Namespace of the history list the card zoomed out of; nil (live finish, share) keeps the plain push.
    var hero: Namespace.ID? = nil
    @State private var record: RoamHistoryRecord?
    @State private var showShare = false
    /// ui-1 walk-share: 分享这次漫游 first; its 存成图片 opens the card sheet (`showShare`) without a link.
    @State private var showWalkShare = false
    @State private var selectedMedal: RoamMedalShareSelection?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var detailTypeSize
    @Environment(\.locale) private var detailLocale
    @State private var loaded = false
    @State private var error: Error?
    @State private var loadedOwner: ReadKey?
    private struct ReadKey: Hashable {
        let owner: RoamHistoryLiveOwner
        let timestamp: Int64
    }
    private var readKey: ReadKey { .init(owner: .init(reader: reader), timestamp: timestamp) }
    private var currentRecord: RoamHistoryRecord? { loadedOwner == readKey ? record : nil }
    private var selectedMedalShown: Binding<Bool> {
        Binding(get: { selectedMedal != nil }, set: { if !$0 { selectedMedal = nil } })
    }
    private var currentError: Error? { loadedOwner == readKey ? error : nil }
    private var currentLoaded: Bool { loadedOwner == readKey && loaded }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
                RoamExperienceNotice(offline: reader.isOfflineExample)
                    .padding(.horizontal, CYDS.Space.pageX)
                // mp-states r3 (MP scene-roam-session wxml:5): 这次漫游无法打开 · 重试.
                if let error = currentError {
                    CYGroupedSectionCard { RoamExperienceIssue(error: error, retry: load, failureTitle: "roam.session.openFailed") }
                } else if let record = currentRecord {
                    // Mini-program scene-roam-session: date · time under 本次漫游, the 本次路线 replay card,
                    // the 总距离 / 时长 / 探店 / 探索度 rows, then 解锁奖励 and 点亮地点, each with its own empty line.
                    RoamSessionParityHeader(record: record)
                        .padding(.horizontal, CYDS.Space.pageX)
                    CYGroupedSectionCard {
                        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                            let eyebrowLayout = detailTypeSize.isAccessibilitySize
                                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x1))
                                : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
                            eyebrowLayout {
                                Text("roamSub.w208.session.routeEyebrow")
                                    .cyText(.cardTitle)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .accessibilityAddTraits(.isHeader)
                                if !detailTypeSize.isAccessibilitySize { Spacer(minLength: CYDS.Space.x2) }
                                if let date = record.recordedAt {
                                    // MP scene-roam-session wxml:14 `dateFull` (M月D日 周X, no year).
                                    Text(date, format: .dateTime.month().day().weekday(.abbreviated))
                                        .environment(\.timeZone, CheinZone.player)
                                        .cyText(.caption)
                                        .foregroundStyle(CYDS.Tone.text2)
                                }
                            }
                            RoamSavedRouteReplayView(reader: reader, record: record).environment(\.roamSketchSessionEmptyCopy, true)
                        }
                    }
                    // vf 12-11 (MP scene-roam-session wxss `.kv`): the five stat rows sit on the page (no card), 38rpx
                    // gutter, 110rpx rows with hairlines.
                    RoamRecordedStats(record: record)
                        .padding(.horizontal, RoamSessionMP.pageX)
                    let medals = RoamMedalShareSelection.selections(for: record)
                    // vf 12-11 (MP `.rw__hd` / `.rw` / `.rw__empty`): 42rpx bold heading on the page, hexagon badge rows.
                    VStack(alignment: .leading, spacing: 0) {
                        RoamSessionSectionHead("roam.experience.rewards")
                        if medals.isEmpty {
                            Text("roam.experience.rewardsEmpty")
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.text3)
                        }
                        ForEach(medals) { medal in
                            Button { showShare = false; selectedMedal = medal } label: {
                                HStack(spacing: RoamSessionMP.rowGap) {
                                    // MP `.rw__hex--gold`: achievement-gold hexagon (60×68) with the star.
                                    RoamSessionHexBadge(systemImage: "star.fill", gold: true)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(verbatim: medal.card.name).cyText(.cardTitle, weight: .bold).foregroundStyle(CYDS.Tone.text)
                                        Text("roamSub.w208.session.medalCategory").cyText(.meta).foregroundStyle(CYDS.Tone.text3)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "square.and.arrow.up").foregroundStyle(CYDS.Tone.text3)
                                }
                                .frame(minHeight: RoamSessionMP.rowHeight, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                            // G6-a11y: the English ": " was also spoken in Chinese; join with the reader's own separator.
                            .accessibilityLabel(Text(verbatim: appJoinedPair(appLocalized("roam.medalShare.open", locale: detailLocale),
                                                                             medal.card.name, locale: detailLocale)))
                            .accessibilityIdentifier("roam.medalShare.open." + medal.card.kind.rawValue)
                        }
                        // Design pass roam (P8): a kept medal has two exits, share (above) and the collection.
                        if !medals.isEmpty {
                            NavigationLink { RoamBadgeWallDestination(roamReader: reader) } label: {
                                Label("design.roam.medals.collection", systemImage: "square.grid.2x2")
                                    .cyText(.label)
                                    .foregroundStyle(CYDS.Tone.link)
                                    .frame(minHeight: 44, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("roam.experience.session.collection")
                        }
                    }
                    .padding(.horizontal, RoamSessionMP.pageX)
                    VStack(alignment: .leading, spacing: 0) {
                        RoamSessionSectionHead("roam.experience.recordedPlaces")
                        if record.pois.isEmpty {
                            // QA-260: the settled counts the finish recap showed, else 这次没有点亮新地点.
                            Group {
                                if let line = RoamRecordLitSummary(record).countsLine(detailLocale) { Text(verbatim: line) }
                                else { Text("roam.experience.recordedPlacesEmpty") }
                            }
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text3)
                        }
                        ForEach(Array(record.pois.enumerated()), id: \.offset) { _, place in
                            // MP rw__row: hexagon icon by cat (shop / park / landmark), name, then the 点亮 category line.
                            HStack(spacing: RoamSessionMP.rowGap) {
                                RoamSessionHexBadge(systemImage: place.cat == "merchant" ? "storefront" : (place.cat == "park" ? "leaf" : "mappin"), gold: false)
                                VStack(alignment: .leading, spacing: 2) {
                                    RoamTitle(place.name)
                                    Text("roamSub.w208.share.lit").cyText(.meta).foregroundStyle(CYDS.Tone.text3)
                                }
                            }
                            .frame(minHeight: RoamSessionMP.rowHeight, alignment: .leading)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.horizontal, RoamSessionMP.pageX)
                    // vf 12-11 (MP `.ss-ctaw` / `.ss-cta`): 分享足迹卡 alone on a white pill, 46rpx above, 38rpx gutter, no icon.
                    Button { showWalkShare = true } label: {
                        Text("roam.share.title").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.primary, fullWidth: true))
                    .padding(.horizontal, RoamSessionMP.pageX)
                    .padding(.top, RoamSessionMP.ctaTop - CYDS.Space.section)
                    .accessibilityIdentifier("roam.share.open")
                } else if currentLoaded {
                    // Mini-program empty state: 找不到这次漫游 with one way back to the history list.
                    CYGroupedSectionCard {
                        CYEmptyState(systemImage: "info.circle", "roam.experience.recordMissing",
                                     actionTitle: "roamSub.w208.session.missingBack", action: { dismiss() })
                            .accessibilityIdentifier("roam.experience.history.missing")
                    }
                } else {
                    // MP scene-roam-session loading: 正在读取本次漫游 (not the map's loading line).
                    CYGroupedSectionCard {
                        CYSkeleton(variant: .detail, label: "roam.session.loading")
                    }
                }
            }
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyPlainPlayer()
        .modifier(RoamHistoryHeroDestination(id: timestamp, hero: hero))
        .cyPageTitle("roam.experience.session")
        .cyHideTabBar()
        .task(id: readKey) { showShare = false; selectedMedal = nil; load() }
        .onChange(of: readKey) { _, _ in showShare = false; selectedMedal = nil }
        .onChange(of: readKey) { _, _ in showWalkShare = false }
        .cySheet(isPresented: $showShare) {
            // subpackageRoam/session: image card, 正在生成足迹卡, 保存到相册, 返回本次漫游.
            // The map-home C2 composer stays on the finish report.
            Group { if let record = currentRecord { RoamSessionShareSheet(record: record, publishesLink: false) } }
                .cySheet(detents: [.large])
        }
        .roamWalkShareSheet(isPresented: $showWalkShare, timestamp: timestamp) { showShare = true }
        // burn6 (std-refs §10.1): the medal share composer switches card styles, so it is a pushed page, not a sheet.
        .navigationDestination(isPresented: selectedMedalShown) {
            if let medal = selectedMedal, currentRecord == medal.record {
                RoamMedalShareView(selection: medal, reader: reader)
            }
        }
        .accessibilityIdentifier("roam.experience.session")
    }
    private func load() {
        record = nil; error = nil; loaded = false; loadedOwner = nil
        let captured = readKey
        do {
            let value = try reader.history().first { $0.ts == timestamp }
            guard captured == readKey else { return }
            record = value; loaded = true; loadedOwner = captured
        } catch {
            guard captured == readKey else { return }
            self.error = error; loadedOwner = captured
        }
    }
}

private struct RoamHistoryHeroDestination: ViewModifier {
    let id: Int64
    let hero: Namespace.ID?
    @ViewBuilder func body(content: Content) -> some View {
        if let hero { content.cyHeroDestination(id, in: hero) } else { content }
    }
}

/// Pointy-top hexagon behind 解锁奖励 / 点亮地点 marks (mini-program `.rw__hex`).
struct RoamHexagon: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + w, y: rect.minY + h * 0.25))
        path.addLine(to: CGPoint(x: rect.minX + w, y: rect.minY + h * 0.75))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + h * 0.75))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + h * 0.25))
        path.closeSubpath()
        return path
    }
}

/// Session footprint card. MP `subpackageRoam/session/index.wxml` (正在生成足迹卡 / 保存到相册 / 返回本次漫游).
/// The save button reads 保存到相册 / Save to Photos from `playerShare.session.save`, the same words as `saveShareCard`.
/// The canvas in `index.js` `_drawShareCard` has no QR. This card adds a local QR of the snapshot
/// link, or `https://www.chengyinhub.com/pages/roam/index` when publish does not return a token
/// (the same fallback as `onShareAppMessage`). That https URL opens in Safari until the association
/// file is hosted. It does not open the app.
@MainActor struct RoamSessionShareSheet: View {
    let record: RoamHistoryRecord
    /// False from 分享这次漫游 → 存成图片: a picture only, no share link (只有我 never creates one).
    var publishesLink = true
    /// The server's name of the walk, when the page that opened this read one.
    var zone: String? = nil
    @Environment(\.locale) private var locale
    @Environment(\.roamShareSnapshotPublisher) private var makePublisher
    @Environment(\.socialRoamCapabilities) private var capabilities
    @State private var content: CYShareCardContent?

    var body: some View {
        Group {
            if let content {
                PlayerShareCardSheet(
                    content: content,
                    style: CYShareCardStyle(template: .poster, ratio: .story, tint: .ink),
                    titleKey: "roam.share.title",
                    saveKey: "playerShare.session.save",
                    backKey: "playerShare.session.back",
                    generatingKey: "playerShare.session.generating"
                )
            } else {
                ProgressView { Text("playerShare.session.generating") }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityIdentifier("playerShare.generating")
            }
        }
        .task { await prepare() }
    }

    /// QA-261: the QR is drawn only for the share link the publish request created; no link, no QR (the MP canvas
    /// `_drawShareCard` draws none).
    private func prepare() async {
        var scan: URL? = nil
        if publishesLink, let publisher = makePublisher?(), record.serverSessionID != nil {
            let reason = await RoamShareRevokeFirst.publish(capabilities) {
                await publisher.publish(record, includeRoute: true, routeName: record.meaningfulZone, trimPercent: RoamWalkShareTrim.defaultPercent)
            }
            if case .ready(let token) = reason,
               let link = RoamShareSnapshotPublisher.link(token: token), PlayerShareScanLink.accepts(link) {
                scan = link
            }
        }
        guard !Task.isCancelled else { return }
        content = Self.card(record, scan: scan, locale: locale, zone: zone)
    }

    /// Stat order matches `_drawShareCard`: distance km, 探索度, 处到达. Brand 城瘾 · CityFog.
    /// The app archives a walk with an empty place list (`RoamLiveSessionController.archive`): that is "not kept", never
    /// 0 places, and the card leaves out a figure without a value (`shownStats`).
    static func card(_ record: RoamHistoryRecord, scan: URL?, locale: Locale, zone: String? = nil) -> CYShareCardContent {
        let kilometres: String? = {
            guard let distance = record.distance, distance.isFinite, distance >= 0 else { return nil }
            return String(format: "%.1f", distance)
        }()
        let explored = record.explorePct.map { "\($0)%" }
        let places: String? = record.pois.isEmpty ? nil : String(record.footprintCount)
        let title = zone ?? record.meaningfulZone ?? appLocalized("playerShare.session.fallbackTitle", locale: locale)
        // As the shared link: the first and last tenth are left out, so the picture shows neither where the walk began nor
        // where it ended (often the player's home). A track that cannot be cut is not drawn.
        let shown: [RoamHistoryPoint] = RoamWalkShareTrim.trim(record.track, percent: RoamWalkShareTrim.defaultPercent)?.track ?? []
        return CYShareCardContent(
            kind: .walk,
            eyebrow: appLocalized("roamSub.w208.share.brand.session", locale: locale),
            title: title,
            subtitle: record.dateLine ?? record.date,
            place: nil,
            showsPlace: false,
            stats: [
                CYShareStat(appLocalized("playerShare.session.km", locale: locale), kilometres),
                CYShareStat(appLocalized("roam.experience.explorePct", locale: locale), explored),
                CYShareStat(appLocalized("roam.share.card.footprints", locale: locale), places)
            ],
            silhouette: CYShareCardContent.silhouette(latitudes: shown.map(\.lat), longitudes: shown.map(\.lng)),
            artSeed: "roam-\(record.ts)",
            artSymbol: "figure.walk",
            caption: appLocalized("playerShare.session.complete", locale: locale),
            brand: appLocalized("roamSub.w208.share.brand.session", locale: locale),
            // QA-261: only the walk's real track is drawn (`silhouette`); a walk without one gets no route illustration.
            debugArt: false,
            mpRouteArt: false,
            scanURL: scan
        )
    }
}

/// pp11 — MP `scene-roam-history` `hs-fogmap` (走查2 漫游大地图): one larger city map over every saved walk on this
/// device, with each route, lit circles along it and at its places (已点亮区域) over the fog (仍有迷雾), and the legend
/// pill bottom-left. Pan and zoom as in the MP (`enable-scroll` / `enable-zoom`). Read-only: it draws the stored
/// tracks the RunCards already draw; nothing is sampled, uploaded or written. Hidden when no walk has coordinates.
fileprivate struct PP11RoamHistoryFogMapCard: View {
    let records: [RoamHistoryRecord]
    var body: some View {
        if let geo = PP11RoamHistoryFogGeo(records: records) {
            let shape = RoundedRectangle(cornerRadius: CYDS.Liquid.cardRadius, style: .continuous)
            Map(initialPosition: .region(geo.region), interactionModes: [.pan, .zoom]) {
                MapPolygon(coordinates: geo.fog).foregroundStyle(Color.black.opacity(0.55))
                ForEach(Array(geo.lit.enumerated()), id: \.offset) { _, circle in
                    MapCircle(center: circle.center, radius: circle.radius)
                        .foregroundStyle(CYDS.Tone.text.opacity(0.18))
                        .stroke(CYDS.Tone.text.opacity(0.5), lineWidth: 1)
                }
                ForEach(Array(geo.routes.enumerated()), id: \.offset) { _, line in
                    MapPolyline(coordinates: line).stroke(CYColor.brand, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                }
            }
            .mapStyle(.standard(pointsOfInterest: .excludingAll))
            .frame(height: 220)
            .clipShape(shape)
            .accessibilityHidden(true)
            // MP `.hs-fogmap__legend`: left / bottom 20rpx.
            .overlay(alignment: .bottomLeading) { legend.padding(VFHistoryMetric.legendInset) }
            .padding(.horizontal, CYDS.Space.pageX)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("pp11.history.fogMap")
        }
    }
    /// MP `.hs-fogmap__legend`: pill, gap 20rpx, padding 10rpx 20rpx, rgba(15,17,24,.84) fill, 1rpx white-14 % border.
    private var legend: some View {
        HStack(spacing: VFHistoryMetric.legendInset) {
            HStack(spacing: CYDS.Space.x1) {
                Circle().fill(CYDS.Tone.text.opacity(0.7)).frame(width: 8, height: 8).accessibilityHidden(true)
                Text("pp11.history.fogMap.lit")
            }
            HStack(spacing: CYDS.Space.x1) {
                Circle().fill(Color.black).overlay(Circle().strokeBorder(CYDS.Tone.text.opacity(0.35), lineWidth: 0.5))
                    .frame(width: 8, height: 8).accessibilityHidden(true)
                Text("pp11.history.fogMap.fog")
            }
        }
        .cyText(.caption)
        .foregroundStyle(CYDS.Tone.text)
        .padding(.horizontal, VFHistoryMetric.legendInset)
        .padding(.vertical, VFHistoryMetric.legendPadY)
        .background(CYDS.Tone.card.opacity(0.84), in: Capsule())
        .overlay(Capsule().strokeBorder(CYDS.Tone.onMedia.opacity(0.14), lineWidth: CYDS.Size.hairline))
        .accessibilityElement(children: .combine)
    }
}

/// MP `buildFogMapGeo`: every route (≥ 2 points), a 160 m lit circle about every twelfth of each route, a 110 m circle
/// at each place (at most 60 circles), and a fog rectangle padded by a quarter of the span (at least 0.016°).
fileprivate struct PP11RoamHistoryFogGeo {
    struct Lit { let center: CLLocationCoordinate2D; let radius: CLLocationDistance }
    let region: MKCoordinateRegion
    let fog: [CLLocationCoordinate2D]
    let routes: [[CLLocationCoordinate2D]]
    let lit: [Lit]
    init?(records: [RoamHistoryRecord]) {
        var points: [CLLocationCoordinate2D] = []
        var routes: [[CLLocationCoordinate2D]] = []
        var lit: [Lit] = []
        for record in records {
            let track = record.track.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) }
            let stops = record.pois.filter { !$0.isDemoEntry }.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) }
            if track.count >= 2 { routes.append(track) }
            let step = max(1, (track.count + 11) / 12)
            for index in stride(from: 0, to: track.count, by: step) { lit.append(Lit(center: track[index], radius: 160)) }
            for stop in stops { lit.append(Lit(center: stop, radius: 110)) }
            points.append(contentsOf: track)
            points.append(contentsOf: stops)
        }
        let lats = points.map(\.latitude), lngs = points.map(\.longitude)
        guard let minLat = lats.min(), let maxLat = lats.max(), let minLng = lngs.min(), let maxLng = lngs.max() else { return nil }
        let padLat = max(0.016, (maxLat - minLat) * 0.25), padLng = max(0.016, (maxLng - minLng) * 0.25)
        region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLng + maxLng) / 2),
            span: MKCoordinateSpan(latitudeDelta: maxLat - minLat + padLat * 2, longitudeDelta: maxLng - minLng + padLng * 2))
        let south = max(-90, minLat - padLat * 2), north = min(90, maxLat + padLat * 2)
        let west = max(-180, minLng - padLng * 2), east = min(180, maxLng + padLng * 2)
        fog = [CLLocationCoordinate2D(latitude: south, longitude: west), CLLocationCoordinate2D(latitude: north, longitude: west),
               CLLocationCoordinate2D(latitude: north, longitude: east), CLLocationCoordinate2D(latitude: south, longitude: east)]
        self.routes = routes
        self.lit = Array(lit.prefix(60))
    }
}

/// vf 12-11 — MP `scene-roam-history/index.wxss` lengths at 0.52 pt per rpx (390 pt screen).
fileprivate enum VFHistoryMetric {
    /// `.hs-total__big` gap 12rpx.
    static let totalUnitGap: CGFloat = 6
    /// `.hs-total__row` margin-top 20rpx; `.rc__stats` padding-top 20rpx; `.rc__badges` margin / padding 20rpx.
    static let totalRowTop: CGFloat = 10
    static let statsTop: CGFloat = 10
    /// `.hs-total__row` / `.rc__stats` gap 56rpx.
    static let columnGap: CGFloat = 29
    /// `.rc__body` padding 28rpx (sides and bottom; top is 24rpx = 12 pt).
    static let cardBodyX: CGFloat = 14
    /// `.rc__hex` 52rpx tile.
    static let medalTile: CGFloat = 26
    /// `.hs-fogmap__legend` inset / gap / horizontal padding 20rpx, vertical padding 10rpx.
    static let legendInset: CGFloat = 10
    static let legendPadY: CGFloat = 5
}

/// vf 12-11 — MP `.hs-total__row`: 次漫游 · 家店 · 用时, each a section-title 800 italic value over a label-size
/// text-tertiary caption, 56rpx apart (not equal columns). Same values as `RoamHistoryParityStrip`.
fileprivate struct VFHistoryTotalStrip: View {
    let records: [RoamHistoryRecord]
    var body: some View {
        let summary = RoamHistoryStripSummary(records)
        HStack(alignment: .top, spacing: VFHistoryMetric.columnGap) {
            column(Text(summary.trips, format: .number), "roamSub.w208.history.trips")
            column(Text(verbatim: summary.shopsText), "roamSub.w208.history.shopCount")
            column(Text(verbatim: RoamHistoryParityStrip.totalTime(records)), "roamSub.w208.history.duration")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("roamSub.w208.history.strip")
    }
    private func column(_ value: Text, _ label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            value.cyText(.sectionTitle, weight: .heavy, monospacedDigit: true).italic()
                .foregroundStyle(CYColor.textPrimary).cyWrapText()
            Text(label).cyText(.meta).foregroundStyle(CYColor.textTertiary)
        }
    }
}

/// vf 12-11 — MP `.rc__stats` + `.rc__badges`: km / 探店 / 用时 values in section-title 800 italic over text-tertiary
/// labels, 56rpx apart; then (only with medals or stamps) a hairline-topped row of 52rpx elevated star tiles in
/// status-warning and the `{n} 枚邮票` label. Same data as `RoamRunCardParityMeta`.
fileprivate struct VFRunCardStats: View {
    let record: RoamHistoryRecord
    @ScaledMetric(relativeTo: .footnote) private var medalTile: CGFloat = VFHistoryMetric.medalTile
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var body: some View {
        let card = RoamRunCardPresentation(record)
        VStack(alignment: .leading, spacing: 0) {
            let statLayout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x2))
                : AnyLayout(HStackLayout(alignment: .top, spacing: VFHistoryMetric.columnGap))
            statLayout {
                stat(card.distanceText, "roamSub.w208.history.km")
                stat(card.shopsText, "roamSub.w208.history.shops")
                stat(card.timeText, "roamSub.w208.history.duration")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !card.medals.isEmpty || card.stamps > 0 {
                HStack(spacing: CYDS.Space.x2) {
                    ForEach(Array(card.medals.enumerated()), id: \.offset) { _, medal in
                        Image(systemName: "star.fill")
                            .cyText(.meta)
                            .foregroundStyle(CYColor.warningText)
                            .frame(width: medalTile, height: medalTile)
                            .background(CYColor.bgElevated, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
                            .accessibilityLabel(Text(verbatim: medal))
                    }
                    if card.stamps > 0 {
                        Text("roamSub.w208.history.stamps \(card.stamps)")
                            .cyText(.meta).foregroundStyle(CYColor.textTertiary)
                    }
                }
                .padding(.top, VFHistoryMetric.statsTop)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .top) {
                    Rectangle().fill(CYColor.borderSubtle).frame(height: CYDS.Size.hairline).accessibilityHidden(true)
                }
                .padding(.top, VFHistoryMetric.statsTop)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("roamSub.w208.history.runCard")
    }
    private func stat(_ value: String, _ label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value).cyText(.sectionTitle, weight: .heavy, monospacedDigit: true).italic()
                .foregroundStyle(CYColor.textPrimary)
                .cyWrapText()
            Text(label).cyText(.meta).foregroundStyle(CYColor.textTertiary)
        }
    }
}

/// vf 12-11: mini-program scene-roam-session sizes (subpackageRoam/components/cy/scene-roam-session/index.wxss),
/// rpx × 390 / 750.
enum RoamSessionMP {
    /// `.kv` / `.rw` margin 0 38rpx.
    static let pageX: CGFloat = 20
    /// `.rw__row` min-height 131rpx, gap 31rpx.
    static let rowHeight: CGFloat = 68
    static let rowGap: CGFloat = 16
    /// `.rw__hex` 115 × 131rpx (Figma HexBadge 60 × 68).
    static let hexWidth: CGFloat = 60
    static let hexHeight: CGFloat = 68
    /// `.rw__hd` margin 62rpx 0 23rpx (the page stack already adds `CYDS.Space.section`).
    static let headTop: CGFloat = 32
    static let headBottom: CGFloat = 12
    /// `.ss-ctaw` padding-top 46rpx.
    static let ctaTop: CGFloat = 24
}

/// MP `.rw__hd`: 42rpx bold section heading on the page.
struct RoamSessionSectionHead: View {
    let key: LocalizedStringKey
    init(_ key: LocalizedStringKey) { self.key = key }
    var body: some View {
        Text(key).cyText(.sheetTitle).foregroundStyle(CYDS.Tone.text)
            .padding(.top, RoamSessionMP.headTop - CYDS.Space.section)
            .padding(.bottom, RoamSessionMP.headBottom)
            .accessibilityAddTraits(.isHeader)
    }
}

/// MP `.rw__hex` clip-path polygon(50% 0, 100% 25%, 100% 75%, 50% 100%, 0 75%, 0 25%).
struct RoamSessionHexagon: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.25))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.75))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.75))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.25))
        path.closeSubpath()
        return path
    }
}

/// MP `.rw__hex`: subtle surface hexagon with a white glyph; `--gold` is the achievement gold with an ink glyph.
struct RoamSessionHexBadge: View {
    let systemImage: String
    let gold: Bool
    private var fill: Color {
        let palette = CYDomainPalette(.player)
        if gold { return palette.medalGold }
        return Theme.Generated.color("--cy-color-bg-surface-subtle", in: .player) ?? CYDS.Tone.card
    }
    var body: some View {
        Image(systemName: systemImage)
            .cyText(.sectionTitle)
            .foregroundStyle(gold ? CYDomainPalette(.player).textInverse : CYDS.Tone.text)
            .frame(width: RoamSessionMP.hexWidth, height: RoamSessionMP.hexHeight)
            .background(fill, in: RoamSessionHexagon())
            .accessibilityHidden(true)
    }
}
