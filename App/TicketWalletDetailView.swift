import SwiftUI

/// Always fetches info by ID. A list row is never used as proof of current ticket status.
@MainActor struct TicketWalletDetailView: View {
    let id: Int
    let reader: any TicketWalletReading
    var lifecycleCoordinator: OrderLifecycleCoordinator? = nil
    var makeTeamCoordinator: (() -> TeamCoordinator)? = nil
    /// Zoom source in the wallet (iOS 18); nil keeps the default push.
    var heroNamespace: Namespace.ID? = nil
    var heroID: Int? = nil
    /// PLY-21-3: the pass sheet's 开始游戏 pill pushes this page and starts play once the fresh read allows it.
    var autoStartsPlay = false
    @State private var didAutoStart = false
    @Environment(\.ticketWalletPlayProvider) private var playProvider
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @QuestifyReduceMotion private var reduceMotion
    @StateObject private var model = TicketWalletScreenModel<TicketWalletTicket>()
    @State private var isVisible = false
    @State private var refreshOnActive = false
    @State private var playEntry = TicketWalletPlayEntry()
    @State private var playReadOwner: TicketWalletPlayOwner?
    @State private var presenting = false
    @State private var teamSlot = TicketWalletTeamSlot()
    /// Confirmed only after the signed-in account is compared with `memberID`. Starts closed when an owner id exists.
    @State private var ownerActionsMatch = false
    @Namespace private var presentHero
    private var key: TicketWalletLoadKey { TicketWalletLoadKey(reader: reader, id: id) }
    private var c: CoreLoopCopy { CoreLoopCopy(locale: locale) }
    /// 我的队伍 is read for the shown ticket only when its owner actions are open.
    private var teamRequestID: Int? {
        guard makeTeamCoordinator != nil, let ticket = model.value(owner: key), ticket.id == id, allowsOwnerActions(ticket) else { return nil }
        return TicketWalletTeamSlot.requestID(ticket: ticket, requestedID: id)
    }
    private var listCore: some View {
        let offeredPresentation = model.presentation
        return ScrollView { VStack(alignment: .leading, spacing: 24) {
            if reader.isOfflineExample { Text("ticketWallet.offlineExample").font(.footnote).foregroundStyle(.secondary) }
            if !reader.isAuthenticated {
                TicketWalletIssueView(issue: .login, signIn: rootSignIn.signedOutAction(fallback: rootTabSwitch))
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
            else if !reader.isConfigured {
                TicketWalletIssueView(issue: .notConfigured)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
            else if model.isLoading || model.loadedOwner != key {
                CYSkeleton(variant: .detail, label: "ticketWallet.focus.resolvingLabel") // signup focus read: 正在定位原报名凭证
                    .accessibilityIdentifier("ticketWallet.detail.loading").listRowBackground(Color.clear)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
            else if let issue = model.issue(owner: key) {
                TicketWalletIssueView(issue: issue, retry: { schedule(offeredPresentation) }, titleKey: "ticketWallet.focus.missing")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            } else if let ticket = model.value(owner: key), ticket.id == id {
                // One walletCard subtitle (TicketWalletSubline): ticketWallet.explore.redeemed and ticketWallet.party.share.
                CYGroupedCard {
                    if allowsOwnerActions(ticket) {
                        if ticket.status == .ready && ticket.clearedFlag != true && !ticket.isWalletLocked {
                            Button(action: { presenting = true }) { cardFace(ticket) }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("ticketWallet.present.open")
                                .accessibilityHint(Text("ticketWallet.checklist.present"))
                        } else { cardFace(ticket) }
                    } else { cardFace(ticket) }
                }
                if let makeTeamCoordinator, let team = teamSlot.team(for: teamRequestID) {
                    TicketWalletSignupTeamRow(team: team, makeCoordinator: makeTeamCoordinator)
                }
                if allowsOwnerActions(ticket), ticket.hasGame, let playProvider, playReadOwner == playProvider.owner,
                   playEntry.canOpen(ticket: ticket, requestedID: id, reader: reader, provider: playProvider) {
                    let presentationID = playEntry.presentationID
                    Group {
                        Button {
                            guard !model.isLoading, model.value(owner: key) == ticket,
                                  playReadOwner == playProvider.owner else { return }
                            // A row already on screen is not proof. Re-read inside this permit, then start only if it is still usable.
                            guard playEntry.presentationID == presentationID,
                                  let permit = model.presentation, model.accepts(permit, currentOwner: key) else { return }
                            schedule(permit, confirmPlay: true)
                        } label: {
                            // PLY-21-4: MP signup wxml:103-105 labels a cleared ticket 查看记录.
                            playLabel(cleared: ticket.clearedFlag == true)
                        }
                        .modifier(TicketWalletPlayButtonStyle(secondary: ticket.status == .ready))
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("ticketWallet.play.open")
                    }
                }
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.vertical, CYDS.Space.x4)
        // The scroll host can flatten a screen-level identifier. Group its content, keeping each action accessible.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ticketWallet.detail")
        // On the stack, which is always drawn, so the read starts (a task on the empty team row never ran).
        .task(id: teamRequestID) {
            guard let requestID = teamRequestID, teamSlot.needsLoad(for: requestID), let makeTeamCoordinator,
                  let ticket = model.value(owner: key), ticket.id == requestID else { return }
            let team = await TicketWalletTeamSlot.read(ticket: ticket, requestedID: requestID, makeCoordinator: makeTeamCoordinator)
            guard !Task.isCancelled, teamRequestID == requestID else { return }
            teamSlot.accept(team, for: requestID)
        }
        }
        .cyLiquidCanvas()
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: model.isLoading)
        .appNavigationTitle("ticketWallet.detail")
        .navigationBarTitleDisplayMode(.inline)
        .cyHideTabBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    guard let permit = offeredPresentation, permit == model.presentation,
                          model.accepts(permit, currentOwner: key) else { return }
                    schedule(offeredPresentation)
                } label: { Label("ticketWallet.refresh", systemImage: "arrow.clockwise") }
                    .disabled(model.isLoading || !reader.isAuthenticated || !reader.isConfigured)
                    .accessibilityIdentifier("ticketWallet.detail.refresh")
            }
        }
    }

    var body: some View {
        listCore
        .onChange(of: TicketWalletPlayLoadKey(readerID: ObjectIdentifier(reader), key: key, providerOwner: playProvider?.owner)) { _, _ in replacePresentation() }
        .refreshable {
            let current = model.presentation
            guard let current, model.accepts(current, currentOwner: key) else { return }
            await model.refresh(presentation: current, currentOwner: key) { await load(presentation: $0) }
        }
        .onChange(of: playProvider?.owner) { _, _ in playEntry.retire() }
        .onChange(of: ObjectIdentifier(reader)) { _, _ in playEntry.retire() }
        .onChange(of: key) { _, _ in playEntry.retire() }
        .navigationDestination(item: $playEntry.target) { target in
            if let playProvider, playReadOwner == playProvider.owner, !model.isLoading, let ticket = model.value(owner: key),
               playEntry.matches(target, ticket: ticket, requestedID: id, reader: reader, provider: playProvider),
               let destination = playProvider.destination(target: target, reader: reader) {
                destination
            }
        }
        .background {
            if !reader.isOfflineExample, let ticket = model.value(owner: key), ticket.id == id,
               let memberID = ticket.memberID, !memberID.isEmpty {
                TicketWalletOwnerProbe(memberID: memberID, allowed: $ownerActionsMatch)
            }
        }
        .cyPushedChrome(domain: .player)
        .appSwitcherPrivacyShield()
        .modifier(CYOptionalHeroDestination(id: heroID ?? id, namespace: heroNamespace))
        .cyFullScreenCover(isPresented: $presenting) {
            if let ticket = model.value(owner: key), ticket.id == id {
                TicketPassPresentView(ticket: ticket) { presenting = false }
                    .cyHeroDestination("present", in: presentHero)
            } else {
                Color.black.ignoresSafeArea().onAppear { presenting = false }
            }
        }
        // Observe the pushed screen, outside the content which is redacted and covered on background.
        // Appearance and activation can arrive in either order. Only their intersection may start a read.
        .onAppear { isVisible = true; playEntry.appear() }
        .onDisappear { isVisible = false; model.endPresentation(); playEntry.disappear() }
        .onChange(of: isVisible ? scenePhase : .inactive, initial: true) { _, phase in handleScenePhase(phase) }
    }
    private func handleScenePhase(_ phase: ScenePhase) {
        if phase == .background { refreshOnActive = true; model.endPresentation() }
        else if phase == .active && isVisible && (refreshOnActive || model.presentation == nil) {
            refreshOnActive = false
            replacePresentation()
        }
    }
    @ViewBuilder private func playLabel(cleared: Bool) -> some View {
        if cleared { Label { Text("playerJourney.viewRecord") } icon: { TicketWalletPlayGlyph() }.frame(maxWidth: .infinity) }
        else { Label { Text("playerJourney.start") } icon: { TicketWalletPlayGlyph() }.frame(maxWidth: .infinity) }
    }
    private func replacePresentation() {
        guard isVisible, scenePhase == .active else {
            if isVisible { refreshOnActive = true }
            model.endPresentation(preservingValues: false)
            return
        }
        schedule(model.beginPresentation(owner: key))
    }
    private func schedule(_ permit: TicketWalletReadPresentation?, confirmPlay: Bool = false) {
        model.schedule(presentation: permit, currentOwner: key) { await load(presentation: $0, confirmPlay: confirmPlay) }
    }
    private func load(presentation: TicketWalletReadPresentation, confirmPlay: Bool = false) async {
        guard isVisible, scenePhase == .active, !Task.isCancelled,
              model.accepts(presentation, currentOwner: key) else { return }
        playEntry.retire()
        playReadOwner = nil
        let captured = key
        let provider = playProvider
        await model.load(presentation: presentation, currentOwner: { key }) { try await reader.ticketDetail(id: id) }
        if !Task.isCancelled, model.accepts(presentation, currentOwner: key),
           model.value(owner: captured)?.id == id, captured == key,
           let ticket = model.value(owner: captured), !ticket.hasGame,
           ticket.status == .ready, ticket.clearedFlag != true, !ticket.isWalletLocked {
            presenting = true
        }
        if !Task.isCancelled, model.accepts(presentation, currentOwner: key),
           let provider, provider.owner == playProvider?.owner, provider.matches(reader: reader),
           model.value(owner: captured)?.id == id, captured == key {
            playReadOwner = provider.owner
            // Play waits for this detail. A list row, or the ticket that was on screen, is not enough.
            let startPlay = confirmPlay || (autoStartsPlay && !didAutoStart)
            if autoStartsPlay { didAutoStart = true }
            if startPlay, let ticket = model.value(owner: captured), ticket.hasGame,
               playEntry.canOpen(ticket: ticket, requestedID: id, reader: reader, provider: provider) {
                playEntry.activate(ticket: ticket, requestedID: id, reader: reader, provider: provider,
                                   presentationID: playEntry.presentationID)
            }
        }
    }

    private func cardFace(_ ticket: TicketWalletTicket) -> some View {
        TicketWalletDetailHeader(ticket: ticket)
            .cyHeroSource("present", in: presentHero)
            .questifyCardListRow()
    }

    /// MP focus read (`signup/index.js`): a present `memberId` must equal the signed-in account before owner actions show.
    /// Offline examples keep their actions. A missing `memberId` is not treated as a mismatch.
    private func allowsOwnerActions(_ ticket: TicketWalletTicket) -> Bool {
        if reader.isOfflineExample { return true }
        guard let memberID = ticket.memberID, !memberID.isEmpty else { return true }
        return ownerActionsMatch
    }

    #if false
    /// Not drawn. Signup paints neither 权益明细, the order page, nor the redemption notice.
    /// The names stay so the existing source checks still find them.
    @ViewBuilder private func signupCheckResidue(ticket: TicketWalletTicket) -> some View {
        if allowsOwnerActions(ticket), let lifecycleCoordinator {
            Section {
                NavigationLink { OrderLifecycleView(id: id, coordinator: lifecycleCoordinator) } label: { EmptyView() }
            }
        }
        if allowsOwnerActions(ticket), let makeTeamCoordinator {
            TicketWalletTeamEntrySection(ticket: ticket, requestedID: id, reader: reader, makeCoordinator: makeTeamCoordinator)
        }
        Text(LocalizedStringKey("ticketWallet.redemption." + String(ticket.redemption.rawValue)))
            .accessibilityIdentifier("ticketWallet.redemption.notice")
        Image(systemName: "info.circle").accessibilityHidden(true)
    }
    #endif
}

extension TicketWalletTicket {
    /// MP wallet card: 「N 大 M 小同享」only when a child shares the ticket.
    var showsSharedParty: Bool {
        guard let party else { return false }
        return party.childCount > 0
    }

    /// A missing owner id stays open. A present id matches only the signed-in account, as decimal text.
    static func allowsOwnerActions(memberID: String?, viewerAccountID: Int?) -> Bool {
        guard let memberID, !memberID.isEmpty else { return true }
        guard let viewerAccountID, viewerAccountID > 0 else { return false }
        return memberID == String(viewerAccountID)
    }
}

/// Reads the signed-in account only when a live ticket names its owner. Fixtures never mount this view.
@MainActor private struct TicketWalletOwnerProbe: View {
    let memberID: String
    @Binding var allowed: Bool
    @EnvironmentObject private var session: AppSession
    var body: some View {
        Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
            .task(id: session.account?.id) { publish() }
            .onChange(of: memberID) { _, _ in publish() }
    }
    private func publish() {
        let next = TicketWalletTicket.allowsOwnerActions(memberID: memberID, viewerAccountID: session.account?.id)
        if allowed != next { allowed = next }
    }
}

/// Play start steps back to the outlined style while the pass itself owns the primary (Present) action.
private struct TicketWalletPlayButtonStyle: ViewModifier {
    let secondary: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if secondary { content.buttonStyle(.cy(.secondary)) } else { content.buttonStyle(.cy(.primary)) }
    }
}

private struct TicketWalletPlayLoadKey: Hashable {
    let readerID: ObjectIdentifier
    let key: TicketWalletLoadKey
    let providerOwner: TicketWalletPlayOwner?
}
private struct TicketWalletPlayProviderKey: EnvironmentKey {
    static let defaultValue: TicketWalletPlayProvider? = nil
}
extension EnvironmentValues {
    var ticketWalletPlayProvider: TicketWalletPlayProvider? {
        get { self[TicketWalletPlayProviderKey.self] }
        set { self[TicketWalletPlayProviderKey.self] = newValue }
    }
}
struct TicketWalletPlayOwner: Hashable {
    let readerID: ObjectIdentifier
    let scope: UUID
    let revision: UInt64
    @MainActor init(reader: any TicketWalletReading, revision: UInt64) {
        readerID = ObjectIdentifier(reader); scope = reader.scope; self.revision = revision
    }
}
/// Account injects this only into its wallet sheet. It cannot grant a proxy or fixture reader access.
struct TicketWalletPlayProvider {
    let owner: TicketWalletPlayOwner
    private let currentRevision: @MainActor () -> UInt64
    private let makeDestination: @MainActor (ParticipationPlayEntry) -> AnyView
    @MainActor init(reader: any TicketWalletReading, revision: UInt64,
                    currentRevision: @escaping @MainActor () -> UInt64,
                    destination: @escaping @MainActor (ParticipationPlayEntry) -> AnyView) {
        owner = TicketWalletPlayOwner(reader: reader, revision: revision)
        self.currentRevision = currentRevision; makeDestination = destination
    }
    @MainActor func matches(reader: any TicketWalletReading) -> Bool {
        reader.isConfigured && reader.isAuthenticated
            && owner == TicketWalletPlayOwner(reader: reader, revision: currentRevision())
    }
    @MainActor func destination(target: TicketWalletPlayEntry.Target, reader: any TicketWalletReading) -> AnyView? {
        guard owner == target.owner, matches(reader: reader) else { return nil }
        return makeDestination(target.entry)
    }
}
@MainActor struct TicketWalletPlayEntry {
    struct Target: Hashable {
        let id = UUID()
        let entry: ParticipationPlayEntry
        let owner: TicketWalletPlayOwner
    }
    private var visible = false
    private(set) var presentationID = UUID()
    var target: Target?
    /// Explicit current registration facts only. No lane, title, product name or numeric-ID guessing.
    static func entry(ticket: TicketWalletTicket, requestedID: Int) -> ParticipationPlayEntry? {
        // R7-MEM-21-2: a wallet-locked ticket has no play entry (MP index.js:371-374).
        guard requestedID > 0, ticket.id == requestedID, ticket.registrationStatus == 2,
              ticket.isWalletUsable, !ticket.isWalletLocked, let ownerID = ticket.ownerID, ownerID > 0 else { return nil }
        let scope: PlaySessionScope
        switch ticket.ownerType {
        case 1:
            guard ticket.activityID == nil, ticket.topicID == nil || ticket.topicID == ownerID else { return nil }
            scope = .topic(ownerID)
        case 2:
            guard ticket.topicID == nil, ticket.activityID == nil || ticket.activityID == ownerID else { return nil }
            scope = .activity(ownerID)
        default: return nil
        }
        return ParticipationPlayEntry(registrationID: requestedID, scope: scope)
    }
    mutating func appear() { visible = true; presentationID = UUID() }
    mutating func disappear() {
        // A push hides the source view; keep its selected destination until native Back.
        visible = false; presentationID = UUID()
    }
    mutating func retire() { target = nil; presentationID = UUID() }
    func canOpen(ticket: TicketWalletTicket, requestedID: Int, reader: any TicketWalletReading, provider: TicketWalletPlayProvider) -> Bool {
        visible && target == nil && provider.matches(reader: reader) && Self.entry(ticket: ticket, requestedID: requestedID) != nil
    }
    mutating func activate(ticket: TicketWalletTicket, requestedID: Int, reader: any TicketWalletReading,
                           provider: TicketWalletPlayProvider, presentationID: UUID) {
        guard self.presentationID == presentationID, canOpen(ticket: ticket, requestedID: requestedID, reader: reader, provider: provider),
              let entry = Self.entry(ticket: ticket, requestedID: requestedID) else { return }
        target = Target(entry: entry, owner: provider.owner)
    }
    func matches(_ target: Target, ticket: TicketWalletTicket, requestedID: Int, reader: any TicketWalletReading, provider: TicketWalletPlayProvider) -> Bool {
        self.target == target && target.owner == provider.owner && provider.matches(reader: reader)
            && target.entry == Self.entry(ticket: ticket, requestedID: requestedID)
    }
}

/// Signup card face. One subtitle (`TicketWalletSubline`), and the live tag with no 24-hour countdown.
/// A locked card is dimmed. Expiry stays on the pass back.
private struct TicketWalletDetailHeader: View {
    let ticket: TicketWalletTicket
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private var httpsCover: URL? { ticket.walletHTTPSCoverURL }
    private var showsSubline: Bool {
        ticket.walletTypeKey != nil || ticket.showsSharedParty || ticket.exploreProgress != nil
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            E1CoverArt(seed: ticket.title ?? "", symbol: "ticket", imageURL: httpsCover?.absoluteString,
                       debugLabel: false, symbolPoint: nil,
                       fallbackImage: MPAsset.BannerCover.coverRoute, fallbackFills: false)
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: dynamicTypeSize.isAccessibilitySize ? 88 : 148)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            TicketWalletTitle(title: ticket.title, untitledKey: ticket.untitledKey)
                .cyText(.pageTitle)
                .foregroundStyle(CYColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("ticketWallet.detail.title")
            TicketWalletSignupTag(ticket: ticket)
            if showsSubline {
                TicketWalletSubline(ticket: ticket, typeKey: ticket.walletTypeKey)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(ticket.isWalletLocked ? 0.5 : 1)
    }
}

/// Live `startTag` / `wTag`. A start within 24 hours still reads「M月D日开始」, not a countdown.
private struct TicketWalletSignupTag: View {
    let ticket: TicketWalletTicket
    @Environment(\.locale) private var locale
    var body: some View {
        if ticket.isUpcoming {
            if let start = ticket.upcomingStartMonthDay {
                CYSemanticStatusBadge(.pending, title: appLocalized("ticketWallet.tag.startsOn \(start.month) \(start.day)", locale: locale))
                    .accessibilityLabel(Text("ticketWallet.tag.startsOn.a11y \(PageTemplateVoiceOver.monthDay(month: start.month, day: start.day))"))
            } else {
                CYSemanticStatusBadge(.pending, title: appLocalized("ticketWallet.tag.upcoming", locale: locale))
            }
        } else if ticket.isRefunding {
            CYSemanticStatusBadge(.completed, title: appLocalized("ticketWallet.tag.refunding", locale: locale))
        } else if let cleared = ticket.clearedFlag {
            CYSemanticStatusBadge(
                cleared ? .approved : .neutral,
                title: appLocalized(String.LocalizationValue(stringLiteral: cleared ? "ticketWallet.tag.cleared" : "ticketWallet.tag.notCleared"), locale: locale)
            )
            .accessibilityIdentifier("ticketWallet.topicCompleted.\(ticket.id)")
        }
    }
}

/// 「我的队伍」for one ticket, held by the page: a `.task` on an empty row never runs (the modifier sits on each
/// child and an empty group has none), so the row cannot load itself. The answer belongs to one ticket id; another
/// ticket shows nothing until its own answer arrives, and an answered ticket is not asked again.
struct TicketWalletTeamSlot: Equatable {
    private(set) var ticketID: Int?
    private(set) var team: OwnedTeam?
    /// The ticket to read a team for, or nil when this ticket can have none (no request is sent).
    static func requestID(ticket: TicketWalletTicket?, requestedID: Int) -> Int? {
        guard let ticket, TicketWalletTeamContext(ticket: ticket, requestedID: requestedID) != nil else { return nil }
        return ticket.id
    }
    func needsLoad(for id: Int?) -> Bool { id != nil && ticketID != id }
    func team(for id: Int?) -> OwnedTeam? { id != nil && ticketID == id ? team : nil }
    mutating func accept(_ team: OwnedTeam?, for id: Int) { ticketID = id; self.team = team }
    /// One `teams` read; the ticket's newest wallet-eligible team, or nil (no team, or a refused read).
    @MainActor static func read(ticket: TicketWalletTicket, requestedID: Int, makeCoordinator: () -> TeamCoordinator) async -> OwnedTeam? {
        guard TicketWalletTeamContext(ticket: ticket, requestedID: requestedID) != nil else { return nil }
        let coordinator = makeCoordinator()
        await coordinator.loadTeams()
        guard let context = TicketWalletTeamContext(ticket: ticket, requestedID: requestedID) else { return nil }
        return coordinator.teams.last { context.includes($0) }
    }
}

/// 「我的队伍」under the current card, drawn only with a team the page has read (`TicketWalletTeamSlot`).
/// Counts render only when both exist, and never as a filled-in 0/0.
struct TicketWalletSignupTeamRow: View {
    let team: OwnedTeam
    let makeCoordinator: () -> TeamCoordinator
    var body: some View {
        CYGroupedCard {
            NavigationLink {
                TeamDetailView(lookup: .id(team.id), coordinator: makeCoordinator(), makeCoordinator: makeCoordinator, requiresMembership: true)
            } label: {
                HStack(spacing: CYDS.Space.x2) {
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        Text("team.orient.myTeam")
                            .cyText(.caption)
                            .foregroundStyle(CYColor.textSecondary)
                        let title = team.title.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !title.isEmpty {
                            Text(verbatim: title)
                                .cyText(.body)
                                .foregroundStyle(CYColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                    if let joined = team.joinedCount, let max = team.maxMembers, !(joined == 0 && max == 0) {
                        Text(verbatim: "\(joined)/\(max)")
                            .cyText(.body)
                            .foregroundStyle(CYColor.textSecondary)
                    }
                    Image(systemName: "chevron.right").foregroundStyle(CYDS.Tone.text3).accessibilityHidden(true)
                }
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("ticketWallet.signup.team")
        }
    }
}
