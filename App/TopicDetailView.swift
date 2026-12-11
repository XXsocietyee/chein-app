import MapKit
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
    @State private var inAppNavTarget: TopicInAppNavTarget?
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
    @Environment(\.openURL) private var openURL
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    /// MP `_loadProgress` reads the buyer's `/api/play/nodes` only after purchase.
    @Environment(\.topicRouteGapService) private var topicRouteGapService
    @Environment(\.topicLineupMerchantDestination) private var merchantDestination
    @Environment(\.topicLineupClubDestination) private var clubDestination
    /// Same signed-in session the topic page already injects for theme records. It owns the user-info and address reads.
    @Environment(\.topicThemeRecordsSession) private var topicThemeRecordsSession
    /// 0/0 until the topic's own read lands. Never a previous topic's completed bar.
    @State private var routeDone = 0
    @State private var routeTotal = 0
    @State private var merchantRail: [TopicFreeExploreMerchantCard] = []
    @State private var merchantRailTopicID = 0
    @State private var openedMerchantMemberID: Int?
    /// Session-picker 去加入俱乐部 closes the sheet, then pushes the existing club page.
    @State private var sessionClubGate: Int?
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
    /// Signup parts from the existing user-info and address reads. Unloaded until both return.
    @State private var contactSavedName = ""
    @State private var contactBoundPhone = ""
    @State private var contactProfileLoaded = false
    @State private var contactProfileGeneration = 0
    @State private var showingContactProfileEditor = false
    @State private var showingContactParticipants = false
    @State private var contactNameDraft = ""
    @State private var contactNameError: String?
    @State private var contactNameBusy = false
    @State private var contactPhoneAlert = false
    @FocusState private var contactNameFocused: Bool
    @State private var popupBusy = false
    @State private var resultSheetTitle: String?
    @State private var resultSheetMessage: String?
    @State private var topicToastMessage: String?
    @State private var heroScrolledAway = false
    /// pp7: the 举报 line under the reviews presents the shared report sheet (same target as the toolbar menu).
    @State private var topicReportTarget: UGCReportPresentationTarget?
    @State private var tab: TopicXcxTab = .details
    /// vf 12-11 (MP `openChapter`): the story chapter card expanded in place on the 剧情 tab.
    @State private var openStoryChapterID: Int?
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
        // pp7 (MP cy-option-sheet 选择承接俱乐部, index.wxml:554): one searchable single choice; picking a club closes the
        // sheet and opens the 确认移交 dialog. Clubs are loaded before the sheet opens, so it is never empty.
        .cySheet(isPresented: $showingClubTransferPicker, onDismiss: {
            if selectedTransferClub != nil { showingTransferConfirm = true }
        }) {
            CYPickerSheet(
                title: "pp7.topicDetail.transfer.pickClub",
                options: transferClubs.map { club in (id: club.id, title: club.name, detail: club.city?.isEmpty == false ? club.city : nil) },
                selection: Binding(
                    get: { selectedTransferClub?.id },
                    set: { picked in selectedTransferClub = transferClubs.first { $0.id == picked } }
                ),
                onClose: { showingClubTransferPicker = false }
            )
            .cySheet(detents: [.medium, .large])
        }
        .cySheet(item: $inAppNavTarget) { target in
            TopicInAppMapNavigationSheet(target: target)
                .cyPlayerRoot()
                .cySheet(detents: [.large])
        }
        .cySheet(isPresented: $showingContactSheet) {
            NavigationStack {
                ScrollView {
                    contactParticipantCard
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.top, CYDS.Space.x4)
                        .padding(.bottom, CYDS.Space.x8)
                }
                .scrollDismissesKeyboard(.interactively)
                .cyLiquidCanvas()
                .navigationTitle(Text(verbatim: PlayCloseCopy.text("参与人信息", "Participant", locale)))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button { showingContactSheet = false } label: {
                            Text(verbatim: PlayCloseCopy.text("返回", "Back", locale))
                        }
                        .accessibilityLabel(PlayCloseCopy.text("返回", "Back", locale))
                    }
                }
                .navigationDestination(isPresented: $showingContactProfileEditor) {
                    if let session = topicThemeRecordsSession {
                        ProfileEditView(coordinator: session.profileEditCoordinator, sessionRevision: session.contentDetailRevision, categoryReader: session,
                                        avatarDependencies: session.profileAvatarDependencies,
                                        currentReviewReader: session.profileCurrentReviewReader, nicknameReader: session.profileNicknameReader,
                                        savedMedia: session.profileSavedMediaReaders)
                            .environmentObject(session)
                            .cyPushedChrome()
                    }
                }
                .navigationDestination(isPresented: $showingContactParticipants) {
                    if let session = topicThemeRecordsSession {
                        ProfileParticipantsView(reader: session.participantReader, coordinator: session.participantCoordinator,
                                                boundPhoneLoader: { await session.participantBoundPhone() })
                            .environmentObject(session)
                            .cyPushedChrome()
                    }
                }
                .onChange(of: showingContactProfileEditor) { _, shown in
                    if !shown { Task { await fillCheckoutProfile() } }
                }
                .onChange(of: showingContactParticipants) { _, shown in
                    if !shown { Task { await fillCheckoutProfile() } }
                }
            }
            .cyPlayerSheetGlass()
            .cyDomainSheet(detents: [.half, .full])
        }
        .onChange(of: showingContactSheet) { _, shown in
            if shown { Task { await fillCheckoutProfile() } }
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
        .cySheet(item: $topicReportTarget) { item in
            UGCReportSheet(presentation: item)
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
        contactNameError = nil
        showingContactSheet = true
    }

    /// Checkout participant card (`self-play-checkout` 参与人信息, `checkout-profile.js` profileView).
    /// Both parts present: one read-only row. A missing part is the only thing the card asks for.
    private var contactParticipantCard: some View {
        let loaded = contactProfileLoaded
        let needName = loaded && contactSavedName.isEmpty
        let needPhone = loaded && contactBoundPhone.isEmpty
        let fill = needName || needPhone
        return VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text(verbatim: PlayCloseCopy.text("参与人信息", "Participant", locale))
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
            if fill {
                contactFillCard(needName: needName, needPhone: needPhone)
            } else {
                contactSavedRow
            }
        }
    }

    private func contactFillCard(needName: Bool, needPhone: Bool) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x3) {
                Text(verbatim: PlayCloseCopy.text("姓名", "Name", locale))
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text2)
                if needName {
                    TextField(
                        "",
                        text: $contactNameDraft,
                        prompt: Text(verbatim: PlayCloseCopy.text("输入姓名", "Enter name", locale))
                            .foregroundStyle(CYDS.Tone.text3)
                    )
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .textContentType(.name)
                    .submitLabel(.done)
                    .focused($contactNameFocused)
                    .disabled(contactNameBusy)
                    .accessibilityLabel(PlayCloseCopy.text("姓名", "Name", locale))
                    .onSubmit { saveCheckoutName() }
                    .onChange(of: contactNameFocused) { _, focused in
                        if !focused { saveCheckoutName() }
                    }
                    .onChange(of: contactNameDraft) { _, _ in
                        if contactNameError != nil { contactNameError = nil }
                    }
                } else {
                    Text(verbatim: contactSavedName)
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                }
            }
            if needName, let contactNameError, !contactNameError.isEmpty {
                Text(verbatim: contactNameError)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.danger)
                    .accessibilityIdentifier("topic.contactSheet.error")
            }
            if needPhone {
                // WeChat `getPhoneNumber`. Not wired: no WeChat SDK and no `/api/getwxbindphone`.
                Button(action: {}) {
                    HStack(spacing: CYDS.Space.x3) {
                        Text(verbatim: PlayCloseCopy.text("手机号", "Phone", locale))
                            .cyText(.body)
                            .foregroundStyle(contactPhoneAlert ? CYDS.Tone.danger : CYDS.Tone.text2)
                        Spacer(minLength: CYDS.Space.x2)
                        Text(verbatim: PlayCloseCopy.text("绑定手机号", "Bind phone", locale))
                            .cyText(.body)
                            .foregroundStyle(contactPhoneAlert ? CYDS.Tone.danger : CYDS.Tone.text)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(CYDS.Tone.text3)
                    }
                    .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(PlayCloseCopy.text("绑定手机号", "Bind phone", locale))
                .accessibilityIdentifier("topic.contactSheet.bindPhone")
            } else {
                HStack(spacing: CYDS.Space.x3) {
                    Text(verbatim: PlayCloseCopy.text("手机号", "Phone", locale))
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text2)
                    Text(verbatim: Self.maskedContactPhone(contactBoundPhone))
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                }
            }
        }
        .padding(CYDS.Space.x4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    private var contactSavedRow: some View {
        Button(action: openContactProfileFix) {
            HStack(spacing: CYDS.Space.x3) {
                Text(verbatim: PlayCloseCopy.text("参与人", "Participant", locale))
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text2)
                if !contactSavedName.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: contactSavedName)
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                        if !contactBoundPhone.isEmpty {
                            Text(verbatim: Self.maskedContactPhone(contactBoundPhone))
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                }
                Spacer(minLength: CYDS.Space.x2)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(CYDS.Tone.text3)
            }
            .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(PlayCloseCopy.text("修改参与人信息", "Edit participant", locale))
        .accessibilityIdentifier("topic.contactSheet.profile")
        .padding(CYDS.Space.x4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    /// `_goFixSignupProfile`: no phone opens 个人资料; a phone opens the participant address page.
    private func openContactProfileFix() {
        guard topicThemeRecordsSession != nil else { return }
        guard !showingContactProfileEditor, !showingContactParticipants else { return }
        if contactBoundPhone.isEmpty {
            showingContactProfileEditor = true
        } else {
            showingContactParticipants = true
        }
    }

    /// `_fillCheckoutProfile`: both existing reads must return. A failure keeps the row already on screen.
    private func fillCheckoutProfile() async {
        guard showingContactSheet, let session = topicThemeRecordsSession else { return }
        contactProfileGeneration += 1
        let generation = contactProfileGeneration
        async let phoneResult = session.participantBoundPhone()
        let rows: [ProfileParticipant]
        do {
            rows = try await session.participantReader.profileParticipants()
        } catch {
            _ = await phoneResult
            return
        }
        let phone = await phoneResult
        guard showingContactSheet, generation == contactProfileGeneration else { return }
        let picked = rows.first(where: \.isDefault) ?? rows.first
        contactSavedName = picked?.fullName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        contactBoundPhone = phone ?? ""
        contactProfileLoaded = true
    }

    /// `checkout-profile.js` maskPhone: first 3 + **** + last 4 when the number is at least 7 characters.
    private static func maskedContactPhone(_ phone: String) -> String {
        guard phone.count >= 7 else { return phone }
        return "\(phone.prefix(3))****\(phone.suffix(4))"
    }
    private func content(_ value: TopicDetail) -> some View {
        ScrollView {
            // vf 12-11 (MP `.slide2`): hero, stat bar and the sticky tabs sit flush; each section spaces itself.
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                let covers = value.images.isEmpty ? (value.imageURL.map { [$0] } ?? []) : Array(value.images.prefix(9))
                TopicXcxCinematicHero(topic: value, covers: covers)
                // cloud-1205 page-motion: under the hero the facts strip, then the tab's cards, rise in once per session
                // for this topic. The hero (the zoom destination) and the pinned tab bar do not move.
                heroMetaStrip(value, covers: covers)
                    .cyPageArrival("topic.detail.\(id)", index: 0)

                Section {
                    // MP `.topic .tabcont`: 35rpx above the first block; side gutters are set per block (31rpx).
                    VStack(alignment: .leading, spacing: 0) {
                        switch tab {
                        case .details:
                            detailsTabBody(value, covers: covers)
                        case .route:
                            routeTabBody(value)
                        case .nodes:
                            storyTabBody(value)
                        }
                    }
                    .padding(.top, TopicDetailMP.rpx(35))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .id(tab)
                    .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                    .cyPageArrival("topic.detail.\(id)", index: 2)
                } header: {
                    topicTabBar(value)
                }
            }
            .padding(.bottom, CYDS.Size.button + CYDS.Space.x8)
        }
        .cyLiquidCanvas()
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
                                      preferredTicketName: sessionPreferName,
                                      onJoinClub: clubDestination == nil ? nil : { clubID in
                                          sessionClubGate = clubID
                                          showingSessionSelection = false
                                      })
                .modifier(TopicBarHeroDestination(sheet: .sessions, origin: .sessions, namespace: barHero))
                .cyPlayerSheetGlass()
                .cyDomainSheet(detents: [.half, .full])
        }
        .navigationDestination(isPresented: Binding(get: { sessionClubGate != nil }, set: { if !$0 { sessionClubGate = nil } })) {
            if let clubID = sessionClubGate, let clubDestination {
                clubDestination(clubID).cyPushedChrome()
            }
        }
        .navigationDestination(isPresented: Binding(get: { openedMerchantMemberID != nil }, set: { if !$0 { openedMerchantMemberID = nil } })) {
            if let memberID = openedMerchantMemberID, let merchantDestination {
                merchantDestination(memberID).cyPushedChrome()
            }
        }
        .task(id: "\(value.id)-\(value.isSignUp)") { await loadRouteProgress(value) }
        .task(id: value.id) { await loadExploreMerchants(value) }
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
        // pp7 (MP index.js topicTabs): 详情 / 剧情 / 路线 (free exploration: 地点), in that order.
        // vf 12-11 (MP `.ttabs`): three equal tabs, 46 pt, black, white .1 bottom line, 34.5 x 2 pt white underline.
        TopicMPTabBar(
            items: [
                (TopicXcxTab.details, "topicXcx.tab.details"),
                (TopicXcxTab.nodes, "pp7.topicDetail.tab.story"),
                (TopicXcxTab.route, value.productType == 2 ? "topicXcx.tab.places" : "topicXcx.tab.route")
            ],
            selection: $tab
        )
        .accessibilityIdentifier("topic.tabs")
    }

    @ViewBuilder
    private func heroMetaStrip(_ value: TopicDetail, covers: [String]) -> some View {
        let ownerGraduates = value.isOwner && value.betaFlag == 1 && popupCloseActions.graduateBetaTopic != nil
        let ownerTransfers = value.isOwner && popupCloseActions.loadTransferClubs != nil && popupCloseActions.transferTopicToClub != nil
        VStack(alignment: .leading, spacing: 0) {
            // pp7 (MP index.wxml:107-122): the owner's 移交给俱乐部承接 sits above the Beta card.
            if ownerTransfers {
                // MP `.topic-transfer-entry`: padding 23rpx 31rpx 0 on black.
                Button {
                    loadClubsForTransfer()
                } label: {
                    Text(verbatim: PlayCloseCopy.text("移交给俱乐部承接", "Transfer to club", locale))
                }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .accessibilityIdentifier("topic.transferClub.open")
                .padding(.top, TopicDetailMP.rpx(23))
                .padding(.horizontal, TopicDetailMP.rpx(31))
            }
            if value.betaFlag == 1 {
                // MP `.topic-beta` (black row, 8 pt inset): an info-blue 「Beta 试玩」 pill, the owner's 转为正式主题 beside it.
                HStack(alignment: .center, spacing: CYDS.Space.x2) {
                    Text("topic.source.betaBadge")
                        .cyText(.caption, weight: .bold)
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x2)
                        .frame(minHeight: TopicDetailMP.rpx(40))
                        .background(CYDS.Tone.info, in: Capsule())
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    if ownerGraduates {
                        Button {
                            showingGraduateBetaConfirm = true
                        } label: {
                            Text(verbatim: PlayCloseCopy.text("转为正式主题", "Graduate from Beta", locale))
                        }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("topic.graduateBeta.open")
                    }
                }
                .padding(CYDS.Space.x2)
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x2)
            }
            if AIGCDisclosure.isAIGenerated(publishMode: value.publishMode) {
                AIGCLabel()
                    .padding(.horizontal, TopicDetailMP.rpx(31))
                    .padding(.vertical, CYDS.Space.x2)
            }
            if RetainedPublicImageReader().enabled, covers.count > 1 {
                NativeMediaGalleryEntry(sources: covers, scope: key.scope, titleKey: "media.destination.squareImages", compact: true)
                    .padding(.horizontal, TopicDetailMP.rpx(31))
                    .padding(.vertical, CYDS.Space.x2)
            }
            topicStatBar(value)
        }
    }

    private struct TopicStatCellItem: Identifiable {
        let id: String
        let label: String
        let value: String
        var unit: String? = nil
        var numericValue: Double? = nil
        var stars: Int = 0
    }

    private func topicStatItems(_ value: TopicDetail) -> [TopicStatCellItem] {
        var items: [TopicStatCellItem] = []
        let rating = value.reviews.averageRating ?? value.averageRating
        if let rating, rating.isFinite, rating > 0 {
            let rounded = (rating * 10).rounded() / 10
            items.append(TopicStatCellItem(
                id: "rating",
                label: PlayCloseCopy.text("评分", "Rating", locale),
                value: String(format: "%.1f", rounded),
                numericValue: rounded,
                stars: max(0, min(5, Int(rating.rounded())))
            ))
        }
        if value.productType == 2 {
            let validDays = TopicXcxStatRules.freeExploreValidDays(endDate: value.endDate)
            if validDays > 0 {
                items.append(TopicStatCellItem(
                    id: "valid",
                    label: PlayCloseCopy.text("有效期", "Valid", locale),
                    value: String(validDays),
                    unit: PlayCloseCopy.text("天", "days", locale),
                    numericValue: Double(validDays)
                ))
            }
            if let merchants = value.merchantCount, merchants > 0 {
                items.append(TopicStatCellItem(
                    id: "merchants",
                    label: PlayCloseCopy.text("参与商家", "Merchants", locale),
                    value: String(merchants),
                    unit: PlayCloseCopy.text("家", "places", locale),
                    numericValue: Double(merchants)
                ))
            }
            items.append(TopicStatCellItem(
                id: "route",
                label: PlayCloseCopy.text("路线", "Route", locale),
                value: PlayCloseCopy.text("不限", "Any", locale),
                unit: PlayCloseCopy.text("任意顺序", "Any order", locale)
            ))
            return items
        }

        let chapterCount = TopicXcxFacts.buyerChapterCounts(value).story
        if chapterCount > 0 {
            items.append(TopicStatCellItem(
                id: "chapters",
                label: PlayCloseCopy.text("章节", "Chapters", locale),
                value: String(chapterCount),
                unit: PlayCloseCopy.text("章", "ch", locale),
                numericValue: Double(chapterCount)
            ))
        }
        let stopCount = value.locationCount ?? value.chapters.reduce(0) { $0 + $1.nodes.count }
        if stopCount > 0 {
            items.append(TopicStatCellItem(
                id: "stops",
                label: PlayCloseCopy.text("站点", "Stops", locale),
                value: String(stopCount),
                unit: PlayCloseCopy.text("站", "stops", locale),
                numericValue: Double(stopCount)
            ))
        }
        if let seconds = value.totalTimeSeconds, seconds > 0 {
            let hours = Double(seconds) / 3600
            if hours >= 0.5 {
                let rounded = (hours * 10).rounded() / 10
                let formatted = rounded == rounded.rounded() ? String(Int(rounded)) : String(format: "%.1f", rounded)
                items.append(TopicStatCellItem(
                    id: "hours",
                    label: PlayCloseCopy.text("预计用时", "Duration", locale),
                    value: formatted + "+",
                    unit: PlayCloseCopy.text("小时", "hrs", locale)
                ))
            } else {
                let mins = max(1, seconds / 60)
                items.append(TopicStatCellItem(
                    id: "minutes",
                    label: PlayCloseCopy.text("预计用时", "Duration", locale),
                    value: String(mins),
                    unit: PlayCloseCopy.text("分钟", "min", locale),
                    numericValue: Double(mins)
                ))
            }
        }
        if let mileage = value.totalMileage, mileage.isFinite, mileage > 0 {
            // i18n: the number and unit follow the app language (km in Chinese, mi for US English) via LocaleDisplay.
            let road = LocaleDisplay.roadNumber(kilometers: mileage, locale: locale)
            let formatted = road.formatted(.number.precision(.fractionLength(0...1)).locale(locale))
            items.append(TopicStatCellItem(
                id: "mileage",
                label: PlayCloseCopy.text("总里程", "Distance", locale),
                value: formatted,
                unit: (LocaleDisplay.usesMiles(locale) ? UnitLength.miles : UnitLength.kilometers).symbol
            ))
        }
        if let merchants = value.merchantCount, merchants > 0 {
            items.append(TopicStatCellItem(
                id: "merchants",
                label: PlayCloseCopy.text("参与商家", "Merchants", locale),
                value: String(merchants),
                unit: PlayCloseCopy.text("家", "places", locale),
                numericValue: Double(merchants)
            ))
        }
        if let start = TopicXcxFacts.monthDay(value.startDate), let end = TopicXcxFacts.monthDay(value.endDate) {
            items.append(TopicStatCellItem(
                id: "open",
                label: PlayCloseCopy.text("开放", "Open", locale),
                value: "\(start)–\(end)"
            ))
        }
        return items
    }

    /// vf 12-11 (MP `.topic .statbar`): a full-bleed near-black strip, 10 pt top/bottom, 8 pt side inset; the badge then
    /// 113 pt cells split by 31 pt white .12 hairlines; label 21rpx grey, value 37rpx/600 white, unit or stars 21rpx grey.
    @ViewBuilder
    private func topicStatBar(_ value: TopicDetail) -> some View {
        let items = topicStatItems(value)
        if !items.isEmpty {
            Group {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                        TopicXcxThemeBadgeCell(topic: value)
                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: CYDS.Space.x2, alignment: .topLeading), count: 2),
                            alignment: .leading,
                            spacing: CYDS.Space.x3
                        ) {
                            ForEach(items) { item in
                                topicStatCellView(item)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .padding(.horizontal, TopicDetailMP.rpx(31))
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .center, spacing: 0) {
                            TopicXcxThemeBadgeCell(topic: value)
                                .frame(minWidth: TopicDetailMP.rpx(226), minHeight: TopicDetailMP.rpx(112))
                            ForEach(items) { item in
                                statSeparator
                                topicStatCellView(item)
                            }
                        }
                        .padding(.horizontal, TopicDetailMP.rpx(16))
                    }
                }
            }
            .padding(.vertical, TopicDetailMP.rpx(20))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(white: 0.063))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("topic.statBar")
        }
    }

    /// MP `.statbar__sep`: 1rpx x 62rpx, white .12.
    private var statSeparator: some View {
        Rectangle()
            .fill(Color.white.opacity(0.12))
            .frame(width: CYDS.Size.hairline, height: TopicDetailMP.rpx(62))
            .accessibilityHidden(true)
    }

    private func topicStatCellView(_ item: TopicStatCellItem) -> some View {
        VStack(alignment: .center, spacing: TopicDetailMP.rpx(6)) {
            Text(verbatim: item.label)
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .lineLimit(1)
            Group {
                if let numeric = item.numericValue {
                    Text(verbatim: item.value)
                        .cyText(.cardTitle, weight: .semibold, monospacedDigit: true)
                        .cyNumericRoll(numeric)
                        .foregroundStyle(CYDS.Tone.text)
                } else {
                    Text(verbatim: item.value)
                        .cyText(.cardTitle, weight: .semibold, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text)
                }
            }
            .lineLimit(1)
            if item.stars > 0 {
                // MP `.topic .statbar__stars`: grey stars, 4rpx apart.
                HStack(spacing: TopicDetailMP.rpx(4)) {
                    ForEach(0..<item.stars, id: \.self) { _ in
                        Image(systemName: "star.fill")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
                .accessibilityHidden(true)
            } else if let unit = item.unit, !unit.isEmpty {
                Text(verbatim: unit)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, TopicDetailMP.rpx(8))
        .padding(.vertical, TopicDetailMP.rpx(4))
        .frame(minWidth: TopicDetailMP.rpx(226), minHeight: TopicDetailMP.rpx(112), alignment: .top)
        .accessibilityElement(children: .combine)
    }

    /// pp7 (MP pages/topic/index/index.wxml:158-349): 详情 runs title + 一句话 → 参与商家 → 开局前准备 → 节点介绍 →
    /// 活动内容 → 出发前 → 场次 → 参与品牌 → 组队 → 评价 → 举报 → 查看场次. The 「含 …」 includes line lives inside 出发前
    /// (`depart-notes.js`), and the audio guide row was removed from this tab (V-22, audio plays in the game only).
    /// Native-only rows (records, publisher) follow the MP sections instead of interleaving them.
    @ViewBuilder
    private func detailsTabBody(_ value: TopicDetail, covers: [String]) -> some View {
        // MP pages/topic/index/index.wxml:160: the details tab has no venue card and no points promo.
        // vf 12-11: flat MP sections on black (`det-type` headings, 31rpx gutters), no grouped cards.
        detailsSectionCard(value)
        let merchants = exploreCards(value)
        if !merchants.isEmpty {
            // MP `.topic-shops` under a 42rpx section gap.
            TopicMerchantCardsBlock(cards: merchants, owned: value.isSignUp, onSelect: openMerchant)
                .padding(.top, TopicDetailMP.rpx(42))
        }
        if value.isSignUp {
            PlayTopicPrepSection(topicID: id, onStart: prepStartAction)
                .padding(.horizontal, TopicDetailMP.rpx(31))
                .padding(.top, TopicDetailMP.rpx(27))
        }
        TopicChapterCardsSection(cards: TopicChapterCards.cards(chapters: value.chapters, routeCover: value.imageURL))
            .padding(.top, TopicDetailMP.rpx(42))
        let story = TopicDepartNotes.split(value.introduction).story
        if !story.isEmpty {
            // MP 「活动内容」 heads the story lead (index.wxml:211-216): 27rpx, line-height 1.75, light grey.
            TopicMPSection(Text("topicXcx.section.contents")) {
                Text(verbatim: story)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text.opacity(0.81))
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("topic.story")
            }
        }
        TopicDepartSection(items: TopicDepartNotes.items(for: value))
        if value.productType == 2 {
            sessionsSectionCard(value)
        }
        let lineup = TopicXcxFacts.lineup(value)
        if !lineup.isEmpty {
            // MP `.topic .lineup .det-type { margin: 42rpx 0 8rpx }`.
            TopicMPSection(Text("topicXcx.section.lineup"), titleGap: TopicDetailMP.rpx(8)) {
                TopicXcxLineup(
                    members: lineup,
                    publicMerchant: publicMerchant,
                    imagesByKey: lineupImages(value),
                    isFreeExplore: value.productType == 2
                )
            }
        }
        TopicTeamsCard(topic: value)
            .padding(.horizontal, TopicDetailMP.rpx(31))
            .padding(.top, TopicDetailMP.rpx(42))
        reviewsSectionCard(value)
        if value.reportableTopic {
            // MP index.wxml:345 (2026-11-26) `.ugc-report--block`: a plain right-aligned 举报 caption under the reviews.
            Button {
                asSignedIn {
                    topicReportTarget = UGCReportPresentationTarget(
                        target: .topic(id: value.id),
                        subjectTitle: value.name,
                        authorMemberID: value.ownerMemberID,
                        authorName: value.clubName
                    )
                }
            } label: {
                Text("ugc.safety.action.report", tableName: "UGCSafety")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(CYPressScaleStyle())
            .padding(.horizontal, TopicDetailMP.rpx(31))
            .padding(.top, TopicDetailMP.rpx(12))
            .accessibilityIdentifier("topic.report.line")
        }
        // MP 查看场次 (index.wxml:348) closes the tab: the topic's sessions, each opening its session detail.
        activitiesSectionCard(value)
        if let records = reader as? any TopicThemeRecordsReading {
            NavigationLink {
                TopicThemeRecordsView(topicID: value.id, topicName: value.name, reader: records)
            } label: {
                TopicMPRowLabel(systemImage: "clock") {
                    Text("topicXcx.records.title")
                }
            }
            .buttonStyle(CYPressScaleStyle())
            .padding(.horizontal, TopicDetailMP.rpx(31))
            .padding(.top, TopicDetailMP.rpx(27))
            .accessibilityIdentifier("topic.records.entry")
        }
        if let publisherDestination {
            publisherDestination(value)
                .padding(.horizontal, TopicDetailMP.rpx(31))
                .padding(.top, TopicDetailMP.rpx(42))
        }
    }

    private func audioGuideCard(audioURL: String, duration: Int?) -> some View {
        CYGroupedSectionCard {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                HStack(spacing: CYDS.Space.x2) {
                    Image(systemName: "waveform")
                        .cyText(.bodyCompact, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .frame(width: 32, height: 32)
                        .background(CYDS.Tone.raised, in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: PlayCloseCopy.text("主题音频讲解", "Audio guide", locale))
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text)
                        if let duration, duration > 0 {
                            Text(verbatim: PlayCloseCopy.text("\(duration) 秒 · 语音导览", "\(duration)s · Voice guide", locale))
                                .cyText(.caption)
                                .monospacedDigit()
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                PlatformAudioHost(rawURL: audioURL, scope: reader.scope, makeModel: makeAudio)
            }
        }
        .accessibilityIdentifier("topic.audioGuide")
    }

    @ViewBuilder
    private func contentIncludesSectionCard(_ value: TopicDetail) -> some View {
        let includes = TopicXcxFacts.includes(value)
        if !includes.isEmpty {
            CYGroupedSectionCard("topicXcx.section.contents") {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    ForEach(Array(includes.enumerated()), id: \.offset) { index, item in
                        let row = includeDisplay(item)
                        HStack(alignment: .center, spacing: CYDS.Space.x2) {
                            Image(systemName: row.icon)
                                .cyText(.meta, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text2)
                                .frame(width: 20, alignment: .center)
                                .accessibilityHidden(true)
                            Text(verbatim: row.text)
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.text)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityIdentifier("topic.includes.\(index)")
                    }
                }
            }
            .accessibilityIdentifier("topic.includes")
        }
    }

    private func includeDisplay(_ item: TopicXcxFacts.Include) -> (icon: String, text: String) {
        switch item {
        case .chapters(let n):
            return ("book.pages", appLocalized("topicXcx.include.chapters \(n)", locale: locale))
        case .chapterBreakdown(let story, let endings):
            return ("book.pages", PlayCloseCopy.text("\(story) 个主线章节 · \(endings) 个结局", "\(story) chapters · \(endings) endings", locale))
        case .stops(let n):
            return ("mappin.and.ellipse", PlayCloseCopy.text("\(n) 个探索站点", "\(n) stops", locale))
        case .plays(let n):
            return ("gamecontroller", appLocalized("topicXcx.include.plays \(n)", locale: locale))
        case .audioMinutes(let n):
            return ("waveform", appLocalized("topicXcx.include.audioMinutes \(n)", locale: locale))
        case .audio:
            return ("waveform", appLocalized("topicXcx.include.audio", locale: locale))
        case .medal(let name):
            if let name, !name.isEmpty {
                return ("medal.fill", PlayCloseCopy.text("通关勋章 · \(name)", "Completion badge · \(name)", locale))
            }
            return ("medal.fill", PlayCloseCopy.text("主题通关勋章", "Completion badge", locale))
        case .coupon:
            return ("ticket.fill", PlayCloseCopy.text("通关奖励优惠券", "Completion reward coupon", locale))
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

    /// pp7 (MP index.wxml:351-401): 剧情 runs story fan → 人物 → 章节 / 护照 cards → 主要角色 → empty (路线配置中) → paywall.
    /// vf 12-11: the fan is the MP `cy-story-fan` port, followed by the centred title + meta (`story-head`) and the
    /// subtitle lead (`story-lead`); sections are flat on black.
    @ViewBuilder
    private func storyTabBody(_ value: TopicDetail) -> some View {
        let fanCards = TopicChapterCards.cards(chapters: value.chapters, routeCover: value.imageURL)
        if !fanCards.isEmpty {
            TopicStoryFan(cards: fanCards)
                .padding(.top, -TopicDetailMP.rpx(35))
            storyHead(value)
        }
        if let cast = value.castConfig, !cast.cast.isEmpty {
            TopicMPSection(Text("topic.cast")) {
                TopicCastRow(config: cast)
            }
        }
        storyChaptersPreviewSection(value)
        G6TopicCharactersSection(chapters: value.chapters)
            .padding(.horizontal, TopicDetailMP.rpx(31))
        if value.showStoryPaywall {
            paywallSectionCard(value)
        }
        TopicStoryParticipationLink(topicID: id, chapters: value.chapters)
            .padding(.horizontal, TopicDetailMP.rpx(31))
    }

    /// MP `.story-head` (42rpx bold title, 23rpx grey meta, centred) and `.story-lead` (29rpx, line-height 1.8, light grey).
    private func storyHead(_ value: TopicDetail) -> some View {
        let subtitle = value.subtitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return VStack(alignment: .leading, spacing: TopicDetailMP.rpx(23)) {
            VStack(alignment: .center, spacing: TopicDetailMP.rpx(4)) {
                Text(verbatim: value.name)
                    .cyText(.sheetTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                storyMeta(value)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("topic.story.head")
            if !subtitle.isEmpty, subtitle != "null" {
                Text(verbatim: subtitle)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text.opacity(0.84))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("topic.story.lead")
            }
        }
        .padding(.top, TopicDetailMP.rpx(15))
        .padding(.horizontal, TopicDetailMP.rpx(31))
    }

    /// MP `storyMeta`: chapters (or N 家商家 · 任意顺序) · duration · distance; a missing part is left out.
    @ViewBuilder
    private func storyMeta(_ value: TopicDetail) -> some View {
        let free = value.productType == 2
        let chapters = TopicXcxFacts.buyerChapterCounts(value).story
        let shops = value.merchantCount ?? 0
        let seconds = (value.totalTimeSeconds ?? 0) > 0 ? value.totalTimeSeconds : nil
        let distance = (value.totalMileage ?? 0) > 0 ? value.totalMileage.flatMap { LocaleDisplay.distance(kilometers: $0, locale: locale) } : nil
        let hasLead = free || chapters > 0
        HStack(spacing: TopicDetailMP.rpx(8)) {
            if free {
                if shops > 0 {
                    Text("vf1211.topic.story.shops \(shops)")
                    Text(verbatim: "\u{B7}")
                }
                G8JT.text("g8jt.stat.routeAnyOrder")
            } else if chapters > 0 {
                Text("topicXcx.include.chapters \(chapters)")
            }
            if let seconds {
                if hasLead { Text(verbatim: "\u{B7}") }
                TopicXcxDurationText(seconds: seconds)
            }
            if let distance {
                if hasLead || seconds != nil { Text(verbatim: "\u{B7}") }
                Text(verbatim: distance)
            }
        }
        .monospacedDigit()
    }

    @ViewBuilder
    private func storyChaptersPreviewSection(_ value: TopicDetail) -> some View {
        // MP `buildStoryCards`: one card per chapter, ending chapters hidden (no spoilers).
        let chapters = value.chapters.filter { !TopicXcxFacts.isEndingChapterName($0.title) && !$0.title.isEmpty }
        Group {
            if value.chapters.isEmpty {
                // MP `cy-empty` 路线配置中 + 浏览其他主题.
                TopicXcxStoryEmpty()
                    .padding(.horizontal, TopicDetailMP.rpx(31))
                    .padding(.top, TopicDetailMP.rpx(42))
            } else if !chapters.isEmpty {
                // MP `.det-type.story-sec`: 章节, or 护照 for free exploration; cards 23rpx apart.
                TopicMPSection(Text(value.productType == 2 ? "tabBar.passport" : "topic.chapters"), top: TopicDetailMP.rpx(38)) {
                    VStack(alignment: .leading, spacing: TopicDetailMP.rpx(23)) {
                        ForEach(Array(chapters.enumerated()), id: \.offset) { idx, chapter in
                            storyPreviewChapterCard(chapter, index: idx, count: chapters.count, topic: value)
                        }
                    }
                }
            }
        }
        .id(TopicXcxTab.nodes.anchor)
        .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
    }

    /// MP `chapterLabel`: 第一章 … (终章 for the last of three or more); nothing when the name already carries it.
    private func storyChapterLabel(_ chapter: TopicChapter, index: Int, count: Int, freeExplore: Bool) -> Text? {
        if freeExplore { return Text("vf1211.topic.story.pageLabel \(index + 1)") }
        let title = chapter.title.trimmingCharacters(in: .whitespacesAndNewlines)
        // 第…章 / 终章 / 序章 written into the name.
        if title.hasPrefix("\u{7B2C}"), title.prefix(8).contains(Character("\u{7AE0}")) { return nil }
        if title.hasPrefix("\u{7EC8}\u{7AE0}") || title.hasPrefix("\u{5E8F}\u{7AE0}") { return nil }
        if index == count - 1, count > 2 { return Text("vf1211.topic.story.finalChapter") }
        let number: String
        if LocaleDisplay.isChinese(locale) {
            let speller = NumberFormatter()
            speller.locale = Locale(identifier: "zh-Hans")
            speller.numberStyle = .spellOut
            number = speller.string(from: NSNumber(value: index + 1)) ?? String(index + 1)
        } else {
            number = String(index + 1)
        }
        return Text("vf1211.topic.story.chapterLabel \(number)")
    }

    /// vf 12-11 (MP `.topic .story-cc`): an 81 pt photo card (19 pt radius) with the label + title top-left and a
    /// round chevron top-right; a tap opens it in place to 288 pt with the chapter guide and meta chip at the bottom.
    /// A locked card shows a lock and opens the self-play sheet instead.
    private func storyPreviewChapterCard(_ chapter: TopicChapter, index: Int, count: Int, topic: TopicDetail) -> some View {
        let isOpen = openStoryChapterID == chapter.id && !chapter.locked
        let label = storyChapterLabel(chapter, index: index, count: count, freeExplore: topic.productType == 2)
        let excerpt: String = {
            let trimmed = chapter.description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !trimmed.isEmpty, trimmed != "null" {
                return TopicXcxFacts.chapterGuide(description: trimmed)
            }
            return PlayCloseCopy.text("解锁章节查看完整剧情与探索线索。", "Unlock to reveal the full story and clues.", locale)
        }()
        let canUnlock = chapter.locked && sellsSelfPlay(topic)
        let shape = RoundedRectangle(cornerRadius: TopicDetailMP.rpx(38), style: .continuous)
        return Button {
            if chapter.locked {
                if canUnlock { asSignedIn { showingSelfPlay = true } }
                return
            }
            if reduceMotion {
                openStoryChapterID = isOpen ? nil : chapter.id
            } else {
                withAnimation(CYMotion.smooth) { openStoryChapterID = isOpen ? nil : chapter.id }
            }
        } label: {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: isOpen ? TopicDetailMP.rpx(577) : TopicDetailMP.rpx(162))
                .overlay { storyNodeCover(chapterCover: chapter, topic: topic).brightness(chapter.locked ? -0.28 : 0) }
                .overlay {
                    if isOpen {
                        CYProgressiveCardBlur(start: 0.4, darkScrim: true) { storyNodeCover(chapterCover: chapter, topic: topic) }
                    }
                }
                .overlay {
                    LinearGradient(
                        stops: isOpen
                            ? [.init(color: Color.black.opacity(0.6), location: 0), .init(color: .clear, location: 0.28),
                               .init(color: Color.black.opacity(0.55), location: 0.56), .init(color: Color.black.opacity(0.94), location: 1)]
                            : [.init(color: Color.black.opacity(0.78), location: 0), .init(color: Color.black.opacity(0.25), location: 0.7)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .accessibilityHidden(true)
                }
                .overlay(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: TopicDetailMP.rpx(4)) {
                        if let label {
                            label
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.onMedia.opacity(0.7))
                        }
                        Text(verbatim: chapter.title)
                            .cyText(.bodyCompact, weight: .bold)
                            .foregroundStyle(CYDS.Tone.onMedia)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                    }
                    .padding(.top, TopicDetailMP.rpx(27))
                    .padding(.leading, TopicDetailMP.rpx(31))
                    .padding(.trailing, TopicDetailMP.rpx(100))
                }
                .overlay(alignment: .topTrailing) {
                    Image(systemName: chapter.locked ? "lock.fill" : "chevron.right")
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.onMedia)
                        .rotationEffect(.degrees(chapter.locked ? 0 : (isOpen ? -90 : 90)))
                        .frame(width: TopicDetailMP.rpx(54), height: TopicDetailMP.rpx(54))
                        .background(Color.white.opacity(0.16), in: Circle())
                        .padding(TopicDetailMP.rpx(27))
                        .accessibilityHidden(true)
                }
                .overlay(alignment: .bottomLeading) {
                    if isOpen {
                        VStack(alignment: .leading, spacing: TopicDetailMP.rpx(19)) {
                            Text(verbatim: excerpt)
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.onMedia.opacity(0.85))
                                .lineLimit(3)
                                .multilineTextAlignment(.leading)
                            TopicChapterMetaStrip(chapter: chapter)
                                .foregroundStyle(CYDS.Tone.onMedia.opacity(0.9))
                                .padding(.horizontal, TopicDetailMP.rpx(17))
                                .padding(.vertical, TopicDetailMP.rpx(6))
                                .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: TopicDetailMP.rpx(17), style: .continuous))
                        }
                        .padding(TopicDetailMP.rpx(31))
                        .transition(.opacity)
                    }
                }
                .clipShape(shape)
                .contentShape(shape)
        }
        .buttonStyle(CYPressScaleStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text(LocalizedStringKey(chapter.locked ? "topicXcx.paywall.unlock" : (isOpen ? "topic.chapterCard.expanded" : "topic.chapterCard.collapsed"))))
        .accessibilityIdentifier(chapter.locked ? "topic.story.chapter.\(chapter.id).locked" : "topic.story.chapter.\(chapter.id)")
    }

    /// The chapter's own image, else the route cover (MP `pickChapterImages`), else the bundled route art.
    @ViewBuilder
    private func storyNodeCover(chapterCover chapter: TopicChapter, topic: TopicDetail) -> some View {
        let fallback = (topic.productType == 2 ? MPAsset.BannerCover.feNight : MPAsset.BannerCover.routeCityCover)
            .resizable()
            .scaledToFill()
        let candidates: [String?] = chapter.imageSources.map { Optional($0) } + [topic.imageURL]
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

    /// vf 12-11 (MP `.route-top` + `.davidxfxi`): progress and map, the `route-note` card (coloured key chip + grey line on
    /// card grey, 27rpx radius), the merchants, then each non-ending chapter's title and its stop rows — all flat on black.
    @ViewBuilder
    private func routeTabBody(_ value: TopicDetail) -> some View {
        let pins = TopicXcxRouteSection.mapPins(value)
        let merchants = exploreCards(value)
        let free = value.productType == 2
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: TopicDetailMP.rpx(23)) {
                if routeTotal > 0 || !pins.isEmpty {
                    TopicRouteMapAndTeamsSection(
                        pins: pins,
                        completedCount: routeDone,
                        totalCount: routeTotal,
                        isFreeExplore: free,
                        onSelectPin: { pin in
                            let node = value.chapters.flatMap(\.nodes).first {
                                $0.name == pin.name && $0.latitude == pin.latitude && $0.longitude == pin.longitude
                            }
                            if let node, let url = TopicStopMapsLink.url(for: node) {
                                openURL(url)
                            }
                        }
                    )
                    .clipShape(RoundedRectangle(cornerRadius: TopicDetailMP.rpx(27), style: .continuous))
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("topic.route.map")
                }

                // MP `.topic .route-note`: key chip (固定路线 warm orange / 没有固定路线 green, dark text, 21rpx/700) beside
                // the 25rpx light grey sentence, on a 27rpx-radius card grey card.
                HStack(alignment: .firstTextBaseline, spacing: TopicDetailMP.rpx(19)) {
                    Text(free ? "u9cde.topic.routeNote.free" : "u9cde.topic.routeNote.fixed")
                        .cyText(.caption, weight: .bold)
                        .foregroundStyle(CYDS.Tone.onAccent)
                        .padding(.horizontal, TopicDetailMP.rpx(15))
                        .padding(.vertical, TopicDetailMP.rpx(6))
                        .background(free ? CYDS.Tone.success : CYDS.Tone.warning,
                                    in: RoundedRectangle(cornerRadius: TopicDetailMP.rpx(15), style: .continuous))
                        .fixedSize()
                        .accessibilityIdentifier("topic.route.note")
                    Text(verbatim: routeSummaryText(value))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text.opacity(0.81))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("topic.route.noteText")
                }
                .padding(.vertical, TopicDetailMP.rpx(23))
                .padding(.horizontal, TopicDetailMP.rpx(27))
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: TopicDetailMP.rpx(27), style: .continuous))

                if value.chapters.allSatisfy({ $0.nodes.isEmpty }) {
                    // MP cy-empty 路线配置中 + 浏览其他主题 (index.wxml:428-429).
                    CYEmptyState(
                        systemImage: "map",
                        "u9cde.topic.routeConfiguring",
                        messageIdentifier: "topic.route.empty",
                        actionTitle: rootTabSwitch.isAvailable ? "topicXcx.route.browseOthers" : nil,
                        actionIdentifier: "topic.route.browseOthers",
                        action: rootTabSwitch.isAvailable ? { rootTabSwitch(.publish) } : nil
                    )
                }
            }
            .padding(.horizontal, TopicDetailMP.rpx(31))

            if !merchants.isEmpty {
                TopicMerchantCardsBlock(cards: merchants, owned: value.isSignUp, counted: false, onSelect: openMerchant)
                    .padding(.top, TopicDetailMP.rpx(42))
            }

            // pp7 (MP index.wxml:430-454): city orienteering lists each non-ending chapter that has stops; free
            // exploration has no fixed route, so no chapter list. The paywall lives on the 剧情 tab only.
            if !free, !routeChapters(value).isEmpty {
                chaptersSectionCard(value)
                    .padding(.horizontal, TopicDetailMP.rpx(31))
            }
        }
        .id(TopicXcxTab.route.anchor)
    }

    private func routeSummaryText(_ value: TopicDetail) -> String {
        let separator = appLocalized("i18nR3.clauseSeparator", locale: locale)
        let end = appLocalized("i18nR3.sentenceEnd", locale: locale)
        if value.productType == 2 {
            let shops = value.merchantCount ?? 0
            return shops > 0 ? appLocalized("topicXcx.routeNote.freeShops \(shops)", locale: locale)
                             : appLocalized("topicXcx.routeNote.free", locale: locale)
        }
        var parts = [appLocalized("topicXcx.routeNote.inOrder", locale: locale)]
        let stops = value.chapters.reduce(0) { $0 + $1.nodes.count }
        if stops > 0 { parts.append(appLocalized("topicXcx.routeNote.stops \(stops)", locale: locale)) }
        if let km = value.totalMileage, km > 0 {
            let formatted = km.formatted(.number.precision(.fractionLength(0...1)))
            let walk = LocaleDisplay.distanceArgument(
                meters: km * 1000,
                zhText: appLocalized("playx.finishRoute.km \(formatted)", locale: locale),
                locale: locale
            )
            parts.append(appLocalized("topicXcx.routeNote.walkDistance \(walk)", locale: locale))
        }
        let gifts = TopicXcxFacts.giftStopCount(value)
        if gifts > 0 { parts.append(appLocalized("topicXcx.routeNote.gifts \(gifts)", locale: locale)) }
        return parts.joined(separator: separator) + end
    }

    private func exploreCards(_ value: TopicDetail) -> [TopicFreeExploreMerchantCard] {
        guard value.productType == 2 else { return [] }
        if merchantRailTopicID == value.id { return merchantRail }
        return TopicFreeExploreMerchantCard.cards(fromChapters: value.chapters)
    }

    private func openMerchant(_ card: TopicFreeExploreMerchantCard) {
        guard merchantDestination != nil, card.memberID > 0 else { return }
        openedMerchantMemberID = card.memberID
    }

    /// Bought topics use `/api/play/nodes`. Everyone else, and a failed or empty read, stays at 0 done.
    private func loadRouteProgress(_ topic: TopicDetail) async {
        let fallback = TopicRouteProgress.fallback(topic)
        routeDone = fallback.done
        routeTotal = fallback.total
        guard topic.isSignUp, let service = topicRouteGapService?() else { return }
        let data = await service.fetchTopicRouteNodes(topicID: topic.id).data
        guard !Task.isCancelled else { return }
        if let bought = TopicRouteProgress.bought(data) {
            routeDone = bought.done
            routeTotal = bought.total
        }
    }

    private func loadExploreMerchants(_ topic: TopicDetail) async {
        guard topic.productType == 2 else {
            merchantRail = []
            merchantRailTopicID = topic.id
            return
        }
        let base = TopicFreeExploreMerchantCard.cards(fromChapters: topic.chapters)
        merchantRail = base
        merchantRailTopicID = topic.id
        guard let service = topicRouteGapService?() else { return }
        let catalog = await service.fetchFreeExploreCatalog(topicID: topic.id).data
        guard !Task.isCancelled else { return }
        merchantRail = base.isEmpty
            ? TopicFreeExploreMerchantCard.cards(fromCatalog: catalog)
            : TopicFreeExploreMerchantCard.overlay(base, catalog: catalog)
        merchantRailTopicID = topic.id
    }

    @ViewBuilder private func detailsSectionCard(_ value: TopicDetail) -> some View {
        let subtitle = value.subtitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasSubtitle = !(subtitle ?? "").isEmpty && subtitle != "null"
        let hasTitle = !value.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasContent = hasTitle || hasSubtitle || (value.locationCount ?? 0) > 0
        if hasContent {
            // MP `det3 > det-type` (the topic name, first block so no top margin) over `cont1 .txt1`
            // (the subtitle, 25rpx grey, 12rpx inset).
            TopicMPSection(hasTitle ? Text(verbatim: value.name) : nil, top: 0) {
                if hasSubtitle, let subtitle {
                    Text(verbatim: subtitle)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, TopicDetailMP.rpx(12))
                }
                if (value.locationCount ?? 0) > 0 {
                    TopicTotalStops(count: value.locationCount, identifier: "topic.totalStops")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .padding(.leading, TopicDetailMP.rpx(12))
                }
            }
            .id(TopicXcxTab.details.anchor)
            .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
        } else {
            Color.clear.frame(height: 0).id(TopicXcxTab.details.anchor)
        }
    }

    /// vf 12-11 (MP `.det5` 场次 + `.sess`): one card per session — name 28rpx/600, time / 集合点 / 退改 24rpx grey on the
    /// left, price 28rpx/700 and 余 N 席 on the right; 32rpx radius, 28/32rpx padding, 16rpx apart.
    private func sessionsSectionCard(_ value: TopicDetail) -> some View {
        TopicMPSection(Text("topic.source.sessions"), titleGap: TopicDetailMP.rpx(16)) {
            if let capacity = Self.perkCapacity(value.perkSellableCapacity) {
                Text("topic.source.perkCapacity \(capacity)")
                    .cyText(.caption)
                    .cyNumericRoll(Double(capacity))
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("topic.session.capacity")
            }
            let paymentsOpen = ReleaseMoneyWriteSwitch.paymentEnabled
            VStack(alignment: .leading, spacing: TopicDetailMP.rpx(16)) {
                ForEach(Array(value.tickets.enumerated()), id: \.offset) { _, ticket in
                    let isPaidLocked = !paymentsOpen && (ticket.price == nil || (ticket.price ?? 0) > 0)
                    Button {
                        guard !showingSessionSelection, !isPaidLocked else { return }
                        sessionPreferName = ticket.name.trimmingCharacters(in: .whitespacesAndNewlines)
                        showingSessionSelection = true
                    } label: {
                        let sessionLayout = typeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))
                            : AnyLayout(HStackLayout(alignment: .center, spacing: TopicDetailMP.rpx(28)))
                        sessionLayout {
                            VStack(alignment: .leading, spacing: TopicDetailMP.rpx(6)) {
                                Text(verbatim: ticket.name)
                                    .cyText(.bodyCompact, weight: .semibold)
                                    .foregroundStyle(CYDS.Tone.text)
                                if let session = TopicXcxFacts.sessionTime(start: ticket.startTime, end: ticket.endTime) {
                                    Text(verbatim: session).cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                                } else {
                                    if let start = ticket.startTime { LabeledContent("topic.start", value: start).cyText(.caption).foregroundStyle(CYDS.Tone.text2) }
                                    if let end = ticket.endTime { LabeledContent("topic.end", value: end).cyText(.caption).foregroundStyle(CYDS.Tone.text2) }
                                }
                                if let meeting = ticket.meetingPoint { Text("topic.source.meetingPoint \(meeting)").cyText(.caption).foregroundStyle(CYDS.Tone.text3) }
                                if let refund = ticket.refundRule { Text("topic.source.refundRule \(refund)").cyText(.caption).foregroundStyle(CYDS.Tone.text3) }
                            }
                            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                            VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: TopicDetailMP.rpx(6)) {
                                if paymentsOpen {
                                    TopicPrice(value: ticket.price, label: "topic.price")
                                        .cyText(.bodyCompact, weight: .bold, monospacedDigit: true)
                                        .foregroundStyle(CYDS.Tone.text)
                                } else if ticket.price == Decimal.zero {
                                    Text("topicXcx.bar.free").cyText(.bodyCompact, weight: .bold).foregroundStyle(CYDS.Tone.text)
                                }
                                if let remaining = ticket.remaining {
                                    Text("topic.source.seatsLeft \(remaining)").cyText(.caption).cyNumericRoll(Double(remaining)).foregroundStyle(CYDS.Tone.text3)
                                } else {
                                    Text("topic.source.seatsUnknown").cyText(.caption).foregroundStyle(CYDS.Tone.text3)
                                }
                            }
                        }
                        .padding(.vertical, TopicDetailMP.rpx(28))
                        .padding(.horizontal, TopicDetailMP.rpx(32))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: TopicDetailMP.rpx(32), style: .continuous))
                        .accessibilityElement(children: .combine)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(CYPressScaleStyle())
                    .disabled(isPaidLocked)
                    .accessibilityIdentifier("topic.session.row")
                }
            }
            Text("topic.source.sessionNote.mp").cyText(.caption).foregroundStyle(CYDS.Tone.text3)
        }
        .id("topicXcx.anchor.sessions")
    }

    /// vf 12-11 (MP `.topic .topic-audio` 查看场次 row): each session is a card grey row — calendar icon, text, chevron —
    /// 27rpx radius, 24/28rpx padding, 27rpx above. No section heading (the MP row has none).
    @ViewBuilder private func activitiesSectionCard(_ value: TopicDetail) -> some View {
        if let activities = value.activities {
            VStack(alignment: .leading, spacing: TopicDetailMP.rpx(16)) {
                if activities.isEmpty {
                    TopicMPRowLabel(systemImage: "calendar", showsChevron: false) {
                        Text("topic.noActivities")
                    }
                    .accessibilityIdentifier("topic.activities.empty")
                    .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                }
                ForEach(Array(activities.enumerated()), id: \.offset) { _, activity in
                    if let activityDestination {
                        NavigationLink { activityDestination(activity.id) } label: {
                            TopicMPRowLabel(systemImage: "calendar") {
                                VStack(alignment: .leading, spacing: TopicDetailMP.rpx(6)) {
                                    TopicXcxSessionChip(startDate: activity.startDate)
                                    Text(verbatim: activity.name)
                                    if let address = activity.addressName {
                                        Text(verbatim: address).cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                                    }
                                    if let start = activity.startDate { LabeledContent("topic.start", value: start).cyText(.caption).foregroundStyle(CYDS.Tone.text2) }
                                    if let end = activity.endDate { LabeledContent("topic.end", value: end).cyText(.caption).foregroundStyle(CYDS.Tone.text2) }
                                }
                            }
                        }
                        .buttonStyle(CYPressScaleStyle())
                        .accessibilityIdentifier("topic.activity.\(activity.id)")
                        .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                    } else {
                        TopicMPRowLabel(systemImage: "calendar", showsChevron: false) {
                            Text(verbatim: activity.name)
                        }
                    }
                }
            }
            .padding(.horizontal, TopicDetailMP.rpx(31))
            .padding(.top, TopicDetailMP.rpx(27))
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
        // vf 12-11 (MP `.det6`): flat 评价 section; the empty state is one card grey card that opens 写评价.
        return TopicMPSection(Text("topic.comments")) {
            // pp7 (MP index.wxml:284-288): with no reviews the whole card is the 写评价 entry (还没有评价); the score row,
            // distribution and list appear only once someone has reviewed.
            if !reviews.hasConfirmedNoReviews {
                topicReviewSummaryHeader(reviews)
            }
            if !reviews.ratingBars.isEmpty {
                // MP `.rev-dist`: 5 pt white .07 track with a gold fill, star label and count in caption grey.
                VStack(alignment: .leading, spacing: TopicDetailMP.rpx(8)) {
                    ForEach(reviews.ratingBars, id: \.star) { bar in
                        HStack(spacing: TopicDetailMP.rpx(14)) {
                            Text(verbatim: "\(bar.star)★")
                                .cyText(.caption, monospacedDigit: true)
                                .foregroundStyle(CYDS.Tone.text2)
                                .frame(minWidth: TopicDetailMP.rpx(48), alignment: .leading)
                            Capsule()
                                .fill(Color.white.opacity(0.07))
                                .frame(height: TopicDetailMP.rpx(10))
                                .overlay(alignment: .leading) {
                                    GeometryReader { proxy in
                                        Capsule()
                                            .fill(CYCinemaTicket.gold)
                                            .frame(width: proxy.size.width * CGFloat(min(max(bar.percent, 0), 100)) / 100)
                                    }
                                }
                                .clipShape(Capsule())
                            Text(verbatim: String(bar.count))
                                .cyText(.caption, monospacedDigit: true)
                                .foregroundStyle(CYDS.Tone.text3)
                                .frame(minWidth: TopicDetailMP.rpx(44), alignment: .trailing)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("topic.reviews.ratingBar \(bar.star) \(bar.count)"))
                    }
                }
                .accessibilityIdentifier("topic.reviews.ratingBars")
            }
            if reviews.preview.isEmpty {
                if reviews.hasConfirmedNoReviews {
                    Button { asSignedIn { showsReview = true } } label: {
                        // MP `.det6-empty`: 42rpx padding, 27rpx radius, 29rpx/600 white 还没有评价.
                        Text("topicXcx.reviews.emptyTitle")
                            .cyText(.bodyCompact, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text)
                            .frame(maxWidth: .infinity)
                            .padding(TopicDetailMP.rpx(42))
                            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: TopicDetailMP.rpx(27), style: .continuous))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(CYPressScaleStyle())
                    .accessibilityIdentifier("topic.reviews.empty")
                    .accessibilityHint(Text("context.review.title"))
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
                    // MP `.rev-more`: a full-width white .07 bar, 24rpx radius, 22rpx padding, 24rpx/600 white label.
                    Group {
                        if allReviewsLoading {
                            Text("topic.reviews.loadingAll")
                                .cyShimmer(active: true)
                                .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                        } else if allReviewsExpanded {
                            Text("topic.reviews.collapse")
                                .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                        } else {
                            Text("topic.reviews.showAll \(total)")
                                .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
                        }
                    }
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch)
                    .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: TopicDetailMP.rpx(24), style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(CYPressScaleStyle())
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
                // MP `.det6 .row1 .col1`: 72rpx bold.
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
                } else if reviews.hasConfirmedNoReviews {
                    Text(verbatim: PlayCloseCopy.text("还没有人评价过这条路线", "No reviews yet", locale))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                } else if reviews.commentCount == nil {
                    Text("topic.reviews.countUnknown")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("topic.reviews.countUnknown")
                }
            }
            Spacer(minLength: CYDS.Space.x2)
            Button { asSignedIn { showsReview = true } } label: {
                // MP index.wxml:296 写评价.
                // MP `.topic .det6 .col3`: 25rpx white on raised grey, 12/27rpx padding, 30rpx radius.
                Text("context.review.title")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .padding(.horizontal, TopicDetailMP.rpx(27))
                    .padding(.vertical, TopicDetailMP.rpx(12))
                    .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: TopicDetailMP.rpx(30), style: .continuous))
                    .frame(minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(CYPressScaleStyle())
            .accessibilityLabel(Text("context.review.title"))
            .accessibilityIdentifier("topic.openReview")
        }
    }

    /// MP route list: `!chapter.isEnding && chapter.nodes.length`.
    private func routeChapters(_ value: TopicDetail) -> [TopicChapter] {
        value.chapters.filter { !$0.nodes.isEmpty && !TopicXcxFacts.isEndingChapterName($0.title) }
    }

    private func chaptersSectionCard(_ value: TopicDetail) -> some View {
        let chapters = routeChapters(value)
        // MP `processChaptersList`: stop numbers run on across chapters (1, 2, 3 … over the whole route).
        let starts: [Int] = chapters.indices.map { idx in chapters[..<idx].reduce(0) { $0 + $1.nodes.count } }
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(chapters.enumerated()), id: \.offset) { idx, chapter in
                storyChapterCard(chapter, topic: value, firstStop: starts[idx] + 1)
            }
        }
        .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
    }

    /// pp7: the route block is the chapter title + its stops (MP `chart-tit` + node list); the chapter's story stays on 剧情.
    /// vf 12-11 (MP `.davidxfxi .chart-tit`): 31rpx/600 white, 42rpx above, 8rpx below.
    private func storyChapterCard(_ chapter: TopicChapter, topic: TopicDetail, firstStop: Int = 1) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: CYDS.Space.x2) {
                Text(verbatim: chapter.title)
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if chapter.locked {
                    Image(systemName: "lock.fill")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityLabel(Text("topic.lockedNotice"))
                }
            }
            .padding(.top, TopicDetailMP.rpx(42))
            .padding(.bottom, TopicDetailMP.rpx(8))
            ForEach(TopicChapterItinerary(chapter: chapter).stops) { stop in
                storyTimelineNodeRow(stop, index: firstStop + stop.id, topic: topic)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(chapter.locked ? "topic.chapter.\(chapter.id).locked" : "topic.chapter.\(chapter.id)")
    }

    /// MP `.item-walk` (straight-line distance from the previous stop, 23rpx grey, on a dashed orange rail) and the stop
    /// row: the whole row opens the stop's navigation (MP `goLocation`).
    @ViewBuilder
    private func storyTimelineNodeRow(_ stop: TopicChapterItinerary.Stop, index: Int, topic: TopicDetail) -> some View {
        let node = stop.node
        if stop.id > 0, let meters = stop.straightLineMeters {
            let distance = LocaleDisplay.isChinese(locale)
                ? TopicChapterItinerary.distanceText(meters: meters, chinese: true)
                : (LocaleDisplay.distance(meters: meters, locale: locale) ?? "")
            if !distance.isEmpty {
                Text("topicXcx.route.straightLine \(distance)")
                    .cyText(.caption)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(.top, TopicDetailMP.rpx(15))
                    .padding(.leading, TopicDetailMP.rpx(96))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(alignment: .leading) {
                        TopicMPVerticalLine()
                            .stroke(CYDS.Tone.warning.opacity(0.5), style: StrokeStyle(lineWidth: TopicDetailMP.rpx(4), dash: [TopicDetailMP.rpx(8), TopicDetailMP.rpx(6)]))
                            .frame(width: TopicDetailMP.rpx(4))
                            .padding(.leading, TopicDetailMP.rpx(42))
                            .padding(.bottom, -TopicDetailMP.rpx(19))
                            .accessibilityHidden(true)
                    }
            }
        }
        let mapURL = TopicStopMapsLink.url(for: node)
        if mapURL != nil || (node.latitude != nil && node.longitude != nil) {
            Button {
                inAppNavTarget = TopicInAppNavTarget(
                    name: node.name,
                    address: node.address,
                    latitude: node.latitude,
                    longitude: node.longitude,
                    externalMapURL: mapURL
                )
            } label: {
                storyWideNodeCard(node, index: index, topic: topic)
            }
            .buttonStyle(CYPressScaleStyle())
            .accessibilityHint(Text("accountCollection.coupon.openInMaps"))
        } else {
            storyWideNodeCard(node, index: index, topic: topic)
        }
    }

    /// vf 12-11 (MP `.davidxfxi .li.item`): card grey row, 27rpx radius, 24/22rpx padding, 19rpx above — a 50rpx orange
    /// number disc, a 115rpx photo (19rpx radius), then the stop name 29rpx/600, address and hours 23rpx grey, 到店礼 line.
    private func storyWideNodeCard(_ node: TopicNode, index: Int, topic: TopicDetail) -> some View {
        HStack(alignment: .center, spacing: TopicDetailMP.rpx(23)) {
            Text(verbatim: "\(index)")
                .cyText(.caption, weight: .heavy, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.onAccent)
                .frame(width: TopicDetailMP.rpx(50), height: TopicDetailMP.rpx(50))
                .background(CYDS.Tone.warning, in: Circle())
                .accessibilityHidden(true)
            Color.clear
                .frame(width: TopicDetailMP.rpx(115), height: TopicDetailMP.rpx(115))
                .overlay { storyNodeCover(node, topic: topic) }
                .clipShape(RoundedRectangle(cornerRadius: TopicDetailMP.rpx(19), style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: TopicXcxRouteSection.stopTitle(node))
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if let address = node.address?.trimmingCharacters(in: .whitespacesAndNewlines), !address.isEmpty, address != "null" {
                    Text(verbatim: address)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(typeSize.isAccessibilitySize ? 3 : 2)
                        .multilineTextAlignment(.leading)
                        .padding(.top, TopicDetailMP.rpx(14))
                }
                if let hours = node.businessTime?.trimmingCharacters(in: .whitespacesAndNewlines), !hours.isEmpty, hours != "null" {
                    Text(verbatim: hours)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(2)
                        .padding(.top, TopicDetailMP.rpx(10))
                }
                if let gift = node.shopGift?.trimmingCharacters(in: .whitespacesAndNewlines), !gift.isEmpty, gift != "null" {
                    Text("topic.merchant.gift \(gift)")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.warning)
                        .padding(.top, TopicDetailMP.rpx(4))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, TopicDetailMP.rpx(24))
        .padding(.horizontal, TopicDetailMP.rpx(22))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: TopicDetailMP.rpx(27), style: .continuous))
        .padding(.top, TopicDetailMP.rpx(19))
        .accessibilityElement(children: .combine)
    }

    /// MP `stationImage`: the stop's merchant / own / template image, else the route cover, else the bundled route art.
    @ViewBuilder
    private func storyNodeCover(_ node: TopicNode, topic: TopicDetail) -> some View {
        let candidates: [String?] = [
            node.merchants.first?.imageURL,
            node.merchants.first?.coverImage,
            node.images.first,
            node.template?.imageURL,
            topic.imageURL
        ]
        let fallback = (topic.productType == 2 ? MPAsset.BannerCover.feNight : MPAsset.BannerCover.routeCityCover)
            .resizable()
            .scaledToFill()
        if let raw = candidates.compactMap({ $0 }).first(where: { !$0.isEmpty && TopicChapterCards.isDisplayable($0) }),
           let url = QuestifyCardArtwork.safeURL(raw) {
            PlayerFeedRemoteImage(
                url: url,
                maxPixel: 240,
                placeholder: { fallback },
                failure: { fallback }
            )
            .accessibilityHidden(true)
        } else {
            fallback
                .accessibilityHidden(true)
        }
    }

    /// vf 12-11 (MP `.topic-story-paywall`): a 72 pt fade into black, then a 20 pt-radius card fading from clear to
    /// black — accent 19 pt title, 12 pt grey line, 30 pt price, full-width 立即解锁 pill and 已购？去票夹.
    private func paywallSectionCard(_ value: TopicDetail) -> some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [CYDS.Tone.bg.opacity(0), CYDS.Tone.bg],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: TopicDetailMP.rpx(144))
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            VStack(alignment: .center, spacing: CYDS.Space.x2) {
                G8JT.text("g8jt.paywall.title")
                    .cyText(.sectionTitle, weight: .bold)
                    .foregroundStyle(CYRGB(hex: Theme.MiniProgramChrome.tabSelectedHex).swiftUIColor)
                    .multilineTextAlignment(.center)
                HStack(spacing: CYDS.Space.x1) {
                    Text("topic.lockedChapters")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                    Text(verbatim: String(value.lockedChapterCount))
                        .cyText(.caption, weight: .semibold)
                        .cyNumericRoll(Double(value.lockedChapterCount))
                        .foregroundStyle(CYDS.Tone.text2)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("topic.lockedChapters")
                if sellsSelfPlay(value) {
                    Text(TopicXcxFacts.showsInStorePerks(value) ? "topicXcx.paywall.detail" : "topicXcx.paywall.detailNoPerks")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .multilineTextAlignment(.center)
                }
                if value.selfPlay == 1, selfPlayOnSale(value), let price = value.selfPlayPrice {
                    Text(verbatim: LocaleDisplay.money(price, locale: locale))
                        .cyText(.pageTitle, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(.top, CYDS.Space.x2)
                        .accessibilityIdentifier("topic.paywall.price")
                }
                if sellsSelfPlay(value) {
                    Button { asSignedIn { showingSelfPlay = true } } label: {
                        Text("topicXcx.paywall.unlock").frame(maxWidth: .infinity)
                    }
                    // §5: one white primary per screen (the action bar); the paywall repeats it as a secondary.
                    .buttonStyle(.cy(.secondary, fullWidth: true))
                    .accessibilityIdentifier("topic.paywall.unlock")
                }
                if ticketWalletDestination != nil {
                    Button { showingTickets = true } label: {
                        Text("topicXcx.paywall.purchased")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                            .frame(minHeight: CYDS.Size.touch)
                    }
                    .buttonStyle(.cy(.text, fullWidth: false))
                    .accessibilityIdentifier("topic.paywall.tickets")
                }
            }
            .padding(.vertical, TopicDetailMP.rpx(40))
            .padding(.horizontal, TopicDetailMP.rpx(36))
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(
                    stops: [.init(color: CYDS.Tone.bg.opacity(0), location: 0), .init(color: CYDS.Tone.bg, location: 0.665)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                in: RoundedRectangle(cornerRadius: TopicDetailMP.rpx(40), style: .continuous)
            )
            .padding(.horizontal, TopicDetailMP.rpx(32))
        }
        .padding(.top, -TopicDetailMP.rpx(72))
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
                // MP shows at most 6 clubs (`shown = clubs.slice(0, 6)`); a fresh pick each time the sheet opens.
                transferClubs = Array(clubs.prefix(6))
                selectedTransferClub = nil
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
    /// Name blur/confirm (`onCheckoutNameSave`). An empty leave is not an error. The name is not
    /// posted until a phone is already bound. The phone itself is the WeChat bind row, not a text field.
    private func saveCheckoutName() {
        let draft = contactNameDraft
        if !contactSavedName.isEmpty || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return }
        if contactBoundPhone.isEmpty || contactNameBusy { return }
        guard let save = popupCloseActions.saveUserPhoneAndName else {
            contactNameError = PlayCloseCopy.text("参与人信息暂时没有保存，请重试", "Participant details were not saved. Try again", locale)
            return
        }
        contactNameError = nil
        contactNameBusy = true
        Task {
            defer { contactNameBusy = false }
            switch await save(draft, contactBoundPhone) {
            case .success:
                contactSavedName = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                contactNameDraft = ""
                contactNameError = nil
            case .failure(let error):
                if case PublisherLifecycleError.rejected(let message) = error, !message.isEmpty {
                    contactNameError = message
                } else if case PublisherLifecycleError.rejected = error {
                    contactNameError = PlayCloseCopy.text("参与人信息暂时没有保存，请重试", "Participant details were not saved. Try again", locale)
                } else {
                    contactNameError = PlayCloseCopy.text("网络没连上，请检查后重试", "No network. Check your connection and try again", locale)
                }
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
        // std-refs 12-10 Liquid Dark: chapter stops float as cards on the black canvas with its ambient glow.
        .scrollContentBackground(.hidden)
        .cyLiquidCanvas()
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

private struct TopicInAppNavTarget: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let address: String?
    let latitude: Double?
    let longitude: Double?
    let externalMapURL: URL?
}

/// Native in-app Apple MapKit walking navigation sheet (`MKDirections` walking polyline + distance/ETA + turn-by-turn steps)
/// so players never have to bounce out of the app when tapping a venue or route node.
@MainActor
private struct TopicInAppMapNavigationSheet: View {
    let target: TopicInAppNavTarget
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var camera: MapCameraPosition = .automatic
    @State private var resolvedCoord: CLLocationCoordinate2D?
    @State private var route: MKRoute?
    @State private var loadingRoute = false
    @State private var routeNote: String?

    private var isChinese: Bool { locale.identifier.lowercased().hasPrefix("zh") }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Map(position: $camera) {
                    UserAnnotation()
                    if let coord = resolvedCoord {
                        Marker(target.name, systemImage: "flag.fill", coordinate: coord)
                            .tint(CYDS.Tone.danger)
                    }
                    if let route {
                        MapPolyline(route.polyline)
                            .stroke(CYDS.Tone.link, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                    }
                }
                .mapStyle(.standard(emphasis: .muted))
                .mapControls {
                    MapUserLocationButton()
                    MapCompass()
                }
                .frame(maxWidth: .infinity)
                .frame(height: 320)

                ScrollView {
                    VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                        CYGroupedSectionCard {
                            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                                Text(verbatim: target.name)
                                    .cyText(.sectionTitle)
                                    .foregroundStyle(CYDS.Tone.text)
                                if let addr = target.address, !addr.isEmpty {
                                    Text(verbatim: addr)
                                        .cyText(.meta)
                                        .foregroundStyle(CYDS.Tone.text2)
                                }
                                if let route {
                                    HStack(spacing: CYDS.Space.x3) {
                                        Label {
                                            Text(verbatim: formatDistance(route.distance))
                                                .cyText(.bodyMedium)
                                                .monospacedDigit()
                                        } icon: {
                                            Image(systemName: "figure.walk")
                                        }
                                        .foregroundStyle(CYDS.Tone.link)
                                        Text(verbatim: "·").foregroundStyle(CYDS.Tone.text3)
                                        Text(verbatim: formatETA(route.expectedTravelTime))
                                            .cyText(.bodyMedium)
                                            .foregroundStyle(CYDS.Tone.text)
                                            .monospacedDigit()
                                    }
                                    .padding(.top, CYDS.Space.x1)
                                } else if loadingRoute {
                                    HStack(spacing: CYDS.Space.x2) {
                                        ProgressView()
                                        Text(verbatim: isChinese ? "正在规划 App 内步行路线…" : "Calculating walking route…")
                                            .cyText(.meta)
                                            .foregroundStyle(CYDS.Tone.text2)
                                    }
                                } else if let routeNote {
                                    Text(verbatim: routeNote)
                                        .cyText(.meta)
                                        .foregroundStyle(CYDS.Tone.text2)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        if let steps = route?.steps.filter({ !$0.instructions.isEmpty }), !steps.isEmpty {
                            CYGroupedSectionCard {
                                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                                    Text(verbatim: isChinese ? "步行指引" : "Walking Directions")
                                        .cyText(.cardTitle)
                                        .foregroundStyle(CYDS.Tone.text)
                                    ForEach(Array(steps.enumerated()), id: \.offset) { idx, step in
                                        HStack(alignment: .top, spacing: CYDS.Space.x2) {
                                            Text(verbatim: "\(idx + 1)")
                                                .cyText(.caption, weight: .semibold)
                                                .foregroundStyle(CYDS.Tone.onAccent)
                                                .frame(width: 22, height: 22)
                                                .background(CYDS.Tone.accent, in: Circle())
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(verbatim: step.instructions)
                                                    .cyText(.bodyCompact)
                                                    .foregroundStyle(CYDS.Tone.text)
                                                if step.distance > 0 {
                                                    Text(verbatim: formatDistance(step.distance))
                                                        .cyText(.caption)
                                                        .foregroundStyle(CYDS.Tone.text2)
                                                        .monospacedDigit()
                                                }
                                            }
                                        }
                                        if idx < steps.count - 1 {
                                            Divider().overlay(CYDS.Tone.hairline)
                                        }
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }

                        if let externalURL = target.externalMapURL {
                            Link(destination: externalURL) {
                                HStack {
                                    Spacer(minLength: 0)
                                    Label {
                                        Text(verbatim: isChinese ? "在外部 Apple 地图中打开" : "Open in Apple Maps")
                                    } icon: {
                                        Image(systemName: "arrow.up.right.square")
                                    }
                                    .cyText(.bodyMedium)
                                    Spacer(minLength: 0)
                                }
                                .frame(minHeight: CYDS.Size.touch)
                            }
                            .buttonStyle(.cy(.secondary))
                        }
                    }
                    .padding(CYDS.Space.pageX)
                }
            }
            .cyLiquidCanvas()
            .navigationTitle(Text(verbatim: isChinese ? "App 内步行导航" : "In-App Navigation"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(isChinese ? "完成" : "Done") { dismiss() }
                }
            }
            .task { await resolveAndRoute() }
        }
    }

    private func resolveAndRoute() async {
        loadingRoute = true
        defer { loadingRoute = false }
        var coord: CLLocationCoordinate2D?
        if let lat = target.latitude, let lon = target.longitude, lat != 0 || lon != 0 {
            coord = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        } else {
            let query = [target.address, target.name].compactMap { $0 }.first(where: { !$0.isEmpty }) ?? target.name
            let req = MKLocalSearch.Request()
            req.naturalLanguageQuery = query
            if let resp = try? await MKLocalSearch(request: req).start(), let item = resp.mapItems.first {
                coord = item.placemark.coordinate
            }
        }
        guard let destCoord = coord else {
            routeNote = isChinese ? "暂未获取到该地点的精确坐标，可点击下方在外部地图查看。" : "Exact coordinates unavailable."
            return
        }
        resolvedCoord = destCoord
        camera = .region(MKCoordinateRegion(center: destCoord, latitudinalMeters: 900, longitudinalMeters: 900))

        let directionsReq = MKDirections.Request()
        directionsReq.source = MKMapItem.forCurrentLocation()
        directionsReq.destination = MKMapItem(placemark: MKPlacemark(coordinate: destCoord))
        directionsReq.transportType = .walking
        if let resp = try? await MKDirections(request: directionsReq).calculate(), let best = resp.routes.first {
            route = best
            let rect = best.polyline.boundingMapRect
            camera = .rect(rect.insetBy(dx: -rect.size.width * 0.25, dy: -rect.size.height * 0.25))
        } else {
            routeNote = isChinese ? "已定位到目标点（开启定位权限后自动规划步行路线）。" : "Destination pinned. Enable location for turn-by-turn route."
        }
    }

    private func formatDistance(_ meters: CLLocationDistance) -> String {
        if meters >= 1000 {
            return String(format: isChinese ? "%.1f 公里" : "%.1f km", meters / 1000)
        }
        return isChinese ? "\(Int(meters.rounded())) 米" : "\(Int(meters.rounded())) m"
    }

    private func formatETA(_ seconds: TimeInterval) -> String {
        let mins = max(1, Int((seconds / 60).rounded()))
        return isChinese ? "步行约 \(mins) 分钟" : "~\(mins) min walk"
    }
}

// MARK: - vf 12-11 mini-program fidelity helpers (pages/topic/index/index.wxss)

/// Mini-program rpx → pt (screen width / 750; 375 pt board fallback). View code on the main actor only.
fileprivate enum TopicDetailMP {
    static func rpx(_ v: CGFloat) -> CGFloat { v * scale }
    static var scale: CGFloat { MainActor.assumeIsolated { () -> CGFloat in
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let w = scenes.first.map { min($0.screen.bounds.width, $0.screen.bounds.height) } ?? 375
        return (w > 0 ? w : 375) / 750 } }
}

/// MP `.topic .det-type` section: 33rpx/600 light grey heading (42rpx above, 23rpx below by default), content on black,
/// 31rpx side gutters (`.topic .tabcont`).
fileprivate struct TopicMPSection<Content: View>: View {
    private let title: Text?
    private let top: CGFloat?
    private let titleGap: CGFloat?
    private let content: Content

    init(_ title: Text?, top: CGFloat? = nil, titleGap: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.top = top
        self.titleGap = titleGap
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: titleGap ?? TopicDetailMP.rpx(23)) {
            if let title {
                title
                    .cyText(.cardTitle, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text.opacity(0.87))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, top ?? TopicDetailMP.rpx(42))
        .padding(.horizontal, TopicDetailMP.rpx(31))
    }
}

/// MP `.topic .topic-audio` row: icon, text, chevron on card grey, 27rpx radius, 24/28rpx padding, 44 pt minimum.
fileprivate struct TopicMPRowLabel<Content: View>: View {
    let systemImage: String
    var showsChevron = true
    private let content: Content

    init(systemImage: String, showsChevron: Bool = true, @ViewBuilder content: () -> Content) {
        self.systemImage = systemImage
        self.showsChevron = showsChevron
        self.content = content()
    }

    var body: some View {
        HStack(alignment: .center, spacing: TopicDetailMP.rpx(20)) {
            Image(systemName: systemImage)
                .cyText(.bodyCompact, weight: .medium)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityHidden(true)
            content
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, TopicDetailMP.rpx(24))
        .padding(.horizontal, TopicDetailMP.rpx(28))
        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: TopicDetailMP.rpx(27), style: .continuous))
        .contentShape(Rectangle())
    }
}

/// MP `.ttabs`: three equal tabs, 92rpx tall on black with a white .1 bottom line; 29rpx labels (grey, the current
/// one white 600) and a 69 x 4rpx white underline under the current tab.
fileprivate struct TopicMPTabBar: View {
    let items: [(TopicXcxTab, LocalizedStringKey)]
    @Binding var selection: TopicXcxTab
    @Namespace private var underline
    @QuestifyReduceMotion private var reduceMotion

    init(items: [(TopicXcxTab, LocalizedStringKey)], selection: Binding<TopicXcxTab>) {
        self.items = items
        self._selection = selection
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                let isSelected = item.0 == selection
                Button {
                    selection = item.0
                } label: {
                    Text(item.1)
                        .cyText(.bodyCompact, weight: isSelected ? .semibold : .regular)
                        .foregroundStyle(isSelected ? CYDS.Tone.text : CYDS.Tone.text2)
                        .frame(maxWidth: .infinity, minHeight: TopicDetailMP.rpx(92))
                        .overlay(alignment: .bottom) {
                            if isSelected {
                                Capsule()
                                    .fill(CYDS.Tone.text)
                                    .frame(width: TopicDetailMP.rpx(69), height: TopicDetailMP.rpx(4))
                                    .matchedGeometryEffect(id: "topic.tabs.underline", in: underline)
                                    .accessibilityHidden(true)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(CYPressScaleStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .background(CYDS.Tone.bg)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.white.opacity(0.1))
                .frame(height: CYDS.Size.hairline)
                .accessibilityHidden(true)
        }
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: selection)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// A vertical line through the middle of its frame (MP `.item-walk::before` dashed rail).
fileprivate struct TopicMPVerticalLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}
