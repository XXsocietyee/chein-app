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
            List {
                // Mini-program club tab: 「创建你自己的俱乐部」 stays pinned above the list; merchants never see it.
                // verify-r1 2.3 / N-15: at or above the creation limit, do not offer what cannot be done. The quota line
                // below keeps the warning, and the owned clubs are the first rows of the list.
                if !discoveryScope.isMerchantViewer, let operations = management?.operations, !Self.atCreationLimit(page) {
                    Section {
                        let prompt = Text("club.tab.createPrompt")
                            .fixedSize(horizontal: false, vertical: true)
                        let create = ClubOperationsEntryButton(target: .create, identity: reader.clubIdentity, access: operations.access, coordinator: operations.coordinator, hostApplication: management?.governance)
                            .buttonStyle(.cy(.primary, fullWidth: typeSize.isAccessibilitySize))
                        if typeSize.isAccessibilitySize {
                            VStack(alignment: .leading, spacing: CYSpacing.sm) { prompt; create }
                        } else {
                            HStack(spacing: CYSpacing.md) { prompt; Spacer(minLength: CYSpacing.sm); create.fixedSize().layoutPriority(1) }
                        }
                    }
                }
                // Core page model facts: shown only when the server sent `leaderStatus`; counts it omitted stay an em dash.
                if let page, !discoveryScope.isMerchantViewer, page.leader != .hidden {
                    Section {
                        ClubLeaderQuotaLine(leader: page.leader)
                            .accessibilityIdentifier("clubTab.leaderQuota")
                    }
                }
                // Mini-program club tab is one list: created → joined → nearby (merchants: nearby only), no group headers.
                let nearby = locality.nearby(home.nearby, in: discoveryScope)
                if discoveryScope.isMerchantViewer {
                    localityStatus
                    merchantNearbySection(nearby, page: page)
                } else if ClubTabPresentation.isEmpty(home, nearby: nearby, merchant: false) {
                    Section { playerEmpty }
                } else {
                    // Source talent/list (2026-09-18): one list, created → joined → nearby, no group headers.
                    Section {
                        clubRows(home.owned, identifier: "club.home.owned", section: .owned, page: page)
                        clubRows(home.joined, identifier: "club.home.joined", section: .joined, page: page)
                        clubRows(nearby, identifier: "club.home.nearby", section: .nearby, page: page)
                    }
                }
                // r10 N-09b: one system Section for the queued /api/club/join writes (it collapses when there are none),
                // not a banner inside every club row. MP talent/list/index.wxml has no per-row offline chrome.
                CYScreenOfflineWriteSection(routes: ["/api/club/join"], session: offlineWriteSession.session)
                // r11 A8-03: MP talent/list/index.wxml:57-95 — the 俱乐部 tab is the 创建俱乐部 row plus one club list and
                // nothing else (:64-65). The governance entries (主理人状态 lives in 设置 / 创建俱乐部; club posts in 帖文),
                // 我创建的俱乐部 (already the first rows above) and the 俱乐部活动 section left the tab root; 查找俱乐部 is the
                // toolbar magnifying glass below. Club events stay on each club's detail page.
            }
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: locality.phase(in: discoveryScope))
        }
        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        }
        }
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
        // mp-club r3 (MP talent/list wxml:19-20, owner 2026-10-29): the page is titled 发现 on both top tabs; the tab bar
        // item stays 俱乐部 (components/tabBar).
        .cyRootHeader(.club, titleKey: "club.tab.title")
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
    /// Merchant-only status above the list. Ready state becomes the list's section header instead.
    @ViewBuilder private var localityStatus: some View {
        switch locality.phase(in: discoveryScope) {
        case .idle, .loading:
            Section {
                CYSkeleton(variant: .row, label: "club.locality.loading")
                    .accessibilityIdentifier("club.home.locality.loading")
            }
            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        case .unavailable:
            Section {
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
    private func merchantNearbySection(_ rows: [ClubRecord], page: ClubTabPageModel?) -> some View {
        Section {
            if rows.isEmpty {
                ContentUnavailableView {
                    Label {
                        Text(LocalizedStringKey(locality.phase(in: discoveryScope) == .ready ? "club.tab.empty.merchant" : "club.emptyNearby"))
                            .accessibilityIdentifier("club.home.nearby.empty")
                    } icon: { Image(systemName: "mappin.and.ellipse") }
                }
            }
            clubRows(rows, identifier: "club.home.nearby", section: .nearby, page: page)
        } header: {
            if locality.phase(in: discoveryScope) == .ready {
                Text("club.locality.ready")
                    .accessibilityIdentifier("club.home.locality.ready")
            }
        }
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
            // Keep the Join / Apply pill mounted while the request is in flight. The card moves the avatar into its
            // own strip and then settles the pill; swapping in `.none` would drop the control and jump the footer.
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
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                // Same row as Find clubs (sweep beb1e5567): a full-width text column, the action on its own line under
                // the text, aligned with the club name, so a trailing pill never wraps the place and tag lines.
                Button { openedClubID = club.id } label: {
                    clubRowLabel(club, section: section, page: page)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
                .accessibilityIdentifier(identifier + ".\(club.id)")
                .cyHeroSource(club.id, in: hero)
                clubRowTrailing(club, action: action, morph: morph, section: section, identifier: identifier + ".\(club.id)")
                    .padding(.leading, typeSize.isAccessibilitySize ? 0 : 48 + CYSpacing.md)
                if case .notice(let key)? = inline {
                    Text(LocalizedStringKey(key)).font(.footnote).foregroundStyle(.secondary)
                        .accessibilityIdentifier("club.home.join.notice.\(club.id)")
                }
            }
        }
    }
    /// Native club row: a small logo (cover for nearby clubs), the name, place and member count, and the club's tags.
    private func clubRowLabel(_ club: ClubRecord, section: ClubTabPresentation.Section, page: ClubTabPageModel?) -> some View {
        let imageURL = section == .nearby ? QuestifyCardArtwork.safeURL(club.cover) ?? QuestifyCardArtwork.safeURL(club.logo)
            : QuestifyCardArtwork.safeURL(club.logo)
        let topicCount: ClubTabPageModel.Count? = section == .nearby ? nil
            : page?.rows.first(where: { $0.id == club.id && $0.section == section })?.topicCount
        // Plain HStack, not `Label`: a List row squeezes a Label icon into its fixed icon column (Find clubs, sweep
        // 0446d1c4f), and the action under the row needs the text to start at thumbnail + `CYSpacing.md`.
        return HStack(spacing: CYSpacing.md) {
            ClubRowThumbnail(url: imageURL, name: club.name, clubID: club.id)
            VStack(alignment: .leading, spacing: 2) {
                ClubName(value: club.name)
                    .font(.headline)
                    .multilineTextAlignment(.leading)
                // G8-pages club (MP components/cy/club-card wxml:9-13): the city with its pin on every card, then one data
                // line 「N 位成员 · N 个近期团」, then the tags.
                if let place = clubPlace(club) {
                    Label { Text(verbatim: place) } icon: { Image(systemName: "mappin") }
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                if let data = clubDataLine(club, topicCount: topicCount) {
                    data.font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                }
                ClubTabTagLine(club: club, section: section)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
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
