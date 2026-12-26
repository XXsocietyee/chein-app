import SwiftUI

/// Root services for the native player UI (12-17). The old `SessionRootView` (retired b5040145e) injected these into
/// every screen; `NativeSessionRoot` lost them, so URL/universal-link intake, the launch consent gate, session expiry,
/// pay / withdrawal / verification-code factories and the private-presentation lifetimes were missing (contract
/// triage, PR #479). This carries the old chain1–chain4 environment wiring over unchanged, plus those root hooks.
/// Tab-UI-specific parts (area picker) are not ported: the native router owns navigation now. URL and Universal Link
/// intake, deep-link replay and the native-entry landing sheet live in `NativeSessionLinkIntake`.
@MainActor struct NativeSessionServices: ViewModifier {
    @ObservedObject var session: AppSession
    @Environment(\.scenePhase) private var personalShareScenePhase
    @State private var pastFirstFrame = false
    @State private var reachability = NetworkReachability()

    func body(content: Content) -> some View {
        chain4(chain3(chain2(chain1(content))))
            .offlineCapsule(reachability)
            // allin9 root (3): offline writes go out on reconnect, for the account that made them; no second banner.
            .modifier(SessionOfflineWriteReplay(reachability: reachability, session: session))
            // allin9 root (8): the session's photo picker presents from here, as from the old root (b5040145e). Without it
            // 换头像 on profile-edit and the chat's photo picker fail before the system picker opens.
            .background {
                if session.account != nil { RetainedImagePresenterHost(host: session.retainedImagePickerHost).frame(width: 0, height: 0) }
            }
            .onAppear {
                reachability.start()
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--e2e-force-offline") {
                    reachability.setSimulatedOffline(true)
                }
                #endif
                session.setPrivateHomePresentationActive(true)
                session.setOwnerDraftPresentationActive(true)
                session.setWorkshopOwnedPresentationActive(true)
            }
            .onDisappear {
                session.setPrivateHomePresentationActive(false)
                session.setOwnerDraftPresentationActive(false)
                session.setWorkshopOwnedPresentationActive(false)
            }
            .onChange(of: session.account?.id, initial: true) { _, id in
                if id != nil { session.recordUsage(.appOpened) }
            }
            .usageConsentLaunchGate(signedIn: session.account != nil, market: session.operationalMarket, onDecline: {},
                                    onSettled: { CheinAgeRangeLive.start() })
            .sessionExpiryNotice(session: session, onContinueAsGuest: {})
    }

    private func chain1<V: View>(_ v: V) -> some View {
        v
        .environment(\.merchantCityNodeHubDestination, { AnyView(session.merchantCityNodeHub()) })
        .environment(\.merchantGameNodeDestination, { $1.view(service: $0) })
        .environment(\.merchantCityTemplateHandoffFactory, {
            .init(reader: session.merchantOperationsReader, imageHost: session.retainedMerchantImages,
                  templateAssistFactory: { session.merchantTemplateAssistFlow(coordinator: $0) })
        })
        .environment(\.merchantCustomerContactFactory, { session.merchantCustomerContactFlow($0, sourceIsCurrent: $1) })
        .environment(\.personalLocationShareHost, pastFirstFrame ? session.personalLocationShareHost : nil)
        .task {
            await ColdStartAfterFirstFrame.waitUntilOpen()
            pastFirstFrame = true
        }
        .onChange(of: pastFirstFrame) { _, ready in
            guard ready else { return }
            session.personalLocationShareHost.sceneChanged(personalShareScenePhase)
            if personalShareScenePhase == .active { QuestWidgetBoardPublisher.openParkedControlRoute() }
        }
        .onChange(of: personalShareScenePhase, initial: true) { _, phase in
            guard pastFirstFrame else { return }
            session.personalLocationShareHost.sceneChanged(phase)
            if phase == .active { QuestWidgetBoardPublisher.openParkedControlRoute() }
        }
        .environment(\.nativeAttributeAuthorProjectFactory, session.nativeAttributeAuthorProjectFactory)
        .environment(\.projectCategoryReader, session)
        .environment(\.projectEditClubCatalog, ProjectEditClubCatalog {
            guard let configuration = session.regionalConfiguration?.apiConfiguration, let token = session.token else { return [] }
            let clubs = (try? await ClubService(configuration: configuration, transport: session.runtimeHTTPTransport).owned(token: token)) ?? []
            return clubs.map { ProjectEditClubOption(id: $0.id, name: $0.name) }
        })
            .environment(\.projectNodePlaceReader, session.searchMapReader)
    }

    private func chain2<V: View>(_ v: V) -> some View {
        v
        .environment(\.projectChapterAudioPlayback, session.platformConsumers.audioFactory)
        .environment(\.projectBoundTemplateCopy, ProjectBoundTemplateCopyClient(
            authorDetail: { id, scope in
                guard let client = session.playerCapabilityClient() else { throw PlayerCapabilityFailure.signedOut }
                let raw = try await TemplateAdoptionService(client: client).authorDetail(templateID: id, myScope: scope)
                guard let object = ProjectEditBoundTemplate.project(raw).object else { throw PlayerCapabilityFailure.malformed }
                return object
            },
            postDraft: { body in
                guard let client = session.playerCapabilityClient() else { throw PlayerCapabilityFailure.signedOut }
                guard case .object(let json) = ProjectEditBoundTemplate.governance(.object(body)) else { throw PlayerCapabilityFailure.invalid }
                let raw = try await TemplateAdoptionService(client: client).postDraft(json)
                return ProjectEditBoundTemplate.project(raw)
            }
        ))
        .environment(\.projectNodeTemplateCreationFactory, {
            .init(coordinator: session.templateAuthoringEditor(), sessionRevision: session.sessionRevision, metadataReader: session,
                  imageSelectionApproved: { session.retainedImagePickerHost.nativeSelectionEnabled })
        })
        // cloud-1209: 仅为本站另存副本 (MP onCopyBoundTemplate: author-myinfo → /api/template/draft).
        .environment(\.projectEditTemplateCopy, { sourceID, scope in
            guard let client = session.playerCapabilityClient() else { throw ProjectEditSharedTemplate.CopyFailure.sourceUnavailable }
            return try await TemplateAdoptionService(client: client).copyForNode(sourceID: sourceID, scope: scope)
        })
        .environment(\.clubBadgeHostFactory, { session.clubBadgeHost(clubID: $0) })
        .environment(\.clubOperationsFactory, {
            let management = session.clubManagementContext
            return management.operations.map { ($0, management.governance) }
        })
        .environment(\.playerGapService, session.playerGapService)
        .environment(\.playRoamGapService, session.playRoamGapService)
        // r8 A2-03b: 发消息 opens the chat in place from every SocialPublicProfileView host (square, club, activity…).
        .environment(\.socialConversationDestination, session.socialConversationDestination)
        .environment(\.analyticsEventClient, session.analyticsEventClient)
        .environment(\.roamSquareShare, session.roamSquareShare)
        .environment(\.verificationCodeFactory, { session.makeVerificationCodeCoordinator(target: $0) })
        .environment(\.cityNodeReceiptFactory, { session.makeCityNodeReceiptReader() })
        .environment(\.withdrawalSupportReader, session.withdrawalSupportReader)
        .environment(\.coopWalletReader, session.walletCommerceReader)
        .environment(\.squareRelatedTopic, .init(squareScope: session.squareReader.scope, reader: session.topicReader))
        .environment(\.ugcSafetyContext, session.makeUGCSafetyContext())
        // R8-PC-D9-1: chat 举报对方 (MP cy-report-sheet MEMBER).
        .environment(\.communityMemberReportContext, session.makeCommunityMemberReportContext())
    }

    private func chain3<V: View>(_ v: V) -> some View {
        chain3_7(chain3_6(chain3_5(chain3_4(chain3_3(chain3_2(chain3_1(chain3_0(v))))))))
    }

    private func chain3_0<V: View>(_ v: V) -> some View {
        let destination: (@MainActor () -> AnyView)?
        if session.regionalConfiguration?.showsRoute("/api/withdrawal/create") == true {
            destination = { AnyView(SessionBankWithdrawalView()) }
        } else {
            destination = nil
        }
        return v.environment(\.bankWithdrawalDestination, destination)
    }

    private func chain3_1<V: View>(_ v: V) -> some View {
        let session = session
        var readiness: (@MainActor () async -> RegistrationPaymentReadiness?)?
        var payExecutor: RegistrationPayExecutor?
        if PayoutReceiverBridge.paymentsOpen(session) {
            readiness = { await PayoutReceiverBridge.paymentReadiness(session) }
            payExecutor = { registrationID, channel, verifiedReadiness in
                await RegistrationPayBridge.pay(
                    session,
                    registrationID: registrationID,
                    channel: channel,
                    readiness: verifiedReadiness,
                    quoteUsable: true,
                    quoteFresh: true,
                    consented: true
                )
            }
        }
        return v
        .environment(\.couponCodeFactory, { session.makeCouponCodeCoordinator(historyID: $0) })
        .environment(\.registrationPaymentReadiness, readiness)
        .environment(\.registrationPayExecutor, payExecutor)
        .environment(\.registrationAppPay, RegistrationAppPayBridge.context(session))
        // fix-1128-alipay (P0-4): Alipay app pay for CNY registrations. Nil with money payments closed.
        .environment(\.registrationAlipayPay, RegistrationAlipayBridge.context(session))
        // US launch r1 (app-pay): Stripe / Apple Pay for USD orders. Nil outside the US market or with payments closed.
        .environment(\.stripePayContext, StripePayBridge.context(session))
    }

    private func chain3_2<V: View>(_ v: V) -> some View {
        v
        .environment(\.merchantPersonalIncomeDestination, { AnyView(SessionMerchantPersonalIncomeView(session: session, source: $0)) })
    }

    private func chain3_3<V: View>(_ v: V) -> some View {
        v
        .environment(\.merchantLedgerAssetsDestination, { AnyView(SessionMerchantLedgerAssetsView(session: session, source: $0)) })
        // fix/r3-merchant-coop-a: MerchantDeniedState offers 申请入驻 only when access/me has no active merchant.
        .environment(\.merchantCoopProfitDestination, { AnyView(CoopFinanceProfitView(reader: session.cooperationFlowReader).cyPushedChrome(domain: .merchant)) })
        // MC7-06-9: 收入明细 coop-share rows → pages/coop/settlement-detail/index?source=ledger&id= (Cursor's route).
        .environment(\.merchantCoopSettlementDetailDestination, { id in
            AnyView(CoopSettlementDetailRoute(reader: session.cooperationFlowReader, query: ["source": "ledger", "id": String(id)])
                .cyPushedChrome(domain: .merchant))
        })
        // Lane G: no 申请入驻 (merchant onboarding) from a denied state in Release.
        .environment(\.merchantGateActions, PlayerLaunch.merchantCenterEnabled ? MerchantGateActions(
            hasMerchantIdentity: { (try? await session.merchantAccess())?.active == true },
            applicationDestination: { AnyView(MerchantOnboardingView(session: session, coordinator: session.merchantOnboardingCoordinator)) }) : nil)
    }

    private func chain3_4<V: View>(_ v: V) -> some View {
        v
        .environment(\.merchantAcceptedProjectDestination, { AnyView(SessionMerchantAcceptedProjectView(session: session, source: $0)) })
    }

    private func chain3_5<V: View>(_ v: V) -> some View {
        v
        .environment(\.merchantOfficialRecruitmentDestination, { AnyView(SessionMerchantOfficialRecruitmentView(session: session, source: $0)) })
    }

    private func chain3_6<V: View>(_ v: V) -> some View {
        v
        .environment(\.merchantCoopCenterDestination, { session.merchantCoopCenterDestination(initialTab: $0, focusTopicID: $1) })
        // mp-nav r3 (B lane): square/detail 试玩 = MP navigateTo pages/play/index?topicId= (index.js:186-193).
        .environment(\.squarePlayDestination, { (topicID: Int) -> AnyView in AnyView(SessionPlayRuntimeView(session: session, destination: .journey(.topic(topicID)))) })
    }

    private func chain3_7<V: View>(_ v: V) -> some View {
        v
        .environment(\.cooperationNearbyDestination, { AnyView(SessionNearbyMerchantsView(session: session)) })
        .modifier(MerchantCoopR8SessionEnvironment(session: session))
        // MC8-30-6: coop/list 再邀别人 opens 找商家 scoped to that topic.
        .environment(\.cooperationTopicNearbyDestination, { AnyView(SessionNearbyMerchantsView(session: session, topic: $0)) })
    }

    private func chain4<V: View>(_ v: V) -> some View {
        v
        .environment(\.cooperationRelationDiscovery, { AnyView(SessionCoopRelationDiscoveryView(session: session, reader: $0)) })
        .environment(\.coopFlowPreviewWrite, CoopFlowPreviewWriteFactory.live(session))
        // MC7-32-5: after 联系对方 succeeds, the preview opens the returned conversation.
        .environment(\.coopConversationDestination, { id in
            AnyView(MessagingHistoryView(conversationID: id, reader: session.messagingReader,
                sender: session.messageSender(for: id), mediaReader: session.socialMessageMediaReader,
                expanded: session.imExpandedNavigation))
        })
        .environment(\.merchantCoopInboxDestination, {
            // MC8-32-1/-4: the workbench inbox passes the topic destination so 进入项目 / 主题详情 are links.
            AnyView(CooperationBrowserView(reader: session.cooperationReader, peerReader: session.cooperationFlowReader,
                                           operationScope: "MERCHANT",
                                           topicDestination: { AnyView(SessionTopicDetailView(id: $0, session: session)) },
                                           embedsNavigationStack: false)
                .environment(\.coopTopicPublishDestination, { scope in
                    // MC8-31-3: 先发布主题 → pages/publish/fabu/index (`?scope=MERCHANT` on the merchant surface).
                    AnyView(MPReviewedPageScreen(page: "pages/publish/fabu/index", query: scope.map { ["scope": $0] } ?? [:]).environmentObject(session))
                }))
        })
        .environment(\.merchantInboxSources, MerchantInboxSources(
            accountKey: session.account.map { String($0.id) } ?? "",
            conversations: { try await session.messagingReader.messagingConversations() },
            receivedInvites: { try await session.cooperationReader.inviteList().received },
            inboxDestination: { AnyView(SessionMessagingHome(session: session)) },
            inviteDestination: { id in
                AnyView(CooperationInviteDetailView(key: CooperationInviteKey(id: id, direction: .received),
                                                    reader: session.cooperationReader, peerReader: session.cooperationFlowReader))
            },
            markConversationRead: { id in
                do { try await session.imExpandedWriter.markInboxConversationRead(conversationID: id) }
                catch APIError.notConfigured {}
                catch {}
            }))
        .environment(\.merchantDeskManualCode, MerchantDeskManualCodeAction { code in
            guard let configuration = session.regionalConfiguration?.apiConfiguration, let token = session.token else {
                throw MerchantBusinessFailure.disabled
            }
            return try await MerchantDeskManualCodeClient(configuration: configuration, transport: session.runtimeHTTPTransport, gate: .live)
                .resolve(code: code, token: token)
        })
        .environment(\.merchantOwnedClubHandover, MerchantOwnedClubHandoverAction(
            read: { try await session.memberHomeReader.ownedClubs() },
            destination: { clubID in
                AnyView(MPReviewedPageScreen(page: "pages/club/governance/index", query: ["clubId": String(clubID)])
                    .environmentObject(session))
            }))
        .environment(\.merchantDeskTodayArrivals, MerchantDeskTodayArrivalsAction {
            guard let configuration = session.regionalConfiguration?.apiConfiguration, let token = session.token else {
                throw MerchantBusinessFailure.disabled
            }
            return try await MerchantDeskTodayArrivalsClient(configuration: configuration, transport: session.runtimeHTTPTransport)
                .read(token: token)
        })
        .environment(\.complianceSignupDestination, { AnyView(SessionComplianceSignupView(session: session)) })
        .environment(\.merchantCouponManagementDestination, { AnyView(SessionCouponManagementView()) })
        .environment(\.merchantOpsWp03Bridge, MerchantOpsWp03Bridge(
            baseURL: session.regionalConfiguration?.apiConfiguration?.baseURL,
            token: session.token,
            host: session.regionalConfiguration?.apiConfiguration?.baseURL.host,
            accountID: session.account?.id ?? 0,
            transport: session.runtimeHTTPTransport))
        .environment(\.registrationMySignupsDestination, {
            // goMySignups: navigateTo /pages/member/index/index (the 我的 page), not the participation list.
            guard let account = session.account else {
                return AnyView(MemberMissingLinkState(identifier: "registration.baoming.signups"))
            }
            return AnyView(AccountView(account: account).environmentObject(session))
        })
        .environment(\.objectCardMedia, session.makeObjectCardImageLoader())
    }

}
