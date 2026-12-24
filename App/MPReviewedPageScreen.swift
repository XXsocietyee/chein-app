import CheinRoute
import SwiftUI

/// Opens a page-map path on the screen that already exists. A path with no composable screen keeps the
/// parity kit's unavailable state. Nothing here grants a read, a write, or a payment.
@MainActor struct MPReviewedPageScreen: View {
    let page: String
    let query: [String: String]
    @EnvironmentObject private var session: AppSession
    /// R9-PC-D4-1: same organizer-finance read as SessionWalletCommerceView; none on the merchant-themed page.
    private func incomeOrganizerFinance(merchant: Bool) -> WalletOrganizerFinanceAccess? {
        if merchant { return nil }
        let reader = session.cooperationFlowReader
        return WalletOrganizerFinanceAccess(reader: reader, allowsRead: { true }) {
            CoopFlowReadView(reader: reader, resource: .finance, title: "coopflow.finance")
        }
    }
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    /// mp-nav r3: pops this page when it was pushed (a link / notification landing on 首页, see `HomeLanding`).
    @Environment(\.dismiss) private var dismissPage
    /// Perks deep link: the TEST-only template executor (nil where merchant writes are closed).
    @Environment(\.coopFlowPreviewWrite) private var coopFlowWrite
    @Environment(\.rootSignIn) private var rootSignIn
    /// RNEAR-5 / RTEAMS-4: the signed-out team pages offer 登录. mp-states r3: it opens the sign-in sheet (see
    /// `entrySignIn`); only a host without that sheet still opens 我的.
    private var openSignIn: (() -> Void)? {
        if rootSignIn.isAvailable {
            let signIn = entrySignIn
            return { signIn() }
        }
        guard rootTabSwitch.isAvailable else { return nil }
        return { session.dismissNativeEntry(); rootTabSwitch(.mine) }
    }

    /// mp-states r3 (MP cy-empty no-permission · 登录): sign-in from a link page. The root sign-in sheet cannot open
    /// over the link's entry sheet, so the entry closes first and the sign-in sheet opens once it is gone; a page
    /// pushed on 首页 opens it at once and stays where it is. Pages inside read it from the environment.
    private var entrySignIn: RootSignIn {
        // QA-312: inside the link's entry sheet the sign-in sheet opens over it; the entry (and this page) stays.
        guard rootSignIn.isAvailable, !rootSignIn.presentsOverEntry else { return rootSignIn }
        let signIn = rootSignIn
        let session = session
        return RootSignIn { resume in
            guard session.nativeEntry != nil else { signIn(then: resume); return }
            session.dismissNativeEntry()
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 450_000_000)
                signIn(then: resume)
            }
        }
    }

    var body: some View {
        Group {
            // Lane G: merchant-center, merchant-onboarding and coop pages are hidden in Release; open player home.
            // QA-214: a guest is asked to sign in before any editor (publish, club create / edit / notify).
            if Self.showsGuestGate(page: page, signedIn: session.account != nil) {
                CYSignInRequiredState(identifier: "mp.deepLink.signIn")
            } else if PlayerLaunch.isClosedAIPage(page) {
                unavailable
            } else {
                if PlayerLaunch.isHidden(page: page) { playerHomeFallback } else { screen }
            }
        }
        .environment(\.rootSignIn, entrySignIn)
        .accessibilityIdentifier("mp.deepLink.screen")
    }

    /// Editor pages that write as the signed-in author; a guest never sees the form (QA-214). QA-312: the account's
    /// invoice pages join them, so the shared gate (with 登录) shows before any invoice read is built.
    static let guestSignInPages: Set<String> = [
        "pages/publish/fabu/index", "pages/publish/topicadd/topicadd", "pages/publish/simple/index",
        "pages/publish/activity/index", "pages/publish/templateadd/templateadd",
        "pages/club/create/index", "pages/club/edit/index", "pages/club/notify/index",
        "subpackageMember/invoice/index", "subpackageMember/invoice-detail/index", "subpackageMember/invoice-apply/index",
        "subpackageMember/invoice-titles/index", "subpackageMember/invoice-title-edit/index"
    ]

    /// QA-312: true when a signed-out player sees the shared sign-in gate instead of the page.
    static func showsGuestGate(page: String, signedIn: Bool) -> Bool { !signedIn && guestSignInPages.contains(page) }

    /// Lane G fallback for a hidden page: the same handoff as `pages/index/index`.
    @ViewBuilder private var playerHomeFallback: some View {
        if rootTabSwitch.isAvailable {
            MPTabHandoff { session.dismissNativeEntry(); rootTabSwitch(.home) }
        } else {
            SessionHomeFeedView().environmentObject(session)
        }
    }

    @ViewBuilder private var screen: some View {
        switch page {
        case "pages/index/index", "pages/template/index", "pages/templatedetail2/templatedetail2",
            "pages/templatedetail/topic-preview/index", "pages/templatedetail/topic-detail/index",
            "pages/talent/list/index", "pages/member/index/index", "pages/roam/index", "pages/privacy/index",
            "pages/agreement/index", "pages/deregister/index", "pages/team/detail/index", "pages/team/join/index",
            "pages/play/circle/index", "pages/play/index", "pages/playkit/index/index",
            "pages/publishkit/index/index", "pages/activity/detail/index",
            "pages/activity/baoming/baoming", "pages/activity/official-organizer/index", "pages/activity/list/index",
            "pages/activity/official-detail/index", "pages/activity/official-inbox/index",
            "pages/activity/official-mine/index":
            screenBand0
        case "subpackageA/pages/infomation/infomation", "subpackageA/pages/infomationdetail/infomationdetail",
            "subpackageA/pages/assetcenter/income-detail/income-detail", "subpackageA/pages/assetcenter/earnings/index",
            "subpackageA/pages/assetcenter/analysis/index", "subpackageP3/pages/growthcenter/index/index",
            "subpackageP3/pages/growthcenter/leaderboard/index", "subpackageP3/pages/stamp-camera/index/index",
            "subpackageRoam/citystamp/index", "subpackageRoam/session/index", "subpackageRoam/official-route/index",
            "pages/play/poi-challenge/index", "subpackageRoam/poi-detail/index", "subpackageRoam/citynode-code/index",
            "subpackageP3/pages/stamp-album/index/index", "subpackageP3/pages/badge-wall/index/index",
            "subpackageP3/pages/object-cards/index/index", "subpackageB/pages/im/list/index",
            "subpackageB/pages/im/chat/index", "pages/topic/merchantinfo/merchantinfo",
            "pages/topic/merchantapply/index", "pages/topic/pricing/partner/index", "pages/topic/pricing/index",
            "pages/publish/fabu/index", "pages/publish/topicadd/topicadd", "pages/publish/simple/index",
            "pages/publish/activity/index":
            screenBand1
        case "pages/publish/template-intro/index", "pages/publish/temp/index", "pages/publish/templateadd/templateadd",
            "pages/club/detail/index", "pages/club/settlement/index",
            "pages/club/workbench/index", "pages/club/apply/index", "pages/club/create/index", "pages/club/edit/index",
            "pages/club/badges/index", "pages/club/customers/index", "pages/club/customer-detail/index",
            "pages/club/checkin-detail/index", "pages/club/enroll/index", "pages/club/event-ops/index",
            "pages/club/group-code/index", "pages/club/join-requests/index", "pages/club/notify/index",
            "pages/club/topic-detail/index", "pages/club/topic-story/index":
            screenBand2
        case "pages/club/governance/index", "pages/club/roles/index", "pages/topic/catalog/index",
            "pages/topic/index/index", "pages/templatedetail/templatedetail", "pages/square/detail/index",
            "subpackageMember/orderinfo/orderinfo", "pages/merchant/index/index", "pages/merchant/relation/index",
            "pages/merchant/relation", "pages/search2/index", "pages/search2/result/index", "pages/talent/search/index",
            "pages/searchmap/index", "pages/merchant/profile/index", "pages/merchant/ledger/index",
            "pages/merchant/ledger/order-detail/index", "pages/coop/settlement-detail/index",
            "pages/merchant/ledger/batch-detail/index", "pages/merchant/apply/index":
            screenBand3
        case "pages/merchant/verify-records/index", "pages/merchant/aftercare/index",
            "pages/merchant/aftercare/detail/index", "pages/merchant/reviews/index", "pages/merchant/customer/index",
            "pages/merchant/customer/detail/index",
            "pages/merchant/crm-campaigns/index", "pages/merchant/marketing/index",
            "pages/merchant/marketing/ai-insight/index", "pages/merchant/predict/index", "pages/merchant/team/index",
            "pages/coop/finance/index", "pages/coop/list/index", "pages/coop/invite-detail/index",
            "pages/coop/invite/index", "pages/merchant/decor/index", "pages/merchant/decor/gallery/index",
            "pages/merchant/decor/coop-setting/index", "pages/merchant/decor/ai-npc/index",
            "pages/merchant/decor/perks/index", "pages/merchant/citynode/index", "pages/merchant/citynode/create/index",
            "pages/merchant/game-node/index":
            screenBand4
        case "pages/merchant/coop-center/index", "pages/coop/nearby/index", "pages/square/list/index",
            "pages/shezhi/shezhi", "pages/shezhi/marketing/index", "pages/gerenziliao/gerenziliao",
            "pages/mylike/mylike", "pages/addressinfo/addressinfo", "pages/shezhi/about/index", "pages/address/address",
            "subpackageMember/order/order", "subpackageA/pages/myproject/index", "subpackageMember/mytemplate/mytemplate",
            "subpackageMember/signup/index", "subpackageMember/signupInfo/signupInfo",
            "subpackageMember/signupInfo2/signupInfo2", "subpackageMember/mycanyuinfo/mycanyuinfo",
            "subpackageMember/character/index", "subpackageMember/mycanyu/mycanyu", "subpackageMember/myinvite/myinvite",
            "subpackageMember/report-mine/index", "subpackageMember/appeal-mine/index", "subpackageMember/invoice/index",
            "subpackageMember/invoice-detail/index", "subpackageMember/invoice-apply/index",
            "subpackageMember/invoice-titles/index", "subpackageMember/invoice-title-edit/index":
            screenBand5
        case "subpackageMember/points-history/index", "subpackageMember/coupon-wallet/index",
            "subpackageMember/coupon-qr/index", "subpackageMember/free-explore/index",
            "subpackageMember/complaint/index", "subpackageMember/orient-score/index",
            "subpackageMember/report-detail/index", "subpackageMember/coupon/coupon",
            "subpackageMember/couponInfo/couponInfo", "subpackageMember/tixian/tixian",
            "subpackageMember/tixianjilu/tixianjilu", "pages/coop/withdraw/records/index", "pages/coop/withdraw/index",
            "pages/userinfo/userinfo", "subpackageRoam/history/index", "subpackageRoam/nearby/index",
            "subpackageRoam/my-teams/index", "subpackageRoam/official-routes/index", "subpackageTools/capsule/index",
            "subpackageTools/exploration-goals/index", "subpackageTools/exploration-export/index",
            "subpackageTools/anniversary/index", "subpackageTools/monthly-recap/index":
            screenBand6
        case "pages/crop/index":
            // A cold crop link has no image. The page's own empty copy is the fallback.
            CYEmptyState(systemImage: "crop", "pages.crop.empty", messageIdentifier: "pages.crop.empty")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case "subpackageP3/pages/badge-3d/index":
            // MP badge-3d index.js:68-70 + wxml:13: enamel/glow with no valid image is cy-empty missing-param (链接已失效 · 返回).
            CYEmptyState(systemImage: "info.circle", "mp.common.linkExpired",
                         messageIdentifier: "objects.badge3d.empty",
                         actionTitle: "action.back", actionIdentifier: "objects.badge3d.empty.back",
                         action: {
                             session.dismissNativeEntry()
                             dismissPage()
                         })
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case "pages/play/merchant/index":
            // N-4: a direct link has no play scope. 链接已失效 · 返回. The merchant center stays off.
            CYEmptyState(systemImage: "link", "mp.common.linkExpired", messageIdentifier: "playStoreDay.linkExpired",
                         actionTitle: "action.back", actionIdentifier: "playStoreDay.linkExpired.back",
                         action: { leaveForTab(.home) })
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case "pages/topic/settlement/index":
            // Same settlement detail as `pages/coop/settlement-detail`. Release hides it with the merchant center.
            CoopSettlementDetailRoute(reader: session.cooperationFlowReader, query: query)
        default:
            screenBand6
        }
    }

    /// Same pages as the `screenBand0` arm of `screen`. Split so this switch type-checks alone.
    @ViewBuilder private var screenBand0: some View {
        switch page {
        case "pages/index/index", "pages/playkit/index/index", "pages/publishkit/index/index":
            // playkit and publishkit are placeholder pages: reLaunch home, no actions and no API.
            // PC-A-1-8: 首页 is a tab root (MP switchTab). Close the link and select the tab instead of pushing a second
            // home with its own NavigationStack; a host without the tab switch keeps the old screen.
            if rootTabSwitch.isAvailable {
                MPTabHandoff { session.dismissNativeEntry(); rootTabSwitch(.home) }
            } else {
                SessionHomeFeedView().environmentObject(session)
            }
        case "pages/template/index" where rootTabSwitch.isAvailable:
            // mp-nav r3: the 发布 tab root (MP switchTab). Select the 发布 tab, like 首页 / 漫游 / 我的, instead of pushing
            // the older template browser, which differs from the tab's own root (PublishTabRootView).
            MPTabHandoff { session.dismissNativeEntry(); rootTabSwitch(.publish) }
        case "pages/template/index", "pages/templatedetail2/templatedetail2":
            // PC-A-2-6: the same 应用 / 发布 capabilities as the 发布 tab entry (host without the tab switch).
            DiscoveryTemplateBrowserView(
                reader: session,
                authoringFactory: { session.templateAuthoringEditor(adopting: $0) },
                authoringRevision: session.sessionRevision,
                authoringCompletion: session.templateAuthoringCompletionContext,
                publishDestination: {
                    AnyView(SessionPublishingModesView().environmentObject(session).id(session.publishingSession?.epoch))
                },
                searchDestination: { AnyView(SessionLinkedSearchView().environmentObject(session)) },
                    inboxDestination: { AnyView(SessionMessagingHome(session: session)) }
            )
            .id(session.templateAuthoringViewIdentity)
        case "pages/templatedetail/topic-preview/index":
            // Flow gap PC-A-7-2: topic-preview is the MP card deck; 查看详情 pushes topic-detail.
            if let id = reviewedID(query) {
                DiscoveryTopicTemplateDeckHost(coordinator: session.publicTopicTemplateCoordinator(id: id),
                                               readonly: query["readonly"] == "1", scope: releasedPublishScope(query["scope"]),
                                               makeDetail: { session.publicTopicTemplateCoordinator(id: id) })
                    .environment(\.topicEditorDestination, topicDraftEditorDestination)
                    .cyPushedChrome()
            } else { unavailable }
        case "pages/templatedetail/topic-detail/index":
            // PC-A-7-1 / PC-A-8-1: a shared topic-template link lands on that template, not the shelf root.
            if let id = reviewedID(query) {
                DiscoveryTopicTemplatePreview(coordinator: session.publicTopicTemplateCoordinator(id: id))
                    .readonlyLink(query["readonly"] == "1")
                    .initialTabLink(query["tab"])
                    .scopedForAdoption(releasedPublishScope(query["scope"]))
                    .environment(\.topicEditorDestination, topicDraftEditorDestination)
                    .cyPushedChrome()
            } else { unavailable }
        case "pages/talent/list/index":
            ClubHomeView(reader: session, onSignIn: { signIn() }, actionCoordinator: session.clubActionCoordinator,
                         management: session.clubManagementContext, community: session.clubCommunityContext,
                         publicRoster: session.clubPublicRosterReader,
                         topicDestination: { AnyView(SessionTopicDetailView(id: $0, session: session)) },
                         requestedClubID: .constant(nil), authorSquare: session.squareReader,
                         initialTopTab: query["tab"] == "feed" ? .feed : nil)
        case "pages/member/index/index":
            // mp-nav r3: a tab root (MP switchTab): select 我的 instead of pushing a second copy with its own stack.
            if rootTabSwitch.isAvailable {
                MPTabHandoff { session.dismissNativeEntry(); rootTabSwitch(.mine) }
            } else if let account = session.account {
                AccountView(account: account).environmentObject(session)
            } else {
                // QA-215: a guest gets the honest sign-in state, not 该页面暂未开放.
                CYSignInRequiredState(identifier: "member.signIn")
            }
        case "pages/roam/index":
            if rootTabSwitch.isAvailable {
                MPTabHandoff { session.dismissNativeEntry(); rootTabSwitch(.roam) }
            } else {
                roam
            }
        case "pages/privacy/index":
            PrivacyProtectionView(market: UserMarketMemory.legalDocumentMarket(deployment: session.operationalMarket), legalReader: session.legalReader, signedIn: session.account != nil,
                                  moreSettings: { AnyView(SettingsPrivacyLocationEntry.destination(session: session)) })
        case "pages/agreement/index":
            SettingsLegalDocumentView(type: SettingsLegalType.resolve(query["type"] ?? ""), market: UserMarketMemory.legalDocumentMarket(deployment: session.operationalMarket), reader: session.legalReader)
        case "pages/deregister/index":
            if let coordinator = session.accountComplianceCoordinator {
                AccountComplianceSheet(coordinator: coordinator, destination: .cancellation, market: session.operationalMarket, legalReader: session.legalReader,
                                       showsCloseButton: false)
            } else { unavailable }
        case "pages/team/detail/index":
            // MP `team/detail?teamId=` (C-D1) opens that team; the bare path keeps the team list.
            if let teamID = positiveID(query["teamId"]) {
                SessionTeamDetailView(lookup: .id(teamID)).environmentObject(session)
            } else {
                SessionTeamHomeView().environmentObject(session)
            }
        case "pages/team/join/index":
            // MP `team/join?entry=code` (C-J1): type the 加入码, then the invitation page.
            TeamInvitationEntryView(makeCoordinator: { session.makeTeamCoordinator() })
        case "pages/play/circle/index":
            // PLAYC-1: old circle links with a topicId forward to play (MP redirectTo pages/play/index).
            switch PlayRuntimeAuxiliaryBinding.resolveCircleRetirement(query: query) {
            case .missingParameter:
                // mp-nav r3: MP circle/index.js:84 reLaunch 首页 — pop the landed page and select 首页.
                PlayCircleRetiredLinkView(goHome: { leaveForTab(.home) })
            case .redirectToPlay(let scope, _, let inviteCode, let registrationID):
                SessionPlayRuntimeView(session: session, destination: .journey(scope), inviteCode: inviteCode, registrationID: registrationID)
            }
        case "pages/play/index":
            // PLAY-10: shared / redirected play links (topicId or activityId).
            // PLAYC-r7-1: carry inviteCode / registrationId (MP play/index.js:673, 701), validated like the circle link.
            let invite = playLinkInviteCode(query)
            let registration = positiveID(query["registrationId"] ?? query["regId"])
            if let id = positiveID(query["activityId"]) {
                SessionPlayRuntimeView(session: session, destination: .journey(.activity(id)), registrationID: registration)
            } else if let id = positiveID(query["topicId"]) {
                SessionPlayRuntimeView(session: session, destination: .journey(.topic(id)), inviteCode: invite, registrationID: registration)
            } else { unavailable }
        case "pages/activity/detail/index":
            if let id = reviewedID(query) {
                ActivityDetailView(id: id, reader: session, playReaderForActivity: { session.playReader(for: .activity($0)) }, registrationEnabled: true)
            } else { unavailable }
        case "pages/activity/baoming/baoming":
            // PC-C-2 routing: MP baoming is the registration step of one activity; land on its detail with the sheet open.
            if let id = reviewedID(query, key: "activityId") {
                ActivityDetailView(id: id, reader: session, playReaderForActivity: { session.playReader(for: .activity($0)) }, registrationEnabled: true, opensRegistrationOnLoad: true,
                                   registrationTicketID: positiveID(query["ticketId"]))
            } else {
                // pageState === 'missing-param': a link with no activity id, with a way back.
                MemberMissingLinkState(identifier: "registration.baoming.missing")
            }
        case "pages/activity/official-organizer/index":
            if let id = reviewedID(query), let access = session.officialActionCoordinator?.organizer {
                OfficialOrganizerConsoleView(eventID: id, access: access)
            } else { unavailable }
        case "pages/activity/list/index":
            // R7-PC-C3-1: pushed into the caller's stack; system back, no extra 关闭.
            OfficialEventsBrowserView(reader: session.officialEventReader, actions: session.officialActionCoordinator,
                                      onClose: nil, onLogin: signIn)
        case "pages/activity/official-detail/index":
            if let id = reviewedID(query) {
                // PC-C-4-5: guests get a working 登录; THEME missions open their topic (same wiring as 首页).
                OfficialEventDetailView(id: id, reader: session.officialEventReader, actions: session.officialActionCoordinator, onLogin: signIn,
                                        topicLinks: OfficialTopicLinks(reader: session.topicReader, destination: { AnyView(SessionTopicDetailView(id: $0, session: session)) }),
                                        viewerDomain: session.account?.userType == 2 ? .merchant : .player)
            } else { unavailable }
        case "pages/activity/official-inbox/index":
            // R7-PC-C5-1: guests get a 登录 button, as on the MP.
            OfficialInboxView(reader: session.officialEventReader, actions: session.officialActionCoordinator, onLogin: signIn)
        case "pages/activity/official-mine/index":
            OfficialPublishedView(reader: session.officialEventReader, actions: session.officialActionCoordinator, onLogin: signIn)
        default:
            unavailable
        }
    }

    /// Same pages as the `screenBand1` arm of `screen`. Split so this switch type-checks alone.
    @ViewBuilder private var screenBand1: some View {
        switch page {
        case "subpackageA/pages/infomation/infomation":
            // PC-D-2-1: the mode cards keep their 去看看 (MP switchTab to 首页 / 漫游).
            SocialPlayGuideView(reader: session.socialAccountReader,
                                onOpenDestination: rootTabSwitch.isAvailable ? { destination in
                                    leaveForTab(destination == .roam ? .roam : .home)
                                } : nil,
                                templateReader: session)
            .socialGuideSessionCatalog(session)
            // R7-PC-D2-1: 去发布广场 / 更多玩法 leave this entry for the 发布 tab, like the mode cards.
            // mp-nav r3: MP switchTab closes the page, so the landed push pops too (leaveForTab).
            .environment(\.rootTabSwitch, rootTabSwitch.isAvailable ? RootTabSwitch { tab in
                leaveForTab(tab)
            } : .unavailable)
        case "subpackageA/pages/infomationdetail/infomationdetail":
            if let id = reviewedID(query) {
                SocialInformationView(id: id, reader: session.socialAccountReader)
            } else { unavailable }
        case "subpackageA/pages/assetcenter/income-detail/income-detail":
            // PC-D-4-1: no coop-finance grant on this host, so no 主办分润 button (same as SessionWalletCommerceView).
            // R9-PC-D4-1: MP scene-asset-income-detail/index.js:35-38 always offers 主办分润 (api/coop/finance read; the
            // server decides), so the deep link gets the same organizer-finance access as the wallet entry. Not for theme=merchant.
            WalletIncomeView(reader: session.walletHistoryReader, onCooperationFinance: {}, showsCooperationFinance: false,
                             organizerFinance: incomeOrganizerFinance(merchant: query["theme"] == "merchant"),
                             merchantView: query["theme"] == "merchant")
        case "subpackageA/pages/assetcenter/earnings/index":
            SessionWalletCommerceView().environmentObject(session)
        case "subpackageA/pages/assetcenter/analysis/index":
            // PC-D-6-1: 分析 is the income analysis page, not 我的资产.
            WalletIncomeAnalysisView(reader: session.walletHistoryReader, onSignIn: signIn)
        case "subpackageP3/pages/growthcenter/index/index":
            GrowthCenterView(reader: session.growthCenterReader)
                .environment(\.objectCardMedia, session.makeObjectCardImageLoader())  // MP gc-badge-disc iconUrl
        case "subpackageP3/pages/growthcenter/leaderboard/index":
            GrowthLeaderboardView(reader: session.growthCenterReader)
        case "subpackageP3/pages/stamp-camera/index/index":
            SessionRoamStampCameraView().environmentObject(session)
        case "subpackageRoam/citystamp/index":
            // RSTAMP-1: the 3-step 投一张换一张 flow keeps kind / place.
            SessionRoamCityStampFlowView(kind: query["kind"], place: query["place"]).environmentObject(session)
        case "subpackageRoam/session/index":
            // RSESS-1: a friend's ?shareToken= link lands on the shared footprint; the owner's own id opens the record.
            if let token = query["shareToken"], !token.isEmpty {
                // mp-nav r3: MP session/index.js:593 goRoam = switchTab 漫游 (the page may be pushed on 首页, so pop it first).
                RoamSharedFootprintView(token: token, reader: session.makeRoamShareSnapshotReader(),
                                        onOpenRoam: rootTabSwitch.isAvailable ? { leaveForTab(.roam) } : nil)
            } else if let sessionID = query["sessionId"] ?? query["id"], !sessionID.isEmpty {
                RoamPassportRecordView(reader: session.roamPassportHistoryReader, sessionID: sessionID, localReader: session.roamExperienceReader)
            } else { unavailable }
        case "subpackageRoam/official-route/index":
            // RROUTE-1: MP official-route takes a decimal id only.
            if let reader = session.officialRouteReader, let id = positiveID(query["id"]) { OfficialRouteDetailView(reader: reader, routeID: String(id)) } else { unavailable }
        case "pages/play/poi-challenge/index":
            // PLAYPOI-2: the challenge reads its node by poiId.
            // PLAYPOI-r7 #14: `photo=` (nearby spot camera, already uploaded) prefills the photo step.
            // A missing poiId is 挑战暂时打不开 + 返回地图 (redirect to nearby), not the generic unavailable page.
            ChallengePOIPageLink(poiID: positiveID(query["poiId"]), photoURL: query["photo"], onSignIn: openSignIn)
        case "subpackageRoam/poi-detail/index":
            // r8 A4-01 (MP mylike.js:435 `poi-detail?poiId=`): the city node detail by poiId (`id` is the canonical link key).
            if let id = positiveID(query["poiId"] ?? query["id"]) { RoamPOIDetailHost(poiID: id, name: query["name"]) } else { unavailable }
        case "subpackageRoam/citynode-code/index":
            RoamCityVoucherCodeView(poiID: positiveID(query["poiId"]), name: query["name"])
        // G1-collect: each of the three MP pages draws album-head (收集册 · 勋章 / 邮票 / 藏品), so the link opens the
        // book on that segment. SALBUM-r7-1 (session camera) and the badge focus live in SessionCollectionAlbumView.
        case "subpackageP3/pages/stamp-album/index/index":
            SessionCollectionAlbumView(initial: .stamp).environmentObject(session)
        case "subpackageP3/pages/badge-wall/index/index":
            SessionCollectionAlbumView(initial: .medal, focusBadgeCode: query["badgeCode"]).environmentObject(session)
        case "subpackageP3/pages/object-cards/index/index":
            SessionCollectionAlbumView(initial: .object).environmentObject(session)
        case "subpackageB/pages/im/list/index":
            SessionMessagingHome(session: session)
        case "subpackageB/pages/im/chat/index":
            if let id = reviewedID(query, key: "conversationId") {
                MessagingHistoryView(conversationID: id, reader: session.messagingReader, sender: session.messageSender(for: id),
                                     mediaReader: session.socialMessageMediaReader, expanded: session.imExpandedNavigation)
                    .id(session.messagingViewIdentity)
            } else { SessionMessagingHome(session: session) }
        case "pages/topic/merchantinfo/merchantinfo":
            // PC-B-2-1, MP merchantinfo.js:339-353: topicId (± registration id) = the project/承接 view, the backend decides the role;
            // a bare id = browsing that topic's chapters from the brand square.
            if let topicID = reviewedID(query, key: "topicId") {
                MerchantContentDocumentView(service: session.merchantContentService, query: .project(topicID: topicID), focusedTopicID: topicID)
                    .merchantProjectHostDestinations(session: session)
                    .cyPushedChrome()
            } else if let id = reviewedID(query) {
                MerchantContentDocumentView(service: session.merchantContentService, query: .chapters(topicID: id))
                    .cyPushedChrome()
            } else { unavailable }
        case "pages/topic/merchantapply/index":
            // R7-PC-B3-5: MP merchantapply with a registration `id` edits it; with `topicId` + `nodeId` it is the 承接 form
            // for that node. A bare `topicId` keeps the chapters screen the form is opened from.
            if let registrationID = reviewedID(query) {
                MerchantContentEditView(service: session.merchantContentService, query: .registration(id: registrationID), kind: .registrationEdit(registrationID))
                    .cyPushedChrome()
            } else if let topicID = reviewedID(query, key: "topicId"), let nodeID = reviewedID(query, key: "nodeId") {
                MerchantContentEditView(service: session.merchantContentService, query: .chapters(topicID: topicID), kind: .registrationCreate(topicID: topicID, nodeID: nodeID),
                                        applyTarget: merchantApplyTarget(query))
                    .cyPushedChrome()
            } else if let topicID = reviewedID(query, key: "topicId") {
                MerchantContentDocumentView(service: session.merchantContentService, query: .chapters(topicID: topicID))
                    .cyPushedChrome()
            } else { unavailable }
        case "pages/topic/pricing/partner/index":
            // R7-PC-B5-1 (P0): MP partner page (`topicId`, `toType`, `toId`) — the partner's terms, not the pricing page.
            if let topicID = reviewedID(query, key: "topicId"), let context = session.publisherLifecycleContext,
               let row = PublisherPartnerLink.lineup(type: query["toType"], id: reviewedID(query, key: "toId")) {
                PublisherPartnerView(topicID: topicID, row: row, client: context.client)
                    .environment(\.topicLineupClubDestination, { clubID in
                    AnyView(MPReviewedPageScreen(page: "pages/club/detail/index", query: ["id": String(clubID)]).environmentObject(session))
                })
                .environment(\.topicLineupMerchantDestination, { memberID in
                    guard let owner = PublicMerchantOwnerID(memberID) else { return AnyView(EmptyView()) }
                    return AnyView(PublicMerchantHomeView(target: .ownerMemberID(owner), context: session.publicMerchantHomeContext))
                })
            } else { unavailable }
        case "pages/topic/pricing/index":
            // PC-B-4-3: MP pricing reads `topicId || id`; the partner page is reached from the pricing lineup.
            if let topicID = reviewedID(query, key: "topicId") ?? reviewedID(query), let context = session.publisherLifecycleContext {
                PublisherPricingView(topicID: topicID, client: context.client, coordinator: context.coordinator, scope: releasedPublishScope(query["scope"]))
                    .environment(\.pricingChapterProjectDestination, PlayerLaunch.merchantCenterEnabled ? { topicID in
                    AnyView(MerchantContentDocumentView(service: session.merchantContentService, query: .project(topicID: topicID), focusedTopicID: topicID))
                } : nil)
            } else { unavailable }
        case "pages/publish/fabu/index", "pages/publish/topicadd/topicadd":
            topicEditor
        case "pages/publish/simple/index":
            SessionPublishingModesView().environmentObject(session)
        case "pages/publish/activity/index":
            // C-A1: the 发布活动 form itself (not the publish menu); `?id=` edits that activity.
            SessionActivityPublishingDestination(editingID: positiveID(query["id"])).environmentObject(session)
        default:
            unavailable
        }
    }

    /// Same pages as the `screenBand2` arm of `screen`. Split so this switch type-checks alone.
    @ViewBuilder private var screenBand2: some View {
        switch page {
        case "pages/publish/template-intro/index", "pages/publish/templateadd/templateadd":
            // C-I1 / templateadd: the intro → name → editor flow the 发布 tab opens.
            sessionTemplateAuthoringEntry(session, scope: releasedPublishScope(query["scope"]))
        case "pages/publish/temp/index":
            // C-T1: `?id=` opens that template's own editor; the bare path opens the editor, not the intro.
            if let id = positiveID(query["id"]).flatMap(MemberPlayTemplateID.init(rawValue:)) {
                SessionOwnedTemplateConfigurationView(id: id).environmentObject(session)
            } else {
                // r9 C-T6b: MP temp/index.js:1392-1416 honours `from` and `scope=MERCHANT`.
                TemplateAuthoringView(coordinator: session.templateAuthoringEditor(from: query["from"], scope: releasedPublishScope(query["scope"])),
                                     sessionRevision: session.sessionRevision, metadataReader: session,
                                     makeCoverService: { session.makeActivityCoverService() }, coverSession: { session.publishingSession },
                                     startsInEditor: true, from: query["from"])
                    .environment(\.templateScanMediaSource, session.makeTemplateScanMediaSource())
            }
        case "pages/club/settlement/index":
            if let clubID = clubQueryID(query) {
                ClubGovernanceReadView(operation: .settlement, scope: .init(clubID: clubID),
                                       identity: session.clubIdentity, access: session.clubGovernanceAccess,
                                       coordinator: session.clubGovernanceCoordinator)
            } else {
                ClubSingleOwnedEntry(reader: session, single: { clubID in
                    ClubGovernanceReadView(operation: .settlement, scope: .init(clubID: clubID),
                                           identity: session.clubIdentity, access: session.clubGovernanceAccess,
                                           coordinator: session.clubGovernanceCoordinator)
                }, fallback: { ownedClubs })
            }
        case "pages/club/detail/index":
            // MP detail onLoad: `tab` = manage | overview; `owner` without an id resolves my own club.
            if let id = reviewedID(query) {
                let scan = query["scan"] == "1"
                clubDetail(id, tab: scan ? .manage : ClubDetailTab(rawValue: query["tab"] ?? "").flatMap { [.manage, .overview].contains($0) ? $0 : nil },
                           postID: positiveID(query["postId"]), autoScan: scan)
            } else if query["owner"] != nil {
                // MP club/detail/index.js:798-819 resolveOwnerEntry: exactly one owned club opens it (on `tab`); several → picker.
                let tab = ClubDetailTab(rawValue: query["tab"] ?? "").flatMap { [.manage, .overview].contains($0) ? $0 : nil }
                ClubSingleOwnedEntry(reader: session, single: { clubDetail($0, tab: tab) }, fallback: { ownedClubs })
            } else { unavailable }
        case "pages/club/workbench/index":
            // CLB-workbench-01/02: the workbench is the club page's 管理 tab; no id → my own club.
            // CLB-r7-D-05 (fix-r3-club-b round 4): no id → MP `detail?owner=1&tab=manage`, which opens the viewer's only
            // club directly. One owned-clubs read decides; none, several or a failed read falls back to the owned list.
            if let id = clubQueryID(query) { clubDetail(id, tab: .manage) } else {
                ClubSingleOwnedEntry(reader: session, single: { clubDetail($0, tab: .manage) }, fallback: { ownedClubs })
            }
        case "pages/club/apply/index":
            clubGovernance { g in ClubGovernanceReadView(operation: .hostStatus, scope: .init(), identity: session.clubIdentity, access: g.access, coordinator: g.coordinator) }
        case "pages/club/create/index":
            clubOperations(.create)
        case "pages/club/edit/index":
            // CLB-r9-edit-01: no id is the MP missing-param shell (链接已失效 + 返回), not the generic page.
            if let id = clubQueryID(query) { clubOperations(.club(id)) } else { MemberMissingLinkState(identifier: "club.edit.missing") }
        case "pages/club/badges/index":
            // CLB-r8-badges-01 (fix-r8-club): no clubId is the MP missing-param shell (链接已失效 + 返回).
            if let id = clubQueryID(query), let host = badgeHost(id) { ClubBadgeManagementView(host: host).id(host.id) }
            else if clubQueryID(query) == nil { MemberMissingLinkState(identifier: "club.badges.missing") } else { unavailable }
        case "pages/club/customers/index":
            clubRead(.customers, .init(clubID: clubQueryID(query)), needsClub: true)
        case "pages/club/customer-detail/index":
            clubRead(.customer, .init(clubID: clubQueryID(query), memberID: queryID(query, "memberId")), needsClub: true)
        case "pages/club/checkin-detail/index":
            clubRead(.checkin, .init(clubID: clubQueryID(query), registrationID: queryID(query, "registrationId")), needsClub: true)
        case "pages/club/enroll/index":
            if let id = clubQueryID(query) {
                clubGovernance { g in ClubEnrollmentView(clubID: id, focusTopicID: queryID(query, "topicId"), identity: session.clubIdentity, access: g.access, coordinator: g.coordinator) }
            } else {
                // CLB-enroll-08: no clubId → the first owned club (MP enroll js:198-218).
                ClubFirstOwnedEntry(reader: session) { owned in
                    clubGovernance { g in ClubEnrollmentView(clubID: owned, focusTopicID: queryID(query, "topicId"), identity: session.clubIdentity, access: g.access, coordinator: g.coordinator) }
                }
            }
        case "pages/club/event-ops/index":
            if let id = clubQueryID(query) {
                clubGovernance { g in ClubOpsEventView(scope: .init(clubID: id, topicID: queryID(query, "topicId"), activityID: queryID(query, "activityId")), identity: session.clubIdentity, access: g.access, coordinator: g.coordinator) }
            } else {
                // CLB-event-ops-05 (MP event-ops wxml:12, js:479): no clubId is `missing-param` → 链接已失效 + 返回.
                MemberMissingLinkState(identifier: "clubOpsEvent.missingParam")
            }
        case "pages/club/group-code/index":
            if let activity = queryID(query, "activityId") {
                // MP title = activityName || topicName (index.js:52-56): the code card names the session with it.
                // pq-last (MP group-code wxml:37-49): the code card is the T1 half sheet over the page, not the page itself.
                clubGovernance { g in
                    ClubGroupCodeSheetHost {
                        ClubGovernanceCommandForm(route: .init(operation: .issueGroupCode, scope: .init(topicID: queryID(query, "topicId"), activityID: activity)), identity: session.clubIdentity, access: g.access, coordinator: g.coordinator)
                            .environment(\.clubRoleActivityLabel, ClubRoleActivityLabel.entry(query["activityName"] ?? query["topicName"]))
                    }
                }
            } else if let topic = queryID(query, "topicId") {
                // CLB-group-code-05 (fix-r3-club-b round 4): topic-only links run the MP 选择场次 step (one session
                // issues at once), not the whole topic overview.
                clubGovernance { g in ClubGroupCodeSessionStep(clubID: queryID(query, "clubId"), topicID: topic, identity: session.clubIdentity, access: g.access, coordinator: g.coordinator) }
            } else {
                // CLB-group-code-05: neither id → the MP invalid state with 进入俱乐部管理.
                ClubGroupCodeMissingLinkView()
            }
        case "pages/club/join-requests/index":
            if let id = clubQueryID(query) {
                let management = session.clubManagementContext
                ClubManagementView(clubID: id, identity: session.clubIdentity, access: management.access, coordinator: management.coordinator, viewerRevision: management.viewerRevision,
                                   joinRequestsOnly: true)
            } else {
                // mp-club r3 (MP join-requests wxml:12): a link without clubId is the missing-param state with 返回.
                MemberMissingLinkState(identifier: "club.joinRequests.missing")
            }
        case "pages/club/notify/index":
            // CLB-notify-01 / -06 (fix-r3-club-b round 3): the MP notify page is one composer: the selectable audience
            // list with counts, 标题 / 内容, 预览受众, then 发送给 N 人. The composer reads the counts itself and shows
            // the no-permission state, so the link opens it directly instead of a counts page with a second list.
            if let clubID = clubQueryID(query) {
                clubGovernance { g in ClubGovernanceCommandForm(route: .init(operation: .sendNotification, scope: .init(clubID: clubID, activityID: queryID(query, "activityId"))), identity: session.clubIdentity, access: g.access, coordinator: g.coordinator) }
            } else { unavailable }
        case "pages/club/topic-detail/index", "pages/club/topic-story/index":
            // MP topic-detail reads topicId (or id). CLB-topic-story-01: the story link opens the story itself, hosted by
            // the topic overview that owns its read (back returns to the topic page).
            if let topic = queryID(query, "topicId") ?? reviewedID(query) {
                let scope = ClubGovernanceScope(clubID: queryID(query, "clubId"), topicID: topic, activityID: queryID(query, "activityId"))
                if page == "pages/club/topic-story/index" {
                    clubGovernance { g in
                        ClubGovernanceReadView(operation: .topicOverview, scope: scope, identity: session.clubIdentity,
                                               access: g.access, coordinator: g.coordinator, opensStoryOnLoad: true)
                    }
                    // CLB-topic-story-05 (MP topic-story/index.js:160-162, 273-285): a merchant link has `scope` and no
                    // clubId, so its answers read `api/topic/host-node-answer`; a club link never carries a host scope.
                    .environment(\.clubStoryHostAnswer, session.clubStoryHostAnswerContext(scope: scope.clubID == nil ? query["scope"] : nil))
                } else {
                    // CLB-G13: with `activityId` the topic page carries the director block (session-owned host).
                    clubRead(.topicOverview, scope, needsClub: false)
                        .environment(\.clubTopicDirectorHost, scope.activityID == nil ? nil : session.clubTopicDirectorHost)
                }
            } else if page == "pages/club/topic-story/index" {
                // CLB-r9-topic-story-01 (MP topic-story js:160-166, 203-206): no topicId is final; the way out is 返回.
                MemberMissingLinkState(title: "club.story.missingTopic", identifier: "club.story.missingTopic")
            } else { unavailable }
        default:
            unavailable
        }
    }

    /// Same pages as the `screenBand3` arm of `screen`. Split so this switch type-checks alone.
    @ViewBuilder private var screenBand3: some View {
        switch page {
        case "pages/club/governance/index":
            // MP governance onLoad (ClubGovernanceEntryRoute): manage → the governance workspace; report / appeal → 我的平台工单.
            switch ClubGovernanceEntryRoute.resolve(query) {
            case .success(let route):
                // CLB-governance-11 (MP governance js:197-228): report opens the report form seeded with its target and
                // label; manage opens 成员治理 (the ban list and member actions); appeal opens the cases.
                switch route.mode {
                case .manage(let focusMemberID):
                    // CLB-G16: `memberId` preselects that member (listed first, marked).
                    clubRead(.bans, .init(clubID: route.clubID), needsClub: true)
                        .environment(\.clubFocusMemberID, focusMemberID)
                case .report(let type, let targetID, let label):
                    clubGovernance { g in
                        ClubGovernanceCommandForm(route: .init(operation: .report, scope: .init(clubID: route.clubID),
                                                               seed: ["targetType": .string(type.rawValue), "targetId": .integer(targetID),
                                                                      "targetName": .string(label)]),
                                                  identity: session.clubIdentity, access: g.access, coordinator: g.coordinator)
                    }
                case .appeal:
                    clubRead(.cases, .init(clubID: route.clubID), needsClub: true)
                }
            // CLB-r8-governance-01 (fix-r8-club): MP governance wxml:11 missing-param 链接已失效 + 返回.
            case .failure: MemberMissingLinkState(identifier: "club.governance.missing")
            }
        case "pages/club/roles/index":
            // CLB-roles-02: the event tools put 「活动名 · 开始时间」 in `activityLabel`; the picker shows it (or 未命名).
            clubRead(.roles, .init(clubID: clubQueryID(query), activityID: queryID(query, "activityId")), needsClub: true)
                .environment(\.clubRoleActivityLabel, ClubRoleActivityLabel.entry(query["activityLabel"]))
                .environment(\.clubFocusMemberID, queryID(query, "memberId"))
        case "pages/topic/catalog/index":
            // A canonical id is the topic screen. Every other catalog link, including a non-canonical id, is home.
            if let link = MiniProgramPageLink(path: page, query: query), case .topic(let id) = link.catalogDestination {
                SessionTopicDetailView(id: id, session: session)
            } else if rootTabSwitch.isAvailable {
                MPTabHandoff { session.dismissNativeEntry(); rootTabSwitch(.home) }
            } else {
                SessionHomeFeedView().environmentObject(session)
            }
        case "pages/topic/index/index":
            if let id = reviewedID(query) {
                let preferSession = MiniProgramPageLink(path: page, query: query)?.opensSessionPickerFirst == true
                SessionTopicDetailView(id: id, session: session, preferSession: preferSession,
                                       ticketSource: ticketSource(id, query))
            } else { unavailable }
        case "pages/templatedetail/templatedetail":
            // R7-PC-A6-1: MP `scope=my` is the viewer's own template (member read), never the public `api/template/info`.
            if query["scope"] == "my", let id = positiveID(query["id"]).flatMap(MemberPlayTemplateID.init(rawValue:)) {
                SessionOwnedMemberTemplateDetailView(id: id).environmentObject(session)
            // PC-A-6-2: the link opens the template with 应用, as in-app entries do.
            } else if let id = reviewedID(query) {
                DiscoveryTemplateDetailView(id: id, reader: session, authoringFactory: { session.templateAuthoringEditor(adopting: $0) },
                                            authoringRevision: session.sessionRevision, authoringCompletion: session.templateAuthoringCompletionContext)
                    .readonlyLink(query["readonly"] == "1")
                    .initialTabLink(query["tab"])
                    .id(session.templateAuthoringViewIdentity)
            } else { unavailable }
        case "pages/square/detail/index":
            if let id = reviewedID(query) {
                SquareDetailView(id: id, contentGeneration: .communityV1, reader: session.squareReader, accountReader: session.socialAccountReader, actions: session.socialActionCoordinator)
            } else { unavailable }
        case "subpackageMember/orderinfo/orderinfo":
            // R7-MEM-17-1: the same lifecycle coordinator and ticket reader as 我的订单, so cancel / refund and 查看票 stay.
            if let id = reviewedID(query) {
                SessionOwnedOrderDetailView(session: session, id: id)
            } else if let outTradeNo = query["outTradeNo"] {
                // FIN-17-6: MP orderinfo.js:7-15 opens the order-center entry prefilled; without the G2 grant, 我的订单.
                if let service = CreatorEditorProduction.orderCenter(session: session) {
                    OrderCenterEntryView(model: OrderCenterEntryModel(service: service), initialOutTradeNo: outTradeNo)
                } else { SessionOwnedOrdersView(session: session) }
            }
            else { unavailable }
        case "pages/merchant/index/index":
            SessionMerchantOverviewView(session: session)
        case "pages/merchant/relation/index", "pages/merchant/relation":
            SessionCoopRelationDiscoveryView(session: session, reader: session.cooperationFlowReader)
        case "pages/search2/index", "pages/search2/result/index", "pages/talent/search/index":
            // PC-A-3-2: the MP keyword / filters run the search at once.
            SessionLinkedSearchView(initialQuery: MPSearchLinkQuery.query(query), onSignIn: signIn).environmentObject(session)
        case "pages/searchmap/index":
            // QA-313: opens centred on the 首页 city (no 请先选择搜索中心, no typed coordinates, no GPS).
            SessionLinkedSearchView(initialQuery: MPSearchLinkQuery.mapQuery(query["params"]), startsOnMap: true,
                                    initialArea: SearchMapStartArea.resolve(homeCity: SearchMapStartArea.storedHomeCity(), roamArea: session.roamArea),
                                    onSignIn: signIn).environmentObject(session)
        // Parity X2 / batch A #10 / batch D #6: merchant and coop MP paths open their native screens instead of
        // 该页面暂未开放 (query-free forms; the link rules still reject unknown keys).
        case "pages/merchant/profile/index":
            // MC7-03-2 (profile/index.js:39-64): ?id= is the legacy merchant row; poiId (MC-G03, Gemini) and both/neither
            // stay on the invalid state.
            if query["poiId"] == nil, let id = reviewedID(query), let row = PublicMerchantRowID(id) {
                PublicMerchantHomeView(target: .legacyMerchantRowID(row), context: session.publicMerchantHomeContext)
                    .cyPushedChrome()
            } else { unavailable }
        case "pages/merchant/ledger/index":
            // MC8-06-2 (ledger/index.js:64-82): `view` picks the segment (settlement → 结算). A rejected ledger link shows
            // 链接已失效 instead of guessing. `view=messages` (project messages by ownerType/ownerId) has no native
            // by-owner read here, so it opens the 核销 segment (for Cursor: a project-events read by owner).
            if let route = MerchantFinanceRoute.normalize(query) {
                MerchantLedgerSettlementOverview(reader: session.merchantBusinessReader, journal: session.merchantBusinessJournal,
                                                 topicID: route.topicID,
                                                 initialView: route.view == .settlement ? .settlements : .redemptions)
                    .cyPushedChrome(domain: .merchant)
            } else {
                ContentUnavailableView("merchant.ledger.linkExpired", systemImage: "link.badge.plus",
                                       description: Text("merchant.ledger.linkExpired.detail"))
                    .accessibilityIdentifier("merchant.ledger.linkExpired")
                    .cyPushedChrome(domain: .merchant)
            }
        case "pages/merchant/ledger/order-detail/index":
            if let record = MerchantOrderDetailLink.record(query) {
                MerchantBusinessPage(reader: session.merchantBusinessReader, journal: session.merchantBusinessJournal,
                                     query: .redemption(recordID: record.recordKey))
                    .cyPushedChrome(domain: .merchant)
            } else {
                MerchantMissingParamState(title: LocalizedStringKey(MerchantOrderDetailLink.missing))
            }
        // MC7-35-1 / MC7-35-2: settlement-detail `source` finance | ledger | club (MerchantSettlementDetailLink).
        case "pages/coop/settlement-detail/index":
            CoopSettlementDetailRoute(reader: session.cooperationFlowReader, query: query)
        case "pages/merchant/ledger/batch-detail/index":
            // MC7-08-5 (batch-detail/index.wxml:52): ?batchId= opens the batch; without it 缺少结算批次信息 + 返回上一页.
            // The link rule must also accept batchId (Cursor, Core/MiniProgramPageLink.swift).
            if let batchID = queryID(query, "batchId") {
                MerchantLedgerBatchDetailView(reader: session.merchantBusinessReader, batchID: batchID,
                    owner: .init(scope: session.merchantBusinessReader.scope, authorizationGeneration: session.merchantBusinessReader.authorizationGeneration),
                    onReturn: {})
                    .cyPushedChrome(domain: .merchant)
            } else {
                MerchantMissingParamState(title: "merchant.gate.batch.missingParam")
            }
        case "pages/merchant/apply/index":
            MerchantOnboardingView(session: session, coordinator: session.merchantOnboardingCoordinator)
        default:
            unavailable
        }
    }

    /// Same pages as the `screenBand4` arm of `screen`. Split so this switch type-checks alone.
    @ViewBuilder private var screenBand4: some View {
        switch page {
        case "pages/merchant/verify-records/index":
            MerchantBusinessPage(reader: session.merchantBusinessReader, journal: session.merchantBusinessJournal, query: .verificationRecords)
                .cyPushedChrome(domain: .merchant)
        // fix/r3-merchant-coop-a round 3 (flows-g2 MISSING-ROUTE): bare MP links to half-a merchant pages open the
        // same native screens the workbench pushes. The page link rules keep these query-free.
        case "pages/merchant/aftercare/index", "pages/merchant/aftercare/detail/index":
            // aftercare/detail/index.js:50-54: a detail link without a valid refundId / manualCaseId redirects to the list.
            // The reviewed link rule admits no query on detail yet (Core request in the receipt), so it always lands here.
            MerchantBusinessPage(reader: session.merchantBusinessReader, journal: session.merchantBusinessJournal,
                                 query: .aftercare(.pending, page: 1))
                .cyPushedChrome(domain: .merchant)
        case "pages/merchant/reviews/index":
            MerchantBusinessPage(reader: session.merchantBusinessReader, journal: session.merchantBusinessJournal, query: .reviews(page: 1))
                .cyPushedChrome(domain: .merchant)
        case "pages/merchant/customer/index", "pages/merchant/customer/detail/index":
            MerchantBusinessPage(reader: session.merchantBusinessReader, journal: session.merchantBusinessJournal,
                                 query: .customers(MerchantCustomerQuery()))
                .cyPushedChrome(domain: .merchant)
        case "pages/merchant/crm-campaigns/index":
            MerchantCampaignHistoryHost(reader: session.merchantEngagementReader, journal: session.merchantBusinessJournal,
                                        exports: session.merchantExportRecovery)
                .id(session.merchantEngagementReader.scope)
                .cyPushedChrome(domain: .merchant)
        case "pages/merchant/marketing/index":
            SessionMerchantMarketingLinkScreen(session: session)
        case "pages/merchant/marketing/ai-insight/index":
            SessionMerchantMarketingLinkScreen(session: session, initialSurface: .insight)
        case "pages/merchant/predict/index":
            SessionMerchantPredictionLinkScreen(session: session)
        case "pages/merchant/team/index":
            // MC7-29-12: `?invite=` opens the operator invitation landing (same token rule as MerchantOperatorAcceptance).
            if let token = query["invite"], let invitation = try? MerchantOperatorAcceptance(token: token) {
                MerchantOperatorInvitationLandingView(invitation: invitation, reader: session.merchantEngagementReader,
                                                      journal: session.merchantBusinessJournal, exportRecovery: session.merchantExportRecovery,
                                                      requestSignIn: { openSignIn?() })
                    .id(session.sessionRevision)
            } else {
                MerchantBusinessPage(reader: session.merchantBusinessReader, journal: session.merchantBusinessJournal, query: .operators)
                    .cyPushedChrome(domain: .merchant)
            }
        // MC7-34-3: the MP's only entry to 分润明细 is this deep link.
        case "pages/coop/finance/index":
            CoopFinanceProfitView(reader: session.cooperationFlowReader)
                .environment(\.coopWalletReader, session.walletCommerceReader)
                .cyPushedChrome(domain: .merchant)
        // MC7-30-2: coop list opens on the linked tab. The topic-only scope (CooperationInboxTopicFilter) is not seeded yet.
        case "pages/coop/list/index":
            // MC8-30-1: `topicId` seeds the topic filter; `scope=MERCHANT` is forwarded as the operation scope.
            let listLink = CoopListLink(query)
            // mp-nav r3: pushed (link landing on 首页 or an in-app push): system back instead of a dead 关闭.
            CooperationBrowserView(reader: session.cooperationReader, onClose: nil,
                                   peerReader: session.cooperationFlowReader,
                                   operationScope: listLink.merchantScope ? "MERCHANT" : nil,
                                   initialDirection: listLink.tab == "sent" ? .sent : .received,
                                   topicDestination: { AnyView(SessionTopicDetailView(id: $0, session: session)) },
                                   embedsNavigationStack: false, initialTopicID: listLink.topicID)
                .environment(\.cooperationTopicNearbyDestination, { AnyView(SessionNearbyMerchantsView(session: session, topic: $0)) })
                .environment(\.coopTopicPublishDestination, { scope in
                    AnyView(MPReviewedPageScreen(page: "pages/publish/fabu/index", query: scope.map { ["scope": $0] } ?? [:]).environmentObject(session))
                })
                .id(session.cooperationReader.scope)
        // MC7-32-7: invite-detail `inviteId` + `box`.
        case "pages/coop/invite-detail/index":
            let link = CoopInviteDetailLink(query)
            if let inviteID = link.inviteID {
                CooperationInviteDetailView(key: CooperationInviteKey(id: inviteID, direction: link.box == "sent" ? .sent : .received),
                                            reader: session.cooperationReader, peerReader: session.cooperationFlowReader)
                    // MC8-32-1/-4: 进入项目 and 主题详情 are links on the deep-link entry too.
                    .environment(\.cooperationProjectDestination, { AnyView(SessionTopicDetailView(id: $0, session: session)) })
                    .cyPushedChrome(domain: .merchant)
            } else { unavailable }
        // MC7-31-10 / MC8-31-1: the new-invitation page with the `type` / `toId` / `topicId` presets applied.
        case "pages/coop/invite/index":
            let inviteLink = CoopInviteLink(query)
            CoopFlowNewInvitationView(reader: session.cooperationFlowReader, operationScope: inviteLink?.scope,
                                      initialType: inviteLink?.type,
                                      lockedTarget: inviteLink.flatMap { link in link.toID.map { CoopInviteLockedTarget(type: link.type, toID: $0, name: link.toName ?? "") } },
                                      initialTopicID: inviteLink?.topicID,
                                      originApplyID: inviteLink?.originApplyID)
                .environment(\.coopTopicPublishDestination, { scope in
                    AnyView(MPReviewedPageScreen(page: "pages/publish/fabu/index", query: scope.map { ["scope": $0] } ?? [:]).environmentObject(session))
                })
                .cyPushedChrome(domain: .merchant)
        // flows-g2 (round 3): merchant decor / city-node / game-node MP paths (query-free in MiniProgramPageLink).
        // decor opens 品牌中心 with the same factory and perks / city-node destinations as the merchant tab.
        case "pages/merchant/decor/index":
            MerchantOperationsHomeView(reader: session.merchantOperationsReader,
                                       destinationFactory: { session.merchantOperationsDestination($0, access: $1) })
                .environment(\.merchantPerkTemplatesDestination, {
                    AnyView(MerchantPerkTemplatesHost(reader: session.cooperationFlowReader, executor: coopFlowWrite?.executor()))
                })
                .environment(\.merchantCityNodeHubDestination, { AnyView(session.merchantCityNodeHub()) })
                // MC8-19-1: 看公开主页 previews the store's own public home.
                .environment(\.merchantPublicHomePreview, { owner in
                    AnyView(PublicMerchantHomeView(target: .ownerMemberID(owner), context: session.publicMerchantHomeContext))
                })
                .environment(\.merchantReviewsDestination, {
                    AnyView(MerchantBusinessPage(reader: session.merchantBusinessReader, journal: session.merchantBusinessJournal, query: .reviews(page: 1))
                        .cyPushedChrome(domain: .merchant))
                })
                .id(session.merchantOperationsReader.scope)
                .cyPushedChrome(domain: .merchant)
        case "pages/merchant/decor/gallery/index", "pages/merchant/decor/coop-setting/index", "pages/merchant/decor/ai-npc/index":
            MerchantDecorLinkedPage(reader: session.merchantOperationsReader,
                                    destination: page.contains("/gallery/") ? .gallery : page.contains("/coop-setting/") ? .cooperation : .character,
                                    open: { session.merchantOperationsDestination($0, access: $1) })
                .id(session.merchantOperationsReader.scope)
                .cyPushedChrome(domain: .merchant)
        case "pages/merchant/decor/perks/index":
            MerchantPerkTemplatesHost(reader: session.cooperationFlowReader, executor: coopFlowWrite?.executor())
                .cyPushedChrome(domain: .merchant)
        case "pages/merchant/citynode/index":
            session.merchantCityNodeHub()
                .cyPushedChrome(domain: .merchant)
        case "pages/merchant/citynode/create/index":
            MerchantCityNodeCreateView(service: session.merchantContentService, placeSearch: PublishingMapKitAdapter())
                .id(session.merchantContentService.scope)
                .environment(\.merchantIdentityInactive, session.merchantIdentityInactiveProbe)
                .cyPushedChrome(domain: .merchant)
        case "pages/merchant/game-node/index":
            // The link rule is query-free today, so `activityId` cannot arrive yet: the entry list (选择场次) opens instead.
            if let activityID = queryID(query, "activityId") {
                SessionMerchantGameNodeView(session: session, activityID: activityID)
                    .cyPushedChrome(domain: .merchant)
            } else {
                MerchantGameNodeEntryView(service: session.merchantGameNodeService, topicID: nil)
                    .id(session.merchantContentService.scope)
                    .cyPushedChrome(domain: .merchant)
            }
        default:
            unavailable
        }
    }

    /// Same pages as the `screenBand5` arm of `screen`. Split so this switch type-checks alone.
    @ViewBuilder private var screenBand5: some View {
        switch page {
        case "pages/merchant/coop-center/index":
            session.merchantCoopCenterDestination()
        case "pages/coop/nearby/index":
            // MC8-33-3 (topic/merchantinfo.js:3194,3217): `topicId/topicName` scope the page to that topic (邀请商家).
            SessionNearbyMerchantsView(session: session, topic: positiveID(query["topicId"]).map {
                CoopNearbyTopicContext(topicID: $0, topicName: (query["topicName"] ?? "").removingPercentEncoding ?? query["topicName"] ?? "",
                                       merchantScope: query["scope"] == "MERCHANT") // MP nearby/index.js:179
            })
        case "pages/square/list/index":
            // mp-nav r3: a link lands here as a push on 首页 (system back); no 关闭 that only cleared the old entry sheet,
            // and 登录 opens 我的 like the other landed pages (was a dead `{}`).
            SessionSquareBrowserView(session: session, onClose: nil, onSignIn: { signIn() }, embedsNavigationStack: false)
        case "pages/shezhi/shezhi":
            // B-SZ-12: `?scene=` lands on the Settings row it names (MP shezhi.js:50, 231-244); unknown or
            // unavailable scenes open Settings itself.
            if query["scene"] == "settings-deregister", let coordinator = session.accountComplianceCoordinator {
                AccountComplianceSheet(coordinator: coordinator, destination: .cancellation, market: session.operationalMarket, legalReader: session.legalReader,
                                       showsCloseButton: false)
            } else if query["scene"] == "settings-profile", session.account != nil {
                ProfileEditView(coordinator: session.profileEditCoordinator, sessionRevision: session.contentDetailRevision, categoryReader: session,
                                avatarDependencies: session.profileAvatarDependencies,
                                currentReviewReader: session.profileCurrentReviewReader, nicknameReader: session.profileNicknameReader,
                                savedMedia: session.profileSavedMediaReaders)
            } else if query["scene"] == "settings-feedback" {
                ProfileComplaintDeepLinkScreen(session: session)
            } else if query["scene"] == "settings-likes" {
                MPFavoritesLinkHost(session: session)
                    .id(session.profileFavoritesReader.scope)
            } else if query["scene"] == "settings-identity-picker" {
                // r8 B-SZ-12b (MP scene-registry.js:27 选择要申请的身份): the identity application rows on their own.
                SettingsIdentityPickerHost(session: session)
            } else if query["scene"] == "settings-how-to-play" {
                ProfileGuideHost(reader: session.makeProfileGuideReader(),
                                 makeArticleReader: { session.makeProfileGuideArticleReader($0) },
                                 onOpenDestination: nil, templateReader: session)
                    .id(session.socialAccountReader.identity)
            } else {
                // Settings reads the unread badge owner (NativeChannelNotificationSettingsEntry); the link sheet sits
                // outside the root's badge lifecycle, so it carries its own (no push binding, reads only).
                // mp-nav r3: a landed push, so no own stack / 完成 (system back), like the square and coop pages.
                SettingsView(isPushed: true).environmentObject(session)
                    .modifier(NativeOriginalUnreadBadgeLifecycle(session: session))
            }
        case "pages/shezhi/marketing/index":
            // B-MK-04: 营销消息与优惠券 is a pushed page, so no close button.
            if let coordinator = session.accountComplianceCoordinator {
                AccountComplianceSheet(coordinator: coordinator, destination: .marketing, market: session.operationalMarket,
                                       legalReader: session.legalReader, showsCloseButton: false)
            } else if session.account == nil {
                // B-MK-07-r7: MP marketing/index.wxml:3 login gate — a signed-out link says so and offers 登录.
                CYEmptyState(systemImage: "person.crop.circle.badge.exclamationmark", "compliance.marketing.signedOut",
                             messageIdentifier: "compliance.marketing.signedOut",
                             actionTitle: openSignIn == nil ? nil : "compliance.marketing.signIn",
                             actionIdentifier: "compliance.marketing.signIn", actionStyle: .primary, action: openSignIn)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .cyPageTitle("compliance.marketing")
            } else { unavailable }
        case "pages/gerenziliao/gerenziliao":
            // JSEAT-3: the lobby's 编辑 opens the same own-profile editor as 我的 → 编辑资料.
            // A3-08: `?field=introduction|category` opens that editor after the first load.
            // MP gerenziliao.wxml:3 cy-access-gate kind="login": signed out, the editor's own sign-in state shows
            // (its coordinator identity is nil without an account), not 该页面暂未开放.
            ProfileEditView(coordinator: session.profileEditCoordinator, sessionRevision: session.contentDetailRevision, categoryReader: session,
                            avatarDependencies: session.profileAvatarDependencies,
                            currentReviewReader: session.profileCurrentReviewReader, nicknameReader: session.profileNicknameReader,
                            savedMedia: session.profileSavedMediaReaders, initialField: query["field"])
        case "pages/mylike/mylike":
            // A6 / X1: 我的收藏 from a link, with the same readers the 我的 page passes.
            // A4-09-r7: topic and post taps use the same favourite navigation owners as 我的 (AccountView).
            MPFavoritesLinkHost(session: session)
                .id(session.profileFavoritesReader.scope)
        case "pages/addressinfo/addressinfo":
            // X1: the participant form; `?id=` edits that participant. Pushed: no nested NavigationStack (mp-nav r3).
            Group {
                if let id = reviewedID(query) {
                    ParticipantFormView(id: id, reader: session.participantReader, coordinator: session.participantCoordinator,
                                        boundPhoneLoader: { await session.participantBoundPhone() })
                } else {
                    ParticipantFormView(reader: session.participantReader, coordinator: session.participantCoordinator,
                                        boundPhoneLoader: { await session.participantBoundPhone() })
                }
            }
        case "pages/shezhi/about/index":
            SettingsAboutView(market: session.operationalMarket, appInformation: .current(), legalReader: session.legalReader)
        case "pages/address/address":
            // A5-02: the link gets the same coordinator as 我的 › 参与人信息, so add / edit / delete stay available.
            ProfileParticipantsView(reader: session.participantReader, coordinator: session.participantCoordinator,
                                    boundPhoneLoader: { await session.participantBoundPhone() })
        case "subpackageA/pages/myproject/index", "subpackageMember/mytemplate/mytemplate":
            SubscribeMessageProjectsEntry(session: session, entryScope: releasedPublishScope(query["scope"]))
        case "subpackageMember/order/order":
            // Round 4: MP order.js:20-21 redirects to myproject?scope=MERCHANT.
            if PlayerLaunch.merchantCenterEnabled, session.account?.effectiveRole == "merchant" { SubscribeMessageProjectsEntry(session: session, entryScope: "MERCHANT") }
            // MP order.js:24-28: `?detailId=` opens that order's detail (the profile page links orders this way).
            else if let id = reviewedID(query, key: "detailId") { SessionOwnedOrderDetailView(session: session, id: id) }
            else { SessionOwnedOrdersView(session: session) }
        case "subpackageMember/signup/index", "subpackageMember/signupInfo/signupInfo", "subpackageMember/signupInfo2/signupInfo2":
            // One shared wallet host: 开始游戏, pending orders, sign-in; `focusId` lands on that registration.
            SessionTicketWalletHost(isPushed: true, focusTopicID: reviewedID(query, key: "topicId"),
                                    focusRegistrationID: reviewedID(query, key: "focusId"))
                .environmentObject(session)
        case "subpackageMember/mycanyuinfo/mycanyuinfo":
            if let id = reviewedID(query) { SessionParticipationDetailHost(id: id).environmentObject(session) } else { unavailable }
        case "subpackageMember/character/index":
            if let id = reviewedID(query, key: "topicId") {
                PlayerJourneyRouteDestination(route: .characterCard(topicID: id, activityID: nil)).environmentObject(session)
            } else { unavailable }
        case "subpackageMember/mycanyu/mycanyu":
            SessionPlayerJourneyView(destination: .participations).environmentObject(session)
        case "subpackageMember/myinvite/myinvite":
            SocialInviteHistoryView(reader: session.profileInviteHistoryReader, squareReader: session.squareReader, actions: session.socialActionCoordinator, onSignIn: openSignIn)
        case "subpackageMember/report-mine/index":
            SquareReportProgressView(session: session)
        case "subpackageMember/appeal-mine/index":
            MemberScoreAppealListView(session: session)
        case "subpackageMember/invoice/index":
            // FIN-11-1: `invoice/index?id=` opens that application (MP invoice/index.js onLoad); the bare path is the history list.
            if let id = reviewedID(query) {
                invoice { InvoiceLaunchDetailView(model: $0, applicationID: Int64(id), onSignIn: signIn) }
            } else {
                invoice { InvoiceLaunchHistoryView(model: $0, onSignIn: signIn) }
            }
        case "subpackageMember/invoice-detail/index":
            if let id = reviewedID(query) {
                invoice { InvoiceLaunchDetailView(model: $0, applicationID: Int64(id), onSignIn: signIn) }
            } else {
                // R7-MEM-12-1: MP `cy-empty kind="missing-param"` + 返回, not the generic unavailable placeholder.
                MemberMissingLinkState(identifier: "invoiceDetail.missing")
            }
        case "subpackageMember/invoice-apply/index":
            invoice { InvoiceLaunchApplyView(model: $0, onSignIn: signIn) }
        case "subpackageMember/invoice-titles/index":
            invoice { InvoiceLaunchTitlesView(model: $0, onSignIn: signIn) }
        case "subpackageMember/invoice-title-edit/index":
            // MP invoice-title-edit/index.js:45-51: `?id=` edits that saved title instead of creating a new one.
            if let id = reviewedID(query) { invoice { InvoiceLaunchTitleEditLink(model: $0, titleID: Int64(id), onSignIn: signIn) } }
            else { invoice { InvoiceLaunchTitleEditor(model: $0, title: nil, onSignIn: signIn) } }
        default:
            unavailable
        }
    }

    /// Same pages as the `screenBand6` arm of `screen`. Split so this switch type-checks alone.
    @ViewBuilder private var screenBand6: some View {
        switch page {
        case "subpackageMember/points-history/index":
            PassMarketPointsBridge.destination(for: session)()
        case "subpackageMember/coupon-wallet/index", "subpackageMember/coupon-qr/index":
            // coupon-qr needs the owner-scoped coupon selection to mint a code. The link lands on the wallet, which
            // pushes the code once the owner's list holds that history id unused (R7-MEM-9-1); otherwise the list stays.
            AccountCollectionCouponsView(reader: session.accountCollectionReader,
                                         focusHistoryID: page.hasSuffix("coupon-qr/index")
                                            ? (reviewedID(query, key: "couponHistoryId") ?? reviewedID(query, key: "historyId") ?? reviewedID(query))
                                            : nil)
        case "subpackageMember/free-explore/index":
            freeExplore
        case "subpackageMember/complaint/index":
            ProfileComplaintDeepLinkScreen(session: session)
        case "subpackageMember/orient-score/index":
            if let topic = reviewedID(query, key: "topicId") {
                OrientScoreDeepLinkScreen(session: session, topicID: topic, activityID: reviewedID(query, key: "activityId") ?? 0,
                                          sessionID: reviewedID(query, key: "sessionId"))
            } else { unavailable }
        case "subpackageMember/report-detail/index":
            if let id = reviewedID(query, key: "reportId") {
                MemberReportProgressDeepLinkScreen(reportID: Int64(id), session: session)
            } else {
                // MP report-detail/index.wxml:10: no reportId is the missing-param state 链接已失效 with 返回.
                MemberMissingLinkState(identifier: "reportDetail.missing")
            }
        case "subpackageMember/coupon/coupon", "subpackageMember/couponInfo/couponInfo":
            // R7-MEM-10-1: coupon.js `operationScope = options.scope === 'MERCHANT' ? 'MERCHANT' : ''`.
            SessionCouponManagementView(scope: query["scope"] == "MERCHANT" && PlayerLaunch.merchantCenterEnabled ? .merchant : .player) // Lane G.environmentObject(session)
        case "subpackageMember/tixian/tixian":
            // Owner 2026-12-01 (v1 without IAP): withdrawals are off; the apply page shows the history (read-only) instead.
            if WalletPayoutCapability.isOn {
                WithdrawalSupportLandingView(reader: session.walletHistoryReader)
            } else {
                WithdrawalHistoryView(reader: session.walletHistoryReader, domain: .player, onSignIn: openSignIn)
            }
        case "subpackageMember/tixianjilu/tixianjilu", "pages/coop/withdraw/records/index":
            WithdrawalHistoryView(reader: session.walletHistoryReader,
                                  domain: page == "pages/coop/withdraw/records/index" || query["theme"] == "merchant" ? .merchant : .player, // tixianjilu.js:9 ?theme=merchant
                                  onSignIn: openSignIn)
        case "pages/coop/withdraw/index":
            CoopWithdrawNoticeView(isSignedIn: session.account != nil)
        case "pages/userinfo/userinfo":
            // A2-01: MP share links use `userId`; `id` is the older key. `tab` picks the first tab (A2-06).
            if let id = positiveID(query["userId"]) ?? reviewedID(query) {
                // r9 A2-02b / A2-10: a merchant subject swaps to the public merchant home (+ 发起合作 for visitors).
                R9MerchantAwareProfileHost(session: session, memberID: id) {
                    SocialPublicProfileView(memberID: id, reader: session.socialAccountReader, squareReader: session.squareReader,
                                            actions: session.socialActionCoordinator, initialTab: query["tab"])
                        .environment(\.socialConversationDestination, session.socialConversationDestination) // A2-03 发消息
                        // QA-165: the 举报 sheet reads this context; without it a signed-in viewer was told to sign in.
                        .environment(\.ugcSafetyContext, session.makeUGCSafetyContext())
                }
            } else { MPUserInfoMissingView() }
        case "subpackageRoam/history/index":
            if session.account == nil {
                // r7 history #1: MP history/index.wxml cy-access-gate kind="login" — 登录后查看 + 登录, no list for guests.
                CYEmptyState(systemImage: "person.crop.circle.badge.exclamationmark", "roam.history.signedOut",
                             messageIdentifier: "roam.history.signedOut",
                             actionTitle: openSignIn == nil ? nil : "auth.signIn",
                             actionIdentifier: "roam.history.signIn", actionStyle: .primary, action: openSignIn)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .cyPageTitle("roam.experience.history")
            } else {
                RoamHistoryView(reader: session.roamExperienceReader, toolsReader: session.roamPassportToolsReader, privateToolsReader: session.roamPrivateToolsReader)
            }
        case "subpackageRoam/nearby/index":
            SessionRoamNearbyTeamsView(onSignIn: openSignIn).environmentObject(session)
        case "subpackageRoam/my-teams/index":
            // RTEAMS-1: a topic team card opens 本场招募 by owner; otherwise the 我的队伍 tab.
            if let ownerID = positiveID(query["ownerId"]), let ownerType = positiveID(query["ownerType"]), ownerType <= 2 {
                OrientLobbyTeamsView(ownerType: ownerType, ownerID: ownerID, scopeTitle: query["scope"]).environmentObject(session)
            } else {
                SessionRoamNearbyTeamsView(initialTab: query["tab"] == "open" ? 2 : 1, onSignIn: openSignIn).environmentObject(session)
            }
        case "subpackageRoam/official-routes/index":
            if let reader = session.officialRouteReader { OfficialRouteListView(reader: reader) } else { unavailable }
        case "subpackageTools/capsule/index":
            RoamCapsuleView(tools: session.roamPrivateToolsReader)
        case "subpackageTools/exploration-goals/index":
            RoamExplorationGoalsView(tools: session.roamPrivateToolsReader)
        case "subpackageTools/exploration-export/index":
            RoamExplorationExportView(tools: session.roamPrivateToolsReader)
        case "subpackageTools/anniversary/index":
            RoamAnniversaryView(reader: session.roamPassportToolsReader)
        case "subpackageTools/monthly-recap/index":
            RoamMonthlyRecapView(reader: session.roamPassportToolsReader)
        default:
            unavailable
        }
    }


    @Environment(\.clubBadgeHostFactory) private var badgeHost

    private func clubDetail(_ id: Int, tab: ClubDetailTab?, postID: Int? = nil, autoScan: Bool = false) -> some View {
        ClubDetailView(id: id, reader: session, onSignIn: { signIn() }, actionCoordinator: session.clubActionCoordinator,
                       management: session.clubManagementContext, community: session.clubCommunityContext,
                       publicRoster: session.clubPublicRosterReader, requestedTab: tab, focusPostID: postID, autoScan: autoScan)
    }

    /// CLB-detail-11: keep the share card only when it names this topic.
    private func ticketSource(_ topicID: Int, _ query: [String: String]) -> TopicClubShareLink? {
        guard let clubID = reviewedID(query, key: "sourceClubId") else { return nil }
        let raw = query["clubCode"]?.trimmingCharacters(in: .whitespacesAndNewlines)
        let code = raw.flatMap { value -> String? in
            guard (1...64).contains(value.unicodeScalars.count),
                  value.unicodeScalars.allSatisfy({ $0.value >= 32 && $0.value != 127 }) else { return nil }
            return value
        }
        return TopicClubShareLink(topicID: topicID, sourceClubId: clubID, clubCode: code)
    }

    private var ownedClubs: some View {
        ClubOwnedView(reader: session, onSignIn: { signIn() }, actionCoordinator: session.clubActionCoordinator,
                      management: session.clubManagementContext, community: session.clubCommunityContext,
                      publicRoster: session.clubPublicRosterReader)
    }

    /// Club governance screens carry the same environment the 管理 workspace sheet sets.
    @ViewBuilder private func clubGovernance<Content: View>(@ViewBuilder _ content: (ClubGovernanceContext) -> Content) -> some View {
        if let g = session.clubManagementContext.governance {
            content(g)
                .environment(\.clubEnrollmentProfile, g.enrollmentProfile)
                .environment(\.clubOwnerRefundCoordinator, g.ownerRefund)
                .environment(\.clubOpsTimeFactory, g.opsTimeFactory)
                .environment(\.clubCustomerTopics, g.customerTopics)
                .environment(\.clubStoryTemplates, g.storyTemplates)
                .environment(\.clubTerminalSessions, g.terminalSessions)
                .environment(\.clubOwnerFunds, g.ownerFunds)
        } else { unavailable }
    }

    @ViewBuilder private func clubRead(_ operation: ClubGovernanceRead, _ scope: ClubGovernanceScope, needsClub: Bool) -> some View {
        // CLB-r8-roles-01 (fix-r8-club): a club page link without its clubId is the MP missing-param state
        // (roles wxml:11 链接已失效 + 返回), not the generic unavailable placeholder.
        if needsClub && scope.clubID == nil { MemberMissingLinkState(identifier: "club.\(operation.rawValue).missing") } else {
            clubGovernance { g in ClubGovernanceReadView(operation: operation, scope: scope, identity: session.clubIdentity, access: g.access, coordinator: g.coordinator) }
        }
    }

    @ViewBuilder private func clubOperations(_ target: ClubOperationsTarget) -> some View {
        let management = session.clubManagementContext
        if let operations = management.operations {
            ClubOperationsWorkspaceView(target: target, identity: session.clubIdentity, access: operations.access, coordinator: operations.coordinator, hostApplication: management.governance)
        } else { unavailable }
    }

    /// Merchant publish scope is a merchant-center entry. Release drops `MERCHANT` and keeps any other scope.
    private func releasedPublishScope(_ scope: String?) -> String? {
        if scope == "MERCHANT", !PlayerLaunch.merchantCenterEnabled { return nil }
        return scope
    }

    /// MP `fabu?id=&mode=&scope=&clubId=` (C-F11): `id` loads that topic's edit-detail; otherwise a new topic in the
    /// chosen mode. `scope=MERCHANT` only applies to a merchant account; the server still checks every write.
    /// Round 4 flow (MP topic-use-flow.js `openDraft`): a copied template draft opens `pages/publish/fabu/index?id=&scope=`.
    private var topicDraftEditorDestination: (Int, String?) -> AnyView {
        { [session] topicID, scope in
            var draftQuery = ["id": String(topicID)]
            if let scope { draftQuery["scope"] = scope }
            return AnyView(MPReviewedPageScreen(page: "pages/publish/fabu/index", query: draftQuery).environmentObject(session))
        }
    }
    @ViewBuilder private var topicEditor: some View {
        let owner: ProjectEditOwner = releasedPublishScope(query["scope"]) == "MERCHANT" && session.account?.effectiveRole == "merchant" ? .merchant : .personal
        if let topicID = positiveID(query["id"]) {
            if let target = ProjectEditRemoteTarget(topicID: topicID, owner: owner, readerScope: session.creatorContentReader.scope),
               let coordinator = session.projectEditor(target: target) {
                ProjectEditView(coordinator: coordinator, sessionRevision: session.sessionRevision,
                                publisherClient: session.publisherLifecycleContext?.client,
                                publisherHost: { AnyView(SessionPublisherLifecycleView(session: session, resource: $0)) })
                    .id(target.id + ":" + session.projectEditorContextID)
            } else {
                CYEmptyState(systemImage: "exclamationmark.arrow.triangle.2.circlepath", "projectRemote.stale", messageIdentifier: "projectRemote.stale")
            }
        } else {
            let product: ProjectEditProduct = query["mode"] == "2" ? .freeExplore : .city
            ProjectEditView(coordinator: session.projectEditor(product: product, owner: owner), sessionRevision: session.sessionRevision,
                            seed: topicSeed(product: product, owner: owner),
                            publisherClient: session.publisherLifecycleContext?.client,
                            publisherHost: { AnyView(SessionPublisherLifecycleView(session: session, resource: $0)) },
                            cloudDraftProjectsHost: { AnyView(SessionCreatorProjectsView(session: session)) })
                .id(session.projectEditorContextID)
        }
    }

    /// `clubId` preselects the club the MP locks for a club topic; nil keeps the plain new draft.
    private func topicSeed(product: ProjectEditProduct, owner: ProjectEditOwner) -> ProjectEditDraft? {
        guard let clubID = positiveID(query["clubId"]) else { return nil }
        var draft = ProjectEditDraft(product: product); draft.owner = owner; draft.clubID = clubID
        return draft
    }

    /// Same flag read as `SessionRootView.roamFeatureFlags`. The `return` stays out of the view builder.
    private func roamFeatureFlags() async -> LaunchFeatureFlags {
        guard let reader = session.g6FeatureFlagsReader() else { return .allOff }
        if case .loaded(let flags) = await reader.load(token: session.g6Token()) { return flags }
        return .allOff
    }

    private var roam: some View {
        RoamBrowserView(reader: session.roamReader, nearbyEventsReader: session.roamNearbyEventsReader, nearbyPlayersReader: session.roamNearbyPlayersReader,
                        onChooseArea: {}, onOpenAccount: { openSignIn?() }, experienceReader: session.roamExperienceReader, albumMetadataReader: session.roamAlbumMetadataReader,
                        tileMemoryReader: session.roamTileMemoryReader, sessionFactReader: session.roamSessionFactReader,
                        // 1.0: the native territory and dice game is not served (CheinUnservedFeature.territoryGame). Both
                        // destinations go, or the menu would fall back to 城市经营, which reads the same unserved board.
                        cityDestination: CheinUnservedFeature.territoryGame.isShown ? { () -> AnyView in AnyView(SessionCityPlayerView().environmentObject(session)) } : nil,
                        territoryDestination: CheinUnservedFeature.territoryGame.isShown ? { () -> AnyView in AnyView(SessionRoamTerritoryView().environmentObject(session)) } : nil,
                        // r7 residual P2: the reviewed roam host hands 登录 to its team pages too (RNEAR-5).
                        nearbyTeamsDestination: { AnyView(SessionRoamNearbyTeamsView(onSignIn: openSignIn).environmentObject(session)) },
                        stampDestination: { AnyView(SessionRoamStampCameraView().environmentObject(session)) },
                        liveDestination: { AnyView(RoamLiveSessionView(controller: session.makeRoamLiveSessionController(), localHistoryReader: session.roamExperienceReader, albumMetadataReader: session.roamAlbumMetadataReader, tileMemoryReader: session.roamTileMemoryReader, featureFlags: { await roamFeatureFlags() }).environment(\.inGameChannelHost, session.inGameChannelHost).environment(\.roamOfficialArrival, RoamOfficialArrivalDeps(reader: session.officialEventReader, actions: session.officialActionCoordinator)).environment(\.roamRunnerActions, session.roamRunnerActions).environment(\.roamPresenceVisibility, { [weak presenceOwner = session] in await presenceOwner?.setRoamPresenceVisibility(sessionID: $0, visible: $1) }).environment(\.roamClearLocal, { [weak clearOwner = session] in clearOwner?.clearRoamLocalHistory() ?? false }).environment(\.roamDiscoverDestinations, session.roamDiscoverDestinations).environment(\.roamFinishedRecordsArchive, RoamFinishedRecordsUpload.install(on: session))) },
                        posterDestination: { AnyView(SessionRoamPosterView(node: $0).environmentObject(session)) },
                        eventDestination: { target in
                            switch target {
                            case .activity(let id):
                                return AnyView(ActivityDetailView(id: id, reader: session, playReaderForActivity: { session.playReader(for: .activity($0)) }, registrationEnabled: true))
                            case .topic(let id):
                                return AnyView(SessionTopicDetailView(id: id, session: session))
                            }
                        },
                        nearbyEventDestination: { AnyView(RoamNearbyEventsDetailHost(target: $0, session: session)) },
                        playerProfileDestination: { memberID in
                            AnyView(SocialPublicProfileView(memberID: memberID, reader: session.socialAccountReader, squareReader: session.squareReader, actions: nil))
                        },
                        couponWalletDestination: session.makeRoamCouponWalletDestination(reader: session.roamReader),
                        officialRouteReader: session.officialRouteReader, mediaScope: session.platformConsumers.scope,
                        makeExternalMaps: session.platformConsumers.mapsFactory, entryReader: session.roamEntryNearbyReader,
                        entryTeams: { await session.roamEntryTeams(area: $0) },
                        myTeamsDestination: { AnyView(SessionRoamNearbyTeamsView(initialTab: 1, onSignIn: openSignIn).environmentObject(session)) },
                        nearbyTeamDestination: { AnyView(SessionRoamNearbyTeamsView(focusTeamID: $0, onSignIn: openSignIn).environmentObject(session)) },
                        toolsReader: session.roamPassportToolsReader, passportToolsReader: session.roamPassportToolsReader,
                        privateToolsReader: session.roamPrivateToolsReader,
                        anniversaryRouteDestination: { topicID in
                            guard let id = Int(topicID), id > 0, String(id) == topicID else { return AnyView(TopicIssueView(issue: .unavailable)) }
                            return AnyView(SessionTopicDetailView(id: id, session: session))
                        },
                        locationSettings: RoamSystemLocationSettingsProvider(),
                        featureFlags: { await roamFeatureFlags() })
            .environment(\.roamPOIActions, session.makeRoamPOIActions())
            .environment(\.roamReceivedStampReader, session.roamReceivedStampReader)
            .environment(\.roamPassportHistoryReader, session.roamPassportHistoryReader)
            .environment(\.roamPlaceExtrasProvider, { poiID in poiID > 0 ? RoamPlaceExtrasProduction(poiID: poiID, session: session) : nil })
            .environment(\.inGameChannelHost, session.inGameChannelHost)
    }

    /// mp-nav r3: MP switchTab / reLaunch from a page that may be pushed on 首页 or shown in the entry sheet.
    private func leaveForTab(_ tab: RootTab) {
        session.dismissNativeEntry()
        dismissPage()
        if rootTabSwitch.isAvailable { rootTabSwitch(tab) }
    }

    /// PC-C-3-1 / X7: 登录 is never a dead `{}`. mp-states r3: it opens the sign-in sheet (`entrySignIn`); a host
    /// without that sheet leaves the link and opens 我的.
    private func signIn() {
        if rootSignIn.isAvailable { entrySignIn(); return }
        session.dismissNativeEntry()
        if rootTabSwitch.isAvailable { rootTabSwitch(.mine) }
    }

    @ViewBuilder private func invoice<V: View>(@ViewBuilder _ make: (InvoiceLaunchPresentation) -> V) -> some View {
        // QA-215: invoices need an account; a guest is asked to sign in instead of 该页面暂未开放.
        if let model = session.makeInvoiceLaunchPresentation() { make(model) } else if session.account == nil { CYSignInRequiredState(identifier: "invoice.signIn") } else { unavailable }
    }

    /// `free-explore?registrationId=` opens that order (its 自由探索权益 entry hosts the bundle read);
    /// `?topicId=` shows the bundle catalog (MKT-7-1, MP `loadEntry` catalog read) with a way to the topic;
    /// `?requestId=` (purchase receipt) resolves to that order. No valid id is the MP missing-param state with 返回.
    @ViewBuilder private var freeExplore: some View {
        if let id = reviewedID(query, key: "registrationId") {
            // R8-MEM-7-1: mount the session-owned detail so the bundle provider reaches 自由探索权益.
            SessionOwnedOrderDetailView(session: session, id: id)
        } else if let id = reviewedID(query, key: "topicId") {
            FreeExploreTopicCatalogScreen(topicID: id, session: session, onSignIn: signIn)
        } else if let request = query["requestId"], FreeExploreReceiptResolveScreen.isValid(request) {
            // MKT-7-1: the purchase receipt resolves to that order's bundle detail (MP `loadEntry` receipt read).
            FreeExploreReceiptResolveScreen(requestID: request, session: session, onSignIn: signIn)
        } else {
            MemberMissingLinkState(identifier: "freeExplore.missing")
        }
    }

    private var unavailable: some View {
        RouteUnavailableState()
    }
}

/// Canonical positive decimal id for a named query key (already checked by `MiniProgramPageLink`).
/// PLAYC-r7-1: the sanitized `inviteCode` of a play link (same rule as the retired circle link).
private func playLinkInviteCode(_ query: [String: String]) -> String? {
    if case .play(_, let inviteCode, _) = PlayCircleLegacyLink.resolve(query) { return inviteCode }
    return nil
}

private func positiveID(_ text: String?) -> Int? {
    guard let text, text.utf8.count <= 18, text.utf8.allSatisfy({ (48...57).contains($0) }),
          let value = Int(text), value > 0, String(value) == text else { return nil }
    return value
}

/// Canonical positive decimal id, the same shape `MiniProgramPageLink` already required.
/// MP club pages read `clubId` first and fall back to `id`.
private func clubQueryID(_ query: [String: String]) -> Int? { queryID(query, "clubId") ?? reviewedID(query) }

private func queryID(_ query: [String: String], _ key: String) -> Int? {
    guard let text = query[key], text.utf8.count <= 18, text.utf8.allSatisfy({ (48...57).contains($0) }),
          let value = Int(text), value > 0, String(value) == text else { return nil }
    return value
}

/// R7-PC-B3-3, MP merchantapply index.wxml:61-64: 承接标的 = nodeName, then "topicName · chapterName". Only the names the link carries.
private func merchantApplyTarget(_ query: [String: String]) -> [String]? {
    func clean(_ key: String) -> String? {
        guard let raw = query[key]?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        return String(raw.prefix(80))
    }
    let node = clean("nodeName"), topic = clean("topicName"), chapter = clean("chapterName")
    let route = [topic, chapter].compactMap { $0 }.joined(separator: " · ")
    let lines = [node, route.isEmpty ? nil : route].compactMap { $0 }
    return lines.isEmpty ? nil : lines
}

private func reviewedID(_ query: [String: String], key: String = "id") -> Int? {
    guard let text = query[key], text.utf8.count <= 18, text.utf8.allSatisfy({ (48...57).contains($0) }),
          let value = Int(text), value > 0, String(value) == text else { return nil }
    return value
}

/// PC-A-1-8: a link to a tab root performs the tab switch once and draws nothing.
private struct MPTabHandoff: View {
    let perform: @MainActor () -> Void
    @State private var done = false
    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .onAppear { guard !done else { return }; done = true; perform() }
    }
}


/// A4-09-r7: `pages/mylike/mylike` from a link. Same readers, selection guards and destinations as
/// 我的 › 我的收藏 (AccountView), so 主题 and 帖文 taps open their detail instead of doing nothing.
@MainActor private struct MPFavoritesLinkHost: View {
    @ObservedObject var session: AppSession
    @State private var savedTopicOwner = ProfileFavoriteTopicNavigationOwner()
    @State private var savedPostOwner = ProfileFavoriteNavigationOwner()
    var body: some View {
        let reader = session.profileFavoritesReader
        AccountCollectionFavoritesView(reader: reader, onOpenTopic: { id in
            guard let selected = reader.selectTopic(id, renderedScope: reader.scope) else { return }
            _ = savedTopicOwner.open(selected, scope: reader.scope)
        }, onOpenPost: { route in
            guard let selected = reader.selectPost(route, renderedScope: reader.scope) else { return }
            _ = savedPostOwner.open(selected, scope: reader.scope)
        }, favoriteRemoval: session.makeProfileFavoriteRemovalController(scope: reader.scope),
           communityGate: session.squareReader)
            .environment(\.topicUnlikeController, session.makeTopicUnlikeController())
            .background {
                ProfileFavoriteTopicNavigationLayer(owner: savedTopicOwner) { selected in
                    ProfileFavoriteTopicDestination(selection: selected, session: session, navigationOwner: savedTopicOwner,
                        makeReader: { session.makeProfileFavoriteTopicReader(selected) }).id(selected.id).cyPushedChrome()
                }
                ProfileFavoriteNavigationLayer(owner: savedPostOwner) { selected in
                    ProfileFavoriteDetailDestination(selection: selected,
                        makeReader: { session.makeProfileFavoriteDetailReader(selected) },
                        accountReader: session.socialAccountReader, actions: session.socialActionCoordinator)
                        .id(selected.id)
                        .cyPushedChrome()
                }
            }
            .onChange(of: session.profileFavoritesReader.scope) { _, scope in
                savedPostOwner.updateScope(scope); savedTopicOwner.updateScope(scope)
            }
    }
}

/// Builds the one lineup row a partner deep link names, through the public pricing-preview decoder (the row init is
/// Core-internal). `toType` is `club` or `merchant`.
enum PublisherPartnerLink {
    static func lineup(type: String?, id: Int?) -> PublisherLineup? {
        guard let type = type?.trimmingCharacters(in: .whitespacesAndNewlines), ["club", "merchant"].contains(type),
              let id, id > 0 else { return nil }
        let row: ProjectEditJSON = .object(["toType": .string(type), "toId": .number(Decimal(id))])
        return (try? PublisherPricingPreview(.object(["priceMin": .number(0), "lineup": .array([row])])))?.lineup.first
    }
}

/// CLB-r7-D-05 (fix-r3-club-b round 4): MP club/workbench without an id redirects to `detail?owner=1&tab=manage`;
/// with exactly one owned club the MP opens that club, not a list. The read runs once; the owned list keeps its own
/// sign-in, empty and failure states, so any other outcome shows it unchanged.
private struct ClubSingleOwnedEntry<Reader: ClubReading & ObservableObject, Single: View, Fallback: View>: View {
    @ObservedObject var reader: Reader
    let single: (Int) -> Single
    let fallback: () -> Fallback
    private enum Resolution: Equatable { case single(Int), list, failed }
    @State private var resolved: Resolution?
    @State private var attempt = 0
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Group {
            switch resolved {
            case .single(let id)?: single(id)
            case .list?: fallback()
            case .failed?:
                // CLB-workbench-03 (MP workbench wxml:9-15): a failed owned-clubs read is 没能进入俱乐部管理 + 重试进入,
                // not a silent fallback to the list.
                // CLB-r11-workbench-01 (MP wxml:9-15, js:33): the description and a second 返回俱乐部 (onBack).
                ContentUnavailableView {
                    Label("club.workbench.enterFailed", systemImage: "exclamationmark.triangle")
                } description: {
                    Text("club.workbench.enterFailedDetail")
                } actions: { CYStateActions {
                    Button("club.workbench.retryEnter") { resolved = nil; attempt += 1 }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("club.workbench.retryEnter")
                    Button("club.workbench.backToClub") { dismiss() }
                        .accessibilityIdentifier("club.workbench.backToClub")
                } }
                .accessibilityIdentifier("club.workbench.enterFailed")
            case nil:
                CYSkeleton(variant: .row, label: "cy.state.loading")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .task(id: attempt) {
            guard resolved == nil else { return }
            do {
                let rows = try await reader.clubOwned()
                if rows.count == 1, let only = rows.first { resolved = .single(only.id) } else { resolved = .list }
            } catch {
                guard !Task.isCancelled else { return }
                // Signed out keeps the owned list, which owns the sign-in state.
                resolved = reader.clubIdentity.isSignedIn ? .failed : .list
            }
        }
    }
}

/// CLB-enroll-08 (MP enroll/index.js:198-218): 报名名册 without a clubId uses the first owned club; none →
/// 还没有可管理的俱乐部 with 成为俱乐部主理人后，可在这里查看报名名册; a failed read → 俱乐部权限数据暂时不可用 + 重新加载.
private struct ClubFirstOwnedEntry<Reader: ClubReading & ObservableObject, Content: View>: View {
    @ObservedObject var reader: Reader
    let content: (Int) -> Content
    private enum Resolution: Equatable { case club(Int), none, failed }
    @State private var resolved: Resolution?
    @State private var attempt = 0

    var body: some View {
        Group {
            switch resolved {
            case .club(let id)?: content(id)
            case .none?:
                ContentUnavailableView("club.enroll.noOwned", systemImage: "person.3",
                                       description: Text("club.enroll.noOwned.detail"))
                    .accessibilityIdentifier("club.enroll.noOwned")
            case .failed?:
                ContentUnavailableView {
                    Label("club.enroll.ownedFailed", systemImage: "exclamationmark.triangle")
                } actions: { CYStateActions {
                    Button("action.reload") { resolved = nil; attempt += 1 }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                } }
                .accessibilityIdentifier("club.enroll.ownedFailed")
            case nil:
                CYSkeleton(variant: .row, label: "cy.state.loading")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .task(id: attempt) {
            guard resolved == nil else { return }
            do {
                let rows = try await reader.clubOwned()
                if let first = rows.first { resolved = .club(first.id) } else { resolved = Resolution.none }
            } catch {
                guard !Task.isCancelled else { return }
                resolved = .failed
            }
        }
    }
}

/// mp-settings r3: MP pages/userinfo/userinfo.wxml:7-14 — without a user id the page keeps its 个人主页 title and shows
/// cy-empty kind="missing-param" (链接已失效) with 返回.
private struct MPUserInfoMissingView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ContentUnavailableView {
            Label("userinfo.missing.title", systemImage: "info.circle")
        } actions: { CYStateActions {
            Button("userinfo.missing.back") { dismiss() }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .accessibilityIdentifier("userinfo.missing.back")
        } }
        .accessibilityIdentifier("userinfo.missing")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .playerPaperCanvas()
        .cyPageTitle("userinfo.title")
    }
}
