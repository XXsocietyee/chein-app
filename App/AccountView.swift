import CheinRoute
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
    @State private var heroLevel: Int?
    @State private var heroStreakDays: Int?
    /// `profileMetricState === 'ready'`. The streak line stays absent until the play-progress metric has loaded.
    @State private var heroStreakReady = false
    @State private var previewOrders: [ProfileOrder] = []
    @State private var orderPreviewIssue: ProfileSelfOrdersIssue?
    @State private var previewProjects: [CreatorContentProject] = []
    @State private var projectPreviewIssue: ProfileSelfOrdersIssue?
    @State private var pendingProjectCount = 0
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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.mpParity) private var mpParity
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
                    // MP pages/member/index/index: Full-bleed blurred gradient atmospheric header + 关注|粉丝 + full-width white 票夹 capsule.
                    memberAtmosphericHeader
                    // mp-mine r3: MP cy-profile 4-segment underline tabs — 我的 | 推文 | 成就 | 关于, directly beneath 票夹.
                    memberUnderlineTabBar
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel(Text("social.profileSection"))
                        .accessibilityIdentifier("account.mine.tabs")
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
            .task(id: memberRefreshToken) { await loadMemberPreviewData() }
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: activeMineTab)
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: aboutSnapshot != nil)
            // Pull to refresh: light tick at release; the cards reload in place (numbers roll, nothing re-enters).
            .cyRefreshable { await MainActor.run { memberRefreshToken += 1 } }
            .cyDomainPageBackground()
            // Design hand-off r1 PL-11: the root title is the tab's label (我的), not 主页 / 护照; 消息 then 设置 at the right.
            .cyRootHeader(.mine)
            .cyTransparentEdgeNav()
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
                .cySheet(detents: [.medium, .large])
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
            // Liquid Dark (v3 §10.1): 合作 switches 收到 / 发出 with a segmented control and pushes topic pages, so it is
            // a page on the profile stack (as Settings and the wallet), not a sheet holding its own stack.
            .navigationDestination(isPresented:$showsCooperation) {
                CooperationBrowserView(reader:session.cooperationReader,peerReader:session.cooperationFlowReader,topicDestination:{ AnyView(SessionTopicDetailView(id:$0,session:session)) },embedsNavigationStack:false).id(session.cooperationReader.scope)
                    .themeDomain(.player)
                    .cyPushedChrome()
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

    /// MP `pages/member/index/index` full-bleed blurred gradient atmospheric header bleeding behind the status bar.
    private var memberAtmosphericHeader: some View {
        ZStack(alignment: .bottom) {
            Color.clear
                // vf 12-11: MP .pc-hero-bg-img — blur(10rpx), opacity .92, scale 1.02; .pc-page-fade stops on top.
                .overlay {
                    MPAsset.BannerCover.feNight
                        .resizable()
                        .scaledToFill()
                        .blur(radius: ProfileSettingsMP.profileHeroBlur)
                        .opacity(0.92)
                        .scaleEffect(1.02)
                }
                .clipped()
                .overlay { ProfileSettingsMP.profileHeroFade }
                .accessibilityHidden(true)

            // MP .pc-idcard: --cy-space-2 top padding, --cy-space-4 under the card; .pc-gamer → .pc-stats → .pc-actions.
            VStack(spacing: 0) {
                headerIdentityRow
                headerStatsRow
                headerTicketButton
            }
            .padding(.top, 112)
            .padding(.bottom, ProfileSettingsMP.space2)
        }
    }

    private var headerIdentityRow: some View {
        // MP .pc-gamer: --cy-space-3 gap, top-aligned, padding --cy-space-2-5 --cy-space-1 --cy-space-3-5.
        HStack(alignment: .top, spacing: ProfileSettingsMP.space3) {
            headerAvatarButton
            VStack(alignment: .leading, spacing: ProfileSettingsMP.space1) {
                Group {
                    if headerNickname.isEmpty {
                        // resolveSelfIdentity, non-merchant: nickname trim or 探索者. 城瘾玩家 is the post composer, not this header.
                        Text("account.header.blankName")
                    } else {
                        Text(verbatim: headerNickname)
                    }
                }
                // MP .pc-gamer-name: --cy-type-section-title, 700, line-height 1.2.
                .cyText(.sectionTitle, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("member.card.name")
                HStack(spacing: CYDS.Space.x2) {
                    // roleBadge: player paints nothing; P-50 drops 商家 on this player host. club → CLUB, official → 官方.
                    if let roleBadge = headerRoleBadgeText {
                        Text(verbatim: roleBadge)
                            .cyText(.micro, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text)
                            .padding(.horizontal, CYDS.Space.x2)
                            .padding(.vertical, 3)
                            .background(CYDS.Tone.link.opacity(0.9), in: Capsule())
                    }
                    HStack(spacing: CYDS.Space.x1) {
                        if let badge = AccountPublishLevelBadge.image(levelID: aboutSnapshot?.levelID) {
                            badge.resizable().scaledToFit().frame(height: 15).accessibilityHidden(true)
                        }
                        Text(verbatim: CYLevelText.text(headerResolvedLevel))
                            .cyText(.label, weight: .semibold)
                            .monospacedDigit()
                        Text("member.card.levelTitle", tableName: "MemberProfile")
                            .cyText(.label, weight: .semibold)
                    }
                    // MP .pc-gamer-lv: --cy-type-label 600 --cy-color-text-secondary.
                    .foregroundStyle(CYDS.Tone.text2)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("member.card.level")
                headerStreakCaption
            }
            Spacer(minLength: 0)
            Menu {
                mineMoreMenu
            } label: {
                CYGlassIconLabel(systemImage: "ellipsis")
            }
            .accessibilityLabel(Text("member.card.more"))
            .accessibilityIdentifier("member.card.more")
        }
        .padding(.top, ProfileSettingsMP.rpx(20))
        .padding(.bottom, ProfileSettingsMP.rpx(28))
        .padding(.horizontal, ProfileSettingsMP.space1)
        .padding(.horizontal, ProfileSettingsMP.pageX)
    }

    /// `roleBadge`: `club` → CLUB, `official` → 官方. A player paints nothing. This host is the player
    /// page, so a merchant role is dropped (profile wxml P-50) and does not read 商家.
    private var headerRoleBadgeText: String? {
        let raw = (aboutSnapshot?.role ?? account.role).trimmingCharacters(in: .whitespacesAndNewlines)
        switch raw {
        case "club": return "CLUB"
        case "official": return ChannelCopy.text("官方", "Official", locale: locale)
        default: return nil
        }
    }

    private var headerAvatarButton: some View {
        Button {
            CYHaptics.selection.play()
            showsEditProfile = true
        } label: {
            ZStack {
                MPAsset.AvatarDefault.dProfile
                    .resizable()
                    .scaledToFill()
                if let url = MemberIdentityCardSection.remoteAvatarURL(aboutSnapshot?.avatarSource ?? aboutSnapshot?.avatar) {
                    CYAsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        }
                    }
                }
            }
            // vf 12-11: MP .pc-avatar inside the self ring (.pc-player.pc-self: solid hex 7A5CFF, 132rpx, 4rpx padding,
            // 3rpx --cy-color-bg-page border); .pc-avatar-edit 36rpx at the top-right; green .pc-avatar-dot 22rpx.
            .frame(width: ProfileSettingsMP.profileAvatarRing - 2 * ProfileSettingsMP.profileAvatarRingPad,
                   height: ProfileSettingsMP.profileAvatarRing - 2 * ProfileSettingsMP.profileAvatarRingPad)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(CYDS.Tone.bg, lineWidth: ProfileSettingsMP.profileAvatarBorder))
            .padding(ProfileSettingsMP.profileAvatarRingPad)
            .frame(width: ProfileSettingsMP.profileAvatarRing, height: ProfileSettingsMP.profileAvatarRing)
            .background(ProfileSettingsMP.profileSelfRing, in: Circle())
            .overlay(alignment: .topTrailing) {
                AccountPublishMPGlyph(MPAsset.FeatureIcon.iconPen, side: ProfileSettingsMP.rpx(18))
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(width: ProfileSettingsMP.profileAvatarEdit, height: ProfileSettingsMP.profileAvatarEdit)
                    .background(CYDS.Tone.bg, in: Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: ProfileSettingsMP.rpx(2)))
                    .accessibilityHidden(true)
            }
            .overlay(alignment: .bottomTrailing) {
                Circle()
                    .fill(CYDS.Tone.success)
                    .frame(width: ProfileSettingsMP.profileAvatarDot, height: ProfileSettingsMP.profileAvatarDot)
                    .overlay(Circle().strokeBorder(CYDS.Tone.bg, lineWidth: ProfileSettingsMP.rpx(4)))
                    .padding(ProfileSettingsMP.rpx(6))
                    .accessibilityHidden(true)
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("profile.edit.avatarControl"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("member.card.avatar")
    }

    /// City is painted only when it is a real name. An empty city or "—" is not a sentence (profile wxml `pc-gamer-loc`).
    private var headerCityName: String? {
        let city = aboutSnapshot?.city.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return city.isEmpty || city == "—" ? nil : city
    }

    @ViewBuilder private var headerStreakCaption: some View {
        if headerCityName != nil || heroStreakReady {
            HStack(spacing: CYDS.Space.x2) {
                if let city = headerCityName {
                    // MP .pc-gamer-loc: cy-icon gps 24rpx + city, --cy-type-caption --cy-color-text-primary.
                    HStack(spacing: ProfileSettingsMP.space1) {
                        Image(systemName: "location")
                            .cyText(.caption)
                            .accessibilityHidden(true)
                        Text(verbatim: city)
                            .cyText(.caption)
                            .accessibilityIdentifier("member.card.city")
                    }
                    .foregroundStyle(CYDS.Tone.text)
                }
                // `连续探索：{{streakDays || 0}}天` only when `profileMetricState === 'ready'`. A missing ready value is 0.
                if heroStreakReady {
                    HStack(spacing: 2) {
                        Text("member.card.streak", tableName: "MemberProfile")
                        Text(verbatim: String(heroStreakDays ?? 0)).monospacedDigit()
                        Text("member.card.days", tableName: "MemberProfile")
                    }
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("member.card.streak")
                }
            }
            .padding(.top, ProfileSettingsMP.rpx(10) - ProfileSettingsMP.space1)
        }
    }

    /// Self profile hides 关注/粉丝 when both counts are 0. A missing count is 0 (缺字段落 0，不再落「—」).
    private func headerSocialCount(_ fact: MemberHomeCountFact?) -> Int {
        if case .value(let number) = fact { return number }
        return 0
    }

    private var showsHeaderStats: Bool {
        headerSocialCount(aboutSnapshot?.followCountFact) != 0
            || headerSocialCount(aboutSnapshot?.fansCountFact) != 0
    }

    @ViewBuilder private var headerStatsRow: some View {
        if showsHeaderStats {
            HStack(spacing: 0) {
                headerStatColumn(value: String(headerSocialCount(aboutSnapshot?.followCountFact)), labelKey: "member.card.following", id: "member.card.following")
                // MP .pc-stat-div: 52rpx × 1px --cy-color-text-tertiary.
                Rectangle()
                    .fill(CYDS.Tone.text3)
                    .frame(width: 1, height: ProfileSettingsMP.profileStatDivider)
                    .accessibilityHidden(true)
                headerStatColumn(value: String(headerSocialCount(aboutSnapshot?.fansCountFact)), labelKey: "member.card.fans", id: "member.card.fans")
            }
            // MP .pc-stats: padding --cy-space-3 0.
            .padding(.vertical, ProfileSettingsMP.space3)
            .padding(.horizontal, ProfileSettingsMP.pageX)
        }
    }

    private func headerStatColumn(value: String, labelKey: LocalizedStringKey, id: String) -> some View {
        VStack(spacing: CYDS.Space.x1) {
            Text(verbatim: value)
                .cyText(.sectionTitle, weight: .bold)
                .monospacedDigit()
                .foregroundStyle(CYDS.Tone.text)
            // MP .pc-stat-l: --cy-type-caption --cy-color-text-primary.
            Text(labelKey, tableName: "MemberProfile")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    private var headerTicketButton: some View {
        Button {
            CYHaptics.selection.play()
            showsTicketPass = true
        } label: {
            // vf 12-11: MP .pc-primary.pc-ticket — --cy-btn-h, --cy-radius-lg, rgba(255,255,255,.8) on #000,
            // cy-icon coupon 32rpx + 票夹 with --cy-space-1 between; .pc-actions margin --cy-space-1-5 0 --cy-space-2-5.
            HStack(spacing: ProfileSettingsMP.space1) {
                Image(systemName: "ticket")
                    .accessibilityHidden(true)
                Text("member.card.tickets", tableName: "MemberProfile")
            }
            .profileMPActionPill(.light)
        }
        .buttonStyle(.cyPressable)
        .padding(.top, ProfileSettingsMP.rpx(12))
        .padding(.bottom, ProfileSettingsMP.rpx(20))
        .padding(.horizontal, ProfileSettingsMP.pageX)
        .accessibilityIdentifier("member.card.tickets")
    }

    private var memberUnderlineTabBar: some View {
        CYTextTabBar(
            mineTabs.map { CYTabBarItem($0, $0.titleKey) },
            selection: $mineTab
        )
        .padding(.horizontal, ProfileSettingsMP.pageX)
        .onChange(of: mineTab) { _, _ in
            CYHaptics.selection.play()
        }
    }

    private var headerNickname: String {
        (aboutSnapshot?.nickname ?? account.nickname).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var headerResolvedLevel: Int {
        max(1, heroLevel ?? aboutSnapshot?.levelID ?? account.level)
    }

    private func loadMemberPreviewData() async {
        if session.memberHomeReader.isConfigured, session.memberHomeReader.isSignedIn {
            if let snap = try? await session.memberHomeReader.identity(), !Task.isCancelled {
                aboutSnapshot = snap
            }
        }
        if session.growthCenterReader.isConfigured, session.growthCenterReader.isAuthenticated {
            heroStreakReady = false
            if let overview = try? await session.growthCenterReader.overview(), !Task.isCancelled {
                heroLevel = overview.center.value?.level ?? overview.progress.value?.level
                if overview.progress.value != nil {
                    heroStreakDays = GrowthCenterFormatting.nonnegative(overview.progress.value?.streakDays) ?? 0
                    heroStreakReady = true
                }
            }
        }
        if session.profileReader.isConfigured {
            do {
                let orders = try await session.profileReader.profileOrders()
                if Task.isCancelled { return }
                previewOrders = Array(orders.prefix(6))
                orderPreviewIssue = nil
            } catch is CancellationError {
            } catch {
                if Task.isCancelled { return }
                let issue = ProfileSelfOrdersIssue(error)
                orderPreviewIssue = issue
                if issue == .signIn { previewOrders = [] }
            }
        }
        if session.creatorContentReader.isConfigured, session.creatorContentReader.isAuthenticated {
            do {
                let page = try await session.creatorContentReader.projects(query: CreatorContentQuery())
                if Task.isCancelled { return }
                previewProjects = Array(page.rows.prefix(6))
                pendingProjectCount = page.rows.filter { $0.state == "pending" || $0.state == "rejected" }.count
                projectPreviewIssue = nil
            } catch is CancellationError {
            } catch {
                if Task.isCancelled { return }
                projectPreviewIssue = ProfileSelfOrdersIssue(error)
            }
        }
    }

    /// MP 项目: 我的订单 (横滑卡) → 我的项目 (横滑卡) → 我的资产 (账户余额), then the app-only rows.
    @ViewBuilder private var mineTabSections: some View {
        // cloud-1205 page-motion: the 我的 cards rise in once per session, in page order; the header and tabs do not move.
        MotionR2ChecklistSection() // motion r2 R10: first-run checklist (hidden once done or off)
            .cyPageArrival("mine", index: 0)
        ordersPreviewSection
            .cyPageArrival("mine", index: 1)
        projectsPreviewSection
            .cyPageArrival("mine", index: 2)
        MPParityAccountLinks(part: .bounty) // promo / video bounty; hidden until their bindings are injected
            .cyPageArrival("mine", index: 3)
        assetsPreviewSection
            .cyPageArrival("mine", index: 4)
        // App-only rows after the MP sections (MP 我的发票 is a 设置 row: SettingsInvoiceEntry, MP shezhi.js goInvoice).
        CYGroupedSectionCard {
            PlayerJourneyAccountLinks()
            if !showsPassportOverview { AccountRoleSections() } // Passport hosts these in Settings instead
            MPParityAccountLinks(part: .extras) // host tips, channel redeem, content landing
        }
        .cyPageArrival("mine", index: 5)
    }

    @ViewBuilder private var memberQuickAccessLinks: some View {
        NavigationLink {
            SessionMessagingHome(session: session).cyPushedChrome()
        } label: {
            memberQuickAccessRow(title: ChannelCopy.text("消息", "Messages", locale: locale), systemImage: "bubble.left.and.bubble.right")
        }
        .buttonStyle(.plain)

        NavigationLink {
            if session.participantReader.isConfigured, session.participantReader.identity != nil {
                ProfileParticipantsView(
                    reader: session.participantReader,
                    coordinator: session.participantCoordinator,
                    boundPhoneLoader: { await session.participantBoundPhone() }
                )
                .cyPushedChrome()
            } else {
                CYParticipantAddressListView()
                    .cyPushedChrome()
            }
        } label: {
            memberQuickAccessRow(title: ChannelCopy.text("常用参与人", "Participants", locale: locale), systemImage: "person.text.rectangle")
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("account.participantAddresses")

        NavigationLink {
            AccountCollectionCouponsView(reader: session.accountCollectionReader)
                .id(session.accountCollectionReader.scope)
                .environment(\.couponCodeFactory, { session.makeCouponCodeCoordinator(historyID: $0) })
                .cyPushedChrome()
        } label: {
            memberQuickAccessRow(title: ChannelCopy.text("我的优惠券", "My Coupons", locale: locale), systemImage: "ticket")
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("account.memberCoupons")

        NavigationLink {
            AccountCollectionFavoritesView(
                reader: session.accountCollectionReader,
                onOpenTopic: {
                    guard let selected = session.profileFavoritesReader.selectTopic($0, renderedScope: session.profileFavoritesReader.scope) else { return }
                    _ = savedTopicOwner.open(selected, scope: session.profileFavoritesReader.scope)
                },
                onOpenPost: {
                    guard let selected = session.profileFavoritesReader.selectPost($0, renderedScope: session.profileFavoritesReader.scope) else { return }
                    _ = savedPostOwner.open(selected, scope: session.profileFavoritesReader.scope)
                },
                favoriteRemoval: session.makeProfileFavoriteRemovalController(scope: session.profileFavoritesReader.scope),
                communityGate: session.squareReader
            )
            .environment(\.topicUnlikeController, session.makeTopicUnlikeController())
            .id(session.accountCollectionReader.scope)
            .cyPushedChrome()
        } label: {
            memberQuickAccessRow(title: ChannelCopy.text("收藏", "Saved", locale: locale), systemImage: "bookmark")
        }
        .buttonStyle(.plain)
    }

    private func memberQuickAccessRow(title: String, systemImage: String) -> some View {
        HStack(spacing: CYDS.Space.x3) {
            Image(systemName: systemImage)
                .cyText(.bodyMedium)
                .foregroundStyle(CYDS.Tone.text)
                .frame(width: 22)
                .accessibilityHidden(true)
            Text(verbatim: title)
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text3)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
        .contentShape(Rectangle())
    }

    /// Open preview rows only (`order-preview.js` `OPEN_KEYS`). Finished, cancelled, refunded, and expired orders are not painted.
    private struct OpenOrderPreview: Identifiable {
        let order: ProfileOrder
        let status: String
        var id: Int { order.id }
    }

    private var openOrderPreviews: [OpenOrderPreview] {
        previewOrders.compactMap { order in
            guard let status = orderPreviewStatus(order) else { return nil }
            return OpenOrderPreview(order: order, status: status)
        }
    }

    /// `shapeOrderPreview`: not started → 待开始; a self-play pass in progress → 进行中; otherwise 待核销.
    private func orderPreviewStatus(_ order: ProfileOrder) -> String? {
        switch order.historyState() {
        case .notStarted:
            return ChannelCopy.text("待开始", "Not started", locale: locale)
        case .inProgress:
            return order.isSelfPlayPass
                ? ChannelCopy.text("进行中", "In progress", locale: locale)
                : ChannelCopy.text("待核销", "To redeem", locale: locale)
        case .nonRefundable:
            return ChannelCopy.text("待核销", "To redeem", locale: locale)
        default:
            return nil
        }
    }

    /// Kind wins over the date (`kindText || timeText`). Free explore is unambiguous. A city-orienteering
    /// row is either 活动 or 城市定向 and this order model does not say which, so that line is not invented.
    private func orderPreviewMeta(_ order: ProfileOrder) -> String? {
        if order.sourceMode == .freeExplore {
            return ChannelCopy.text("自由探索", "Free explore", locale: locale)
        }
        guard order.sourceMode == nil else { return nil }
        let start = order.startDate?.trimmingCharacters(in: .whitespacesAndNewlines)
        let end = order.endDate?.trimmingCharacters(in: .whitespacesAndNewlines)
        let startText = (start?.isEmpty == false) ? start : nil
        let endText = (end?.isEmpty == false) ? end : nil
        if let startText, let endText, startText != endText { return "\(startText) – \(endText)" }
        if let one = startText ?? endText { return one }
        let participate = order.participateDate?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let participate, !participate.isEmpty { return participate }
        return nil
    }

    /// A failed read with nothing open on screen. A list wins over the error, matching `wx:if="{{orderPreviewList.length}}"`.
    private var showsOrderPreviewError: Bool {
        openOrderPreviews.isEmpty && (orderPreviewIssue == .readFailed || orderPreviewIssue == .signIn)
    }

    /// The orders block is absent when nothing open is on screen and the read did not fail
    /// (no 暂无订单, no extra subtitle). The header arrow has no words (P-47: 不写「查看详情」).
    @ViewBuilder private var ordersPreviewSection: some View {
        if !openOrderPreviews.isEmpty || showsOrderPreviewError {
            // MP .pc-sec-head (--cy-space-1 above, 14rpx under) + .pc-hscroll (--cy-space-3 under).
            VStack(alignment: .leading, spacing: ProfileSettingsMP.rpx(14)) {
                HStack(alignment: .center) {
                    Text("profile.orders.title")
                        .cyText(.cardTitle, weight: .bold)
                        .foregroundStyle(CYDS.Tone.text)
                    Spacer(minLength: 0)
                    NavigationLink {
                        SessionOwnedOrdersView(session: session).cyPushedChrome()
                    } label: {
                        Image(systemName: "chevron.right")
                            .cyText(.caption, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text2)
                            .frame(minWidth: ProfileSettingsMP.buttonHeight, minHeight: ProfileSettingsMP.buttonHeight, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: ChannelCopy.text("查看全部订单", "All orders", locale: locale)))
                    .accessibilityIdentifier("profile.open.orders")
                }
                .padding(.horizontal, CYDS.Space.pageX)

                if showsOrderPreviewError {
                    previewLoadError(
                        title: orderPreviewIssue == .signIn ? "profile.selfOrders.signIn.title" : "profile.selfOrders.readFailed",
                        subtitle: orderPreviewIssue == .signIn ? ChannelCopy.text("请重新进入小程序", "Re-enter the mini program", locale: locale) : nil,
                        identifier: "profile.selfOrders.retry"
                    )
                } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: ProfileSettingsMP.rpx(20)) {
                        ForEach(Array(openOrderPreviews.enumerated()), id: \.element.id) { index, preview in
                            NavigationLink {
                                SessionOwnedOrdersView(session: session).cyPushedChrome()
                            } label: {
                                orderPreviewCard(preview.order, status: preview.status, index: index)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                }
                }
            }
        }
    }

    private func previewLoadError(title: LocalizedStringKey, subtitle: String?, identifier: String) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text(title)
                .cyText(.bodyMedium, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text)
            if let subtitle {
                Text(verbatim: subtitle)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            Button {
                memberRefreshToken += 1
            } label: {
                Text("action.retry")
            }
            .buttonStyle(.cy(.secondary, fullWidth: false))
            .accessibilityIdentifier(identifier)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CYDS.Space.pageX)
    }

    /// vf 12-11: MP `.pc-ord-card` — a 500×300rpx photo card (40rpx corners, slate gradient under the cover), the
    /// `.pc-ord-shade` fade over its lower 88%, the status pill top-left (rgba(255,255,255,.92) on hex 141414), and the
    /// 40rpx/800 white title + caption meta at the bottom (--cy-space-4 inset).
    private func orderPreviewCard(_ order: ProfileOrder, status: String, index: Int) -> some View {
        let titleText = (order.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let displayTitle = titleText.isEmpty ? ChannelCopy.text("探索订单", "Explore order", locale: locale) : titleText
        let cover = index.isMultiple(of: 2) ? MPAsset.BannerCover.routeCityCover : MPAsset.BannerCover.feNight
        let shape = RoundedRectangle(cornerRadius: ProfileSettingsMP.rpx(40), style: .continuous)
        return ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [Color(.sRGB, red: 0x5B / 255.0, green: 0x66 / 255.0, blue: 0x70 / 255.0, opacity: 1),
                                    Color(.sRGB, red: 0x2A / 255.0, green: 0x2F / 255.0, blue: 0x35 / 255.0, opacity: 1)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            cover
                .resizable()
                .scaledToFill()
                .frame(width: ProfileSettingsMP.rpx(500), height: ProfileSettingsMP.rpx(300))
                .clipped()
                .accessibilityHidden(true)
            // MP .pc-ord-shade covers the lower 88% under the title: v3 §8 draws it as the progressive card blur.
            CYProgressiveCardBlur(start: 0.12, scrimOpacity: 0.85) {
                cover
                    .resizable()
                    .scaledToFill()
                    .frame(width: ProfileSettingsMP.rpx(500), height: ProfileSettingsMP.rpx(300))
                    .clipped()
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: ProfileSettingsMP.rpx(6)) {
                Text(verbatim: displayTitle)
                    .cyText(.sectionTitle, weight: .heavy) // MP .pc-ord-title 40rpx / 800
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                if let meta = orderPreviewMeta(order) {
                    Text(verbatim: meta)
                        .cyText(.caption)
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(0.72))
                        .lineLimit(1)
                }
            }
            .padding(ProfileSettingsMP.space4)
        }
        .frame(width: ProfileSettingsMP.rpx(500), height: ProfileSettingsMP.rpx(300))
        .overlay(alignment: .topLeading) {
            Text(verbatim: status)
                .cyText(.caption, weight: .bold)
                .foregroundStyle(Color(white: 0x14 / 255.0))
                .lineLimit(1)
                .padding(.horizontal, ProfileSettingsMP.space2)
                .padding(.vertical, ProfileSettingsMP.rpx(6))
                .background(Color.white.opacity(0.92), in: Capsule())
                .padding(ProfileSettingsMP.space3)
        }
        .clipShape(shape)
        .contentShape(shape)
        .accessibilityElement(children: .combine)
    }

    private var projectsPreviewSection: some View {
        VStack(alignment: .leading, spacing: ProfileSettingsMP.rpx(14)) {
            HStack(alignment: .center) {
                HStack(spacing: CYDS.Space.x2) {
                    Text("profile.selfProjects.title")
                        .cyText(.cardTitle, weight: .bold)
                        .foregroundStyle(CYDS.Tone.text)
                    if pendingProjectCount > 0 {
                        // MP .pc-sec-badge: --cy-space-4 tall pill, --cy-color-status-danger on --cy-color-text-inverse, micro.
                        Text(verbatim: ChannelCopy.text("待处理 \(pendingProjectCount)", "\(pendingProjectCount) Pending", locale: locale))
                            .cyText(.micro)
                            .foregroundStyle(CYDS.Tone.bg)
                            .padding(.horizontal, ProfileSettingsMP.space1)
                            .frame(minWidth: ProfileSettingsMP.space4, minHeight: ProfileSettingsMP.space4)
                            .background(CYDS.Tone.danger, in: Capsule())
                    }
                }
                Spacer(minLength: 0)
                NavigationLink {
                    SessionCreatorProjectsView(session: session).cyPushedChrome(domain: .topicEditor)
                } label: {
                    HStack(spacing: CYDS.Space.x1) {
                        Text(verbatim: ChannelCopy.text("管理全部", "Manage All", locale: locale))
                            .cyText(.meta)
                        Image(systemName: "chevron.right")
                            .cyText(.caption, weight: .semibold)
                    }
                    .foregroundStyle(CYDS.Tone.text2)
                    .frame(minHeight: ProfileSettingsMP.buttonHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("profile.selfProjects.all")
            }
            .padding(.horizontal, CYDS.Space.pageX)

            if projectPreviewIssue == .readFailed || projectPreviewIssue == .signIn {
                // Project error replaces the cards (`wx:if="{{projectErr}}"` before the scroll). No empty subtitle.
                previewLoadError(
                    title: projectPreviewIssue == .signIn ? "profile.selfOrders.signIn.title" : "myProject.loadFailed",
                    subtitle: projectPreviewIssue == .signIn ? ChannelCopy.text("请重新进入小程序", "Re-enter the mini program", locale: locale) : nil,
                    identifier: "profile.selfProjects.retry"
                )
            } else if !previewProjects.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: ProfileSettingsMP.rpx(20)) {
                        ForEach(previewProjects) { project in
                            NavigationLink {
                                SessionCreatorProjectsView(session: session).cyPushedChrome(domain: .topicEditor)
                            } label: {
                                projectPreviewCard(project)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                }
            }
        }
    }

    private func projectPreviewCard(_ project: CreatorContentProject) -> some View {
        let titleText = project.title.isEmpty ? ChannelCopy.text("未命名路线", "Untitled route", locale: locale) : project.title
        let status = (project.stateText ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let started = project.startTime.map { LocaleDisplay.civil($0, locale: locale).trimmingCharacters(in: .whitespacesAndNewlines) }
        let timeLabel = (started?.isEmpty == false ? started : nil) ?? ChannelCopy.text("未设置项目时间", "Project dates not set", locale: locale)
        // vf 12-11: MP .pc-xbox-proj — 640rpx wide, --cy-space-3 padding, --cy-color-bg-surface, --cy-radius-md;
        // 120rpx cover (--cy-radius-sm), name body 700 + time caption tertiary, status pill trailing.
        return HStack(spacing: ProfileSettingsMP.rpx(20)) {
            ZStack {
                MPAsset.BannerCover.routeCityCover
                    .resizable()
                    .scaledToFill()
                if let raw = project.cover, let url = QuestifyCardArtwork.safeURL(raw) {
                    CYAsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        }
                    }
                }
            }
            .frame(width: ProfileSettingsMP.rpx(120), height: ProfileSettingsMP.rpx(120))
            .clipShape(RoundedRectangle(cornerRadius: ProfileSettingsMP.rpx(16), style: .continuous))
            VStack(alignment: .leading, spacing: ProfileSettingsMP.space1) {
                Text(verbatim: titleText)
                    .cyText(.body, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                Text(verbatim: timeLabel)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if !status.isEmpty {
                Text(verbatim: status)
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(.horizontal, ProfileSettingsMP.rpx(20))
                    .padding(.vertical, ProfileSettingsMP.space1)
                    .background(Color(.sRGB, red: 0x14 / 255.0, green: 0x14 / 255.0, blue: 0x16 / 255.0, opacity: 1), in: Capsule())
            }
        }
        .padding(ProfileSettingsMP.space3)
        .frame(width: ProfileSettingsMP.rpx(640), alignment: .leading)
        .background(Color(.sRGB, red: 0x0A / 255.0, green: 0x0A / 255.0, blue: 0x0B / 255.0, opacity: 1),
                    in: RoundedRectangle(cornerRadius: ProfileSettingsMP.radiusMD, style: .continuous))
    }

    /// pp3: MP `pc-asset-grid` (2026-12-03 走查2): 账户余额 and 通行证与礼品 are two equal tiles side by side under 我的资产;
    /// the app-only rows (消息, 常用参与人, 优惠券, 收藏) and the settlement link follow in one card.
    private var assetsPreviewSection: some View {
        let showsBalance = !MemberAssetsBalanceRow.folds(balanceText: aboutSnapshot?.balanceText, ledgerCount: assetsLedgerCount)
        let showsPasses = mpParity.passMarket != nil && !mpParity.isMerchant
        return VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Text("wallet.assets")
                .cyText(.cardTitle, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CYDS.Space.pageX)
            VStack(spacing: CYDS.Space.x2) {
                if showsBalance || showsPasses {
                    (dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: ProfileSettingsMP.rpx(20))) : AnyLayout(HStackLayout(alignment: .top, spacing: ProfileSettingsMP.rpx(20)))) {
                        if showsBalance {
                            NavigationLink {
                                SessionWalletCommerceView().id(session.walletCommerceScope).cyPushedChrome()
                            } label: {
                                memberAssetTile(Text("member.card.balance", tableName: "MemberProfile")) {
                                    Text(verbatim: MemberBalanceDisplay.text(aboutSnapshot?.balanceText ?? "0", locale: locale))
                                        .cyText(.dataXL, weight: .bold)
                                        .monospacedDigit()
                                        .foregroundStyle(CYDS.Tone.text)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("account.wallet")
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                        if showsPasses {
                            NavigationLink { MPParityDestination(route: .passes(tab: .shop)) } label: {
                                memberAssetTile(Text("mp.account.passes")) {
                                    Image(systemName: "ticket")
                                        .cyText(.sectionTitle)
                                        .foregroundStyle(CYDS.Tone.text)
                                        .accessibilityHidden(true)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("account.mp.passes")
                        }
                    }
                }
                VStack(spacing: 0) {
                    memberQuickAccessLinks
                }
                .padding(.horizontal, CYDS.Space.x4)
                .padding(.vertical, CYDS.Space.x1)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                ModSettlementAccountLink(makeReader: { session.makeModSettlementReader() })
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
    }
    /// One MP `pc-asset` tile: the label with a trailing arrow on top, the value (or the symbol) under it.
    /// vf 12-11: 176rpx min height, padding --cy-space-3-5 --cy-space-3, --cy-radius-lg, --cy-color-bg-surface-subtle
    /// with a 1rpx --cy-color-border-subtle edge; label --cy-type-label tertiary, value --cy-type-data-xl 700.
    private func memberAssetTile<Value: View>(_ title: Text, @ViewBuilder value: () -> Value) -> some View {
        let shape = RoundedRectangle(cornerRadius: ProfileSettingsMP.radiusLG, style: .continuous)
        return VStack(alignment: .leading, spacing: ProfileSettingsMP.space2) {
            HStack(spacing: ProfileSettingsMP.space1) {
                title
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text3)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            value()
        }
        .padding(.vertical, ProfileSettingsMP.rpx(28))
        .padding(.horizontal, ProfileSettingsMP.space3)
        .frame(maxWidth: .infinity, minHeight: ProfileSettingsMP.rpx(176), alignment: .topLeading)
        .background(Color(.sRGB, red: 0x14 / 255.0, green: 0x14 / 255.0, blue: 0x16 / 255.0, opacity: 1), in: shape)
        .overlay(shape.strokeBorder(ProfileSettingsMP.hairline, lineWidth: 0.5))
        .contentShape(shape)
        .accessibilityElement(children: .combine)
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
            PassportOverviewSection(reader: session.roamExperienceReader, album: session.roamAlbumMetadataReader, growth: session.growthCenterReader, refreshToken: memberRefreshToken, onOpenTickets: { showsTicketPass = true },
                                    // verify-r1: 票夹 is the card's pill; no second 票夹 circle 250 pt lower (same destination).
                                    showsTicketsAction: false,
                                    // mp-mine r3: MP 成就 has no Wallet / Messages buttons; Wallet is a 我的 → 我的资产 row, Messages the toolbar entry.
                                    showsActions: false,
                                    onOpenWallet: { showsPassportWallet = true }, onOpenMessages: { showsPassportMessages = true },
                                    onOpenStamps: session.roamExperienceReader.isConfigured || session.roamAlbumMetadataReader.isConfigured ? { showsPassportStamps = true } : nil,
                                    onOpenBadges: { showsPassportBadges = true },
                                    badgeWall: session.profileReader)
                .padding(.horizontal, CYDS.Space.pageX)
        }
        CYGroupedSectionCard("account.section.collection") {
            CityDailyLessonAccountLink() // r17-L16 城市日课: daily city question, weekly streak, festival calendar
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
                NavigationLink {
                    Form {
                        Section {
                            PlayerCodeAndJoinSection()
                        }
                        .listRowBackground(CYDS.Tone.card)
                    }
                    .scrollContentBackground(.hidden)
                    .cyLiquidCanvas()
                    .navigationTitle(Text("playerGap.playerCode.title"))
                    .navigationBarTitleDisplayMode(.inline)
                    .cyTransparentEdgeNav()
                    .cyPushedChrome()
                } label: {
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
            // 1.0: owned packages, the module store and licences are not served (`api/workshop/owned/*`,
            // `api/mod-commerce/*`, `api/mod-installation/*`, CheinUnservedFeature.creatorWork). 已购 stays (served v2 routes).
            if CheinUnservedFeature.creatorWork.isShown {
                WorkshopOwnedAccountLink(browser: session.workshopOwnedBrowser)
            }
            WorkshopPurchasedAccountLink(browser: session.workshopPurchasedBrowser, makeInstall: { session.makeWorkshopPaidInstallController(item: $0) }, makeText: { session.makeWorkshopPaidInstalledTextController(reference: $0) }, makeProfessional: { session.makeWorkshopPaidProfessionalController(reference: $0) })
                .environment(\.workshopGeneratedTemplateReaderFactory, { session.makeOwnedMemberTemplateReader() })
            if CheinUnservedFeature.creatorWork.isShown {
                WorkshopCommerceAccountLink(makeController: { session.makeWorkshopCommerceController() },
                    makeInstallationPair: { reference in
                        guard let pair = session.makeModInstallationWithOriginalReader(reference: reference) else { return nil }
                        return (pair.controller, pair.originalReader)
                    })
                NavigationLink { WorkshopLicenseLibraryView().cyPushedChrome(domain: .topicEditor) } label: {
                    Label { Text("workshopCommerce.library.title", tableName: "WorkshopCommerce") } icon: { Image(systemName: "checkmark.seal") }
                }.accessibilityIdentifier("account.workshopLicenses")
            }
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

// MARK: - 常用参与人信息管理 (MP pages/address & pages/addressinfo)

struct CYParticipantRecord: Identifiable, Codable, Equatable {
    var id: String
    var fullName: String
    var mobilePhone: String
    var idLast4: String
    var emergencyContact: String
    var isDefault: Bool

    init(
        id: String = UUID().uuidString,
        fullName: String,
        mobilePhone: String,
        idLast4: String = "",
        emergencyContact: String = "",
        isDefault: Bool = false
    ) {
        self.id = id
        self.fullName = fullName
        self.mobilePhone = mobilePhone
        self.idLast4 = idLast4
        self.emergencyContact = emergencyContact
        self.isDefault = isDefault
    }
}

private enum CYParticipantAddressStore {
    static let storageKey = "cy.member.participants.v1"

    static func decode(_ raw: String) -> [CYParticipantRecord] {
        guard !raw.isEmpty, let data = raw.data(using: .utf8) else { return [] }
        return (try? JSONDecoder().decode([CYParticipantRecord].self, from: data)) ?? []
    }

    static func encode(_ items: [CYParticipantRecord]) -> String {
        guard let data = try? JSONEncoder().encode(items),
              let raw = String(data: data, encoding: .utf8) else { return "" }
        return raw
    }

    static func upsert(_ record: CYParticipantRecord, into current: [CYParticipantRecord]) -> [CYParticipantRecord] {
        var next = current
        if record.isDefault {
            for index in next.indices {
                next[index].isDefault = false
            }
        }
        if let existingIndex = next.firstIndex(where: { $0.id == record.id }) {
            next[existingIndex] = record
        } else {
            var inserted = record
            if next.isEmpty { inserted.isDefault = true }
            next.insert(inserted, at: 0)
        }
        if !next.isEmpty, !next.contains(where: \.isDefault) {
            next[0].isDefault = true
        }
        return next
    }

    static func setDefault(id: String, in current: [CYParticipantRecord]) -> [CYParticipantRecord] {
        current.map { item in
            var copy = item
            copy.isDefault = (item.id == id)
            return copy
        }
    }

    static func remove(id: String, from current: [CYParticipantRecord]) -> [CYParticipantRecord] {
        var next = current.filter { $0.id != id }
        if !next.isEmpty, !next.contains(where: \.isDefault) {
            next[0].isDefault = true
        }
        return next
    }
}

@MainActor struct CYParticipantAddressListView: View {
    @Environment(\.locale) private var locale
    @AppStorage(CYParticipantAddressStore.storageKey) private var storedJSON = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editingTarget: CYParticipantEditTarget?
    @State private var pendingDelete: CYParticipantRecord?
    @State private var showsSavedCard = false

    private var records: [CYParticipantRecord] {
        CYParticipantAddressStore.decode(storedJSON)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                if records.isEmpty {
                    emptyCard
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else {
                    VStack(spacing: CYDS.Space.x3) {
                        ForEach(records) { record in
                            participantCard(record)
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
            }
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: records)
        }
        .cyLiquidCanvas()
        .cyLargePageTitle("participants.title")
        .cyTransparentEdgeNav()
        .cyFloatingPrimary {
            Button {
                CYHaptics.selection.play()
                editingTarget = .create
            } label: {
                Text("participants.add")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier("participant.add")
        }
        .cySheet(item: $editingTarget) { target in
            CYParticipantAddressEditSheet(
                initial: target.record,
                onSave: { saved in
                    let updated = CYParticipantAddressStore.upsert(saved, into: records)
                    storedJSON = CYParticipantAddressStore.encode(updated)
                    editingTarget = nil
                    showsSavedCard = true
                }
            )
            .themeDomain(.player)
            .cySheet(detents: [.medium, .large])
        }
        .cyRevolutConfirmModal(
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            title: appLocalized("participants.delete.title", locale: locale),
            message: appLocalized("participants.delete.message", locale: locale),
            primaryTitle: appLocalized("participants.delete.confirm", locale: locale),
            secondaryTitle: appLocalized("action.cancel", locale: locale),
            onPrimary: {
                if let target = pendingDelete {
                    let updated = CYParticipantAddressStore.remove(id: target.id, from: records)
                    storedJSON = CYParticipantAddressStore.encode(updated)
                    CYHaptics.warning.play()
                }
                pendingDelete = nil
            },
            onSecondary: {
                pendingDelete = nil
            }
        )
        .cyRevolutFloatingConfirmCard(
            isPresented: $showsSavedCard,
            headline: appLocalized("participants.saved.headline", locale: locale),
            subtitle: appLocalized("participants.saved.subtitle", locale: locale)
        )
    }

    private var emptyCard: some View {
        CYGroupedSectionCard {
            VStack(spacing: CYDS.Space.x3) {
                Image(systemName: "person.text.rectangle")
                    .cyText(.sectionTitle)
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
                Text("participants.empty.title")
                    .cyText(.cardTitle, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                Text("participants.empty.message")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, CYDS.Space.x6)
        }
        .accessibilityIdentifier("participant.empty")
    }

    private func participantCard(_ record: CYParticipantRecord) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Button {
                CYHaptics.selection.play()
                editingTarget = .edit(record)
            } label: {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                        Text(verbatim: record.fullName)
                            .cyText(.cardTitle, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text)
                            .lineLimit(1)
                        Text(verbatim: record.mobilePhone)
                            .cyText(.bodyCompact)
                            .monospacedDigit()
                            .foregroundStyle(CYDS.Tone.text2)
                        Spacer(minLength: 0)
                        if record.isDefault {
                            CYSemanticStatusBadge(.approved, title: appLocalized("participants.default.badge", locale: locale))
                        }
                    }

                    Text(verbatim: participantSubtitle(record))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            HStack(spacing: CYDS.Space.x4) {
                if !record.isDefault {
                    Button {
                        let updated = CYParticipantAddressStore.setDefault(id: record.id, in: records)
                        storedJSON = CYParticipantAddressStore.encode(updated)
                        CYHaptics.selection.play()
                    } label: {
                        Text("participants.default.set")
                            .cyText(.label, weight: .medium)
                            .foregroundStyle(CYDS.Tone.link)
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
                Button {
                    CYHaptics.selection.play()
                    editingTarget = .edit(record)
                } label: {
                    Text("participants.action.edit")
                        .cyText(.label, weight: .medium)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                .buttonStyle(.plain)
                Button {
                    CYHaptics.warning.play()
                    pendingDelete = record
                } label: {
                    Text("participants.action.delete")
                        .cyText(.label, weight: .medium)
                        .foregroundStyle(CYDS.Tone.danger)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .accessibilityIdentifier("participant.row.\(record.id)")
    }

    private func participantSubtitle(_ record: CYParticipantRecord) -> String {
        var parts: [String] = []
        let idLast4 = record.idLast4.trimmingCharacters(in: .whitespacesAndNewlines)
        if !idLast4.isEmpty {
            parts.append(appLocalized("participants.idLast4 \(idLast4)", locale: locale))
        }
        let emergency = record.emergencyContact.trimmingCharacters(in: .whitespacesAndNewlines)
        if !emergency.isEmpty {
            parts.append(appLocalized("participants.emergency \(emergency)", locale: locale))
        }
        return parts.isEmpty ? appLocalized("participants.purpose", locale: locale) : parts.joined(separator: " · ")
    }
}

private enum CYParticipantEditTarget: Identifiable {
    case create
    case edit(CYParticipantRecord)

    var id: String {
        switch self {
        case .create: return "create"
        case .edit(let record): return record.id
        }
    }

    var record: CYParticipantRecord? {
        switch self {
        case .create: return nil
        case .edit(let record): return record
        }
    }
}

@MainActor struct CYParticipantAddressEditSheet: View {
    let initial: CYParticipantRecord?
    let onSave: (CYParticipantRecord) -> Void
    @Environment(\.locale) private var locale

    @State private var fullName: String
    @State private var mobilePhone: String
    @State private var idLast4: String
    @State private var emergencyContact: String
    @State private var isDefault: Bool
    @State private var nameError: String?
    @State private var phoneError: String?
    @State private var validationError: String?

    init(initial: CYParticipantRecord?, onSave: @escaping (CYParticipantRecord) -> Void) {
        self.initial = initial
        self.onSave = onSave
        _fullName = State(initialValue: initial?.fullName ?? "")
        _mobilePhone = State(initialValue: initial?.mobilePhone ?? "")
        _idLast4 = State(initialValue: initial?.idLast4 ?? "")
        _emergencyContact = State(initialValue: initial?.emergencyContact ?? "")
        _isDefault = State(initialValue: initial?.isDefault ?? false)
    }

    private var trimmedName: String {
        fullName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedPhone: String {
        mobilePhone.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedIDLast4: String {
        String(idLast4.trimmingCharacters(in: .whitespacesAndNewlines).prefix(4))
    }

    private var trimmedEmergency: String {
        emergencyContact.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isValidPhone: Bool {
        let digits = trimmedPhone.filter(\.isNumber)
        return digits.count >= 7 && digits.count <= 15
    }

    private var canSave: Bool {
        !trimmedName.isEmpty
            && !trimmedPhone.isEmpty
            && fullName.count <= 30
            && mobilePhone.count <= 20
            && idLast4.count <= 4
            && emergencyContact.count <= 40
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    Text("participants.edit.notice")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.pageX)

                    VStack(spacing: CYDS.Space.x3) {
                        CYRevolutField(
                            label: appLocalized("participants.edit.name.label", locale: locale),
                            text: $fullName,
                            placeholder: appLocalized("participants.edit.name.placeholder", locale: locale),
                            errorMessage: nameError,
                            maxLength: 30
                        )
                        .accessibilityIdentifier("participant.edit.name")

                        CYRevolutField(
                            label: appLocalized("participants.edit.phone.label", locale: locale),
                            text: $mobilePhone,
                            placeholder: appLocalized("participants.edit.phone.placeholder", locale: locale),
                            helper: appLocalized("participants.edit.phone.helper", locale: locale),
                            errorMessage: phoneError,
                            maxLength: 20,
                            keyboard: .phonePad
                        )
                        .accessibilityIdentifier("participant.edit.phone")

                        CYRevolutField(
                            label: appLocalized("participants.edit.idLast4.label", locale: locale),
                            text: $idLast4,
                            placeholder: appLocalized("participants.edit.idLast4.placeholder", locale: locale),
                            maxLength: 4
                        )
                        .accessibilityIdentifier("participant.edit.idLast4")

                        CYRevolutField(
                            label: appLocalized("participants.edit.emergency.label", locale: locale),
                            text: $emergencyContact,
                            placeholder: appLocalized("participants.edit.emergency.placeholder", locale: locale),
                            maxLength: 40
                        )
                        .accessibilityIdentifier("participant.edit.emergency")
                    }
                    .padding(.horizontal, CYDS.Space.pageX)

                    CYGroupedSectionCard {
                        CYNativeToggleRow(
                            title: appLocalized("participants.edit.default", locale: locale),
                            isOn: $isDefault
                        )
                        .accessibilityIdentifier("participant.edit.default")
                    }

                    if let validationError {
                        Text(verbatim: validationError)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.danger)
                            .padding(.horizontal, CYDS.Space.pageX)
                            .accessibilityIdentifier("participant.edit.error")
                    }
                }
                .padding(.top, CYDS.Space.x3)
                .padding(.bottom, CYDS.Space.x8)
            }
            .scrollDismissesKeyboard(.interactively)
            .cyLiquidCanvas()
            .navigationTitle(Text(LocalizedStringKey(initial == nil ? "participants.edit.titleNew" : "participants.edit.titleEdit")))
            .navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .cyFloatingPrimary {
                Button {
                    handleSave()
                } label: {
                    Text("participants.edit.save")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary))
                .disabled(!canSave)
                .accessibilityIdentifier("participant.edit.save")
            }
        }
        .onChange(of: fullName) { _, _ in
            nameError = nil
            validationError = nil
        }
        .onChange(of: mobilePhone) { _, _ in
            phoneError = nil
            validationError = nil
        }
    }

    private func handleSave() {
        if trimmedName.isEmpty {
            let message = appLocalized("participants.edit.nameRequired", locale: locale)
            nameError = message
            validationError = message
            CYHaptics.warning.play()
            return
        }
        if !isValidPhone {
            let message = appLocalized("participants.edit.phoneInvalid", locale: locale)
            phoneError = message
            validationError = message
            CYHaptics.warning.play()
            return
        }
        nameError = nil
        phoneError = nil
        validationError = nil
        let saved = CYParticipantRecord(
            id: initial?.id ?? UUID().uuidString,
            fullName: trimmedName,
            mobilePhone: trimmedPhone,
            idLast4: trimmedIDLast4,
            emergencyContact: trimmedEmergency,
            isDefault: isDefault
        )
        onSave(saved)
    }
}
