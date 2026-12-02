import SwiftUI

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
    /// Accessibility label of the 帖文 / 俱乐部 picker. The page title itself is 发现 (MP talent/list wxml:19, mp-club r3).
    private var screenTitle: LocalizedStringKey { "club.title" }
    var body: some View {
        VStack(spacing: 0) {
        if community != nil {
            // Mini-program talent/list: the title (system large title 发现) stays for both tabs;
            // 帖文 / 俱乐部 is a native segmented picker (native-ios-r1 §4.4).
            Picker(selection: $topTab) {
                ForEach(ClubTabPresentation.TopTab.allCases, id: \.self) { tab in
                    Text(verbatim: appLocalized(String.LocalizationValue(tab.key), locale: locale)).tag(tab)
                }
            } label: {
                Text(screenTitle)
            }
            .cyAdaptiveSegmented()
            .padding(.horizontal, CYSpacing.pageHorizontal)
            .padding(.vertical, CYSpacing.sm)
            .zIndex(1)
            // One container: without it the label and id below landed on both tab buttons, so VoiceOver read
            // 帖文 as "俱乐部" too (combined-r4 verify).
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("clubTab.topTabs")
            .accessibilityLabel(Text("club.title"))
            .cyHaptic(.selection, trigger: topTab)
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
                    // Mini-program talent/list: 「创建你自己的俱乐部」 stays pinned above the list; merchants never see it.
                    if !discoveryScope.isMerchantViewer, let operations = management?.operations, !Self.atCreationLimit(page) {
                        CYGroupedSectionCard {
                            let prompt = Text("club.tab.createPrompt")
                                .cyText(.cardTitle)
                                .foregroundStyle(CYDS.Tone.text)
                                .fixedSize(horizontal: false, vertical: true)
                            let create = ClubOperationsEntryButton(target: .create, identity: reader.clubIdentity, access: operations.access, coordinator: operations.coordinator, hostApplication: management?.governance)
                                .buttonStyle(.cy(.primary, fullWidth: typeSize.isAccessibilitySize))
                            if typeSize.isAccessibilitySize {
                                VStack(alignment: .leading, spacing: CYDS.Space.x3) { prompt; create }
                            } else {
                                HStack(spacing: CYDS.Space.x3) { prompt; Spacer(minLength: CYDS.Space.x2); create.fixedSize().layoutPriority(1) }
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
                        if !home.owned.isEmpty || !home.joined.isEmpty {
                            clubSectionHeader(locale.pick("我的俱乐部", "My Clubs"))
                            clubRows(home.owned, identifier: "club.home.owned", section: .owned, page: page)
                            clubRows(home.joined, identifier: "club.home.joined", section: .joined, page: page)
                        }
                        if !nearby.isEmpty {
                            clubSectionHeader(locale.pick("附近俱乐部", "Nearby Clubs"))
                            clubRows(nearby, identifier: "club.home.nearby", section: .nearby, page: page)
                        }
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
        .toolbar {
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
        .onDisappear { locality.leaveScreen() }
        .onChange(of: discoveryScope) { _, _ in inlineJoin = [:] }
    }
    private var playerEmpty: some View {
        let keys = ClubTabPresentation.emptyKeys(merchant: false)
        return ContentUnavailableView {
            Label { Text(LocalizedStringKey(keys.title)).accessibilityIdentifier("clubTab.empty") } icon: { Image(systemName: "person.3") }
        }
        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
    }
    private func clubSectionHeader(_ title: String) -> some View {
        Text(verbatim: title)
            .cyText(.meta, weight: .semibold)
            .foregroundStyle(CYDS.Tone.text2)
            .padding(.horizontal, CYDS.Space.pageX + CYDS.Space.x1)
            .padding(.top, CYDS.Space.x1)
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
    @ViewBuilder private func clubRows(_ rows: [ClubRecord], identifier: String,
                                       section: ClubTabPresentation.Section, page: ClubTabPageModel?) -> some View {
        ForEach(Array(rows.enumerated()), id: \.offset) { _, club in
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
        }
    }
    /// MP `components/cy/club-card`: full-width progressive-blur photo card with top logo + joined badge + city pill,
    /// and bottom club name, member/topic data line, tags, and trailing chevron.
    private func clubPhotoCard(_ club: ClubRecord, action: CYClubCardAction,
                               section: ClubTabPresentation.Section, page: ClubTabPageModel?) -> some View {
        let coverURL = QuestifyCardArtwork.safeURL(club.cover) ?? QuestifyCardArtwork.safeURL(club.logo)
        let logoURL = QuestifyCardArtwork.safeURL(club.logo)
        let topicCount: ClubTabPageModel.Count? = section == .nearby ? nil
            : page?.rows.first(where: { $0.id == club.id && $0.section == section })?.topicCount
        return CYPhotoCard(aspectRatio: typeSize.isAccessibilitySize ? 1.15 : 16 / 10) {
            ZStack {
                MPAsset.BannerCover.clubCoverDefault
                    .resizable()
                    .scaledToFill()
                if let coverURL {
                    CYAsyncImage(url: coverURL) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        } caption: {
            ClubName(value: club.name)
                .cyText(.cardTitle)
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
                .opacity(0.88)
            }
            HStack(alignment: .center, spacing: CYDS.Space.x2) {
                ClubTabTagLine(club: club, section: section)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .cyText(.caption)
                    .opacity(0.82)
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .top) {
            clubCardTopBar(club, logoURL: logoURL, action: action, section: section)
        }
    }
    private func clubCardTopBar(_ club: ClubRecord, logoURL: URL?, action: CYClubCardAction,
                                section: ClubTabPresentation.Section) -> some View {
        HStack(alignment: .center, spacing: CYDS.Space.x2) {
            ZStack {
                RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                    .fill(CYDS.Tone.card.opacity(0.88))
                if let logoURL {
                    CYAsyncImage(url: logoURL) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFit().padding(CYDS.Space.x1)
                        } else {
                            MPAsset.BrandLogo.dLogo.resizable().scaledToFit().padding(CYDS.Space.x1)
                        }
                    }
                } else {
                    MPAsset.BrandLogo.dLogo.resizable().scaledToFit().padding(CYDS.Space.x1)
                }
            }
            .frame(width: 36, height: 36)
            .accessibilityHidden(true)
            if section == .owned {
                Text("club.role.creator")
                    .cyText(.caption)
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, CYDS.Space.x1)
                    .cyGlass(in: Capsule())
            } else if action == .joined || section == .joined {
                Text("club.membership.joined")
                    .cyText(.caption)
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, CYDS.Space.x1)
                    .cyGlass(in: Capsule())
            }
            Spacer(minLength: CYDS.Space.x2)
            if let place = clubPlace(club) {
                Label {
                    Text(verbatim: place)
                } icon: {
                    Image(systemName: "mappin")
                }
                .cyText(.caption)
                .foregroundStyle(Color.white)
                .padding(.horizontal, CYDS.Space.x2)
                .padding(.vertical, CYDS.Space.x1)
                .cyGlass(in: Capsule())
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
