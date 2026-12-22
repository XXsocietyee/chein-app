import CheinDesign
import SwiftUI

@MainActor struct SocialPublicProfileView: View {
    let memberID: Int
    let reader: any SocialAccountReading
    let squareReader: any SquareReading
    var actions: SocialActionCoordinator? = nil
    var selfOrdersAccess: ProfileSelfOrdersAccess? = nil
    var selfProjectsAccess: ProfileSelfProjectsAccess? = nil
    var selfGrowthAccess: ProfileSelfGrowthAccess? = nil
    /// Attributes v2 (six attributes, archetype, titles) for the viewer's own profile; points-only CITY lease.
    var memberAttributesService: (any CityMonopolyReading)? = nil
    var weeklyPointsAccess: ProfileWeeklyPointsAccess? = nil
    var personalToolsAccess: ProfilePersonalToolsAccess? = nil
    var selfCouponAccess: ProfileSelfCouponAccess? = nil
    var selfObjectCardsAccess: ProfileObjectCardsAccess? = nil
    var selfMedalsReader: (any ProfileReading)? = nil
    var selfEditAccess: ProfileSelfEditAccess? = nil
    var selfEditDiagnostics: (@MainActor (ProfileSelfEditTicket?, ProfileSelfEditTicket, ProfileSelfEditContext?) -> String)? = nil
    var localCoverOwner: ProfileLocalCoverOwner? = nil
    /// False hides 发消息 on another member's page (it also needs a host IM destination).
    var showsStartChat = true
    var isCurrent: @MainActor () -> Bool = { true }
    /// MP `userinfo?tab=` (A2-06): `projects` is the MP key for 我的; unknown keys keep the default 帖文.
    var initialTab: String? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    /// QA-153: 拉黑 / 解除拉黑 in the ⋯ menu, over the same UGC safety context (api/im/block, api/im/unblock) as the
    /// post and chat menus; the blocked list (消息 ⋯ → 黑名单) reads the same store.
    @Environment(\.ugcSafetyContext) private var profileSafety
    @State private var confirmProfileBlock = false
    @State private var profileBlockRevision = 0
    @State private var profileBlockFailed = false
    private enum Tab: String, CaseIterable { case mine, posts, achievements, about }
    @State private var authorPosts = ProfileAuthorPostsRefreshController()
    @State private var pullRefreshToken = 0
    @State private var authorPostTicket: ProfileAuthorPostTicket?
    @State private var tab = Tab.posts
    @State private var appliedInitialTab = false
    @State private var workImagePreview: SocialProfileImagePreview?
    /// 1128 gap #10 (M-17c): bumped after a server-confirmed 关注 / 取消关注 so the profile (following /
    /// followers counts and the relation) is read again, as the MP re-reads after `follow/action`.
    @State private var relationRevision = 0
    /// MP `cy-profile` more sheet cell 举报 opens the report sheet (`onReportMember`).
    @State private var reportTarget: UGCReportPresentationTarget?
    /// QA-169: 发消息 opens the server conversation (`api/im/start`) in place, through the host's IM destination.
    @State private var openedConversationID: Int?
    @Environment(\.socialConversationDestination) private var conversationDestination
    @State private var selfEditNavigation = ProfileSelfEditNavigation()
    @StateObject private var identityShareOwner = ProfileIdentitySharePageOwner()
    /// mp-nav r3: the loaded nickname for the visitor share title (MP cy/profile `getSharePayload` 「<昵称> 的城市主页」).
    @State private var shareNickname: String?
    private var showsMineTab: Bool {
        if let selfOrdersAccess, selfOrdersAccess.context(memberID: memberID, social: reader, isCurrent: isCurrent()) != nil { return true }
        if let selfProjectsAccess, selfProjectsAccess.context(memberID: memberID, accountReader: reader, isCurrent: isCurrent()) != nil { return true }
        return false
    }
    private var profileTabs: [CYTabItem<Tab>] {
        var items: [CYTabItem<Tab>] = []
        if showsMineTab { items.append(.init(id: .mine, title: appLocalized("social.mine", locale: locale))) }
        items.append(.init(id: .posts, title: appLocalized("social.posts", locale: locale)))
        items.append(.init(id: .achievements, title: appLocalized("account.mine.tab.achievements", locale: locale)))
        items.append(.init(id: .about, title: appLocalized("social.about", locale: locale)))
        return items
    }
    private var selfEditContext: ProfileSelfEditContext? {
        selfEditAccess?.context(memberID: memberID, reader: reader, isCurrent: isCurrent())
    }
    private var selfEditBinding: Binding<ProfileSelfEditTicket?> {
        let captured = selfEditNavigation.ticket
        return Binding(get: { selfEditNavigation.ticket }, set: { next in
            if next == nil, let captured { selfEditNavigation.finish(captured.id, context: selfEditContext) }
        })
    }
    private func selfEditDiagnostic(for ticket: ProfileSelfEditTicket) -> (@MainActor () -> String)? {
        guard let selfEditDiagnostics else { return nil }
        return { selfEditDiagnostics(selfEditNavigation.ticket, ticket, selfEditContext) }
    }
    private var profileReadRequestKey: String {
        "profile-\(memberID)-\(selfEditNavigation.refreshID)-\(reader.presentationRevision)-\(relationRevision)"
    }
    var body: some View {
        ProfileIdentitySharePageHost(owner: identityShareOwner,
            context: .init(memberID: memberID, reader: reader, isCurrent: isCurrent())) {
        List {
            if !reader.isConfigured, let weeklyPointsAccess {
                // Own weekly points are a separate read. An unavailable public profile
                // must not hide them or wait for that parent request.
                ProfileWeeklyPointsEntry(memberID: memberID, accountReader: reader,
                    access: weeklyPointsAccess, isCurrent: isCurrent)
            }
            if memberID <= 0 {
                // pages/userinfo missing userId: page title 个人主页, cy-empty missing-param title 链接已失效, cta 返回. No second sentence.
                // pp8: the Liquid empty card (std-refs #10), one secondary 返回 like the MP cy-empty cta.
                CYLiquidEmptyState(systemImage: "link.badge.plus", title: "social.incompleteLink",
                                   actionTitle: "profile.incompleteLink.backHome", showsOr: false,
                                   titleIdentifier: "social.incompleteLink.title",
                                   actionIdentifier: "social.incompleteLink.backHome") { dismiss() }
                .accessibilityIdentifier("social.incompleteLink").listRowBackground(Color.clear)
            }
            else {
                SocialReadScreen(reader: reader, requestKey: profileReadRequestKey, failureTitle: "profile.public.loadFailed", load: {
                    // A scoped parent may retire before SwiftUI unmounts this screen.
                    // Do not start a replacement-account read for that old route.
                    guard isCurrent() else { throw CancellationError() }
                    let shareContext = ProfileIdentitySharePageContext(memberID: memberID, reader: reader, isCurrent: isCurrent())
                    let shareRead = identityShareOwner.beginSourceRead(shareContext)
                    let headerKey = SocialReadPresentationKey(reader: reader,
                        request: profileReadRequestKey, requiresSignIn: false)
                    let feedContext = authorPostsContext
                    let loaded: SocialPublicProfile
                    do { loaded = try await reader.publicProfile(memberID: memberID) }
                    catch {
                        let currentKey = SocialReadPresentationKey(reader: reader,
                            request: profileReadRequestKey, requiresSignIn: false)
                        if !Task.isCancelled, isCurrent(), headerKey == currentKey,
                           feedContext == authorPostsContext,
                           authorPosts.rejectHeader(error, context: feedContext) {
                            if authorPostTicket?.context == feedContext { authorPostTicket = nil }
                        }
                        throw error
                    }
                    guard isCurrent() else { throw CancellationError() }
                    guard !Task.isCancelled else { throw CancellationError() }
                    identityShareOwner.acceptSource(loaded, reader: reader, expected: shareContext,
                                                    readID: shareRead, isCurrent: isCurrent())
                    return loaded
                }) { (profile: SocialPublicProfile) in
                    profileContent(profile)
                }
            }
        }
        }
            .contentMargins(.top, 0, for: .scrollContent)
            .playerPaperCanvas()
            .cyPageTitle(showsOtherMemberTitle
                ? String.LocalizationValue(stringLiteral: "social.publicProfile.navTitle")
                : String.LocalizationValue(stringLiteral: "social.profile"))
            // 11-28 05:35 sweep: posts refresh by pull-down, as in the MP (no refresh row).
            .cyRefreshable { await refreshPage() }
            .cyHideTabBar()
            .navigationDestination(item: selfEditBinding) { ticket in
                ProfileSelfEditDestination(ticket: ticket, access: selfEditAccess,
                    isCurrent: { selfEditNavigation.isCurrent(ticket, context: selfEditContext) },
                    diagnosticText: selfEditDiagnostic(for: ticket))
            }
            .navigationDestination(isPresented: authorPostBinding) {
                if let ticket = authorPostTicket, ticket.context == authorPostsContext,
                   isCurrent(), ticket.context.isConfigured, ticket.context.isSignedIn {
                    SquareDetailView(id: ticket.postID, contentGeneration: ticket.contentGeneration,
                        reader: squareReader, accountReader: reader, actions: actions).id(ticket.id)
                } else { Text("social.changed") }
            }
            .onChange(of: authorPostsContext) { _, context in
                if authorPosts.context != context { authorPosts.retire() }
                if let ticket = authorPostTicket, ticket.context != context { authorPostTicket = nil }
            }
            .accessibilityIdentifier("social.profile")
            // Tier 3 (std-common §7): the photo pager is a full-screen glass cover; swipe down closes it.
            .cyFullScreenGlassCover(isPresented: Binding(get: { workImagePreview != nil }, set: { if !$0 { workImagePreview = nil } })) {
                if let preview = workImagePreview { SocialProfileImagePreviewPager(preview: preview) }
            }
            .navigationDestination(item: $openedConversationID) { id in
                if let conversationDestination { conversationDestination(id) }
            }
            .cySheet(item: $reportTarget) { target in
                UGCReportSheet(presentation: target, title: "ugc.safety.sheet.reportMember")
                    .cySheet()
            }
            .onAppear {
                _ = showsStartChat
                guard !appliedInitialTab else { return }
                appliedInitialTab = true
                switch initialTab {
                case "projects": if selfOrdersAccess != nil || selfProjectsAccess != nil { tab = .mine }
                case "achievements": tab = .achievements
                case "about": tab = .about
                default: break
                }
            }
            .onChange(of: selfOrdersAccess?.context(memberID: memberID, social: reader, isCurrent: isCurrent())) { _, context in
                if context == nil && tab == .mine && selfProjectsAccess?.context(memberID: memberID, accountReader: reader, isCurrent: isCurrent()) == nil { tab = .posts }
            }
    }
    private func bumpRelationRevision() { relationRevision &+= 1 }
    /// Another member's page (`viewer="other"` and the signed-in id is not the subject). A missing account id still counts.
    @ViewBuilder private func profileContent(_ profile: SocialPublicProfile) -> some View {
        Section {
            // Mini-program cy-profile identity head: round avatar beside name and level.
            // a11y-dt r3: at accessibility sizes the name goes under the avatar (Contacts card) instead of
            // squeezing a .title2 name into the width left beside a 64 pt avatar.
            // vf 12-11: MP .pc-gamer — --cy-space-3 gap, top-aligned, padding --cy-space-2-5 --cy-space-1 --cy-space-3-5.
            let headLayout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
                                                          : AnyLayout(HStackLayout(alignment: .top, spacing: ProfileSettingsMP.space3))
            // vf 12-11: MP cy-profile `.pc-hero-bg` (default cover `/subpackageMember/images/mer1.jpg`, index.js:399) sits
            // BEHIND the identity head: blur(10rpx), opacity .92, the .pc-page-fade stops to --cy-color-bg-page. Decorative.
            headLayout {
                ProfilePublicAvatar(source: profile.avatar, name: profile.nickname, isSelf: !isOtherProfile(profile))
                VStack(alignment: .leading, spacing: ProfileSettingsMP.space1) {
                    // MP .pc-gamer-name: --cy-type-section-title, 700, line-height 1.2.
                    if let name = profile.nickname { Text(verbatim: name).cyText(.sectionTitle, weight: .bold).accessibilityAddTraits(.isHeader).fixedSize(horizontal: false, vertical: true) }
                    else if isOtherProfile(profile) {
                        // identity-sync resolveSelfIdentity: a blank player nickname paints 探索者.
                        Text("growth.explorer").cyText(.sectionTitle, weight: .bold).accessibilityAddTraits(.isHeader).fixedSize(horizontal: false, vertical: true)
                    } else { Text("square.unknownAuthor").cyText(.sectionTitle, weight: .bold).accessibilityAddTraits(.isHeader).fixedSize(horizontal: false, vertical: true) }
                    if isOtherProfile(profile) {
                        // loadUserData forces growthLevel 0 on someone else's page, so Lv.N 城市探索者 is not painted.
                        // roleBadge paints CLUB / 官方; a player or a merchant role on this head paints nothing.
                        // MP .pc-gamer-lv: --cy-type-label 600 --cy-color-text-secondary.
                        if let badge = publicRoleBadge(profile.role) {
                            Text(verbatim: badge).cyText(.label, weight: .semibold).foregroundStyle(CYDS.Tone.text2)
                        }
                        // parseCity reads only userInfo.city. Empty and "—" stay hidden.
                        // MP .pc-gamer-loc: cy-icon gps 24rpx + city, --cy-type-caption --cy-color-text-primary.
                        if let city = profile.city {
                            HStack(spacing: ProfileSettingsMP.space1) {
                                Image(systemName: "location").accessibilityHidden(true)
                                Text(verbatim: city)
                                    .accessibilityIdentifier("social.profile.city")
                            }
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text)
                        }
                    } else if let level = profile.level, level > 0 {
                        // Own page: MP cy/profile wxml:69 `wx:if="{{growthLevel > 0}}"`.
                        HStack(spacing: ProfileSettingsMP.space1) {
                            Text(verbatim: CYLevelText.text(level))
                            Text("member.card.levelTitle", tableName: "MemberProfile")
                        }.cyText(.label, weight: .semibold, monospacedDigit: true).foregroundStyle(CYDS.Tone.text2).accessibilityElement(children: .combine)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, ProfileSettingsMP.rpx(20))
            .padding(.bottom, ProfileSettingsMP.rpx(28))
            .padding(.horizontal, ProfileSettingsMP.space1 + ProfileSettingsMP.pageX)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                MPAsset.BannerCover.subpackageMemberImagesMer1
                    .resizable()
                    .scaledToFill()
                    .blur(radius: ProfileSettingsMP.profileHeroBlur)
                    .opacity(0.92)
                    .scaleEffect(1.02)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .overlay {
                        LinearGradient(colors: [CheinPaper.ground.opacity(0.3), CheinPaper.ground], startPoint: .top, endPoint: .bottom)
                    }
                    .accessibilityHidden(true)
            }
            .clipped()
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            // mp-mine r3 (17:10 sweep, e4-self-medals): the separator under the head started at the name, under no
            // row content; align it with the card's other separators (row leading edge).
            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
            .listRowSeparator(.hidden)
            .task(id: "\(profile.id)-\(profile.nickname ?? "")") {
                if profile.id == memberID { shareNickname = profile.nickname }
            }
            if profile.id == memberID, reader.identity.accountID == memberID {
                ProfileIdentityShareSection(profile: profile, reader: reader, isCurrent: isCurrent, owner: identityShareOwner)
                    .id(ProfileIdentityShareViewIdentity(profile: profile, reader: reader))
            }
        }
        // Someone else's page: 关注 / 粉丝 only (好友 removed). A missing count paints 0
        // (`followNum == null ? 0`), and the row stays up even at 0/0.
        // Own page keeps 好友 / 关注 / 粉丝, with an em dash when a count was omitted.
        if isOtherProfile(profile) {
        Section {
            let counterLayout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 0))
                                                             : AnyLayout(HStackLayout(spacing: 0))
            counterLayout {
                profileCounter(profile.following ?? 0, id: "following") { Text("member.card.following", tableName: "MemberProfile") }
                // MP .pc-stat-div: 52rpx × 1px --cy-color-text-tertiary.
                if !typeSize.isAccessibilitySize {
                    Rectangle().fill(CYDS.Tone.text3).frame(width: 1, height: ProfileSettingsMP.profileStatDivider).accessibilityHidden(true)
                }
                profileCounter(profile.followers ?? 0, id: "followers") { Text("member.card.fans", tableName: "MemberProfile") }
            }
            // MP .pc-stats sits on the hero (no card), padding --cy-space-3 0.
            .padding(.vertical, ProfileSettingsMP.space3)
            .listRowBackground(Color.clear)
        }
        } else if showsCounters(profile) {
        Section {
            let counterLayout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 0))
                                                             : AnyLayout(HStackLayout(spacing: 0))
            counterLayout {
                profileCounter(profile.friends, id: "friends") { Text("member.card.friends", tableName: "MemberProfile") }
                profileCounter(profile.following, id: "following") { Text("member.card.following", tableName: "MemberProfile") }
                profileCounter(profile.followers, id: "followers") { Text("member.card.fans", tableName: "MemberProfile") }
            }
            // vf 12-11: MP .pc-stats sits on the hero (no card), padding --cy-space-3 0.
            .padding(.vertical, ProfileSettingsMP.space3)
            .listRowBackground(Color.clear)
        }
        }
        // pp8 (MP cy/profile `.pc-actions`, under the identity card and its 关注 / 粉丝 stats): the 关注 primary
        // (处理中… → 已关注; 发消息 was removed, de13d8e3) and the ··· more menu with 分享主页 and 举报.
        if isOtherProfile(profile), memberID > 0 {
            Section {
                // vf 12-11: MP .pc-actions — --cy-space-2 gap, margin --cy-space-1-5 0 --cy-space-2-5; .pc-primary--follow
                // (text-primary fill) / --followed (surface-subtle, check icon), and the square .pc-more.
                HStack(spacing: ProfileSettingsMP.space2) {
                    if let actions, actions.identity.accountID != profile.id {
                        SocialProfileInlineFollowButton(memberID: profile.id, serverFollowed: profile.isFollowed, coordinator: actions,
                                                        onConfirmed: bumpRelationRevision) { title, image in
                            profilePill(title, systemImage: image)
                        }
                        .buttonStyle(.cyPressable)
                        // QA-169: the MP dropped 发消息 for WeChat review only (de13d8e3); the app keeps a DM entry.
                        if showsStartChat, conversationDestination != nil {
                            SocialProfileInlineStartChatButton(memberID: profile.id, coordinator: actions,
                                                               onOpen: { openedConversationID = $0 }) { title, image in
                                HStack(spacing: ProfileSettingsMP.space1) { title }
                                    .profileMPActionPill(.followed)
                                    .opacity(image == nil ? 0.72 : 1)
                            }
                            .buttonStyle(.cyPressable)
                        }
                    } else {
                        Spacer(minLength: 0)
                    }
                    profileMoreMenu(profile)
                }
                .padding(.top, ProfileSettingsMP.rpx(12))
                .padding(.bottom, ProfileSettingsMP.rpx(20))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
        }
        // Mini-program cy/profile tab order: 我的 (orders, projects), 帖文, 成就, 关于.
        // A2-04 / X5 asked for MP underline tabs (2026-07-31); the owner native-iOS ruling (2026-11-24) supersedes it.
        // Still not a menu Picker row.
        Section {
            // Native restyle R2 (spec §3.7): 3-4 nouns switch views, so a system segmented picker.
            Picker(selection: $tab) {
                ForEach(profileTabs) { item in Text(verbatim: item.title).tag(item.id) }
            } label: { Text("social.profileSection") }
                .cyAdaptiveSegmented()
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text("social.profileSection"))
                .accessibilityIdentifier("social.profile.tabs")
                .sensoryFeedback(.selection, trigger: tab)
                .listRowBackground(PlayerPaperRow())
        }
        switch tab {
        case .mine:
            // Mini-program 我的 tab: 我的订单, then 我的项目.
            if let selfOrdersAccess {
                ProfileSelfOrdersEntry(memberID: memberID, social: reader, access: selfOrdersAccess, isCurrent: isCurrent)
            }
            if let selfProjectsAccess {
                ProfileSelfProjectsEntry(memberID: memberID, accountReader: reader, access: selfProjectsAccess, isCurrent: isCurrent,
                    refreshTrigger: pullRefreshToken)
            }
        case .posts:
            // r8 A1-01: own profile only.
            if let actions, actions.identity.accountID == memberID {
                OwnProfileComposerHost(actions: actions, offline: reader.isOfflineExample)
            }
            UGCBlockedFilterContainer(memberID: profile.id, authorName: profile.nickname) {
                ProfileAuthorPostsSection(memberID: memberID, accountReader: reader, squareReader: squareReader,
                    actions: actions, isCurrent: isCurrent, retainedModel: authorPosts, onOpenPost: openAuthorPost)
            } blockedPlaceholder: {
                UGCBlockedNoticeBanner(
                    messageKey: "ugc.safety.blockedBanner.profile",
                    memberID: profile.id,
                    authorName: profile.nickname
                )
            }
            // r8 A2-08 (MP cy/profile loadMyClubPosts): own club posts follow the community posts.
            if let actions, actions.identity.accountID == memberID { OwnProfileClubPostsSection() }
        case .achievements:
            // Points come first under 成就, as in the mini-program.
            if let weeklyPointsAccess {
                ProfileWeeklyPointsEntry(memberID: memberID, accountReader: reader,
                    access: weeklyPointsAccess, isCurrent: isCurrent)
            }
            if let selfObjectCardsAccess {
                ProfileObjectCardsEntry(memberID: memberID, accountReader: reader,
                    access: selfObjectCardsAccess, isCurrent: isCurrent)
            }
            if let selfMedalsReader {
                ProfileSelfMedalsSection(memberID: memberID, accountReader: reader,
                    profileReader: selfMedalsReader, isCurrent: isCurrent, refreshTrigger: pullRefreshToken)
            }
            if let selfGrowthAccess {
                ProfileSelfGrowthEntry(memberID: memberID, accountReader: reader,
                    access: selfGrowthAccess, isCurrent: isCurrent)
            }
            if !isOtherProfile(profile), let memberAttributesService, isCurrent() {
                MemberAttributesSection(service: memberAttributesService)
            }
            if isOtherProfile(profile) {
                // Public 成就: 发布内容 (missing topic or activity paints 0), 获赞 and 粉丝 stay — when omitted.
                Section {
                    let counterLayout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 0))
                                                                     : AnyLayout(HStackLayout(spacing: 0))
                    counterLayout {
                        profileCounter(publicPublishedCount(profile), id: "published") { Text("social.published") }
                        profileCounter(profile.likes, id: "likes") { Text("social.likes") }
                        profileCounter(profile.followers, id: "achievementFans") { Text("social.followers") }
                    }
                }
                .listRowBackground(PlayerPaperRow())
            } else {
            Section("social.achievements") {
                SocialOptionalCount(title: "social.published", count: profile.published)
                SocialOptionalCount(title: "social.likes", count: profile.likes)
                LabeledContent {
                    Text(verbatim: profile.friends.map(String.init) ?? "—")
                        .accessibilityLabel(profile.friends.map { Text(verbatim: String($0)) } ?? Text("topic.countUnknown"))
                } label: {
                    Text("member.card.friends", tableName: "MemberProfile")
                }.accessibilityIdentifier("social.profile.friends")
                SocialOptionalCount(title: "social.followers", count: profile.followers)
                SocialOptionalCount(title: "social.followingCount", count: profile.following)
            }
            .listRowBackground(PlayerPaperRow())
            }
        case .about:
            if let personalToolsAccess {
                ProfilePersonalToolsEntry(memberID: memberID, social: reader,
                    access: personalToolsAccess, isCurrent: isCurrent)
            }
            if let selfCouponAccess {
                ProfileSelfCouponEntry(memberID: memberID, accountReader: reader,
                    access: selfCouponAccess, isCurrent: isCurrent)
            }
            Section("social.introduction") {
                if let introduction = profile.introduction { Text(verbatim: introduction).textSelection(.enabled).fixedSize(horizontal: false, vertical: true) }
                else { Text("social.noIntroduction").foregroundStyle(.secondary) }
                if selfEditContext != nil {
                    Button("profile.selfEdit.open") { selfEditNavigation.open(selfEditContext) }
                        .accessibilityIdentifier("profile.selfEdit.open")
                }
            }
            .listRowBackground(PlayerPaperRow())
            // Someone else's empty 兴趣标签 block is omitted. 还没有兴趣标签 is only the own-page add-interest empty line's stand-in.
            if !isOtherProfile(profile) || !profile.interests.isEmpty {
            Section("social.interests") {
                if profile.interests.isEmpty { Text("social.noInterests").foregroundStyle(.secondary) }
                ForEach(profile.interests) { item in Label { Text(verbatim: item.name) } icon: { Image(systemName: "tag") } }
            }
            .listRowBackground(PlayerPaperRow())
            }
            // joinDate is computed in cy-profile js and is not painted in the wxml. Own page keeps the row.
            if !isOtherProfile(profile), let joinDate = profile.joinDate {
                Section {
                    LabeledContent("profile.about.joinDate") { Text(verbatim: LocaleDisplay.civil(joinDate, locale: locale)).monospacedDigit() }
                        .accessibilityIdentifier("profile.about.joinDate")
                }
                .listRowBackground(PlayerPaperRow())
            }
            portfolioSection(profile)
            if localCoverOwner?.accountID == memberID {
                ProfileLocalCoverSection(owner: localCoverOwner, reader: reader, isCurrent: isCurrent)
            }
        }

    }
    @ViewBuilder private func portfolioSection(_ profile: SocialPublicProfile) -> some View {
        if !profile.workImages.isEmpty {
            Section("social.portfolio") {
                // A2-07: MP 探索作品 tap previews full screen (cyp wxml:516-520).
                ForEach(Array(profile.workImages.enumerated()), id: \.offset) { index, source in
                    Button { workImagePreview = SocialProfileImagePreview(index: index, sources: profile.workImages) } label: {
                        SquareImage(source: source)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("social.portfolio.preview"))
                    .accessibilityValue(Text("a11y.value.ofTotal \(index + 1) \(profile.workImages.count)"))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("social.portfolio.image.\(index)")
                }
            }
        }
    }
    /// MP `openMoreMenu` (tier 4 anchored menu): 分享主页 (visitor share 「<昵称> 的城市主页」, userinfo.js:70-77) and
    /// 举报 (`onReportMember`, MEMBER report sheet). 屏蔽 stays off until its write exists (CU-M-43).
    @ViewBuilder private func profileMoreMenu(_ profile: SocialPublicProfile) -> some View {
        Menu {
            if let shareURL = PublicContentShareLink.playerProfile(memberID: memberID) {
                // getSharePayload: `(userInfo.nickname || '探索者') + ' 的城市主页'`.
                let rawName = (shareNickname ?? profile.nickname ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let name = rawName.isEmpty ? appLocalized("growth.explorer", locale: locale) : rawName
                let title = String(format: appLocalized("social.profile.shareTitle %@", locale: locale), name)
                ShareLink(item: shareURL, subject: Text(verbatim: title), message: Text(verbatim: title)) {
                    Label("social.profile.share", systemImage: "square.and.arrow.up")
                }
                .accessibilityIdentifier("social.profile.share")
            }
            Button {
                reportTarget = UGCReportPresentationTarget(
                    target: .member(memberID: memberID),
                    subjectTitle: shareNickname ?? profile.nickname
                )
            } label: {
                Label { Text("ugc.safety.action.report", tableName: "UGCSafety") } icon: { Image(systemName: "exclamationmark.bubble") }
            }
            .accessibilityIdentifier("social.profile.safetyMenu")
            if let profileSafety, isOtherProfile(profile), profileSafety.canActOnAuthor(memberID: profile.id) {
                let _ = profileBlockRevision
                if profileSafety.isBlocked(memberID: profile.id, authorName: profile.nickname) {
                    Button {
                        Task { await setProfileBlocked(false, profile: profile) }
                    } label: {
                        Label { Text("ugc.safety.action.unblock", tableName: "UGCSafety") } icon: { Image(systemName: "hand.raised.slash") }
                    }
                    .accessibilityIdentifier("social.profile.unblock")
                } else {
                    Button(role: .destructive) {
                        confirmProfileBlock = true
                    } label: {
                        Label { Text("ugc.safety.action.block", tableName: "UGCSafety") } icon: { Image(systemName: "hand.raised") }
                    }
                    .accessibilityIdentifier("social.profile.block")
                }
            }
        } label: {
            // MP .pc-more: a --cy-btn-h square, --cy-radius-lg, rgba(255,255,255,.8) on #000, cy-icon more 32rpx.
            Image(systemName: "ellipsis")
                .profileMPActionPill(.light, square: true)
        }
        .confirmationDialog(
            String(localized: LocalizedStringResource("ugc.safety.block.confirmTitle", table: "UGCSafety", locale: locale)),
            isPresented: $confirmProfileBlock,
            titleVisibility: .visible
        ) {
            Button(String(localized: LocalizedStringResource("ugc.safety.block.confirmButton", table: "UGCSafety", locale: locale)), role: .destructive) {
                Task { await setProfileBlocked(true, profile: profile) }
            }
            Button(String(localized: LocalizedStringResource("ugc.safety.block.cancel", table: "UGCSafety", locale: locale)), role: .cancel) {}
        } message: {
            Text(String(localized: LocalizedStringResource("ugc.safety.block.confirmMessage", table: "UGCSafety", locale: locale)))
        }
        .alert(String(localized: LocalizedStringResource("ugc.safety.sheet.title", table: "UGCSafety", locale: locale)),
               isPresented: $profileBlockFailed) {
            Button(String(localized: LocalizedStringResource("ugc.safety.block.cancel", table: "UGCSafety", locale: locale)), role: .cancel) {}
        } message: {
            Text(String(localized: LocalizedStringResource("ugc.safety.error.submitFailed", table: "UGCSafety", locale: locale)))
        }
        .buttonStyle(.cyPressable)
        .accessibilityLabel(Text("pp8.userinfo.more"))
        .accessibilityIdentifier("social.profile.more")
    }
    /// The server write first; the menu flips only after it is confirmed (a failure says so).
    private func setProfileBlocked(_ blocked: Bool, profile: SocialPublicProfile) async {
        guard let profileSafety else { return }
        do {
            if blocked {
                try await profileSafety.blockUser(memberID: profile.id, authorName: profile.nickname)
            } else {
                try await profileSafety.unblockUser(memberID: profile.id, authorName: profile.nickname)
            }
            profileBlockRevision += 1
        } catch {
            profileBlockFailed = true
        }
    }
    private func isOtherProfile(_ profile: SocialPublicProfile) -> Bool {
        reader.identity.accountID != profile.id
    }
    private var showsOtherMemberTitle: Bool {
        memberID > 0 && reader.identity.accountID != memberID
    }
    /// roleBadge: club → CLUB, official → 官方. Player paints nothing. Merchant on the player head is cleared.
    private func publicRoleBadge(_ role: String?) -> String? {
        switch role {
        case "club": return "CLUB"
        case "official": return appLocalized("social.profile.roleBadge.official", locale: locale)
        default: return nil
        }
    }
    /// `(topicNum || 0) + (activityNum || 0)`. Overflow cannot be painted as that sum, so it stays unknown.
    private func publicPublishedCount(_ profile: SocialPublicProfile) -> Int? {
        let topics = profile.topics ?? 0
        let activities = profile.activities ?? 0
        let sum = topics.addingReportingOverflow(activities)
        return sum.overflow ? nil : sum.partialValue
    }
    /// Pull to refresh (MP pull-down): 帖文 reloads the retained author feed; 我的项目 and 成就 medals reload on the bumped token.
    private func refreshPage() async {
        pullRefreshToken &+= 1
        guard tab == .posts, !authorPosts.isBusy else { return }
        await authorPosts.refresh(memberID: memberID, accountReader: reader, squareReader: squareReader, isCurrent: isCurrent)
    }
    /// Label for the bordered 关注 button.
    /// MP `.pc-primary` 关注 pill: 关注 (no icon, text-primary fill), 已关注 (check icon, surface-subtle fill),
    /// 处理中… (follow fill at .72 opacity, `.pc-primary--pending`).
    @ViewBuilder private func profilePill(_ title: Text, systemImage: String?) -> some View {
        let followed = systemImage == "checkmark"
        HStack(spacing: ProfileSettingsMP.space1) {
            if followed { Image(systemName: "checkmark").accessibilityHidden(true) }
            title
        }
        .profileMPActionPill(followed ? .followed : .follow)
        .opacity(systemImage == nil ? 0.72 : 1)
    }
    /// Hidden while all three counters are unknown, and on one's own page while all three are a known 0 (MP 1121 N5).
    private func showsCounters(_ profile: SocialPublicProfile) -> Bool {
        let values = [profile.friends, profile.following, profile.followers]
        if values.allSatisfy({ $0 == nil }) { return false }
        let isSelf = reader.identity.accountID == profile.id
        return !(isSelf && values.allSatisfy({ $0 == 0 }))
    }

    private func profileCounter(_ value: Int?, id: String, label: () -> Text) -> some View {
        VStack(spacing: 2) {
            // A2-09: MP pc-stat-n is 18 bold (pages/userinfo/userinfo.wxss). r11 N-30: system `.headline`, not a CY text style.
            Text(verbatim: value.map(String.init) ?? "—").font(.headline).monospacedDigit()
            // MP .pc-stat-l: --cy-type-caption --cy-color-text-primary.
            label().cyText(.caption).foregroundStyle(CYDS.Tone.text).cyWrapText(alignment: .center)
        }
        .frame(maxWidth: .infinity, minHeight: 56)
        // a11y-dt r3: VoiceOver reads the name before the number ("Friends, 12"), like `LabeledContent`.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label())
        // a11y-dt r3: an unknown count is spoken "Unknown" / "未知", not "dash".
        .accessibilityValue(value.map { Text(verbatim: String($0)) } ?? Text("topic.countUnknown"))
        .accessibilityIdentifier("social.profile.counter.\(id)")
    }
    private var authorPostsContext: ProfileAuthorPostsContext {
        .init(memberID: memberID, accountReader: reader, squareReader: squareReader)
    }
    private func openAuthorPost(_ post: SquarePost) {
        let context = authorPostsContext
        guard authorPostTicket == nil, authorPosts.canOpen(post, context: context, isCurrent: isCurrent()) else { return }
        authorPostTicket = .init(postID: post.id, contentGeneration: post.generation, context: context)
        authorPosts.suspend()
    }
    private var authorPostBinding: Binding<Bool> {
        let id = authorPostTicket?.id
        return Binding(get: { authorPostTicket != nil }, set: { shown in
            guard !shown, let id, authorPostTicket?.id == id else { return }
            authorPostTicket = nil
        })
    }

}


struct ProfileAuthorPostTicket: Identifiable {
    let id = UUID()
    let postID: Int
    let contentGeneration: SquareContentGeneration
    let context: ProfileAuthorPostsContext
}

/// Optional self-profile metadata entry. Captured scopes never authorize coupon codes.
@MainActor struct ProfileSelfCouponAccess {
    let reader: ProfileOwnedCouponReader
    let owner: SocialAccountIdentity
    let scope: UUID
    init(reader: ProfileOwnedCouponReader, owner: SocialAccountIdentity) {
        self.reader = reader; self.owner = owner; scope = reader.scope
    }
}

struct ProfileSelfCouponContext: Hashable {
    let memberID: Int
    let viewer: SocialAccountIdentity
    let viewerRevision: UInt64
    let accountReaderID: ObjectIdentifier
    let couponReaderID: ObjectIdentifier
    let couponScope: UUID
    @MainActor static func capture(memberID: Int, accountReader: any SocialAccountReading,
        access: ProfileSelfCouponAccess, isCurrent: Bool) -> Self? {
        guard isCurrent, memberID > 0, access.owner.accountID == memberID,
              accountReader.identity == access.owner, accountReader.isConfigured,
              ["player", "club"].contains(access.owner.role ?? ""),
              access.reader.isAuthenticated, access.reader.isConfigured,
              access.reader.scope == access.scope else { return nil }
        return .init(memberID: memberID, viewer: access.owner,
            viewerRevision: accountReader.presentationRevision,
            accountReaderID: ObjectIdentifier(accountReader),
            couponReaderID: ObjectIdentifier(access.reader), couponScope: access.scope)
    }
}

@MainActor final class ProfileSelfCouponScopedReader: AccountCollectionReading {
    // Keep the underlying scope so the existing operation lifetime remains valid.
    let scope: UUID
    private let expected: ProfileSelfCouponContext
    private let accountReader: any SocialAccountReading
    private let access: ProfileSelfCouponAccess
    private let current: @MainActor () -> Bool
    init(context: ProfileSelfCouponContext, accountReader: any SocialAccountReading,
         access: ProfileSelfCouponAccess, isCurrent: @escaping @MainActor () -> Bool) {
        expected = context; scope = context.couponScope
        self.accountReader = accountReader; self.access = access; current = isCurrent
    }
    var associationIsCurrent: Bool {
        ProfileSelfCouponContext.capture(memberID: expected.memberID, accountReader: accountReader,
            access: access, isCurrent: current()) == expected
    }
    var isAuthenticated: Bool { associationIsCurrent && access.reader.isAuthenticated }
    var isConfigured: Bool { associationIsCurrent && access.reader.isConfigured }
    var isOfflineExample: Bool { false }
    func favoriteTopics(pageNumber: Int, pageSize: Int) async throws -> TopicPage { throw APIError.notConfigured }
    func favoritePosts(pageNumber: Int, pageSize: Int) async throws -> AccountCollectionPostPage { throw APIError.notConfigured }
    func ownedCoupons(keyword: String?) async throws -> [AccountCollectionCoupon] {
        try await read { try await self.access.reader.ownedCoupons(keyword: keyword, associationIsCurrent: { self.associationIsCurrent }) }
    }
    func ownedCoupon(id: Int) async throws -> AccountCollectionCoupon {
        try await read { try await self.access.reader.ownedCoupon(id: id, associationIsCurrent: { self.associationIsCurrent }) }
    }
    func ownedCoupons(keyword: String?, lifetime: OwnedCouponReadLifetime) async throws -> [AccountCollectionCoupon] {
        try await read { try await self.access.reader.ownedCoupons(keyword: keyword, lifetime: lifetime, associationIsCurrent: { self.associationIsCurrent }) }
    }
    func ownedCoupon(id: Int, lifetime: OwnedCouponReadLifetime) async throws -> AccountCollectionCoupon {
        try await read { try await self.access.reader.ownedCoupon(id: id, lifetime: lifetime, associationIsCurrent: { self.associationIsCurrent }) }
    }
    private func read<T>(_ operation: () async throws -> T) async throws -> T {
        try Task.checkCancellation()
        guard associationIsCurrent else { throw CancellationError() }
        do {
            let value = try await operation()
            try Task.checkCancellation()
            guard associationIsCurrent else { throw CancellationError() }
            return value
        } catch {
            guard !Task.isCancelled, associationIsCurrent else { throw CancellationError() }
            throw error
        }
    }
}

@MainActor private struct ProfileSelfCouponEntry: View {
    let memberID: Int
    let accountReader: any SocialAccountReading
    let access: ProfileSelfCouponAccess
    let isCurrent: @MainActor () -> Bool
    var body: some View {
        if let context = ProfileSelfCouponContext.capture(memberID: memberID,
            accountReader: accountReader, access: access, isCurrent: isCurrent()) {
            Section {
                NavigationLink {
                    ProfileSelfCouponDestination(context: context, accountReader: accountReader,
                        access: access, isCurrent: isCurrent).id(context)
                } label: { Label("accountCollection.coupons.title", systemImage: "ticket") }
                    .accessibilityIdentifier("profile.selfCoupons")
            }.id(context)
        }
    }
}

@MainActor private struct ProfileSelfCouponDestination: View {
    @EnvironmentObject private var session: AppSession
    @State private var reader: ProfileSelfCouponScopedReader
    init(context: ProfileSelfCouponContext, accountReader: any SocialAccountReading,
         access: ProfileSelfCouponAccess, isCurrent: @escaping @MainActor () -> Bool) {
        _reader = State(initialValue: .init(context: context, accountReader: accountReader,
            access: access, isCurrent: isCurrent))
    }
    var body: some View {
        Group {
            if reader.associationIsCurrent { AccountCollectionCouponsView(reader: reader) }
            else { Text("social.changed") }
        }
        .environment(\.couponCodeFactory, nil)
        .id(session.profileOwnedCouponReader.scope)
    }
}

/// Round avatar for the public profile head; the MP default avatar when there is no https image.
@MainActor private struct ProfilePublicAvatar: View {
    let source: String?
    let name: String?
    var isSelf: Bool = false
    /// vf 12-11: MP .pc-avatar-ring 132rpx with 4rpx padding — another member's ring is the .pc-player gradient
    /// (135deg, --cy-color-text-primary → --cy-color-border-strong), one's own the solid hex 7A5CFF; the photo has a
    /// 3rpx --cy-color-bg-page border; the green .pc-avatar-dot (22rpx) sits 6rpx in from the bottom-right.
    var body: some View {
        let inner = ProfileSettingsMP.profileAvatarRing - 2 * ProfileSettingsMP.profileAvatarRingPad
        Group {
            if let url = MemberIdentityCardSection.remoteAvatarURL(source) {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() } else { placeholder }
                }
            } else { placeholder }
        }
        .frame(width: inner, height: inner).clipShape(Circle())
        .overlay(Circle().strokeBorder(CYDS.Tone.bg, lineWidth: ProfileSettingsMP.profileAvatarBorder))
        .padding(ProfileSettingsMP.profileAvatarRingPad)
        .background {
            if isSelf {
                Circle().fill(ProfileSettingsMP.profileSelfRing)
            } else {
                Circle().fill(LinearGradient(colors: [CYDS.Tone.text, Color.white.opacity(0.16)], startPoint: .topLeading, endPoint: .bottomTrailing))
            }
        }
        .overlay(alignment: .bottomTrailing) {
            Circle()
                .fill(CYDS.Tone.success)
                .frame(width: ProfileSettingsMP.profileAvatarDot, height: ProfileSettingsMP.profileAvatarDot)
                .overlay(Circle().strokeBorder(CYDS.Tone.bg, lineWidth: ProfileSettingsMP.rpx(4)))
                .padding(ProfileSettingsMP.rpx(6))
        }
        .accessibilityHidden(true)
    }
    /// MP cy-profile: a player without an avatar shows `/images/d_profile.png` (`MPAsset.AvatarDefault.dProfile`).
    private var placeholder: some View {
        ZStack {
            Circle().fill(.tint.opacity(0.15))
            MPAsset.AvatarDefault.dProfile.resizable().scaledToFill()
        }
    }
}


/// A2-03: MP `cy-profile` 关注 (cyp wxml:97-106, js:1775-1800). One tap prepares and confirms the reviewed
/// `.toggleFollow` command in place: the label reads 处理中… while it runs, flips to 已关注 / 关注 on an
/// acknowledged receipt (success haptic), and shows the write failure inline otherwise. No editor page.
@MainActor struct SocialProfileInlineFollowButton<Label: View>: View {
    let memberID: Int
    let serverFollowed: Bool?
    let coordinator: SocialActionCoordinator
    /// 1128 gap #10: called once the server confirmed the new relation (receipt + profile re-read).
    var onConfirmed: @MainActor () -> Void = {}
    @ViewBuilder let label: (Text, String?) -> Label
    @State private var ownerID = UUID()
    @State private var busy = false
    @State private var override: Bool?
    @State private var failed = false
    @State private var succeeded = 0
    @State private var outcomeToast: LocalizedStringKey?
    private var followed: Bool? { override ?? serverFollowed }
    var body: some View {
        VStack(spacing: CYSpacing.xxs) {
            Button { Task { await toggle() } } label: {
                if busy { label(Text("social.follow.pending"), nil) }
                else if followed == true { label(Text("social.following"), "checkmark") }
                else { label(Text("social.editor.follow"), "plus") }
            }
            // A missing isFollow paints 关注 and can be tapped (`isFollow == 1` is the only followed state).
            .disabled(busy || coordinator.identity.accountID == nil)
            .accessibilityValue(busy ? Text("social.follow.pending") : Text(verbatim: ""))
            .accessibilityHint(followed == true ? Text("social.editor.unfollow") : Text(verbatim: ""))
            .accessibilityIdentifier("social.profile.follow")
            if failed {
                // toggleFollow failure toast fallback is 操作失败 (server msg when present; this path has no msg).
                Text("i18nR3.actionFailed").font(.footnote).foregroundStyle(CYColor.dangerText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("social.profile.follow.failed")
            }
        }
        .cyToast(message: $outcomeToast, tone: .success)
        .sensoryFeedback(.success, trigger: succeeded)
        .onChange(of: serverFollowed) { _, _ in override = nil }
        .onDisappear {
            coordinator.leaveScreen(target: .member(memberID), expectedIdentity: coordinator.identity, ownerID: ownerID)
        }
    }
    private func toggle() async {
        guard !busy else { return }
        let identity = coordinator.identity
        busy = true; failed = false
        defer { busy = false }
        do {
            let review = try await coordinator.prepare(.toggleFollow, target: .member(memberID), ownerID: ownerID, expectedIdentity: identity)
            guard !Task.isCancelled, coordinator.identity == identity else { coordinator.cancel(review); return }
            await coordinator.confirm(review)
            if case .acknowledged(let receipt) = coordinator.state(target: .member(memberID)) {
                let next = receipt.followed ?? !(review.snapshot.profile?.isFollowed ?? false)
                override = next
                outcomeToast = next ? "social.publicProfile.followed" : "social.publicProfile.unfollowed"
                succeeded += 1
                onConfirmed()
            } else {
                failed = true
            }
        } catch {
            if coordinator.identity == identity { failed = true }
        }
    }
}


/// A2-03 (发消息): host-provided IM conversation screen for a `conversationId` (`MessagingHistoryView` in the app).
/// Nil (fixtures, hosts without IM) keeps the reviewed `.startChat` editor.
private struct SocialConversationDestinationKey: EnvironmentKey {
    static let defaultValue: (@MainActor (Int) -> AnyView)? = nil
}
extension EnvironmentValues {
    var socialConversationDestination: (@MainActor (Int) -> AnyView)? {
        get { self[SocialConversationDestinationKey.self] }
        set { self[SocialConversationDestinationKey.self] = newValue }
    }
}

/// A2-03: MP `cy-profile` 发消息. One tap sends `ProfileIMStartContract` (`target_member_id` form body)
/// when the signed-in root installed `profileIMStartWire`, then hands `conversationId` to `onOpen`.
/// Hosts without that wire keep the reviewed coordinator path.
@MainActor struct SocialProfileInlineStartChatButton<Label: View>: View {
    let memberID: Int
    let coordinator: SocialActionCoordinator
    let onOpen: (Int) -> Void
    @ViewBuilder let label: (Text, String?) -> Label
    @Environment(\.profileIMStartWire) private var profileIMStartWire
    @State private var ownerID = UUID()
    @State private var busy = false
    @State private var failed = false
    var body: some View {
        VStack(spacing: CYSpacing.xxs) {
            Button { Task { await start() } } label: {
                if busy { label(Text("social.follow.pending"), nil) }
                else { label(Text("social.editor.startChat"), "message") }
            }
            .disabled(busy || coordinator.identity.accountID == nil)
            .accessibilityValue(busy ? Text("social.follow.pending") : Text(verbatim: ""))
            .accessibilityIdentifier("social.profile.startChat")
            if failed {
                Text("social.startChat.failed").font(.footnote).foregroundStyle(CYColor.dangerText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("social.profile.startChat.failed")
            }
        }
        .onDisappear {
            coordinator.leaveScreen(target: .member(memberID), expectedIdentity: coordinator.identity, ownerID: ownerID)
        }
    }
    private func start() async {
        guard !busy else { return }
        let identity = coordinator.identity
        busy = true; failed = false
        defer { busy = false }
        if let wire = profileIMStartWire {
            await startWithContract(wire, identity: identity)
            return
        }
        do {
            let review = try await coordinator.prepare(.startChat, target: .member(memberID), ownerID: ownerID, expectedIdentity: identity)
            guard !Task.isCancelled, coordinator.identity == identity else { coordinator.cancel(review); return }
            await coordinator.confirm(review)
            if case .acknowledged(let receipt) = coordinator.state(target: .member(memberID)), let id = receipt.conversationID, id > 0,
               coordinator.identity == identity {
                onOpen(id)
            } else {
                failed = true
            }
        } catch {
            if coordinator.identity == identity { failed = true }
        }
    }

    /// Profile form contract: `content-type: application/x-www-form-urlencoded;`, field `target_member_id`.
    private func startWithContract(_ wire: ProfileIMStartWire, identity: SocialAccountIdentity) async {
        do {
            guard let base = wire.baseURL(), let token = wire.token() else { failed = true; return }
            let request = try ProfileIMStartContract.request(baseURL: base, targetMemberID: String(memberID), token: token)
            let (data, status) = try await wire.send(request)
            guard !Task.isCancelled, coordinator.identity == identity else { return }
            guard (200..<300).contains(status) else { failed = true; return }
            let id = try ProfileIMStartContract.conversationID(in: data)
            guard coordinator.identity == identity, id > 0 else { failed = true; return }
            onOpen(id)
        } catch {
            if coordinator.identity == identity { failed = true }
        }
    }
}

/// Signed-in root supplies the base URL, token, and the existing app transport.
/// The button builds the body with `ProfileIMStartContract` and does not use `SocialActionRequestBuilder`.
struct ProfileIMStartWire {
    var baseURL: @MainActor () -> URL?
    var token: @MainActor () -> String?
    var send: @MainActor (URLRequest) async throws -> (Data, Int)
}

private struct ProfileIMStartWireKey: EnvironmentKey {
    static let defaultValue: ProfileIMStartWire? = nil
}

extension EnvironmentValues {
    var profileIMStartWire: ProfileIMStartWire? {
        get { self[ProfileIMStartWireKey.self] }
        set { self[ProfileIMStartWireKey.self] = newValue }
    }
}

struct SocialProfileImagePreview: Identifiable {
    let index: Int
    let sources: [String]
    var id: Int { index }
}

/// A2-07: full-screen 探索作品 pager (MP wx.previewImage). Black stage, swipe between images, close in the toolbar.
@MainActor struct SocialProfileImagePreviewPager: View {
    let preview: SocialProfileImagePreview
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var selection = 0
    var body: some View {
        NavigationStack {
            TabView(selection: $selection) {
                ForEach(Array(preview.sources.enumerated()), id: \.offset) { index, source in
                    SquareImage(source: source)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        // a11y-dt r3: the "2/5" title reads "slash"; each page is "Image 2 of 5" instead.
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: positionText(index)))
                        .accessibilityAddTraits(.isImage)
                        .tag(index)
                }
            }
            .onChange(of: selection) { (_: Int, position: Int) in announcePosition(position) }
            .tabViewStyle(.page(indexDisplayMode: preview.sources.count > 1 ? .automatic : .never))
            .background(Color.black.ignoresSafeArea())
            .navigationTitle(Text(verbatim: "\(selection + 1)/\(preview.sources.count)"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.close") { dismiss() }.accessibilityIdentifier("social.portfolio.preview.close")
                }
            }
        }
        .onAppear { selection = preview.index }
        .accessibilityIdentifier("social.portfolio.preview")
        .cyDarkOnlyScreen()
    }
    private func positionText(_ index: Int) -> String {
        let position: Int = index + 1
        let total: Int = preview.sources.count
        return appLocalized("a11y.label.imagePosition \(position) \(total)", locale: locale)
    }
    /// A swipe moves the page silently for VoiceOver; say the new position once.
    private func announcePosition(_ position: Int) {
        AccessibilityNotification.Announcement(positionText(position)).post()
    }
}
