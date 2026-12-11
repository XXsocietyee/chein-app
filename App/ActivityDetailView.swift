import SwiftUI
import MapKit
import UIKit

@MainActor
struct ActivityDetailView: View {
    let id: Int
    let reader: any ActivityReading
    var playReaderForActivity: ((Int)->PlaySessionReader)? = nil
    var registrationEnabled = false
    var peopleProfile: ActivityPeopleProfileContext? = nil
    var requiredClubDestination: ((Int, @escaping () -> Bool) -> AnyView)? = nil
    var hostCancelAccess: (any ActivityHostCancelAccess)? = nil
    /// DEBUG design fixtures open the "More info" disclosure on first appearance; production always starts collapsed.
    var startsWithMoreInfoOpen = false
    /// MP `pages/activity/baoming` link: open the registration sheet once the detail loads and sign-up is the action.
    var opensRegistrationOnLoad = false
    /// MP `baoming?ticketId=` (R7-PC-C2-3): preselect this ticket in the auto-opened sheet.
    var registrationTicketID: Int? = nil
    /// R7-PC-B1-13: a topic session pick names the ticket (MP pages/topic/index/index.js:1312-1351 `preferredTicketName`);
    /// it is resolved inside the loaded activity by name when no id is given.
    var registrationTicketName: String? = nil
    var body: some View {
        if let session = reader as? AppSession {
            SessionActivityDetailView(id: id, session: session,
                playReaderForActivity: playReaderForActivity, registrationEnabled: registrationEnabled,
                hostCancelAccess: hostCancelAccess, opensRegistrationOnLoad: opensRegistrationOnLoad,
                registrationTicketID: registrationTicketID, registrationTicketName: registrationTicketName)
        } else {
            ActivityDetailContentView(id: id, reader: reader,
                playReaderForActivity: playReaderForActivity, registrationEnabled: registrationEnabled,
                peopleProfile: peopleProfile, requiredClubDestination: requiredClubDestination,
                hostCancelAccess: hostCancelAccess, startsWithMoreInfoOpen: startsWithMoreInfoOpen,
                opensRegistrationOnLoad: opensRegistrationOnLoad, registrationTicketID: registrationTicketID,
                registrationTicketName: registrationTicketName)
        }
    }
}

@MainActor private struct SessionActivityDetailView: View {
    let id: Int
    @ObservedObject var session: AppSession
    var playReaderForActivity: ((Int)->PlaySessionReader)?
    var registrationEnabled: Bool
    var hostCancelAccess: (any ActivityHostCancelAccess)? = nil
    var opensRegistrationOnLoad = false
    var registrationTicketID: Int? = nil
    var registrationTicketName: String? = nil
    /// G-05: 立即报名 and a 401 both present sign-in over this activity. After sign-in the registration sheet opens.
    @State private var showsGuestLogin = false
    @State private var resumeRegistration = false
    var body: some View {
        Group {
            // Sign-in belongs on 立即报名. The detail read itself runs with a nil token.
            if session.account == nil {
                sessionDetail(guestSignIn: {
                    resumeRegistration = true
                    showsGuestLogin = true
                }, onRequestSignIn: { showsGuestLogin = true })
            } else {
                sessionDetail(guestSignIn: nil, onRequestSignIn: { showsGuestLogin = true })
            }
        }
        .cySheet(isPresented: $showsGuestLogin) {
            Group { LoginView(intent: .player).environmentObject(session) }.presentationDetents([.large]).presentationDragIndicator(.visible)
        }
        .onChange(of: session.account == nil) { _, signedOut in if !signedOut { showsGuestLogin = false } }
        .appNavigationTitle("activity.details")
        .navigationBarTitleDisplayMode(.inline)
        // MP pages/activity/detail/index.wxml:2: a merchant viewer gets `theme-merchant`, everyone else `theme-dark`.
        .cyPushedChrome(domain: session.account?.userType == 2 ? .merchant : .player)
        .cyHideTabBar()
    }

    @ViewBuilder private func sessionDetail(guestSignIn: (() -> Void)?, onRequestSignIn: @escaping () -> Void) -> some View {
        let activityIdentity = session.activityPresentationIdentity
        let clubIdentity = session.clubIdentity
        ActivityDetailContentView(id: id, reader: session,
            playReaderForActivity: playReaderForActivity,
            topicDestination: { AnyView(SessionTopicDetailView(id: $0, session: session)) },
            registrationEnabled: registrationEnabled,
            peopleProfile: .init(reader: session.socialAccountReader, squareReader: session.squareReader, actions: session.socialActionCoordinator),
            // MP baoming `goGateClub` (js:895-904): joining the club is the only way to unlock a members-only event,
            // so the gate opens the full club page (加入 / 申请, posts) on the same session, not a read-only profile.
            requiredClubDestination: { clubID, selectionCurrent in
                if selectionCurrent(), session.account != nil,
                   session.activityPresentationIdentity == activityIdentity, session.clubIdentity == clubIdentity {
                    return AnyView(ClubDetailView(id: clubID, reader: session, onSignIn: onRequestSignIn,
                        actionCoordinator: session.clubActionCoordinator, management: session.clubManagementContext,
                        community: session.clubCommunityContext, publicRoster: session.clubPublicRosterReader))
                }
                return AnyView(ContentUnavailableView("activity.requiredClub.changed", systemImage: "arrow.clockwise")
                    .accessibilityIdentifier("activity.requiredClub.stale"))
            },
            hostCancelAccess: hostCancelAccess ?? session.activityHostCancelAccess,
            opensRegistrationOnLoad: guestSignIn == nil && (opensRegistrationOnLoad || resumeRegistration),
            registrationTicketID: registrationTicketID,
            registrationTicketName: registrationTicketName,
            guestSignIn: guestSignIn,
            onRequestSignIn: onRequestSignIn,
            viewerAccountID: session.account?.id,
            associatedPlayDestination: { AnyView(DiscoveryTemplateDetailView(id: $0, reader: session)) })
            .environment(\.inGameChannelHost, session.inGameChannelHost)
            .id(session.contentDetailRevision)
    }
}

/// `ActivityDetailFailure.notFound` is 活动不存在 (`activity.detail.missing`). A 401 asks the player to sign in.
/// Other failures keep retry.
private enum ActivityDetailLoadIssue: Equatable { case missing, signIn, other }

@MainActor private struct ActivityDetailContentView: View {
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.dismiss) private var dismiss
    @Environment(\.analyticsEventClient) private var analytics
    let id: Int
    let reader: any ActivityReading
    var playReaderForActivity: ((Int)->PlaySessionReader)? = nil
    var topicDestination: ((Int) -> AnyView)? = nil
    var registrationEnabled=false
    var peopleProfile: ActivityPeopleProfileContext? = nil
    var requiredClubDestination: ((Int, @escaping () -> Bool) -> AnyView)? = nil
    var hostCancelAccess: (any ActivityHostCancelAccess)? = nil
    var startsWithMoreInfoOpen = false
    var opensRegistrationOnLoad = false
    var registrationTicketID: Int? = nil
    var registrationTicketName: String? = nil
    /// Guest 立即报名. Nil for a signed-in reader, which opens the registration sheet instead.
    var guestSignIn: (() -> Void)? = nil
    /// G-05: a 401 on the detail read presents sign-in over this page instead of the generic failure.
    var onRequestSignIn: (() -> Void)? = nil
    /// R9-PC-C1-2: signed-in viewer, so the host still sees 取消活动并退款 (disabled) while refunds are money-off.
    var viewerAccountID: Int? = nil
    /// Public template detail for a `memberTemplateList` id. Nil keeps every row a label.
    var associatedPlayDestination: ((Int) -> AnyView)? = nil
    @State private var openedRegistrationOnLoad = false
    @State private var signUpToast: LocalizedStringKey?
    /// MP `app.getUserType() == 2` (scene-play-activity-detail/index.js:400): merchant accounts never open registration.
    private var isMerchantViewer: Bool { (reader as? AppSession)?.account?.userType == 2 }
    /// MP detail shell class: `isMerchantViewer ? 'theme-merchant' : 'theme-dark'`.
    private var viewerDomain: ThemeDomain { isMerchantViewer ? .merchant : .player }
    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion
    /// Collapsed by default: the 12 secondary sections live behind one disclosure row.
    @State private var showsMoreInfo = false
    @State private var loadedPeopleSnapshotID: UUID?
    @State private var loadedProfileIdentity: SocialAccountIdentity?
    @State private var profileSelection: ActivityPersonProfileSelection?
    @State private var requiredClubSelection: ActivityRequiredClubSelection?
    @State private var gateReadID: UUID?
    @State private var gateActivityID: Int?
    @State private var latestGateActivityID: Int?
    @State private var gateReaderID: ObjectIdentifier?
    @State private var gateReaderIdentity: String?
    @State private var latestGateReaderID: ObjectIdentifier?
    @State private var gatePresentationID = UUID()
    @State private var gateIsVisible = false
    @State private var showsReview = false
    @State private var showsRegistration=false
    @State private var showsTicketWallet=false
    @State private var showsHostCancelFromFooter=false
    /// Continuity r1 (+): the footer pill is the zoom source of the registration / ticket-wallet sheet it opens. The first
    /// tile (`performPrimaryAction`) opens the same sheets; it sets this so they keep the plain slide-up. Cleared on dismiss.
    @State private var tileOpenedSheet = false
    @State private var showsPlay = false
    @State private var showsOwnOrders = false
    /// One load lifecycle instead of `access` / `loading` / `failed` (docs/release/state-machines/views.md).
    @State private var phase: CYPhase<ActivityDetailAccess, ActivityDetailLoadIssue> = .idle
    /// cloud-1205 page-motion: the arrival plays once per opened page, not again when a reload rebuilds the content.
    @State private var arrivalGate = CYArrivalGate()
    private var access: ActivityDetailAccess? { phase.value }
    /// pages/activity/detail/index.wxml: the shell's page title stays 活动详情. The activity name stays in the body.
    private var navigationTitleText: String {
        appLocalized("activity.details", locale: locale)
    }
    @State private var generation=0
    @State private var loads = SignedInContentDetailLoadOwner()
    @State private var showsShare = false
    @Environment(\.timeZone) private var shareTimeZone
    @Environment(\.e1ActivityHeroFixtureCover) private var fixtureCover
    @Environment(\.cyPalette) private var palette
    private var gateScope: ActivityRequiredClubScope? {
        guard gateActivityID == id, latestGateActivityID == id,
              gateReaderID == ObjectIdentifier(reader), latestGateReaderID == ObjectIdentifier(reader),
              gateReaderIdentity == reader.activityPresentationIdentity else { return nil }
        return .init(activityID: id, readerID: ObjectIdentifier(reader), identity: reader.activityPresentationIdentity,
                     readID: gateReadID, presentationID: gatePresentationID, isConfigured: reader.isConfigured)
    }
    var body: some View {
        // Group with nil access produces EmptyView, which cannot host the initial task.
        // Keep one concrete root for the task and navigation title through every state.
        ZStack {
            switch phase {
            case .idle, .loading, .empty:
                loadingState
            case .failed(let issue, _):
                // R9-PC-CN-1: system ContentUnavailableView for the missing and failed reads.
                if issue == .missing {
                    ContentUnavailableView {
                        Label { Text("activity.detail.missing") } icon: { Image(systemName: "calendar.badge.exclamationmark") }
                    } actions: { CYStateActions {
                        Button { dismiss() } label: { Text("activity.cancelled.backToList") }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                    } }
                    .accessibilityIdentifier("activity.detail.missing")
                } else if issue == .signIn {
                    ContentUnavailableView {
                        Label { Text("auth.expired") } icon: { Image(systemName: "person.crop.circle.badge.exclamationmark") }
                    } actions: { CYStateActions {
                        if let onRequestSignIn {
                            // mp-states r3: one primary action — 登录 is prominent, 重新读取 stays secondary.
                            ActivityStatePrimaryButton(action: onRequestSignIn) { Text("auth.signIn") }
                                .accessibilityIdentifier("activity.detail.signIn")
                        }
                        Button { loads.start { await load() } } label: { Text("parityB.alt.reload") }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                            .accessibilityIdentifier("activity.detail.retry")
                    } }
                    .accessibilityIdentifier("activity.detail.signInState")
                } else {
                    ContentUnavailableView {
                        Label {
                            Text("activity.detail.openFailed")
                                .accessibilityIdentifier("activity.detail.error")
                        } icon: { Image(systemName: "exclamationmark.triangle") }
                    } actions: { CYStateActions {
                        // mp-states r3: scene-play-activity-detail cy-error 活动详情无法打开 · 重新读取.
                        Button { loads.start { await load() } } label: { Text("parityB.alt.reload") }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                            .accessibilityIdentifier("activity.detail.retry")
                    } }
                }
            case .loaded(let access):
                switch access {
                case .clubRequired(_, let message):
                    clubGate(message)
                case .allowed(let detail):
                    if NativeR2Flags.cityOrientation, detail.summary.linkedTopicID != nil {
                        cityEventDetail(detail)
                    } else {
                        detailContent(detail)
                    }
                case .cancelled(let canViewOwnOrders):
                    // MP activity detail: a cancelled activity shows the cancelled state; 查看订单 only for the player's own orders.
                    // R9-PC-C1-1: MP onCancelledAction pushes /subpackageMember/order/order (index.js:436-441).
                    ActivityCancelledStateView(canViewOwnOrders: canViewOwnOrders,
                                               onViewOrders: { showsOwnOrders = true }, onBack: { dismiss() })
                        .accessibilityIdentifier("activity.detail.cancelled")
                }
            }
        }
        // cloud-1205 page-motion: the detail skeleton cross-fades into whatever the read settles on.
        .cyLoadSwap(value: phase.kind)
        .navigationTitle(navigationTitleText)
        .navigationBarTitleDisplayMode(.inline)
        .cyHideTabBar()
        .toolbar {
            if let access, case .allowed(let detail) = access {
                ToolbarItem(placement: .topBarTrailing) {
                    UGCSafetyMenuButton(
                        presentation: UGCReportPresentationTarget(
                            target: .activity(activityID: detail.summary.id),
                            subjectTitle: detail.summary.name,
                            authorMemberID: detail.people.host?.memberID,
                            authorName: detail.people.host?.name
                        ),
                        moreGlyph: true
                    )
                    .accessibilityIdentifier("activity.safety.menu")
                }
                // pp1: MP activity-action puts 分享 beside the main button; the toolbar keeps it only when no footer shows.
                if !footerCarriesShare(detail) {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { openShare() } label: { Label("activity.share", systemImage: "square.and.arrow.up") }
                            .accessibilityIdentifier("activity.share")
                    }
                }
            }
        }
        .environment(\.ugcSafetySubjectID, id)
        .cyToast(message: $signUpToast)
        // v3 §10.1: the share composer switches templates, so it rides the floating card (drag up for a full page).
        .cyCardSheet(isPresented: $showsShare, expandable: true) {
            if let access, case .allowed(let detail) = access {
                CYFloatingCard {
                    CatalogShareCardView(content: shareContent(detail), tint: .sunset, link: CatalogShareCardView.activityURL(detail.summary.id))
                        .themeDomain(.player)
                } footer: { EmptyView() }
            }
        }
        .task(id:id) { await loads.run { await load() } }
        .onReceive(NotificationCenter.default.publisher(for: .cyActivityEditSaved), perform: reloadAfterEdit)
        .onAppear { gateIsVisible = true; gatePresentationID = UUID(); if startsWithMoreInfoOpen { showsMoreInfo = true } }
        .onDisappear { loads.cancel(); generation += 1; if phase.isLoading { phase = .idle } }
        .onDisappear { gateIsVisible = false; gatePresentationID = UUID() }
        .onChange(of: id) { _, value in
            latestGateActivityID = value; gateReadID = nil; requiredClubSelection = nil
        }
        .onChange(of: ObjectIdentifier(reader)) { _, value in
            latestGateReaderID = value; gateReadID = nil; requiredClubSelection = nil
        }
        .onChange(of: reader.activityPresentationIdentity) { _, _ in gateReadID = nil; requiredClubSelection = nil }
        // MP onShow: back from the club page (maybe joined now), read the gate again so 报名 unlocks without a manual refresh.
        .onChange(of: requiredClubSelection == nil) { wasNil, isNil in
            if !wasNil, isNil { loads.start { await load() } }
        }
        .navigationDestination(item: $requiredClubSelection) { selection in
            if selection.mayRemainOpen(access: access, in: gateScope), let requiredClubDestination {
                requiredClubDestination(selection.clubID, {
                    requiredClubSelection?.id == selection.id && selection.mayRemainOpen(access: access, in: gateScope)
                })
            } else {
                RouteUnavailableState(identifier: "activity.requiredClub.stale", title: Text("activity.requiredClub.changed"))
            }
        }
        .onChange(of: peopleProfile?.reader.identity) { _, _ in
            profileSelection = nil; loadedProfileIdentity = nil
            loads.start { await load() }
        }
        .navigationDestination(item: $profileSelection) { selection in
            if let peopleProfile, let loadedPeopleSnapshotID, let access, case .allowed(let detail) = access,
               loadedProfileIdentity == peopleProfile.reader.identity,
               selection.matches(activityID: id, people: detail.people, identity: peopleProfile.reader.identity, snapshotID: loadedPeopleSnapshotID) {
                SocialPublicProfileView(memberID: selection.memberID, reader: peopleProfile.reader,
                                        squareReader: peopleProfile.squareReader, actions: peopleProfile.actions)
                    .id(selection)
                    .cyPushedChrome(domain: .player)
            } else {
                RouteUnavailableState(identifier: "activity.people.changed", title: Text("social.changed"))
            }
        }
        // v3 §7 tier 2: the MP 评价场次 form (stars, text, photos) rides the layered sheet with a grabber.
        .cyLayeredSheet(isPresented: $showsReview, detents: [.large]) {
            NavigationStack { ContextualReviewComposer(target: .activity(id), owner: (reader as? AppSession)?.contextualReviews?.coordinator(.activity(id))) { loads.start { await load() } } }
                .themeDomain(.player)
        }
        // G11 mp-2: Registration/checkout is a full pushed Navigation page, not a modal sheet.
        // Popping back re-reads the detail so the footer and counts follow the new ticket.
        .navigationDestination(isPresented: $showsRegistration) {
            if let access, case .allowed(let detail) = access {
                SessionRegistrationSheet(activity: detail)
                    .environment(\.registrationPreselectedTicketID, registrationTicketID ?? Self.ticketID(named: registrationTicketName, in: detail))
                    .cyPushedChrome(domain: .player)
            }
        }
        .onChange(of: showsRegistration) { wasShown, isShown in
            if wasShown, !isShown {
                tileOpenedSheet = false
                loads.start { await load() }
            }
        }
        .navigationDestination(isPresented: $showsOwnOrders) {
            SubscribeMessageTapEntry(route: .playerOrderList)
                .cyPushedChrome(domain: .player)
        }
        .navigationDestination(isPresented: $showsPlay) {
            // E2E-20261113b N3: a registered player's "Continue exploring" opens the play session for this activity.
            // N5: the full runtime (advanced prerequisites, hint ladder, TEAM backpack) when this session can build it;
            // the basic reader otherwise.
            if let session = reader as? AppSession, session.playExperience(for: .activity(id)) != nil {
                SessionPlayRuntimeView(session: session, destination: .journey(.activity(id)))
            } else if let playReaderForActivity { PlaySessionView(reader: playReaderForActivity(id)) }
        }
        // mp-nav-b r3: a registered viewer's CTA opens the 票夹 page (MP navigateTo subpackageMember/signup/index): a push
        // with system back, like 首页 today's ticket and 我的 → 票夹 (OWNER RULE 2), not a sheet with 关闭.
        .navigationDestination(isPresented: $showsTicketWallet) {
            if let session = reader as? AppSession {
                SessionTicketWalletHost(isPushed: true)
                    .environmentObject(session)
                    .themeDomain(.player)
                    .cyPushedChrome()
            }
        }
    }
    /// MP `trackShare` + `open-type="share"`: one share action for the toolbar and the footer.
    private func openShare() {
        showsShare = true
        MiniProgramAnalytics.track(analytics, "content_share", bizType: "activity", bizID: MiniProgramAnalytics.bizID(id), pagePath: "/pages/activity/detail/index")
    }
    /// pp1: the classic detail's footer (MP activity-action) holds 分享 + the main button; the city list keeps its own bar.
    private func footerCarriesShare(_ detail: ActivityDetail) -> Bool {
        if NativeR2Flags.cityOrientation, detail.summary.linkedTopicID != nil { return false }
        return showsFooter(detail)
    }
    /// Share card content: name, date, price / spots / category, and the place name only behind the composer's toggle.
    private func shareContent(_ detail: ActivityDetail) -> CYShareCardContent {
        let summary = detail.summary
        let price: String? = summary.minimumAmount == Decimal.zero
            ? appLocalized("share.card.free", locale: locale)
            : summary.minimumAmount.flatMap { $0 >= 0 ? LocaleDisplay.money($0, locale: locale) : nil }  // owner decision 9: ¥12.50
        let place = ActivityPresentation.nonempty(summary.addressName) ?? ActivityPresentation.nonempty(summary.address)
        // Spots left is the sum over tickets that report an inventory; no ticket reporting one stays unknown (em dash).
        let inventories = detail.tickets.compactMap(\.remainingInventory)
        let spotsLeft: String? = inventories.isEmpty ? nil : String(max(0, inventories.reduce(0, +)))
        return CYShareCardContent(
            kind: .activity,
            eyebrow: appLocalized("share.card.activity.eyebrow", locale: locale),
            title: ActivityPresentation.nonempty(summary.name) ?? appLocalized("activity.untitled", locale: locale),
            subtitle: QuestifyCardText.date(summary.startDate, locale: locale, displayTimeZone: shareTimeZone),
            place: place,
            stats: [
                CYShareStat(appLocalized("share.card.stat.price", locale: locale), price),
                CYShareStat(appLocalized("share.card.stat.spots", locale: locale), spotsLeft),
                CYShareStat(appLocalized("share.card.stat.category", locale: locale), summary.categoryNames.first),
            ],
            silhouette: summary.hasValidCoordinates ? [CGPoint(x: 0.5, y: 0.5)] : [],
            artSeed: summary.name,
            artSymbol: ["figure.walk", "music.note", "camera", "leaf", "building.2", "moon.stars", "map"][abs(summary.id) % 7],
            brand: appLocalized("share.card.brand", locale: locale))
    }
    private var loadingState: some View {
        // k60-states P42: the detail skeleton (hero + lines) at the top instead of a centred spinner.
        CYSkeleton(variant: .detail, label: "activity.loading")
            .frame(maxHeight: .infinity, alignment: .top)
    }

    /// MP scene-play-activity-detail/index.wxml:10 + index.js:256: the gate is titled with the server `message`,
    /// else 来自俱乐部的活动，加入后查看; no second line.
    private func clubGate(_ message: String?) -> some View {
        ContentUnavailableView {
            Label {
                Group {
                    if let message = ActivityPresentation.nonempty(message) { Text(verbatim: message) }
                    else { Text("activity.clubRequired") }
                }
                .accessibilityIdentifier("activity.detail.clubGate")
            } icon: { Image(systemName: "lock") }
        } actions: {
            if let access { requiredClubAction(access) }
        }
    }

    @ViewBuilder private func requiredClubAction(_ renderedAccess: ActivityDetailAccess) -> some View {
        let renderedScope = gateScope
        let clubID: Int? = {
            if case .clubRequired(let value, _) = renderedAccess { return value }
            return nil
        }()
        if let clubID, clubID > 0 {
            ActivityStatePrimaryButton {
                guard gateIsVisible, requiredClubSelection == nil, requiredClubDestination != nil,
                      let selection = ActivityRequiredClubSelection(access: renderedAccess, currentAccess: access,
                          rendered: renderedScope, current: gateScope) else { return }
                requiredClubSelection = selection
            } label: {
                Label("activity.requiredClub.open", systemImage: "person.3")
                    .fixedSize(horizontal: false, vertical: true)
            }
                .disabled(requiredClubDestination == nil || renderedScope == nil || !gateIsVisible || requiredClubSelection != nil)
                .accessibilityIdentifier("activity.requiredClub.open")
                .accessibilityLabel(Text("activity.requiredClub.open"))
        }
        if (clubID ?? 0) <= 0 {
            // MP goGateClub: no clubId → the CTA is 返回活动列表 (close), not a dead line.
            Button { dismiss() } label: { Text("activity.cancelled.backToList") }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .accessibilityIdentifier("activity.requiredClub.back")
        } else if requiredClubDestination == nil || renderedScope == nil {
            Text("activity.requiredClub.unavailable").font(.footnote).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("activity.requiredClub.unavailable")
        }
    }
    /// MP scene-play-activity-detail (index.wxml:12-155) in order: hero card, cancellation, meta card (分类 / 集合点 /
    /// 已报名 / 主题路线), about, people, plays, tickets, reviews, then the in-flow action row (分享 + the main button).
    /// Sections sit `--cy-space-4` apart on the flat page; only the meta, ticket and comment blocks are cards.
    private func detailContent(_ detail: ActivityDetail) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                activityFullBleedHero(detail.summary)
                if detail.isCancelled {
                    // MP `.activity-cancelled`: danger hairline, danger-soft fill, `--cy-radius-lg`, `--cy-space-3` padding.
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        Text("activity.cancelled.title")
                            .cyText(.cardTitle, weight: .bold)
                            .foregroundStyle(CYColor.dangerText)
                        if let reason = detail.cancelReason {
                            Text("activity.cancelled.reason \(reason)")
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        // Contract (test_g2_pages_player): the subtitle keeps the footnote style, MP `--cy-type-caption`.
                        Text("activity.cancelled.subtitle").font(.footnote)
                            .foregroundStyle(CYDS.Tone.text2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CYDS.Space.x3)
                    .background(CYColor.dangerSoft, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                            .strokeBorder(CYColor.dangerText, lineWidth: vfActivityDetailRpx(1))
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("activity.detail.cancelled")
                }
                ActivityDetailMetaSection(
                    facts: ActivityDetailHeaderFacts(detail: detail),
                    onOpenLocation: directionsAction(detail),
                    mapPoint: Self.meetingPointMapPoint(detail.summary),
                    topicRoute: topicRouteDestination(detail)
                )
                .id(E1ActivityAnchor.overview.rawValue)
                // cloud-1205 page-motion: one ordered arrival in three groups, done about 0.4 s after the page shows:
                // the title (`cyHeroTitleRise` in the hero), these facts, then the action row. No haptic.
                .cyArrivalGroup(1, gate: arrivalGate)
                if let text = ActivityPresentation.nonempty(detail.summary.description) {
                    // MP `.activity-copy`: body size, secondary ink, normal leading, on the page (no card).
                    VFActivityDetailSection("activity.about") {
                        Text(verbatim: text)
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text2)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }
                }
                if detail.organizerShopName != nil || detail.people.host?.name != nil || !detail.people.participants.isEmpty {
                    VFActivityDetailSection {
                        ActivityPeopleSection(
                            people: detail.people,
                            onOpenProfile: profileAction(detail),
                            organizerShopName: detail.organizerShopName,
                            organizerShopLogo: detail.organizerShopLogo
                        )
                    }
                }
                if gateScope != nil, detail.summary.id == id, !detail.associatedPlays.isEmpty {
                    VFActivityDetailSection {
                        ActivityAssociatedPlaysSection(plays: detail.associatedPlays, templateDestination: associatedPlayDestination)
                    }
                }
                VFActivityDetailSection("activity.tickets") {
                    if detail.tickets.isEmpty {
                        // MP small `cy-empty` 暂无票种.
                        Text("activity.source.noTickets")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text3)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, CYDS.Space.x4)
                    }
                    // MP `.ticket`: each ticket is its own card (`--cy-space-3` padding, 2 rpx hairline, `--cy-radius-lg`,
                    // `--cy-color-bg-surface-subtle`), `--cy-space-2` apart.
                    ForEach(detail.tickets, id: \.id) { ticket in
                        ActivityTicketRow(ticket: ticket, startsExpanded: Self.onlySelectableTicketID(detail.tickets) == ticket.id)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(CYDS.Space.x3)
                            .background(CYColor.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                                    .strokeBorder(CYDS.Tone.hairline, lineWidth: vfActivityDetailRpx(2))
                            }
                    }
                }
                .id(E1ActivityAnchor.tickets.rawValue)
                VFActivityDetailSection {
                    ActivityReviewsSection(reviews: detail.reviews) {
                        if canReview(detail) {
                            // MP activity-review-head: 写评价 is a small secondary button beside the score.
                            Button { showsReview = true } label: {
                                Text("context.review.title")
                            }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                            .accessibilityIdentifier("activity.openReview")
                        }
                    } footer: {
                        Text("activity.reviewPointsNote")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("activity.detail.readOnly")
                    }
                }
                .id(E1ActivityAnchor.details.rawValue)
                if primaryAction != .signUp, !detail.isCancelled {
                    CYGroupedSectionCard {
                        InGameChannelRowButton(
                            scope: .activity(id: id),
                            titleKey: "ingame.channel.activity",
                            subtitleKey: "ingame.channel.activitySubtitle",
                            accessibilityID: "ingame.channel.activity.entry",
                            reloadTrigger: primaryAction
                        )
                    }
                }
                CYGroupedSectionCard {
                    Button {
                        withAnimation(CYMotion.resolve(CYMotion.smooth, reduceMotion: reduceMotion)) { showsMoreInfo.toggle() }
                    } label: {
                        HStack {
                            Text(showsMoreInfo ? "activity.more.hide" : "activity.more.show")
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                            Spacer(minLength: 0)
                            Image(systemName: showsMoreInfo ? "chevron.up" : "chevron.down")
                                .cyText(.caption, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text3)
                                .accessibilityHidden(true)
                        }
                        .frame(minHeight: CYSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("activity.more.toggle")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityValue(Text(showsMoreInfo ? "activity.more.expanded" : "activity.more.collapsed"))
                }
                if showsMoreInfo {
                    CYGroupedSectionCard {
                        moreInfoSections(detail)
                    }
                }
                if let hostCancelAccess {
                    ActivityHostCancelSection(detail: detail, access: hostCancelAccess) {
                        await load()
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                }
                // MP `.activity-action` (index.wxss:243-248): in the page flow after the last section (`--cy-space-5`
                // above), 分享 (secondary, min 112 rpx) beside the one main button, `--cy-space-2` apart.
                if showsFooter(detail) {
                    HStack(alignment: .center, spacing: CYDS.Space.x2) {
                        if footerCarriesShare(detail) {
                            Button { openShare() } label: {
                                Label("activity.tile.share", systemImage: "square.and.arrow.up")
                                    .labelStyle(.titleAndIcon)
                            }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                            .accessibilityLabel(Text("activity.share"))
                            .accessibilityIdentifier("activity.share")
                        }
                        registrationAction(detail)
                            .frame(maxWidth: .infinity)
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.top, CYDS.Space.x6 - CYDS.Space.x4)
                    .cyArrivalGroup(2, gate: arrivalGate)
                }
            }
            .padding(.top, CYDS.Space.x2)
            .padding(.bottom, CYDS.Space.x6)
        }
        .background(CYDS.Tone.bg)
        .cyTransparentEdgeNav()
        .refreshable { await loads.run { await load() } }
        .accessibilityIdentifier("activity.detail.content")
        .cyPushedChrome(domain: viewerDomain)
    }

    /// MP `.activity-hero` (scene-play-activity-detail/index.wxss:161-167): an inset card (`--cy-radius-lg`, min 360 rpx,
    /// `--cy-color-bg-surface-subtle` under the cover) with the activity scrim and the copy at the bottom-left
    /// (`--cy-space-4` padding, `--cy-space-1` gap): status badge, the name in `--cy-type-page-title` 700, the date line
    /// in `--cy-type-caption` at .86.
    private func activityFullBleedHero(_ summary: ActivitySummary) -> some View {
        let copy = CoreLoopCopy(locale: locale)
        return VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            if let state = E1ActivityState.of(start: summary.startDate, end: summary.endDate) {
                state.chip(copy)
                    .accessibilityIdentifier("activity.detail.state")
            }
            Text(verbatim: ActivityPresentation.nonempty(summary.name) ?? appLocalized("activity.untitled", locale: locale))
                .cyText(.pageTitle, weight: .bold)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("activity.detail.name")
                .cyHeroTitleRise()
            if let when = E1ActivityWhen.text(summary: summary, locale: locale, timeZone: shareTimeZone) {
                Text("activity.hero.when \(when)")
                    .cyText(.caption)
                    .opacity(0.86)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("activity.detail.when")
            } else {
                Text("activity.hero.whenTbd")
                    .cyText(.caption)
                    .opacity(0.86)
                    .accessibilityIdentifier("activity.detail.when")
            }
            if let draft = ActivityCalendarDraft.make(summary: summary) {
                ActivityAddToCalendarButton(draft: draft)
            }
        }
        .foregroundStyle(CYDS.Tone.onMedia)
        .padding(CYDS.Space.x4)
        .frame(maxWidth: .infinity, minHeight: vfActivityDetailRpx(360), alignment: .bottomLeading)
        .background {
            activityHeroArtwork(summary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                .cyMediaScrim(.bottom, extent: 0.75)
        }
        .background(CYColor.bgSurfaceSubtle)
        .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .padding(.horizontal, CYDS.Space.pageX)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func activityHeroArtwork(_ summary: ActivitySummary) -> some View {
        if let cover = QuestifyCardArtwork.safeURL(summary.imageURL) {
            E1CoverArt(seed: summary.name, symbol: "photo", imageURL: cover.absoluteString, debugLabel: false, symbolPoint: nil)
        } else if let fixtureCover {
            fixtureCover.resizable().scaledToFill().accessibilityHidden(true)
        } else {
            palette.bgSurfaceSubtle
        }
    }
    // MARK: native r2 city orientation (NativeR2Flags.cityOrientation)

    /// S2 event detail for a topic-linked (playable) activity. Same reads, sheets and gates as `detailContent`;
    /// the footer pill becomes one bottom-toolbar `.borderedProminent` button built from the same rules.
    private func cityEventDetail(_ detail: ActivityDetail) -> some View {
        CityOrientationEventDetailList(
            detail: detail,
            priceLine: pinnedSummary(detail),
            cta: cityEventCTAShown(detail) ? cityEventCTA(detail) : nil,
            onDirections: directionsAction(detail),
            onReview: canReview(detail) ? { showsReview = true } : nil,
            topicDestination: detail.summary.linkedTopicID.flatMap { topicID in topicDestination.map { AnyView($0(topicID)) } },
            people: AnyView(cityEventPeople(detail)),
            reviews: AnyView(ActivityReviewsSection(reviews: detail.reviews)),
            channel: (primaryAction != .signUp && !detail.isCancelled)
                ? AnyView(InGameChannelRowButton(scope: .activity(id: id), titleKey: "ingame.channel.activity",
                                                 subtitleKey: "ingame.channel.activitySubtitle",
                                                 accessibilityID: "ingame.channel.activity.entry", reloadTrigger: primaryAction))
                : nil
        ) {
            moreInfoSections(detail)
            if let hostCancelAccess {
                ActivityHostCancelSection(detail: detail, access: hostCancelAccess) {
                    await load()
                }
            }
        }
        .cyLayeredSheet(isPresented: $showsHostCancelFromFooter) {
            if let access = hostCancelAccess {
                ActivityHostCancelSheet(detail: detail, access: access) {
                    showsHostCancelFromFooter = false
                    await load()
                }
            }
        }
    }
    /// MP `goTopic` (index.wxml:37): only when the activity names a topic and the host can open topics.
    private func topicRouteDestination(_ detail: ActivityDetail) -> (() -> AnyView)? {
        guard let topicID = detail.summary.linkedTopicID, let topicDestination else { return nil }
        return { topicDestination(topicID) }
    }
    /// mp-home r3 continue: MP 主理人 / N 人已报名 / 关联玩法模板, mounted by the city list between 关于 and 票种.
    @ViewBuilder private func cityEventPeople(_ detail: ActivityDetail) -> some View {
        ActivityPeopleSection(people: detail.people, onOpenProfile: profileAction(detail),
                              organizerShopName: detail.organizerShopName, organizerShopLogo: detail.organizerShopLogo)
        if gateScope != nil, detail.summary.id == id {
            ActivityAssociatedPlaysSection(plays: detail.associatedPlays, templateDestination: associatedPlayDestination)
        }
    }
    /// `registrationAction` rules, in the same order: host cancel, blocked sign-up, sign-up (guest sign-in first),
    /// unavailable, then wallet / continue. The registration sheet keeps the paid gate it already has.
    private func cityEventCTAShown(_ detail: ActivityDetail) -> Bool {
        guard registrationEnabled else { return false }
        if primaryAction == .signUp, paidSignUpHidden(detail), !viewerIsHost(detail) { return false }
        return true
    }
    private func cityEventCTA(_ detail: ActivityDetail) -> CityOrientationEventCTA {
        if let access = hostCancelAccess, !detail.isCancelled,
           ActivityHostCancelRules.isHost(hostMemberID: detail.hostMemberID, accountID: access.accountID) {
            return CityOrientationEventCTA(titleKey: "nativeR2.city.event.hostCancel", identifier: "activity.hostCancel.footer",
                                           enabled: access.enabled, destructive: true) { showsHostCancelFromFooter = true }
        }
        if primaryAction == .signUp, let block = detail.signUpBlock(now: Date()) {
            return CityOrientationEventCTA(titleKey: block.titleKey, identifier: "activity.openRegistration.blocked", enabled: false) {}
        }
        if primaryAction == .signUp {
            return CityOrientationEventCTA(titleKey: primaryAction.titleKey, identifier: "activity.openRegistration", enabled: true) {
                if let guestSignIn { guestSignIn() }
                else if isMerchantViewer { signUpToast = "activity.signUp.merchantBlocked" }
                else { tileOpenedSheet = true; showsRegistration = true }
            }
        }
        if primaryAction == .unavailable {
            return CityOrientationEventCTA(titleKey: primaryAction.titleKey, identifier: "activity.primaryAction", enabled: false) {}
        }
        let action = primaryAction
        let walletAvailable = reader is AppSession
        let canPlay = action == .continueExploring && playReaderForActivity != nil
        return CityOrientationEventCTA(titleKey: action.titleKey, identifier: "activity.primaryAction",
                                       enabled: !(action == .cancelled || (!walletAvailable && !canPlay))) {
            if canPlay { showsPlay = true }
            else if action != .cancelled, walletAvailable { showsTicketWallet = true }
        }
    }
    /// Secondary sections behind the "More info" disclosure.
    @ViewBuilder private func moreInfoSections(_ detail: ActivityDetail) -> some View {
        // Meta rows and 关联玩法模板 are in the first fold (mp-home r3).
        // Only this successful, current allowed response supplies these rows.
        // A scope/reader/activity/reread invalidation immediately removes them.
        if let playReaderForActivity {
            Section {
                NavigationLink { PlaySessionView(reader:playReaderForActivity(id)) } label: {
                    Label("play.openSession", systemImage: "figure.walk")
                }.accessibilityIdentifier("activity.openPlay")
            }
        }
        if let topicID = detail.summary.linkedTopicID, topicID > 0,
           let session = reader as? AppSession,
           let card = session.characterCardReadback(topicID: topicID, activityID: id, scope: .activity(id)) {
            Section {
                NavigationLink { CharacterCardReadbackView(session: session, model: card) } label: {
                    Label("play.character.card", systemImage: "person.text.rectangle")
                }.accessibilityIdentifier("activity.openCharacterCard")
            }
        }
        if let topicID = detail.summary.linkedTopicID, topicID > 0,
           let provider = reader as? OrientScoreEntryProviding,
           let rounds = provider.orientScoreRoundsLoader(topicID: topicID, activityID: id) {
            OrientScoreEntryLink(rounds: rounds, session: reader as? AppSession)
        }
        if let session = reader as? AppSession, session.playExperience(for: .activity(id)) != nil {
            Section {
                NavigationLink { SessionPlayRuntimeView(session: session, destination: .journey(.activity(id))) } label: {
                    Label("playx.title", systemImage: "figure.walk.circle")
                }.accessibilityIdentifier("activity.openPlayExperience")
                NavigationLink { SessionPlayRuntimeView(session: session, destination: .director(id)) } label: {
                    Label("playx.director.title", systemImage: "person.3.sequence")
                }.accessibilityIdentifier("activity.openPlayDirector")
            }
        }
    }
    private func profileAction(_ detail: ActivityDetail) -> ((Int) -> Void)? {
        guard detail.summary.id == id, let peopleProfile, let snapshotID = loadedPeopleSnapshotID,
              loadedProfileIdentity == peopleProfile.reader.identity,
              peopleProfile.reader.identity.accountID != nil else { return nil }
        let identity = peopleProfile.reader.identity
        return { memberID in
            guard identity == peopleProfile.reader.identity,
                  loadedProfileIdentity == identity, loadedPeopleSnapshotID == snapshotID else { return }
            profileSelection = ActivityPersonProfileSelection(activityID: id, memberID: memberID,
                                                              people: detail.people, identity: identity, snapshotID: snapshotID)
        }
    }
    /// G8-pages: MP scene-play-activity-detail/index.wxml:108 always shows 写评价 in the review head; the composer
    /// says 未参与本次活动的评价不计首评积分 and the server decides eligibility (no start-date gate on the MP).
    private func canReview(_ detail: ActivityDetail) -> Bool { true }
    /// Directions only when the activity has a valid coordinate; otherwise the tile is hidden.
    static func meetingPointMapPoint(_ summary: ActivitySummary) -> HomeTodayMeetingPoint? {
        guard summary.hasValidCoordinates, let latitude = summary.latitude, let longitude = summary.longitude else { return nil }
        return HomeTodayMeetingPoint(latitude: latitude, longitude: longitude)
    }
    /// MP `onlyTicket` (scene-play-activity-detail/index.js:322): the one ticket still on sale and inside its window.
    static func onlySelectableTicketID(_ tickets: [ActivityTicket]) -> Int? {
        let selectable = tickets.filter { ticket in
            !ticket.isSoldOut && TicketWindowRule.state(for: ticket) == .available
        }
        return selectable.count == 1 ? selectable[0].id : nil
    }
    private func directionsAction(_ detail: ActivityDetail) -> (() -> Void)? {
        guard detail.summary.hasValidCoordinates, let latitude = detail.summary.latitude, let longitude = detail.summary.longitude else { return nil }
        let name = detail.summary.name
        return {
            let item = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude)))
            item.name = name
            item.openInMaps()
        }
    }
    private var primaryAction: ActivityPrimaryAction {
        if let access, case .allowed(let detail) = access { return detail.primaryAction(now: Date()) }
        return .signUp
    }
    /// The pill and the first tile share one action: sign up opens the registration sheet, a registered viewer opens the wallet, cancelled does nothing.
    private var signUpBlocked: Bool {
        if let access, case .allowed(let detail) = access {
            if paidSignUpHidden(detail) { return true }
            return detail.signUpBlock(now: Date()) != nil
        }
        return false
    }
    /// Owner 2026-12-01 (v1 without IAP): with payment closed, an activity with no free ticket shows no sign-up CTA.
    /// The host footer (cancel) is not a purchase and stays.
    private func paidSignUpHidden(_ detail: ActivityDetail) -> Bool {
        let prices: [Decimal?] = detail.tickets.map { $0.price }
        return ReleaseCommerce.hidesPaidSignUp(ticketPrices: prices, minimumAmount: detail.summary.minimumAmount,
                                               paymentOpen: ReleaseMoneyWriteSwitch.paymentEnabled)
    }
    private func viewerIsHost(_ detail: ActivityDetail) -> Bool {
        let hostID: Int? = hostCancelAccess?.accountID ?? viewerAccountID
        return ActivityHostCancelRules.isHost(hostMemberID: detail.hostMemberID, accountID: hostID)
    }
    private var primaryActionEnabled: Bool {
        if primaryAction == .unavailable || primaryAction == .cancelled { return false }
        return (primaryAction == .signUp && !signUpBlocked) || (primaryAction != .signUp && reader is AppSession)
    }
    private func performPrimaryAction() {
        if primaryAction == .unavailable || primaryAction == .cancelled { return }
        if primaryAction == .signUp {
            guard !signUpBlocked else { return }
            if let guestSignIn { guestSignIn(); return }
            if isMerchantViewer { signUpToast = "activity.signUp.merchantBlocked"; return }
            tileOpenedSheet = true; showsRegistration = true
        } else if primaryAction == .continueExploring, playReaderForActivity != nil { showsPlay = true }
        else if reader is AppSession { showsTicketWallet = true }
    }
    /// "From ¥58 · 24 going"; an unknown price or count is an em dash, never 0.
    /// Known parts only: price and attendee count joined by a dot. Nil (line hidden) when neither is known.
    /// `includeGoing: false` when the going stack right under the line already shows the count (no duplicate "24 going").
    private func pinnedSummary(_ detail: ActivityDetail, includeGoing: Bool = true) -> Text? {
        let amount = detail.summary.minimumAmount
        var parts: [Text] = []
        if let amount, amount == 0 { parts.append(Text(verbatim: appLocalized("activity.price.free", locale: locale))) }
        else if let amount, amount > 0 { let yuan = LocaleDisplay.money(amount, locale: locale)  // owner decision 9: ¥12.50
            parts.append(Text("activity.pinned.price \(yuan)")) }
        if includeGoing, let count = ActivityDetailHeaderFacts(detail: detail).registrationCount { parts.append(Text("activity.pinned.going \(count)")) }
        guard var line = parts.first else { return nil }
        for part in parts.dropFirst() { line = line + Text(verbatim: " · ") + part }
        return line
    }
    /// mp-home r3 (19:50 sweep, OWNER RULE 2 no dead controls): the MP `actionFor` 「—」 state is not a button, so with no
    /// host footer the bar is hidden instead of showing an empty disabled pill.
    private func showsFooter(_ detail: ActivityDetail) -> Bool {
        guard registrationEnabled else { return false }
        if primaryAction == .signUp, paidSignUpHidden(detail), !viewerIsHost(detail) { return false }
        guard primaryAction == .unavailable else { return true }
        let hostID: Int? = hostCancelAccess?.accountID ?? viewerAccountID
        return !detail.isCancelled && ActivityHostCancelRules.isHost(hostMemberID: detail.hostMemberID, accountID: hostID)
    }
    private func registrationAction(_ detail: ActivityDetail) -> some View {
        // mp-home r3 (MP scene-play-activity-detail index.wxml:147-153): the main button of the action row (分享 sits
        // beside it). The host's 取消活动并退款 is the MP `variant="danger"` button. Price lives on 票种 and the going
        // count on 已报名 + the people section, so neither repeats here.
        VStack(spacing: 8) {
            if let access = hostCancelAccess, !detail.isCancelled,
               ActivityHostCancelRules.isHost(hostMemberID: detail.hostMemberID, accountID: access.accountID) {
                // R7-PC-C1-4 (r1 PC-C-1-5): MP host footer is 取消活动并退款, not 立即报名.
                Button(role: .destructive) { showsHostCancelFromFooter = true } label: {
                    Text(verbatim: appLocalized("activity.hostCancel.title", locale: locale))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.destructive))
                .disabled(!access.enabled)
                .accessibilityIdentifier("activity.hostCancel.footer")
                // v3 §7 tier 2: MP activity-form--danger (reason + 确认取消并退款) on the layered sheet.
                .cyLayeredSheet(isPresented: $showsHostCancelFromFooter) {
                    ActivityHostCancelSheet(detail: detail, access: access) {
                        showsHostCancelFromFooter = false
                        await load()
                    }
                }
            } else if hostCancelAccess == nil, !detail.isCancelled,
                      ActivityHostCancelRules.isHost(hostMemberID: detail.hostMemberID, accountID: viewerAccountID) {
                // R9-PC-C1-2: MP host footer (scene-play-activity-detail/index.wxml:149-151, `isOwner` index.js:338) is
                // 取消活动并退款, never 立即报名. The refund write is money (TEST-only), so in Release it is shown disabled.
                VStack(spacing: CYSpacing.xxs) {
                    Button(role: .destructive) {} label: {
                        Text(verbatim: appLocalized("activity.hostCancel.title", locale: locale))
                            .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                    }
                    .buttonStyle(.cy(.destructive))
                    .disabled(true)
                    .accessibilityIdentifier("activity.hostCancel.footer.unavailable")
                    Text("activity.hostCancel.refundUnavailable")
                        .cyText(.meta)
                        .foregroundStyle(.secondary)
                }
            } else {
                // v3 §5: the footer's one white primary; its title, action and state follow `primaryAction`.
                let pill = footerPill(detail)
                CYPillButton(LocalizedStringKey(pill.titleKey), action: pill.action)
                    .disabled(pill.isDisabled)
                    .accessibilityIdentifier(pill.identifier)
                    .accessibilityLabel(Text(LocalizedStringKey(pill.titleKey)))
            }
        }
    }
    /// The footer pill per `primaryAction` (one call site keeps one white primary on the page).
    private func footerPill(_ detail: ActivityDetail) -> ActivityFooterPill {
        if primaryAction == .signUp, let block = detail.signUpBlock(now: Date()) {
            // PC-C-1-3: nothing can be bought; the pill is disabled and names the reason (MP noTicketText).
            return ActivityFooterPill(titleKey: block.titleKey, isDisabled: true,
                                      identifier: "activity.openRegistration.blocked", action: {})
        }
        if primaryAction == .signUp {
            return ActivityFooterPill(titleKey: primaryAction.titleKey, isDisabled: false,
                                      identifier: "activity.openRegistration") {
                if let guestSignIn { guestSignIn() }
                // MP scene-play-activity-detail/index.js:400-401: a merchant account (userType 2) cannot register;
                // the backend also refuses merchants on club activities (ClubWaitlistServiceImpl:44).
                else if isMerchantViewer { signUpToast = "activity.signUp.merchantBlocked" }
                else { showsRegistration = true }
            }
        }
        if primaryAction == .unavailable {
            return ActivityFooterPill(titleKey: primaryAction.titleKey, isDisabled: true,
                                      identifier: "activity.primaryAction", action: {})
        }
        // A registered or cancelled activity never reopens the registration sheet.
        let action = primaryAction
        let walletAvailable = reader is AppSession
        let canPlay = action == .continueExploring && playReaderForActivity != nil
        return ActivityFooterPill(titleKey: action.titleKey,
                                  isDisabled: action == .cancelled || (!walletAvailable && !canPlay),
                                  identifier: "activity.primaryAction") {
            if canPlay { showsPlay = true }
            else if action != .cancelled, walletAvailable { showsTicketWallet = true }
        }
    }
    /// fix-1128b-social #27: the editor's server-acknowledged save re-reads this activity.
    private func reloadAfterEdit(_ note: Notification) {
        guard (note.userInfo?["id"] as? Int) == id else { return }
        loads.start { await load() }
    }
    @MainActor private func load() async {
        generation += 1
        let operation=generation
        let capturedActivityID = id
        let capturedReaderID = ObjectIdentifier(reader), capturedReaderIdentity = reader.activityPresentationIdentity
        latestGateReaderID = capturedReaderID; latestGateActivityID = capturedActivityID
        gateReadID = nil; gateActivityID = nil; gateReaderID = nil; gateReaderIdentity = nil; requiredClubSelection = nil
        let profileIdentity = peopleProfile?.reader.identity
        phase = .loading;loadedProfileIdentity=nil
        profileSelection=nil;loadedPeopleSnapshotID=nil
        defer { if generation == operation, phase.isLoading { phase = .idle } }
        do {
            let result=try await reader.activityDetail(id:id)
            try Task.checkCancellation()
            if generation == operation, profileIdentity == peopleProfile?.reader.identity,
               latestGateReaderID == capturedReaderID, latestGateActivityID == capturedActivityID,
               capturedReaderIdentity == reader.activityPresentationIdentity {
                phase = .loaded(result); loadedProfileIdentity=profileIdentity; loadedPeopleSnapshotID=UUID()
                gateActivityID = capturedActivityID; gateReaderID = capturedReaderID
                gateReaderIdentity = capturedReaderIdentity; gateReadID = UUID()
                if guestSignIn == nil, opensRegistrationOnLoad, !openedRegistrationOnLoad, registrationEnabled, primaryAction == .signUp, !signUpBlocked, !isMerchantViewer {
                    openedRegistrationOnLoad = true; showsRegistration = true
                }
            }
        }
        catch is CancellationError { }
        catch let error as ActivityDetailFailure where error == .notFound {
            if generation == operation, !Task.isCancelled { phase = .failed(.missing, retry: nil) }
        }
        catch {
            if generation == operation, !Task.isCancelled {
                phase = .failed(ActivityDetailPageModel.readFailedBecauseSignedOut(error) ? .signIn : .other, retry: nil)
            }
        }
    }
}

/// MP-aligned activity facts: compact horizontal fact strip directly below the hero + standalone rounded map card + optional topic link.
@MainActor private struct ActivityDetailMetaSection: View {
    let facts: ActivityDetailHeaderFacts
    /// MP `openLocation`: tapping the meeting-point chip or map card opens Maps when the activity has coordinates.
    var onOpenLocation: (() -> Void)? = nil
    /// Standalone rounded map card with floating meeting-point label & navigate tap.
    var mapPoint: HomeTodayMeetingPoint? = nil
    /// MP 主题路线 row (`goTopic`): the topic page, or nil when the activity has no topic.
    var topicRoute: (() -> AnyView)? = nil
    private var mapPlace: String? {
        if case .named(let place) = facts.meetingPoint { return place }
        return nil
    }

    /// MP `.activity-meta` (index.wxss:174-179): key / value rows in one `--cy-color-bg-surface-subtle` card
    /// (`--cy-radius-lg`) — 分类, 集合点, 已报名, 主题路线 — each `--cy-space-3` padded over a 1 rpx hairline.
    /// The static map snippet follows the card when there are coordinates.
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            VStack(alignment: .leading, spacing: 0) {
                // MP shows 分类 on every activity, `—` when the category is unknown.
                metaRow("activityParity.header.category") {
                    Text(verbatim: facts.categoryText ?? "—")
                        .foregroundStyle(CYDS.Tone.text)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("activity.detail.category")
                meetingPointRow
                metaRow("activityParity.header.registered") {
                    let count = facts.registrationCount ?? 0
                    Text("activityParity.header.registeredCount \(count)")
                        .monospacedDigit()
                        .foregroundStyle(CYDS.Tone.text)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("activity.detail.registeredCount")
                if let topicRoute {
                    NavigationLink { topicRoute() } label: {
                        metaRow("activity.viewTopic") {
                            HStack(spacing: CYDS.Space.x1) {
                                Text("activity.topicRoute.view")
                                Image(systemName: "chevron.right")
                                    .cyText(.caption, weight: .semibold)
                                    .accessibilityHidden(true)
                            }
                            .foregroundStyle(CYDS.Tone.text)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("activity.openTopic")
                }
            }
            .background(CYColor.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .padding(.horizontal, CYDS.Space.pageX)

            if let mapPoint {
                standaloneMapCard(mapPoint)
                    .padding(.horizontal, CYDS.Space.pageX)
            }
        }
    }

    /// MP `activity-row`: the key in secondary ink on the left, the value in primary ink on the right, `--cy-space-3`
    /// padding and a 1 rpx `--cy-color-border-subtle` rule under it; wraps rather than truncates.
    private func metaRow<Value: View>(_ key: LocalizedStringKey, @ViewBuilder value: () -> Value) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x3) {
            Text(key)
                .foregroundStyle(CYDS.Tone.text2)
            Spacer(minLength: CYDS.Space.x3)
            value()
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cyText(.body)
        .padding(CYDS.Space.x3)
        .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CYDS.Tone.hairline)
                .frame(height: vfActivityDetailRpx(1))
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }

    /// MP 集合点 row: tappable (`openLocation`, 导航到集合点) only when the activity has coordinates.
    @ViewBuilder private var meetingPointRow: some View {
        if let onOpenLocation {
            Button(action: onOpenLocation) {
                metaRow("activityParity.header.meetingPoint") {
                    // MP `.activity-row__link`: primary ink, underlined.
                    meetingPointValue
                        .underline()
                        .foregroundStyle(CYDS.Tone.text)
                }
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("activity.meetingPoint.openMaps"))
            .accessibilityIdentifier("activity.detail.meetingPoint")
        } else {
            metaRow("activityParity.header.meetingPoint") {
                meetingPointValue
                    .foregroundStyle(CYDS.Tone.text)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("activity.detail.meetingPoint")
        }
    }

    private func standaloneMapCard(_ point: HomeTodayMeetingPoint) -> some View {
        ZStack(alignment: .bottom) {
            HomeTodayMeetingPointMap(point: point, place: mapPlace)
                .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            HStack(spacing: CYDS.Space.x2) {
                Image(systemName: "mappin.and.ellipse")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityHidden(true)
                meetingPointValue
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                Spacer(minLength: CYDS.Space.x2)
                Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.link)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CYDS.Space.x3)
            .padding(.vertical, CYDS.Space.x2)
            .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            .padding(CYDS.Space.x2)
            .allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .accessibilityIdentifier("activity.detail.meetingPointMap")
    }

    @ViewBuilder private var meetingPointValue: some View {
        switch facts.meetingPoint {
        case .named(let place): Text(verbatim: place)
        case .mapOnly: Text("activityParity.header.meetingPointOnMap")
        case .unconfirmed: Text("activityParity.header.meetingPointUnconfirmed")
        }
    }
}

/// VoiceOver value for the embedded location map: venue name plus the address lines that add information.
/// One footer pill: title key, state and action (`ActivityDetailView.footerPill`).
private struct ActivityFooterPill {
    let titleKey: String
    let isDisabled: Bool
    let identifier: String
    let action: () -> Void
}

/// v3 §5: a state screen's (sign-in, club gate) own white primary — each state is its own screen.
private struct ActivityStatePrimaryButton<ButtonLabel: View>: View {
    let action: () -> Void
    @ViewBuilder let label: () -> ButtonLabel

    var body: some View {
        Button(action: action, label: label)
            .buttonStyle(.cy(.primary, fullWidth: false))
    }
}

enum ActivityLocationAccessibility {
    static func value(name: String, addressName: String?, address: String?) -> String {
        var parts: [String] = []
        for raw in [name, addressName, address] {
            let text = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty, !parts.contains(text) { parts.append(text) }
        }
        return parts.joined(separator: ", ")
    }
}

extension ActivityDetailContentView {
    /// R7-PC-B1-13: the first ticket whose trimmed name equals the topic-page pick (MP index.js:629-639 matches by name).
    static func ticketID(named name: String?, in detail: ActivityDetail) -> Int? {
        let wanted = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !wanted.isEmpty else { return nil }
        return detail.tickets.first { $0.name.trimmingCharacters(in: .whitespacesAndNewlines) == wanted }?.id
    }
}

/// MP rpx → pt (rpx × screen width / 750) for the few `scene-play-activity-detail` literals no token covers.
fileprivate func vfActivityDetailRpx(_ value: CGFloat) -> CGFloat { value * UIScreen.main.bounds.width / 750 }

/// MP `.activity-section` (index.wxss:172-173): an optional `--cy-type-section-title` 700 heading in primary ink,
/// `--cy-space-2` above the content, on the flat page inside the `--cy-page-x` gutter (no card of its own).
private struct VFActivityDetailSection<Content: View>: View {
    private let title: LocalizedStringKey?
    private let content: Content

    init(_ title: LocalizedStringKey? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            if let title {
                Text(title)
                    .cyText(.sectionTitle, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CYDS.Space.pageX)
    }
}
