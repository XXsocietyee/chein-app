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
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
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
                    CYGroupedSectionCard {
                        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                                Group {
                                    if let distance = summary.knownKilometers, summary.tripsWithDistance > 0 {
                                        Text(distance, format: .number.precision(.fractionLength(2)))
                                            .cyNumericRoll(distance)
                                    } else { Text(verbatim: "—").accessibilityLabel(Text("growth.unknownValue")) }
                                }
                                .cyText(.display, monospacedDigit: true)
                                .foregroundStyle(CYDS.Tone.text)
                                .cyWrapText()
                                Text("roam.history.km").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text2)
                            }
                            .accessibilityElement(children: .combine)
                            // 次漫游 · 家店 · 用时 columns under the total, as in the mini-program.
                            RoamHistoryParityStrip(records: records)
                        }
                    }
                    if toolsReader != nil {
                        RoamHistoryToolsRow(reader: toolsReader, privateTools: privateToolsReader, anniversaryRouteDestination: anniversaryRouteDestination, openTool: showHistoryTool)
                            .padding(.horizontal, CYDS.Space.pageX)
                    }
                    // pp11: MP hs-fogmap (已点亮区域 / 仍有迷雾) sits between the tools and the first RunCard.
                    PP11RoamHistoryFogMapCard(records: records)
                    ForEach(Array(records.enumerated()), id: \.element.id) { index, record in
                        if RoamHistoryMonthHead.isNewMonth(record, after: index > 0 ? records[index - 1] : nil), let date = record.recordedAt {
                            RoamHistoryMonthHead(date: date)
                                .padding(.horizontal, CYDS.Space.pageX)
                        }
                        // Mini-program RunCard: route sketch on top, then route icon + title with dateCard, three stats, badges.
                        NavigationLink { RoamHistoryDetailView(reader: reader, timestamp: record.ts, hero: hero) } label: {
                            CYGroupedSectionCard {
                                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                                    RoamRouteThumbView(record: record) // ROAM-r11-10: real basemap when the track has coordinates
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
                                    RoamRunCardParityMeta(record: record)
                                }
                            }
                        }
                        .buttonStyle(.plain)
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
        .cyPageTitle("roam.experience.history").cyHideTabBar()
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
                                        .cyText(.caption)
                                        .foregroundStyle(CYDS.Tone.text2)
                                }
                            }
                            RoamSavedRouteReplayView(reader: reader, record: record).environment(\.roamSketchSessionEmptyCopy, true)
                        }
                    }
                    CYGroupedSectionCard {
                        RoamRecordedStats(record: record)
                    }
                    let medals = RoamMedalShareSelection.selections(for: record)
                    CYGroupedSectionCard("roam.experience.rewards") {
                        if medals.isEmpty {
                            Text("roam.experience.rewardsEmpty")
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                        // Liquid Dark grouped card: rows are separated by spacing, no hairlines inside the card.
                        ForEach(medals) { medal in
                            Button { showShare = false; selectedMedal = medal } label: {
                                HStack(spacing: CYDS.Space.x3) {
                                    // N-RHIST (r10): SF Symbol in the semantic accent, no drawn hexagon.
                                    Image(systemName: "star.fill")
                                        .cyText(.cardTitle)
                                        .foregroundStyle(CYDS.Tone.accent)
                                        .frame(width: 32)
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(verbatim: medal.card.name).cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                                        Text("roamSub.w208.session.medalCategory").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "square.and.arrow.up").foregroundStyle(CYDS.Tone.text3)
                                }
                                .frame(minHeight: 44, alignment: .leading)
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
                    CYGroupedSectionCard("roam.experience.recordedPlaces") {
                        if record.pois.isEmpty {
                            Text("roam.experience.recordedPlacesEmpty")
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                        ForEach(Array(record.pois.enumerated()), id: \.offset) { _, place in
                            // MP rw__row: icon by cat (shop / park / landmark), name, then the 点亮 category line.
                            HStack(spacing: CYDS.Space.x3) {
                                Image(systemName: place.cat == "merchant" ? "storefront" : (place.cat == "park" ? "leaf" : "mappin"))
                                    .cyText(.cardTitle)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .frame(width: 32)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    RoamTitle(place.name)
                                    Text("roamSub.w208.share.lit").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    Button { showShare = true } label: {
                        Label("roam.share.title", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.primary, fullWidth: true))
                    .padding(.horizontal, CYDS.Space.pageX)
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
        .cySheet(isPresented: $showShare) {
            // subpackageRoam/session: image card, 正在生成足迹卡, 保存到相册, 返回本次漫游.
            // The map-home C2 composer stays on the finish report.
            Group { if let record = currentRecord { RoamSessionShareSheet(record: record) } }
                .cySheet(detents: [.large])
        }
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
    @Environment(\.locale) private var locale
    @Environment(\.roamShareSnapshotPublisher) private var makePublisher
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

    private func prepare() async {
        var scan = PlayerShareScanLink.https("/pages/roam/index")
        if let publisher = makePublisher?() {
            let reason = await publisher.publish(record, includeRoute: true, routeName: record.meaningfulZone)
            if case .ready(let token) = reason,
               let link = RoamShareSnapshotPublisher.link(token: token), PlayerShareScanLink.accepts(link) {
                scan = link
            }
        }
        guard !Task.isCancelled else { return }
        content = Self.card(record, scan: scan, locale: locale)
    }

    /// Stat order matches `_drawShareCard`: distance km, 探索度, 处到达. Brand 城瘾 · CityFog.
    static func card(_ record: RoamHistoryRecord, scan: URL?, locale: Locale) -> CYShareCardContent {
        let kilometres: String? = {
            guard let distance = record.distance, distance.isFinite, distance >= 0 else { return nil }
            return String(format: "%.1f", distance)
        }()
        let explored = record.explorePct.map { "\($0)%" }
        let title = record.meaningfulZone ?? appLocalized("playerShare.session.fallbackTitle", locale: locale)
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
                CYShareStat(appLocalized("roam.share.card.footprints", locale: locale), String(record.footprintCount))
            ],
            silhouette: CYShareCardContent.silhouette(latitudes: record.track.map(\.lat), longitudes: record.track.map(\.lng)),
            artSeed: "roam-\(record.ts)",
            artSymbol: "figure.walk",
            caption: appLocalized("playerShare.session.complete", locale: locale),
            brand: appLocalized("roamSub.w208.share.brand.session", locale: locale),
            mpRouteArt: record.track.isEmpty,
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
            .overlay(alignment: .bottomLeading) { legend.padding(CYDS.Space.x3) }
            .padding(.horizontal, CYDS.Space.pageX)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("pp11.history.fogMap")
        }
    }
    private var legend: some View {
        HStack(spacing: CYDS.Space.x3) {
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
        .padding(.horizontal, CYDS.Space.x3)
        .padding(.vertical, CYDS.Space.x1)
        .background(CYDS.Tone.card.opacity(0.84), in: Capsule())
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
