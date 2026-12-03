import SwiftUI

@MainActor
struct TopicDetailView: View {
    let id: Int
    let reader: any TopicReading
    var preferSession = false
    var activityDestination: ((Int) -> AnyView)? = nil
    var publicMerchant: PublicMerchantHomeContext? = nil
    var makeAudio: (@MainActor () -> PlatformAudioPlayback)? = nil
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil
    var publisherDestination: ((TopicDetail) -> AnyView)? = nil
    var reviewOwner: ContextualReviewCoordinator? = nil
    /// Guest 收藏 / buy / review. Nil for a signed-in reader.
    var guestSignIn: (() -> Void)? = nil
    @State private var showsReview = false
    var selfPlayDestination: ((TopicDetail) -> AnyView)? = nil
    /// mp-home r3 (release-readiness 14, P27): whether this build can sell the self-play pass at all. When it cannot,
    /// the price, 立即解锁 and the bar's buy button render nothing instead of opening the "unavailable" sheet. Nil = on sale only
    /// when a self-play destination is injected.
    var selfPlayOffered: ((TopicDetail) -> Bool)? = nil
    var ticketWalletDestination: ((Int) -> AnyView)? = nil
    /// mp-nav r3 (MP im/chat index.js:1084-1088, P-36): opened from a signup card, a topic that is no longer
    /// readable still offers the ticket wallet, because the ticket itself stays valid.
    var unavailableWallet: AnyView? = nil
    /// R7-PC-B1-5: MP `startPrepPlay` → `/pages/play/index?topicId=` after the safety check (pages/topic/index/index.js:714-722).
    var playDestination: ((Int) -> AnyView)? = nil
    /// MP wave2 查看全部 N 条评价 (`api/comment/list`, owner_type 1). Nil hides the row.
    var allReviews: ((Int) async -> TopicReviewListClient.Outcome)? = nil
    @State private var showingPlay = false
    @State private var allReviewRows: [TopicReview]?
    @State private var allReviewsExpanded = false
    @State private var allReviewsLoading = false
    @State private var showingSelfPlay = false
    @State private var showingTickets = false
    @State private var showingSessionSelection = false
    /// R7-PC-B1-13: MP `sessionPreferName` (pages/topic/index/index.js:1319-1321): the tapped session row's ticket name.
    @State private var sessionPreferName: String?
    /// Continuity r1 (6): which bar button opened the self-play / tickets / pricing sheet now up; nil for every other opener.
    /// Cleared on dismiss. The session sheet has no other opener, so it always zooms from the bar.
    @State private var barSheetOrigin: TopicBarSheet?
    @Namespace private var barHero
    /// Load lifecycle (docs/release/state-machines/views.md). `loadedKey` guards a phase that belongs to a stale key.
    @State private var phase: CYPhase<TopicDetail, TopicScreenIssue> = .idle
    @State private var loadedKey: Key?
    @State private var generation = 0
    @State private var loads = SignedInContentDetailLoadOwner()
    @Environment(\.topicPricingDestination) private var pricingDestination
    @Environment(\.topicEditorDestination) private var editorDestination
    /// R7-PC-B1-1 (MP-first): 收藏 host; nil hides the bookmark.
    @Environment(\.topicFavoriteHostFactory) private var favoriteHostFactory
    @State private var favoriteHost: TopicFavoriteHost?
    @State private var favorited: Bool?
    @State private var favoriteBusy = false
    /// mp-home r3 (continue 43): counts of sent / rolled-back 收藏 toggles; each change plays one haptic.
    @State private var favoriteSentCount = 0
    @State private var favoriteFailedCount = 0
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.popupCloseActions) private var popupCloseActions
    @QuestifyReduceMotion private var reduceMotion
    @State private var showsPricing = false
    @State private var showsEditor = false
    @State private var showingGraduateBetaConfirm = false
    @State private var showingClubTransferPicker = false
    @State private var transferClubs: [ClubRecord] = []
    @State private var selectedTransferClub: ClubRecord?
    @State private var showingTransferConfirm = false
    @State private var showingTransferredResult = false
    @State private var transferredTopicID: Int?
    /// mp-home r3 (continue 109): MP 已移交 → 去配置 opens the NEW topic (`navigateTo topic/index?id=newTopicId`).
    @State private var showsTransferredTopic = false
    @State private var showingContactPromptModal = false
    @State private var showingContactSheet = false
    @State private var contactRealName = ""
    @State private var contactPhone = ""
    @State private var popupBusy = false
    @State private var contactSaveError: String?
    @State private var resultSheetTitle: String?
    @State private var resultSheetMessage: String?
    @State private var topicToastMessage: String?
    @State private var heroScrolledAway = false
    @State private var tab: TopicXcxTab = .details
    private enum TopicQuickPlayOption: String, Hashable { case solo, duo, squad }
    @State private var quickPlayOption: TopicQuickPlayOption = .solo
    private struct Key: Hashable { let id: Int; let scope: UUID; let configured: Bool }
    private var key: Key { Key(id: id, scope: reader.scope, configured: reader.isConfigured) }
    /// R7-PC-B1-5: the prep 开始游玩 opens the play runtime (MP); the ticket wallet stays the fallback when no runtime is mounted.
    private var prepStartAction: (() -> Void)? {
        if playDestination != nil { return { showingPlay = true } }
        if ticketWalletDestination != nil { return { showingTickets = true } }
        return nil
    }
    var body: some View {
        Group {
            if !reader.isConfigured { TopicIssueView(issue: .notConfigured) }
            else if phase.isLoading || loadedKey != key {
                // P42: the first read shows the page's own shape (cover, title, facts), not a centred spinner.
                CYSkeleton(variant: .detail, label: "topic.loading")
                    .padding(.horizontal, CYSpacing.md)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .accessibilityIdentifier("topic.loading")
                    .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
            }
            else {
                switch phase {
                case .failed(let issue, _):
                    TopicDetailIssueState(issue: issue, wallet: unavailableWallet) { loads.start { await load() } }
                        .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                case .loaded(let detail):
                    content(detail)
                        .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                case .idle, .loading, .empty: EmptyView()
                }
            }
        }
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: phase.isLoading)
        // verify-r1 3.1 / 1.3: no 路线详情 over the hero; the topic's name appears inline once the hero has scrolled away.
        .navigationTitle(heroScrolledAway ? (detail?.name ?? "") : "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let value = detail {
                ToolbarItem(placement: .topBarTrailing) {
                    let shareURL = PublicContentShareLink.topic(id: value.id)
                    let toggleFavoriteAction: (() -> Void)? = guestSignIn != nil
                        ? { guestSignIn?() }
                        : (favoriteHost == nil ? nil : { toggleFavorite(topicID: value.id) })
                    if shareURL == nil, toggleFavoriteAction == nil {
                        UGCSafetyMenuButton(
                            presentation: UGCReportPresentationTarget(
                                target: .topic(id: value.id),
                                subjectTitle: value.name,
                                authorMemberID: value.ownerMemberID,
                                authorName: value.clubName
                            ),
                            moreGlyph: true,
                            reportGate: value.reportableTopic
                        )
                        .accessibilityIdentifier("topic.safety.menu")
                    } else {
                        TopicXcxMoreMenu(
                            topic: value,
                            shareURL: shareURL,
                            isFavorited: favorited,
                            onToggleFavorite: toggleFavoriteAction
                        )
                    }
                }
            }
        }
        .environment(\.ugcSafetySubjectID, detail?.id ?? id)
        // PC-B-1-8 / PC-C-1-9 (type-and-chrome §3): the hero is an inset list row, not a full-bleed image, so the page keeps
        // the system back and its edge swipe; share / 举报 stay in the bar beside it.
        .cyPushedChrome(domain: .player)
        .task(id: key) { await loads.run { await load() } }
        .task(id: key) { await seedFavorite() }
        .onChange(of: detail?.likedFlag) { _, _ in applyDetailLikeFlag() }
        .onDisappear { loads.cancel(); generation += 1; settleLoading() }
        .cySheet(isPresented: $showsReview) {
            NavigationStack { ContextualReviewComposer(target: .topic(id), owner: reviewOwner) { loads.start { await load() } } }
                .cyPlayerSheetGlass()
                .cyDomainSheet(detents: [.half, .full])
        }
        .onChange(of: key) { _, _ in showingSelfPlay = false; showingSessionSelection = false; showingTickets = false; showingPlay = false; showsEditor = false }
        .navigationDestination(isPresented: $showingPlay) {
            if let playDestination { playDestination(id) }
        }
        // mp-nav r3: MP 我的票 is navigateTo subpackageMember/signup/index (a page): push, standard back.
        .navigationDestination(isPresented: $showingTickets) {
            if let ticketWalletDestination {
                ticketWalletDestination(id)
                    .cyPushedChrome()
            }
        }
        .onChange(of: showingTickets) { _, shown in if !shown { barSheetOrigin = nil } }
        .navigationDestination(isPresented: $showsTransferredTopic) {
            if let transferredTopicID {
                TopicDetailView(id: transferredTopicID, reader: reader, activityDestination: activityDestination,
                                publicMerchant: publicMerchant, makeAudio: makeAudio, makeExternalMaps: makeExternalMaps,
                                publisherDestination: publisherDestination, guestSignIn: guestSignIn,
                                selfPlayDestination: selfPlayDestination, selfPlayOffered: selfPlayOffered,
                                ticketWalletDestination: ticketWalletDestination, playDestination: playDestination)
            }
        }
        .cySheet(isPresented: $showingSelfPlay, onDismiss: { barSheetOrigin = nil }) {
            Group {
                if let detail {
                    // R8-PC-B1-1: a paid order with the payment switch off shows the unavailable state before the name/phone form.
                    if let selfPlayDestination, PlayerContentMPContract.selfPlayCreateOpen(price: detail.selfPlayPrice) { selfPlayDestination(detail) }
                    else { TopicSelfPlayUnavailableSheet(topic: detail) }
                }
            }
            .modifier(TopicBarHeroDestination(sheet: .selfPlay, origin: barSheetOrigin, namespace: barHero))
            .cyPlayerSheetGlass()
            .cyDomainSheet(detents: [.half, .full])
        }
        .cySheet(isPresented: $showingClubTransferPicker) {
            NavigationStack {
                Group {
                    if transferClubs.isEmpty {
                        ContentUnavailableView {
                            Label(PlayCloseCopy.text("暂无可选俱乐部", "No eligible clubs", locale), systemImage: "person.3")
                        }
                        .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                    } else {
                        List(transferClubs) { club in
                            Button {
                                showingClubTransferPicker = false
                                selectedTransferClub = club
                                showingTransferConfirm = true
                            } label: {
                                HStack {
                                    Label {
                                        VStack(alignment: .leading) {
                                            Text(verbatim: club.name).foregroundStyle(.primary)
                                            if let city = club.city, !city.isEmpty {
                                                Text(verbatim: city).font(.subheadline).foregroundStyle(.secondary)
                                            }
                                        }
                                    } icon: {
                                        Image(systemName: "person.3")
                                    }
                                    Spacer()
                                    if selectedTransferClub?.id == club.id {
                                        Image(systemName: "checkmark").foregroundStyle(.tint).accessibilityHidden(true)
                                    }
                                }
                            }
                            .accessibilityAddTraits(selectedTransferClub?.id == club.id ? .isSelected : [])
                        }
                        .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                    }
                }
                .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: transferClubs.isEmpty)
                .navigationTitle(Text(verbatim: PlayCloseCopy.text("选择承接俱乐部", "Choose host club", locale)))
                .navigationBarTitleDisplayMode(.inline)
            }
            .cyPlayerSheetGlass()
            .cyDomainSheet(detents: [.half, .full])
        }
        .cySheet(isPresented: $showingContactSheet) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                        CYRevolutField(
                            label: PlayCloseCopy.text("真实姓名", "Real name", locale),
                            text: $contactRealName,
                            placeholder: PlayCloseCopy.text("请输入姓名", "Enter name", locale)
                        )
                        .textContentType(.name)
                        .submitLabel(.next)

                        CYRevolutField(
                            label: PlayCloseCopy.text("手机号", "Phone number", locale),
                            text: $contactPhone,
                            placeholder: PlayCloseCopy.text("请输入手机号", "Enter phone", locale),
                            errorMessage: contactSaveError,
                            keyboard: .phonePad
                        )
                        .textContentType(.telephoneNumber)
                        .overlay {
                            if contactSaveError != nil {
                                Color.clear
                                    .allowsHitTesting(false)
                                    .accessibilityIdentifier("topic.contactSheet.error")
                            }
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.top, CYDS.Space.x4)
                    .padding(.bottom, CYDS.Space.x8)
                }
                .scrollDismissesKeyboard(.interactively)
                .background(CYDS.Tone.bg.ignoresSafeArea())
                .safeAreaInset(edge: .bottom) {
                    Button {
                        saveContactBeforeSelfPlay()
                    } label: {
                        Text(verbatim: popupBusy
                            ? PlayCloseCopy.text("保存中…", "Saving…", locale)
                            : PlayCloseCopy.text("保存并继续", "Save and continue", locale))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.primary, fullWidth: true))
                    .disabled(popupBusy || contactRealName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || contactPhone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.bottom, CYDS.Space.x3)
                }
                .navigationTitle(Text(verbatim: PlayCloseCopy.text("补全姓名和手机号", "Complete Name & Phone", locale)))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button { showingContactSheet = false } label: { Text(verbatim: PlayCloseCopy.cancel(locale)) }
                    }
                }
                .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: popupBusy)
            }
            .cyPlayerSheetGlass()
            .cyDomainSheet(detents: [.half, .full])
        }
        // G11-home: confirmations and results are the design-system centred modal (cy-modal) with pinned buttons.
        .cyModalOverlay(isPresented: resultSheetTitle != nil) {
            CYModal(
                title: resultSheetTitle ?? "",
                message: resultSheetMessage ?? "",
                confirmTitle: PlayCloseCopy.close(locale),
                showCancel: false,
                onCancel: closeResultModal,
                onConfirm: closeResultModal
            )
        }
        .cyModalOverlay(isPresented: showingGraduateBetaConfirm) {
            CYModal(
                title: PlayCloseCopy.text("转为正式主题", "Graduate to Official Topic", locale),
                message: PlayCloseCopy.text("转正后不再显示 Beta 标记。主题内容、已售出的票和进行中的行程都不受影响。", "The Beta tag will be removed. Topic content, sold tickets, and active runs stay unaffected.", locale),
                cancelTitle: PlayCloseCopy.cancel(locale),
                confirmTitle: PlayCloseCopy.text("确认转正", "Confirm", locale),
                isConfirmLoading: popupBusy,
                confirmIdentifier: "topic.graduateBeta.confirm",
                onCancel: { showingGraduateBetaConfirm = false },
                onConfirm: graduateCurrentBetaTopic
            )
        }
        .cyModalOverlay(isPresented: showingTransferConfirm && selectedTransferClub != nil) {
            if let club = selectedTransferClub {
                CYModal(
                    title: PlayCloseCopy.text("移交给俱乐部承接", "Transfer to Club", locale),
                    message: PlayCloseCopy.text("将复制一份新的城市定向主题(有人带)，挂到「\(club.name)」承接；原主题会下架，历史票不受影响。", "Creates an instructor-led City Orienteering copy for \"\(club.name)\" to host. This topic comes off sale; tickets already sold stay valid.", locale),
                    cancelTitle: PlayCloseCopy.cancel(locale),
                    confirmTitle: PlayCloseCopy.text("确认移交", "Confirm transfer", locale),
                    isConfirmLoading: popupBusy,
                    confirmIdentifier: "topic.transferClub.confirm",
                    onCancel: { showingTransferConfirm = false },
                    onConfirm: { performTopicClubTransfer(club) }
                )
            }
        }
        .cyModalOverlay(isPresented: showingTransferredResult) {
            CYModal(
                title: PlayCloseCopy.text("已移交", "Transferred", locale),
                message: PlayCloseCopy.text("已生成新的城市定向草稿，去配置票种并邀请该俱乐部承接?", "Created a new City Orienteering draft. Configure tickets and invite the club to host?", locale),
                cancelTitle: PlayCloseCopy.text("稍后", "Later", locale),
                confirmTitle: PlayCloseCopy.text("去配置票种", "Configure tickets", locale),
                confirmIdentifier: "topic.transferred.configure",
                onCancel: { showingTransferredResult = false },
                onConfirm: openTransferredConfiguration
            )
        }
        .cyModalOverlay(isPresented: showingContactPromptModal) {
            CYModal(
                title: PlayCloseCopy.text("还差姓名和手机号", "Name and phone needed", locale),
                message: PlayCloseCopy.text("建单要用你的真实姓名和手机号，补一次就好，之后不用再填。", "Your real name and phone are needed to place this order. Save them once for future orders.", locale),
                cancelTitle: PlayCloseCopy.cancel(locale),
                confirmTitle: PlayCloseCopy.text("去填写", "Fill in", locale),
                confirmIdentifier: "topic.contactPrompt.fill",
                onCancel: { showingContactPromptModal = false },
                onConfirm: openContactSheetFromPrompt
            )
        }
        .cyToast(verbatimMessage: $topicToastMessage)
        .modifier(TopicFavoriteHaptics(sent: favoriteSentCount, failed: favoriteFailedCount))
    }
    private func closeResultModal() {
        resultSheetTitle = nil
        resultSheetMessage = nil
    }
    private func openTransferredConfiguration() {
        showingTransferredResult = false
        if pricingDestination != nil {
            showsPricing = true
        } else if transferredTopicID != nil {
            showsTransferredTopic = true
        }
    }
    private func openContactSheetFromPrompt() {
        showingContactPromptModal = false
        contactSaveError = nil
        showingContactSheet = true
    }
    private func content(_ value: TopicDetail) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4, pinnedViews: [.sectionHeaders]) {
                let covers = value.images.isEmpty ? (value.imageURL.map { [$0] } ?? []) : Array(value.images.prefix(9))
                TopicXcxCinematicHero(topic: value, covers: covers)
                heroMetaStrip(value, covers: covers)

                Section {
                    Group {
                        switch tab {
                        case .details:
                            detailsTabBody(value, covers: covers)
                        case .nodes:
                            storyTabBody(value)
                        case .route:
                            routeTabBody(value)
                        }
                    }
                    .id(tab)
                    .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                } header: {
                    topicTabBar(value)
                }
            }
            .padding(.bottom, CYDS.Size.button + CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg)
        .ignoresSafeArea(edges: .top)
        .cyTransparentEdgeNav()
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: tab)
        .cyTracksHeroScroll($heroScrolledAway, threshold: 280)
        .modifier(G6TopicCharactersLoader(chapters: value.chapters))
        .refreshable { await loads.run { await load() } }
        .modifier(TopicBarRecede(active: showingSessionSelection || (barSheetOrigin != nil && (showingSelfPlay || showingTickets || showsPricing))))
        .safeAreaInset(edge: .bottom) {
            TopicXcxActionBar(topic: value, openSessions: { if !showingSessionSelection { showingSessionSelection = true } },
                              openSelfPlay: { asSignedIn { barSheetOrigin = .selfPlay; showingSelfPlay = true } },
                              openPricing: pricingDestination == nil ? nil : { barSheetOrigin = .pricing; showsPricing = true },
                              openEditor: editorDestination == nil ? nil : { showsEditor = true },
                              preferSession: preferSession,
                              selfPlayOnSale: selfPlayOnSale(value),
                              openTickets: ticketWalletDestination == nil ? nil : { barSheetOrigin = .tickets; showingTickets = true },
                              shareURL: PublicContentShareLink.topic(id: value.id),
                              shareTitle: value.name,
                              isFavorited: favorited,
                              onToggleFavorite: guestSignIn != nil ? { guestSignIn?() } : (favoriteHost == nil ? nil : { toggleFavorite(topicID: value.id) }),
                              heroNamespace: barHero)
        }
        .cySheet(isPresented: $showingSessionSelection, onDismiss: { sessionPreferName = nil; loads.start { await load() } }) {
            TopicSessionSelectionView(detail: value, scope: key.scope, activityDestination: activityDestination,
                                      preferredTicketName: sessionPreferName)
                .modifier(TopicBarHeroDestination(sheet: .sessions, origin: .sessions, namespace: barHero))
                .cyPlayerSheetGlass()
                .cyDomainSheet(detents: [.half, .full])
        }
        .navigationDestination(isPresented: $showsEditor) {
            if let editorDestination, case .editor(let scope) = TopicXcxFacts.ownerSaleRoute(value) {
                editorDestination(value.id, scope)
                    .cyPushedChrome()
            }
        }
        .navigationDestination(isPresented: $showsPricing) {
            if let pricingDestination {
                pricingDestination(value.id)
                    .environment(\.topicPricingScope, { () -> String? in if case .pricing(let scope) = TopicXcxFacts.ownerSaleRoute(value) { return scope }; return nil }())
                    .cyPushedChrome()
            }
        }
        .onChange(of: showsPricing) { _, shown in if !shown { barSheetOrigin = nil } }
        .accessibilityIdentifier("topic.detail.content")
    }

    private func topicTabBar(_ value: TopicDetail) -> some View {
        VStack(spacing: 0) {
            CYTextTabBar(
                [
                    CYTabBarItem(TopicXcxTab.details, "topicXcx.tab.details"),
                    CYTabBarItem(TopicXcxTab.nodes, "topicXcx.tab.nodes"),
                    CYTabBarItem(
                        TopicXcxTab.route,
                        value.productType == 2 ? "topicXcx.tab.places" : "topicXcx.tab.route"
                    )
                ],
                selection: $tab
            )
            .padding(.horizontal, CYDS.Space.pageX)
            .accessibilityIdentifier("topic.tabs")
            Divider().overlay(CYDS.Tone.hairline)
        }
        .background(CYDS.Tone.bg)
    }

    @ViewBuilder
    private func heroMetaStrip(_ value: TopicDetail, covers: [String]) -> some View {
        let ownerGraduates = value.isOwner && value.betaFlag == 1 && popupCloseActions.graduateBetaTopic != nil
        let ownerTransfers = value.isOwner && popupCloseActions.loadTransferClubs != nil && popupCloseActions.transferTopicToClub != nil
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            if value.betaFlag == 1 {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text("topic.source.betaBadge")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .fixedSize(horizontal: false, vertical: true)
                    if ownerGraduates {
                        Button {
                            showingGraduateBetaConfirm = true
                        } label: {
                            Text(verbatim: PlayCloseCopy.text("转为正式主题", "Graduate from Beta", locale))
                        }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("topic.graduateBeta.open")
                    }
                }
                .padding(CYDS.Space.x3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            }
            if AIGCDisclosure.isAIGenerated(publishMode: value.publishMode) { AIGCLabel() }
            if ownerTransfers {
                Button {
                    loadClubsForTransfer()
                } label: {
                    Text(verbatim: PlayCloseCopy.text("移交给俱乐部承接", "Transfer to club", locale))
                }
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("topic.transferClub.open")
            }
            if RetainedPublicImageReader().enabled, covers.count > 1 {
                NativeMediaGalleryEntry(sources: covers, scope: key.scope, titleKey: "media.destination.squareImages", compact: true)
            }
            TopicXcxStatRow(topic: value)
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }

    @ViewBuilder
    private func detailsTabBody(_ value: TopicDetail, covers: [String]) -> some View {
        detailsSectionCard(value)
        if let venue = TopicXcxFacts.venue(value.addressName) {
            venueCard(venue)
        }
        if value.isSignUp {
            PlayTopicPrepSection(topicID: id, onStart: prepStartAction)
                .padding(.horizontal, CYDS.Space.pageX)
        }
        if let records = reader as? any TopicThemeRecordsReading {
            CYGroupedSectionCard {
                NavigationLink {
                    TopicThemeRecordsView(topicID: value.id, topicName: value.name, reader: records)
                } label: {
                    HStack {
                        Label("topicXcx.records.title", systemImage: "clock")
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text)
                        Spacer(minLength: CYDS.Space.x2)
                        Image(systemName: "chevron.right")
                            .cyText(.meta, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text3)
                            .accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("topic.records.entry")
            }
        }
        TopicChapterCardsSection(cards: TopicChapterCards.cards(chapters: value.chapters, routeCover: value.imageURL))
        let story = TopicDepartNotes.split(value.introduction).story
        if !story.isEmpty {
            CYGroupedSectionCard("topicXcx.section.contents") {
                Text(verbatim: story)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("topic.story")
            }
        }
        TopicDepartSection(items: TopicDepartNotes.items(for: value))
        quickPlayPopoverSection
        if value.productType == 2 {
            sessionsSectionCard(value)
        }
        activitiesSectionCard(value)
        if let publisherDestination {
            publisherDestination(value)
                .padding(.horizontal, CYDS.Space.pageX)
        }
        let lineup = TopicXcxFacts.lineup(value)
        if !lineup.isEmpty {
            CYGroupedSectionCard("topicXcx.section.lineup") {
                TopicXcxLineup(
                    members: lineup,
                    publicMerchant: publicMerchant,
                    imagesByKey: lineupImages(value),
                    isFreeExplore: value.productType == 2
                )
            }
        }
        TopicTeamsCard(topic: value)
            .padding(.horizontal, CYDS.Space.pageX)
        reviewsSectionCard(value)
    }

    private var quickPlayPopoverSection: some View {
        let options: [CYFluidPopoverOption<TopicQuickPlayOption>] = [
            CYFluidPopoverOption(id: .solo, title: "独自出发", detail: "随时开启，按自己节奏探索", systemImage: "person"),
            CYFluidPopoverOption(id: .duo, title: "双人同行", detail: "两人结伴，互相讨论线索", systemImage: "person.2"),
            CYFluidPopoverOption(id: .squad, title: "好友小队", detail: "3–5 人同行，热闹更出片", systemImage: "person.3")
        ]
        let currentTitle = options.first(where: { $0.id == quickPlayOption })?.title ?? "出发方式"
        return HStack(spacing: CYDS.Space.x2) {
            CYFluidPopover(
                icon: "figure.walk.motion",
                title: currentTitle,
                headerTitle: "选择出发方式",
                options: options,
                selection: $quickPlayOption
            )
            .accessibilityIdentifier("topic.quickPlay.popover")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }

    @ViewBuilder
    private func venueCard(_ venue: (name: String, address: String?)) -> some View {
        let mapURL = HomeFeedMapsLink.url(for: venue.address ?? venue.name)
        let cardContent = HStack(alignment: .center, spacing: CYDS.Space.x3) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(verbatim: venue.name)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.leading)
                if let addr = venue.address, !addr.isEmpty {
                    Text(verbatim: addr)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "mappin.and.ellipse")
                .cyText(.bodyMedium)
                .foregroundStyle(mapURL != nil ? CYDS.Tone.link : CYDS.Tone.text2)
                .frame(width: 36, height: 36)
                .background(CYDS.Tone.raised, in: Circle())
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())

        CYGroupedSectionCard {
            if let mapURL {
                Link(destination: mapURL) {
                    cardContent
                }
                .accessibilityHint(Text("accountCollection.coupon.openInMaps"))
                .accessibilityIdentifier("topic.venue")
            } else {
                cardContent
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("topic.venue")
            }
        }
    }

    private func lineupImages(_ value: TopicDetail) -> [String: String] {
        var map: [String: String] = [:]
        if let cover = value.imageURL, !cover.isEmpty {
            map["club"] = cover
        }
        for merchant in value.chapters.flatMap({ $0.nodes.flatMap(\.merchants) }) {
            let img = merchant.coverImage ?? merchant.imageURL
            guard let img, !img.isEmpty else { continue }
            if merchant.memberID > 0, map["merchant:\(merchant.memberID)"] == nil {
                map["merchant:\(merchant.memberID)"] = img
            }
            if !merchant.name.isEmpty, map["name:\(merchant.name)"] == nil {
                map["name:\(merchant.name)"] = img
            }
        }
        return map
    }

    @ViewBuilder
    private func storyTabBody(_ value: TopicDetail) -> some View {
        TopicXcxStoryDeckView(topic: value)
        chaptersSectionCard(value)
        if value.showStoryPaywall {
            paywallSectionCard(value)
        }
        if let cast = value.castConfig, !cast.cast.isEmpty {
            CYGroupedSectionCard("topic.cast") {
                TopicCastRow(config: cast)
            }
        }
        TopicStoryParticipationLink(topicID: id, chapters: value.chapters)
            .padding(.horizontal, CYDS.Space.pageX)
        G6TopicCharactersSection(chapters: value.chapters)
            .padding(.horizontal, CYDS.Space.pageX)
    }

    @ViewBuilder
    private func routeTabBody(_ value: TopicDetail) -> some View {
        TopicXcxRouteSection(topic: value)
            .id(TopicXcxTab.route.anchor)
    }

    @ViewBuilder private func detailsSectionCard(_ value: TopicDetail) -> some View {
        let shops = value.productType == 2 ? TopicFreeExploreMerchantCard.cards(fromChapters: value.chapters).count : 0
        let hasAudio = !(value.audioURL ?? "").isEmpty
        let hasContent = (value.locationCount ?? 0) > 0 || value.subtitle != nil || hasAudio || shops > 0
        if hasContent {
            CYGroupedSectionCard {
                if (value.locationCount ?? 0) > 0 {
                    TopicTotalStops(count: value.locationCount, identifier: "topic.totalStops")
                }
                if let subtitle = value.subtitle {
                    Text(verbatim: subtitle).font(.headline)
                }
                if let audio = value.audioURL, !audio.isEmpty {
                    PlatformAudioHost(rawURL: audio, scope: reader.scope, makeModel: makeAudio)
                }
                if shops > 0 {
                    LabeledContent {
                        Text("topicXcx.merchantsCount \(shops)").monospacedDigit()
                    } label: { Text("topicRoute.merchants.title") }
                        .accessibilityIdentifier("topic.detail.merchants")
                }
            }
            .id(TopicXcxTab.details.anchor)
            .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
        } else {
            Color.clear.frame(height: 0).id(TopicXcxTab.details.anchor)
        }
    }

    private func sessionsSectionCard(_ value: TopicDetail) -> some View {
        CYGroupedSectionCard("topic.source.sessions") {
            if let capacity = Self.perkCapacity(value.perkSellableCapacity) {
                Text("topic.source.perkCapacity \(capacity)").font(.subheadline).cyNumericRoll(Double(capacity)).foregroundStyle(.secondary)
                    .accessibilityIdentifier("topic.session.capacity")
            }
            let paymentsOpen = ReleaseMoneyWriteSwitch.paymentEnabled
            ForEach(Array(value.tickets.enumerated()), id: \.offset) { idx, ticket in
                let isPaidLocked = !paymentsOpen && (ticket.price == nil || (ticket.price ?? 0) > 0)
                if idx > 0 { Divider().overlay(CYDS.Tone.hairline) }
                Button {
                    guard !showingSessionSelection, !isPaidLocked else { return }
                    sessionPreferName = ticket.name.trimmingCharacters(in: .whitespacesAndNewlines)
                    showingSessionSelection = true
                } label: {
                    let sessionLayout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))
                        : AnyLayout(HStackLayout(alignment: .top, spacing: CYSpacing.md))
                    sessionLayout {
                        VStack(alignment: .leading, spacing: CYSpacing.xs) {
                            Text(verbatim: ticket.name).font(.headline).foregroundStyle(.primary)
                            if let session = TopicXcxFacts.sessionTime(start: ticket.startTime, end: ticket.endTime) {
                                Text(verbatim: session).font(.subheadline).foregroundStyle(.secondary)
                            } else {
                                if let start = ticket.startTime { LabeledContent("topic.start", value: start) }
                                if let end = ticket.endTime { LabeledContent("topic.end", value: end) }
                            }
                            if let meeting = ticket.meetingPoint { Text("topic.source.meetingPoint \(meeting)").font(.footnote).foregroundStyle(.secondary) }
                            if let refund = ticket.refundRule { Text("topic.source.refundRule \(refund)").font(.footnote).foregroundStyle(.secondary) }
                        }
                        if !typeSize.isAccessibilitySize { Spacer(minLength: CYSpacing.sm) }
                        VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: CYSpacing.xs) {
                            if paymentsOpen {
                                TopicPrice(value: ticket.price, label: "topic.price").font(.body).monospacedDigit()
                            } else if ticket.price == Decimal.zero {
                                Text("topicXcx.bar.free").font(.body)
                            }
                            if let remaining = ticket.remaining {
                                Text("topic.source.seatsLeft \(remaining)").font(.footnote).cyNumericRoll(Double(remaining)).foregroundStyle(.secondary)
                            } else {
                                Text("topic.source.seatsUnknown").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isPaidLocked)
                .accessibilityIdentifier("topic.session.row")
            }
            Text("topic.source.sessionNote.mp").font(.footnote).foregroundStyle(.secondary)
        }
        .id("topicXcx.anchor.sessions")
    }

    @ViewBuilder private func activitiesSectionCard(_ value: TopicDetail) -> some View {
        if let activities = value.activities {
            CYGroupedSectionCard("topic.activities") {
                if activities.isEmpty {
                    Text("topic.noActivities")
                        .accessibilityIdentifier("topic.activities.empty")
                        .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                }
                ForEach(Array(activities.enumerated()), id: \.offset) { idx, activity in
                    if idx > 0 { Divider().overlay(CYDS.Tone.hairline) }
                    if let activityDestination {
                        NavigationLink { activityDestination(activity.id) } label: {
                            HStack(alignment: .center, spacing: CYDS.Space.x2) {
                                VStack(alignment: .leading, spacing: 6) {
                                    TopicXcxSessionChip(startDate: activity.startDate)
                                    Text(verbatim: activity.name).cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                                    if let address = activity.addressName { Text(verbatim: address).foregroundStyle(CYDS.Tone.text2) }
                                    if let start = activity.startDate { LabeledContent("topic.start", value: start) }
                                    if let end = activity.endDate { LabeledContent("topic.end", value: end) }
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(CYDS.Tone.text3)
                                    .accessibilityHidden(true)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("topic.activity.\(activity.id)")
                        .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                    } else {
                        Text(verbatim: activity.name)
                    }
                }
            }
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: activities.isEmpty)
        }
    }

    private func availabilitySectionCard(_ value: TopicDetail) -> some View {
        CYGroupedSectionCard("topic.availability") {
            if saleClosed(value) {
                Label { Text("mpfresh.topic.closed", tableName: "MpFresh") } icon: { Image(systemName: "calendar.badge.exclamationmark") }
                    .accessibilityIdentifier("topic.saleClosed")
            } else {
                Text(LocalizedStringKey("topic.availability." + String(value.availability.rawValue)))
            }
            if value.selfPlay == 1 && selfPlayOnSale(value) {
                TopicPrice(value: value.selfPlayPrice, label: "topic.selfPlayPrice")
                if sellsSelfPlay(value) {
                    Button { asSignedIn { showingSelfPlay = true } } label: { Text("contextSelfPlay.title") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("contextSelfPlay.open")
                }
            }
        }
    }

    private func reviewsSectionCard(_ value: TopicDetail) -> some View {
        let reviews = value.reviews
        return CYGroupedSectionCard("topic.comments") {
            topicReviewSummaryHeader(reviews)
            if !reviews.ratingBars.isEmpty {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    ForEach(reviews.ratingBars, id: \.star) { bar in
                        HStack(spacing: CYDS.Space.x2) {
                            Text(verbatim: "\(bar.star)★").monospacedDigit().cyText(.meta)
                            ProgressView(value: Double(bar.percent), total: 100)
                            Text(verbatim: String(bar.count)).monospacedDigit().cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("topic.reviews.ratingBar \(bar.star) \(bar.count)"))
                    }
                }
                .accessibilityIdentifier("topic.reviews.ratingBars")
            }
            if reviews.preview.isEmpty {
                if reviews.hasConfirmedNoReviews {
                    VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                        Text(verbatim: PlayCloseCopy.text("玩过之后回来写一条，可以获得平台积分", "Leave a review after playing to earn platform points.", locale))
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text2)
                            .fixedSize(horizontal: false, vertical: true)
                        Button { asSignedIn { showsReview = true } } label: {
                            Text(verbatim: PlayCloseCopy.text("成为第一个评价的人", "Be the first to review", locale))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.cy(.secondary, fullWidth: true))
                        .accessibilityIdentifier("topic.reviews.empty")
                        .accessibilityHint(Text("context.review.title"))
                    }
                } else {
                    Text("topic.reviews.previewUnavailable")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("topic.reviews.previewUnavailable")
                }
            } else {
                ForEach(Array(reviews.preview.enumerated()), id: \.offset) { index, review in
                    Divider().overlay(CYDS.Tone.hairline)
                    UGCBlockedFilterContainer(authorName: review.authorName) {
                        TopicReviewCard(review: review, index: index)
                    }
                }
            }
            if allReviewsExpanded, let rows = allReviewRows {
                ForEach(Array(rows.dropFirst(reviews.preview.count).enumerated()), id: \.offset) { offset, review in
                    Divider().overlay(CYDS.Tone.hairline)
                    UGCBlockedFilterContainer(authorName: review.authorName) {
                        TopicReviewCard(review: review, index: reviews.preview.count + offset)
                    }
                }
            }
            if let total = reviews.commentCount, total > 5, allReviews != nil {
                Button { toggleAllReviews(topicID: value.id) } label: {
                    if allReviewsLoading {
                        Text("topic.reviews.loadingAll")
                            .cyText(.meta, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.link)
                            .cyShimmer(active: true)
                            .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                    } else if allReviewsExpanded {
                        Text("topic.reviews.collapse")
                            .cyText(.meta, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.link)
                            .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                    } else {
                        Text("topic.reviews.showAll \(total)")
                            .cyText(.meta, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.link)
                            .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                    }
                }
                .buttonStyle(.plain)
                .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: allReviewsLoading)
                .disabled(allReviewsLoading)
                .accessibilityLabel(Text(allReviewsExpanded ? "topic.reviews.collapse.a11y" : "topic.reviews.showAll.a11y"))
                .accessibilityIdentifier("topic.reviews.showAll")
            }
        }
        .environment(\.ugcSafetySubjectID, value.id)
    }

    private func topicReviewSummaryHeader(_ reviews: TopicReviews) -> some View {
        let filledStars = reviews.averageRating.map { max(0, min(5, Int($0.rounded()))) } ?? 0
        return HStack(alignment: .center, spacing: CYDS.Space.x3) {
            if let average = reviews.averageRating {
                Text(average, format: .number.precision(.fractionLength(0...1)))
                    .cyText(.dataXL)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityIdentifier("topic.reviews.average")
            } else if reviews.hasConfirmedNoReviews {
                Text(verbatim: "0")
                    .cyText(.dataXL)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text2)
            } else {
                Text("topic.reviews.ratingUnknown")
                    .cyText(.bodyMedium)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("topic.reviews.averageUnknown")
            }
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                HStack(spacing: 2) {
                    ForEach(0..<5, id: \.self) { idx in
                        Image(systemName: idx < filledStars ? "star.fill" : "star")
                            .cyText(.caption)
                            .foregroundStyle(idx < filledStars ? CYDS.Tone.text : CYDS.Tone.text3)
                    }
                }
                .accessibilityHidden(true)
                if let count = reviews.commentCount, count > 0 {
                    Text("topic.reviews.basedOn \(count)")
                        .cyText(.meta)
                        .monospacedDigit()
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("topic.reviews.count")
                } else if reviews.commentCount == nil {
                    Text("topic.reviews.countUnknown")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("topic.reviews.countUnknown")
                }
            }
            Spacer(minLength: CYDS.Space.x2)
            Button { asSignedIn { showsReview = true } } label: {
                Label("context.review.title", systemImage: "square.and.pencil")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .padding(.horizontal, CYDS.Space.x3)
                    .padding(.vertical, CYDS.Space.x2)
                    .background(CYDS.Tone.raised, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("topic.openReview")
        }
    }

    private func chaptersSectionCard(_ value: TopicDetail) -> some View {
        Group {
            if value.chapters.isEmpty {
                CYGroupedSectionCard(value.productType == 2 ? "tabBar.passport" : "topic.chapters") {
                    TopicXcxStoryEmpty()
                }
            } else {
                VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    ForEach(Array(value.chapters.enumerated()), id: \.offset) { _, chapter in
                        storyChapterCard(chapter, topic: value)
                    }
                }
            }
        }
        .id(TopicXcxTab.nodes.anchor)
        .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
    }

    private func storyChapterCard(_ chapter: TopicChapter, topic: TopicDetail) -> some View {
        CYGroupedSectionCard {
            HStack(alignment: .center, spacing: CYDS.Space.x2) {
                Text(verbatim: chapter.title)
                    .cyText(.sectionTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if chapter.locked {
                    Image(systemName: "lock.fill")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityLabel(Text("topic.lockedNotice"))
                }
            }
            TopicChapterMetaStrip(chapter: chapter)
            if let desc = chapter.description?.trimmingCharacters(in: .whitespacesAndNewlines), !desc.isEmpty, desc != "null" {
                Text(verbatim: desc)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !chapter.nodes.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(chapter.nodes.enumerated()), id: \.offset) { nodeIndex, node in
                        storyTimelineNodeRow(
                            node,
                            index: nodeIndex + 1,
                            isLast: nodeIndex == chapter.nodes.count - 1,
                            topic: topic
                        )
                    }
                }
                .padding(.top, CYDS.Space.x1)
            }
            if chapter.locked, sellsSelfPlay(topic) {
                Button {
                    asSignedIn { showingSelfPlay = true }
                } label: {
                    Label("topicXcx.paywall.unlock", systemImage: "lock.open.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary))
            }
        }
        .accessibilityIdentifier(chapter.locked ? "topic.chapter.\(chapter.id).locked" : "topic.chapter.\(chapter.id)")
    }

    private func storyTimelineNodeRow(_ node: TopicNode, index: Int, isLast: Bool, topic: TopicDetail) -> some View {
        HStack(alignment: .top, spacing: CYDS.Space.x3) {
            VStack(spacing: 0) {
                Text(verbatim: "\(index)")
                    .cyText(.caption, weight: .bold)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.bg)
                    .frame(width: 24, height: 24)
                    .background(CYDS.Tone.text, in: Circle())
                if !isLast {
                    Capsule()
                        .fill(CYDS.Tone.hairline)
                        .frame(width: 1)
                        .frame(maxHeight: .infinity)
                        .padding(.vertical, CYDS.Space.x1)
                }
            }
            .frame(width: 24)

            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                if let desc = node.description?.trimmingCharacters(in: .whitespacesAndNewlines), !desc.isEmpty, desc != "null" {
                    Text(verbatim: desc)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                storyWideNodeCard(node, topic: topic)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, isLast ? 0 : CYDS.Space.x4)
        }
    }

    private func storyWideNodeCard(_ node: TopicNode, topic: TopicDetail) -> some View {
        let foot = TopicXcxFacts.nodeFoot(node)
        let templateTitle = node.template?.title.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                Color.clear
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .overlay { storyNodeCover(node, topic: topic) }
                    .clipped()

                if !templateTitle.isEmpty {
                    LinearGradient(
                        colors: [.clear, Color.black.opacity(0.75)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 64)
                    .allowsHitTesting(false)

                    HStack(spacing: CYDS.Space.x1) {
                        Image(systemName: "play.fill")
                            .cyText(.micro)
                            .accessibilityHidden(true)
                        Text(verbatim: templateTitle)
                            .cyText(.caption, weight: .semibold)
                            .lineLimit(1)
                    }
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, CYDS.Space.x1)
                    .cyGlass(in: Capsule())
                    .padding(CYDS.Space.x2)
                }
            }
            .accessibilityHidden(templateTitle.isEmpty)

            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                if let merchant = foot.merchant {
                    HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x1) {
                        Text("topicXcx.nodeFoot \(merchant) \(foot.node)")
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text)
                            .lineLimit(2)
                        if foot.merchantCount > 1 {
                            Text("topicXcx.moreMerchants \(foot.merchantCount)")
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                } else if !node.name.isEmpty {
                    Text(verbatim: node.name)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(2)
                }
                if let address = node.address?.trimmingCharacters(in: .whitespacesAndNewlines), !address.isEmpty, address != "null" {
                    HStack(alignment: .top, spacing: CYDS.Space.x1) {
                        Image(systemName: "mappin")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                            .accessibilityHidden(true)
                        Text(verbatim: address)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .lineLimit(2)
                    }
                }
            }
            .padding(CYDS.Space.x3)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    @ViewBuilder
    private func storyNodeCover(_ node: TopicNode, topic: TopicDetail) -> some View {
        let candidates: [String?] = [
            node.template?.imageURL,
            node.images.first,
            node.merchants.first?.coverImage,
            node.merchants.first?.imageURL,
            topic.imageURL
        ]
        let fallback = (topic.productType == 2 ? MPAsset.BannerCover.feNight : MPAsset.BannerCover.routeCityCover)
            .resizable()
            .scaledToFill()
        if let raw = candidates.compactMap({ $0 }).first(where: { !$0.isEmpty && TopicChapterCards.isDisplayable($0) }),
           let url = QuestifyCardArtwork.safeURL(raw) {
            PlayerFeedRemoteImage(
                url: url,
                maxPixel: 720,
                placeholder: { fallback },
                failure: { fallback }
            )
            .accessibilityHidden(true)
        } else {
            fallback
                .accessibilityHidden(true)
        }
    }

    private func paywallSectionCard(_ value: TopicDetail) -> some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [CYDS.Tone.bg.opacity(0), CYDS.Tone.bg.opacity(0.85), CYDS.Tone.bg],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 56)
            .padding(.top, -40)
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            VStack(alignment: .center, spacing: CYDS.Space.x3) {
                G8JT.text("g8jt.paywall.title")
                    .cyText(.sheetTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.center)
                HStack(spacing: CYDS.Space.x1) {
                    Text("topic.lockedChapters")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                    Text(verbatim: String(value.lockedChapterCount))
                        .cyText(.meta, weight: .semibold)
                        .cyNumericRoll(Double(value.lockedChapterCount))
                        .foregroundStyle(CYDS.Tone.text)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("topic.lockedChapters")
                if sellsSelfPlay(value) {
                    Text(TopicXcxFacts.showsInStorePerks(value) ? "topicXcx.paywall.detail" : "topicXcx.paywall.detailNoPerks")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .multilineTextAlignment(.center)
                }
                if value.selfPlay == 1, selfPlayOnSale(value), let price = value.selfPlayPrice {
                    Text(verbatim: LocaleDisplay.money(price, locale: locale))
                        .cyText(.numericTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityIdentifier("topic.paywall.price")
                }
                if sellsSelfPlay(value) {
                    Button { asSignedIn { showingSelfPlay = true } } label: {
                        Text("topicXcx.paywall.unlock").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.primary, fullWidth: true))
                    .accessibilityIdentifier("topic.paywall.unlock")
                }
                if ticketWalletDestination != nil {
                    Button { showingTickets = true } label: {
                        Text("topicXcx.paywall.purchased")
                            .cyText(.meta, weight: .medium)
                            .foregroundStyle(CYDS.Tone.link)
                    }
                    .buttonStyle(.cy(.text, fullWidth: false))
                    .accessibilityIdentifier("topic.paywall.tickets")
                }
            }
            .padding(CYDS.Space.x5)
            .frame(maxWidth: .infinity)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .padding(.horizontal, CYDS.Space.pageX)
        }
    }
    private var detail: TopicDetail? { phase.value }
    /// REV-B B-08: MP `metaTime` from seconds, else the games' minutes, else hidden. Then 节点 and 玩法 counts.
    @ViewBuilder private func chapterSummary(_ chapter: TopicChapter, locked: Bool) -> some View {
        HStack(alignment: .top, spacing: CYSpacing.sm) {
            VStack(alignment: .leading) {
                Text(verbatim: chapter.title)
                if let seconds = chapter.totalTimeSeconds, seconds > 0 {
                    LabeledContent("topic.durationSeconds") { TopicXcxDurationText(seconds: seconds) }.cyText(.meta)
                } else if let minutes = TopicChapterCards.minutes(chapter) {
                    LabeledContent("topic.durationMinutes") { Text(minutes, format: .number).monospacedDigit() }.cyText(.meta)
                }
                if !chapter.nodes.isEmpty {
                    LabeledContent("topic.visibleChapterStops", value: String(chapter.nodes.count)).cyText(.meta)
                }
                if let plays = chapter.templateCount, plays > 0 {
                    LabeledContent("discovery.templateDetail.stat.games", value: String(plays)).cyText(.meta)
                }
            }
            if locked {
                Image(systemName: "lock.fill").foregroundStyle(.secondary).accessibilityLabel(Text("topic.lockedNotice"))
            }
        }
    }
    /// Source `topicSaleClosed`: the sale end (endDate) has passed. Mainland wall-clock source, as in the mini-program.
    /// A purchased topic keeps its 去票夹 path; an unparsable end never closes the topic.
    /// MP `formatPerkCapacity`: no value or the unlimited sentinel (Int32.max and above) → no line; negatives read 0.
    static func perkCapacity(_ value: Int?) -> Int? {
        guard let value, value < 2_147_483_647 else { return nil }
        return max(0, value)
    }

    private func saleClosed(_ value: TopicDetail) -> Bool {
        // PC-B-1-3: one rule with the bottom bar (MP `topicSaleClosed`: `saleEndAt`, else `endDate`).
        !value.isSignUp && TopicXcxFacts.saleClosed(value)
    }
    /// Guard: only an in-flight load falls back to idle; loaded/failed results are kept.
    private func settleLoading() { if phase.isLoading { phase = .idle } }
    /// MP `_loadFav`: one like_list read on entry; a tap made before it returns wins (the ledger drops the stale read).
    private func asSignedIn(_ action: () -> Void) {
        if let prompt = guestSignIn { prompt(); return }
        action()
    }
    private func toggleAllReviews(topicID: Int) {
        if allReviewsExpanded { allReviewsExpanded = false; return }
        if allReviewRows != nil { allReviewsExpanded = true; return }
        guard let allReviews, !allReviewsLoading else { return }
        allReviewsLoading = true
        Task { @MainActor in
            let outcome = await allReviews(topicID)
            allReviewsLoading = false
            guard topicID == id else { return }
            switch outcome {
            case .loaded(let rows): allReviewRows = rows; allReviewsExpanded = true
            case .unavailable: topicToastMessage = PlayCloseCopy.text("全部评价暂未加载", "All reviews aren't available yet", locale)
            case .network: topicToastMessage = PlayCloseCopy.text("网络异常，稍后再试", "Network error. Try again later", locale)
            }
        }
    }
    /// MP wave2 5b29f5a7 (`topicLikeFlag`, `_loadFav(data.id, data)`): the 收藏 state comes from the detail payload's
    /// isLike / isLiked / liked; there is no `like_list` read on entry. No flag leaves it unknown.
    private func seedFavorite() async {
        guard guestSignIn == nil else { favoriteHost = nil; favorited = nil; return }
        guard let host = favoriteHostFactory?() else { favoriteHost = nil; favorited = nil; return }
        favoriteHost = host; favorited = nil
        applyDetailLikeFlag()
    }
    /// A tap made after the detail request started wins over the late flag.
    private func applyDetailLikeFlag() {
        guard favoriteHost != nil, !favoriteBusy, favorited == nil, let value = detail, value.id == id, let liked = value.likedFlag else { return }
        favorited = liked
    }
    /// MP `toggleFav`: optimistic flip, `api/topic/like {id, type}`, roll back with a toast on failure.
    private func toggleFavorite(topicID: Int) {
        guard let host = favoriteHost, !favoriteBusy else { return }
        let next = !(favorited ?? false)
        favoriteBusy = true; favorited = next
        Task { @MainActor in
            let state = try? await host.controller.setLikeDirection(topicID: topicID, direction: TopicLikeDirection(liked: next))
            favoriteBusy = false
            switch state {
            case .awaitingReadback?, .confirmed?, .sending?:
                favoriteSentCount += 1
                topicToastMessage = next ? PlayCloseCopy.text("已收藏", "Saved", locale) : PlayCloseCopy.text("已取消收藏", "Removed from saved", locale)
            case .rejected(_, let message)?:
                favorited = !next
                favoriteFailedCount += 1
                topicToastMessage = message ?? PlayCloseCopy.text("收藏没有保存，请重试", "Not saved. Try again", locale)
            default:
                favorited = !next
                favoriteFailedCount += 1
                topicToastMessage = PlayCloseCopy.text("网络异常，收藏没有保存", "Network error. Not saved", locale)
                // An uncertain write is resolved by reading back, never by resending.
                _ = try? await host.controller.performReadback(topicID: topicID, using: host.readLiked)
                if let liked = host.controller.confirmedLiked(topicID: topicID) { favorited = liked }
            }
        }
    }
    private func load() async {
        generation += 1
        let operation = generation, captured = key
        // combined-r4 verify: a refresh of the topic already on screen (session sheet dismissed, review sent) keeps the
        // page until the new read lands. Blanking it to the skeleton removed the bar mid zoom-back, so the sheet shrank
        // into the middle of an empty page and the scroll position was lost.
        let refreshing = loadedKey == captured && detail != nil
        if !refreshing { phase = .idle; loadedKey = nil }
        guard reader.isConfigured else { return }
        if !refreshing { phase = .loading }
        defer { if operation == generation { settleLoading() } }
        do {
            let result = try await reader.topicDetail(id: id)
            try Task.checkCancellation()
            guard operation == generation, captured == key, !Task.isCancelled else { return }
            phase = .loaded(result); loadedKey = captured
        } catch is CancellationError { }
        catch {
            guard operation == generation, captured == key, !Task.isCancelled else { return }
            // A failed refresh keeps the topic the user is reading; only a first read shows the issue state.
            guard !refreshing else { return }
            phase = .failed(TopicScreenIssue(error), retry: nil); loadedKey = captured
        }
    }

    private func graduateCurrentBetaTopic() {
        guard let graduate = popupCloseActions.graduateBetaTopic else {
            showingGraduateBetaConfirm = false
            return
        }
        popupBusy = true
        Task {
            defer { popupBusy = false; showingGraduateBetaConfirm = false }
            switch await graduate(id) {
            case .success(let message):
                resultSheetTitle = PlayCloseCopy.text("已转为正式主题", "Graduated to Official Topic", locale)
                resultSheetMessage = message.isEmpty
                    ? PlayCloseCopy.text("主题已去除 Beta 标记，可继续正常售票与运营。", "The Beta tag has been removed.", locale)
                    : message
                loads.start { await load() }
            case .failure:
                topicToastMessage = PlayCloseCopy.text("转正操作未成功", "Could not graduate topic", locale)
            }
        }
    }

    private func loadClubsForTransfer() {
        guard let loadClubs = popupCloseActions.loadTransferClubs, !popupBusy else { return }
        // MP BL-201 (`topic/index.js` onTransferToClub): every transfer copies a new draft, so after one success
        // this page instance never transfers again; it points the owner to the new topic instead.
        if transferredTopicID != nil {
            topicToastMessage = PlayCloseCopy.text("已移交，请到新主题继续配置", "Already transferred. Continue in the new topic.", locale)
            return
        }
        popupBusy = true
        Task {
            defer { popupBusy = false }
            let clubs = await loadClubs()
            if clubs.isEmpty {
                topicToastMessage = PlayCloseCopy.text("你还没有可承接的俱乐部", "You don't have a club that can host this yet.", locale)
            } else {
                transferClubs = clubs
                showingClubTransferPicker = true
            }
        }
    }

    private func performTopicClubTransfer(_ club: ClubRecord) {
        guard let transfer = popupCloseActions.transferTopicToClub, transferredTopicID == nil, !popupBusy else {
            showingTransferConfirm = false
            return
        }
        popupBusy = true
        Task {
            defer { popupBusy = false; showingTransferConfirm = false }
            switch await transfer(id, club.id) {
            case .success(let newTopicID):
                transferredTopicID = newTopicID
                showingTransferredResult = true
                loads.start { await load() }
            case .failure:
                topicToastMessage = PlayCloseCopy.text("移交俱乐部未成功", "Transfer failed", locale)
            }
        }
    }

    /// release-readiness r3 run 15 (3.1.1): no injected gate and no self-play destination = nothing to buy here
    /// (square related topic, message topic), so the price and 立即解锁 stay hidden instead of opening the unavailable sheet.
    /// Owner 2026-12-01 (v1 without IAP): every mount, with or without an injected gate, hides the sale while payment is closed.
    private func selfPlayOnSale(_ value: TopicDetail) -> Bool {
        guard ReleaseMoneyWriteSwitch.paymentEnabled else { return false }
        return selfPlayOffered?(value) ?? (selfPlayDestination != nil)
    }
    private func sellsSelfPlay(_ value: TopicDetail) -> Bool {
        value.selfPlay == 1 && value.canOfferPurchase && !saleClosed(value) && selfPlayOnSale(value)
    }
    private func saveContactBeforeSelfPlay() {
        guard let save = popupCloseActions.saveUserPhoneAndName else {
            contactSaveError = PlayCloseCopy.text("暂时无法保存，请稍后再试", "Can't save right now. Try again later", locale)
            return
        }
        contactSaveError = nil
        popupBusy = true
        Task {
            defer { popupBusy = false }
            switch await save(contactRealName, contactPhone) {
            case .success:
                showingContactSheet = false
                topicToastMessage = PlayCloseCopy.text("资料已保存，请继续建单", "Contact saved. Continue placing your order", locale)
                asSignedIn { showingSelfPlay = true }
            case .failure(let error):
                // The toast sits under this sheet, so the reason shows in the sheet itself.
                // MP shows the server's own reason (e.g. 请输入正确的手机号) under the field.
                if case PublisherLifecycleError.rejected(let message) = error { contactSaveError = message }
                else { contactSaveError = PlayCloseCopy.text("保存失败，请检查姓名与手机号", "Save failed. Check name and phone", locale) }
            }
        }
    }
}

@MainActor
struct TopicChapterView: View {
    let chapter: TopicChapter
    let reader: any TopicReading
    let scope: UUID
    var publicMerchant: PublicMerchantHomeContext? = nil
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil
    private var itinerary: TopicChapterItinerary { TopicChapterItinerary(chapter: chapter) }
    var body: some View {
        Group {
            if scope != reader.scope { TopicIssueView(issue: .unavailable) }
            else {
                List {
                    Section {
                        Text(verbatim: chapter.title).cyText(.sheetTitle)
                        if let description = chapter.description { Text(verbatim: description).textSelection(.enabled) }
                        if itinerary.hasWalkingEstimates {
                            Text("topic.itinerary.estimateNotice").cyText(.bodyCompact).foregroundStyle(.secondary)
                                .accessibilityIdentifier("topic.itinerary.notice")
                        }
                    }
                    ForEach(itinerary.stops) { stop in
                        let node = stop.node
                        Section {
                            if let minutes = stop.estimatedWalkingMinutes {
                                TopicWalkingEstimate(minutes: minutes, position: stop.id)
                            }
                            LabeledContent("topic.itinerary.stopNumber", value: String(stop.id + 1)).cyText(.meta)
                            Text(verbatim: node.name).cyText(.cardTitle)
                            if let description = node.description { Text(verbatim: description).textSelection(.enabled) }
                            if let address = node.address { Text(verbatim: address) }
                            PlatformExternalMapHost(destination: .init(name: node.name, address: node.address, latitude: node.latitude, longitude: node.longitude), scope: scope, makeModel: makeExternalMaps)
                            if let hours = node.businessTime { Text(verbatim: hours) }
                            if let template = node.template {
                                Text(verbatim: template.title)
                                if let difficulty = template.difficulty { Text(verbatim: difficulty) }
                                if let players = template.players { Text(verbatim: players) }
                                if let duration = template.duration { LabeledContent("topic.durationMinutes", value: String(duration)) }
                            }
                            TopicXcxNodeFootView(node: node)
                            ForEach(Array(node.merchants.enumerated()), id: \.offset) { _, merchant in
                                if let owner = PublicMerchantOwnerID(merchant.memberID), let publicMerchant {
                                    NavigationLink { PublicMerchantHomeView(target: .ownerMemberID(owner), context: publicMerchant) } label: {
                                        Text(verbatim: merchant.name)
                                    }.accessibilityIdentifier("merchant.publicHome.topicEntry")
                                } else { Text(verbatim: merchant.name) }
                                if let hours = merchant.businessTime { Text(verbatim: hours).cyText(.meta) }
                            }
                        }
                    }
                }
            }
        }.appNavigationTitle("topic.chapter").navigationBarTitleDisplayMode(.inline).cyHideTabBar()
        .cyDomainScreen(.player)
    }
}

/// Source j5 H1 / 5ea8403f1: a server refusal (审核中 / 已下架 / 未通过, invisible to others) is final: say why and offer 返回,
/// never a retry loop and never the raw backend text. Ordinary failures keep 重试.
@MainActor private struct TopicDetailIssueState: View {
    let issue: TopicScreenIssue
    var wallet: AnyView? = nil
    var retry: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    var body: some View {
        switch issue {
        case .unauthorized:
            // MP PR10 F-W1-12: no session / 401 is not a load failure; 登录 leads, 重试 stays secondary.
            ContentUnavailableView {
                Label("topic.unauthorized", systemImage: "lock")
            } actions: { CYStateActions {
                if let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                    Button(action: signIn) { Text("mp.common.signIn") }
                        .buttonStyle(.cy(.primary, fullWidth: false))
                        .accessibilityIdentifier("topic.signIn")
                }
                if let retry {
                    Button("topic.retry", action: retry).buttonStyle(.cy(.secondary, fullWidth: false))
                }
            } }
            // Same container id as TopicIssueView: UI tests find the one 重试 by `topic.error`; 登录 keeps its own id.
            .accessibilityIdentifier("topic.error")
        case .unavailable:
            // R10-PC-B-N2: the refused state is a plain ContentUnavailableView; 返回 is its `.bordered` action.
            ContentUnavailableView {
                Label { Text("mpfresh.topic.refused.title", tableName: "MpFresh") } icon: { Image(systemName: "eye.slash") }
            } description: {
                if wallet != nil { Text("mpfresh.topic.refused.ticketValid", tableName: "MpFresh") }
            } actions: { CYStateActions {
                if let wallet {
                    NavigationLink { wallet } label: { Text("topicXcx.bar.toTickets") }
                        .buttonStyle(.cy(.primary, fullWidth: false))
                        .accessibilityIdentifier("topic.error.tickets")
                }
                Button { dismiss() } label: { Text("mpfresh.topic.back", tableName: "MpFresh") }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier("topic.error.back")
            } }
                .accessibilityIdentifier("topic.error")
        case .failed:
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                Text("mpfresh.topic.failed.title", tableName: "MpFresh").font(.title3.weight(.semibold))
                TopicIssueView(issue: issue, retry: retry)
            }
            .padding(CYSpacing.pageHorizontal)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        case .notConfigured:
            TopicIssueView(issue: issue, retry: retry)
        }
    }
}

/// 收藏 toggle feedback, split out of the topic body so it type-checks in time (coordinator 03:50 rule):
/// success when the write was sent, warning when it rolled back. The seed read-back plays nothing.
private struct TopicFavoriteHaptics: ViewModifier {
    let sent: Int
    let failed: Int
    func body(content: Content) -> some View {
        content
            .cyHaptic(.success, trigger: sent)
            .cyHaptic(.warning, trigger: failed)
    }
}
