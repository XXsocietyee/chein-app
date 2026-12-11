import SwiftUI

/// Copy for pages/merchant/coop-center lives in its own table.
func mcc(_ key: String, _ locale: Locale) -> String {
    String(localized: LocalizedStringResource(String.LocalizationValue(stringLiteral: key), table: "MerchantCoopCenter", locale: locale))
}

/// Read-only cooperation center. Both tab reads start together on first appearance, each with
/// its own in-flight guard; switching tabs never refetches. Opening a card never applies or accepts.
@MainActor final class MerchantCoopCenterModel: ObservableObject {
    enum Issue: Equatable { case signIn, denied, failed(String?) }
    @Published private(set) var routes: [MerchantCoopCenterRoute] = []
    @Published private(set) var routeScope: MerchantCoopCenterPlaza.Scope?
    @Published private(set) var routesLoading = true
    @Published private(set) var routesIssue: Issue?
    @Published private(set) var events: [OfficialEvent] = []
    @Published private(set) var eventsLoading = true
    @Published private(set) var eventsIssue: Issue?
    @Published private(set) var focusedRouteID: String?
    /// MP `_routesMore`: marketing-home said more open routes exist, or the last page had `hasMore`.
    @Published private(set) var routesMore = false
    @Published private(set) var routesMoreLoading = false
    /// The session only offers 续读 when `api/merchant/recruit-routes` is a shown route for this deployment.
    let loadMoreEnabled: Bool
    private var routesPage = 1
    private var routesEpoch = UUID()
    let content: MerchantContentService
    let official: any OfficialEventReading
    private let now: () -> Date
    private let focusTopicID: String?
    private var routesInFlight = false, eventsInFlight = false, started = false
    private var eventsGeneration = UUID()
    private var officialObservation: OfficialReadInvalidationSubscription?

    init(content: MerchantContentService, official: any OfficialEventReading, focusTopicID: Int?, now: @escaping () -> Date,
         loadMoreEnabled: Bool = false) {
        self.content = content; self.official = official; self.now = now; self.loadMoreEnabled = loadMoreEnabled
        self.focusTopicID = focusTopicID.flatMap { $0 > 0 ? String($0) : nil }
        officialObservation = official.invalidationSignal?.observe { [weak self] in
            guard let self else { return }
            // Retire only the official list. The independent merchant routes stay intact.
            self.eventsGeneration = UUID(); self.eventsInFlight = false
            self.events = []; self.eventsLoading = false; self.eventsIssue = .failed(nil)
        }
    }
    func start() { guard !started else { return }; started = true; loadAll() }
    func loadAll() { loadRoutes(); loadEvents() }

    func loadRoutes() {
        guard !routesInFlight else { return }
        routesInFlight = true; routesLoading = true; routesIssue = nil
        let scope = content.scope, service = content, clock = now
        Task { [weak self] in
            let result: Result<MerchantCoopCenterPlaza, Error>
            do {
                let snapshot = try await service.loadRecruitingHome()
                result = .success(try MerchantCoopCenterPlaza(home: snapshot.value, now: clock()))
            } catch { result = .failure(error) }
            guard let self else { return }
            self.routesInFlight = false; self.routesLoading = false
            guard service.scope == scope else {
                // Logout or account change: never show the previous merchant's routes.
                self.routes = []; self.routeScope = nil; self.focusedRouteID = nil; self.routesIssue = .signIn; return
            }
            switch result {
            case .success(let plaza):
                self.routes = plaza.routes; self.routeScope = plaza.scope; self.locateFocus()
                self.routesPage = 1; self.routesEpoch = UUID(); self.routesMoreLoading = false
                self.routesMore = plaza.scope != nil
            case .failure(let error):
                if error as? MerchantCoopCenterFailure == .malformed { self.routeScope = nil }
                let issue = Self.issue(error)
                if issue == .denied || issue == .signIn {
                    // This current read refused access. Do not retain cards/counts from a prior grant.
                    self.routes = []; self.routeScope = nil; self.focusedRouteID = nil
                }
                self.routesIssue = issue
            }
        }
    }

    /// MP `loadMoreRoutes`: next page appended by id; a failure keeps the list and the same page is asked again next time.
    func loadMoreRoutes() {
        guard loadMoreEnabled, routesMore, !routesMoreLoading, !routesInFlight else { return }
        routesMoreLoading = true
        let epoch = routesEpoch, page = routesPage + 1, scope = content.scope, service = content, clock = now
        Task { [weak self] in
            let result: MerchantCoopCenterPlaza.Page?
            do { result = try MerchantCoopCenterPlaza.page(try await service.loadRecruitRoutes(page: page), now: clock()) }
            catch { result = nil }
            guard let self, epoch == self.routesEpoch, service.scope == scope else { return }
            self.routesMoreLoading = false
            guard let result else { return }
            let seen = Set(self.routes.map(\.id))
            self.routes += result.routes.filter { !seen.contains($0.id) }
            self.routesPage = page; self.routesMore = result.hasMore
            self.routeScope = result.hasMore ? .init(openCount: result.total, shownCount: self.routes.count) : nil
        }
    }

    func loadEvents() {
        guard !eventsInFlight else { return }
        eventsInFlight = true; eventsLoading = true; eventsIssue = nil
        eventsGeneration = UUID(); let generation = eventsGeneration
        let reader = official, scope = official.scope
        Task { [weak self] in
            guard !Task.isCancelled, self?.eventsGeneration == generation else { return }
            guard reader.scope == scope else {
                self?.eventsInFlight = false; self?.eventsLoading = false
                self?.events = []; self?.eventsIssue = .signIn; return
            }
            let result: Result<[OfficialEvent], Error>
            do { result = .success(MerchantOfficialRecruitment.visible(try await reader.events(city: nil))) }
            catch { result = .failure(error) }
            guard let self else { return }
            guard self.eventsGeneration == generation else { return }
            self.eventsInFlight = false; self.eventsLoading = false
            guard reader.scope == scope else { self.events = []; self.eventsIssue = .signIn; return }
            switch result {
            case .success(let rows): self.events = rows
            case .failure(let error):
                let issue = Self.issue(error)
                if issue == .denied || issue == .signIn { self.events = [] }
                self.eventsIssue = issue
            }
        }
    }

    /// Source CU-M-85: mark and scroll to the recommended topic; absent means stay quietly on the list.
    private func locateFocus() {
        guard let focusTopicID, routes.contains(where: { $0.id == focusTopicID }) else { return }
        focusedRouteID = focusTopicID
    }

    static func issue(_ error: Error) -> Issue {
        if let error = error as? APIError, error == .unauthorized { return .signIn }
        if let error = error as? MerchantContentFailure {
            switch error {
            case .denied: return .denied
            case .rejected(_, let message):
                let text = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                return .failed(text.isEmpty ? nil : text)
            default: return .failed(nil)
            }
        }
        if let error = error as? OfficialReadFailure, error == .forbidden || error == .noPublisherPermission { return .denied }
        return .failed(nil)
    }
}

@MainActor struct MerchantCoopCenterView: View {
    @StateObject private var model: MerchantCoopCenterModel
    @State private var tab: MerchantCoopCenterTab
    @State private var showsInbox = false
    /// MC7-27-4: a failed refresh over a shown list keeps the list and says so.
    @State private var refreshToast: LocalizedStringKey?
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let officialActions: OfficialActionCoordinator?
    private let inboxDestination: ((@escaping () -> Void) -> AnyView)?
    /// MC7-27-1: MP `goInbox` pushes the in-app 消息 home (subpackageB/pages/im/list). When the host provides it, the bell
    /// pushes it; otherwise the bell keeps the 协作邀请 sheet.
    private let messagesDestination: (() -> AnyView)?

    init(content: MerchantContentService, official: any OfficialEventReading, initialTab: MerchantCoopCenterTab = .plaza,
         focusTopicID: Int? = nil, officialActions: OfficialActionCoordinator? = nil, now: @escaping () -> Date = { Date() },
         inboxDestination: ((@escaping () -> Void) -> AnyView)? = nil, messagesDestination: (() -> AnyView)? = nil,
         routesLoadMore: Bool = false) {
        _model = StateObject(wrappedValue: MerchantCoopCenterModel(content: content, official: official, focusTopicID: focusTopicID, now: now,
                                                                   loadMoreEnabled: routesLoadMore))
        _tab = State(initialValue: initialTab)
        self.officialActions = officialActions; self.inboxDestination = inboxDestination
        self.messagesDestination = messagesDestination
    }

    var body: some View {
        VStack(spacing: 0) {
            // vf 12-11 (MP coop-center wxml:11-16 `.cc-tabbar`): the cy-tabs row (官方活动 / 广场) with the bell on its
            // trailing side, 28 rpx under the title, 24 rpx side padding (wxss:116-121).
            HStack(spacing: VFM2.rpx(16)) {
                CYTabs(items: [
                    CYTabItem(id: MerchantCoopCenterTab.official, title: mcc("merchantCoopCenter.tab.official", locale)),
                    CYTabItem(id: MerchantCoopCenterTab.plaza, title: mcc("merchantCoopCenter.tab.plaza", locale))
                ], selection: $tab, variant: .underline)
                .padding(.horizontal, -CYSpacing.pageHorizontal)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("merchantCoopCenter.tabs")
                inboxBell
            }
            .padding(.top, VFM2.rpx(28)).padding(.horizontal, VFM2.rpx(24))
            ScrollViewReader { proxy in
                ScrollView {
                    // vf 12-11 (MP wxss:15-21 `.cc-scroll`, 45-49 `.cc-list`): 24 rpx page padding, 24 rpx card gap,
                    // 48 rpx bottom spacer (`.cc-bottom`).
                    VStack(alignment: .leading, spacing: VFM2.rpx(24)) {
                        switch tab {
                        case .plaza: plaza
                        case .official: officialList
                        }
                    }
                    .padding([.top, .horizontal], VFM2.rpx(24)).padding(.bottom, VFM2.rpx(48))
                }
                .refreshable { model.loadAll() }
                .onChange(of: model.focusedRouteID) { _, id in
                    guard let id, tab == .plaza else { return }
                    withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo("route." + id, anchor: .top) }
                }
            }
        }
        .navigationTitle(mcc("merchantCoopCenter.title", locale)).navigationBarTitleDisplayMode(.inline)
        .cyDomainScreen(.merchant)
        .cySheet(isPresented: $showsInbox) {
            inboxDestination?({ showsInbox = false })
                .cyDomainSheet(detents: [.half, .full])
                .themeDomain(.merchant)
        }
        .task { model.start() }
        .onChange(of: model.routesIssue) { _, issue in
            if issue != nil, !model.routes.isEmpty { refreshToast = "merchantCoop.coopCenter.refreshFailed" }
        }
        .onChange(of: model.eventsIssue) { _, issue in
            if issue != nil, !model.events.isEmpty { refreshToast = "merchantCoop.coopCenter.refreshFailed" }
        }
        .cyToast(message: $refreshToast)
    }

    /// MP `.cc-bell` (wxss:128-137): an 88 rpx square bell (cy-icon 48 rpx) beside the tabs, not in the nav bar.
    @ViewBuilder private var inboxBell: some View {
        if let messagesDestination {
            NavigationLink { messagesDestination() } label: { bellIcon }
                .buttonStyle(.plain)
                .accessibilityLabel(mcc("merchantCoopCenter.inbox", locale))
                .accessibilityIdentifier("merchantCoopCenter.inbox")
        } else if inboxDestination != nil {
            Button { showsInbox = true } label: { bellIcon }
                .buttonStyle(.plain)
                .accessibilityLabel(mcc("merchantCoopCenter.inbox", locale))
                .accessibilityIdentifier("merchantCoopCenter.inbox")
        }
    }

    private var bellIcon: some View {
        Image(systemName: "bell").font(.title2).foregroundStyle(CYDS.Tone.text).accessibilityHidden(true)
            .frame(width: max(VFM2.rpx(88), CYSpacing.minTouchTarget), height: max(VFM2.rpx(88), CYSpacing.minTouchTarget))
            .contentShape(Rectangle())
    }

    // MARK: 广场
    @ViewBuilder private var plaza: some View {
        if model.routesLoading && model.routes.isEmpty {
            MerchantCoopCenterSkeleton()
        } else if let issue = model.routesIssue, model.routes.isEmpty {
            issueView(issue, title: mcc("merchantCoopCenter.plaza.error.title", locale), fallback: mcc("merchantCoopCenter.plaza.error.fallback", locale),
                      id: "merchantCoopCenter.plaza.error") { model.loadRoutes() }
        } else {
            if model.routesLoading {
                Text(mcc("merchantCoopCenter.plaza.refreshing", locale)).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    .frame(minHeight: VFM2.rpx(64), alignment: .leading)
                    .accessibilityIdentifier("merchantCoopCenter.plaza.refreshing")
            }
            ForEach(Array(model.routes.enumerated()), id: \.offset) { _, route in
                MerchantCoopCenterRouteCard(route: route, focused: model.focusedRouteID == route.id, content: model.content)
                    .id("route." + route.id)
            }
            if model.loadMoreEnabled, model.routesMore, !model.routes.isEmpty {
                // MP onReachBottom → loadMoreRoutes; re-asks after each appended page while the row stays visible.
                ProgressView().frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                    .task(id: model.routes.count) { model.loadMoreRoutes() }
                    .accessibilityIdentifier("merchantCoopCenter.plaza.loadingMore")
            }
            if let scope = model.routeScope {
                Text(String(format: mcc("merchantCoopCenter.plaza.scope", locale), scope.openCount, scope.shownCount))
                    .cyText(.meta).monospacedDigit().foregroundStyle(CYColor.textSecondary).frame(maxWidth: .infinity)
                    .accessibilityIdentifier("merchantCoopCenter.plaza.scope")
            }
            if model.routes.isEmpty {
                emptyView(mcc("merchantCoopCenter.plaza.empty", locale), id: "merchantCoopCenter.plaza.empty")
            }
        }
    }

    // MARK: 官方活动
    @ViewBuilder private var officialList: some View {
        if model.eventsLoading && model.events.isEmpty {
            MerchantCoopCenterSkeleton()
        } else if let issue = model.eventsIssue, model.events.isEmpty {
            issueView(issue, title: mcc("merchantCoopCenter.official.error.title", locale), fallback: mcc("merchantCoopCenter.official.error.fallback", locale),
                      id: "merchantCoopCenter.official.error") { model.loadEvents() }
        } else {
            if model.eventsLoading {
                Text(mcc("merchantCoopCenter.official.refreshing", locale)).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    .frame(minHeight: VFM2.rpx(64), alignment: .leading)
                    .accessibilityIdentifier("merchantCoopCenter.official.refreshing")
            }
            ForEach(model.events) { event in
                NavigationLink {
                    OfficialEventDetailView(id: event.id, reader: model.official, actions: officialActions)
                } label: { MerchantCoopCenterEventCard(event: event) }
                .buttonStyle(.plain)
                .accessibilityHint(String(format: mcc("merchantCoopCenter.official.openLabel", locale), event.title))
                .accessibilityIdentifier("merchantCoopCenter.event." + String(event.id))
            }
            if model.events.isEmpty {
                emptyView(mcc("merchantCoopCenter.official.empty", locale), id: "merchantCoopCenter.official.empty")
            }
        }
    }

    private func emptyView(_ title: String, id: String) -> some View {
        ContentUnavailableView {
            // Image parity: MP cy-empty kind="empty" → the shared MP empty art (MPAsset.EmptyState).
            VStack(spacing: CYSpacing.md) {
                CYEmptyIllustration(kind: .generic, size: 96)
                Text(title)
            }
        } actions: {
            Button { model.loadAll() } label: { Text(verbatim: mcc("merchantCoopCenter.refresh", locale)) }
                .buttonStyle(.cy(.primary, .l)).frame(minHeight: CYSpacing.minTouchTarget)
                .accessibilityIdentifier("merchantCoopCenter.refresh")
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain).accessibilityIdentifier(id)
    }

    /// The source veils load failures; native keeps a visible reason and an explicit retry.
    @ViewBuilder private func issueView(_ issue: MerchantCoopCenterModel.Issue, title: String, fallback: String, id: String,
                                        retry: @escaping () -> Void) -> some View {
        Group {
            switch issue {
            case .signIn:
                ContentUnavailableView {
                    Label { Text(mcc("merchantCoopCenter.signIn.title", locale)) } icon: { Image(systemName: "person.crop.circle.badge.exclamationmark") }
                } description: {
                    Text(mcc("merchantCoopCenter.signIn.reason", locale))
                }
            case .denied:
                ContentUnavailableView {
                    Label { Text(mcc("merchantCoopCenter.denied.title", locale)) } icon: { Image(systemName: "lock") }
                } description: {
                    Text(mcc("merchantCoopCenter.denied.reason", locale))
                }
            case .failed(let message):
                ContentUnavailableView {
                    Label { Text(title) } icon: { Image(systemName: "exclamationmark.triangle") }
                } description: {
                    Text(message ?? fallback)
                } actions: {
                    Button(action: retry) { Text(verbatim: mcc("merchantCoopCenter.retry", locale)) }
                        .buttonStyle(.cy(.secondary, .l)).frame(minHeight: CYSpacing.minTouchTarget)
                        .accessibilityIdentifier("merchantCoopCenter.retry")
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain).accessibilityIdentifier(id)
    }
}

private struct MerchantCoopCenterSkeleton: View {
    @Environment(\.locale) private var locale
    /// vf 12-11 (MP `cy-skeleton type="card" count="2"`): the shared card skeleton (cover + two lines, twice).
    var body: some View {
        CYSkeleton(variant: .card, labelText: Text(verbatim: mcc("merchantCoopCenter.loading", locale)))
            .accessibilityIdentifier("merchantCoopCenter.loading")
    }
}

/// 稿 234:276 route card: 模式 / 余席 / 档期 / 地点 / 结算方式 / 招商截止 + 看详情.
struct MerchantCoopCenterRouteCard: View {
    let route: MerchantCoopCenterRoute
    let focused: Bool
    let content: MerchantContentService
    @Environment(\.locale) private var locale
    /// MC7-27-2: the whole card opens the route's chapters (MP coop-center/index.wxml:27-28); 看详情 stays as a label.
    var body: some View {
        // MC8-27-1: MP `openTopic` → pages/topic/merchantinfo?id= (the app's chapter-application view with 申请承接);
        // a numeric route id still opens it when the server sent the id as a string.
        if let topicID = route.topicID ?? Int(route.id).flatMap({ $0 > 0 ? $0 : nil }) {
            NavigationLink {
                MerchantContentDocumentView(service: content, query: .chapters(topicID: topicID))
            } label: { card }
            .buttonStyle(.plain)
            .accessibilityHint(Text(String(format: mcc("merchantCoopCenter.detail.label", locale), route.title)))
            // The recommended route is marked only by an accent outline; VoiceOver says it.
            .accessibilityValue(focused ? Text("discovery.recommended") : Text(verbatim: ""))
        } else {
            card
        }
    }
    /// MP 2026-10-22 card: a big cover with the type / seat chips on top and the title, open slots, "city · dates ·
    /// terms", the stop / deadline facts and 看详情 laid on its progressive blur. No cover: the same text on a dark backing
    /// that hugs the text (MP M-17 `cc-route-cover--bare`).
    /// vf 12-11 (MP coop-center wxss:140-283): 40 rpx radius, 520 rpx cover (bare: hugs the text, 96 rpx top room for
    /// the chips), chips 24 rpx in from the top corners, text block 36 rpx left / 32 rpx right / 32 rpx bottom with 8 rpx
    /// gaps, the MP shade gradient (not a blur), and the black 80 rpx 看详情 capsule.
    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: VFM2.rpx(40), style: .continuous)
        let hasCover = QuestifyCardArtwork.safeURL(route.cover) != nil
        return VStack(alignment: .leading, spacing: VFM2.rpx(8)) {
            Text(route.title).cyText(.sheetTitle, weight: .heavy).foregroundStyle(CYDS.Tone.onMedia)
                .lineLimit(1).truncationMode(.tail)
            if let slots = slotText {
                Text(verbatim: slots).cyText(.meta, weight: .medium).foregroundStyle(VFM2.onPhotoDim)
            }
            if let line = dateLine {
                Text(verbatim: line).cyText(.meta, weight: .medium).foregroundStyle(VFM2.onPhotoDim)
            }
            HStack(alignment: .center, spacing: VFM2.rpx(24)) {
                HStack(alignment: .center, spacing: VFM2.rpx(20)) {
                    if let stations = stationText {
                        fact(stations, systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                    }
                    if stationText != nil, deadlineText != nil {
                        Rectangle().fill(CYDS.Tone.onMedia.opacity(0.3)).frame(width: 1, height: VFM2.rpx(32))
                            .accessibilityHidden(true)
                    }
                    if let deadline = deadlineText {
                        fact(deadline, systemImage: "clock")
                            .accessibilityIdentifier("merchantCoopCenter.route.deadline." + route.id)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if route.topicID != nil {
                    Text(mcc("merchantCoopCenter.detail", locale))
                        .cyText(.bodyCompact, weight: .bold)
                        .foregroundStyle(CYDS.Tone.onMedia)
                        .padding(.horizontal, VFM2.rpx(40))
                        .frame(minHeight: VFM2.rpx(80))
                        .background(VFM2.photoInk, in: Capsule())
                        .fixedSize()
                        .accessibilityHidden(true)
                        .accessibilityIdentifier("merchantCoopCenter.route.detail." + route.id)
                }
            }
            .padding(.top, VFM2.rpx(20) - VFM2.rpx(8))
        }
        .padding(.top, VFM2.rpx(96))
        .padding(.leading, VFM2.rpx(36)).padding(.trailing, VFM2.rpx(32)).padding(.bottom, VFM2.rpx(32))
        .frame(maxWidth: .infinity, minHeight: hasCover ? VFM2.rpx(520) : nil, alignment: .bottomLeading)
        .overlay(alignment: .top) {
            HStack(alignment: .center, spacing: VFM2.rpx(16)) {
                if let mode = modeText { photoChip(mode, tint: VFM2.photoInk) }
                Spacer(minLength: 0)
                if let seat = seatText {
                    photoChip(seat.text, tint: seat.tight ? VFM2.seatTight : VFM2.photoInk)
                        .accessibilityIdentifier("merchantCoopCenter.route.seat." + route.id)
                }
            }
            .padding(VFM2.rpx(24))
        }
        .background { cover }
        .clipShape(shape)
        .overlay { if focused { shape.stroke(CYDS.Tone.accent, lineWidth: 1) } }
        .contentShape(shape)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("merchantCoopCenter.route." + route.id + (focused ? ".focused" : ""))
    }
    /// MP `.cc-mode` / `.cc-seat`: a 92 % white capsule, caption 700, 44 rpx line, 18 rpx side padding.
    private func photoChip(_ text: String, tint: Color) -> some View {
        Text(verbatim: text).cyText(.caption, weight: .bold).foregroundStyle(tint).lineLimit(1)
            .padding(.horizontal, VFM2.rpx(18)).frame(minHeight: VFM2.rpx(44))
            .background(Color.white.opacity(0.92), in: Capsule())
    }
    /// MP `.cc-fact`: a 30 rpx icon and body 700 white text, 10 rpx apart.
    private func fact(_ text: String, systemImage: String) -> some View {
        HStack(spacing: VFM2.rpx(10)) {
            Image(systemName: systemImage).font(.footnote.weight(.semibold)).accessibilityHidden(true)
            Text(verbatim: text).cyText(.bodyCompact, weight: .bold).lineLimit(1)
        }
        .foregroundStyle(CYDS.Tone.onMedia)
        .accessibilityElement(children: .combine)
    }
    /// MP `.cc-route-cover`: the photo under the `.cc-route-shade` gradient; no photo (or a failed one) shows the dark
    /// per-mode gradient (城市定向 blue-green, 自由探索 warm) with no shade.
    @ViewBuilder private var cover: some View {
        if let url = QuestifyCardArtwork.safeURL(route.cover) {
            ZStack {
                bareBacking
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                            .overlay { VFM2.routeShade }
                    } else { bareBacking }
                }
            }
            .accessibilityHidden(true)
        } else {
            bareBacking.accessibilityHidden(true)
        }
    }
    private var bareBacking: LinearGradient {
        route.mode == .freeExploration ? VFM2.freeBacking : VFM2.orientBacking
    }
    private var modeText: String? {
        switch route.mode {
        case .cityOrienteering: return mcc("merchantCoopCenter.mode.city", locale)
        case .freeExploration: return mcc("merchantCoopCenter.mode.free", locale)
        case nil: return nil
        }
    }
    private var seatText: (text: String, tight: Bool)? {
        switch route.seat {
        case .full: return (mcc("merchantCoopCenter.seat.full", locale), true)
        case .remaining(let count, let tight): return (String(format: mcc("merchantCoopCenter.seat.remaining", locale), count), tight)
        case nil: return nil
        }
    }
    private func monthDay(_ value: MerchantCoopCenterMonthDay) -> String {
        String(format: mcc("merchantCoopCenter.date.monthDay", locale), value.month, value.day)
    }
    private var dateText: String? {
        guard let range = route.dateRange else { return nil }
        guard let end = range.1 else { return monthDay(range.0) }
        return String(format: mcc("merchantCoopCenter.date.range", locale), monthDay(range.0), monthDay(end))
    }
    /// MP P0-4: the still-open slot names of a free-exploration route.
    private var slotText: String? { route.slots.isEmpty ? nil : route.slots.joined(separator: " · ") }
    /// MP `cityText · dateText · termsText`.
    private var dateLine: String? {
        let parts = [route.city, dateText, termsText].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
    private var stationText: String? { route.stationCount.map { String(format: mcc("merchantCoopCenter.meta.stations", locale), $0) } }
    private func shortTerms(_ mode: MerchantCoopCenterRoute.TermsMode) -> String {
        switch mode {
        case .perk: return mcc("merchantCoopCenter.terms.perk", locale)
        case .revshare: return mcc("merchantCoopCenter.terms.revshare", locale)
        case .traffic: return mcc("merchantCoopCenter.terms.trafficShort", locale)
        }
    }
    private var termsText: String? {
        switch route.terms {
        case .none: return nil
        case .mixed(let modes): return modes.map(shortTerms).joined(separator: " / ")
        case .single(let mode, let amount):
            switch mode {
            case .perk:
                guard let amount else { return mcc("merchantCoopCenter.terms.perk", locale) }
                return String(format: mcc("merchantCoopCenter.terms.perkAmount", locale), amount)
            case .revshare:
                guard let amount else { return mcc("merchantCoopCenter.terms.revshare", locale) }
                return String(format: mcc("merchantCoopCenter.terms.revshareAmount", locale), amount)
            case .traffic: return mcc("merchantCoopCenter.terms.traffic", locale)
            }
        }
    }
    private var deadlineText: String? {
        switch route.deadline {
        case .open(let day): return String(format: mcc("merchantCoopCenter.deadline.open", locale), monthDay(day))
        case .closed: return mcc("merchantCoopCenter.deadline.closed", locale)
        case nil: return nil
        }
    }
}

/// Official recruitment card with the source copy (全城 fallback, 信息不全 gap marker, 查看活动).
/// vf 12-11 (MP coop-center wxss:51-100 `.cc-card`): white card, 32 rpx radius, 24 rpx padding, 12 rpx gaps; caption
/// tertiary city eyebrow, card-title 700 title, body secondary copy, warning gap line (label 700 + reason on one
/// baseline), label-size 查看活动 with a 28 rpx arrow 16 rpx after it.
struct MerchantCoopCenterEventCard: View {
    let event: OfficialEvent
    @Environment(\.locale) private var locale
    var body: some View {
        VStack(alignment: .leading, spacing: VFM2.rpx(12)) {
            Text(cityText).cyText(.caption).foregroundStyle(CYColor.textTertiary)
            Text(event.title).cyText(.cardTitle, weight: .bold).foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true)
            if let subtitle = event.subtitle, !subtitle.isEmpty {
                Text(subtitle).cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if event.recruitmentBlocked == true {
                HStack(alignment: .firstTextBaseline, spacing: VFM2.rpx(8)) {
                    Text(mcc("merchantCoopCenter.official.gap", locale)).cyText(.meta, weight: .bold)
                    Text(event.recruitmentWarningReason ?? mcc("merchantCoopCenter.official.gapFallback", locale)).cyText(.meta)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(CYColor.warningText)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("merchantCoopCenter.event.gap." + String(event.id))
            }
            HStack(spacing: VFM2.rpx(16)) {
                Text(mcc("merchantCoopCenter.official.open", locale))
                Image(systemName: "arrow.right").accessibilityHidden(true)
            }.cyText(.meta).foregroundStyle(CYColor.textPrimary)
        }
        .frame(maxWidth: .infinity, minHeight: VFM2.rpx(88), alignment: .leading)
        .cyDomainCard(radius: VFM2.rpx(32), padding: VFM2.rpx(24))
    }
    private var cityText: String {
        if let city = event.city, !city.isEmpty { return city }
        return mcc("merchantCoopCenter.official.cityAll", locale)
    }
}

/// vf 12-11: mini-program page literals for the coop-center (pages/merchant/coop-center/index.wxss) that no CYDS
/// token covers. rpx → pt on the 390 pt design width (rpx × 390 / 750).
private enum VFM2 {
    static func rpx(_ value: CGFloat) -> CGFloat { value * 390 / 750 }
    /// `.cc-route-date` rgba(255,255,255,.72).
    static let onPhotoDim = Color.white.opacity(0.72)
    /// The near-black ink of the photo chips and the 看详情 capsule (MP 141414).
    static let photoInk = Color(red: 20 / 255, green: 20 / 255, blue: 20 / 255)
    /// `.cc-seat--tight` (MP B5621C).
    static let seatTight = Color(red: 181 / 255, green: 98 / 255, blue: 28 / 255)
    /// `.cc-route-cover` no-photo backing, 135deg (MP 2F4A58 → 16222A).
    static var orientBacking: LinearGradient { LinearGradient(colors: [Color(red: 47 / 255, green: 74 / 255, blue: 88 / 255),
                                                       Color(red: 22 / 255, green: 34 / 255, blue: 42 / 255)],
                                              startPoint: .topLeading, endPoint: .bottomTrailing) }
    /// `.cc-route-cover--free` (MP 6B4A33 → 2A1E17).
    static var freeBacking: LinearGradient { LinearGradient(colors: [Color(red: 107 / 255, green: 74 / 255, blue: 51 / 255),
                                                     Color(red: 42 / 255, green: 30 / 255, blue: 23 / 255)],
                                            startPoint: .topLeading, endPoint: .bottomTrailing) }
    /// `.cc-route-shade`: a light top veil, clear middle, the lower half pressed to dark grey.
    static var routeShade: LinearGradient { LinearGradient(stops: [
        .init(color: Color.black.opacity(0.12), location: 0),
        .init(color: Color.black.opacity(0), location: 0.22),
        .init(color: Color.black.opacity(0), location: 0.38),
        .init(color: Color(white: 48 / 255).opacity(0.5), location: 0.62),
        .init(color: Color(white: 58 / 255).opacity(0.82), location: 1)
    ], startPoint: .top, endPoint: .bottom) }
}
