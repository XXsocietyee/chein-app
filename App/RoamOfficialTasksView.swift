import SwiftUI

/// Ordinary composition obtains the existing concrete session reader. An unrelated or stale Roam
/// reader cannot be used to open another account's official participation. The session's existing
/// official-action coordinator is passed through; this view does not build another writer.
@MainActor struct RoamOfficialTasksDestination: View {
    let roamReader: any RoamExperienceReading
    var body: some View {
        if roamReader.isOfflineExample {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--uitesting-roam-experience") {
                RoamOfficialTasksFixtureDestination(roamReader: roamReader)
            } else { RouteUnavailableState(identifier: "roam.tasks.changed", title: Text("roam.tasks.changed")) }
            #else
            RouteUnavailableState(identifier: "roam.tasks.changed", title: Text("roam.tasks.changed"))
            #endif
        } else { SessionRoamOfficialTasksDestination(roamReader: roamReader) }
    }
}
@MainActor private struct SessionRoamOfficialTasksDestination: View {
    @EnvironmentObject private var session: AppSession
    let roamReader: any RoamExperienceReading
    var body: some View {
        if ObjectIdentifier(roamReader) == ObjectIdentifier(session.roamExperienceReader), roamReader.identity != nil {
            RoamOfficialTasksView(roamReader: roamReader, reader: session.officialEventReader,
                                  actions: session.officialActionCoordinator)
                .id(session.sessionRevision)
        } else { RouteUnavailableState(identifier: "roam.tasks.changed", title: Text("roam.tasks.changed")) }
    }
}
/// Foreground visit admission only; the original Core model owns the two-list snapshot.
@MainActor final class RoamOfficialTasksViewModel: ObservableObject {
    let model: RoamOfficialTasksModel
    @Published private var revision = 0
    private var mounted = false
    private var foreground = false
    private var visit = UUID()
    private var work: Task<Void, Never>?
    var isVisible: Bool { mounted && foreground }
    init(roam: any RoamExperienceReading, official: any OfficialEventReading) {
        model = .init(roam: roam, official: official)
        model.onChange = { [weak self] in self?.revision &+= 1 }
    }
    func appear(foreground: Bool) {
        mounted = true; self.foreground = foreground
        retire(preservingSnapshot: false)
        if foreground { model.appear(); readAction()() }
    }
    func disappear(preservingSnapshot: Bool) {
        mounted = false; retire(preservingSnapshot: preservingSnapshot)
    }
    func setForeground(_ value: Bool, preservingSnapshot: Bool) {
        guard foreground != value else { return }
        foreground = value; retire(preservingSnapshot: preservingSnapshot)
        // The pushed detail keeps its original snapshot. Foreground cannot remount
        // or reload this hidden list and revoke the accepted detail target.
        if value && mounted { model.appear(); readAction()() }
    }
    func ownerChanged() {
        retire(preservingSnapshot: false)
        // Preserve the original keyed task's current-owner recovery, but only on
        // the mounted foreground list. A source notification cannot remount it.
        if isVisible { model.appear(); readAction()() }
    }
    private func retire(preservingSnapshot: Bool) {
        visit = UUID(); work?.cancel(); work = nil
        if preservingSnapshot { model.cancelPending() } else { model.invalidate() }
        revision &+= 1
    }
    private func accepts(_ offered: UUID, owner: RoamOfficialTasksOwner) -> Bool {
        isVisible && offered == visit && owner == model.owner && !Task.isCancelled
    }
    func readAction() -> () -> Void {
        let offered = visit, owner = model.owner
        return { [weak self] in
            guard let self, self.accepts(offered, owner: owner) else { return }
            self.work?.cancel()
            self.work = Task { [weak self] in
                guard let self else { return }
                await self.read(offered: offered, owner: owner)
            }
        }
    }
    func refreshAction() -> () async -> Void {
        let offered = visit, owner = model.owner
        return { [weak self] in
            guard let self else { return }
            await self.read(offered: offered, owner: owner)
        }
    }
    private func read(offered: UUID, owner: RoamOfficialTasksOwner) async {
        guard accepts(offered, owner: owner) else { return }
        await model.load()
    }
}
/// One detail factory for the official-task list and the first-discovery tasks card.
@MainActor enum RoamOfficialTaskDetail {
    static func make(eventID: Int, reader: any OfficialEventReading,
                     actions: OfficialActionCoordinator? = nil,
                     onLogin: (() -> Void)? = nil,
                     onOpenRoam: ((Int, String?) -> Void)? = nil) -> OfficialEventDetailView {
        OfficialEventDetailView(id: eventID, reader: reader, actions: actions, onLogin: onLogin, onOpenRoam: onOpenRoam)
    }
}
@MainActor struct RoamOfficialTasksView: View {
    let roamReader: any RoamExperienceReading
    let reader: any OfficialEventReading
    var actions: OfficialActionCoordinator? = nil
    var onLogin: (() -> Void)? = nil
    var onOpenRoam: ((Int, String?) -> Void)? = nil
    var body: some View {
        RoamOfficialTasksContent(roamReader: roamReader, reader: reader, actions: actions, onLogin: onLogin, onOpenRoam: onOpenRoam)
            .id(RoamOfficialTasksOwner(roam: roamReader, official: reader))
    }
}
@MainActor private struct RoamOfficialTasksContent: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    let reader: any OfficialEventReading
    var actions: OfficialActionCoordinator?
    var onLogin: (() -> Void)?
    var onOpenRoam: ((Int, String?) -> Void)?
    @StateObject private var viewModel: RoamOfficialTasksViewModel
    @State private var bucket: OfficialEventBucket = .live
    @State private var keyword = ""
    @State private var target: RoamOfficialTaskTarget?
    init(roamReader: any RoamExperienceReading, reader: any OfficialEventReading,
         actions: OfficialActionCoordinator? = nil, onLogin: (() -> Void)? = nil,
         onOpenRoam: ((Int, String?) -> Void)? = nil) {
        self.reader = reader
        self.actions = actions
        self.onLogin = onLogin
        self.onOpenRoam = onOpenRoam
        _viewModel = StateObject(wrappedValue: .init(roam: roamReader, official: reader))
    }
    private var model: RoamOfficialTasksModel { viewModel.model }
    /// MP `tabs: ['进行中', '即将', '我的']`. The shared upcoming bucket title is 即将上线; this list says 即将.
    private static let tabs: [OfficialEventBucket] = [.live, .upcoming, .mine]
    /// MP `summary`: `<tab> · 共 N 个活动`, including zero, or the keyword result line while searching.
    private func summary(count: Int) -> Text {
        if query.isSearching { return Text("official.summary.search \(query.trimmedKeyword) \(count)") }
        switch bucket {
        case .live: return Text("official.summary.live \(count)")
        case .upcoming: return Text(verbatim: locale.pick("即将 · 共 \(count) 个活动", "Coming soon · \(count) events"))
        case .ended: return Text("official.summary.ended \(count)")
        case .mine: return Text("official.summary.mine \(count)")
        }
    }
    /// Live tab chip. English stays "Upcoming" so the segmented control keeps that name.
    private func tabTitle(_ value: OfficialEventBucket) -> Text {
        if value == .upcoming { return Text(verbatim: locale.pick("即将", "Upcoming")) }
        return Text(LocalizedStringKey(value.tabTitleKey))
    }
    /// Unsigned 我的: the live list asks to sign in instead of showing an empty participation list.
    private var mineNeedsSignIn: Bool { bucket == .mine && !reader.isAuthenticated }
    /// Card skeletons before the first snapshot. A resolved error keeps the failure, not another skeleton.
    private var showsFirstSkeleton: Bool {
        !mineNeedsSignIn && model.snapshot == nil && (model.isLoading || model.error == nil)
    }
    private var query: OfficialEventBrowseQuery { .init(bucket: bucket, keyword: keyword) }
    var body: some View {
        // Destination sits outside the searchable list. iOS 27 drops a destination that follows
        // the navigation-bar search field, and a list-body swap during the push deinits it.
        Group { taskList }
            .navigationDestination(item: $target) { selection in
                if model.mayRemainOpen(selection) {
                    RoamOfficialTaskDetail.make(eventID: selection.eventID, reader: reader,
                                                actions: actions, onLogin: onLogin, onOpenRoam: onOpenRoam)
                } else { RouteUnavailableState(identifier: "roam.tasks.changed", title: Text("roam.tasks.changed")) }
            }
            .accessibilityIdentifier("roam.tasks.browser")
            .privacySensitive()
    }
    private var taskList: some View {
        let retry = viewModel.readAction(), refresh = viewModel.refreshAction()
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                if viewModel.isVisible {
                    // MP order: task-search (system field above), task-tabs, task-summary, then one state.
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        Picker("official.filter", selection: $bucket) {
                            ForEach(Self.tabs) { value in tabTitle(value).tag(value) }
                        }.cyAdaptiveSegmented().accessibilityIdentifier("roam.tasks.filter")
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.top, CYDS.Space.x2)
                    if mineNeedsSignIn {
                        // MP selectTab: 我的 calls ensureLoginFor('登录后查看自己参与的活动') and does not list signups.
                        CYGroupedSectionCard {
                            CYSignInRequiredState(
                                identifier: "roam.tasks.signIn",
                                title: Text(verbatim: locale.pick("登录后查看自己参与的活动", "Sign in to see the activities you joined"))
                            )
                        }
                    } else if let snapshot = model.snapshot {
                        let rows = snapshot.visible(query)
                        // de13d8e3 wxml: the summary line is always present, including 共 0 个活动.
                        summary(count: rows.count)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .padding(.horizontal, CYDS.Space.pageX)
                            .accessibilityIdentifier("roam.tasks.results")
                        if let error = model.error {
                            if rows.isEmpty {
                                // wxml:10 cy-error 活动列表暂时无法更新 · sub staleError · 重试.
                                CYGroupedSectionCard {
                                    CYEmptyState(
                                        systemImage: "exclamationmark.triangle",
                                        "roam.tasks.staleTitle",
                                        detail: "roam.tasks.staleLine",
                                        messageIdentifier: "roam.tasks.staleEmpty",
                                        actionTitle: "official.retry",
                                        actionIdentifier: "roam.tasks.staleRetry",
                                        kind: .failure,
                                        action: retry
                                    )
                                }
                            } else {
                                // wxml:11 task-stale: 活动列表更新失败，请稍后重试 · 重试 above the kept list.
                                CYGroupedSectionCard { RoamTasksStaleLine(retry: retry) }
                                    .accessibilityIdentifier("roam.tasks.stale")
                            }
                        } else if model.isLoading {
                            Text("official.refreshing")
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                                .padding(.horizontal, CYDS.Space.pageX)
                                .accessibilityIdentifier("roam.tasks.refreshing")
                        }
                        if model.error == nil || !rows.isEmpty {
                            if rows.isEmpty {
                                // cy-empty: 暂无进行中的活动 / 暂无即将开始的活动 / 还没有参与的活动.
                                // Search sub is only 换个关键词试试.
                                CYGroupedSectionCard { emptyState }
                            } else {
                                ForEach(rows) { event in
                                    Button {
                                        guard viewModel.isVisible, target == nil else { return }
                                        target = model.select(eventID: event.id, query: query, renderedSnapshotID: snapshot.id)
                                    } label: {
                                        RoamOfficialTaskPhotoCard(event: event, fromSignup: bucket == .mine)
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.horizontal, CYDS.Space.pageX)
                                    .disabled(model.isLoading)
                                    .accessibilityIdentifier("roam.tasks.event.\(event.id)")
                                }
                            }
                        }
                    } else if model.error != nil {
                        // wxml:6 cy-error 活动列表没能打开 · 重试. _filter still writes 共 0 个活动 above it.
                        summary(count: 0)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .padding(.horizontal, CYDS.Space.pageX)
                            .accessibilityIdentifier("roam.tasks.results")
                        CYGroupedSectionCard {
                            CYEmptyState(
                                systemImage: "exclamationmark.triangle",
                                "roam.tasks.failed",
                                actionTitle: "official.retry",
                                actionIdentifier: "official.retry",
                                kind: .failure,
                                action: retry
                            )
                        }
                        // A container keeps the retry's own identifier: an identifier on a plain stack (or on the
                        // ContentUnavailableView via messageIdentifier) is pushed onto every child, so `official.retry`
                        // was replaced by `roam.tasks.error` since CYEmptyState lost CYStateLayout's container (87ee71b9d).
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("roam.tasks.error")
                    }
                    if showsFirstSkeleton {
                        // MP cy-skeleton type="card" before the first snapshot. The words stay on VoiceOver only.
                        CYGroupedSectionCard {
                            CYSkeleton(variant: .card, label: "official.loading")
                                .accessibilityIdentifier("roam.tasks.loading")
                        }
                    }
                } else {
                    CYGroupedSectionCard {
                        CYSkeleton(variant: .card, label: "official.loading")
                            .accessibilityIdentifier("roam.tasks.loading")
                    }
                }
            }
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyPlainPlayer()
        .navigationTitle("roam.tasks.title").navigationBarTitleDisplayMode(.inline)
            .onAppear { viewModel.appear(foreground: scenePhase != .background) }
            .onDisappear { viewModel.disappear(preservingSnapshot: target != nil) }
            .onChange(of: scenePhase) { _, phase in
                // A push reports inactive. Only background retires the list.
                guard phase != .inactive else { return }
                viewModel.setForeground(phase == .active, preservingSnapshot: target != nil)
            }
            .refreshable { await refresh() }
            .cyAnimation(CYMotion.smooth, value: bucket)
            .cyHaptic(.selection, trigger: bucket)
            .onChange(of: model.owner) { _, _ in bucket = .live; keyword = ""; target = nil; viewModel.ownerChanged() }
            // MP `task-search` sits above the tabs. The system search field is that box.
            .searchable(text: $keyword, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("official.search"))
    }
    /// Live empty titles. Upcoming is 暂无即将开始的活动, not the shared 即将上线 line.
    /// Search detail is only 换个关键词试试.
    @ViewBuilder private var emptyState: some View {
        if query.isSearching {
            CYEmptyState(
                systemImage: "magnifyingglass",
                "official.empty.search",
                detail: "context.route.empty.hint",
                messageIdentifier: "roam.tasks.empty",
                kind: .search
            )
        } else if bucket == .upcoming {
            CYStateView(
                content: CYStateContent(
                    kind: .empty,
                    glyph: "flag",
                    title: locale.pick("暂无即将开始的活动", "No upcoming events yet"),
                    body: "",
                    primaryTitle: nil,
                    linkTitle: nil
                ),
                compact: true
            )
            .accessibilityIdentifier("roam.tasks.empty")
        } else {
            CYEmptyState(
                systemImage: "flag",
                LocalizedStringKey(bucket.emptyTitleKey),
                messageIdentifier: "roam.tasks.empty"
            )
        }
    }
}
/// Progressive-blur `CYPhotoCard` for an official task/route row matching MP `scene-roam-task-list` `task-card`.
private struct RoamOfficialTaskPhotoCard: View {
    let event: OfficialEvent
    /// Mine rows come from `/api/official/my-events` and read 来自你的报名.
    var fromSignup = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    private var coverURL: URL? {
        guard let raw = event.coverImage?.trimmingCharacters(in: .whitespacesAndNewlines),
              let url = URL(string: raw), url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty else { return nil }
        return url
    }
    var body: some View {
        CYPhotoCard(aspectRatio: typeSize.isAccessibilitySize ? 1.05 : 16 / 10) {
            ZStack {
                MPAsset.BannerCover.coverRoute
                    .resizable()
                    .scaledToFill()
                if let coverURL {
                    CYAsyncImage(url: coverURL) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        }
                    }
                }
            }
        } caption: {
            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                Group {
                    if event.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(verbatim: locale.pick("活动名称待补充", "Activity name to be added"))
                    } else {
                        Text(verbatim: event.title)
                    }
                }
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.onMedia)
                .lineLimit(2)
                Spacer(minLength: CYDS.Space.x1)
                statusBadge
            }
            if fromSignup {
                Text(verbatim: locale.pick("来自你的报名", "From your signup"))
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.onMedia.opacity(0.84))
            }
            if let subtitle = event.subtitle?.trimmingCharacters(in: .whitespacesAndNewlines), !subtitle.isEmpty {
                Text(verbatim: subtitle)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.onMedia.opacity(0.84))
                    .lineLimit(2)
            }
            metaLine
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.onMedia.opacity(0.82))
                .lineLimit(1)
            if let percent = litPercent {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    ProgressView(value: Double(percent), total: 100)
                        .tint(CYDS.Tone.onMedia)
                        .accessibilityHidden(true)
                    Text("official.card.collective \(percent)")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.onMedia.opacity(0.85))
                }
            }
        }
    }
    /// Known status uses the shared badge. Status 0's public text is empty, so the list says 尚未开放.
    /// A status outside the table says 状态待确认.
    @ViewBuilder private var statusBadge: some View {
        if let status = event.status, event.hasKnownListStatus, status != 0 {
            OfficialEventStatusLabel(status: status, key: event.statusKey)
        } else if event.status == 0 {
            Text(verbatim: locale.pick("尚未开放", "Not open yet"))
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.onMedia.opacity(0.84))
        } else {
            Text(verbatim: locale.pick("状态待确认", "Status to be confirmed"))
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.onMedia.opacity(0.84))
        }
    }
    /// MP `timeText`: hour countdown, then 即将开始 / 即将结束 / 已结束, else the status words or —.
    private var timeFragment: Text {
        guard let status = event.status, event.hasKnownListStatus else { return Text(verbatim: "—") }
        let now = Date().timeIntervalSince1970 * 1000
        if status == 1, let start = event.activityStart?.displayMilliseconds, start > 0 {
            if start > now, let hours = Self.wholeHours(from: start - now) {
                return Text("official.countdown.start") + Text(verbatim: " ") + Text("official.countdown.hours \(hours)")
            }
            return Text("official.countdown.startingSoon")
        }
        if (status == 2 || status == 3), let end = event.activityEnd?.displayMilliseconds, end > 0 {
            if end > now, let hours = Self.wholeHours(from: end - now) {
                return Text("official.countdown.end") + Text(verbatim: " ") + Text("official.countdown.hours \(hours)")
            }
            return Text("official.countdown.endingSoon")
        }
        if status >= 5 { return Text("official.status.ended") }
        if status == 0 { return Text(verbatim: "—") }
        return Text(LocalizedStringKey(event.statusKey))
    }
    /// One line: `time · city · N 人参与`. A missing count is —, not 0 and not —参与.
    private var metaLine: Text {
        var line = timeFragment
        if let city = event.city?.trimmingCharacters(in: .whitespacesAndNewlines), !city.isEmpty {
            line = line + Text(verbatim: " · \(city)")
        }
        line = line + Text(verbatim: " · ")
        if let participants = event.participants {
            line = line + Text("official.card.participants \(participants)")
        } else {
            line = line + Text(verbatim: "—")
        }
        return line
    }
    /// MP `Math.max(1, Math.floor(ms / 3600000))`. A duration that does not fit an Int stays unset.
    private static func wholeHours(from milliseconds: Double) -> Int? {
        guard milliseconds.isFinite, milliseconds > 0,
              let whole = Int(exactly: (milliseconds / 3_600_000).rounded(.towardZero)) else { return nil }
        return max(1, whole)
    }
    /// Shown only when collective progress is enabled and the percent is inside 0...100.
    private var litPercent: Int? {
        guard event.collective?.enabled == true, let percent = event.collective?.percent, (0...100).contains(percent) else { return nil }
        return percent
    }
}
/// MP scene-roam-task-list `task-stale`: 活动列表更新失败，请稍后重试 with 重试 beside it.
private struct RoamTasksStaleLine: View {
    let retry: () -> Void
    var body: some View {
        // ds-consistency r3 run 69: the kit section failure (side by side when it fits, stacked otherwise).
        CYSectionFailure {
            Text("roam.tasks.staleLine")
        } actions: {
            retryButton
        }
    }
    private var retryButton: some View {
        CYPillButton("official.retry", style: .tertiary, fullWidth: false, action: retry)
            .accessibilityLabel(Text("roam.tasks.staleRetryLabel"))
            .accessibilityIdentifier("roam.tasks.staleRetry")
    }
}
#if DEBUG
/// Synthetic fixture stays in the already selected offline Roam harness; flags never enable a
/// production reader, endpoint, writer, account or capability.
@MainActor private struct RoamOfficialTasksFixtureDestination: View {
    let roamReader: any RoamExperienceReading
    @State private var official: OfficialFixtureReader
    init(roamReader: any RoamExperienceReading) {
        self.roamReader = roamReader
        let args = ProcessInfo.processInfo.arguments, index = args.firstIndex(of: "--uitesting-roam-tasks-scenario")
        let raw = index.flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil }
        _official = State(initialValue: OfficialFixtureReader(scenario: raw.flatMap(OfficialFixtureReader.Scenario.init(rawValue:)) ?? .content))
    }
    var body: some View { RoamOfficialTasksView(roamReader: roamReader, reader: official) }
}
#endif
