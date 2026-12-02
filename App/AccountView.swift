import SwiftUI

@MainActor struct AccountView: View {
    let account: Account
    var privateHomeCoordinator: PrivateHomeCoordinator? = nil
    var nativeHomeReturnSelection: NativeHomeReturnSelectionCoordinator? = nil
    var onOpenGuideDestination: ((SocialGuideDestination) -> Void)? = nil
    /// W1-4: true when hosted as the Passport tab root (adds the actions + stamp grid, renames the title).
    var showsPassportOverview = false
    /// mp-nav r3: the wallet ticket id the chein://ticket link names (the pass sheet leads with it).
    var ticketPassFocusID: Int? = nil
    /// W3-6: a chein://ticket link asks for the ticket pass sheet; consumed (cleared) here.
    var presentsTicketPass: Binding<Bool>? = nil
    @EnvironmentObject private var session: AppSession
    @State private var savedTopicOwner = ProfileFavoriteTopicNavigationOwner()
    @State private var savedPostOwner = ProfileFavoriteNavigationOwner()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(RootPresentationCoordinator.self) private var presentation: RootPresentationCoordinator?
    @State private var showsSettings=false
    /// mp-mine r3: MP cy-profile tab (`activeTab`); self opens on 我的 (projects), as the MP self view does.
    @State private var mineTab = AccountMineTab.mine
    /// The identity card's ready user-info snapshot, shown on 关于 (MP reads one userInfo for the header and 关于).
    @State private var aboutSnapshot: MemberIdentitySnapshot?
    @Environment(\.socialRoamCapabilities) private var socialRoamCapabilities
    /// MP profileTabs: 帖文 only when the community is readable (here: the square bundle is injected).
    private var mineTabs: [AccountMineTab] {
        AccountMineTab.allCases.filter { $0 != .posts || socialRoamCapabilities?.squareMine != nil }
    }
    private var activeMineTab: AccountMineTab { mineTabs.contains(mineTab) ? mineTab : .mine }
    @State private var memberRefreshToken = 0
    @State private var assetsLedgerCount: Int?
    @State private var settingsGuideHandoff = SettingsGuideHandoff()
    @State private var showsTickets=false
    @State private var showsTicketPass=false
    /// Ticket the open pass sheet leads with (set by a chein://ticket link, cleared when the sheet closes).
    @State private var ticketPassFocus: Int?
    @State private var showsPassportWallet=false
    @State private var showsPointsLedger=false
    @State private var showsPointsHelp=false
    @State private var showsEditProfile=false
    @State private var showsPublicProfile=false
    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion
    @State private var showsPassportMessages=false
    @State private var showsPassportStamps=false
    @State private var showsPassportBadges=false
    @State private var opensWalletAfterPass=false
    @State private var showsCooperation=false
    @State private var confirmsLogout=false
    @State private var logoutConfirmation: AuthChannelSessionSnapshot?
    private var localCoverOwner: ProfileLocalCoverOwner? {
        ProfileLocalCoverOwner.make(accountID: account.id, configuration: session.regionalConfiguration)
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: CYDS.Space.x4) {
                    // G11 mp-5: Full-bleed edge-to-edge dark profile hero (CYFullBleedHero) matching MP <cy-profile viewer="self" />.
                    MemberIdentityCardSection(account: account, reader: session.memberHomeReader, growth: session.growthCenterReader, onOpenTickets: { showsTicketPass = true },
                                              // A1-04: the avatar opens 个人资料 (MP onAvatarTap).
                                              onEditProfile: { showsEditProfile = true },
                                              refreshToken: memberRefreshToken, avatarAccess: session.memberIdentityAvatarAccess,
                                              onSnapshot: { aboutSnapshot = $0 },
                                              showsMetrics: false,
                                              // MP onPrimaryCta (self player) = goRoam.
                                              onStartExplore: onOpenGuideDestination.map { open in { open(.roam) } },
                                              moreMenu: AnyView(mineMoreMenu),
                                              fullBleedHero: true)
                    // G11 mp-5: Clean entry bar for separate 城市定向 & 自由探索 ticket wallets, orders, passes, and messages.
                    quickEntryBar
                    // P44 (20:40 sweep): records (distance · walks · stamps) and the badge row above the tabs.
                    CYGroupedSectionCard {
                        MemberRecordsSection(roam: session.roamExperienceReader,
                                             album: session.roamAlbumMetadataReader,
                                             badgeWall: session.profileReader, refreshToken: memberRefreshToken,
                                             onOpenStamps: session.roamExperienceReader.isConfigured || session.roamAlbumMetadataReader.isConfigured ? { showsPassportStamps = true } : nil,
                                             onOpenBadges: { showsPassportBadges = true },
                                             onStartExplore: onOpenGuideDestination.map { open in { open(.roam) } })
                    }
                    // mp-mine r3: MP cy-profile tabs — 项目 · 帖文 · 成就 · 关于.
                    Picker(selection: $mineTab) {
                        ForEach(mineTabs, id: \.self) { item in Text(item.titleKey).tag(item) }
                    } label: { Text("social.profileSection") }
                        .cyAdaptiveSegmented()
                        .padding(.horizontal, CYDS.Space.pageX)
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel(Text("social.profileSection"))
                        .accessibilityIdentifier("account.mine.tabs")
                        .sensoryFeedback(.selection, trigger: mineTab)
                        // MP loadUsageCounts (1121 N5): the 账户余额 ledger count, re-read on every pull.
                        .modifier(MemberAssetsLedgerCountTask(reader: session.walletHistoryReader, refreshToken: memberRefreshToken, count: $assetsLedgerCount))
                    Group {
                        switch activeMineTab {
                        case .mine:
                            mineTabSections
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        case .posts:
                            postsTabSections
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        case .achievements:
                            achievementsTabSections
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        case .about:
                            aboutTabSections
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                    }
                    .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: activeMineTab)
                }
                .padding(.bottom, CYDS.Size.tabBar + CYDS.Space.x6)
            }
            .ignoresSafeArea(edges: .top)
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: activeMineTab)
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: aboutSnapshot != nil)
            // Pull to refresh: light tick at release; the cards reload in place (numbers roll, nothing re-enters).
            .cyRefreshable { await MainActor.run { memberRefreshToken += 1 } }
            .cyDomainPageBackground()
            // Design hand-off r1 PL-11: the root title is the tab's label (我的), not 主页 / 护照; 消息 then 设置 at the right.
            .cyRootHeader(.mine)
            .modifier(SessionMessagingToolbarEntry(session: session))
            // Stamp grid cells zoom into the stamp detail (Passport tab only draws the cells).
            .cyPassportStampHost()
            .environment(\.nativeVerificationDestination, {
                AnyView(SessionNativeVerificationView().modifier(MerchantVerificationPopupCompanionModifier(flow: session.nativeVerificationFlow)))
            })
            .toolbar {
                ToolbarItem(placement:.topBarTrailing) {
                    Button { showsEditProfile = true } label: {
                        Label("profile.edit.title", systemImage: "pencil")
                    }
                    .accessibilityLabel(Text("profile.edit.title"))
                    .accessibilityIdentifier("account.toolbar.editProfile")
                }
                ToolbarItem(placement:.topBarTrailing) {
                    Button {
                        if settingsGuideHandoff.begin() { showsSettings=true }
                    } label: {
                        // MP profile index.wxml:17 `/subpackageMember/images/icon_set.png`.
                        Label { Text("settings.title") } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconSet, side: 22) }
                    }
                    .accessibilityLabel(Text("settings.title"))
                    .accessibilityIdentifier("account.settings")
                }
            }
            .navigationDestination(isPresented:$showsPassportWallet) { SessionWalletCommerceView().id(session.walletCommerceScope).cyPushedChrome() }
            .navigationDestination(isPresented:$showsPublicProfile) { publicProfileDestination }
            .navigationDestination(isPresented:$showsPointsLedger) { WalletLedgerView(reader: session.walletHistoryReader, kind: .assetPoints).id(session.walletCommerceScope).cyPushedChrome() }
            .navigationDestination(isPresented:$showsEditProfile) { ProfileEditView(coordinator:session.profileEditCoordinator,sessionRevision:session.contentDetailRevision,categoryReader:session,avatarDependencies:session.profileAvatarDependencies,currentReviewReader:session.profileCurrentReviewReader,nicknameReader:session.profileNicknameReader,savedMedia:session.profileSavedMediaReaders).localCover(owner:localCoverOwner,reader:session.socialAccountReader).cyPushedChrome() }
            .cySheet(isPresented:$showsPointsHelp) {
                NavigationStack {
                    WalletPointsTasksView(reader: session.walletHistoryReader).id(session.walletCommerceScope)
                        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("common.close") { showsPointsHelp = false }.accessibilityIdentifier("member.pointsHelp.close") } }
                }
                .themeDomain(.player)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .navigationDestination(isPresented:$showsPassportMessages) { SessionMessagingHome(session: session).cyPushedChrome() }
            // A1-06: 邮票 opens the stamp album and 勋章 the badge wall, as the MP 收集册 piles do.
            // G1-collect: the MP 收集册 piles open the book on the tapped segment (album-head 勋章 / 邮票 / 藏品).
            .navigationDestination(isPresented:$showsPassportStamps) {
                SessionCollectionAlbumView(initial: .stamp).environmentObject(session).cyPushedChrome()
            }
            .navigationDestination(isPresented:$showsPassportBadges) { SessionCollectionAlbumView(initial: .medal).environmentObject(session).cyPushedChrome() }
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
            // mp-nav r3: MP profile 设置 = navigateTo pages/shezhi/shezhi, a page: Settings pushes (no own stack, no 完成).
            // The guide hand-off still runs after the page has left (pop), as it did after the sheet dismissed.
            .navigationDestination(isPresented:$showsSettings) { Group {
                let presentation = settingsGuideHandoff.presentation
                let revision = session.sessionRevision
                SettingsView(onOpenGuideDestination: onOpenGuideDestination.map { open in { destination in
                    guard showsSettings, session.sessionRevision == revision,
                          settingsGuideHandoff.request(presentation, action: {
                              guard session.sessionRevision == revision else { return }
                              open(destination)
                          }) else { return }
                    showsSettings = false
                } }, isPushed: true)
                .themeDomain(.player)
            }
            .cyPushedChrome()
            }
            .onChange(of: showsSettings) { _, open in if !open { settingsDismissHandler() } }
            .cySheet(isPresented:$showsCooperation) { Group {
                CooperationBrowserView(reader:session.cooperationReader,onClose:{ showsCooperation=false },peerReader:session.cooperationFlowReader,topicDestination:{ AnyView(SessionTopicDetailView(id:$0,session:session)) }).id(session.cooperationReader.scope)
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            }
            .cySheet(isPresented:$showsTicketPass, onDismiss: { ticketPassFocus = nil; if opensWalletAfterPass { opensWalletAfterPass = false; showsTickets = true } }) {
                TicketPassSheet(reader: session.ticketWalletReader, onClose: { showsTicketPass = false },
                                onOpenWallet: { opensWalletAfterPass = true; showsTicketPass = false },
                                lifecycleCoordinator: session.orderLifecycleCoordinator, makeTeamCoordinator: { session.makeTeamCoordinator() },
                                focusTicketID: ticketPassFocus)
                    .environment(\.ticketWalletPlayProvider, ticketPlayProvider)
                    .id(session.ticketWalletReader.scope)
                    .themeDomain(.player)
                    .cySheet(detents: [.large])
            }
            // mp-nav r3: MP navigateTo /subpackageMember/market/passes/index is a page: the wallet pushes (no own stack, no close).
            .navigationDestination(isPresented:$showsTickets) { TicketWalletView(reader:session.ticketWalletReader,makeTeamCoordinator:{ session.makeTeamCoordinator() },orderLifecycleCoordinator:session.orderLifecycleCoordinator,isPushed:true).environment(\.ticketWalletPlayProvider, ticketPlayProvider).environment(\.ticketWalletPendingOrderProvider, ticketPendingOrderProvider).id(session.ticketWalletReader.scope).themeDomain(.player).cyPushedChrome() }
            // G-047: the system sign-out action sheet, bound to the snapshot captured when 退出登录 was tapped.
            .memberSignOutConfirmation(isPresented: $confirmsLogout, presenting: logoutConfirmation,
                                       confirmIdentifier: "auth.signOut.confirm") { expected in
                logoutConfirmation = nil; confirmsLogout = false
                Task { _ = await session.logout(matching: expected) }
            }
            .onChange(of: confirmsLogout) { _, visible in if !visible { logoutConfirmation = nil } }
        }
        .onAppear { savedPostOwner.appear(scope: session.profileFavoritesReader.scope, foreground: scenePhase == .active); savedTopicOwner.appear(scope: session.profileFavoritesReader.scope, foreground: scenePhase == .active) }
        .onDisappear { savedPostOwner.disappear(); savedTopicOwner.disappear(); logoutConfirmation = nil; confirmsLogout = false; presentation?.setSheet("passport", open: false) }
        .onChange(of: presentsTicketPass?.wrappedValue, initial: true) { _, requested in
            guard requested == true else { return }
            ticketPassFocus = ticketPassFocusID; showsTicketPass = true; presentsTicketPass?.wrappedValue = false
        }
        .onChange(of: confirmsLogout) { _, visible in if !visible { logoutConfirmation = nil } }
        // Cooperation covers the tabs: a replayed chein:// link waits until it closes (Settings is a push now).
        .onChange(of: showsCooperation) { _, open in presentation?.setSheet("passport", open: open) }
        .onChange(of: session.authChannelSnapshot) { _, _ in logoutConfirmation = nil; confirmsLogout = false }
        .onChange(of: scenePhase) { _, phase in savedPostOwner.setForeground(phase == .active); savedTopicOwner.setForeground(phase == .active) }
    }

    /// G11 mp-5: Clean entry bar for separate 城市定向 & 自由探索 ticket wallets, orders, passes, and messages.
    private var quickEntryBar: some View {
        CYGroupedSectionCard {
            HStack(spacing: CYDS.Space.x2) {
                quickEntryButton(titleKey: "ticketWallet.type.route", systemImage: "map", id: "account.entry.orienteeringTickets") {
                    showsTickets = true
                }
                quickEntryButton(titleKey: "ticketWallet.type.explore", systemImage: "safari", id: "account.entry.freeExploreTickets") {
                    showsTickets = true
                }
                NavigationLink {
                    SessionOwnedOrdersView(session: session).cyPushedChrome()
                } label: {
                    quickEntryLabel(titleKey: "profile.orders.title", systemImage: "bag")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("account.entry.orders")
                quickEntryButton(titleKey: "mp.account.passes", systemImage: "ticket", id: "account.entry.passes") {
                    showsTicketPass = true
                }
                quickEntryButton(titleKey: "messaging.title", systemImage: "bubble.left.and.bubble.right", id: "account.entry.messages") {
                    showsPassportMessages = true
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("account.quickEntryBar")
    }

    private func quickEntryButton(titleKey: LocalizedStringKey, systemImage: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            quickEntryLabel(titleKey: titleKey, systemImage: systemImage)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func quickEntryLabel(titleKey: LocalizedStringKey, systemImage: String) -> some View {
        VStack(spacing: CYDS.Space.x1) {
            Image(systemName: systemImage)
                .imageScale(.medium)
                .foregroundStyle(CYDS.Tone.text)
                .frame(width: 40, height: 40)
                .background(CYDS.Tone.raised, in: Circle())
                .accessibilityHidden(true)
            Text(titleKey)
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .contentShape(Rectangle())
    }

    /// MP 项目: 订单 → 项目 → 视频悬赏 → 我的资产 (账户余额 · 通行证与礼品), then the app-only rows.
    @ViewBuilder private var mineTabSections: some View {
        CYGroupedSectionCard {
            MotionR2ChecklistSection() // motion r2 R10: first-run checklist (hidden once done or off)
            ProfileAccountLinks(reader:session.profileReader,scoreAppealsDestination:{ AnyView(MemberScoreAppealListView(session: session)) },ordersDestination:{ AnyView(SessionOwnedOrdersView(session: session)) },participantReader:session.participantReader,participantCoordinator:session.participantCoordinator,orderLifecycleCoordinator:session.orderLifecycleCoordinator, mediaScope:session.platformConsumers.scope, makeExternalMaps:session.platformConsumers.mapsFactory, part: .orders)
        }
        // MP 我的项目 (管理全部): the same project preview the public profile 我的 tab shows; legacy host keeps the creator rows.
        if showsPassportOverview {
            CYGroupedSectionCard {
                ProfileSelfProjectsEntry(memberID: account.id, accountReader: session.socialAccountReader,
                    access: .init(session: session), isCurrent: { session.account?.id == account.id }, refreshTrigger: memberRefreshToken)
            }
        }
        MPParityAccountLinks(part: .bounty) // promo / video bounty; hidden until their bindings are injected
        CYGroupedSectionCard("wallet.assets") {
            // mp-mine r3: MP 我的 → 我的资产 is a row on the 我的 tab for every host (the Passport circle row is gone).
            // MP pc-asset: 账户余额 with the balance (P-49: unknown reads ¥0, never "—") → earnings/wallet.
            // MP 1121 N5: the card folds away only for a known ¥0.00 with no ledger rows.
            if !MemberAssetsBalanceRow.folds(balanceText: aboutSnapshot?.balanceText, ledgerCount: assetsLedgerCount) {
                MemberAssetsBalanceRow(balanceText: aboutSnapshot?.balanceText, walletScope: session.walletCommerceScope)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
            ModSettlementAccountLink(makeReader: { session.makeModSettlementReader() })
            MPPassAssetsLink() // 通行证与礼品 under assets; hidden until its binding is injected, and for merchants
        }
        // App-only rows after the MP sections (MP 我的发票 is a 设置 row: SettingsInvoiceEntry, MP shezhi.js goInvoice).
        CYGroupedSectionCard {
            PlayerJourneyAccountLinks()
            if !showsPassportOverview { AccountRoleSections() } // Passport hosts these in Settings instead
            MPParityAccountLinks(part: .extras) // host tips, channel redeem, content landing
        }
    }

    /// MP 帖文: the member's own posts (and bookmarks), shown only when the community bundle is readable.
    /// MP `TAB · 推文` order: composer (self, canCompose) → error / 还没有帖文 → own posts → own club posts.
    @ViewBuilder private var postsTabSections: some View {
        let actions = session.socialActionCoordinator
        if actions.identity.accountID == account.id {
            CYGroupedSectionCard {
                OwnProfileComposerHost(actions: actions, offline: session.socialAccountReader.isOfflineExample, workspace: session.squareWorkspace())
            }
        }
        CYGroupedSectionCard {
            ProfileAuthorPostsSection(memberID: account.id, accountReader: session.socialAccountReader,
                                      squareReader: session.squareReader, actions: actions, refreshTrigger: memberRefreshToken)
            OwnProfileClubPostsSection()
            SquareMineAccountLinks() // 我的帖文 / 我的收藏 full lists; hidden without the G4 capability bundle
        }
    }

    /// The member's own public profile (关于 row and the ··· menu).
    private var publicProfileDestination: some View {
        ProfilePublicInfoHost(reader: session.makeProfilePublicInfoReader(memberID: account.id)) { profileReader in
                SocialPublicProfileView(memberID: account.id, reader: profileReader, squareReader: session.squareReader, actions: session.socialActionCoordinator, selfOrdersAccess: .init(session: session), selfProjectsAccess: .init(session: session), selfGrowthAccess: .init(reader: session.growthCenterReader, owner: session.socialAccountReader.identity), memberAttributesService: session.makeCityMonopolyService(), weeklyPointsAccess: .init(reader: PassMarketPointsBridge.statistics(for: session), owner: session.socialAccountReader.identity), personalToolsAccess: .init(owner: session.socialAccountReader.identity, wallet: session.walletHistoryReader, complaint: session.cooperationFlowReader), selfCouponAccess: .init(reader: session.profileOwnedCouponReader, owner: session.socialAccountReader.identity), selfObjectCardsAccess: .init(reader: session.objectCardReader, owner: session.socialAccountReader.identity), selfMedalsReader: session.profileReader, selfEditAccess: .init(coordinator: session.profileEditCoordinator, sessionRevision: session.contentDetailRevision, categoryReader: session, nicknameReader: session.profileNicknameReader, currentReviewReader: session.profileCurrentReviewReader, savedMedia: session.profileSavedMediaReaders, avatarDependencies: session.profileAvatarDependencies), localCoverOwner: localCoverOwner, isCurrent: { profileReader.isCurrent })
            }.id(session.socialAccountReader.identity).cyPushedChrome()
    }

    /// The ··· menu after 开始探索 / 票夹: the public profile and 编辑资料 (both reachable elsewhere on 我的 too).
    @ViewBuilder private var mineMoreMenu: some View {
        Button { showsPublicProfile = true } label: { Label("social.profile", systemImage: "person.crop.rectangle") }
        Button { showsEditProfile = true } label: { Label("profile.edit.title", systemImage: "pencil") }
    }

    /// MP 成就: 积分 (如何获取积分) → 连续打卡 / 累计打卡 → 总积分排名 (成长中心), then stamps, badges and the 收集册.
    @ViewBuilder private var achievementsTabSections: some View {
        MemberAchievementMetricsSection(growth: session.growthCenterReader, refreshToken: memberRefreshToken,
                                        // A1-07: 积分 opens 积分明细 directly (MP goPointsHistory); 如何获取积分 opens 积分任务.
                                        onOpenPoints: { showsPointsLedger = true }, onOpenPointsHelp: { showsPointsHelp = true },
                                        groupedCard: true) {
            NavigationLink { GrowthCenterView(reader:session.growthCenterReader).id(session.growthCenterReader.scope)
                    .environment(\.growthExploreHomeAction, onOpenGuideDestination.map { open in { open(.home) } })
                    .cyPushedChrome()
            } label: {
                Label("growth.title", systemImage: "chart.bar.xaxis")
            }.accessibilityIdentifier("account.growthCenter")
        }
        if showsPassportOverview {
            CYGroupedSectionCard {
                PassportOverviewSection(reader: session.roamExperienceReader, album: session.roamAlbumMetadataReader, growth: session.growthCenterReader, refreshToken: memberRefreshToken, onOpenTickets: { showsTicketPass = true },
                                        // verify-r1: 票夹 is the card's pill; no second 票夹 circle 250 pt lower (same destination).
                                        showsTicketsAction: false,
                                        // mp-mine r3: MP 成就 has no Wallet / Messages buttons; Wallet is a 我的 → 我的资产 row, Messages the toolbar entry.
                                        showsActions: false,
                                        onOpenWallet: { showsPassportWallet = true }, onOpenMessages: { showsPassportMessages = true },
                                        onOpenStamps: session.roamExperienceReader.isConfigured || session.roamAlbumMetadataReader.isConfigured ? { showsPassportStamps = true } : nil,
                                        onOpenBadges: { showsPassportBadges = true },
                                        badgeWall: session.profileReader)
            }
        }
        CYGroupedSectionCard("account.section.collection") {
            ProfileAccountLinks(reader:session.profileReader, part: .collection)
            NavigationLink { SessionCollectionAlbumView(initial: .object).environmentObject(session).cyPushedChrome() } label: {
                Label { Text("objects.title") } icon: { AccountPublishMPRowIcon(MPAsset.FeatureIcon.object3d) } // MP album 藏品 object-3d.png
            }.accessibilityIdentifier("account.objectCards")
            if session.playerGapService != nil {
                NavigationLink { List { CityFavoriteNodesSection() }.navigationTitle(Text("playerGap.cityFavorites.title")).navigationBarTitleDisplayMode(.inline).cyPushedChrome() } label: {
                    Label("playerGap.cityFavorites.title", systemImage: "mappin.and.ellipse")
                }.accessibilityIdentifier("account.cityFavorites")
            }
        }
    }

    /// MP 关于: 个人介绍 / 兴趣标签 / 加入时间 → 探索与更多 (优惠券, 邀请好友) → 当前权益, then the app-only rows.
    @ViewBuilder private var aboutTabSections: some View {
        MemberAboutSection(snapshot: aboutSnapshot, onEdit: { showsEditProfile = true }, groupedCard: true)
        CYGroupedSectionCard {
            AccountCollectionAccountLinks(reader:session.accountCollectionReader,onOpenTopic:{
                guard let selected = session.profileFavoritesReader.selectTopic($0, renderedScope: session.profileFavoritesReader.scope) else { return }
                _ = savedTopicOwner.open(selected, scope: session.profileFavoritesReader.scope)
            },rewards:session.nonCashRewardReader,pledge:session.makeRewardPledgeEntry(),onOpenPost:{
                guard let selected = session.profileFavoritesReader.selectPost($0, renderedScope: session.profileFavoritesReader.scope) else { return }
                _ = savedPostOwner.open(selected, scope: session.profileFavoritesReader.scope)
            }, favoriteRemoval: session.makeProfileFavoriteRemovalController(scope: session.profileFavoritesReader.scope), couponReader: session.profileOwnedCouponReader, favoritesReader: session.profileFavoritesReader, rewardMerchant: session.readOnlyPublicMerchantHomeContext, communityGate: session.squareReader)
                .environment(\.topicUnlikeController, session.makeTopicUnlikeController())
                .id(session.accountCollectionReader.scope)
        }
        // MP 探索与更多: 我的优惠券 (above) then 邀请好友, before 当前权益.
        CYGroupedSectionCard {
            // mp-mine r3: MP 邀请好友 (profile wxml:541) opens the personal code (/api/user/player-code), so the code row leads here.
            if session.playerGapService != nil {
                NavigationLink { Form { Section { PlayerCodeAndJoinSection() } }.navigationTitle(Text("playerGap.playerCode.title")).navigationBarTitleDisplayMode(.inline).cyPushedChrome() } label: {
                    Label("account.inviteFriends", systemImage: "gift")
                }.accessibilityIdentifier("account.playerCode")
            }
            NavigationLink { SocialInviteHistoryView(reader: session.profileInviteHistoryReader, squareReader: session.squareReader, actions: session.socialActionCoordinator).id(session.profileInviteHistoryReader.identity).cyPushedChrome()
                    .environment(\.socialConversationDestination, session.socialConversationDestination) } label: {
                Label("social.invites.title", systemImage: "person.2.badge.plus")
            }.accessibilityIdentifier("account.inviteHistory")
            NavigationLink { SessionDoorInviterView(session: session).cyPushedChrome() } label: {
                Label("door.inviter.title", systemImage: "person.badge.plus")
            }.accessibilityIdentifier("door.inviter.entry")
        }
        MemberBenefitsSection(reader: session.memberHomeReader, earningsDestination: { AnyView(SessionWalletCommerceView().id(session.walletCommerceScope)) }, groupedCard: true)
        // App-only rows after the MP 关于 sections.
        CYGroupedSectionCard {
            NavigationLink { publicProfileDestination } label: {
                Label("social.profile", systemImage: "person.crop.rectangle")
            }.accessibilityIdentifier("account.publicProfile")
            ProfileFollowListAccountEntry(session: session)
            NavigationLink { ProfileEditView(coordinator:session.profileEditCoordinator,sessionRevision:session.contentDetailRevision,categoryReader:session,avatarDependencies:session.profileAvatarDependencies,currentReviewReader:session.profileCurrentReviewReader,nicknameReader:session.profileNicknameReader,savedMedia:session.profileSavedMediaReaders).localCover(owner:localCoverOwner,reader:session.socialAccountReader).cyPushedChrome()                     } label: {
                Label("profile.edit.title", systemImage: "pencil")
            }.accessibilityIdentifier("account.editProfile")
        }
        CYGroupedSectionCard {
            ProfileLocalCoverSection(owner: localCoverOwner, reader: session.socialAccountReader)
        }
        CYGroupedSectionCard {
            if !showsPassportOverview { // Passport has the Messages circle action instead
                NavigationLink { SessionMessagingHome(session: session).cyPushedChrome() } label: {
                    HStack {
                        Label("messaging.title", systemImage: "bubble.left.and.bubble.right")
                        IMUnreadEntryBadge(reader: session.imUnreadTotalReader)
                    }
                }.accessibilityIdentifier("account.messages")
            }
            // The Clubs tab is the one Clubs entry on the player bar.
            if !showsPassportOverview {
            NavigationLink { ClubHomeView(reader:session,actionCoordinator:session.clubActionCoordinator,management:session.clubManagementContext, community:session.clubCommunityContext, topicDestination: { AnyView(SessionTopicDetailView(id: $0, session: session)) }, authorSquare: session.squareReader).id(session.sessionRevision).cyPushedChrome() } label: {
                Label("club.title", systemImage: "person.3")
            }.accessibilityIdentifier("account.clubs")
            }
            if session.account?.effectiveRole == "club" { PayoutAccountLinks(audience: .club) }
        }
        // P2-5: no 私人主页 row while the deployment has no private-home service (no dead "disabled" page).
        if privateHomeCoordinator != nil {
        CYGroupedSectionCard {
            PrivateHomeAccountLink(coordinator: privateHomeCoordinator)
                .environment(\.nativeHomeReturnSelection, nativeHomeReturnSelection)
        }
        }
        // mp-mine r3: 城瘾玩法, location sharing, 投诉建议, 我的举报, teams and support live in Settings (MP pages/shezhi).
        if WelcomeView.showsMerchantChoice && PlayerLaunch.merchantCenterEnabled { // Lane G: coop row hidden in Release
        CYGroupedSectionCard {
            Button { showsCooperation=true } label: {
                Label("cooperation.title", systemImage: "person.2")
            }
            .accessibilityIdentifier("account.cooperation")
        }
        }
        // Passport has one sign-out: Settings (settings.signOut). The legacy account page keeps its own.
        if !showsPassportOverview {
        CYGroupedSectionCard {
            // Native spec §3.6: sign out is a neutral centred row (deleting the account is the destructive one).
            Button {
                logoutConfirmation = session.signOutConfirmation(accountID: account.id)
                confirmsLogout = logoutConfirmation != nil
            } label: {
                Text("auth.signOut").frame(maxWidth: .infinity)
            }
            .accessibilityLabel(Text("auth.signOut"))
            .accessibilityIdentifier("account.signOut")
        }
        }
    }
    private var settingsDismissHandler: () -> Void {
        let presentation = settingsGuideHandoff.presentation
        return { settingsGuideHandoff.finish(presentation)?() }
    }

    @MainActor private var ticketPendingOrderProvider: TicketWalletPendingOrderProvider {
        TicketWalletPendingOrderProvider(reader: session.ticketWalletReader, coordinator: session.orderLifecycleCoordinator,
            revision: session.sessionRevision, currentRevision: { session.sessionRevision })
    }

    @MainActor private var ticketPlayProvider: TicketWalletPlayProvider {
        TicketWalletPlayProvider(reader: session.ticketWalletReader, revision: session.sessionRevision,
            currentRevision: { session.sessionRevision }) { entry in
            AnyView(SessionPlayRuntimeView(session: session, destination: .journey(entry.scope))
                .environment(\.playThemeAuxiliaryProvider, session.playThemeAuxiliaryProvider)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        NavigationLink {
                            TicketWalletDetailView(id: entry.registrationID, reader: session.ticketWalletReader)
                                .environment(\.ticketWalletPlayProvider, nil)
                                .id(session.ticketWalletReader.scope)
                        } label: { Label("ticketWallet.detail", systemImage: "ticket") }
                        .accessibilityIdentifier("ticketWallet.play.ticket")
                    }
                })
        }
    }
}

/// Creator and merchant rows. Hosted in Settings for the Passport tab (W1-4 follow-up); the legacy `AccountView`
/// keeps showing the creator rows inline. Gating is unchanged: merchant rows stay hidden for the player domain and the
/// mode switch needs `merchantRootModeSwitch.isAvailable`; Settings also hides the creator rows without a publishing session.
/// MP cy-profile `TAB_LABELS` order: 我的 · 帖文 · 成就 · 关于 (same keys as the public profile tabs).
enum AccountMineTab: String, CaseIterable, Hashable {
    case mine, posts, achievements, about
    var titleKey: LocalizedStringKey {
        switch self {
        case .mine: return "account.mine.tab.projects"
        case .posts: return "social.posts"
        case .achievements: return "account.mine.tab.achievements"
        case .about: return "social.about"
        }
    }
}

@MainActor struct AccountRoleSections: View {
    /// Settings: hide creator rows when the publishing capability (`session.publishingSession`) is absent.
    var gatesCreatorByCapability = false
    var showsMerchant = true
    @Environment(\.merchantRootModeSwitch) private var merchantRootModeSwitch
    @Environment(\.themeDomain) private var themeDomain
    @EnvironmentObject private var session: AppSession
    @State private var showsMerchantApplication = false

    var body: some View {
        Group {
            if !gatesCreatorByCapability || session.publishingSession != nil { creatorSection }
            // Lane G: merchant rows (overview, projects, 商家工作台, onboarding, mode switch) are hidden in Release.
            if showsMerchant && PlayerLaunch.merchantCenterEnabled && themeDomain != .player { merchantSection }
        }
        .navigationDestination(isPresented: $showsMerchantApplication) {
            MerchantOnboardingView(session: session, coordinator: session.merchantOnboardingCoordinator)
                .cyPushedChrome(domain: .merchant)
        }
    }

    @ViewBuilder private var creatorSection: some View {
        Section("profile.selfProjects.title") {
            NavigationLink {
                SessionCreatorProjectsView(session: session)
                    .cyPushedChrome(domain: .topicEditor)
            } label: { Label("creatorContent.projects", systemImage: "square.stack") }
            .accessibilityIdentifier("account.creatorProjects")
            WorkshopOwnedAccountLink(browser: session.workshopOwnedBrowser)
            WorkshopPurchasedAccountLink(browser: session.workshopPurchasedBrowser, makeInstall: { session.makeWorkshopPaidInstallController(item: $0) }, makeText: { session.makeWorkshopPaidInstalledTextController(reference: $0) }, makeProfessional: { session.makeWorkshopPaidProfessionalController(reference: $0) })
                .environment(\.workshopGeneratedTemplateReaderFactory, { session.makeOwnedMemberTemplateReader() })
            WorkshopCommerceAccountLink(makeController: { session.makeWorkshopCommerceController() },
                makeInstallationPair: { reference in
                    guard let pair = session.makeModInstallationWithOriginalReader(reference: reference) else { return nil }
                    return (pair.controller, pair.originalReader)
                })
            NavigationLink { WorkshopLicenseLibraryView().cyPushedChrome(domain: .topicEditor) } label: {
                Label { Text("workshopCommerce.library.title", tableName: "WorkshopCommerce") } icon: { Image(systemName: "checkmark.seal") }
            }.accessibilityIdentifier("account.workshopLicenses")
            OwnerDraftAccountLink(browser: session.ownerDraftBrowser)
            NavigationLink { ProjectEditLaunchView().id(session.sessionRevision).cyPushedChrome(domain: .topicEditor)                     } label: {
                Label("projectEdit.title", systemImage: "square.and.pencil")
            }.accessibilityIdentifier("account.projectEditor")
            NavigationLink { TemplateAuthoringLaunchView().id(session.templateAuthoringViewIdentity).cyPushedChrome(domain: .topicEditor)                     } label: {
                Label("templateAuthor.title", systemImage: "square.and.pencil")
            }.accessibilityIdentifier("account.templateAuthoring")
            NavigationLink { CreatorContentCenterView(reader:session.creatorContentReader, publisherContext: session.publisherLifecycleContext, creatorStudio: session.creatorStudioService).id(session.creatorContentReader.scope).cyPushedChrome(domain: .topicEditor)                     } label: {
                Label("creatorContent.center", systemImage: "pencil.and.outline")
            }.accessibilityIdentifier("account.creatorCenter")
        }
    }

    @ViewBuilder private var merchantSection: some View {
        Section { // players never see merchant rows; code stays for the merchant role
            if themeDomain != .player { // players never see merchant rows; code stays for the merchant role
            NavigationLink { SessionMerchantOverviewView(session: session).cyPushedChrome(domain: .merchant) } label: {
                Label("account.merchantOverview", systemImage: "chart.bar.doc.horizontal")
            }.accessibilityIdentifier("account.merchantOverview")
            NavigationLink { SessionMerchantProjectBrowseView(session: session).cyPushedChrome(domain: .merchant) } label: {
                Label("merchant.projects", systemImage: "calendar")
            }.accessibilityIdentifier("account.merchantProjectBrowse")
            NavigationLink { MerchantHomeView(reader:session,marketingModel:session.merchantMarketingCoordinator,marketingDestination:{ AnyView(SessionMerchantMarketingDestination(session:session,destination:$0)) },openApplication:{ showsMerchantApplication=true },operationsReader:session.merchantOperationsReader,operationsDestinationFactory:{ session.merchantOperationsDestination($0, access: $1) },businessReader:session.merchantBusinessReader,businessJournal:session.merchantBusinessJournal,contentService:session.merchantContentService,cooperationFlowReader:session.cooperationFlowReader,engagementReader:session.merchantEngagementReader,exportRecovery:session.merchantExportRecovery,predictionReader:session.merchantPredictionReader).environment(\.merchantPredictionWorkbenchEntry,{ AnyView(SessionMerchantPredictionEntry(session: session)) }).environment(\.merchantAnchorDestination, { access in AnyView(SessionMerchantAnchorView(access: access)) }).cyPushedChrome(domain: .merchant)                     } label: {
                Label("merchant.title", systemImage: "storefront")
            }.accessibilityIdentifier("account.merchant")
            PayoutAccountLinks(audience: .merchant)
            if merchantRootModeSwitch.isAvailable {
                MerchantAccountModeSwitchRow(modeSwitch: merchantRootModeSwitch)
            }
            Button { showsMerchantApplication=true } label: {
                Label("merchant.onboarding.openApplication", systemImage: "doc.text")
            }
            .accessibilityIdentifier("account.merchantApplication")
            }
        }
    }
}

/// MP `profile/index.wxml` `pc-asset` (1121 N5): 账户余额 shows unless the balance is a known 0.00 AND the income ledger
/// (`/api/user/balance/list`, `loadUsageCounts`) is known to be empty. An unread balance or a failed ledger read keeps the
/// row ("没拉到照常出"), and an unknown balance reads ¥0 (P-49).
@MainActor struct MemberAssetsBalanceRow: View {
    let balanceText: String?
    let walletScope: WalletCommerceScope?
    @Environment(\.locale) private var locale

    private static func numericValue(_ raw: String?) -> Double {
        guard let raw else { return 0 }
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: "")
        return Double(cleaned) ?? 0
    }

    var body: some View {
        NavigationLink { SessionWalletCommerceView().id(walletScope).cyPushedChrome() } label: {
            LabeledContent {
                Text(verbatim: MemberBalanceDisplay.text(balanceText ?? "0", locale: locale))
                    .cyNumericRoll(Self.numericValue(balanceText))
            } label: {
                Label { Text("member.card.balance", tableName: "MemberProfile") } icon: { Image(systemName: "wallet.pass") }
            }
        }
        .accessibilityIdentifier("account.wallet")
    }

    static func folds(balanceText: String?, ledgerCount: Int?) -> Bool {
        guard let balanceText, ledgerCount == 0 else { return false }
        let trimmed = balanceText.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: "")
        guard let value = Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX")) else { return false }
        return value == .zero
    }
}

/// Reads the 余额流水 count once per refresh token (MP `pageNum 1`); any failure leaves it unknown (nil), so the row stays.
@MainActor struct MemberAssetsLedgerCountTask: ViewModifier {
    let reader: WalletCommerceReader
    let refreshToken: Int
    @Binding var count: Int?

    func body(content: Content) -> some View {
        content.task(id: refreshToken) { await load() }
    }

    private func load() async {
        let wallet = reader
        do {
            let page = try await wallet.read { (service: WalletCommerceService, token: String) in
                try await service.ledger(.income(.all), page: 1, pageSize: 20, token: token)
            }
            count = page.total ?? page.rows.count
        } catch {
            count = nil
        }
    }
}
