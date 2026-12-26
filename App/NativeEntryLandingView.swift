import CheinRoute
import SwiftUI

/// No tracking provider is approved in the current app. Never simulate successful cleanup.
@MainActor final class DormantComplianceRoamEffects: ComplianceRoamEffects {
    func stopTracking() async throws { throw ComplianceFailure.unavailable }
    func clearMapPrivacy() async throws { throw ComplianceFailure.unavailable }
    func invalidateMapPrivacyCaches() {}
}

@MainActor struct SessionDoorInviterView: View {
    @ObservedObject var session: AppSession
    var body: some View {
        Group {
            if let queue = session.doorReferralQueue {
                DoorInviterSheet(session: session.doorReferralSession, queue: queue, enabled: true)
            } else { RouteUnavailableState(identifier: "door.disabled", title: Text("door.disabled")) }
        }.id(session.sessionRevision)
    }
}

/// A guest opening a team invitation: the state view's one white primary is 登录.
@MainActor private struct NativeEntryTeamSignInPrompt: View {
    let onSignIn: () -> Void
    var body: some View {
        ContentUnavailableView {
            Label { Text("nativeNav.team.signInDetail") } icon: { Image(systemName: "person.crop.circle.badge.questionmark") }
        } actions: {
            Button(action: onSignIn) { Text("team.signIn") }
                .buttonStyle(.cy(.primary, fullWidth: false)).controlSize(.large)
        }
    }
}

/// True from a linked page that brings its own way out.
struct NativeEntryPageLeaves: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// Lives outside account-keyed tabs so a guest invitation survives the existing login overlay.
@MainActor struct NativeEntryLandingView: View {
    let entry: NativeEntryPresentation
    @ObservedObject var session: AppSession
    let goHome: () -> Void
    @State private var destination: DoorDestination?
    @State private var failure: String?
    @State private var showsLogin = false
    /// S-1: the sign-in was asked through `PlayerJourneySignInBridge` by a page of this entry: always the player sign-in.
    @State private var bridgeLogin = false
    @StateObject private var dirtyTracker = DeepLinkDirtyTracker()
    @State private var showsDiscardModal = false
    /// The page of this entry has its own 取消 / back in every state: no ✕ beside it (QA-474).
    @State private var pageLeaves = false
    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var scheme
    private let discardPrompt = DeepLinkSceneDiscardPrompt()
    /// QA-312: sign-in from a linked page opens the player sign-in sheet over this entry; a signed-in player is not asked.
    private var entrySignIn: RootSignIn {
        let session = self.session
        return RootSignIn(presentsOverEntry: true) { resume in
            guard session.account == nil else { resume?(); return }
            showsLogin = true
        }
    }
    var body: some View {
        Group {
            NavigationStack {
                Group {
                    switch entry.intent {
                    case .routeError(let failure):
                        NativeRouteErrorView(failure: failure, goHome: { session.dismissNativeEntry(); goHome() })
                    case .badge(let parameters):
                        ObjectBadgeShowroomView(parameters: parameters, expectedScope: entry.id,
                            currentScope: { session.nativeEntry?.id ?? UUID() },
                            media: session.makeObjectCardImageLoader(),
                            glbHosts: session.playKitArtworkHosts)
                    case .teamInvitation(let route):
                        if session.account == nil {
                            NativeEntryTeamSignInPrompt { showsLogin = true }
                        } else {
                            SessionTeamDetailView(lookup: .invitation(route.code)).id(session.teamViewIdentity)
                        }
                    case .publicMerchant(.ownerMemberID(let owner)):
                        SessionMemberPage(memberID: owner.rawValue).id(session.sessionRevision)
                    case .publicMerchant(.legacyMerchantRowID(let row)):
                        ShopMemberPage(session: session, row: row, opened: openMember).id(session.sessionRevision)
                    case .miniProgramPage(let link) where Self.shopRow(link) != nil:
                        if let row = Self.shopRow(link) {
                            ShopMemberPage(session: session, row: row, opened: openMember).id(session.sessionRevision)
                        }
                    case .content(let target):
                        AuditedContentEntry(target: target, session: session, goHome: goHome)
                    case .miniProgramPage(let link):
                        MPParityPageEntry(link: link, session: session, goHome: goHome)
                            // QA-312: the pages' shared sign-in gate (CYSignInRequiredState, 消息 登录后查看消息) offers 登录:
                            // the normal sign-in sheet over this entry; once signed in the page rebuilds for the account.
                            .environment(\.rootSignIn, entrySignIn)
                    case .merchantInvitation(let route):
                        MerchantOperatorInvitationLandingView(invitation: route.invitation,
                            reader: session.merchantEngagementReader, journal: session.merchantBusinessJournal,
                            exportRecovery: session.merchantExportRecovery, requestSignIn: { showsLogin = true })
                            .id(session.sessionRevision)
                    case .door:
                        doorDestination
                            .task(id: session.doorReferralSession) {
                                guard session.doorReferralSession.restored else { return }
                                guard let model = session.doorEntryCoordinator else { destination = .home; failure = "door.disabled"; return }
                                // MP scan-entry is a login-gated write (`loginReason: 'play'`): a guest signs in first, then the code resends.
                                if session.account == nil, DoorParsing.scene(doorScene) != nil { destination = .home; failure = "door.signInDetail"; return }
                                // AppSession received this intent once. Never re-capture/refire after account changes.
                                await model.resolve()
                                guard !Task.isCancelled else { return }
                                if let resolved = model.destination, let request = NativeSessionLinkPage.request(resolved) {
                                    // QA-553: the scan itself is recorded by now; the door opens the same native page as a
                                    // link to it. Closing the entry closes this sheet (its hosts watch `nativeEntry`).
                                    session.dismissNativeEntry()
                                    QuestAppIntentInbox.shared.post(request)
                                    return
                                }
                                destination = model.destination; failure = model.failure
                            }
                    }
                }
                .onPreferenceChange(NativeEntryPageLeaves.self) { pageLeaves = $0 }
                .toolbar {
                    if !pageLeaves { ToolbarItem(placement: .cancellationAction) {
                        Button {
                            switch DeepLinkSceneExitPolicy.evaluate(isDirty: dirtyTracker.isDirty) {
                            case .closeImmediately:
                                session.dismissNativeEntry()
                                // r17-L05 ④: a shared route / QR link has no page behind it; closing lands on the home tab
                                // (MP topic `goBack` → `switchTab` home), not on whichever tab happened to be underneath.
                                if Self.closesToHome(entry.intent) { goHome() }
                            case .confirmDiscard:
                                showsDiscardModal = true
                            }
                        } label: {
                            Image(systemName: "xmark").accessibilityLabel(Text("door.close"))
                        }
                        .accessibilityIdentifier("nativeEntry.close")
                        // The page below may set a light domain tint (merchant, topic editor); the label then drew white on
                        // the light glass pill and vanished (combined-r5 verify: 核销记录, 发布活动 links).
                        .tint(.primary)
                    } }
                }
                .cySheet(isPresented: $showsLogin, onDismiss: { bridgeLogin = false }) {
                    if bridgeLogin { LoginView(intent: .player) }
                    else if case .teamInvitation = entry.intent { LoginView(intent: .player) }
                    else if case .door = entry.intent { LoginView(intent: .player) }
                    // QA-312: a linked page's 登录 is the player sign-in.
                    else if case .miniProgramPage = entry.intent { LoginView(intent: .player) }
                    else { LoginView(intent: .merchant) }
                }
            }
        }
        .cyRevolutConfirmModal(
            isPresented: $showsDiscardModal,
            title: MemberPopupCopy.text(discardPrompt.title, "Discard current changes?", locale: locale),
            message: MemberPopupCopy.text(discardPrompt.message, "Unsaved edits will be lost if you close.", locale: locale),
            primaryTitle: MemberPopupCopy.text(discardPrompt.confirmTitle, "Discard & close", locale: locale),
            secondaryTitle: MemberPopupCopy.text(discardPrompt.cancelTitle, "Keep editing", locale: locale),
            onPrimary: {
                showsDiscardModal = false
                dirtyTracker.isDirty = false
                session.dismissNativeEntry()
            },
            onSecondary: {
                showsDiscardModal = false
            }
        )
        .environment(\.deepLinkDirtyTracker, dirtyTracker)
        .environment(\.memberPopupActions, session.memberPopupActions())
        .environment(\.popupCloseActions, session.popupCloseActions())
        .interactiveDismissDisabled(dirtyTracker.isDirty)
        // S-1: while this entry is up it takes the pages' sign-in requests (the shell's root host cannot present over
        // it). A sheet of the page closes first; the entry and its page stay and rebuild for the new account.
        .onAppear { PlayerJourneySignInBridge.shared.entryHost = entry.id }
        .onChange(of: PlayerJourneySignInBridge.shared.pending) { _, now in
            let bridge = PlayerJourneySignInBridge.shared
            guard now, bridge.entryHost == entry.id else { return }
            bridge.pending = false
            guard !showsLogin, !bridge.overCover else { return }
            let session = self.session
            let locale = self.locale
            let scheme = self.scheme
            PlayerJourneySignInPresenter.closeSheets(keeping: 1) { cover in
                if let cover {
                    // A cover inside this entry stays: the sign-in opens over it.
                    PlayerJourneySignInPresenter.present(over: cover, bridge: bridge, session: session, locale: locale, scheme: scheme)
                } else {
                    bridgeLogin = true
                    showsLogin = true
                }
            }
        }
        .onDisappear {
            dirtyTracker.isDirty = false
            session.doorEntryCoordinator?.cancel()
            if PlayerJourneySignInBridge.shared.entryHost == entry.id { PlayerJourneySignInBridge.shared.entryHost = nil }
        }
    }
    static func closesToHome(_ intent: NativeEntryIntent) -> Bool {
        if case .miniProgramPage(let link) = intent {
            return link.page == "pages/topic/index/index" || link.page == "pages/activity/detail/index"
                || (link.page == "subpackageJourney/pages/settle/index" && link.query["pub"] == "1")
        }
        return false
    }

    /// QA-554: the shop's member is known: the entry closes and the native member page opens in the shell.
    private func openMember(_ id: Int) {
        session.dismissNativeEntry()
        QuestAppIntentInbox.shared.post(CheinOpenRequest(page: "member-profile", params: ["id": String(id)]))
    }
    /// The shop number of a `pages/merchant/profile/index?id=` link; nil for any other link or a form the page refuses.
    static func shopRow(_ link: MiniProgramPageLink) -> PublicMerchantRowID? {
        guard link.page == "pages/merchant/profile/index", link.query["poiId"] == nil else { return nil }
        return NativeSessionLinkPage.canonicalID(link.query["id"]).flatMap(PublicMerchantRowID.init)
    }

    private var doorScene: String? {
        if case .door(let door) = entry.intent { return door.scene }
        return nil
    }
    @ViewBuilder private var doorDestination: some View {
        switch destination {
        case .home:
            ContentUnavailableView {
                Image(systemName: "house").accessibilityHidden(true)
            } description: {
                if let failure {
                    if ["door.disabled", "door.unavailable", "door.signInDetail"].contains(failure) { Text(LocalizedStringKey(failure)) }
                    else { Text(verbatim: failure) }
                }
            } actions: {
                // v3 §5: one white primary — 登录 when signing in is the way on, otherwise 首页.
                let signsIn = failure == "door.signInDetail"
                if signsIn {
                    Button { showsLogin = true } label: { Text("door.signIn") }
                        .buttonStyle(.cy(.primary, fullWidth: false)).controlSize(.large)
                }
                Button { session.dismissNativeEntry(); goHome() } label: { Text("homeFeed.title") }
                    .buttonStyle(.cy(signsIn ? CYButtonVariant.secondary : .primary, fullWidth: false)).controlSize(.large)
            }
        // A play or a theme opens its native page (`NativeSessionLinkPage.request`), never inside this sheet.
        case .activityPlay, .topicSelfPlay, .topicDetail, nil:
            CYSkeleton(variant: .detail, label: "door.resolving").frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }
}


/// Topic keeps the home-feed topic screen. Every other classified kind opens the mini-program page for that id.
@MainActor private struct AuditedContentEntry: View {
    let target: NativeContentTarget
    @ObservedObject var session: AppSession
    let goHome: () -> Void
    var body: some View {
        if target.kind == .topic {
            SessionTopicDetailView(id: target.id, session: session)
        } else if let route = MPParityRoute(miniProgramPath: target.inboundPage, query: target.inboundQuery) {
            MPParityDestination(route: route)
                .environmentObject(session)
                .modifier(MPParityPassEnvironment(session: session))
        } else {
            NativeRouteErrorView(failure: .unsupported, goHome: { session.dismissNativeEntry(); goHome() })
        }
    }
}

@MainActor struct SessionMerchantMarketingDestination: View {
    @ObservedObject var session: AppSession
    let destination: MerchantInsightDestination
    var body: some View {
        Group {
            switch destination {
            case .topicCooperation: CooperationFlowWorkbench(reader: session.cooperationFlowReader)
            case .decoration: MerchantOperationsDocumentView(reader: session.merchantOperationsReader, destination: .decor, imageHost: session.retainedMerchantImages)
            case .content: ProjectEditView(coordinator: session.projectEditor(product: .city), sessionRevision: session.sessionRevision, publisherClient: session.publisherLifecycleContext?.client, publisherHost: { AnyView(SessionPublisherLifecycleView(session: session, resource: $0)) }).id(session.projectEditorContextID)
            case .recommendation(let route):
                if session.merchantOperationsReader.isAuthenticated, session.merchantOperationsReader.scope == route.origin.readerScope {
                    switch route.kind {
                    case .topic:
                        MerchantContentDocumentView(service: session.merchantContentService, query: .recruiting,
                            focusedTopicID: route.targetID, focusedMerchantID: route.origin.merchantID)
                    case .partner:
                        if let owner = PublicMerchantOwnerID(route.targetID) {
                            let home = session.publicMerchantHomeContext
                            let reader = CoopRelationMerchantReader(base: home.reader, owner: owner, isCurrent: {
                                session.merchantOperationsReader.isAuthenticated && session.merchantOperationsReader.scope == route.origin.readerScope
                            })
                            PublicMerchantHomeView(target: .ownerMemberID(owner), context: .init(reader: reader, image: home.image))
                        } else { Text("merchantMarketing.unavailable") }
                    }
                } else { Text("merchantMarketing.stale") }
            case .cooperationCenter(let origin):
                if session.merchantOperationsReader.isAuthenticated, session.merchantOperationsReader.scope == origin.readerScope {
                    MerchantContentDocumentView(service: session.merchantContentService, query: .recruiting,
                        focusedMerchantID: origin.merchantID)
                } else { Text("merchantMarketing.stale") }
            case .cooperationSettings(let origin):
                if session.merchantOperationsReader.isAuthenticated, session.merchantOperationsReader.scope == origin.readerScope {
                    MerchantOperationsDocumentView(reader: session.merchantOperationsReader, destination: .cooperation)
                } else { Text("merchantMarketing.stale") }
            }
        }.id(session.sessionRevision)
    }
}
