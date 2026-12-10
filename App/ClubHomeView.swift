import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Place inside the root's existing NavigationStack. This view never uses entry role as access.
@MainActor
struct ClubHomeView<Reader: ClubReading & ObservableObject>: View {
    /// The server said how many clubs this account owns and the limit, and there is no room left.
    static func atCreationLimit(_ page: ClubTabPageModel?) -> Bool {
        guard let page, page.leader != .hidden else { return false }
        switch page.leader.quota {
        case .full, .over: return true
        case .within, .unknown: return false
        }
    }
    @ObservedObject var reader: Reader
    var onSignIn: (() -> Void)? = nil
    var actionCoordinator: ClubActionCoordinator? = nil
    var management:ClubManagementContext? = nil
    var community: ClubCommunityContext? = nil
    var publicRoster: ClubPublicRosterReader? = nil
    /// Home events carry topic IDs. The session host supplies its existing gated destination.
    var topicDestination: ((Int) -> AnyView)? = nil
    /// Retained callback for hosts that own a value-based navigation path.
    var onTopicDestination: ((Int) -> Void)? = nil
    /// chein://club/<id>/join: open this club's detail once, then clear it. The detail keeps its own join confirmation.
    var requestedClubID: Binding<Int?>? = nil
    /// Kept for existing call sites; the 帖文 tab no longer mounts the author delete block (A8-05).
    var authorSquare: (any SquareReading)? = nil
    /// MP `talent/list?tab=feed` (A8-04): opens on 帖文 once; nil keeps 俱乐部.
    var initialTopTab: ClubTabPresentation.TopTab? = nil
    /// mp-nav r3: a link / share card to MP `talent/list?tab=feed` while this tab root is already mounted (MP onLoad
    /// index.js:290). Applied once, then cleared; ignored when the 帖文 feed is unavailable.
    var requestedTopTab: Binding<ClubTabPresentation.TopTab?>? = nil
    /// Optional IM inbox destination & unread reader (MP `pages/talent/list/index.wxml:14-17`); defaults to AppSession when available.
    var inboxDestination: (() -> AnyView)? = nil
    var imUnreadReader: (any IMUnreadTotalReading)? = nil
    @State private var appliedInitialTopTab = false
    @State private var locality = MerchantClubDiscoveryState()
    /// Card or inline Join pill tapped; both open the gated detail, which still owns the membership action.
    @State private var openedClubID: Int? = nil
    /// Inline Join pill state per club id. `.join` runs the same coordinator path as `ClubActionPanel` (prepare, then
    /// confirm) without leaving the list; `.apply` needs a reviewed message and approval, so it still opens the detail.
    @State private var inlineJoin: [Int: InlineJoin] = [:]
    @State private var inlineOwnerID = UUID()
    private enum InlineJoin: Equatable { case working, joined, pending, notice(String) }
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    @QuestifyReduceMotion private var reduceMotion
    /// Club cards zoom into the detail they open; `cyHeroSource` ids are the club id.
    @Namespace private var hero
    private var discoveryScope: ClubDiscoveryScope { reader.clubDiscoveryScope }
    /// Source talent/list top tabs 帖文 / 俱乐部; it opens on 俱乐部 and loads the feed only when chosen.
    @State private var topTab = ClubTabPresentation.TopTab.club
    @State private var showingAIDesignSheet = false
    @State private var imUnreadCount = 0
    @State private var adoptedAIPlanTitle: String? = nil
    @State private var pendingAICreateOpen = false
    @State private var aiCreateVisit: ClubProfileDraftVisit? = nil
    private var resolvedIMUnreadReader: (any IMUnreadTotalReading)? {
        imUnreadReader ?? (reader as? AppSession)?.imUnreadTotalReader
    }
    private var resolvedInboxDestination: AnyView? {
        if let inboxDestination { return inboxDestination() }
        if let session = reader as? AppSession, session.account != nil {
            return AnyView(SessionMessagingHome(session: session))
        }
        return nil
    }
    var body: some View {
        VStack(spacing: 0) {
        if community != nil {
            // Mini-program talent/list: bare text tabs (帖文 / 俱乐部) with 2pt white underline.
            CYTextTabBar(
                ClubTabPresentation.TopTab.allCases.map { tab in
                    CYTabBarItem(tab, verbatim: appLocalized(String.LocalizationValue(tab.key), locale: locale))
                },
                selection: $topTab
            )
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x1)
            .zIndex(1)
            // One container: without it the label and id below landed on both tab buttons, so VoiceOver read
            // 帖文 as "俱乐部" too (combined-r4 verify).
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("clubTab.topTabs")
            .accessibilityLabel(Text("club.title"))
        }
        if topTab == .feed, let community {
            // 帖文: the existing community feed (like / comment / repost / share / follow). Not rebuilt.
            VStack(spacing: 0) {
                // A8-05: MP talent/list 帖文 has no author delete block and no placeholder dash above the feed; deleting
                // one's own posts lives on 我的帖文 / 帖文详情 (A4-02).
                MPPassExploreCard()
                    .padding(.horizontal, CYSpacing.pageHorizontal)
                    .padding(.bottom, CYSpacing.sm)
                ClubCommunityFeedView(context: community, identity: reader.clubIdentity, onSignIn: onSignIn)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        } else {
        ClubReadScreen(reader: reader, accessibilityPrefix: "club.home", usesClubTabStates: true, onSignIn: onSignIn,
                       load: { try await loadTab() }) { loaded in
            let home = loaded.home
            let page = loaded.page
            let nearby = locality.nearby(home.nearby, in: discoveryScope)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    if let adoptedTitle = adoptedAIPlanTitle, !discoveryScope.isMerchantViewer {
                        CYGroupedSectionCard {
                            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                                HStack(spacing: CYDS.Space.x2) {
                                    Image(systemName: "sparkles")
                                        .cyText(.meta)
                                        .foregroundStyle(CYDS.Tone.text)
                                    Text("club.ai.adopted.banner")
                                        .cyText(.caption, weight: .semibold)
                                        .foregroundStyle(CYDS.Tone.text2)
                                    Spacer(minLength: CYDS.Space.x1)
                                    Button("club.ai.adopted.clear") {
                                        CYHaptics.selection.play()
                                        adoptedAIPlanTitle = nil
                                    }
                                    .buttonStyle(.cy(.text, fullWidth: false))
                                    .accessibilityIdentifier("clubTab.adoptedAIPlan.clear")
                                }
                                Text(verbatim: adoptedTitle)
                                    .cyText(.cardTitle)
                                    .foregroundStyle(CYDS.Tone.text)
                                if management?.operations != nil {
                                    Button("club.ai.adopted.createClub") {
                                        CYHaptics.selection.play()
                                        openAICreateClubSheet()
                                    }
                                    .buttonStyle(.cy(.secondary, fullWidth: false))
                                    .accessibilityIdentifier("clubTab.adoptedAIPlan.create")
                                }
                            }
                        }
                        .accessibilityIdentifier("clubTab.adoptedAIPlan")
                    }
                    // Mini-program talent/list: 「创建你自己的俱乐部」 stays pinned above the list; merchants never see it.
                    if !discoveryScope.isMerchantViewer, let operations = management?.operations, !Self.atCreationLimit(page) {
                        CYGroupedSectionCard {
                            let prompt = Text("club.tab.createPrompt")
                                .cyText(.cardTitle)
                                .foregroundStyle(CYDS.Tone.text)
                                .fixedSize(horizontal: false, vertical: true)
                            // MP talent/list onClubApply: a viewer the server says is not a host goes to 申请成为主理人
                            // (club/apply) first; an unknown status keeps 创建俱乐部, whose page still offers the application.
                            let hostApply = page?.leader.isClubLeader == false ? management?.governance : nil
                            let create = Group {
                                if let hostApply {
                                    ClubTabHostApplyLink(identity: reader.clubIdentity, governance: hostApply)
                                } else {
                                    ClubOperationsEntryButton(target: .create, identity: reader.clubIdentity, access: operations.access, coordinator: operations.coordinator, hostApplication: management?.governance)
                                }
                            }
                                .buttonStyle(.cy(.primary, fullWidth: typeSize.isAccessibilitySize))
                            let aiDesign = Button {
                                CYHaptics.selection.play()
                                showingAIDesignSheet = true
                            } label: {
                                Label("AI 策划", systemImage: "sparkles")
                            }
                            .buttonStyle(.cy(.secondary, fullWidth: typeSize.isAccessibilitySize))
                            .accessibilityIdentifier("clubTab.openAIDesign")
                            if typeSize.isAccessibilitySize {
                                VStack(alignment: .leading, spacing: CYDS.Space.x3) { prompt; create; aiDesign }
                            } else {
                                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                                    HStack(spacing: CYDS.Space.x3) { prompt; Spacer(minLength: CYDS.Space.x2); create.fixedSize().layoutPriority(1) }
                                    aiDesign
                                }
                            }
                        }
                    }
                    // Core page model facts: shown only when the server sent `leaderStatus`; counts it omitted stay an em dash.
                    if let page, !discoveryScope.isMerchantViewer, page.leader != .hidden {
                        CYGroupedSectionCard {
                            ClubLeaderQuotaLine(leader: page.leader)
                                .accessibilityIdentifier("clubTab.leaderQuota")
                        }
                    }
                    if discoveryScope.isMerchantViewer {
                        localityStatus
                        merchantNearbySection(nearby, page: page)
                    } else if ClubTabPresentation.isEmpty(home, nearby: nearby, merchant: false) {
                        CYGroupedSectionCard { playerEmpty }
                    } else {
                        // MP UI-19 continuous club card stream: my created → my joined → nearby (no section header split).
                        clubRows(home.owned, identifier: "club.home.owned", section: .owned, page: page)
                        clubRows(home.joined, identifier: "club.home.joined", section: .joined, page: page, arrivalBase: home.owned.count)
                        clubRows(nearby, identifier: "club.home.nearby", section: .nearby, page: page, arrivalBase: home.owned.count + home.joined.count)
                    }
                    CYScreenOfflineWriteSection(routes: ["/api/club/join"], session: offlineWriteSession.session)
                        .padding(.horizontal, CYDS.Space.pageX)
                    Color.clear.frame(height: CYDS.Size.tabBarClearance)
                }
                .padding(.top, CYDS.Space.x2)
            }
            .scrollIndicators(.hidden)
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: locality.phase(in: discoveryScope))
        }
        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        }
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: topTab)
        .navigationDestination(item: $openedClubID) { id in
            ClubDetailView(id: id, reader: reader, onSignIn: onSignIn, actionCoordinator: actionCoordinator, management:management, community:community, publicRoster:publicRoster)
                .cyHeroDestinationWithFallback(id, in: hero)
                .cyPushedChrome()
        }
        .onAppear {
            guard !appliedInitialTopTab else { return }
            appliedInitialTopTab = true
            if let initialTopTab, community != nil { topTab = initialTopTab }
        }
        .onChange(of: requestedClubID?.wrappedValue, initial: true) { _, id in
            guard let id else { return }
            openedClubID = id; requestedClubID?.wrappedValue = nil
        }
        .onChange(of: requestedTopTab?.wrappedValue, initial: true) { _, tab in
            guard let tab else { return }
            if community != nil { topTab = tab }
            requestedTopTab?.wrappedValue = nil
        }
        // MP pages/talent/list/index.wxml:12: centered top title 「俱乐部」.
        .cyRootHeader(.club, titleKey: "club.title")
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .toolbar {
            // MP pages/talent/list/index.wxml:14-17: top-bar IM unread inbox entry with red count badge when imUnread > 0.
            if let destination = resolvedInboxDestination {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        destination.cyPushedChrome()
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "bubble.left.and.bubble.right")
                            if imUnreadCount > 0 {
                                Text(verbatim: imUnreadCount > 99 ? "99+" : "\(imUnreadCount)")
                                    .cyText(.caption, weight: .semibold)
                                    .monospacedDigit()
                                    .foregroundStyle(Color.white)
                                    .padding(.horizontal, CYDS.Space.x1)
                                    .frame(minWidth: 16, minHeight: 16)
                                    .background(CYDS.Tone.danger, in: Capsule())
                                    .offset(x: 8, y: -6)
                                    .accessibilityIdentifier("club.im.unreadBadge")
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(Text("im.entry.inbox"))
                        .accessibilityValue(imUnreadCount > 0 ? Text(verbatim: imUnreadCount > 99 ? "99+" : "\(imUnreadCount)") : Text(""))
                    }
                    .accessibilityIdentifier("club.im.inbox")
                }
            }
            if !discoveryScope.isMerchantViewer && (topTab == .club || community == nil) {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        CYHaptics.selection.play()
                        showingAIDesignSheet = true
                    } label: {
                        Label("AI 策划", systemImage: "sparkles")
                    }
                    .accessibilityIdentifier("club.openAIDesign")
                }
            }
            // r11 A8-03: 查找俱乐部 moved off the list into the toolbar; only on the 俱乐部 top tab, like before.
            ToolbarItem(placement: .topBarTrailing) {
                if topTab == .club || community == nil {
                    NavigationLink {
                        ClubDirectoryView(reader: reader, onSignIn: onSignIn, actionCoordinator: actionCoordinator, management:management, community:community, publicRoster:publicRoster)
                            .cyPushedChrome()
                    } label: {
                        Label("club.directory", systemImage: "magnifyingglass")
                    }
                    .accessibilityIdentifier("club.openDirectory")
                }
            }
            // r9 A4-04b: MP talent/list/index.js:585-600 onShareAppMessage shares the hub page itself.
            ToolbarItem(placement: .topBarTrailing) {
                R9PublicShareButton(url: PublicContentShareLink.clubHub(tab: topTab.rawValue),
                                    copyText: PublicContentShareLink.clubHubCopyText(tab: topTab.rawValue),
                                    identifier: "clubTab.share")
            }
        }
        .environment(\.clubEnrollmentProfile, management?.governance?.enrollmentProfile)
        .environment(\.clubCustomerTopics, management?.governance?.customerTopics ?? .init())
        .environment(\.clubPostPlayHost, ClubPostPlayHost.session(reader as? AppSession))
        .environment(\.clubEditDetailBody, { id in try await reader.clubDetailBody(id: id) })
        .task(id: discoveryScope) {
            if locality.phase(in: discoveryScope) != .ready { await loadLocality() }
        }
        .task(id: resolvedIMUnreadReader?.identity) {
            await loadIMUnread()
        }
        .onDisappear { locality.leaveScreen() }
        .onChange(of: discoveryScope) { _, _ in inlineJoin = [:] }
        .sheet(isPresented: $showingAIDesignSheet, onDismiss: {
            guard pendingAICreateOpen else { return }
            pendingAICreateOpen = false
            openAICreateClubSheet()
        }) {
            CYClubAIDesignSheet { adoptedTitle in
                adoptAIPlan(adoptedTitle)
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .cySheet(item: $aiCreateVisit) { opened in
            Group {
                if let operations = management?.operations {
                    NavigationStack {
                        ClubOperationsWorkspaceView(
                            target: .create,
                            identity: reader.clubIdentity,
                            access: operations.access,
                            coordinator: operations.coordinator,
                            hostApplication: management?.governance
                        )
                    }
                    .id(opened.id)
                }
            }
            .cySheet(detents: [.large])
        }
    }
    private var playerEmpty: some View {
        let keys = ClubTabPresentation.emptyKeys(merchant: false)
        return ContentUnavailableView {
            Label { Text(LocalizedStringKey(keys.title)).accessibilityIdentifier("clubTab.empty") } icon: { Image(systemName: "person.3") }
        }
        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
    }
    /// Merchant-only status above the list. Ready state becomes the list's section header instead.
    @ViewBuilder private var localityStatus: some View {
        switch locality.phase(in: discoveryScope) {
        case .idle, .loading:
            CYGroupedSectionCard {
                CYSkeleton(variant: .row, label: "club.locality.loading")
                    .accessibilityIdentifier("club.home.locality.loading")
            }
            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        case .unavailable:
            CYGroupedSectionCard {
                ContentUnavailableView {
                    Label { Text("club.locality.unavailable").accessibilityIdentifier("club.home.locality.unavailable") } icon: { Image(systemName: "wifi.slash") }
                } actions: { CYStateActions {
                    Button("action.retry") { Task { await loadLocality() } }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("club.home.locality.retry")
                } }
            }
            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        case .ready:
            EmptyView()
        }
    }
    @ViewBuilder private func merchantNearbySection(_ rows: [ClubRecord], page: ClubTabPageModel?) -> some View {
        if locality.phase(in: discoveryScope) == .ready {
            Text("club.locality.ready")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
                .padding(.horizontal, CYDS.Space.pageX + CYDS.Space.x1)
                .accessibilityIdentifier("club.home.locality.ready")
        }
        if rows.isEmpty {
            CYGroupedSectionCard {
                ContentUnavailableView {
                    Label {
                        Text(LocalizedStringKey(locality.phase(in: discoveryScope) == .ready ? "club.tab.empty.merchant" : "club.emptyNearby"))
                            .accessibilityIdentifier("club.home.nearby.empty")
                    } icon: { Image(systemName: "mappin.and.ellipse") }
                }
            }
        }
        clubRows(rows, identifier: "club.home.nearby", section: .nearby, page: page)
    }
    private func loadLocality() async {
        guard let request = locality.begin(in: discoveryScope) else { return }
        do {
            let result = try await reader.clubMerchantLocality()
            guard !Task.isCancelled else { return }
            locality.receive(result, for: request, current: discoveryScope)
        } catch {
            guard !Task.isCancelled else { return }
            locality.fail(request, current: discoveryScope)
        }
    }
    private func loadIMUnread() async {
        guard let unreadReader = resolvedIMUnreadReader, unreadReader.isConfigured, let identity = unreadReader.identity else {
            imUnreadCount = 0
            return
        }
        do {
            let total = try await unreadReader.unreadTotal()
            guard !Task.isCancelled, resolvedIMUnreadReader?.identity == identity else { return }
            imUnreadCount = max(0, total)
        } catch {
            // Keep prior count on transient read failure (MP parity).
        }
    }
    private func adoptAIPlan(_ title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        adoptedAIPlanTitle = trimmed
        #if canImport(UIKit)
        UIPasteboard.general.setItems(
            [["public.utf8-plain-text": trimmed]],
            options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(300)]
        )
        #endif
        pendingAICreateOpen = true
    }
    private func openAICreateClubSheet() {
        guard !discoveryScope.isMerchantViewer else { return }
        if let operations = management?.operations {
            let next = ClubProfileDraftVisit()
            next.bind(target: .create, identity: reader.clubIdentity, access: operations.access)
            aiCreateVisit = next
        } else {
            onSignIn?()
        }
    }
    @ViewBuilder private func clubRows(_ rows: [ClubRecord], identifier: String,
                                       section: ClubTabPresentation.Section, page: ClubTabPageModel?,
                                       arrivalBase: Int = 0) -> some View {
        ForEach(Array(rows.enumerated()), id: \.offset) { offset, club in
            let inline = inlineJoin[club.id]
            let membership = club.cardAction(viewerIsMerchant: discoveryScope.isMerchantViewer)
            let action: CYClubCardAction = {
                switch inline {
                case .joined: return .joined
                case .pending: return .pending
                default: return membership
                }
            }()
            let morph: CYMorphState = {
                switch inline {
                case .working: return .working
                case .joined, .pending: return .done
                default: return .idle
                }
            }()
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                Button { openedClubID = club.id } label: {
                    clubPhotoCard(club, action: action, section: section, page: page)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(identifier + ".\(club.id)")
                .cyHeroSource(club.id, in: hero)
                if showsInlineJoin {
                    clubRowTrailing(club, action: action, morph: morph, section: section, identifier: identifier + ".\(club.id)")
                }
                if case .notice(let key)? = inline {
                    Text(LocalizedStringKey(key))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("club.home.join.notice.\(club.id)")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            // cloud-1205 page-motion: the club cards rise in once per session, in list order across the three groups.
            .cyPageArrival("club-list", index: arrivalBase + offset)
        }
    }
    /// MP `mp-23-club-list` 1:1 full-bleed 16:10 progressive-blur club cover card (`height: 210`,
    /// `CYDS.Radius.card`, `0.5pt` specular hairline rim): top-right dark glass city badge,
    /// bottom-left bold title + member/recent-group count + compact dark glass tag pills + trailing chevron.
    private func clubPhotoCard(_ club: ClubRecord, action: CYClubCardAction,
                               section: ClubTabPresentation.Section, page: ClubTabPageModel?) -> some View {
        let coverURL = QuestifyCardArtwork.safeURL(club.cover) ?? QuestifyCardArtwork.safeURL(club.logo)
        let topicCount: ClubTabPageModel.Count? = section == .nearby ? nil
            : page?.rows.first(where: { $0.id == club.id && $0.section == section })?.topicCount
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        return Color.clear
            .frame(maxWidth: .infinity)
            .frame(minHeight: 210, maxHeight: typeSize.isAccessibilitySize ? nil : 210)
            .overlay {
                ZStack {
                    clubCoverArtwork(url: coverURL)
                    CYProgressiveCardBlur(start: 0.36) {
                        clubCoverArtwork(url: coverURL)
                    }
                }
            }
            .clipped()
            .overlay(alignment: .top) {
            clubCardTopBar(club, action: action, section: section)
        }
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                ClubName(value: club.name)
                    .cyText(.sectionTitle)
                    .foregroundStyle(Color.white)
                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                    .multilineTextAlignment(.leading)
                if let data = clubDataLine(club, topicCount: topicCount) {
                    HStack(spacing: CYDS.Space.x1) {
                        Image(systemName: "person.2")
                            .cyText(.caption)
                            .accessibilityHidden(true)
                        data
                            .cyText(.meta)
                            .monospacedDigit()
                    }
                    .foregroundStyle(Color.white.opacity(0.86))
                }
                HStack(alignment: .center, spacing: CYDS.Space.x2) {
                    clubTagPillRow(club, section: section)
                    Spacer(minLength: CYDS.Space.x2)
                    Image(systemName: "chevron.right")
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(Color.white.opacity(0.82))
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x4)
        }
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(Color.white.opacity(0.10), lineWidth: CYDS.Size.hairline)
        }
        .contentShape(shape)
        .cyPressTracking()
    }

    @ViewBuilder
    private func clubCoverArtwork(url: URL?) -> some View {
        ZStack {
            MPAsset.BannerCover.clubCoverDefault
                .resizable()
                .scaledToFill()
            if let url {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func clubTagPillRow(_ club: ClubRecord, section: ClubTabPresentation.Section) -> some View {
        let pills = clubTagPillLabels(club, section: section)
        if !pills.isEmpty {
            HStack(spacing: CYDS.Space.x2) {
                ForEach(pills, id: \.self) { label in
                    Text(verbatim: label)
                        .cyText(.caption, weight: .medium)
                        .foregroundStyle(Color.white.opacity(0.92))
                        .lineLimit(1)
                        .padding(.horizontal, CYDS.Space.x2 + 2)
                        .padding(.vertical, CYDS.Space.x1)
                        .background(Capsule().fill(Color.black.opacity(0.52)))
                        .overlay {
                            Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: CYDS.Size.hairline)
                        }
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("clubTab.tags.\(club.id)")
        }
    }

    private func clubTagPillLabels(_ club: ClubRecord, section: ClubTabPresentation.Section) -> [String] {
        let tags = ClubTabPresentation.tags(club, in: section)
        var labels = tags.labels
        if tags.freeToJoin {
            labels.append(String(localized: LocalizedStringResource("club.tab.freeToJoin", locale: locale)))
        }
        if club.prioritySignupEnabled == true {
            labels.append(String(localized: LocalizedStringResource("club.tab.prioritySignup", locale: locale)))
        }
        return Array(labels.prefix(4))
    }

    private func clubCardTopBar(_ club: ClubRecord, action: CYClubCardAction,
                                section: ClubTabPresentation.Section) -> some View {
        HStack(alignment: .center, spacing: CYDS.Space.x2) {
            if section == .owned {
                Text("club.role.creator")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, CYDS.Space.x2 + 2)
                    .padding(.vertical, CYDS.Space.x1)
                    .background(Capsule().fill(Color.black.opacity(0.45)))
                    .cyGlass(in: Capsule())
                    .overlay {
                        Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: CYDS.Size.hairline)
                    }
            } else if action == .joined || section == .joined {
                Text("club.membership.joined")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, CYDS.Space.x2 + 2)
                    .padding(.vertical, CYDS.Space.x1)
                    .background(Capsule().fill(Color.black.opacity(0.45)))
                    .cyGlass(in: Capsule())
                    .overlay {
                        Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: CYDS.Size.hairline)
                    }
            }
            Spacer(minLength: CYDS.Space.x2)
            if let place = clubPlace(club) {
                HStack(spacing: CYDS.Space.x1) {
                    Image(systemName: "mappin")
                        .cyText(.caption)
                        .accessibilityHidden(true)
                    Text(verbatim: place)
                        .cyText(.caption, weight: .medium)
                        .lineLimit(1)
                }
                .foregroundStyle(Color.white)
                .padding(.horizontal, CYDS.Space.x2 + 2)
                .padding(.vertical, CYDS.Space.x1 + 1)
                .background(Capsule().fill(Color.black.opacity(0.45)))
                .cyGlass(in: Capsule())
                .overlay {
                    Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: CYDS.Size.hairline)
                }
            }
        }
        .padding(CYDS.Space.x3)
    }
    /// Join / Apply for nearby clubs runs the inline join; a "your clubs" row's pill opens the detail, as the card did.
    @ViewBuilder private func clubRowTrailing(_ club: ClubRecord, action: CYClubCardAction, morph: CYMorphState,
                                              section: ClubTabPresentation.Section, identifier: String) -> some View {
        // G8-pages club (MP talent/list wxml:76-84, cy-club-card): the card itself is the only action — it opens the
        // club page, which owns 加入 / 申请加入 — and the only status on it is the 已加入 tag. No inline join pill and no
        // pending label on the list (`showsInlineJoin` stays off).
        switch action {
        case .join where showsInlineJoin, .apply where showsInlineJoin:
            if morph == .working {
                // One labelled spinner in the pill's place (it used to show a bare one here plus a second, labelled
                // one under the row while the same join ran).
                ProgressView { Text("club.action.working").cyShimmer(active: true) }.font(.footnote)
                    .accessibilityIdentifier("club.home.join.working.\(club.id)")
            } else {
                Button {
                    if section == .nearby { joinInline(club, action: action) } else { openedClubID = club.id }
                } label: {
                    action == .join ? Text("club.action.join") : Text("club.action.apply")
                }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .accessibilityLabel(Text(verbatim: joinSpokenLabel(club, action: action)))
                .accessibilityIdentifier(section == .nearby ? identifier + ".join" : "club.card." + (action == .join ? "join" : "apply"))
            }
        case .pending where showsInlineJoin:
            Label("club.membership.pending", systemImage: "clock")
                .labelStyle(.titleAndIcon).font(.subheadline).foregroundStyle(CYColor.warningText)
                .cyTextSwap(value: action)
        case .joined:
            Label("club.membership.joined", systemImage: "checkmark")
                .labelStyle(.titleAndIcon).font(.subheadline).foregroundStyle(.secondary)
                .cyTextSwap(value: action)
        default:
            EmptyView()
        }
    }
    private var showsInlineJoin: Bool { false }
    /// VoiceOver: the pill names its club ("Join, <club>"), so a list of Join buttons is not ambiguous.
    private func joinSpokenLabel(_ club: ClubRecord, action: CYClubCardAction) -> String {
        let verb: String = action == .join ? appLocalized("club.action.join", locale: locale) : appLocalized("club.action.apply", locale: locale)
        let name = club.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? verb : appJoinedPair(verb, name, locale: locale)
    }
    /// Join in place: one tap from the list. Anything the coordinator cannot do from here falls back to the detail.
    private func joinInline(_ club: ClubRecord, action: CYClubCardAction) {
        let identity = reader.clubIdentity
        guard action == .join, let coordinator = actionCoordinator, coordinator.isConfigured, identity.isSignedIn,
              coordinator.identity == identity, inlineJoin[club.id] != .working else { openedClubID = club.id; return }
        let id = club.id, owner = inlineOwnerID
        let offlineSession = offlineWriteSession.session
        inlineJoin[id] = .working
        Task {
            do {
                let value = try await coordinator.prepare(clubID: id, action: .join, expectedIdentity: identity, ownerID: owner)
                guard coordinator.identity == identity else { coordinator.cancel(value); inlineJoin[id] = nil; return }
                _ = await SessionOfflineSyncModel.shared.performWriteOptIn(
                    environmentSession: offlineSession,
                    routes: ["/api/club/join"]
                ) {
                    await coordinator.confirm(value)
                }
                if case .received(let detail) = coordinator.readback(clubID: id), detail.id == id {
                    inlineJoin[id] = detail.isJoined ? .joined : detail.joinPending ? .pending : .notice("club.action.acknowledged")
                    if detail.isJoined { MotionR2Checklist.shared.mark(.club) } // motion r2 R10
                    return
                }
                switch coordinator.state(clubID: id) {
                case .acknowledged: inlineJoin[id] = .notice("club.action.acknowledged")
                case .outcomeUnknown: inlineJoin[id] = .notice("club.action.unknown")
                case .rejected: inlineJoin[id] = .notice("club.action.rejected")
                default: inlineJoin[id] = .notice("club.action.notSent")
                }
            } catch {
                inlineJoin[id] = .notice((error as? ClubActionBlock) == .eligibilityChanged ? "club.action.changed" : "club.action.prepareFailed")
            }
        }
    }
    /// G8-pages club (MP cy-club-card `cc__city`): the city only.
    private func clubPlace(_ club: ClubRecord) -> String? {
        let place = club.city?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return place.isEmpty ? nil : place
    }
    /// MP cy-club-card `_data`: 「N 位成员」 and 「N 个近期团」 joined by ` · `, each only when the server sent it.
    private func clubDataLine(_ club: ClubRecord, topicCount: ClubTabPageModel.Count?) -> Text? {
        var parts: [Text] = []
        if let count = club.sourceMemberCount { parts.append(Text("club.card.memberCount \(count)")) }
        if let topics = topicCount?.literal { parts.append(Text("club.tab.topicCount \(String(topics))")) }
        guard var line = parts.first else { return nil }
        for part in parts.dropFirst() { line = line + Text(verbatim: " · ") + part }
        return line
    }
    private func eventRow(_ event: ClubHomeEvent, page: ClubTabPageModel?) -> some View {
        let title = event.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let signups = page?.events.first { $0.id == event.id }?.signupCount
        return Label {
            VStack(alignment: .leading, spacing: 2) {
                if title.isEmpty { Text("club.untitledEvent") } else { Text(verbatim: title) }
                if let signups {
                    Text("club.tab.eventSignups \(signups.text)")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .accessibilityIdentifier("club.event.signups.\(event.id)")
                }
            }
        } icon: {
            Image(systemName: "flag.checkered")
        }
    }
    /// Home facts plus the Core page model over the raw body. A reader without a raw body (capability off) yields no
    /// page model, so the tab renders exactly as before; a body that is not a usable home stays hidden too.
    private func loadTab() async throws -> ClubTabLoaded {
        async let body = reader.clubHomeBodyIfAvailable()
        let home = try await reader.clubHome()
        let raw = await body
        let merchant = discoveryScope.isMerchantViewer
        let page = try await PlayerFeedJSON.perform { raw.map { ClubTabPageModel.project(homeBody: $0, merchant: merchant) } }
        return ClubTabLoaded(home: home, page: page.flatMap { $0.phase == .ready || $0.phase == .empty ? $0 : nil })
    }
}

// MARK: - V11 Club AI Design Sheet (Discord OLED Dark, native detent sheet, no ✕ close button)

/// The player club tab's 申请成为主理人 entry (MP pages/club/apply): pushes the host-status page, which leads to the
/// become-host form or, for a confirmed host, on to creating a club.
private struct ClubTabHostApplyLink: View {
    let identity: ClubReadIdentity?
    let governance: ClubGovernanceContext
    var body: some View {
        NavigationLink {
            ClubGovernanceReadView(operation: .hostStatus, scope: .init(), identity: identity, access: governance.access, coordinator: governance.coordinator)
                .environment(\.clubEnrollmentProfile, governance.enrollmentProfile)
        } label: {
            Label("club.tab.applyHost", systemImage: "person.badge.plus")
                .labelStyle(.titleAndIcon)
        }
        .accessibilityIdentifier("clubTab.applyHost")
    }
}

@MainActor struct CYClubAIDesignSheet: View {
    private struct VibePreset: Identifiable, Equatable {
        let id: String
        let label: String
        let icon: String
        let prompt: String
        let style: String
        let durationMin: Int
    }

    private struct GeneratedIdentity: Equatable {
        let title: String
        let subtitle: String
        let badge: String
        let tags: [String]
        let welcomeCopy: String
        let storyline: String
        let nodes: [String]
        let promoCopy: String
    }

    var onAdopt: ((String) -> Void)?

    @State private var promptText = ""
    @State private var styleText = ""
    @State private var durationText = "90"
    @State private var selectedVibeID: String?
    @State private var isGenerating = false
    @State private var preview: GeneratedIdentity?
    @State private var copiedPromo = false
    @State private var generationTask: Task<Void, Never>?
    @State private var variationIndex = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    /// The four vibe presets, in the reader's language.
    private static func presets(locale: Locale) -> [VibePreset] {
        func text(_ key: String) -> String { appLocalized(String.LocalizationValue(stringLiteral: key), locale: locale) }
        return [
            .init(
                id: "jingan-night",
                label: text("club.ai.preset.jinganNight.label"),
                icon: "moon.stars.fill",
                prompt: text("club.ai.preset.jinganNight.prompt"),
                style: text("club.ai.preset.jinganNight.style"),
                durationMin: 90
            ),
            .init(
                id: "bund-family",
                label: text("club.ai.preset.bundFamily.label"),
                icon: "figure.2.and.child.holdinghands",
                prompt: text("club.ai.preset.bundFamily.prompt"),
                style: text("club.ai.preset.bundFamily.style"),
                durationMin: 150
            ),
            .init(
                id: "suzhou-photo",
                label: text("club.ai.preset.suzhouPhoto.label"),
                icon: "camera.aperture",
                prompt: text("club.ai.preset.suzhouPhoto.prompt"),
                style: text("club.ai.preset.suzhouPhoto.style"),
                durationMin: 120
            ),
            .init(
                id: "retro-cafe",
                label: text("club.ai.preset.retroCafe.label"),
                icon: "cup.and.saucer.fill",
                prompt: text("club.ai.preset.retroCafe.prompt"),
                style: text("club.ai.preset.retroCafe.style"),
                durationMin: 90
            )
        ]
    }

    init(onAdopt: ((String) -> Void)? = nil) {
        self.onAdopt = onAdopt
    }

    private var trimmedPrompt: String {
        promptText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x5) {
                headerSection
                vibeChipsSection
                inputSection
                generateActionRow

                Text("club.ai.disclaimer")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)

                if let preview {
                    previewCard(preview)
                        .transition(.opacity)

                    Button("采用这个频道方案") {
                        CYHaptics.success.play()
                        CYGlobalToast.post(
                            title: appLocalized("club.ai.adopted.toast", locale: locale),
                            subtitle: preview.title,
                            icon: "sparkles",
                            tone: .success
                        )
                        onAdopt?(preview.title)
                        dismiss()
                    }
                    .buttonStyle(.cy(.primary))
                    .accessibilityIdentifier("club.ai.adopt")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x5)
            .padding(.bottom, CYDS.Space.x8)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .onDisappear { generationTask?.cancel() }
        .accessibilityIdentifier("club.ai.designSheet")
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x2) {
                Image(systemName: "sparkles")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Text("club.ai.header.title")
                    .cyText(.sheetTitle)
                    .foregroundStyle(CYDS.Tone.text)
            }
            Text("club.ai.header.body")
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var vibeChipsSection: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYDS.Space.x2) {
                ForEach(Self.presets(locale: locale)) { preset in
                    let isSelected = selectedVibeID == preset.id
                    Button { applyPreset(preset) } label: {
                        HStack(spacing: CYDS.Space.x1) {
                            Image(systemName: preset.icon)
                                .cyText(.caption)
                            Text(verbatim: preset.label)
                                .cyText(.caption, weight: .semibold)
                        }
                        .foregroundStyle(isSelected ? CYDS.Tone.onAccent : CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x3)
                        .frame(height: CYDS.Size.chip)
                        .background(isSelected ? CYDS.Tone.accent : CYDS.Tone.raised, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(isGenerating)
                    .accessibilityIdentifier("club.ai.chip.\(preset.id)")
                }
            }
        }
    }

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text("club.ai.input.label")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                TextField("例如：静安 情侣 夜间 Citywalk 90分钟", text: $promptText, axis: .vertical)
                    .lineLimit(2...4)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .padding(CYDS.Space.x3)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                            .strokeBorder(CYDS.Tone.hairline, lineWidth: 0.5)
                    )
                    .disabled(isGenerating)
                    .accessibilityIdentifier("club.ai.prompt")
            }

            HStack(spacing: CYDS.Space.x2) {
                TextField("频道风格（选填）", text: $styleText)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text)
                    .padding(CYDS.Space.x3)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                            .strokeBorder(CYDS.Tone.hairline, lineWidth: 0.5)
                    )
                    .disabled(isGenerating)

                TextField("时长(分)", text: $durationText)
                    .cyText(.bodyCompact, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text)
                    .keyboardType(.numberPad)
                    .padding(CYDS.Space.x3)
                    .frame(width: 108)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                            .strokeBorder(CYDS.Tone.hairline, lineWidth: 0.5)
                    )
                    .disabled(isGenerating)
            }
        }
    }

    private var generateActionRow: some View {
        HStack(spacing: CYDS.Space.x3) {
            Button(preview == nil ? "club.ai.generate" : "club.ai.regenerate") {
                generatePlan()
            }
            .buttonStyle(.cy(.primary, isLoading: isGenerating))
            .disabled(trimmedPrompt.isEmpty || isGenerating)
            .accessibilityIdentifier("club.ai.generate")

            if isGenerating {
                Button("取消") {
                    generationTask?.cancel()
                    isGenerating = false
                }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .accessibilityIdentifier("club.ai.cancel")
            }
        }
    }

    private func previewCard(_ item: GeneratedIdentity) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            HStack(alignment: .top, spacing: CYDS.Space.x3) {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(verbatim: item.title)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                    Text(verbatim: item.subtitle)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                Spacer(minLength: CYDS.Space.x2)
                Label {
                    Text(verbatim: item.badge)
                        .cyText(.caption, weight: .semibold)
                } icon: {
                    Image(systemName: "seal.fill")
                }
                .foregroundStyle(CYDS.Tone.text)
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.vertical, CYDS.Space.x1)
                .cyGlass(in: Capsule())
            }

            HStack(spacing: CYDS.Space.x2) {
                ForEach(item.tags, id: \.self) { tag in
                    Text(verbatim: tag)
                        .cyText(.caption, weight: .medium)
                        .foregroundStyle(CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, CYDS.Space.x1)
                        .background(CYDS.Tone.raised, in: Capsule())
                }
            }

            previewSection(label: "club.ai.preview.welcome", body: item.welcomeCopy)
            previewSection(label: "club.ai.preview.storyline", body: item.storyline)

            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                Text("club.ai.preview.nodes \(item.nodes.count)")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text3)
                ForEach(Array(item.nodes.enumerated()), id: \.offset) { idx, node in
                    HStack(alignment: .top, spacing: CYDS.Space.x2) {
                        Text(verbatim: "\(idx + 1)")
                            .cyText(.caption, weight: .semibold, monospacedDigit: true)
                            .foregroundStyle(CYDS.Tone.text2)
                            .frame(width: 20, alignment: .leading)
                        Text(verbatim: node)
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text)
                    }
                }
            }

            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                HStack {
                    Text("club.ai.preview.promo")
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text3)
                    Spacer()
                    Button(copiedPromo ? "club.ai.preview.copied" : "club.ai.preview.copy") {
                        copyPromo(item.promoCopy)
                    }
                    .buttonStyle(.cy(.text, fullWidth: false))
                    .accessibilityIdentifier("club.ai.copyPromo")
                }
                Text(verbatim: item.promoCopy)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .strokeBorder(CYDS.Tone.hairline, lineWidth: 0.5)
        )
        .accessibilityIdentifier("club.ai.previewCard")
    }

    private func previewSection(label: LocalizedStringKey, body: String) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text(label)
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text3)
            Text(verbatim: body)
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func applyPreset(_ preset: VibePreset) {
        CYHaptics.selection.play()
        selectedVibeID = preset.id
        promptText = preset.prompt
        styleText = preset.style
        durationText = "\(preset.durationMin)"
    }

    private func generatePlan() {
        let idea = trimmedPrompt
        guard !idea.isEmpty else { return }
        CYHaptics.impactLight.play()
        isGenerating = true
        copiedPromo = false
        variationIndex += 1
        let seed = variationIndex
        let style = styleText.trimmingCharacters(in: .whitespacesAndNewlines)
        let mins = Int(durationText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 90

        generationTask?.cancel()
        generationTask = Task {
            try? await Task.sleep(for: .milliseconds(360))
            guard !Task.isCancelled else { return }
            let styleLabel = style.isEmpty ? appLocalized("club.ai.plan.styleFallback", locale: locale) : style
            let suffix = seed.isMultiple(of: 2) ? appLocalized("club.ai.plan.suffix.roam", locale: locale)
                : appLocalized("club.ai.plan.suffix.spark", locale: locale)
            let minutes = max(30, mins)
            let quotedIdea = appQuoted(idea, locale: locale)
            let built = GeneratedIdentity(
                title: "\(idea.prefix(14)) \(suffix)",
                subtitle: appLocalized("club.ai.plan.subtitle \(styleLabel) \(minutes)", locale: locale),
                badge: styleLabel,
                tags: [styleLabel, appLocalized("club.ai.plan.duration \(minutes)", locale: locale),
                       appLocalized("club.ai.plan.tag.checkin", locale: locale)],
                welcomeCopy: appLocalized("club.ai.plan.welcome \(quotedIdea)", locale: locale),
                storyline: appLocalized("club.ai.plan.storyline", locale: locale),
                nodes: [
                    appLocalized("club.ai.plan.node.start", locale: locale),
                    appLocalized("club.ai.plan.node.middle", locale: locale),
                    appLocalized("club.ai.plan.node.finish", locale: locale)
                ],
                promoCopy: appLocalized("club.ai.plan.promo \(idea) \(minutes) \(styleLabel)", locale: locale)
            )
            CYMotion.animate(.smooth, reduceMotion: reduceMotion) {
                preview = built
                isGenerating = false
            }
            CYHaptics.success.play()
        }
    }

    private func copyPromo(_ text: String) {
        #if canImport(UIKit)
        UIPasteboard.general.setItems(
            [["public.utf8-plain-text": text]],
            options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
        #endif
        CYHaptics.selection.play()
        CYGlobalToast.post(
            title: appLocalized("club.ai.promo.copied.title", locale: locale),
            subtitle: appLocalized("club.ai.promo.copied.subtitle", locale: locale),
            icon: "doc.on.doc.fill",
            tone: .success
        )
        CYMotion.animate(.snappy, reduceMotion: reduceMotion) {
            copiedPromo = true
        }
    }
}
