import CheinRoute
import SwiftUI

@MainActor
struct ClubDetailView<Reader: ClubReading & ObservableObject>: View {
    let id: Int
    @ObservedObject var reader: Reader
    var onSignIn: (() -> Void)? = nil
    var actionCoordinator: ClubActionCoordinator? = nil
    var management:ClubManagementContext? = nil
    var community: ClubCommunityContext? = nil
    /// Dedicated read approval is never inferred from membership or governance.
    var publicRoster: ClubPublicRosterReader? = nil
    /// Deep-link intent (`tab=manage`); honored only after the detail read confirms access.
    var requestedTab: ClubDetailTab? = nil
    /// CLB-detail-31: MP `postId` deep link; lands on 帖文 and scrolls the feed to that post.
    var focusPostID: Int? = nil
    /// CLB-G02: MP `scan=1` lands on 管理 and starts 扫码核销 once.
    var autoScan = false
    @State private var selectedTab: ClubDetailTab? = nil
    /// Set only when the viewer picks a tab. A `tab=manage` link stays on `landingTab` until then.
    @State private var viewerChoseTab = false
    @State private var workbenchScanRequest = false
    /// Nil until topic-manage-stats and the calendar snapshot have been read. Never a stand-in zero.
    @State private var workbenchCheckins: Int?
    @State private var workbenchSessions: Int?
    @State private var manageGrant: ClubDetailManageGrant? = nil
    @State private var actionDetail: ClubRecord? = nil
    @State private var actionIdentity: ClubReadIdentity? = nil
    @State private var managementNeedsRefresh = false
    /// Figma 223:3698: 成员 opens as a sheet over the club page (medium / large), not a pushed page.
    @State private var showsMembers = false
    @State private var managementRevision: UInt64 = 0
    @State private var detailGeneration: UInt64 = 0
    @State private var reportingClub = false
    /// r4 workbench (`170:1744`): 待审批 / 去审批 push 入会申请 from the 管理 tab's head.
    @State private var showsApprovals = false
    /// Owner-stage Now card. Nil keeps the approvals headline.
    @State private var ownerStage: ClubOwnerStageResolution?
    @State private var consumedAutoScan = false
    @State private var heroScrolledAway = false
    @State private var loadedClubName: String?
    @State private var openedTopicID: Int?
    /// fix-r8-club: reads and routes for the mounted ClubGap* views (CLB-detail-09, G04, G06, G08, G19).
    @StateObject private var r8Mounts = ClubDetailR8MountModel()
    @StateObject private var r8Leaderboard = ClubInlineLeaderboardModel()
    @State private var r8Route: ClubDetailR8Route?
    /// V14 hub quick-action destination (活动日历 / 公开活动 / 频道数据).
    @State private var hubDestination: ClubDetailHubDestination?
    /// CLB-r7-A-06 (MP js:2488): access/me delegatedRoleCount, shown as 「N 已委派」 beside 角色与权限.
    @State private var delegatedRoleCount = 0
    @State private var showsSettings = false
    /// QA-185: the page a 俱乐部设置 row chose; pushed only after the sheet has dismissed, never behind it.
    @State private var settingsNext: ClubDetailR8Route?
    @State private var groupCodeToast: LocalizedStringKey?
    /// CLB-r9-detail-01: the member whose public profile the avatar strip opened.
    @State private var stripProfileMemberID: Int?
    @Environment(\.clubBadgeHostFactory) private var badgeHost
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @QuestifyReduceMotion private var reduceMotion
    /// verify-r1 1.3: no 俱乐部详情 over the hero; the club's name appears inline once the hero has scrolled away.
    /// CLB-detail-27 (MP detail wxml:1-2, js:784-787): a merchant account sees the club on the merchant light page.
    private var viewerDomain: ThemeDomain {
        (reader as? AppSession)?.account?.effectiveRole == "merchant" ? .merchant : .player
    }
    /// Facts the lead-progress reads already fetch. Admins resolve immediately. A failed read leaves the approvals card.
    private func loadOwnerStage(club: ClubRecord, manage: Bool) async {
        guard manage, club.canGovern, !Task.isCancelled else { ownerStage = nil; return }
        if !club.isOwner {
            ownerStage = ClubOwnerStageMachine.resolve(.init(isOwner: false, canGovern: true, clubID: club.id, topicState: "ready"))
            return
        }
        guard let session = reader as? AppSession, let governance = management?.governance else { ownerStage = nil; return }
        let context = ClubLeadProgressContext(club: club, clubReader: reader, reader: session.cooperationFlowReader,
                                              access: governance.access, projects: session.creatorContentReader)
        guard context.canRead else { ownerStage = nil; return }
        let current = { !Task.isCancelled }
        do {
            let fresh = try await reader.clubDetail(id: club.id, isCurrent: current)
            guard current(), fresh.id == club.id, fresh.isOwner else { return }
            let topics = try await governance.access.read(.topics, scope: .init(clubID: club.id), options: [:]) {
                guard current() else { throw CancellationError() }
            }
            guard current() else { return }
            let invitations = try await session.cooperationFlowReader.read(.invitations, isCurrent: current)
            guard current() else { return }
            let page = try await session.creatorContentReader.projects(query: .init(type: "all", state: "all", ownerType: "club"))
            guard current() else { return }
            ownerStage = ClubOwnerStageNow.resolve(club: fresh, topics: topics, invitations: invitations, projects: page)
        } catch {
            guard current() else { return }
            ownerStage = nil
        }
    }
    /// A viewer pick is kept after the access read. Deep links use `landingTab` until this runs.
    private func pickTab(_ next: ClubDetailTab, policy: ClubDetailTabPolicy, from current: ClubDetailTab) {
        viewerChoseTab = true
        selectedTab = policy.select(next, from: current)
    }
    /// CLB-detail-20 / CLB-r7-A-01: MP `club.isOwner || canManageActivities` (access/me `club:activity:manage`).
    private func canManageActivities(_ club: ClubRecord) -> Bool {
        club.isOwner || manageGrant?.permissions.contains("club:activity:manage") == true
    }
    private var navigationTitleText: String {
        guard let loadedClubName else { return appLocalized("club.detail", locale: locale) }
        return heroScrolledAway ? loadedClubName : ""
    }
    var body: some View {
        ClubReadScreen(reader: reader, accessibilityPrefix: "club.detail", refreshRevision: managementRevision, showsToolbarRefresh: false, usesClubPageStates: true, onSignIn: onSignIn,
                       load: {
                           detailGeneration &+= 1
                           let revision = detailGeneration, identity = reader.clubIdentity
                           let detail = try await reader.clubDetail(id: id)
                           // Neither an older refresh nor a pre-mutation read can
                           // replace a newer refresh or action readback.
                           guard !Task.isCancelled, revision == detailGeneration, identity == reader.clubIdentity else { throw CancellationError() }
                           // Clear on every accepted read, even if its value equals the
                           // older pre-action snapshot (for example after removal).
                           actionDetail = nil; actionIdentity = nil
                           return detail
                       }) { loadedClub in
            let club = actionIdentity == reader.clubIdentity && actionDetail?.id == id ? (actionDetail ?? loadedClub) : loadedClub
            let facts = detailFacts(club)
            let tabs = ClubDetailTabPolicy(club: club, grant: manageGrant)
            let requested = focusPostID != nil ? ClubDetailTab.posts : requestedTab
            let tab = tabs.landingTab(requested: requested, picked: selectedTab, viewerChose: viewerChoseTab)
            // CLB-detail-14 (MP detail wxml:96-158): 帖文 is the feed itself, inline under the header and tab bar.
            ZStack {
                if tab == .posts, let community {
                    postsFeed(club: club, tabs: tabs, tab: tab, facts: facts, community: community)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else {
                    ScrollView {
                        VStack(spacing: CYDS.Space.x4) {
                            scrollPageHeader(club: club, tabs: tabs, tab: tab, facts: facts)
                            scrollTabContent(club: club, tabs: tabs, tab: tab, facts: facts)
                        }
                        .padding(.bottom, CYDS.Space.x8)
                    }
                    .scrollIndicators(.hidden)
                    .socialLiquidCanvas()
                    .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: tab)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
            }
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: tab)
            .safeAreaInset(edge: .bottom) { floatingJoin(club: club, tab: tab) }
            .cyHaptic(.selection, trigger: tab)
            .cyTracksHeroScroll($heroScrolledAway)
            .onChange(of: club.name, initial: true) { _, name in loadedClubName = name }
            .task(id: "\(club.id)|\(tab.rawValue)|\(club.isOwner)|\(club.canGovern)|\(reader.clubIdentity.accountID ?? 0)") {
                await loadOwnerStage(club: club, manage: tab == .manage)
            }
            // CLB-detail-32 (owner native-iOS rule 11-24): the system bar and system back stay visible; the club's
            // name appears inline once the hero has scrolled away.
            .cyPushedChrome(domain: viewerDomain)
            .navigationDestination(isPresented: $showsApprovals) {
                if let management {
                    ClubManagementView(clubID: id, identity: reader.clubIdentity, access: management.access, coordinator: management.coordinator,
                                       viewerRevision: management.viewerRevision, onMembershipChanged: { managementNeedsRefresh = true })
                }
            }
            .toolbar {
                // pp2 (MP wxml:10, 53-57, owner 10-22): share is not in the bar; it sits at the right end of the club-name
                // row in the header (ClubDetailHeader). Only the settings gear stays in the bar.
                // CLB-G06 (MP wxml:11-14, 690): the settings gear for `club.isOwner || canUseManageTab`; the sheet
                // filters its rows by the same permissions as the MP (owner-only governance rows).
                if club.isOwner || ClubDetailTabPolicy(club: club, grant: manageGrant).canUseManageTab, management?.operations != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showsSettings = true } label: { Image(systemName: "gearshape") }
                            .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                            .accessibilityLabel(Text("clubR8.settings.open"))
                            .accessibilityIdentifier("club.detail.settings")
                    }
                }
            }
            .cySheet(isPresented: $showsSettings, onDismiss: {
                guard let next = settingsNext else { return }
                settingsNext = nil
                r8Route = next
            }) {
                // CLB-G19: 改为转让主理人 beside 解散 in 危险操作 (owner only, as in the MP).
                ClubGapSettingsSheet(clubName: club.name, canGovern: club.isOwner,
                                     onEditClub: { openFromSettings(.workspace) },
                                     onTransferOwner: { if management?.governance != nil { openFromSettings(.transferOwner) } },
                                     onDissolveClub: { openFromSettings(.workspace) })
                    // MP wxml:697-797 row gates: 查看客户 / 报名名册 owner or admin; 活动运营 owner or club:activity:manage;
                    // 角色与权限 owner or club:role:manage.
                    .clubTools(customers: settingsRoute(.customers, allowed: club.isOwner || club.viewerIsAdmin),
                               enroll: settingsRoute(.enroll, allowed: club.isOwner || club.viewerIsAdmin),
                               eventOps: settingsRoute(.eventOps, allowed: canManageActivities(club)),
                               roles: settingsRoute(.roles, allowed: club.isOwner || manageGrant?.permissions.contains("club:role:manage") == true))
                    .clubToolCounts(customers: r8Mounts.customerCountText, topics: r8Mounts.topicTotal,
                                    delegatedRoles: delegatedRoleCount)
                    .clubFinance(settingsRoute(.settlement, allowed: club.isOwner), amount: r8Mounts.settledAmountText)
                    // pq-last (MP detail wxml:815-863): 开放设置 switches + 入会欢迎语 in the sheet (owner only), sharing the
                    // edit page's reviewed open-setting command; the edit page keeps its rows.
                    .clubOpenSettings(club.isOwner ? management?.operations.map { operations in
                        ClubDetailOpenSettingsSection(clubID: club.id, identity: reader.clubIdentity,
                                                      access: operations.access, coordinator: operations.coordinator)
                    } : nil)
                    .clubMoreTools(publishTopic: club.isOwner ? { openFromSettings(.publish) } : nil,
                                   aiDesign: PlayerLaunch.aiFeaturesEnabled && club.isOwner ? { openFromSettings(.aiDesign) } : nil,
                                   members: (club.isOwner || club.viewerIsAdmin) && management != nil ? { openFromSettings(.members) } : nil,
                                   pendingJoinRequests: club.pendingJoinRequestCount ?? 0)
                    .cySheet()
                    .task {
                        guard let governance = management?.governance else { return }
                        await r8Mounts.loadSettingsCounts(clubID: club.id, canSeeCustomers: club.isOwner || club.viewerIsAdmin, isOwner: club.isOwner,
                                                          access: governance.access, locale: locale)
                    }
            }
            .clubIslandStatus(message: $groupCodeToast, tone: .info, surface: "detail-groupCode")
            .modifier(ClubDetailStripMemberOpen(tapped: $stripProfileMemberID, club: club, identity: reader.clubIdentity,
                                                governance: management?.governance))
            .navigationDestination(item: $r8Route) { route in
                ClubDetailR8Destination(route: route, club: club, identity: reader.clubIdentity,
                                        session: reader as? AppSession, management: management)
            }
            .navigationDestination(item: $hubDestination) { destination in
                switch destination {
                case .eventCalendar:
                    if let governance = management?.governance {
                        ClubEventCalendarView(clubID: club.id, identity: reader.clubIdentity, governance: governance,
                                              reportClub: club, reportReader: reader)
                    }
                case .publicActivities:
                    if let session = reader as? AppSession {
                        SessionClubPublicActivityListView(clubID: club.id, session: session, onSignIn: onSignIn)
                    }
                case .statsOverview:
                    if let governance = management?.governance {
                        ClubStatsOverviewView(clubID: club.id, identity: reader.clubIdentity, governance: governance)
                    }
                }
            }
            .task(id: r8Key(club, tab: tab)) { await loadR8Mounts(club: club, tab: tab) }
            .navigationDestination(item: $openedTopicID) { topicID in
                // CLB-r7-A-01 (MP goTopic js:2957-2966): governors and activity managers open the club topic-detail;
                // everyone else opens the ordinary topic page.
                if (club.canGovern || canManageActivities(club)), let governance = management?.governance {
                    ClubGovernanceReadView(operation: .topicOverview, scope: .init(clubID: id, topicID: topicID),
                                           identity: reader.clubIdentity, access: governance.access, coordinator: governance.coordinator)
                        .environment(\.clubEnrollmentProfile, governance.enrollmentProfile)
                } else if let session = reader as? AppSession { SessionTopicDetailView(id: topicID, session: session) }
            }
            // burn6 (std-refs §10.1): the roster switches tabs, so it is a pushed page like 公开名册, not a sheet.
            .navigationDestination(isPresented: $showsMembers) {
                ClubMembersView(id: club.id, reader: reader, profile: management?.governance?.enrollmentProfile,
                                governance: management?.governance, onSignIn: onSignIn)
            }
            .navigationDestination(isPresented: $reportingClub) {
                if let governance = management?.governance {
                    // 举报俱乐部: the governance case form, target type CLUB for this club.
                    ClubGovernanceCommandForm(route: .init(operation: .report, scope: .init(clubID: id)),
                                              identity: reader.clubIdentity, access: governance.access, coordinator: governance.coordinator)
                }
            }
            .background {
                if let session = reader as? AppSession, let context = session.currentRuntimeDependencyContext,
                   reader.clubIdentity == ClubReadIdentity(accountID: context.session.accountID, epoch: context.session.epoch) {
                    ClubMemberWelcomeHost(club: club, identity: reader.clubIdentity,
                        namespace: context.baseURL.absoluteString + "|" + context.session.namespace,
                        role: context.role, active: !managementNeedsRefresh,
                        goEvents: { viewerChoseTab = true; selectedTab = tabs.select(.events, from: tab) })
                }
            }
            .task(id: ClubDetailManageGrantKey(clubID: id, identity: reader.clubIdentity, hasGovernance: management?.governance != nil)) {
                await loadManageGrant()
            }
        }.safeAreaInset(edge: .bottom) {
            VStack(spacing: Theme.Space.s2) {
                if let session = reader as? AppSession {
                    // Same-account history remains reachable after owner loss or failed detail reads.
                    ClubWelcomeNoteRecoveryEntry(clubID: id, identity: reader.clubIdentity,
                        access: session.clubOperationsAccess)
                }
            if let actionCoordinator, reader.clubIdentity.isSignedIn {
                // Outside the loaded-detail closure: failed current reads do not
                // hide an account-owned original request or open a private subtree.
                ClubActionOriginalRecoveryView(clubID: id, identity: reader.clubIdentity, coordinator: actionCoordinator)
                    .id(reader.clubIdentity)
            }
            }
        }.navigationTitle(navigationTitleText).navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .cyPushedChrome(domain: viewerDomain)
            .tint(CYDomainPalette(viewerDomain).brand)
            .id(id)
            .onAppear {
                guard managementNeedsRefresh else { return }
                managementNeedsRefresh = false
                detailGeneration &+= 1
                actionDetail = nil; actionIdentity = nil
                managementRevision &+= 1
            }
            .onChange(of: reader.clubIdentity) { _, _ in
                actionDetail = nil; actionIdentity = nil; manageGrant = nil
                selectedTab = nil; viewerChoseTab = false; hubDestination = nil
                workbenchCheckins = nil; workbenchSessions = nil
            }
    }

    /// Projects the decoded club through `ClubDetailPageModel`. `ClubRecord` stores a missing
    /// member count or level as 0, so only source-present facts are forwarded: unknown stays `—`.
    /// CLB-detail-14 (MP detail wxml:96-158): the feed owns the 帖文 List, so its navigation, refresh and sheets stay
    /// outside a lazy container; the page header, action panel and tab bar are its leading sections.
    private func postsFeed(club: ClubRecord, tabs: ClubDetailTabPolicy, tab: ClubDetailTab,
                           facts: (meta: String, raw: String, channels: Bool, content: ClubDetailPageContent?),
                           community: ClubCommunityContext) -> some View {
        ClubCommunityFeedView(context: community, identity: reader.clubIdentity, clubID: id, focusPostID: focusPostID,
                              leading: AnyView(pageHeader(club: club, tabs: tabs, tab: tab, facts: facts)))
            .environment(\.clubEnrollmentProfile, management?.governance?.enrollmentProfile)
            .environment(\.clubCustomerTopics, management?.governance?.customerTopics ?? .init())
            .environment(\.clubPostPlayHost, ClubPostPlayHost.session(reader as? AppSession))
            .accessibilityIdentifier("club.detail.posts.feed")
    }
    /// pq-club (MP detail wxml:78-79): the header's 退出 link for a joined non-owner; nil hides it.
    private func headerQuit(_ club: ClubRecord) -> AnyView? {
        guard let actionCoordinator, club.isJoined, !club.isOwner else { return nil }
        return AnyView(ClubActionPanel(club: club, identity: reader.clubIdentity, coordinator: actionCoordinator, onSignIn: onSignIn,
                                       placement: .inlineQuit,
                                       onReadbackStarted: { detailGeneration &+= 1; return detailGeneration }) { detail, identity, generation in
            guard identity == reader.clubIdentity, detail.id == id, generation == detailGeneration else { return }
            actionDetail = detail; actionIdentity = identity
        })
    }
    /// Full-bleed edge-to-edge hero + tab bar for `ScrollView` tabs (`概览 / 活动 / 管理`).
    @ViewBuilder private func scrollPageHeader(club: ClubRecord, tabs: ClubDetailTabPolicy, tab: ClubDetailTab,
                                               facts: (meta: String, raw: String, channels: Bool, content: ClubDetailPageContent?)) -> some View {
        ClubDetailHeader(club: club, memberText: facts.meta, content: facts.content,
                         people: [], peopleTotal: r8Mounts.memberTotal, quit: headerQuit(club))
        if let actionCoordinator, tab != .overview, club.isJoined {
            CYGroupedSectionCard {
                ClubActionPanel(club: club, identity: reader.clubIdentity, coordinator: actionCoordinator, onSignIn: onSignIn,
                                leavesAtPageEnd: true,
                                onReadbackStarted: { detailGeneration &+= 1; return detailGeneration }) { detail, identity, generation in
                    guard identity == reader.clubIdentity, detail.id == id, generation == detailGeneration else { return }
                    actionDetail = detail; actionIdentity = identity
                }
            }
        }
        scrollTabBar(tabs: tabs.tabs, selection: tab) { pickTab($0, policy: tabs, from: tab) }
    }
    @ViewBuilder private func scrollTabBar(tabs: [ClubDetailTab], selection: ClubDetailTab,
                                           select: @escaping (ClubDetailTab) -> Void) -> some View {
        // vf 12-11 (MP wxml:91-93, wxss:297-309): `.club-view-tabs` (px 32 rpx) sits right under `.profile` (pb 8 rpx)
        // and closes on the subtle border + 2 rpx `.feed-divider`.
        VStack(spacing: 0) {
            CYTextTabBar(
                tabs.map { CYTabBarItem($0, $0.titleKey) },
                selection: Binding(get: { selection }, set: { select($0) })
            )
            .padding(.horizontal, ClubMP.rpx(32))
            .accessibilityIdentifier("club.detail.tabs")
            CYColor.borderSubtle
                .frame(height: ClubMP.rpx(2))
                .accessibilityHidden(true)
        }
        .padding(.top, -CYDS.Space.x3)
    }
    @ViewBuilder private func scrollTabContent(club: ClubRecord, tabs: ClubDetailTabPolicy, tab: ClubDetailTab,
                                               facts: (meta: String, raw: String, channels: Bool, content: ClubDetailPageContent?)) -> some View {
        switch tab {
        case .manage:
            manageTabContent(club: club, tabs: tabs, tab: tab)
        case .events:
            eventsTabContent(club: club)
        case .overview:
            overviewTabContent(club: club, tabs: tabs, facts: facts)
        case .posts:
            if community == nil {
                CYGroupedSectionCard {
                    CYEmptyState(systemImage: "text.bubble", "club.detail.posts.unavailable")
                        .accessibilityIdentifier("club.detail.posts.unavailable")
                }
            }
        }
    }
    @ViewBuilder private func manageTabContent(club: ClubRecord, tabs: ClubDetailTabPolicy, tab: ClubDetailTab) -> some View {
        // MP pages/club/detail 管理 tab: quick-action workbench grid + NOW card + overview stats + managed projects + settings.
        if club.canGovern || canManageActivities(club) {
            workbenchQuickGrid(club: club)
                .background {
                    ClubManageQuickActions(canScan: club.canGovern || canManageActivities(club), canGovern: club.canGovern,
                                           canManageActivities: canManageActivities(club), autoStartScan: autoScan && !consumedAutoScan,
                                           showsRows: false, scanRequest: $workbenchScanRequest,
                                           submitScan: (reader as? AppSession)?.clubScanSubmit,
                                           onConsumeAutoStart: { consumedAutoScan = true })
                }
        }
        if club.canGovern {
            CYGroupedSectionCard {
                ClubWorkbenchSection(summary: ClubWorkbenchSummary(pendingApprovals: club.pendingJoinRequestCount,
                                                                   pendingCheckins: workbenchCheckins,
                                                                   sessionsThisWeek: workbenchSessions),
                                     ownerStage: ownerStage,
                                     onApprovals: management == nil ? nil : { showsApprovals = true },
                                     onEvents: { pickTab(.events, policy: tabs, from: tab) })
            }
        }
        if let governance = management?.governance, club.isOwner {
            CYGroupedSectionCard {
                ClubStatsInlineSummary(clubID: id, identity: reader.clubIdentity, governance: governance)
            }
        }
        if club.canGovern || canManageActivities(club), let governance = management?.governance {
            CYGroupedSectionCard {
                ClubManagedProjectsSection(model: r8Mounts, clubID: club.id, access: governance.access,
                                           permissions: projectPermissions(club),
                                           hidesEmpty: club.isOwner && ownerStage?.stage == .publish,
                                           onRetry: { Task { await reloadProjects(club: club, tab: tab) } },
                                           onOpenTopic: { openedTopicID = $0 },
                                           onPublish: publishAction(club),
                                           open: { r8Route = $0 })
            }
        }
        if club.isOwner, let access = management?.governance?.access {
            CYGroupedSectionCard {
                ClubEditionsShareSection(clubID: club.id, access: access)
            }
        }
        // MP wxml:497-529 可对接商家 (owner fold) sits between 自由探索期次 and 可对接的活动.
        if let session = reader as? AppSession {
            if PlayerLaunch.merchantCenterEnabled {
                CYGroupedSectionCard {
                    SessionClubMerchantProfileHost(session: session) {
                        ClubMerchantDiscoveryView(club: club, clubReader: reader, reader: session.cooperationFlowReader)
                    }
                }
            }
        }
        if club.isOwner, let session = reader as? AppSession {
            CYGroupedSectionCard {
                ClubCoopPoolMount(session: session, model: r8Mounts, reloadKey: r8Key(club, tab: tab), clubID: club.id) { r8Route = $0 }
            }
        }
        // MP wxml:584-640 收到的合作邀约 / 我发出的邀约 close the MP 管理 tab; native-only entries follow.
        if let session = reader as? AppSession, let governance = management?.governance {
            if PlayerLaunch.merchantCenterEnabled {
                CYGroupedSectionCard {
                    ClubInvitationFeedbackEntry(club: club, clubReader: reader, reader: session.cooperationFlowReader, access: governance.access)
                }
            }
            CYGroupedSectionCard {
                ClubLeadProgressEntry(club: club, clubReader: reader, reader: session.cooperationFlowReader, access: governance.access, projects: session.creatorContentReader, destinations: session.clubLeadPrimaryDestinations(club: club, governance: governance))
            }
        }
        if club.isOwner, let session = reader as? AppSession {
            CYGroupedSectionCard {
                if PlayerLaunch.aiFeaturesEnabled {
                    NavigationLink { SessionClubAIDesignView(session: session, clubID: id) } label: {
                        detailNavRowLabel("context.ai.title", systemImage: "wand.and.stars")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("club.context.openAI")
                }
                NavigationLink { SessionClubProjectLaunchView(session: session, club: club) } label: {
                    detailNavRowLabel("club.projectLaunch.title", systemImage: "flag.checkered")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("club.projectLaunch.entry")
            }
        }
        if let governance = management?.governance {
            CYGroupedSectionCard {
                if club.isOwner {
                    NavigationLink {
                        ClubGovernanceReadView(operation: .settlement, scope: .init(clubID: id), identity: reader.clubIdentity,
                                               access: governance.access, coordinator: governance.coordinator)
                    } label: { detailNavRowLabel("club.detail.manage.settlement", systemImage: "yensign.circle") }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("club.detail.manage.settlement")
                }
                ClubGovernanceEntryButton(clubID: id, identity: reader.clubIdentity, access: governance.access, coordinator: governance.coordinator, enrollmentProfile: governance.enrollmentProfile, ownerRefund: governance.ownerRefund, opsTimeFactory: governance.opsTimeFactory, customerTopics: governance.customerTopics, storyTemplates: governance.storyTemplates, terminalSessions: governance.terminalSessions, ownerFunds: governance.ownerFunds, titleKey: "club.gov.workspace")
            }
        }
        if (club.isOwner || club.viewerIsAdmin), let management {
            CYGroupedSectionCard {
                if let operations = management.operations {
                    ClubOperationsEntryButton(target: .club(id), identity: reader.clubIdentity, access: operations.access, coordinator: operations.coordinator, hostApplication: management.governance, onConfirmedReturn: { result in
                        guard result.identity == reader.clubIdentity, result.clubID == id else { return }
                        detailGeneration &+= 1; actionDetail = nil; actionIdentity = nil; manageGrant = nil
                        managementRevision &+= 1
                    }, onWelcomeConfirmedReturn: { result in
                        guard result.matches(target: .club(id), identity: reader.clubIdentity, access: operations.access) else { return }
                        detailGeneration &+= 1; actionDetail = nil; actionIdentity = nil; manageGrant = nil
                        managementRevision &+= 1
                    })
                }
                NavigationLink {
                    ClubManagementView(clubID: id, identity: reader.clubIdentity, access: management.access, coordinator: management.coordinator, viewerRevision: management.viewerRevision, onMembershipChanged: {
                        managementNeedsRefresh = true
                    })
                } label: { detailNavRowLabel("club.management.title", systemImage: "person.2.badge.gearshape") }
                .buttonStyle(.plain)
                .accessibilityIdentifier("club.openManagement")
            }
        }
    }
    /// MP `pages/club/detail/index.wxml` quick-acts: 扫码, 出示二维码, 分享, 结算, 设置.
    private func workbenchQuickGrid(club: ClubRecord) -> some View {
        // vf 12-11 (MP wxss:468): `grid-template-columns: repeat(5, minmax(0, 1fr))`, padding 24 / 32 / 32 rpx.
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0, alignment: .top), count: typeSize.isAccessibilitySize ? 3 : 5)
        let scanReady = (club.canGovern || canManageActivities(club)) && (reader as? AppSession)?.clubScanSubmit != nil
        // MP wxml:368-397 quick-acts: a bare row of round actions at the top of 管理, no section title and no card.
        return VStack(spacing: 0) {
            LazyVGrid(columns: columns, alignment: .center, spacing: CYDS.Space.x4) {
                if scanReady {
                    workbenchTile(title: "club.quick.scan", systemImage: "qrcode.viewfinder", identifier: "club.quick.scan") {
                        workbenchScanRequest = true
                    }
                    .accessibilityLabel(Text("club.quick.scan.a11y"))
                }
                if groupCodeQuickAction(club) != nil {
                    workbenchTile(title: "club.quick.groupCode", systemImage: "qrcode", identifier: "club.quick.groupCode") {
                        groupCodeQuickAction(club)?()
                    }
                }
                ClubInviteShareLink(clubID: club.id, clubName: club.name) {
                    workbenchTileLabel(title: "r4club.header.share", table: ClubR4Text.table, systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("club.manage.quick.share")
                if club.isOwner, management?.governance != nil {
                    workbenchTile(title: "club.detail.manage.settlement", systemImage: "yensign.circle", identifier: "club.quick.settlement") {
                        r8Route = .settlement
                    }
                }
                if openSettingsAction != nil {
                    // MP wxml:394: the 设置 circle carries the `more` glyph.
                    workbenchTile(title: "club.quick.settings", systemImage: "ellipsis", identifier: "club.quick.settings") {
                        showsSettings = true
                    }
                }
            }
            .padding(.top, ClubMP.rpx(24))
            .padding(.bottom, ClubMP.rpx(32))
            .padding(.horizontal, ClubMP.rpx(32))
        }
    }
    private func workbenchTile(title: LocalizedStringKey, table: String? = nil, systemImage: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button {
            CYHaptic.select()
            action()
        } label: {
            workbenchTileLabel(title: title, table: table, systemImage: systemImage)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
    private func workbenchTileLabel(title: LocalizedStringKey, table: String? = nil, systemImage: String) -> some View {
        // MP `.quick-act` (wxss:473-484): a 98 rpx circle on bg-interactive with a 48 rpx glyph, gap 16 rpx, caption label.
        VStack(spacing: ClubMP.rpx(16)) {
            Image(systemName: systemImage)
                .cyText(.sectionTitle, weight: .regular)
                .foregroundStyle(CYColor.textPrimary)
                .frame(width: ClubMP.rpx(98), height: ClubMP.rpx(98))
                .background(CYColor.bgInteractive, in: Circle())
            Group {
                if let table { Text(title, tableName: table) } else { Text(title) }
            }
            .cyText(.caption)
            .foregroundStyle(CYColor.textPrimary)
            .multilineTextAlignment(.center)
            .lineLimit(2)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
    /// MP wxml:160-218: the 发布 head (owner / club:activity:manage), then the upcoming event cards with their empty and
    /// error states. pp2: the native-only hub row and 开一场 entry follow the list instead of leading it.
    @ViewBuilder private func eventsTabContent(club: ClubRecord) -> some View {
        if let session = reader as? AppSession {
            if canManageActivities(club) {
                // vf 12-11 (MP wxml:206-210, wxss:319-339 `.ev-sec-head`): no title, a transparent rule pushes one
                // 「发布 +」 text link (label 500, primary) to the row's end; margin-top 40 / bottom 32 rpx.
                HStack(spacing: CYDS.Space.x2) {
                    Spacer(minLength: 0)
                    NavigationLink { SessionClubProjectLaunchView(session: session, club: club) } label: {
                        HStack(spacing: ClubMP.rpx(8)) {
                            Text("club.vf.detail.publishLink")
                            Image(systemName: "plus").cyText(.caption).accessibilityHidden(true)
                        }
                        .cyText(.label, weight: .medium)
                        .foregroundStyle(CYColor.textPrimary)
                        .frame(minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("club.detail.events.publish"))
                    .accessibilityIdentifier("club.detail.events.publish")
                }
                .padding(.horizontal, CYDS.Space.pageX)
            }
            CYGroupedSectionCard {
                SessionClubPublicActivityListView(clubID: id, session: session, onSignIn: onSignIn, embedded: { openedTopicID = $0 },
                    undertake: PlayerLaunch.merchantCenterEnabled && viewerDomain == .merchant ? { r8Route = .undertake(topicID: $0) } : nil,
                    onPublish: canManageActivities(club) ? { r8Route = .publish } : nil,
                    groupCode: groupCodeCardAction(club))
            }
        }
        ClubDetailQuickHubRow(
            onEventCalendar: openEventCalendarAction,
            onPublicActivities: openPublicActivitiesAction,
            onStatsOverview: openStatsOverviewAction(club)
        )
        .padding(.horizontal, CYDS.Space.pageX)
        if let governance = management?.governance {
            CYGroupedSectionCard {
                ClubSessionQuickStartEntry(club: club, reader: reader, governance: governance)
            }
        }
    }
    @ViewBuilder private func overviewTabContent(club: ClubRecord, tabs: ClubDetailTabPolicy,
                                                 facts: (meta: String, raw: String, channels: Bool, content: ClubDetailPageContent?)) -> some View {
        // vf 12-11 (MP wxml:226, wxss:988-997 `.ov-intro`): the introduction is laid straight on the page, body size,
        // secondary text, page margins; no card and no title.
        Group {
            if let description = club.description, !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(verbatim: description)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("club.detail.introduction")
            } else {
                Text("club.noIntroduction")
            }
        }
        .cyText(.body)
        .foregroundStyle(CYColor.textSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CYDS.Space.pageX)
        // MP `.ov-facts`: three surface-strong blocks straight on the page (P-16: they stay grey blocks).
        ClubOverviewFacts(club: club, content: facts.content)
            .padding(.horizontal, CYDS.Space.pageX)
        if club.isOwner || club.isJoined, let host = badgeHost(id) {
            // MP `.ov-badge-entry` (wxss:1005-1017): an 88 rpx surface-strong bar, radius lg, px 28 rpx, label 600,
            // trailing secondary arrow.
            ClubBadgeManagementNavigationEntry(host: host).id(host.id)
                .buttonStyle(.plain)
                .cyText(.label, weight: .semibold)
                .foregroundStyle(CYColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: ClubMP.rpx(88), alignment: .leading)
                .overlay(alignment: .trailing) {
                    Image(systemName: "chevron.right")
                        .cyText(.caption)
                        .foregroundStyle(CYColor.textSecondary)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, ClubMP.rpx(28))
                .background(CYColor.bgSurfaceStrong, in: RoundedRectangle(cornerRadius: ClubMP.rpx(32), style: .continuous))
                .padding(.horizontal, CYDS.Space.pageX)
        }
        overviewMembersCard(club: club, facts: facts)
        // MP wxml:288-289: the identity notice sits in the member section, before 本团贡献榜.
        if club.viewerIdentityUnavailable {
            // MP `.admin-tools-notice` (wxss:640): danger-soft fill, danger caption, padding 16 rpx, radius sm.
            Text("club.detail.identityUnavailable")
                .cyText(.caption)
                .foregroundStyle(CYColor.dangerText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(ClubMP.rpx(16))
                .background(CYColor.dangerSoft, in: RoundedRectangle(cornerRadius: ClubMP.rpx(16), style: .continuous))
                .padding(.horizontal, CYDS.Space.pageX)
                .accessibilityIdentifier("club.detail.identityUnavailable")
        }
        overviewLeaderboardCard(club: club)
        if club.isOwner || club.viewerIsAdmin, let governance = management?.governance {
            // vf 12-11 (MP wxml:352-360, wxss:438-458): `.overview-section` (28 / 32 rpx, 2 rpx subtle bottom border),
            // a body-bold title, then 封禁申诉 (accent) and 举报俱乐部 (warning) as inline label-bold text actions.
            VStack(alignment: .leading, spacing: ClubMP.rpx(20)) {
                Text("club.detail.safety.title")
                    .cyText(.body, weight: .bold)
                    .foregroundStyle(CYColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: CYDS.Space.x4) {
                    NavigationLink {
                        ClubGovernanceReadView(operation: .cases, scope: .init(clubID: id), identity: reader.clubIdentity,
                                               access: governance.access, coordinator: governance.coordinator)
                    } label: {
                        Text("club.detail.safety.appeal")
                            .cyText(.label, weight: .bold)
                            .foregroundStyle(CYColor.brand)
                            .frame(minHeight: CYDS.Size.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("club.detail.safety.appeal")
                    if club.canSeeMembers, !club.isOwner {
                        Button(role: .destructive) { reportingClub = true } label: {
                            Label("club.detail.safety.report", systemImage: "flag")
                                .labelStyle(.titleOnly)
                                .cyText(.label, weight: .bold)
                                .foregroundStyle(CYColor.warningText)
                                .frame(minHeight: CYDS.Size.touch)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("club.detail.safety.report")
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, ClubMP.rpx(28))
            .padding(.horizontal, ClubMP.rpx(32))
            .overlay(alignment: .bottom) {
                CYColor.borderSubtle.frame(height: ClubMP.rpx(2)).accessibilityHidden(true)
            }
        }
        // pp2: the MP 概览 ends at 治理与安全 (wxml:350-360). Native-only entries (hub, records, chat, 退出) follow it.
        ClubDetailQuickHubRow(
            onEventCalendar: openEventCalendarAction,
            onPublicActivities: openPublicActivitiesAction,
            onStatsOverview: openStatsOverviewAction(club)
        )
        .padding(.horizontal, CYDS.Space.pageX)
        if !tabs.canUseManageTab, let governance = management?.governance {
            if club.isOwner {
                CYGroupedSectionCard {
                    ClubStatsInlineSummary(clubID: id, identity: reader.clubIdentity, governance: governance)
                }
            }
            CYGroupedSectionCard {
                ClubGovernanceEntryButton(clubID: id, identity: reader.clubIdentity, access: governance.access, coordinator: governance.coordinator, enrollmentProfile: governance.enrollmentProfile, ownerRefund: governance.ownerRefund, opsTimeFactory: governance.opsTimeFactory, customerTopics: governance.customerTopics, storyTemplates: governance.storyTemplates, terminalSessions: governance.terminalSessions, ownerFunds: governance.ownerFunds, titleKey: "club.gov.myRecords")
            }
        }
        if (club.isOwner || club.isJoined), reader.clubIdentity.isSignedIn, let session = reader as? AppSession {
            CYGroupedSectionCard {
                NavigationLink { SessionClubChatView(clubID: id, session: session) } label: {
                    detailNavRowLabel("club.chat.title", systemImage: "person.3")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("club.chat.entry")
                // 1.0: every tool on this desk calls a channel route the server does not serve.
                if UnservedMessagesEntryGate.showsChannelToolsDesk {
                    NavigationLink { BeGapImDesk(clubID: Int64(id), session: session) } label: {
                        detailNavRowLabel("beGapIm.entry", systemImage: "list.bullet.rectangle")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("beGapIm.entry")
                }
                if facts.channels {
                    NavigationLink {
                        ClubChannelMessagingHostView(
                            club: club,
                            reader: reader,
                            manageGrant: manageGrant,
                            safetyService: session.makeClubChannelSafetyService(
                                club: club,
                                management: management,
                                community: community
                            ),
                            onSignIn: onSignIn
                        )
                    } label: {
                        detailNavRowLabel("messaging.category.clubChannels", systemImage: "number.square")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("club.channels.discordEntry")
                }
                // 1.0: channel management (roles, audit, moderation, webhooks, friend invites, notify defaults) is not served.
                if CheinUnservedFeature.channelManagement.isShown {
                    NativeChannelManagementClubEntry(club: club, session: session)
                }
            }
        }
        // pq-club (MP detail wxml:78 「退出」全仓只有这一个入口): 退出 moved from the end of 概览 to the header's
        // join-policy row (ClubDetailHeader `quit`), so the page keeps exactly one quit entry.
    }
    private func overviewMembersCard(club: ClubRecord, facts: (meta: String, raw: String, channels: Bool, content: ClubDetailPageContent?)) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {  // MP `.ov-head` margin-bottom 32 rpx
            HStack {
                if let count = Int(facts.raw) {
                    Text("club.detail.membersCount \(count)")
                        .cyText(.cardTitle)
                        .foregroundStyle(CYColor.textPrimary)
                } else {
                    Text(verbatim: facts.raw)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYColor.textPrimary)
                }
                Spacer(minLength: CYDS.Space.x2)
                if club.isOwner || club.viewerIsAdmin {
                    ClubInviteShareLink(clubID: club.id, clubName: club.name) {
                        HStack(spacing: ClubMP.rpx(8)) {
                            Text("club.detail.inviteMembers")
                            Image(systemName: "chevron.right").cyText(.caption).accessibilityHidden(true)
                        }
                        .cyText(.caption, weight: .medium)
                        .foregroundStyle(CYColor.textSecondary)
                        .frame(minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("club.detail.inviteMembers")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            // vf 12-11 (MP wxml:266-285): the avatar strip sits straight on the page; the locked state is `.ov-locked`.
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                if club.canSeeMembers, !r8Mounts.memberAvatars.isEmpty {
                    ClubGapMemberAvatarStrip(avatars: r8Mounts.memberAvatars, totalCount: r8Mounts.memberTotal) { showsMembers = true }
                        .memberTap(stripProfileAction(club))
                        .frame(minHeight: CYDS.Size.touch)
                        .accessibilityIdentifier("club.detail.memberStrip")
                }
                if club.canSeeMembers {
                    Button { showsMembers = true } label: {
                        detailNavRowLabel("club.viewMembers", systemImage: "person.3")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("club.openMembers")
                } else if publicRoster?.authorization?.identity == reader.clubIdentity,
                          ClubPublicRosterEligibility.mayRequest(club, identity: reader.clubIdentity) {
                    NavigationLink {
                        ClubPublicRosterView(clubID: club.id, reader: reader, source: publicRoster,
                            profile: nil, viewerRevision: managementRevision, leaderboard: false)
                    } label: { detailNavRowLabel("club.viewMembers", systemImage: "person.3") }
                    .buttonStyle(.plain)
                } else {
                    overviewLocked(club.needsApproval ? "club.detail.members.lockedReview" : "club.detail.members.locked")
                        .accessibilityIdentifier("club.members.gated")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
    }
    /// MP `.ov-locked` (wxss:1110-1120): an elevated card, radius lg, padding 32 / 28 rpx, centred label-600 secondary.
    private func overviewLocked(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .cyText(.label, weight: .semibold)
            .foregroundStyle(CYColor.textSecondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, ClubMP.rpx(32))
            .padding(.horizontal, ClubMP.rpx(28))
            .background(CYColor.bgElevated, in: RoundedRectangle(cornerRadius: ClubMP.rpx(32), style: .continuous))
    }
    /// MP wxml:309-315 (LbHead 23:39): 「本团贡献榜 · 本周」 head with the sort as one 「综合 ▾」 link on its right,
    /// then the rows (or the locked line) in the card below, like the 成员 head above it.
    private func overviewLeaderboardCard(club: ClubRecord) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {  // MP `.ov-head` margin-bottom 32 rpx
            HStack {
                Text("club.detail.leaderboard.title")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: CYDS.Space.x2)
                if club.canSeeMembers, let governance = management?.governance {
                    Menu {
                        Picker("club.detail.leaderboard.sortTitle", selection: Binding(get: { r8Leaderboard.sort }, set: { value in
                            r8Leaderboard.sort = value
                            Task { await loadInlineLeaderboard(club: club, governance: governance, force: true) }
                        })) {
                            ForEach(ClubInlineLeaderboardModel.Sort.allCases) { Text($0.titleKey).tag($0) }
                        }
                    } label: {
                        HStack(spacing: CYDS.Space.x1) {
                            Text(r8Leaderboard.sort.titleKey)
                            Image(systemName: "chevron.down").cyText(.caption).accessibilityHidden(true)
                        }
                        .cyText(.caption, weight: .medium)
                        .foregroundStyle(CYColor.textSecondary)
                        .frame(minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                    }
                    .accessibilityLabel(Text("club.detail.leaderboard.sortTitle"))
                    .accessibilityValue(Text(r8Leaderboard.sort.titleKey))
                    .accessibilityIdentifier("club.detail.leaderboard.sort")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            overviewLeaderboardBody(club: club)
        }
    }
    @ViewBuilder private func overviewLeaderboardBody(club: ClubRecord) -> some View {
        if !club.canSeeMembers, !(publicRoster?.authorization?.identity == reader.clubIdentity
                                    && ClubPublicRosterEligibility.mayRequest(club, identity: reader.clubIdentity)) {
            // MP wxml:344-347 Locked(25:5): the `.ov-locked` card on the page, not inside the board card.
            overviewLocked(club.needsApproval ? "club.detail.leaderboard.lockedReview" : "club.detail.leaderboard.locked")
                .padding(.horizontal, CYDS.Space.pageX)
                .accessibilityIdentifier("club.detail.leaderboard.locked")
        } else {
            overviewLeaderboardRowsCard(club: club)
        }
    }
    private func overviewLeaderboardRowsCard(club: ClubRecord) -> some View {
        CYGroupedSectionCard {
            if club.canSeeMembers, let governance = management?.governance {
                ClubInlineLeaderboardRows(model: r8Leaderboard, club: club, identity: reader.clubIdentity, governance: governance) {
                    Task { await loadInlineLeaderboard(club: club, governance: governance, force: true) }
                }
                NavigationLink {
                    ClubGovernanceReadView(operation: .leaderboard, scope: .init(clubID: id), identity: reader.clubIdentity, access: governance.access, coordinator: governance.coordinator)
                        .environment(\.clubEnrollmentProfile, governance.enrollmentProfile)
                } label: { detailNavRowLabel("club.detail.leaderboard.open", systemImage: "trophy") }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("club.detail.leaderboard.open")
            } else if club.canSeeMembers {
                Text("club.detail.leaderboard.unavailable")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("club.detail.leaderboard.unavailable")
            } else if publicRoster?.authorization?.identity == reader.clubIdentity,
                      ClubPublicRosterEligibility.mayRequest(club, identity: reader.clubIdentity) {
                NavigationLink {
                    ClubPublicRosterView(clubID: club.id, reader: reader, source: publicRoster,
                        profile: nil, viewerRevision: managementRevision, leaderboard: true)
                } label: { detailNavRowLabel("club.detail.leaderboard.open", systemImage: "trophy") }
                .buttonStyle(.plain)
            } else {
                Text(club.needsApproval ? "club.detail.leaderboard.lockedReview" : "club.detail.leaderboard.locked")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("club.detail.leaderboard.locked")
            }
        }
    }
    private func detailNavRowLabel(_ titleKey: LocalizedStringKey, systemImage: String, tint: Color = CYDS.Tone.text) -> some View {
        HStack(spacing: CYDS.Space.x3) {
            Label(titleKey, systemImage: systemImage)
                .cyText(.body)
                .foregroundStyle(tint)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text3)
                .accessibilityHidden(true)
        }
        .frame(minHeight: CYDS.Size.touch)
        .contentShape(Rectangle())
    }
    /// List-compatible leading header for `postsFeed` (`ClubCommunityFeedView` owns its `List`), with 0pt edge-to-edge hero.
    @ViewBuilder private func pageHeader(club: ClubRecord, tabs: ClubDetailTabPolicy, tab: ClubDetailTab,
                                         facts: (meta: String, raw: String, channels: Bool, content: ClubDetailPageContent?)) -> some View {
        Section {
            ClubDetailHeader(club: club, memberText: facts.meta, content: facts.content,
                             people: [], peopleTotal: r8Mounts.memberTotal, quit: headerQuit(club))
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        }
        .listSectionSpacing(.compact)
        if let actionCoordinator, tab != .overview, club.isJoined {
            ClubActionPanel(club: club, identity: reader.clubIdentity, coordinator: actionCoordinator, onSignIn: onSignIn,
                            leavesAtPageEnd: true,
                            onReadbackStarted: { detailGeneration &+= 1; return detailGeneration }) { detail, identity, generation in
                guard identity == reader.clubIdentity, detail.id == id, generation == detailGeneration else { return }
                actionDetail = detail; actionIdentity = identity
            }
        }
        Section {
            CYTextTabBar(
                tabs.tabs.map { CYTabBarItem($0, $0.titleKey) },
                selection: Binding(get: { tab }, set: { pickTab($0, policy: tabs, from: tab) })
            )
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: CYDS.Space.x1, leading: CYDS.Space.pageX, bottom: CYDS.Space.x1, trailing: CYDS.Space.pageX))
            .accessibilityIdentifier("club.detail.tabs")
        }
        .listSectionSpacing(.compact)
    }
    /// mp-club r3 pass 51 (P38, sweep 18:30): 概览 leads with the next activity as a date-tile card, from the same
    /// public topic list as 活动 (MP wxml:210 `upcomingTopics`); it draws nothing while loading, on failure or when empty.
    @ViewBuilder private func overviewNextActivity(tabs: ClubDetailTabPolicy, tab: ClubDetailTab) -> some View {
        if let session = reader as? AppSession {
            let showAll: (() -> Void)? = tabs.tabs.contains(.events) ? { pickTab(.events, policy: tabs, from: tab) } : nil
            SessionClubPublicActivityListView(clubID: id, session: session, onSignIn: onSignIn,
                                              embedded: { (topicID: Int) in openedTopicID = topicID },
                                              nextOnly: true, showAll: showAll)
        }
    }
    /// pp2 (MP wxml:1026-1037, owner 10-22): a non-member gets one small 加入 / 申请加入 / 重新申请 capsule floating at the
    /// bottom right on 帖文 / 活动 / 概览 (never on 管理), or the greyed 等待主理人审核; guests sign in first.
    @ViewBuilder private func floatingJoin(club: ClubRecord, tab: ClubDetailTab) -> some View {
        if tab != .manage, !club.isJoined, !club.isOwner, let joinConfig = headerJoinConfig(club: club) {
            ClubDetailHeaderJoinHost(config: joinConfig) { EmptyView() }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.bottom, CYDS.Space.x2)
                .accessibilityIdentifier("club.detail.joinFloat")
        }
    }
    /// The 加入 / 申请加入 / 重新申请 / 等待审核 CTA configuration, now drawn by `floatingJoin` (MP `.join-float`).
    private func headerJoinConfig(club: ClubRecord) -> ClubDetailHeaderJoinConfig? {
        guard let actionCoordinator else { return nil }
        return ClubDetailHeaderJoinConfig(
            club: club,
            identity: reader.clubIdentity,
            coordinator: actionCoordinator,
            onSignIn: onSignIn,
            onReadbackStarted: { detailGeneration &+= 1; return detailGeneration },
            onReadback: { detail, identity, generation in
                guard identity == reader.clubIdentity, detail.id == id, generation == detailGeneration else { return }
                actionDetail = detail; actionIdentity = identity
            }
        )
    }
    private func detailFacts(_ club: ClubRecord) -> (meta: String, raw: String, channels: Bool, content: ClubDetailPageContent?) {
        var body: [String: Any] = ["id": club.id, "name": club.name, "isOwner": club.isOwner, "isJoined": club.isJoined, "viewerIsAdmin": club.viewerIsAdmin]
        if let count = club.sourceMemberCount { body["memberCount"] = count }
        if club.level > 0 { body["level"] = club.level }
        if let leader = club.leaderName { body["leaderName"] = leader }
        if let city = club.city { body["city"] = city }
        if let address = club.address { body["address"] = address }
        if let type = club.clubType { body["clubType"] = type }
        if let types = club.clubTypes { body["clubTypes"] = types }
        let page = ClubDetailPageModel.resolve(loading: false, payload: try? JSONSerialization.data(withJSONObject: body), failure: nil, signedIn: reader.clubIdentity.isSignedIn, grant: manageGrant, hasCommunity: community != nil, hasGovernance: management?.governance != nil)
        guard case .ready(let ready) = page else {
            let mark = ClubDetailPageModel.unknownMark
            return (mark, mark, false, nil)
        }
        let raw = ready.memberCountText
        return (raw == ClubDetailPageModel.unknownMark ? raw : (Int(raw).map { ClubMemberCountLocalization.text($0, locale: locale) } ?? raw), raw, ready.showsChannels, ready)
    }

    /// CLB-r9-detail-01 (MP `goMemberProfile` js:2529-2534): a strip avatar opens that member's public profile when the
    /// profile reader belongs to this viewer; otherwise the tap stays on 查看全部成员.
    /// r10: the owner and administrators choose 公开资料 / 客户档案 (ClubDetailStripMemberOpen).
    private func stripProfileAction(_ club: ClubRecord) -> ((Int) -> Void)? {
        let identity = reader.clubIdentity
        guard identity.isSignedIn, let governance = management?.governance else { return nil }
        let profileOpenable = governance.enrollmentProfile.map { $0.reader.isConfigured && $0.reader.identity.accountID == identity.accountID } ?? false
        let customerOpenable = (club.isOwner || club.viewerIsAdmin)
            && governance.access.isConfigured && governance.access.identity == identity
        guard profileOpenable || customerOpenable else { return nil }
        return { stripProfileMemberID = $0 }
    }
    /// CLB-G06: the 设置 quick action (typed, not a ternary inside the body).
    private var openSettingsAction: (() -> Void)? {
        guard management?.operations != nil else { return nil }
        return { showsSettings = true }
    }
    /// V14 hub quick actions: 活动日历 / 公开活动 / 频道数据.
    private var openEventCalendarAction: (() -> Void)? {
        guard management?.governance != nil else { return nil }
        return { hubDestination = .eventCalendar }
    }
    private var openPublicActivitiesAction: (() -> Void)? {
        guard reader is AppSession else { return nil }
        return { hubDestination = .publicActivities }
    }
    private func openStatsOverviewAction(_ club: ClubRecord) -> (() -> Void)? {
        guard club.isOwner, management?.governance != nil else { return nil }
        return { hubDestination = .statsOverview }
    }
    /// CLB-detail-35: MP `canManage` for 出示团码 = owner, admin or `club:event:checkin` (wxml:212).
    private func canShowGroupCode(_ club: ClubRecord) -> Bool {
        (club.isOwner || club.viewerIsAdmin || manageGrant?.permissions.contains("club:event:checkin") == true)
            && management?.governance != nil
    }
    private func groupCodeCardAction(_ club: ClubRecord) -> ((Int) -> Void)? {
        guard canShowGroupCode(club) else { return nil }
        return { r8Route = .groupCode(topicID: $0) }
    }
    /// MP `onClubGroupCode` (js:1078-1101): no project → 还没有项目，先发布一个主题; several → pick one below; one → its code.
    private func groupCodeQuickAction(_ club: ClubRecord) -> (() -> Void)? {
        guard canShowGroupCode(club) else { return nil }
        return {
            let topics = Set(r8Mounts.projects.map(\.id))
            if topics.isEmpty { groupCodeToast = "club.groupCode.noProject" }
            else if topics.count > 1 { groupCodeToast = "club.groupCode.pickBelow" }
            else if let only = topics.first { r8Route = .groupCode(topicID: only) }
        }
    }
    /// CLB-G06: one settings-sheet row's route, or nil (row hidden) without governance or permission.
    private func settingsRoute(_ route: ClubDetailR8Route, allowed: Bool) -> (() -> Void)? {
        guard allowed, management?.governance != nil else { return nil }
        return { openFromSettings(route) }
    }
    /// QA-185: a 俱乐部设置 row closes the sheet first; the page is pushed from the sheet's onDismiss.
    /// Rows call `dismiss()` before their action, so `showsSettings` may already be false here; the sheet's
    /// onDismiss still runs after this, once the sheet is gone.
    private func openFromSettings(_ route: ClubDetailR8Route) {
        settingsNext = route
        showsSettings = false
    }
    /// CLB-r7-A-04: MP `chooseActivityTool` flags (detail js:1179-1215) from access/me.
    private func projectPermissions(_ club: ClubRecord) -> ClubManagedProjectPermissions {
        let granted = manageGrant?.permissions ?? []
        return ClubManagedProjectPermissions(isOwner: club.isOwner, isAdmin: club.viewerIsAdmin,
                                             canManageActivities: canManageActivities(club),
                                             canOperateEvents: granted.contains("club:event:operate"),
                                             canCheckInEvents: granted.contains("club:event:checkin"),
                                             canManageRoles: granted.contains("club:role:manage"))
    }
    /// CLB-detail-09: MP `onCreateTeam` for `club.isOwner || canManageActivities` (wxml:472, 478).
    private func publishAction(_ club: ClubRecord) -> (() -> Void)? {
        guard canManageActivities(club) else { return nil }
        return { r8Route = .publish }
    }
    /// CLB-detail-09: 项目列表加载失败 → 重新加载 (MP `bind:retry="loadTopics"`).
    private func reloadProjects(club: ClubRecord, tab: ClubDetailTab) async {
        guard let governance = management?.governance else { return }
        await r8Mounts.loadProjects(key: r8Key(club, tab: tab), clubID: club.id, showsDirector: club.isOwner || club.viewerIsAdmin,
                                    locale: locale, access: governance.access, force: true)
        await loadWorkbenchCounts(club: club, access: governance.access)
    }
    /// 待核销 from each project's topic-manage-stats; 本周场次 from the calendar snapshot already on the access.
    /// A missing, failed, or partial read stays nil so the tile hides and any summary shows —.
    private func loadWorkbenchCounts(club: ClubRecord, access: any ClubGovernanceAccess) async {
        guard club.canGovern else {
            workbenchCheckins = nil
            workbenchSessions = nil
            return
        }
        let generation = detailGeneration
        let identity = reader.clubIdentity
        workbenchCheckins = nil
        workbenchSessions = nil
        let stillCurrent = { generation == detailGeneration && identity == reader.clubIdentity && !Task.isCancelled }
        if r8Mounts.projectsState == .ready {
            let ids = r8Mounts.projects.map(\.id)
            if !ids.isEmpty {
                var rows: [ClubGovernanceValue] = []
                var known = true
                for topicID in ids {
                    guard stillCurrent() else { return }
                    do {
                        let snapshot = try await access.read(.topicStats, scope: .init(clubID: club.id, topicID: topicID), options: [:]) {
                            guard stillCurrent() else { throw CancellationError() }
                        }
                        rows.append(snapshot.value)
                    } catch {
                        known = false
                        break
                    }
                }
                guard stillCurrent() else { return }
                workbenchCheckins = known ? ClubWorkbenchTiles.pendingVerifyCount(across: rows) : nil
            }
        }
        guard stillCurrent() else { return }
        do {
            let zone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3600) ?? .gmt
            let month = ClubEventMonth(now: Date(), timeZone: zone)
            let snapshot = try await access.readCalendarSessions(clubID: club.id, month: month) {
                guard stillCurrent() else { throw CancellationError() }
            }
            guard stillCurrent() else { return }
            workbenchSessions = ClubWorkbenchTiles.sessionsThisWeek(snapshot)
        } catch {
            guard stillCurrent() else { return }
            workbenchSessions = nil
        }
    }
    /// MP `canSeeClubRoster` visitor branch: public-join club, signed-in viewer, public roster approved for this identity.
    private func showsPublicFacePile(_ club: ClubRecord) -> Bool {
        publicRoster?.authorization?.identity == reader.clubIdentity
            && ClubPublicRosterEligibility.mayRequest(club, identity: reader.clubIdentity)
    }
    private func r8Key(_ club: ClubRecord, tab: ClubDetailTab) -> String {
        "\(club.id)|\(tab.rawValue)|\(club.isOwner)|\(club.canGovern)|\(reader.clubIdentity.accountID ?? 0)|\(managementRevision)"
    }
    private func loadR8Mounts(club: ClubRecord, tab: ClubDetailTab) async {
        let key = r8Key(club, tab: tab)
        if tab == .manage, club.canGovern || canManageActivities(club), let governance = management?.governance {
            await r8Mounts.loadProjects(key: key, clubID: club.id, showsDirector: club.isOwner || club.viewerIsAdmin,
                                        locale: locale, access: governance.access)
            await loadWorkbenchCounts(club: club, access: governance.access)
        }
        if tab == .manage, club.isOwner, let session = reader as? AppSession {
            await r8Mounts.loadCoopPool(key: key, reader: session.cooperationReader, locale: locale)
        }
        // design-r2-social (P6): MP `loadMembers` runs once at detail load for any tab, so the header face pile
        // shows on every tab. The key ignores the tab; switching tabs never reloads or clears the strip.
        if club.canSeeMembers {
            await r8Mounts.loadMemberAvatars(key: r8Key(club, tab: .overview), clubID: club.id, reader: reader)
        } else if let source = publicRoster, showsPublicFacePile(club) {
            await r8Mounts.loadPublicMemberAvatars(key: r8Key(club, tab: .overview), clubID: club.id, source: source)
        }
        if tab == .overview, club.canSeeMembers {
            if let governance = management?.governance { await loadInlineLeaderboard(club: club, governance: governance) }
        }
    }
    private func loadInlineLeaderboard(club: ClubRecord, governance: ClubGovernanceContext, force: Bool = false) async {
        r8Leaderboard.setFillMembers(r8Mounts.memberFill)
        await r8Leaderboard.load(key: r8Key(club, tab: .overview), clubID: club.id, myMemberID: reader.clubIdentity.accountID,
                                 access: governance.access, force: force)
    }

    /// `/api/club/access/me` only widens the manage tab; a failed or foreign read revokes
    /// to the legacy owner/admin flags, as `revokeClubAccess` does in the mini-program.
    private func loadManageGrant() async {
        manageGrant = nil; delegatedRoleCount = 0
        guard let governance = management?.governance, reader.clubIdentity.isSignedIn else { return }
        let identity = reader.clubIdentity
        let grant: ClubDetailManageGrant?
        var delegated = 0
        do {
            let snapshot = try await governance.access.read(.access, scope: .init(clubID: id), options: [:])
            grant = snapshot.permissions.map { ClubDetailManageGrant($0) }
            delegated = max(0, snapshot.value["delegatedRoleCount"].int ?? 0)
        } catch { grant = nil }
        guard !Task.isCancelled, identity == reader.clubIdentity else { return }
        manageGrant = grant?.clubID == id ? grant : nil
        delegatedRoleCount = manageGrant == nil ? 0 : delegated
    }
}

private struct ClubDetailManageGrantKey: Hashable {
    let clubID: Int
    let identity: ClubReadIdentity
    let hasGovernance: Bool
}

private enum ClubDetailHubDestination: String, Identifiable, Hashable {
    case eventCalendar
    case publicActivities
    case statsOverview
    var id: String { rawValue }
}

/// Club cover hero: the real cover when there is one, the MP default artwork otherwise (round 2/3, MP assets:
/// `club_cover_default.png` for the cover, `d_logo.png` for the logo; detail wxml:35, :48).
private struct ClubDetailCover: View {
    let source: String?
    var seed: String = ""
    var showsSymbol = true
    var fallback: Image? = nil
    @QuestifyReduceMotion private var reduceMotion
    var body: some View {
        ZStack {
            if let fallback {
                fallback.resizable().scaledToFill()
            } else {
                CYIMCoverArt(seed: seed, symbolSize: showsSymbol ? 48 : 0)
            }
            if let url = QuestifyCardArtwork.safeURL(source) {
                CYAsyncImage(url: url, transaction: Transaction(animation: reduceMotion ? nil : QuestifyMotion.content)) { phase in
                    if let image = phase.image { image.resizable().scaledToFill().transition(.opacity) }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity).clipped()
        .accessibilityHidden(true)
    }
}

/// Unclipped club logo: `scaledToFit` inside a rounded card frame so emblems never clip at the corners.
private struct ClubDetailLogo: View {
    let source: String?
    let fallback: Image
    let side: CGFloat
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        // MP `.profile-logo-wrap` (wxss:120-131): 112 rpx, radius md (24 rpx), brand fill, 6 rpx page-black ring,
        // the logo `aspectFill`.
        ZStack {
            RoundedRectangle(cornerRadius: ClubMP.rpx(24), style: .continuous)
                .fill(CYColor.brand)
            if let url = QuestifyCardArtwork.safeURL(source) {
                CYAsyncImage(url: url, transaction: Transaction(animation: reduceMotion ? nil : QuestifyMotion.content)) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill().transition(.opacity)
                    } else {
                        fallbackEmblem
                    }
                }
            } else {
                fallbackEmblem
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: ClubMP.rpx(24), style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: ClubMP.rpx(24), style: .continuous)
                .strokeBorder(CYColor.bgPage, lineWidth: ClubMP.rpx(6))
        )
        .accessibilityHidden(true)
    }

    /// MP `club.logo || '/images/d_logo.png'` (`aspectFill`): the default mark as drawn, on the brand fill.
    private var fallbackEmblem: some View {
        fallback
            .renderingMode(.original)
            .resizable()
            .scaledToFill()
    }
}

/// Club header (MP detail `.cover-wrap` + `.profile`): the cover banner under the navigation bar fading to the page
/// black, then logo · name · share on its lower edge and the two meta lines (类型 · N 名成员 / 入会方式 · 退出).
private struct ClubDetailHeader: View {
    let club: ClubRecord
    let memberText: String
    let content: ClubDetailPageContent?
    /// Design pass P6: members the viewer may see (MP 成员 strip), shown as faces beside the meta line.
    var people: [CYFacePile.Person] = []
    var peopleTotal: Int = 0
    /// pq-club (MP detail wxml:78-79): the 退出 text link at the right end of the join-policy row (joined non-owner).
    var quit: AnyView? = nil
    @State private var liftedPersonID: String?
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title2) private var logoSide: CGFloat = 56  // CLB-r10-nat-detail-06: MP logo 112 rpx, scales with type

    private var typeText: String? { ClubDetailHeaderFact.known(content?.typeText ?? club.clubType ?? club.clubTypes) }

    /// MP detail wxml:68-82 (`profile-meta`, owner 10-28): two fixed lines, 「类型 · N 名成员」 then the join policy with
    /// its lock / check icon. mp-club r3 pass 55: one joined line wrapped mid-phrase in English (sweep 20:16 en-d4-detail).
    private var metaLine: String {
        var parts: [String] = []
        // G8-pages club (MP js:558 `club.clubType || '城市探索'`): a club without a type reads 城市探索.
        parts.append(typeText ?? appLocalized("club.detail.typeFallback", locale: locale))
        if memberText != ClubDetailPageModel.unknownMark { parts.append(memberText) }
        return parts.joined(separator: " · ")
    }

    private var joinPolicyKey: String? {
        guard club.joinPolicySupported else { return nil }
        return club.needsApproval ? "club.detail.joinPolicy.review" : "club.detail.joinPolicy.open"
    }

    /// vf 12-11 (MP wxml:31-88, wxss:34-209): a 320 rpx cover under the navigation bar that fades to the page black
    /// (`.cover-wrap::after`), then `.profile` (pt 16 / px 28 / pb 8 rpx) whose identity row (112 rpx logo · name ·
    /// share) is lifted so its centre line sits on the cover's lower edge, then the two fixed meta lines.
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The cover is an overlay on a fixed 320 rpx box, so an `aspectFill` photo never widens the page.
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: ClubMP.rpx(320))
                .overlay {
                    ClubDetailCover(source: club.cover, seed: club.name + String(club.id), showsSymbol: false,
                                    fallback: MPAsset.BannerCover.clubCoverDefault)
                }
                .overlay { coverFade }
                .clipped()
            profile
                // MP `.profile-id { top: calc(-56rpx - space-2) }` over `.profile { padding-top: space-2 }`.
                .padding(.top, -ClubMP.rpx(56))
                .padding(.horizontal, ClubMP.rpx(28))
                .padding(.bottom, ClubMP.rpx(8))
        }
    }

    /// MP `.cover-wrap::after`: clear to 38 %, black .55 at 68 %, page black at the bottom edge.
    private var coverFade: some View {
        LinearGradient(stops: [
            .init(color: .clear, location: 0),
            .init(color: .clear, location: 0.38),
            .init(color: CYColor.bgPage.opacity(0.55), location: 0.68),
            .init(color: CYColor.bgPage, location: 1)
        ], startPoint: .top, endPoint: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var profile: some View {
        VStack(alignment: .leading, spacing: 0) {
            identityRow
            metaBlock
                .padding(.top, ClubMP.rpx(20))
            statusTags
            if !people.isEmpty {
                peopleRow
            }
        }
    }

    /// pp2 (MP wxml:46-65, owner 10-22): logo, name, then share at the right end of the name row. 加入 is no longer in
    /// the header; it is the floating capsule at the bottom right (ClubDetailView `floatingJoin`).
    private var identityRow: some View {
        HStack(alignment: .center, spacing: ClubMP.rpx(20)) {
            if !typeSize.isAccessibilitySize {
                ClubDetailLogo(source: club.logo, fallback: MPAsset.BrandLogo.dLogo, side: logoSide)
                    .accessibilityIdentifier("club.detail.logo")
            }
            ClubName(value: club.name)
                .cyText(.pageTitle)
                .foregroundStyle(CYColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("club.detail.name")
            // MP `.profile-share`: an 88 rpx circle on surface-subtle, share glyph 36 rpx.
            ClubInviteShareLink(clubID: club.id, clubName: club.name, cover: club.cover) {
                Image(systemName: "square.and.arrow.up")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYColor.textPrimary)
                    .frame(width: ClubMP.rpx(88), height: ClubMP.rpx(88))
                    .background(CYColor.bgSurfaceSubtle, in: Circle())
                    .contentShape(Circle())
                    .accessibilityHidden(true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(ClubR4Text.text("r4club.header.share"))
            .accessibilityIdentifier("club.detail.share")
        }
        .frame(minHeight: ClubMP.rpx(112))
    }

    /// MP `.profile-meta` (wxml:68-81): column, gap 12 rpx; each chip is a 38 rpx glyph + 32 rpx primary text, gap 12 rpx.
    private var metaBlock: some View {
        VStack(alignment: .leading, spacing: ClubMP.rpx(12)) {
            if !metaLine.isEmpty {
                metaChip(systemImage: "person.2", text: Text(verbatim: metaLine))
                    .accessibilityIdentifier("club.detail.fact.memberCount")
            }
            if joinPolicyKey != nil || quit != nil {
                HStack(alignment: .center, spacing: ClubMP.rpx(24)) {
                    if let joinPolicyKey {
                        metaChip(systemImage: club.needsApproval ? "lock" : "checkmark", text: Text(LocalizedStringKey(joinPolicyKey)))
                            .accessibilityIdentifier("club.detail.fact.joinPolicy")
                    }
                    if let quit {
                        Spacer(minLength: ClubMP.rpx(24))
                        quit
                    }
                }
            }
        }
    }

    private func metaChip(systemImage: String, text: Text) -> some View {
        HStack(alignment: .center, spacing: ClubMP.rpx(12)) {
            Image(systemName: systemImage)
                .cyText(.cardTitle, weight: .regular)
                .accessibilityHidden(true)
            text
                .cyText(.cardTitle, weight: .regular)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(CYColor.textPrimary)
        .accessibilityElement(children: .combine)
    }

    /// P34 / P38 people visible: the face pile with its social sentence (「示例主理人 和其他 2 人」 / "Mia and 2 others").
    /// The sentence carries the total, so the pile drops its "+N" capsule when the sentence shows.
    private var peopleCount: Int { max(peopleTotal, people.count) }

    private var leadName: String? {
        guard let name = people.first?.name.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { return nil }
        return name
    }

    private var peopleSentence: Text? {
        guard let leadName else { return nil }
        let others = peopleCount - 1
        if others <= 0 { return Text(verbatim: leadName) }
        return Text("club.detail.people.withOthers \(leadName) \(others)")
    }

    @ViewBuilder private var peopleRow: some View {
        let sentence = peopleSentence
        let shown = Array(people.prefix(4))
        let extra = max(peopleCount - shown.count, 0)
        HStack(alignment: .center, spacing: CYSpacing.sm) {
            CYAvatarGroup(items: shown, lifted: liftedPersonID, size: CYAvatarSize.xs.rawValue, overlap: 8) { person in
                Button {
                    CYHaptic.select()
                    liftedPersonID = liftedPersonID == person.id ? nil : person.id
                } label: {
                    CYAvatarView(url: person.url, name: person.name, size: .xs)
                        .overlay(Circle().strokeBorder(CYColor.bgPage, lineWidth: 2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: person.name))
            }
            if sentence == nil, extra > 0 {
                Text(verbatim: "+\(extra)")
                    .cyText(.caption)
                    .opacity(0.84)
            }
            if let sentence {
                sentence
                    .cyText(.meta)
                    .opacity(0.84)
                    .lineLimit(2)
                    .cyNumericRoll(Double(peopleCount))
            }
        }
        .transition(.opacity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("club.detail.header.people")
    }

    /// The viewer's relation to the club: role tags are neutral; pending is amber. mp-club r3 (23:20 sweep, MP detail
    /// wxml:82): a declined request has no status tag; the header shows 申请未通过：reason in secondary text only when
    /// the server sent a reason, and the one action is the floating 重新申请 capsule on 概览.
    /// G8-pages club (MP wxml:68-82): the MP header carries no role / joined / pending tag — pending is the greyed
    /// 等待主理人审核 capsule on 概览 — so only the declined reason line remains (`showsRoleTags` stays off).
    private var showsRoleTags: Bool { false }
    @ViewBuilder private var statusTags: some View {
        let declinedReason = club.myJoinStatus == 2 && !club.isJoined && !club.isOwner ? club.myJoinReviewReason : nil
        if (showsRoleTags && (club.isOwner || club.isJoined || club.joinPending || club.viewerIsAdmin)) || declinedReason != nil {
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                if showsRoleTags && (club.isOwner || club.isJoined || club.joinPending || club.viewerIsAdmin) {
                    // a11y-dt r3: role + administrator tags stack at accessibility sizes instead of running off the edge.
                    let tagLayout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))
                        : AnyLayout(HStackLayout(spacing: CYSpacing.md))
                    tagLayout {
                        if club.isOwner { Label("club.role.creator", systemImage: "person.crop.circle.badge.checkmark") }
                        else if club.isJoined { Label("club.membership.joined", systemImage: "checkmark.circle") }
                        else if club.joinPending { Label("club.membership.pending", systemImage: "clock").foregroundStyle(CYColor.warningText) }
                        if club.viewerIsAdmin { Label("club.viewerAdministrator", systemImage: "person.badge.shield.checkmark") }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
                if let reason = declinedReason {
                    // MP `.join-review-reason` (wxss:1139): label size, secondary text.
                    Text("club.pp2.detail.joinRejectedReason \(reason)")
                        .cyText(.label)
                        .foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("club.membership.rejectedReason")
                }
            }
        }
    }
}

/// MP detail wxml:227-243 (`ov-facts`): three cells — 主理人 / 俱乐部类型 / 所在城市 — value first, small label under it.
/// CLB-detail-42: an unknown value reads — (G8-pages club: MP `{{club.leaderName || '—'}}`). P12: falls back to labelled rows when the three cells
/// do not fit side by side (long English values, accessibility sizes).
private struct ClubOverviewFacts: View {
    let club: ClubRecord
    let content: ClubDetailPageContent?
    @Environment(\.locale) private var locale

    private struct Fact: Identifiable {
        let id: String
        let labelKey: String
        let value: String
    }

    private var facts: [Fact] {
        let pending = appLocalized(String.LocalizationValue(ClubDetailHeaderFact.pendingKey), locale: locale)
        let leader = ClubDetailHeaderFact.known(content?.leaderText ?? club.leaderName) ?? pending
        let type = ClubDetailHeaderFact.known(content?.typeText ?? club.clubType ?? club.clubTypes)
            ?? appLocalized("club.detail.typeFallback", locale: locale)  // G8-pages club: MP clubTypeText falls back to 城市探索
        let city = ClubDetailHeaderFact.known(content?.cityText ?? club.city ?? club.address) ?? pending
        return [
            Fact(id: "club.detail.fact.leader", labelKey: "club.leader", value: leader),
            Fact(id: "club.detail.fact.type", labelKey: "club.type", value: type),
            Fact(id: "club.detail.fact.city", labelKey: "club.detail.cityFact", value: city)
        ]
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            // MP `.ov-facts` (wxss:999-1003): three equal blocks, gap 32 rpx.
            HStack(alignment: .top, spacing: ClubMP.rpx(32)) {
                ForEach(facts) { fact in
                    cell(fact)
                }
            }
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                ForEach(facts) { fact in
                    LabeledContent {
                        Text(verbatim: fact.value)
                    } label: {
                        Text(LocalizedStringKey(fact.labelKey))
                    }
                    .accessibilityIdentifier(fact.id)
                }
            }
        }
        .accessibilityIdentifier("club.detail.factsGrid")
    }

    /// MP `.ov-fact` (wxss:1018-1038): a surface-strong block, radius lg, padding 24 / 20 / 24 / 28 rpx, centred value
    /// (label 600, primary) over its micro secondary label, gap 6 rpx.
    private func cell(_ fact: Fact) -> some View {
        VStack(alignment: .center, spacing: ClubMP.rpx(6)) {
            // One line at its full width, so ViewThatFits stacks the labelled rows instead of wrapping a cell (sweep en-d4-detail).
            Text(verbatim: fact.value)
                .cyText(.label, weight: .semibold)
                .foregroundStyle(CYColor.textPrimary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
            Text(LocalizedStringKey(fact.labelKey))
                .cyText(.micro)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .foregroundStyle(CYColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, ClubMP.rpx(24))
        .padding(.bottom, ClubMP.rpx(24))
        .padding(.leading, ClubMP.rpx(28))
        .padding(.trailing, ClubMP.rpx(20))
        .background(CYColor.bgSurfaceStrong, in: RoundedRectangle(cornerRadius: ClubMP.rpx(32), style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(fact.id)
    }
}

/// Configuration for the inline header Join / Re-apply / Pending CTA (MP detail wxml:74-77 `profile-cta`).
@MainActor
private struct ClubDetailHeaderJoinConfig {
    let club: ClubRecord
    let identity: ClubReadIdentity
    let coordinator: ClubActionCoordinator
    var onSignIn: (() -> Void)? = nil
    let onReadbackStarted: () -> UInt64
    let onReadback: (ClubRecord, ClubReadIdentity, UInt64) -> Void
}

/// Inline header `加入 / 申请加入 / 重新申请 / 等待审核` CTA on the right side of the club name/meta row,
/// matching MP `pages/club/detail/index.wxml:74-77` with a native `CYSheet` (no ✕) for reviewed applications.
@MainActor
private struct ClubDetailHeaderJoinHost<Leading: View>: View {
    let config: ClubDetailHeaderJoinConfig
    @ViewBuilder let leading: () -> Leading

    @State private var ownerID = UUID()
    @State private var revision: UInt64 = 0
    @State private var generation: UInt64 = 0
    @State private var issueKey: String? = nil
    @State private var task: Task<Void, Never>? = nil
    @State private var submitPhase: CYSubmitPhase = .idle
    @State private var joinMessage = ""
    @State private var applySheet = false
    @State private var rewardAction: ClubAction? = nil
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.dynamicTypeSize) private var typeSize
    @QuestifyReduceMotion private var reduceMotion

    private var club: ClubRecord { config.club }
    private var identity: ClubReadIdentity { config.identity }
    private var coordinator: ClubActionCoordinator { config.coordinator }

    private var signInAction: (() -> Void)? {
        config.onSignIn ?? rootSignIn.signedOutAction(fallback: rootTabSwitch)
    }

    private var availability: ClubActionAvailability {
        ClubActionAvailability.resolve(club, viewerIsMerchant: coordinator.viewerIsMerchant)
    }

    private var isWorking: Bool { submitPhase == .working }

    var body: some View {
        let _ = revision
        let state = coordinator.state(clubID: club.id)
        let signedIn = coordinator.identity == identity && identity.isSignedIn
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(alignment: .bottom, spacing: CYDS.Space.x2) {
                leading()
                Spacer(minLength: 0)
                if !typeSize.isAccessibilitySize {
                    headerCTA(state: state, signedIn: signedIn)
                }
            }
            if typeSize.isAccessibilitySize {
                headerCTA(state: state, signedIn: signedIn)
            }
            if signedIn {
                statusBanner(state)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: submitPhase)
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: issueKey)
        .cySheet(isPresented: $applySheet) { applySheetContent }
        .onChange(of: identity) { _, _ in reset() }
        .onChange(of: club.id) { old, _ in reset(clubID: old) }
        .onDisappear { reset() }
    }

    @ViewBuilder private func headerCTA(state: ClubActionState, signedIn: Bool) -> some View {
        if !signedIn {
            if let signIn = signInAction, !club.isJoined, !club.isOwner {
                CYPillButton(
                    LocalizedStringKey(floatingKey(club.needsApproval ? .apply : .join)),
                    style: .primary,
                    fullWidth: false,
                    compact: true,
                    action: signIn
                )
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityIdentifier("club.action.signIn")
            }
        } else {
            primaryControl(state)
        }
    }

    @ViewBuilder private func statusBanner(_ state: ClubActionState) -> some View {
        if showsStatusCard(state) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                CYScreenOfflineWriteBanner(
                    routes: ["/api/club/join", "/api/club/quit"],
                    session: offlineWriteSession.session
                )
                stateMessage(state)
                if !coordinator.isConfigured {
                    Text("club.action.unavailable").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
                if let reward = rewardAction, reward != .leave {
                    Label {
                        Text(LocalizedStringKey(reward == .apply ? "club.membership.pending" : "club.membership.joined"))
                            .cyTextSwap(value: reward)
                    } icon: {
                        Image(systemName: reward == .apply ? "clock" : "checkmark.circle.fill")
                            .foregroundStyle(reward == .apply ? CYColor.warningText : CYColor.successText)
                    }
                    .cyText(.meta)
                }
                if let issueKey {
                    Text(LocalizedStringKey(issueKey))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.danger)
                        .accessibilityIdentifier("club.action.error")
                }
                if floatingGatedText {
                    Text(LocalizedStringKey(availabilityKey))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("club.action.gated")
                }
            }
            .padding(CYDS.Space.x3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        }
    }

    @ViewBuilder private func primaryControl(_ state: ClubActionState) -> some View {
        if coordinator.isConfigured, case .available(let action) = availability,
           action != .leave, rewardAction != action {
            if action == .apply {
                Button(LocalizedStringKey(actionKey(.apply))) {
                    applySheet = true
                }
                .buttonStyle(.cy(.primary, fullWidth: false, isLoading: isWorking))
                .fixedSize(horizontal: true, vertical: false)
                .disabled(state.preventsNewAction || isWorking)
                .accessibilityIdentifier("club.action.apply")
            } else {
                Button(LocalizedStringKey(floatingKey(action))) {
                    runDirectJoin(action)
                }
                .buttonStyle(.cy(.primary, fullWidth: false, isLoading: isWorking))
                .fixedSize(horizontal: true, vertical: false)
                .disabled(state.preventsNewAction || isWorking)
                .accessibilityIdentifier("club.action.\(action.rawValue)")
            }
        } else if availability == .pending {
            Button(LocalizedStringKey(availabilityKey)) {}
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .fixedSize(horizontal: true, vertical: false)
                .disabled(true)
                .accessibilityIdentifier("club.action.gated")
        }
    }

    private var applySheetContent: some View {
        let state = coordinator.state(clubID: club.id)
        let valid = ClubApplicationMessage.isValid(joinMessage, for: .apply)
        return CYSheet(LocalizedStringKey(actionKey(.apply)), detents: [.half, .full]) {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                Text(verbatim: club.name)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Text("club.application.prompt")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                TextField(text: $joinMessage, prompt: Text("club.application.placeholder"), axis: .vertical) {
                    Text("club.admission.messageLabel", tableName: "ClubApplicationMessage")
                }
                .lineLimit(2...4)
                .padding(CYDS.Space.x3)
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                .disabled(isWorking || state.preventsNewAction)
                .accessibilityIdentifier("club.application.message")
                if !valid && !ClubApplicationMessage.isMissingRequiredMessage(joinMessage) {
                    Text("club.application.messageTooLong")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.danger)
                        .accessibilityIdentifier("club.application.messageTooLong")
                }
                if let issueKey {
                    Text(LocalizedStringKey(issueKey))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.danger)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
            }
        } footer: {
            VStack(spacing: CYDS.Space.x2) {
                CYSubmitButton("admission.submit", doneTitle: "club.membership.pending", phase: submitPhase) {
                    runDirectJoin(.apply)
                }
                .disabled(state.preventsNewAction || !valid)
                .accessibilityIdentifier("club.application.submit")
                CYButton("common.cancel", variant: .secondary) {
                    applySheet = false
                }
                .disabled(isWorking)
                .accessibilityIdentifier("club.application.cancel")
            }
        }
    }

    @ViewBuilder private func stateMessage(_ state: ClubActionState) -> some View {
        switch state {
        case .outcomeUnknown:
            Text("club.action.unknown").cyText(.meta).accessibilityIdentifier("club.action.unknown")
            Button("club.action.readback") { readBack() }
                .buttonStyle(.cy(.link, fullWidth: false))
                .disabled(isWorking || !coordinator.isConfigured)
                .accessibilityIdentifier("club.action.readback")
        case .acknowledged(let receipt):
            if rewardAction == .apply {
                Text("club.detail.applySubmitted").cyText(.meta).accessibilityIdentifier("club.action.applySubmitted")
            } else if let message = receipt.message, !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(verbatim: message).cyText(.meta).accessibilityIdentifier("club.action.serverMessage")
            } else {
                Text("club.action.acknowledged").cyText(.meta).accessibilityIdentifier("club.action.acknowledged")
            }
        case .notSent:
            Text("club.action.notSent").cyText(.meta).accessibilityIdentifier("club.action.notSent")
        case .rejected(let failure):
            Text("club.action.rejected").cyText(.meta).foregroundStyle(CYDS.Tone.danger)
            if let message = failure.message {
                Text(verbatim: message).cyText(.meta).accessibilityIdentifier("club.action.serverMessage")
            }
        default:
            EmptyView()
        }
    }

    private var floatingGatedText: Bool {
        switch availability {
        case .merchant, .unsupportedStatus: return true
        case .owner, .available, .pending: return false
        }
    }

    private func showsStatusCard(_ state: ClubActionState) -> Bool {
        if state != .idle || !coordinator.isConfigured || issueKey != nil { return true }
        if rewardAction != nil { return true }
        return floatingGatedText
    }

    private var availabilityKey: String {
        switch availability {
        case .owner: return "club.action.owner"
        case .pending: return "club.membership.pending"
        case .merchant: return "club.action.merchant"
        case .unsupportedStatus: return "club.action.unsupported"
        case .available: return "club.action.membership"
        }
    }

    private func floatingKey(_ action: ClubAction) -> String {
        action == .join ? "club.detail.join.capsule" : actionKey(action)
    }

    private func actionKey(_ action: ClubAction) -> String {
        if action == .apply && club.myJoinStatus == 2 { return "club.action.reapply" }
        switch action {
        case .join: return "club.action.join"
        case .apply: return "club.action.apply"
        case .leave: return "club.action.leave"
        }
    }

    private func runDirectJoin(_ action: ClubAction) {
        guard !isWorking, coordinator.identity == identity else { return }
        generation &+= 1
        let operation = generation, snapshot = identity, clubID = club.id
        let reviewedMessage = action == .apply ? ClubApplicationMessage.trimmed(joinMessage) : ""
        let offlineSession = offlineWriteSession.session
        submitPhase = .working; issueKey = nil
        task = Task {
            do {
                let value = try await coordinator.prepare(clubID: clubID, action: action, expectedIdentity: snapshot, ownerID: ownerID, joinMessage: reviewedMessage)
                guard !Task.isCancelled, operation == generation, coordinator.identity == snapshot else { coordinator.cancel(value); return }
                var readbackGeneration: UInt64?
                _ = await SessionOfflineSyncModel.shared.performWriteOptIn(
                    environmentSession: offlineSession,
                    routes: ["/api/club/join"]
                ) {
                    await coordinator.confirm(value, onReadbackStarted: { readbackGeneration = config.onReadbackStarted() })
                }
                guard operation == generation, !Task.isCancelled, coordinator.identity == snapshot else { return }
                revision &+= 1
                let currentState = coordinator.state(clubID: club.id)
                if case .acknowledged = currentState {
                    rewardAction = action
                    submitPhase = .done
                    if applySheet { applySheet = false }
                } else if case .rejected = currentState {
                    submitPhase = .failed
                } else {
                    submitPhase = .idle
                }
                if let readbackGeneration, case .received(let detail) = coordinator.readback(clubID: club.id), detail.id == club.id {
                    config.onReadback(detail, snapshot, readbackGeneration)
                }
            } catch {
                guard operation == generation, coordinator.identity == snapshot, !Task.isCancelled else { return }
                issueKey = (error as? ClubActionBlock) == .eligibilityChanged ? "club.action.changed" : "club.action.prepareFailed"
                submitPhase = .failed
            }
        }
    }

    private func readBack() {
        guard !isWorking, coordinator.identity == identity else { return }
        generation &+= 1
        let operation = generation, snapshot = identity
        submitPhase = .working; issueKey = nil
        task = Task {
            var readbackGeneration: UInt64?
            _ = await coordinator.readBack(clubID: club.id, ownerID: ownerID, onStarted: { readbackGeneration = config.onReadbackStarted() })
            guard operation == generation, !Task.isCancelled, coordinator.identity == snapshot else { return }
            submitPhase = .idle; revision &+= 1
            if let readbackGeneration, case .received(let detail) = coordinator.readback(clubID: club.id), detail.id == club.id {
                config.onReadback(detail, snapshot, readbackGeneration)
            }
        }
    }

    private func reset(clubID: Int? = nil) {
        generation &+= 1; task?.cancel(); task = nil
        coordinator.synchronizeSession()
        coordinator.leaveScreen(clubID: clubID ?? club.id, expectedIdentity: identity, ownerID: ownerID)
        submitPhase = .idle; issueKey = nil; rewardAction = nil
        applySheet = false; joinMessage = ""; revision &+= 1
    }
}
