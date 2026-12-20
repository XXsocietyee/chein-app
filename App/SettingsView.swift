import SwiftUI

struct SettingsView: View {
    var onOpenGuideDestination: ((SocialGuideDestination) -> Void)? = nil
    /// mp-nav r3: true when the page is pushed onto a host stack (a pages/shezhi/shezhi link landing on 首页):
    /// no second stack, no 完成 (system back), and the profile row pushes by view, since the host path is `[AppRoute]`.
    var isPushed: Bool = false
    @EnvironmentObject private var session: AppSession
    @StateObject private var profileOwner = ProfileSettingsProfileOwner()
    @State private var favoritesOwner = ProfileSettingsFavoritesOwner()
    @AppStorage(AppLanguage.storageKey) private var storedLanguage = RegionalLaunchConfiguration.language(nil).rawValue
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var query = ""
    @State private var showsSignIn = false
    @State private var signOutConfirmation: AuthChannelSessionSnapshot?
    @State private var confirmsSignOut = false
    @State private var signOutWorking = false
    @State private var signOutFailed = false
    /// Fresh `POST /api/user/info`. Nil until that read returns. The page does not paint a role from the cached session.
    @State private var accountAccess: SettingsAccountProfileAccess?
    @State private var accountProfileLoading = true
    /// Nickname from `settingsProfileForm`. Phone is not stored here.
    @State private var contractNickname: String?
    /// Level is not on the contract. Kept from the signed-in account only after that read succeeds.
    @State private var contractLevel: Int?
    /// mp-mine r3 (ADA e4-settings): user-info `avatar`, so the account row shows the same photo as the Me card.
    @State private var contractAvatar: String?
#if DEBUG
    /// Design fixtures only: stub signed-in identity and search text injected into the real page.
    struct DesignOverride { var nickname = "Mia Chen"; var level = 7; var query = "" }
    var designOverride: DesignOverride?
#endif

    private var accountInfo: (nickname: String, level: Int, avatar: String?)? {
#if DEBUG
        if let designOverride { return (designOverride.nickname, designOverride.level, nil) }
#endif
        guard readyAccountProfile != nil, let nickname = contractNickname, !nickname.isEmpty else { return nil }
        return (nickname, contractLevel ?? 0, contractAvatar)
    }

    private var readyAccountProfile: SettingsAccountProfile? {
        if case .ready(let profile) = accountAccess { return profile }
        return nil
    }
    private var showsAccountCard: Bool {
#if DEBUG
        if designOverride != nil { return accountInfo != nil }
#endif
        return readyAccountProfile != nil && accountInfo != nil
    }
    private var showsSignedOut: Bool {
#if DEBUG
        if designOverride != nil { return false }
#endif
        if accountProfileLoading { return false }
        if case .signedOut = accountAccess { return true }
        return accountAccess == nil && session.account == nil
    }

    /// vf 12-11: MP shezhi.wxml:14 — the first row is a plain cy-cell (icon_qa_person · 个人资料, merchants
    /// icon_lc_store · 品牌中心) with the chevron, not an avatar card. The nickname stays in the VoiceOver label.
    private func settingsProfileCell(nickname: String, brand: Bool, tappable: Bool = true) -> some View {
        HStack(spacing: ProfileSettingsMP.cellGap) {
            Label {
                Text(brand ? LocalizedStringKey("merchant.operations.title") : LocalizedStringKey("profile.edit.details"))
            } icon: {
                AccountPublishMPGlyph(brand ? MPAsset.FeatureIcon.iconLcStore : MPAsset.FeatureIcon.iconQaPerson)
            }
            Spacer(minLength: 0)
            if tappable { ProfileSettingsMPChevron() }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(verbatim: nickname))
        .accessibilityAddTraits(tappable ? .isButton : .isStaticText)
    }

    @ViewBuilder private var accountHeader: some View {
        ProfileSettingsMPCellList(rowMinHeight: ProfileSettingsMP.settingsRowMinHeight, rowGap: ProfileSettingsMP.settingsRowGap) {
            if showsAccountCard, let info = accountInfo {
                if let route = profileOwner.route(.current(session)) {
                    // MP shezhi.wxml:14: the merchant row (品牌中心) carries icon_lc_store; players show their avatar (Me card photo / MP default).
                    if !isPushed {
                        NavigationLink(value: route) {
                            settingsProfileCell(nickname: info.nickname, brand: route.access.target == .brand)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("settingsNative.openProfile")
                    } else {
                        NavigationLink {
                            ProfileSettingsProfileSessionDestination(session: session, route: route, owner: profileOwner)
                        } label: {
                            settingsProfileCell(nickname: info.nickname, brand: route.access.target == .brand)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("settingsNative.openProfile")
                    }
                } else {
                    settingsProfileCell(nickname: info.nickname, brand: false, tappable: false)
                }
            } else if showsSignedOut {
                // B-SZ-04: the MP signed-out row starts sign-in.
                Button { showsSignIn = true } label: {
                    HStack(spacing: CYDS.Space.x2) {
                        Label { Text("member.settings.signedOut", tableName: "MemberProfile").cyText(.body).foregroundStyle(CYDS.Tone.text) } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconQaPerson) }
                        Spacer(minLength: 0)
                        ProfileSettingsMPChevron()
                    }
                    .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settingsNative.profileSignedOut")
            }
            // pages/shezhi: `SettingsHomePage` phases beyond signed-in/out. Loading and error say so; an unknown
            // role or market says so instead of falling through to the player rows.
            switch homeFacts.phase {
            case .loading, .unknown:
                settingsPhaseLabel
            case .error:
                if homeFacts.retriesProfileOnTap {
                    Button { Task { await refreshAccountProfile() } } label: {
                        HStack(spacing: CYDS.Space.x2) {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("settings.home.denied")
                                        .cyText(.body)
                                        .foregroundStyle(CYDS.Tone.text)
                                    Text("settings.home.deniedRetry")
                                        .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                                }
                            } icon: {
                                AccountPublishMPGlyph(MPAsset.FeatureIcon.iconQaPerson).accessibilityHidden(true)
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    // B-SZ-09: a second tap while the read is in flight is dropped; the system list row is 44 pt.
                    .disabled(accountProfileLoading)
                    .accessibilityIdentifier(homeFacts.accessibilityIdentifier)
                } else {
                    settingsPhaseLabel
                }
            case .empty, .ready:
                EmptyView()
            }
        }
    }

    private var settingsPhaseLabel: some View {
        Label {
            Text(LocalizedStringKey(homeFacts.copyKey), tableName: "MemberProfile")
        } icon: {
            Image(systemName: homeFacts.phase == .loading ? "hourglass" : homeFacts.phase == .error ? "exclamationmark.triangle" : "questionmark.circle")
                .accessibilityHidden(true)
        }
        .foregroundStyle(.secondary)
        .accessibilityAddTraits(homeFacts.phase == .loading ? .updatesFrequently : .isStaticText)
        .accessibilityIdentifier(homeFacts.accessibilityIdentifier)
    }

    /// Role and denial come from `AccountPublishMPContract.settingsAccess`, not the cached session account.
    private var homeFacts: SettingsHomePage.Facts {
#if DEBUG
        if designOverride != nil { return SettingsHomePage.facts(session: .signedIn(role: "player"), market: session.operationalMarket ?? .china) }
#endif
        let fact: SettingsHomePage.SessionFact
        if accountProfileLoading || accountAccess == nil {
            fact = SettingsHomePage.sessionFact(loading: true, failed: false, role: nil)
        } else {
            switch accountAccess {
            case .ready(let profile):
                fact = SettingsHomePage.sessionFact(loading: false, failed: false, role: profile.role)
            case .denied:
                fact = SettingsHomePage.sessionFact(loading: false, failed: false, role: nil, accessDenied: true)
            case .signedOut:
                fact = SettingsHomePage.sessionFact(loading: false, failed: false, role: nil)
            case .failed:
                fact = SettingsHomePage.sessionFact(loading: false, failed: true, role: nil)
            case nil:
                fact = SettingsHomePage.sessionFact(loading: true, failed: false, role: nil)
            }
        }
        return SettingsHomePage.facts(session: fact, market: session.operationalMarket)
    }

    private func refreshAccountProfile() async {
#if DEBUG
        if designOverride != nil {
            accountAccess = .ready(SettingsAccountProfile(role: "player", isClubLeader: false))
            accountProfileLoading = false
            return
        }
#endif
        accountProfileLoading = true
        defer { accountProfileLoading = false }
        guard let memberID = session.account?.id, memberID > 0,
              let token = session.token, AuthRequestBuilder.isValidToken(token),
              let api = session.regionalConfiguration?.apiConfiguration else {
            accountAccess = session.account == nil ? .signedOut : .failed
            contractNickname = nil
            contractLevel = nil
            contractAvatar = nil
            return
        }
        do {
            let request = try AccountPublishMPContract.userInfoRequest(baseURL: api.baseURL, memberID: String(memberID), token: token)
            let (data, status) = try await session.runtimeHTTPTransport.send(request)
            switch AccountPublishMPContract.settingsAccess(status: status, body: data) {
            case .signedOut:
                accountAccess = .signedOut
                contractNickname = nil
                contractLevel = nil
                contractAvatar = nil
            case .denied:
                accountAccess = .denied
                contractNickname = nil
                contractLevel = nil
                contractAvatar = nil
            case .failed:
                accountAccess = .failed
                contractNickname = nil
                contractLevel = nil
                contractAvatar = nil
            case .ready(let read):
                let form = AccountPublishMPContract.settingsProfileForm(from: data)
                let home = AccountPublishMPContract.homeAccount(from: data)
                let leader = home?.isClubLeader == true || read.role == "club"
                accountAccess = .ready(SettingsAccountProfile(role: read.role, isClubLeader: leader))
                let nickname = form?.nickname.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                contractNickname = nickname.isEmpty ? nil : nickname
                contractLevel = session.account?.level
                contractAvatar = home?.avatar
            }
        } catch {
            accountAccess = .failed
            contractNickname = nil
            contractLevel = nil
            contractAvatar = nil
        }
    }

    private var language: Binding<AppLanguage> {
        Binding(get: { RegionalLaunchConfiguration.language(storedLanguage) },
                set: { storedLanguage = $0.rawValue })
    }

    var body: some View {
        let isSearching = !query.trimmingCharacters(in: .whitespaces).isEmpty
        SettingsPageStack(embedded: !isPushed) {
            Group {
                if isSearching {
                    SettingsSearchResults(query: query, session: session, language: language)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else {
                    settingsScrollBody
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
            }
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: isSearching)
            .cySheet(isPresented: $showsSignIn) { Group { LoginView(intent: .player) }.cySheet(detents: [.large]) }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("settings.search.prompt"))
            .modifier(ProfileSettingsProfileNavigation(session: session, owner: profileOwner))
            .modifier(ProfileSettingsFavoritesNavigation(session: session, owner: favoritesOwner))
            .appNavigationTitle("settings.title")
            .navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .cyHideTabBar()
            .toolbar {
                if !isPushed {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("action.done") { dismiss() }
                    }
                }
            }
        }
        .cyRevolutConfirmModal(
            isPresented: $confirmsSignOut,
            title: appLocalized("auth.signOutConfirm", locale: locale),
            message: appLocalized("settings.signOut.message", locale: locale),
            primaryTitle: appLocalized("auth.signOut", locale: locale),
            secondaryTitle: appLocalized("action.cancel", locale: locale),
            isBusy: signOutWorking,
            onPrimary: {
                guard let expected = signOutConfirmation else {
                    confirmsSignOut = false
                    return
                }
                signOutConfirmation = nil
                confirmsSignOut = false
                signOutWorking = true
                signOutFailed = false
                Task {
                    let done = await session.logout(matching: expected)
                    signOutWorking = false
                    if done { dismiss() } else if session.account != nil { signOutFailed = true }
                }
            },
            onSecondary: {
                signOutConfirmation = nil
                confirmsSignOut = false
            }
        )
        .onChange(of: confirmsSignOut) { _, visible in
            if !visible { signOutConfirmation = nil }
        }
        .onChange(of: session.authChannelSnapshot) { _, _ in
            signOutConfirmation = nil
            confirmsSignOut = false
        }
        .onAppear {
            profileOwner.appear()
            Task { await refreshAccountProfile() }
#if DEBUG
            if let q = designOverride?.query, query.isEmpty { query = q }
#endif
        }
        .onChange(of: session.account?.id) { _, _ in Task { await refreshAccountProfile() } }
        .onDisappear {
            // Pushed: onDisappear also fires when a row pushes on top; the owner leaves with the page when it is popped.
            if !isPushed { profileOwner.retire() }
        }
        .themeDomain(.player)
        .modifier(ProfileSettingsFavoritesLifecycle(session: session, owner: favoritesOwner))
        // Explicitly update sheets as well as the app root when preference changes.
        .modifier(AppLanguageEnvironment(stored: storedLanguage))
    }

    private var settingsScrollBody: some View {
        ScrollView {
            // vf 12-11: MP shezhi.wxss .sz-menu — one continuous list of transparent cy-cell rows (112rpx min height,
            // --cy-space-2 between rows, 1px hairline under each), no grouped cards; the groups below only keep the order.
            VStack(alignment: .leading, spacing: ProfileSettingsMP.settingsRowGap) {
                // Mini-program pages/shezhi order: 个人资料, 成为俱乐部主理人/成为商家, 城瘾玩法, 我的收藏.
                accountHeader
                if let profile = readyAccountProfile, SettingsIdentityApplications.isOffered(toRole: profile.role, isClubLeader: profile.isClubLeader) {
                    ProfileSettingsMPCellList(rowMinHeight: ProfileSettingsMP.settingsRowMinHeight, rowGap: ProfileSettingsMP.settingsRowGap) {
                        SettingsIdentityApplicationEntries(session: session, profile: profile)
                            .environment(\.settingsTileTint, SettingsTint.orange)
                    }
                    .buttonStyle(.plain)
                    .tint(CYDS.Tone.text)
                }
                // mp-mine r3 (ADA e4-settings): 城瘾玩法, 我的收藏, 邀请与收益 read as one dark Settings group.
                ProfileSettingsMPCellList(rowMinHeight: ProfileSettingsMP.settingsRowMinHeight, rowGap: ProfileSettingsMP.settingsRowGap) {
                    NavigationLink {
                        ProfileGuideHost(reader: session.makeProfileGuideReader(),
                            makeArticleReader: { session.makeProfileGuideArticleReader($0) },
                            onOpenDestination: onOpenGuideDestination, templateReader: session)
                            .id(session.socialAccountReader.identity)
                    } label: {
                        HStack(spacing: CYDS.Space.x2) {
                            Label { Text("social.guide.title") } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconLcCompass) }
                            Spacer(minLength: 0)
                            ProfileSettingsMPChevron()
                        }
                        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("settings.playGuide")
                    .environment(\.settingsTileTint, SettingsTint.teal)
                    ProfileSettingsFavoritesEntry(session: session, owner: favoritesOwner).environment(\.settingsTileTint, SettingsTint.pink)
                    // B-SZ-15-r7: MP shezhi 邀请与收益 (players only) right after 我的收藏; same promo binding as 我的.
                    SettingsInvitePromoEntry().environment(\.settingsTileTint, SettingsTint.orange)
                }
                .environment(\.settingsGroupedRows, true)
                .buttonStyle(.plain)
                .tint(CYDS.Tone.text)
                // r11 B-SZ-10: MP pages/shezhi/shezhi.wxml:20-35 — 隐私与定位, AI 对话记录, 营销消息与优惠券, 帖文处置与申诉,
                // 投诉建议, 我的申诉, 发票, 用户服务协议, 账号注销, 关于 (legal → 注销 → 关于 inside SettingsSupportSections).
                ProfileSettingsMPCellList(rowMinHeight: ProfileSettingsMP.settingsRowMinHeight, rowGap: ProfileSettingsMP.settingsRowGap) {
                    SettingsPrivacyLocationEntry(session: session).environment(\.settingsTileTint, SettingsTint.green)
                    NPCChatDataReadSettingsEntry(session: session).environment(\.settingsTileTint, SettingsTint.indigo)
                    AccountComplianceMarketingSettingsEntry(coordinator: session.accountComplianceCoordinator, market: session.operationalMarket)
                    SettingsPostGovernanceEntry(session: session).environment(\.settingsTileTint, SettingsTint.red)
                    // mp-mine r3: personal location sharing (app-only, moved here from 我的) follows the MP rows of this group.
                    PersonalLocationShareOfferedLink(recipientId: nil, titleKey: "personalLocationShare.title.management", identifier: "settings.personalLocationShare")
                        .environment(\.settingsTileTint, SettingsTint.green)
                }
                .environment(\.settingsGroupedRows, true)
                .buttonStyle(.plain)
                .tint(CYDS.Tone.text)
                // mp-mine r3 (ADA e4-settings): one group for feedback, appeals, reports and invoices.
                ProfileSettingsMPCellList(rowMinHeight: ProfileSettingsMP.settingsRowMinHeight, rowGap: ProfileSettingsMP.settingsRowGap) {
                    // MP shezhi.wxml:30 投诉建议. goFeedback always opens subpackageMember/complaint/index
                    // (shezhi.js), including when signed out — that page owns 登录.
                    NavigationLink {
                        if session.isSignedIn && session.isConfigured {
                            let _ = WP06ComplaintWrite.install()
                            let revision = session.sessionRevision
                            let owner = session.cooperationFlowReader.session
                            ProfileComplaintPreparationView(
                                reader: session.cooperationFlowReader,
                                isCurrent: { session.sessionRevision == revision && session.cooperationFlowReader.session == owner },
                                submitter: WP06ComplaintWrite.make(session) ?? ProfileComplaintPreparationLink.submitterFactory?(session)
                            )
                            .id(revision)
                            .cyPushedChrome(domain: .player)
                        } else {
                            ProfileComplaintDeepLinkScreen(session: session)
                        }
                    } label: {
                        HStack(spacing: CYDS.Space.x2) {
                            Label { Text("profile.complaint.title") } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconLcMegaphone) }
                            Spacer(minLength: 0)
                            ProfileSettingsMPChevron()
                        }
                        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("settings.complaintSubmit")
                    .environment(\.settingsTileTint, SettingsTint.orange)
                    MemberScoreAppealSettingsEntry(session: session).environment(\.settingsTileTint, SettingsTint.indigo)
                    SettingsInvoiceEntry(session: session).environment(\.settingsTileTint, SettingsTint.indigo)
                    // mp-mine r3: 我的举报 (MP report-mine, the page 我的申诉 copies) follows the MP rows 我的申诉 → 发票; moved here from 我的.
                    NavigationLink { SquareReportProgressView(session: session) } label: {
                        HStack(spacing: CYDS.Space.x2) {
                            Label { Text("report.history.title", tableName: "MemberReportProgress") } icon: { Image(systemName: "flag") }
                            Spacer(minLength: 0)
                            ProfileSettingsMPChevron()
                        }
                        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("settings.reportMine")
                    .environment(\.settingsTileTint, SettingsTint.red)
                }
                .environment(\.settingsGroupedRows, true)
                .buttonStyle(.plain)
                .tint(CYDS.Tone.text)
                ProfileSettingsMPCellList(rowMinHeight: ProfileSettingsMP.settingsRowMinHeight, rowGap: ProfileSettingsMP.settingsRowGap) {
                    SettingsSupportSections(market: session.operationalMarket, complianceCoordinator: session.accountComplianceCoordinator)
                        .hidingNPCChatDataEntry() // B-SZ-03: 「AI 对话记录」 above is the one NPC chat data row.
                        .hidingMarketingEntry() // r11 B-SZ-10: 营销消息与优惠券 sits after AI 对话记录 above.
                        .followingMPShezhiOrder() // mp-settings r3: 用户服务协议 → 账号注销 → 关于, nothing between them.
                }
                .buttonStyle(.plain)
                .tint(CYDS.Tone.text)
                appOnlySettingsSections
                if let accountID = session.account?.id {
                    // pp7: MP shezhi.wxml:41-46 — 退出账号 is reversible, so it is a neutral secondary capsule under the list
                    // (cy-btn variant=secondary + icon_logout), not a list row; red stays for 账号注销 only.
                    VStack(spacing: CYDS.Space.x2) {
                        Button {
                            guard let snapshot = session.signOutConfirmation(accountID: accountID) else { return }
                            signOutFailed = false
                            signOutConfirmation = snapshot
                            confirmsSignOut = true
                        } label: {
                            Label { Text("settings.signOut") } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconLogout) }
                                .labelStyle(.titleAndIcon)
                        }
                        .buttonStyle(CYDSButtonStyle(kind: .secondary, isLoading: signOutWorking))
                        .disabled(signOutWorking)
                        .accessibilityIdentifier("settings.signOut")
                        if signOutFailed {
                            Text("settings.signOut.failed")
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.danger)
                                .multilineTextAlignment(.center)
                                .accessibilityIdentifier("settings.signOut.failed")
                        }
                    }
                    .frame(maxWidth: .infinity)
                    // MP .sz-logout: margin --cy-space-4 above (on top of the list's row gap), --cy-page-x sides.
                    .padding(.top, ProfileSettingsMP.settingsLogoutTop - ProfileSettingsMP.settingsRowGap)
                    .padding(.horizontal, ProfileSettingsMP.pageX)
                }
            }
            // MP .sz-page: padding-bottom --cy-space-8 + safe area.
            .padding(.top, ProfileSettingsMP.space2)
            .padding(.bottom, ProfileSettingsMP.rpx(96))
        }
        .scrollContentBackground(.hidden)
        .cyLiquidCanvas()
        .labelStyle(ProfileSettingsMPCellLabelStyle())
    }

    @ViewBuilder private var appOnlySettingsSections: some View {
        // mp-mine r3: app-only rows moved from 我的 (no MP 我的 row): teams, then support tickets.
        ProfileSettingsMPCellList(rowMinHeight: ProfileSettingsMP.settingsRowMinHeight, rowGap: ProfileSettingsMP.settingsRowGap) {
            NavigationLink { SessionTeamHomeView() } label: {
                HStack(spacing: CYDS.Space.x2) {
                    Label("team.title", systemImage: "person.3")
                    Spacer(minLength: 0)
                    ProfileSettingsMPChevron()
                }
                .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("settings.teams")
            .environment(\.settingsTileTint, SettingsTint.accent)
            SupportTicketReadEntry(session: session).environment(\.settingsTileTint, SettingsTint.teal)
        }
        .environment(\.settingsGroupedRows, true)
        .buttonStyle(.plain)
        .tint(CYDS.Tone.text)
        // mp-settings r3: app-only creator rows (no MP shezhi row) follow the MP list instead of splitting
        // 成为商家 from 城瘾玩法 (shezhi.wxml:19-20).
        AccountRoleSections(gatesCreatorByCapability: true)
            .environment(\.settingsTileTint, SettingsTint.orange)
            .padding(.horizontal, CYDS.Space.pageX)
            .buttonStyle(.plain)
            .tint(CYDS.Tone.text)
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text("notification.global.title", tableName: "NativeChannelNotification")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
                .padding(.horizontal, ProfileSettingsMP.cellPadX)
            ProfileSettingsMPCellList(rowMinHeight: ProfileSettingsMP.settingsRowMinHeight, rowGap: ProfileSettingsMP.settingsRowGap) {
                NativeNotificationPermissionEntry()
                NativeChannelNotificationSettingsEntry(session: session)
            }
            .environment(\.settingsTileTint, SettingsTint.red)
            .buttonStyle(.plain)
            .tint(CYDS.Tone.text)
        }
        // Backend contract 20:40: no 同意记录 row. The MP shezhi list has none and /api/compliance/usage-records is not
        // served; the agreement on record is read through /api/compliance/consents/latest (registration, deregistration and checkout checks).
        ProfileSettingsMPCellList(rowMinHeight: ProfileSettingsMP.settingsRowMinHeight, rowGap: ProfileSettingsMP.settingsRowGap) {
            LabeledContent {
                Text(verbatim: SettingsHomePage.marketText(RegionalLaunchConfiguration.storefrontMarket ?? session.operationalMarket))
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("region.market.value")
            } label: {
                Text("region.market").cyText(.body).foregroundStyle(CYDS.Tone.text)
            }
            // vf 12-11: the notice is the row's cy-cell description line (MP .cell__desc), not a row of its own.
            VStack(alignment: .leading, spacing: ProfileSettingsMP.space1) {
                HStack {
                    Text("settings.language").cyText(.body).foregroundStyle(CYDS.Tone.text)
                    Spacer(minLength: 0)
                    Picker("settings.language", selection: language) {
                        Text("language.system").tag(AppLanguage.system)
                        Text(verbatim: "English").tag(AppLanguage.english)
                        Text(verbatim: AppLanguage.simplifiedChinese.endonym).tag(AppLanguage.simplifiedChinese)
                    }
                    .pickerStyle(.menu)
                    .tint(CYDS.Tone.text2)
                }
                .environment(\.settingsTileTint, SettingsTint.accent)
                Text("settings.languageNotice")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text3)
            }
            .padding(.vertical, ProfileSettingsMP.space2)
        }
        ProfileSettingsMPCellList(rowMinHeight: ProfileSettingsMP.settingsRowMinHeight, rowGap: ProfileSettingsMP.settingsRowGap) {
            SettingsSupportSafetyEntry().environment(\.settingsTileTint, SettingsTint.teal)
        }
        .buttonStyle(.plain)
        .tint(CYDS.Tone.text)
        // B-SZ-13 MP-first: MP shezhi.wxml has no 商家工具 row for players (only 成为商家, :19); merchants keep it.
        if PlayerLaunch.merchantCenterEnabled && session.account?.effectiveRole == "merchant" {
            ProfileSettingsMPCellList(rowMinHeight: ProfileSettingsMP.settingsRowMinHeight, rowGap: ProfileSettingsMP.settingsRowGap) { // Lane G
                NavigationLink {
                    BeGapMerchantHubView()
                } label: {
                    HStack(spacing: CYDS.Space.x2) {
                        Label { Text("beGap.hub.title", tableName: "BeGapMerchant") } icon: { Image(systemName: "storefront") }
                        Spacer(minLength: 0)
                        ProfileSettingsMPChevron()
                    }
                    .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("settings.beGapMerchant")
            }
            .environment(\.settingsTileTint, SettingsTint.teal)
            .buttonStyle(.plain)
            .tint(CYDS.Tone.text)
        }
    }
}

/// Settings in a sheet owns its stack; pushed onto a host stack it does not (no nested bar).
private struct SettingsPageStack<Content: View>: View {
    let embedded: Bool
    @ViewBuilder var content: Content
    var body: some View {
        if embedded { NavigationStack { content } } else { content }
    }
}

/// One sheet presentation can hand a mode action back to its root only once,
/// after dismissal. Old dismissal callbacks cannot consume a newer request.
struct SettingsGuideHandoff {
    private(set) var presentation = UUID()
    private var active = false
    private var pending: (() -> Void)?
    mutating func begin() -> Bool {
        guard !active, pending == nil else { return false }
        presentation = UUID(); active = true; return true
    }
    mutating func request(_ id: UUID, action: @escaping () -> Void) -> Bool {
        guard active, id == presentation, pending == nil else { return false }
        active = false; pending = action; return true
    }
    mutating func finish(_ id: UUID) -> (() -> Void)? {
        guard id == presentation else { return nil }
        active = false
        let action = pending; pending = nil
        return action
    }
}


/// iOS Settings tile colours: one hue per group (they adapt to Light/Dark and Increase Contrast). The former system
/// blue tile is our accent token (UI-STANDARD-1220 §2.1).
enum SettingsTint {
    static let accent = CYDomainPalette.roleAccent
    static let green = Color.green
    static let orange = Color.orange
    static let red = Color.red
    static let pink = Color.pink
    static let indigo = Color.indigo
    static let teal = Color.teal
    static let gray = Color.gray
}
private struct SettingsTileTintKey: EnvironmentKey { static let defaultValue: Color = SettingsTint.gray }
extension EnvironmentValues {
    var settingsTileTint: Color {
        get { self[SettingsTileTintKey.self] }
        set { self[SettingsTileTintKey.self] = newValue }
    }
}
private struct SettingsGroupedRowsKey: EnvironmentKey { static let defaultValue: Bool = false }
extension EnvironmentValues {
    /// True inside a shared Settings group: an entry draws only its rows and the group owns the Section.
    var settingsGroupedRows: Bool {
        get { self[SettingsGroupedRowsKey.self] }
        set { self[SettingsGroupedRowsKey.self] = newValue }
    }
}

/// An entry's own Section, or only its rows when the Settings page already groups it with its neighbours
/// (iOS Settings groups related rows; MP shezhi is one continuous `sz-menu`).
struct SettingsEntrySection<Content: View>: View {
    @Environment(\.settingsGroupedRows) private var grouped
    private let content: Content
    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
    var body: some View {
        if grouped {
            content
        } else {
            Section { content }
                .listRowBackground(CYDS.Tone.card)
        }
    }
}

/// Account header row, as the Apple Account row at the top of iOS Settings: round avatar, name, level.
struct SettingsAccountCard: View {
    let nickname: String
    let level: Int
    /// User-info `avatar` (https only). Nil or a failed load keeps the MP default avatar (`d_profile`), as the Me card.
    var avatar: String? = nil
    let tappable: Bool
    /// Merchant view: MP `icon_lc_store` in place of the initial.
    var brandMark = false
    @Environment(\.locale) private var locale
    /// a11y-dt r3: the initial is `.title`, so the 60 pt circle grows with it instead of clipping at AX sizes.
    @ScaledMetric(relativeTo: .title) private var avatarSide: CGFloat = 60
    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Group {
                if brandMark {
                    MPAsset.FeatureIcon.iconLcStore.resizable().scaledToFit().padding(16)
                } else {
                    // mp-mine r3 (ADA e4-settings): one avatar object — the Me card's photo / MP default, not a lettermark.
                    SettingsAccountAvatar(url: MemberIdentityCardSection.remoteAvatarURL(avatar))
                }
            }
                .font(.title.weight(.semibold)).foregroundStyle(CYDS.Tone.text2)
                .frame(width: avatarSide, height: avatarSide)
                .background(.quaternary, in: Circle())
                .clipShape(Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                PageTemplateVoiceOver.spoken(nickname.isEmpty ? "\u{2014}" : nickname, locale: locale).font(.title3.weight(.semibold)).foregroundStyle(CYDS.Tone.text)
                    .cyWrapText()
                Text("settings.account.subtitle \(level)").font(.subheadline).foregroundStyle(CYDS.Tone.text2)
                    .cyWrapText()
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(tappable ? .isButton : .isStaticText)
    }
}

/// Settings account row avatar: MP default `d_profile` underneath, the remote photo over it once it loads.
private struct SettingsAccountAvatar: View {
    let url: URL?
    var body: some View {
        ZStack {
            MPAsset.AvatarDefault.dProfile.resizable().scaledToFill()
            if let url {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Color.clear
                    }
                }
            }
        }
    }
}

/// Search results: a flat list of the destinations that can be opened without extra context.
/// Matches the title, an English or Chinese keyword, or the destination group.
private struct SettingsSearchResults: View {
    let query: String
    let session: AppSession
    let language: Binding<AppLanguage>
    @Environment(\.locale) private var locale
    @State private var sheetDestination: ComplianceDestination?
    private struct Entry: Identifiable {
        let id: String; let key: String; let symbol: String; let tint: Color; let words: String
        /// Extra search words in the app's language (`settings.search.words.<id>`), e.g. 声音 for sound.
        var wordsKey: String { "settings.search.words." + id }
    }
    private let entries = [
        Entry(id: "sound", key: "settingsNative.sound.title", symbol: "speaker.wave.2.fill", tint: SettingsTint.pink, words: "sound haptics vibration audio"),
        Entry(id: "agreement", key: "settingsNative.legal.user_agreement", symbol: "doc.text.fill", tint: SettingsTint.gray, words: "terms user agreement legal"),
        Entry(id: "privacy", key: "settingsNative.legal.privacy_policy", symbol: "hand.raised.fill", tint: SettingsTint.accent, words: "privacy policy data"),
        Entry(id: "about", key: "settingsNative.about.title", symbol: "info.circle.fill", tint: SettingsTint.gray, words: "about version build"),
        Entry(id: "marketing", key: "compliance.marketing", symbol: "megaphone.fill", tint: SettingsTint.orange, words: "marketing consent promotions coupons"),
        Entry(id: "roam", key: "compliance.roam", symbol: "location.fill", tint: SettingsTint.green, words: "roam location consent tracking"),
        Entry(id: "close", key: "compliance.cancellation", symbol: "person.crop.circle.badge.minus", tint: SettingsTint.red, words: "close delete deregister account"),
        Entry(id: "language", key: "settings.language", symbol: "globe", tint: SettingsTint.accent, words: "language english chinese"),
    ]
    private func title(_ e: Entry) -> String { appLocalized(String.LocalizationValue(stringLiteral: e.key), locale: locale) }
    private var matches: [Entry] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return entries.filter {
            title($0).lowercased().contains(q) || $0.words.lowercased().contains(q)
                || appLocalized(String.LocalizationValue(stringLiteral: $0.wordsKey), locale: locale).lowercased().contains(q)
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
                if matches.isEmpty {
                    // std-refs §10: the outlined-card empty state.
                    CYEmptyState(systemImage: "magnifyingglass", "settings.search.noResults \(query.trimmingCharacters(in: .whitespaces))",
                                 detail: "settings.search.noResults.detail")
                        .padding(.horizontal, CYDS.Space.pageX)
                } else {
                    CYGroupedSectionCard("settings.search.results") {
                        // std-refs §6: no dividers inside a card; the card's row spacing separates the rows.
                        ForEach(matches, id: \.id) { e in
                            row(e)
                        }
                    }
                    .buttonStyle(.plain)
                    .tint(CYDS.Tone.text)
                }
            }
            .padding(.vertical, CYDS.Space.x3)
        }
        .scrollContentBackground(.hidden)
        .cyLiquidCanvas()
        .labelStyle(SettingsTileLabelStyle())
        .cySheet(item: $sheetDestination) { destination in Group {
            if let c = session.accountComplianceCoordinator {
                AccountComplianceSheetStack(coordinator: c, destination: destination, market: session.operationalMarket, legalReader: session.legalReader)
            }
        }
        .cySheet(detents: [.large])
        }
    }
    @ViewBuilder private func row(_ e: Entry) -> some View {
        let label = Label(LocalizedStringKey(e.key), systemImage: e.symbol).environment(\.settingsTileTint, e.tint)
        switch e.id {
        case "sound":
            NavigationLink { SettingsSoundPreferencesView(store: SettingsLocalSoundStore()) } label: { searchRowChrome(label) }
        case "agreement":
            NavigationLink { SettingsLegalDocumentView(type: .userAgreement, market: UserMarketMemory.legalDocumentMarket(deployment: session.operationalMarket), reader: session.legalReader) } label: { searchRowChrome(label) }
        case "privacy":
            NavigationLink { SettingsLegalDocumentView(type: .privacyPolicy, market: UserMarketMemory.legalDocumentMarket(deployment: session.operationalMarket), reader: session.legalReader) } label: { searchRowChrome(label) }
        case "about":
            NavigationLink { SettingsAboutView(market: session.operationalMarket, appInformation: .current(), legalReader: session.legalReader) } label: { searchRowChrome(label) }
        case "marketing":
            if let c = session.accountComplianceCoordinator {
                NavigationLink {
                    AccountComplianceSheet(coordinator: c, destination: .marketing,
                                           market: session.operationalMarket, legalReader: session.legalReader, showsCloseButton: false)
                } label: { searchRowChrome(label) }
            } else { label }
        case "roam", "close":
            // B-DR-07: the search result opens the same sheet as the Settings row (AccountComplianceSettingsSection), not a push.
            if session.accountComplianceCoordinator != nil {
                Button { sheetDestination = e.id == "roam" ? .roam : .cancellation } label: {
                    searchRowChrome(label)
                }
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityIdentifier("settings.search.\(e.id)")
            } else { label }
        default:
            HStack {
                label
                Spacer(minLength: 0)
                Picker(selection: language) {
                    Text("language.system").tag(AppLanguage.system)
                    Text(verbatim: "English").tag(AppLanguage.english)
                    Text(verbatim: AppLanguage.simplifiedChinese.endonym).tag(AppLanguage.simplifiedChinese)
                } label: { EmptyView() }
                .pickerStyle(.menu)
                .tint(CYDS.Tone.text2)
            }
            .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
        }
    }
    private func searchRowChrome<L: View>(_ label: L) -> some View {
        HStack(spacing: CYDS.Space.x2) {
            label
            Spacer(minLength: 0)
            ProfileSettingsMPChevron()
        }
        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// B-SZ-15-r7: MP `pages/shezhi` 邀请与收益 row (shezhi.wxml:22, js:165). Shown only when the host injected the
/// journey promo binding and the viewer is not a merchant; nil binding hides it (capability absent ⇒ hidden).
@MainActor private struct SettingsInvitePromoEntry: View {
    @Environment(\.mpParity) private var bindings
    var body: some View {
        if bindings.journeyPromo != nil, !bindings.isMerchant {
            SettingsEntrySection {
                NavigationLink { MPParityDestination(route: .journeyPromo) } label: {
                    Label { Text("mp.account.promo") } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconLcGift) }
                }
                .accessibilityIdentifier("settings.invitePromo")
            }
        }
    }
}
