import SwiftUI
import UIKit

enum PlayerJourneyRoute: Hashable {
    case play(ParticipationPlayEntry), history(PlaySessionScope), memberTemplate(MemberPlayTemplateID), verification, support, ticketWallet
    /// MP mycanyu「查看报名凭证」→ `signup/index?focusId=` (PLY-22-1).
    case ticket(registrationID: Int)
    /// MP mycanyuinfo「我的角色卡」→ `character/index?topicId=` (PLY-23-2). Activity id 0 / nil is a topic registration.
    case characterCard(topicID: Int, activityID: Int?)
    /// MP mycanyuinfo「自由探索权益」→ `free-explore/index?registrationId=` (PLY-23-4): the existing bundle page.
    case freeExploreBundle(registrationID: Int)
}

/// PLY-23-3: whether the 自由探索权益 entry may show. MP gates it on `features.freeExploreBundle`; the app gates it on
/// the session's bundle read provider (nil while the bundle read is not approved). Default off.
private struct ParticipationBundleEntryEnabledKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var participationBundleEntryEnabled: Bool {
        get { self[ParticipationBundleEntryEnabledKey.self] }
        set { self[ParticipationBundleEntryEnabledKey.self] = newValue }
    }
}

/// R7-MEM-23-1: MP `_probeCharacter` (participation-detail js:220-228): `GET /api/play/character?topicId=` decides
/// whether 我的角色卡 shows (a created card or one with attributes). Nil (fixtures) keeps the row on the id gate.
private struct ParticipationCharacterProbeKey: EnvironmentKey {
    static let defaultValue: (@MainActor (Int) async -> Bool)? = nil
}
extension EnvironmentValues {
    var participationCharacterProbe: (@MainActor (Int) async -> Bool)? {
        get { self[ParticipationCharacterProbeKey.self] }
        set { self[ParticipationCharacterProbeKey.self] = newValue }
    }
}
/// PLY-23-4: MP participation-detail `goModify` (index.js:670-673) opens `merchantapply?mode=1&id=<registration>`,
/// the shipped merchant registration editor. Nil (fixtures) keeps the text-only note.
private struct ParticipationModifyEditorKey: EnvironmentKey {
    static let defaultValue: (@MainActor (Int) -> AnyView)? = nil
}
extension EnvironmentValues {
    var participationModifyEditor: (@MainActor (Int) -> AnyView)? {
        get { self[ParticipationModifyEditorKey.self] }
        set { self[ParticipationModifyEditorKey.self] = newValue }
    }
}
extension AppSession {
    /// MP `merchantapply` with a registration `id` (App/MPReviewedPageScreen.swift `pages/topic/merchantapply/index`).
    func participationModifyEditor(registrationID: Int) -> AnyView {
        AnyView(MerchantContentEditView(service: merchantContentService, query: .registration(id: registrationID),
                                        kind: .registrationEdit(registrationID))
            .cyPushedChrome())
    }
}
extension AppSession {
    /// One silent topic-scoped read; the lease is retired straight after, so no card stays in memory.
    func probeCharacterCard(topicID: Int) async -> Bool {
        guard let card = characterCardReadback(topicID: topicID, activityID: nil, scope: .topic(topicID)) else { return false }
        await card.load()
        let value = card.cardIfCurrent()
        card.dismiss()
        guard let value else { return false }
        return value.created || !value.attributes.isEmpty
    }
}

@MainActor struct PlayerJourneyAccountLinks: View {
    var body: some View {
        Section("playerJourney.library") {
            NavigationLink { SessionPlayerJourneyView(destination: .participations) } label: {
                Label("playerJourney.participations", systemImage: "ticket")
            }.accessibilityIdentifier("playerJourney.open.participations")
            NavigationLink { SessionPlayerJourneyView(destination: .completed) } label: {
                Label("playerJourney.completed", systemImage: "figure.walk.circle")
            }.accessibilityIdentifier("playerJourney.open.completed")
        }
    }
}
@MainActor struct SessionPlayerJourneyView: View {
    enum Destination { case participations, completed }
    let destination: Destination
    @EnvironmentObject private var session: AppSession
    @State private var route: PlayerJourneyRoute?
    @State private var login = false
    var body: some View {
        Group {
            switch destination {
            case .participations:
                ParticipationHistoryView(reader: session.playerJourneyReader, lifecycle: session.orderLifecycleCoordinator,
                    open: { route = $0 }, signIn: { login = true })
            case .completed:
                CompletedPlayHistoryView(reader: session.playerJourneyReader, open: { route = .history($0) }, signIn: { login = true })
            }
        }.id(session.sessionRevision).privacySensitive()
        .environment(\.participationBundleEntryEnabled, session.freeExploreBundleReadProvider != nil)
        .environment(\.participationCharacterProbe, { [weak session] topicID in await session?.probeCharacterCard(topicID: topicID) ?? false })
        .environment(\.participationModifyEditor, { [weak session] id in session?.participationModifyEditor(registrationID: id) ?? AnyView(EmptyView()) })
        .navigationDestination(item: $route) { route in PlayerJourneyRouteDestination(route: route) }
        .cySheet(isPresented: $login) { Group { LoginView(intent: .player) }.cySheet(detents: [.large]) }
        .modifier(MerchantVerificationPopupCompanionModifier(flow: session.nativeVerificationFlow))
        .onChange(of: session.sessionRevision) { _, _ in route = nil; login = false }
    }
}

/// MP deep link `subpackageMember/mycanyuinfo/mycanyuinfo?id=` is a shell: page title 参与详情 and the same
/// participation detail the 我的参与 sheet already hosts. It is not a second detail page.
@MainActor struct SessionParticipationDetailHost: View {
    let id: Int
    @EnvironmentObject private var session: AppSession
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @State private var route: PlayerJourneyRoute?
    var body: some View {
        ParticipationDetailView(id: id, reader: session.playerJourneyReader, lifecycle: session.orderLifecycleCoordinator,
                                open: { route = $0 }, signIn: rootSignIn.signedOutAction(fallback: rootTabSwitch))
            .environment(\.participationBundleEntryEnabled, session.freeExploreBundleReadProvider != nil)
            .environment(\.participationCharacterProbe, { [weak session] topicID in await session?.probeCharacterCard(topicID: topicID) ?? false })
            .environment(\.participationModifyEditor, { [weak session] id in session?.participationModifyEditor(registrationID: id) ?? AnyView(EmptyView()) })
            .id(session.sessionRevision).privacySensitive()
            .cyPushedChrome(domain: .player)
            .navigationDestination(item: $route) { route in PlayerJourneyRouteDestination(route: route) }
            .modifier(MerchantVerificationPopupCompanionModifier(flow: session.nativeVerificationFlow))
            .onChange(of: session.sessionRevision) { _, _ in route = nil }
    }
}

/// One destination table for every participation route (list sheet, deep-linked detail).
@MainActor struct PlayerJourneyRouteDestination: View {
    let route: PlayerJourneyRoute
    @EnvironmentObject private var session: AppSession
    var body: some View {
            switch route {
            case .play(let entry):
                SessionPlayRuntimeView(session: session, destination: .journey(entry.scope))
                    .environment(\.playThemeAuxiliaryProvider, session.playThemeAuxiliaryProvider)
                    .toolbar {
                        ToolbarItem(placement: .primaryAction) {
                            NavigationLink {
                                TicketWalletDetailView(id: entry.registrationID, reader: session.ticketWalletReader,
                                    lifecycleCoordinator: session.orderLifecycleCoordinator)
                                    .environment(\.ticketWalletPlayProvider, nil)
                                    .id(session.ticketWalletReader.scope)
                            } label: { Label("ticketWallet.detail", systemImage: "ticket") }
                            .accessibilityIdentifier("playerJourney.play.ticket")
                        }
                    }
            case .support: ParticipationSupportView()
            // Source mycanyuinfo 开始玩 without topic/activity ids falls back to the ticket wallet (signup).
            case .ticketWallet:
                SessionTicketWalletHost(isPushed: true)
            case .verification: SessionNativeVerificationView()
            case .memberTemplate(let id): SessionMemberTemplateDetailView(id: id)
            case .history(let scope):
                switch scope {
                case .topic(let id): SessionTopicDetailView(id: id, session: session)
                case .activity(let id): ActivityDetailView(id: id, reader: session, playReaderForActivity: { session.playReader(for: .activity($0)) }, registrationEnabled: true)
                }
            case .ticket(let registrationID):
                SessionTicketWalletHost(isPushed: true, focusRegistrationID: registrationID)
            case .freeExploreBundle(let registrationID):
                // PLY-23-4: open the existing bundle page. The approved read host resolves the topic; no new write.
                ParticipationFreeExploreBundleRoute(registrationID: registrationID)
            case .characterCard(let topicID, let activityID):
                let scoped = (activityID ?? 0) > 0 ? activityID : nil
                if let card = session.characterCardReadback(topicID: topicID, activityID: scoped,
                                                            scope: scoped.map { PlaySessionScope.activity($0) } ?? PlaySessionScope.topic(topicID)) {
                    CharacterCardReadbackView(session: session, model: card)
                } else {
                    CYEmptyState(systemImage: "person.text.rectangle", "characterCard.unavailable", messageIdentifier: "characterCard.unavailable")
                        .cyPageTitle("characterCard.title")
                }
            }
    }
}

/// PLY-23-4: 参与详情点「自由探索权益」后，打开已经存在的套餐页。
/// 订单只用来通过已批准的只读 host；预约派发保持默认关闭，这里不发起支付、报名或商家申请。
@MainActor private struct ParticipationFreeExploreBundleRoute: View {
    let registrationID: Int
    @EnvironmentObject private var session: AppSession
    @Environment(\.scenePhase) private var scenePhase
    @State private var host: FreeExploreBundleReadHost?
    @State private var failed = false
    @State private var generation = UUID()

    var body: some View {
        Group {
            if let host {
                ParticipationFreeExploreBundlePage(host: host)
            } else if failed {
                CYEmptyState(systemImage: "exclamationmark.triangle", "error", tableName: "FreeExploreBundleLaunch",
                             messageIdentifier: "playerJourney.freeExploreBundle.openError", actionTitle: "recover",
                             actionIdentifier: "playerJourney.freeExploreBundle.recover", kind: .failure) {
                    let request = UUID()
                    generation = request
                    Task { await open(request) }
                }
                .accessibilityIdentifier("playerJourney.freeExploreBundle.error")
            } else {
                FreeExploreBundleLoadingSkeleton()
                    .accessibilityIdentifier("playerJourney.freeExploreBundle.loading")
            }
        }
        .navigationTitle(Text("title", tableName: "FreeExploreBundleLaunch"))
        .navigationBarTitleDisplayMode(.inline)
        .cyPushedChrome(domain: .player)
        .task(id: registrationID) {
            let request = UUID()
            generation = request
            await open(request)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .background else { return }
            generation = UUID()
            if let host { host.retire() } else { failed = true }
        }
        .onDisappear { generation = UUID(); host?.retire() }
    }

    private func open(_ request: UUID) async {
        failed = false
        host?.retire()
        host = nil
        guard registrationID > 0, let provider = session.freeExploreBundleReadProvider, provider.available() else {
            guard generation == request else { return }
            failed = true
            return
        }
        let reader = session.ownedOrderReader
        do {
            let order = try await reader.profileOrder(id: registrationID)
            guard generation == request, !Task.isCancelled else { return }
            guard let created = provider.make(order, registrationID, reader) else {
                failed = true
                return
            }
            host = created
        } catch {
            guard generation == request, !Task.isCancelled else { return }
            failed = true
        }
    }
}

/// Same states as the order page's bundle destination, then the existing launch view. Read only.
@MainActor private struct ParticipationFreeExploreBundlePage: View {
    @Bindable var host: FreeExploreBundleReadHost
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if !host.current {
                CYEmptyState(systemImage: "person.crop.circle.badge.exclamationmark", "stale", tableName: "FreeExploreBundleLaunch",
                             messageIdentifier: "playerJourney.freeExploreBundle.stale")
            } else if let model = host.model {
                FreeExploreBundleLaunchView(model: model)
            } else if host.busy {
                FreeExploreBundleLoadingSkeleton()
                    .accessibilityIdentifier("playerJourney.freeExploreBundle.loading")
            } else if host.legacy {
                CYEmptyState(systemImage: "ticket", "legacy", tableName: "FreeExploreBundleLaunch",
                             messageIdentifier: "playerJourney.freeExploreBundle.legacy")
            } else if host.failed {
                CYEmptyState(systemImage: "exclamationmark.triangle", "error", tableName: "FreeExploreBundleLaunch",
                             messageIdentifier: "playerJourney.freeExploreBundle.error", actionTitle: "recover",
                             actionIdentifier: "playerJourney.freeExploreBundle.recover", kind: .failure) {
                    Task { await host.load() }
                }
            }
        }
        .task { await host.load() }
        .onChange(of: host.current) { _, current in if !current { host.retire() } }
        .onChange(of: scenePhase) { _, phase in if phase == .background { host.retire() } }
        .onDisappear { host.retire() }
    }
}

/// Rows survive ordinary refresh failure; stale authentication never preserves private data.
@MainActor struct ParticipationHistoryView: View {
    let reader: any PlayerJourneyReading
    let lifecycle: OrderLifecycleCoordinator
    let open: (PlayerJourneyRoute) -> Void
    let signIn: () -> Void
    @State private var rows: [ParticipationRecord]?
    @State private var rowsScope: UUID?
    @State private var filter: ParticipationFilter = .all
    private struct Selection: Identifiable {
        let record: ParticipationRecord
        let scope: UUID
        var id: Int { record.id }
    }
    @State private var selected: Selection?
    private struct PendingRoute { let target: PlayerJourneyRoute; let scope: UUID }
    @State private var nextRoute: PendingRoute?
    @State private var returnFocusID: Int?
    @AccessibilityFocusState private var focusedParticipationID: Int?
    @State private var loading = false
    @State private var issue: ParticipationLoadIssue?
    @State private var generation = UUID()
    /// mycanyu onShow reloads after a pushed route. Rows stay; the refreshing line shows while the new read is in flight.
    @State private var hasAppeared = false
    @Environment(\.participationBundleEntryEnabled) private var bundleEntryEnabled
    @Environment(\.participationCharacterProbe) private var characterProbe
    @Environment(\.participationModifyEditor) private var modifyEditor
    var body: some View {
        // pp9 (12-10): MP mycanyu structure on the Liquid Dark canvas: large title 我的参与, fill tabs, then one card per
        // record (cover · status · name · date · type · place · 核销 · 查看报名凭证), no list chrome or dividers.
        ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x3) {
                // mp-mine r3: MP mycanyu sits behind its login gate; signed out, only the sign-in state shows (no tabs).
                if reader.isAuthenticated {
                    // Source mycanyu uses fill tabs over one client-side read.
                    Picker("playerJourney.filter", selection: $filter) {
                        ForEach(ParticipationFilter.allCases) { value in Text(LocalizedStringKey("playerJourney.filter." + value.rawValue)).tag(value) }
                    }.cyAdaptiveSegmented().accessibilityIdentifier("playerJourney.filter")
                }
                if !reader.isAuthenticated { CYGroupedCard { PlayerJourneyLogin(key: "playerJourney.parity.login", signIn: signIn) } }
                else if loading && (rows == nil || rowsScope != reader.scope) {
                    // PLY-22-4: first load shows skeleton rows (MP cy-skeleton), not a spinner.
                    CYSkeleton()
                        .accessibilityLabel(Text("playerJourney.parity.loading"))
                        .accessibilityIdentifier("playerJourney.loading")
                }
                else if let rows, rowsScope == reader.scope {
                    let visible = rows.filter { filter.matches($0) }
                    if loading {
                        // Source mycanyu `refreshing`: the float 「正在更新参与记录…」stays up while a snapshot reloads.
                        Text("playerJourney.parity.refreshing").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                            .frame(maxWidth: .infinity)
                            .accessibilityIdentifier("playerJourney.refreshing")
                    }
                    if visible.isEmpty {
                        // mp-states r3: MP mycanyu.wxml cy-empty is title only (暂无参与记录 / 当前筛选暂无参与记录), no invented sub line.
                        CYGroupedCard {
                            CYEmptyState(systemImage: "tray", LocalizedStringKey(filter.emptyTitleKey), messageIdentifier: "playerJourney.empty", kind: .orders)
                        }
                    }
                    ForEach(visible) { row in
                        CYGroupedCard {
                            ParticipationRow(record: row, focusedParticipationID: $focusedParticipationID, onOpen: {
                                returnFocusID = row.id
                                selected = Selection(record: row, scope: reader.scope)
                            }, onVoucher: row.id > 0 ? { open(.ticket(registrationID: row.id)) } : nil)
                            .padding(.horizontal, CYDS.Space.x4)
                        }
                    }
                } else if let issue { CYGroupedCard { ParticipationIssueView(issue: issue, retry: { Task { await load() } }, signIn: signIn) } }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x3)
        }
        .cyLiquidCanvas()
        .cyDomainScreen(.player)
        .cyLargeTitle("playerJourney.participations")
        // Returning to the page reloads in place. The refreshing line stays visible, and the rows stay until the read finishes.
        .task(id: reader.scope) {
            guard rows == nil || rowsScope != reader.scope else { return }
            resetPresentation(); rows = nil; await load()
        }
        .onChange(of: reader.scope) { _, _ in resetPresentation() }
        .refreshable { await load() }
        .onAppear {
            defer { hasAppeared = true }
            guard hasAppeared, rows != nil, rowsScope == reader.scope, selected == nil, !loading else { return }
            Task { await load() }
        }
        .onDisappear { generation = UUID() }
        .cySheet(item: $selected, onDismiss: {
            let pending = nextRoute; nextRoute = nil
            if let pending {
                returnFocusID = nil
                guard pending.scope == reader.scope, reader.isAuthenticated else { return }
                open(pending.target)
            } else {
                focusedParticipationID = returnFocusID
                returnFocusID = nil
            }
        }) { selected in
            NavigationStack {
                ParticipationDetailView(id: selected.id, reader: reader, lifecycle: lifecycle,
                    open: { target in
                        guard selected.scope == reader.scope, reader.isAuthenticated else { resetPresentation(); return }
                        nextRoute = PendingRoute(target: target, scope: selected.scope); self.selected = nil
                    })
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("action.close") { self.selected = nil }.accessibilityIdentifier("playerJourney.detail.close") } }
            }
            .environment(\.participationBundleEntryEnabled, bundleEntryEnabled)
            .environment(\.participationCharacterProbe, characterProbe)
            .environment(\.participationModifyEditor, modifyEditor)
            .presentationDetents([.large]).presentationDragIndicator(.visible)
        }
    }
    private func resetPresentation() {
        nextRoute = nil; returnFocusID = nil; focusedParticipationID = nil; selected = nil
    }
    private func load() async {
        let request = UUID(); generation = request; let scope = reader.scope
        loading = true; issue = nil
        defer { if generation == request { loading = false } }
        do {
            let values = try await reader.participations()
            guard generation == request, scope == reader.scope, !Task.isCancelled else { return }
            rows = values; rowsScope = scope
        } catch {
            guard generation == request, scope == reader.scope, !Task.isCancelled else { return }
            if error as? APIError == .unauthorized { rows = nil; resetPresentation() }
            // Source mycanyu keeps an existing snapshot silently when a refresh fails.
            issue = rows == nil ? ParticipationLoadIssue(error, detail: false) : nil
        }
    }
}
private struct ParticipationRow: View {
    let record: ParticipationRecord
    var focusedParticipationID: AccessibilityFocusState<Int?>.Binding
    var onOpen: () -> Void
    /// MP `viewVoucher` (`catchtap`): the ghost button sits in the text column and does not open the detail.
    var onVoucher: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    var body: some View {
        // Source mycanyu card: cover on the left, then state badge, name, "MM.DD - MM.DD" and "type · address" on the right.
        // Accessibility sizes stack the cover above the text so the name never squeezes.
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.md))
                                                  : AnyLayout(HStackLayout(alignment: .center, spacing: CYSpacing.md))
        layout {
            // Source cover: imgUrl || imgArr, else the default route cover.
            Group {
                if let url = QuestifyCardArtwork.safeURL(record.cover) {
                    QuestifyCardArtwork(url: url, height: 136).accessibilityIdentifier("playerJourney.row.cover")
                } else {
                    ParticipationCoverPlaceholder()
                }
            }
            .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 150)
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                Button(action: onOpen) {
                    VStack(alignment: .leading, spacing: CYSpacing.sm) {
                        ParticipationStatusBadge(status: record.participationStatus(), detail: false)
                        Group {
                            if let name = record.name { Text(verbatim: name) }
                            else { Text(verbatim: Self.untitledName(locale: locale)) }
                        }
                        .cyText(.cardTitle).lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                        // A completed row whose dates are 时间待定 hides the date line.
                        let finished = record.participationStatus().state == .completed
                        let range = ParticipationDateText.range(start: record.order.ownerStartDate, end: record.order.ownerEndDate)
                        if range != nil || !finished {
                            Label {
                                if let range { Text(verbatim: range).monospacedDigit().accessibilityLabel(Self.spokenRange(range)) }
                                else { Text("playerJourney.timeTBD") }
                            } icon: { ParticipationMPGlyph(image: MPAsset.BrandLogo.dCyIcon) }
                            .cyText(.meta).foregroundStyle(.secondary)
                        }
                        Label {
                            Text(LocalizedStringKey(record.modeKey))
                                + Text(verbatim: " · ")
                                + (record.address.map { Text(verbatim: $0) } ?? Text("playerJourney.placeTBD"))
                        } icon: { ParticipationMPGlyph(image: MPAsset.BrandLogo.dCyIcon2) }
                        .cyText(.meta).foregroundStyle(.secondary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        // Verification badge 已核销 / 未核销 / —. A completed row shows only 已核销.
                        if !finished || record.order.verificationStatus == 1 {
                            CYStatusChip(LocalizedStringKey(record.verificationKey))
                                .accessibilityIdentifier("playerJourney.row.verification")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("playerJourney.participation.\(record.id)")
                .accessibilityFocused(focusedParticipationID, equals: record.id)
                if let onVoucher {
                    Button("playerJourney.viewVoucher", action: onVoucher)
                        .buttonStyle(.cy(.text, fullWidth: false))
                        .accessibilityLabel(Text(verbatim: voucherLabel))
                        .accessibilityIdentifier("playerJourney.viewVoucher.\(record.id)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 6)
    }
    /// mycanyu.js `source.name || '活动信息待补充'`.
    static func untitledName(locale: Locale) -> String {
        appLocalized("pp9.participation.untitled", locale: locale)
    }
    private var voucherLabel: String {
        let name = record.name ?? Self.untitledName(locale: locale)
        return appJoinedPair(appLocalized("playerJourney.viewVoucher", locale: locale), name, locale: locale)
    }
}
extension ParticipationRow {
    /// G6-a11y: VoiceOver read "05.01 - 05.03" as decimals; speak month names and "to" / 至 instead.
    static func spokenRange(_ range: String) -> Text {
        let days = range.components(separatedBy: " - ").map(spokenDay)
        if days.count == 2 { return Text("official.w206.window.range.spoken \(days[0]) \(days[1])") }
        return Text(verbatim: days.joined(separator: " "))
    }
    private static func spokenDay(_ value: String) -> String {
        let parts = value.split(separator: ".").compactMap { Int($0) }
        guard parts.count == 2 else { return value }
        return PageTemplateVoiceOver.monthDay(month: parts[0], day: parts[1])
    }
}
private extension ParticipationRecord {
    var verificationKey: String {
        switch order.verificationStatus {
        case 1?: return "playerJourney.verification.done"
        case 0?: return "playerJourney.verification.pending"
        default: return "playerJourney.verification.unknown"
        }
    }
}
/// Never invented artwork: the MP default cover (`/images/route_city_cover.png`, mycanyu.wxml:22) when the source
/// cover is absent or not https.
private struct ParticipationCoverPlaceholder: View {
    var body: some View {
        MPAsset.BannerCover.routeCityCover.resizable().scaledToFill()
            .frame(height: 136).frame(maxWidth: .infinity)
            .clipped()
            .accessibilityHidden(true).accessibilityIdentifier("playerJourney.row.coverPlaceholder")
    }
}
/// scene-member-participation-detail: name and date on the title row, then one card for the cover,
/// mode, status, description, 最终分配节点 and 接待时间.
private struct ParticipationDetailInfoCard: View {
    let detail: ParticipationDetail
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let record = detail.record
        Section {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                titleRow(record)
                cardBody(record)
            }
            .padding(.vertical, 4)
        }
    }

    private func titleRow(_ record: ParticipationRecord) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CYSpacing.md))
        return layout {
            Group {
                if let name = record.name { Text(verbatim: name) }
                else { Text("playerJourney.parity.unknownTopic") }
            }
            .cyText(.display)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
            TimelineView(.periodic(from: Date(), by: 60)) { clock in
                ParticipationScheduleBadge(presentation: ProfileParticipationSchedule(
                    start: record.order.ownerStartDate, end: record.order.ownerEndDate).presentation(now: clock.date),
                    isTopic: record.isTopic)
            }
        }
    }

    private func cardBody(_ record: ParticipationRecord) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CYSpacing.md))
        return VStack(alignment: .leading, spacing: CYSpacing.md) {
            layout {
                if let url = QuestifyCardArtwork.safeURL(record.cover) {
                    CYAsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else {
                            CYDS.Tone.raised
                        }
                    }
                    .frame(width: 91, height: 85)
                    .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    .accessibilityHidden(true)
                    .accessibilityIdentifier("playerJourney.detail.cover")
                }
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    let badges = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
                        : AnyLayout(HStackLayout(spacing: CYSpacing.sm))
                    badges {
                        ParticipationTag(key: record.modeKey, tone: record.isFreeExplore ? .success : .info)
                            .accessibilityIdentifier("playerJourney.mode")
                        ParticipationStatusBadge(status: record.participationStatus(), detail: true)
                    }
                    if let description = detail.description {
                        Text(verbatim: description).cyText(.body).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let node = detail.nodeName {
                factRow(MPAsset.FeatureIcon.dCyinfo1, "playerJourney.parity.finalNode", node)
            }
            if let date = detail.cooperateDate {
                factRow(MPAsset.FeatureIcon.dCyinfo2, "playerJourney.cooperateDate", date)
            }
        }
    }

    private func factRow(_ image: Image, _ title: LocalizedStringKey, _ value: String) -> some View {
        LabeledContent { Text(verbatim: value) } label: {
            Label { Text(title) } icon: { ParticipationMPGlyph(image: image) }
        }
    }
}

/// Two stat cells. Unknown counts paint 0, matching the live page (`pendingOrderText` / `verifiedOrderText` / `totalOrderText`).
private struct ParticipationOrderStats: View {
    let detail: ParticipationDetail
    let stacked: Bool

    var body: some View {
        let pending = detail.pending.map(String.init) ?? "0"
        let verified = detail.verified.map(String.init) ?? "0"
        let total = detail.total.map(String.init) ?? "0"
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.md))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CYSpacing.md))
        return Section {
            layout {
                cell(title: "playerJourney.pending",
                     value: Text("playerJourney.parity.people \(pending)"),
                     spoken: Text("playerJourney.parity.people \(pending)"),
                     identifier: "playerJourney.stats.pending")
                cell(title: "playerJourney.parity.verifiedOfTotal",
                     value: Text("playerJourney.parity.peopleRatio \(verified) \(total)"),
                     spoken: Text("a11y.value.ofTotalText \(verified) \(total)"),
                     identifier: "playerJourney.stats.verified")
            }
        }
    }

    private func cell(title: LocalizedStringKey, value: Text, spoken: Text, identifier: String) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Text(title).cyText(.label).foregroundStyle(.secondary)
            value.cyText(.numericTitle).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(spoken)
        .accessibilityIdentifier(identifier)
    }
}

/// The list sheet and the `mycanyuinfo?id=` shell both present this detail. The shell does not draw a second page.
@MainActor struct ParticipationDetailView: View {
    let id: Int
    let reader: any PlayerJourneyReading
    let lifecycle: OrderLifecycleCoordinator
    let open: (PlayerJourneyRoute) -> Void
    /// mp-states r3: a signed-out read (deep-linked `mycanyuinfo?id=`) offers 登录 instead of a dead 需要登录 state.
    var signIn: (() -> Void)? = nil
    @Environment(\.participationBundleEntryEnabled) private var bundleEntryEnabled
    @Environment(\.participationCharacterProbe) private var characterProbe
    @Environment(\.participationModifyEditor) private var modifyEditor
    @Environment(\.dismiss) private var dismiss
    /// R7-MEM-23-1: nil until the probe answers (row hidden), then the MP `characterEntry`.
    @State private var characterEntry: Bool?
    @State private var detail: ParticipationDetail?
    @State private var issue: ParticipationLoadIssue?
    @State private var loading = false
    @State private var generation = UUID()
    /// Participation id for the existing merchantapply editor. Nil until 去修改 is tapped with an id.
    @State private var merchantApplyID: Int?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    var body: some View {
        List {
            if loading && detail == nil {
                // MP cy-empty kind=loading 「参与详情加载中」; v3 first loads use the detail skeleton with the same words (P42).
                CYSkeleton(variant: .detail, label: "playerJourney.parity.detailLoading")
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("participation.detail.loading")
            }
            if let issue { ParticipationIssueView(issue: issue, retry: { Task { await load() } }, back: { dismiss() }, signIn: signIn) }
            if let detail {
                // Component order: title row + info card, 自由探索权益, 我的角色卡, 定向成绩, stats, template, rules.
                ParticipationDetailInfoCard(detail: detail)
                ParticipationDetailGapSections(
                    isFreeExplore: bundleEntryEnabled && detail.record.isFreeExplore && detail.record.order.id > 0,
                    onOpenFreeExploreBundle: { open(.freeExploreBundle(registrationID: detail.record.order.id)) })
                if let topicID = detail.topicID, topicID > 0, (detail.record.order.memberID ?? 0) > 0,
                   characterProbe == nil || characterEntry == true {
                    Section {
                        Button { open(.characterCard(topicID: topicID, activityID: detail.activityID)) } label: {
                            Text("characterCard.title")
                                .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
                        }
                        .accessibilityIdentifier("playerJourney.characterCard.entry")
                    }
                }
                OrientScoreParticipationEntry(detail: detail)
                if detail.showOrderStats {
                    ParticipationOrderStats(detail: detail, stacked: typeSize.isAccessibilitySize)
                }
                if let rawID = detail.templateID, let templateID = MemberPlayTemplateID(rawValue: rawID) {
                    Section {
                        NavigationLink { SessionMemberTemplateDetailView(id: templateID) } label: {
                            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                                if let banner = QuestifyCardArtwork.safeURL(detail.templateBannerURL)?.absoluteString {
                                    CYCachedAsyncImage(banner, role: .cover)
                                        .frame(maxWidth: .infinity, minHeight: 120)
                                        .accessibilityHidden(true)
                                        .accessibilityIdentifier("playerJourney.templateBanner")
                                }
                                Group {
                                    if let templateName = detail.templateName { Text(verbatim: templateName) }
                                    else { Text("participation.templateBanner") }
                                }
                                .cyText(.cardTitle)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .accessibilityIdentifier("playerJourney.template")
                    }
                }
                if detail.rules != nil {
                    Section {
                        HStack(alignment: .top, spacing: CYSpacing.md) {
                            MPAsset.FeatureIcon.dCyinfo4.resizable().scaledToFit().frame(width: 36, height: 36).accessibilityHidden(true)
                            Text("playerJourney.parity.fixedRules").fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("playerJourney.rules")
                        }
                    }
                }
                if typeSize.isAccessibilitySize {
                    Section { footerSecondaryActions(detail) }
                }
            }
        }.cyGroupedSurface().scrollContentBackground(.hidden).cyLiquidCanvas().cyPageTitle("playerJourney.detail")
        // pp9 (12-10): the MP fixed footer (核验扫码 · 开始游戏 · 取消参与 / 去修改 / 联系客服) as the Liquid bottom CTA.
        .cyBottomCTA {
            if let detail {
                VStack(spacing: CYSpacing.sm) {
                    if detail.showOrderStats {
                        NavigationLink { SessionNativeVerificationView() } label: {
                            Text("verification.title").frame(maxWidth: .infinity)
                        }
                        // v3 §5 one white primary per screen: 开始游戏 below is the primary; 核验扫码 is secondary.
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("playerJourney.verification")
                    }
                    Group {
                        if let target = detail.record.playEntry {
                            Button("playerJourney.start") { open(.play(target)) }
                                .accessibilityIdentifier("playerJourney.start")
                        } else {
                            Button("playerJourney.start") { open(.ticketWallet) }
                                .accessibilityIdentifier("playerJourney.start.ticketWallet")
                        }
                    }
                    .buttonStyle(.cy(.primary))
                    if !typeSize.isAccessibilitySize {
                        footerSecondaryActions(detail)
                    }
                }
            }
        }
        .navigationDestination(item: $merchantApplyID) { registrationID in
            // Source goModify (participation-detail wxml:136, js:670-673): /pages/topic/merchantapply/index?mode=1&id= .
            // PLY-23-4: the session host pushes the shipped registration editor; fixtures keep the reviewed MP page.
            if let modifyEditor {
                modifyEditor(registrationID)
            } else {
                MPReviewedPageScreen(page: "pages/topic/merchantapply/index", query: ["mode": "1", "id": String(registrationID)])
            }
        }
        .task(id: reader.scope) { detail = nil; merchantApplyID = nil; await load() }
        // R7-MEM-23-1: silent probe per topic; a failed read hides the row (MP `settle(null)`).
        .task(id: detail?.topicID) {
            characterEntry = nil
            guard let probe = characterProbe, let topicID = detail?.topicID, topicID > 0 else { return }
            let shown = await probe(topicID)
            guard !Task.isCancelled, detail?.topicID == topicID else { return }
            characterEntry = shown
        }
        .onDisappear { generation = UUID() }
    }
    /// Footer after 核验扫码 and 开始游戏: 取消参与 (danger) → 去修改 (filled) → 联系客服 (outline).
    /// 取消参与 opens the existing order screen. This page does not send a refund.
    @ViewBuilder private func footerSecondaryActions(_ detail: ParticipationDetail) -> some View {
        if detail.sourceCanCancel() {
            NavigationLink { OrderLifecycleView(id: id, coordinator: lifecycle).id(lifecycle.scope) } label: {
                Text("pp9.participation.cancel")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.destructive))
            .accessibilityIdentifier("playerJourney.orderLifecycle")
        }
        if detail.needsModification {
            if PlayerLaunch.merchantCenterEnabled {
                Button("participation.editMerchantApply") {
                    guard id > 0 else { return }
                    merchantApplyID = id
                }
                // v3 §5: 开始游戏 is the footer's one primary, so 去修改 is the secondary capsule.
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("playerJourney.modify")
            }
        }
        if detail.showsContactService() {
            NavigationLink { ParticipationSupportView() } label: {
                Text("participationSupport.title").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.secondary))
            .accessibilityIdentifier("playerJourney.support")
        }
    }
    private func load() async {
        let request = UUID(); generation = request; let scope = reader.scope
        loading = true; issue = nil
        defer { if generation == request { loading = false } }
        do {
            let value = try await reader.detail(id: id)
            guard generation == request, scope == reader.scope, !Task.isCancelled else { return }
            detail = value
        } catch {
            guard generation == request, scope == reader.scope, !Task.isCancelled else { return }
            detail = nil; issue = ParticipationLoadIssue(error, detail: true)
        }
    }
}
@MainActor struct CompletedPlayHistoryView: View {
    let reader: any PlayerJourneyReading
    let open: (PlaySessionScope) -> Void
    let signIn: () -> Void
    @State private var rows: [CompletedPlayRecord]?
    @State private var issue: String?
    @State private var loading = false
    @State private var generation = UUID()
    @Environment(\.locale) private var locale
    var body: some View {
        List {
            if !reader.isAuthenticated { PlayerJourneyLogin(signIn: signIn) }
            else if loading && rows == nil {
                // mp-mine r3: first load shows skeleton rows like 我的参与 (P42), not a lone spinner.
                CYSkeleton(variant: .row, label: "playerJourney.loading").listRowBackground(Color.clear)
                    .accessibilityIdentifier("playerJourney.completed.loading")
            }
            else if let rows {
                if rows.isEmpty { CYEmptyState(systemImage: "figure.walk", "playerJourney.completed.empty") }
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    Button { if let destination = row.destination { open(destination) } } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            if let name = row.name { Text(verbatim: name).cyText(.cardTitle) } else { Text("playerJourney.untitled") }
                            if let total = row.total, total > 0 {
                                let done = row.doneCount
                                if row.completed == true || (done.map { $0 >= total } ?? false) { Label("playerJourney.finished", systemImage: "checkmark.circle") }
                                else if done == 0 { Text("playerJourney.notStarted") }
                                // a11y-dt r3: VoiceOver reads "3 of 5" instead of "3 slash 5".
                                if let done { Text(verbatim: "\(done) / \(total)").monospacedDigit().accessibilityLabel(Text("a11y.value.ofTotal \(done) \(total)")) }
                                else { Text(verbatim: "— / \(total)").monospacedDigit().accessibilityLabel(unknownOfTotal(total)) }
                            } else if row.total == nil {
                                Text(verbatim: "—").monospacedDigit().accessibilityLabel(PageTemplateVoiceOver.spoken(optional: nil)).accessibilityIdentifier("playerJourney.completed.unknown")
                            } else {
                                Text(verbatim: "0").monospacedDigit()
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 6)
                    }.buttonStyle(.plain).disabled(row.destination == nil)
                }
                if let issue { Text(LocalizedStringKey(issue)).cyText(.bodyCompact).foregroundStyle(.secondary) }
            } else if let issue { PlayerJourneyIssue(key: issue, retry: { Task { await load() } }, signIn: signIn) }
        }.cyGroupedSurface().scrollContentBackground(.hidden).cyLiquidCanvas().navigationTitle("playerJourney.completed").navigationBarTitleDisplayMode(.inline)
        .task(id: reader.scope) { rows = nil; await load() }.refreshable { await load() }
        .onDisappear { generation = UUID() }
    }
    /// G6-a11y: "— / 5" was read "dash slash 5"; VoiceOver says "Unknown of 5" / "未知，共 5".
    private func unknownOfTotal(_ total: Int) -> Text {
        let unknown = String(localized: LocalizedStringResource("curA11y.unknown", table: "CurA11y", locale: locale))
        return Text("a11y.value.ofTotalText \(unknown) \(String(total))")
    }
    private func load() async {
        let request = UUID(); generation = request; let scope = reader.scope
        loading = true; issue = nil
        defer { if generation == request { loading = false } }
        do {
            let values = try await reader.completed()
            guard request == generation, scope == reader.scope, !Task.isCancelled else { return }
            rows = values
        } catch {
            guard request == generation, scope == reader.scope, !Task.isCancelled else { return }
            if error as? APIError == .unauthorized { rows = nil }
            issue = rows == nil ? PlayerJourneyIssue.key(error) : "playerJourney.refreshFailed"
        }
    }
}
private struct PlayerJourneyCount: View {
    let label: LocalizedStringKey
    let value: Int?
    var body: some View { LabeledContent(label) { if let value { Text(verbatim: String(value)) } else { Text("playerJourney.unknown") } } }
}
private struct PlayerJourneyLogin: View {
    var key: LocalizedStringKey = "playerJourney.login"
    let signIn: () -> Void
    /// mp-states r3 (MP cy-empty no-permission · 登录): the sign-in is the next step, so `.borderedProminent`.
    var body: some View {
        ContentUnavailableView { Label(key, systemImage: "lock") } actions: { CYStateActions {
            Button("auth.signIn", action: signIn).buttonStyle(.cy(.primary))
        } }
    }
}
/// mp-states r3: one `ContentUnavailableView` (was a bare sentence over a plain 重试 row). An expired session offers
/// 登录, not 重试; an unconfigured reader offers nothing (a retry cannot help); a failure keeps `.cy(.secondary)` 重试.
private struct PlayerJourneyIssue: View {
    let key: String
    let retry: () -> Void
    var signIn: (() -> Void)? = nil
    var body: some View {
        if key == "playerJourney.login" {
            ContentUnavailableView { Label(LocalizedStringKey(key), systemImage: "lock") } actions: { CYStateActions {
                if let signIn { Button("auth.signIn", action: signIn).buttonStyle(.cy(.primary)) }
            } }
        } else {
            ContentUnavailableView { Label(LocalizedStringKey(key), systemImage: "exclamationmark.triangle") } actions: { CYStateActions {
                if key != "playerJourney.notConfigured" { Button("action.retry", action: retry).buttonStyle(.cy(.secondary)) }
            } }
            .accessibilityIdentifier("playerJourney.issue")
        }
    }
    static func key(_ error: Error) -> String {
        if error as? APIError == .unauthorized { return "playerJourney.login" }
        if error as? APIError == .notConfigured { return "playerJourney.notConfigured" }
        return "playerJourney.failed"
    }
}

/// MP mycanyu wxml:34/37 and participation-detail wxml:45/56 draw the shipped row icons
/// (`d_cyIcon` date, `d_cyIcon2` mode · place, `d_cyinfo1` node, `d_cyinfo2` reception time) as images.
struct ParticipationMPGlyph: View {
    let image: Image
    @ScaledMetric(relativeTo: .caption) private var side: CGFloat = 14
    var body: some View {
        image.resizable().scaledToFit().frame(width: side, height: side).accessibilityHidden(true)
    }
}
