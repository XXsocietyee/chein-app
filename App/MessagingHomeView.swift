import SwiftUI

/// Insert in an existing NavigationStack; root must key the account subtree by session
/// revision. This initializer's identity scopes local navigation/search to one login epoch.
@MainActor
struct MessagingHomeView: View {
    let reader: any MessagingReading
    var mediaReader: (any SocialMessageMediaReading)? = nil
    var senderForConversation: ((Int)->MessageActionCoordinator?)? = nil
    var expanded: IMExpandedNavigationContext? = nil
    var squareDestination: ((@escaping () -> Void) -> AnyView)? = nil
    var predictionEntry: (() -> AnyView)? = nil
    /// mp-nav r3 (MP im/list index.js:345-349 onEmptyCta): the session inbox leaves for the 俱乐部 帖文 feed (switchTab);
    /// when set it replaces the pushed `squareDestination`.
    var emptyFeedAction: (() -> Void)? = nil
    /// R7-PC-D8-3 (MP im/list/index.wxml:1,30-33): the merchant account reads its inbox in merchant chrome.
    var merchantChrome = false
    private let identity: MessagingReadIdentity?
    @Environment(\.imCoopInviteStrip) private var coopInviteStrip
    init(reader:any MessagingReading,mediaReader:(any SocialMessageMediaReading)?=nil,senderForConversation:((Int)->MessageActionCoordinator?)?=nil,expanded:IMExpandedNavigationContext?=nil,squareDestination:((@escaping () -> Void) -> AnyView)?=nil,emptyFeedAction:(() -> Void)?=nil,predictionEntry:(() -> AnyView)?=nil,merchantChrome:Bool=false) { self.reader=reader;self.mediaReader=mediaReader;self.senderForConversation=senderForConversation;self.expanded=expanded;self.squareDestination=squareDestination;self.emptyFeedAction=emptyFeedAction;self.predictionEntry=predictionEntry;self.merchantChrome=merchantChrome;identity=reader.identity }
    /// R7-PC-D8-1 MP-first (subpackageB/pages/im/list/index.js:268-281, index.wxml:11): one tab row, 收件箱 / 发件箱.
    /// 收件箱 = received invites + every conversation; 发件箱 = only the invites I sent (no conversations).
    @State private var box: MessagingBox = .inbox
    @State private var inboxUnread = 0
    /// mp-states-b (sweep 11-29 00:30 P3, P41): signed out, the locked state replaces the whole content area, so the
    /// 收件箱/发件箱 picker, prediction entry, invite strip and search field are hidden (MP hides the invite rows on loginRequired).
    private var isSignedOut: Bool { reader.isConfigured && identity == nil }
    var body: some View {
        Group {
            if isSignedOut {
                MessagingIssueView(issue: .init(APIError.unauthorized), identifier: "messaging.list.signedOut", retry: {})
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                signedInBody
            }
        }
        .onChange(of: identity) { _, _ in box = .inbox; inboxUnread = 0 }
        .onPreferenceChange(MessagingInboxUnreadKey.self) { inboxUnread = $0 }
        .navigationTitle(isSignedOut ? Text("messaging.title") : Text(verbatim: ""))
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .themeDomain(merchantChrome ? .merchant : .player)
        .cyHideTabBar()
    }
    private var signedInBody: some View {
        MessagingConversationListView(
            reader: reader,
            mediaReader: mediaReader,
            senderForConversation: senderForConversation,
            expanded: expanded,
            squareDestination: squareDestination,
            emptyFeedAction: emptyFeedAction,
            predictionEntry: predictionEntry,
            box: $box,
            inboxUnread: inboxUnread
        )
        .id(identity)
        .background(CYDS.Tone.bg)
    }
}

private enum MessagingRailHub: Hashable {
    case messages
    case official
    case activity
    case community
    case space(String)
}

@MainActor
private struct MessagingConversationListView: View {
    let reader: any MessagingReading
    var mediaReader: (any SocialMessageMediaReading)? = nil
    var senderForConversation: ((Int)->MessageActionCoordinator?)? = nil
    var expanded: IMExpandedNavigationContext? = nil
    var squareDestination: ((@escaping () -> Void) -> AnyView)? = nil
    var emptyFeedAction: (() -> Void)? = nil
    var predictionEntry: (() -> AnyView)? = nil
    @Binding var box: MessagingBox
    let inboxUnread: Int
    @State private var showsSquare = false
    @State private var newConversation: Int?
    @State private var rowAction: IMConversationRowActionPresentation?
    @State private var readAll: IMConversationReadAllPresentation?
    @StateObject private var listModel = MessagingReadScreenModel<[MessagingConversation]>()
    @Environment(\.locale) private var locale
    @Environment(\.imCoopInviteStrip) private var coopInviteStrip
    @QuestifyReduceMotion private var reduceMotion
    @State private var query = ""
    /// nil until the reader picks a segment; the list opens on All.
    @State private var selectedTab: MessagingSegment?
    @State private var selectedHub: MessagingRailHub = .messages
    @State private var collapsedCategories: Set<String> = []
    @State private var safety: IMSafetyPresentation?
    @State private var displayLimit = 30

    private var loadedConversations: [MessagingConversation] {
        listModel.value ?? []
    }

    private var channelSpaces: [NativeChannelSpace] {
        NativeChannelSpace.project(loadedConversations)
    }

    var body: some View {
        HStack(spacing: 0) {
            discordServerRail
            discordRightPanel
        }
        .background(CYDS.Tone.bg)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if expanded != nil {
                    let conversations = loadedConversations
                    let summary = IMInboxSummary(conversations: conversations)
                    Button("im.readAll.title", systemImage: "envelope.open") {
                        presentReadAll(conversations)
                    }
                    .disabled(rowAction != nil || readAll != nil || !summary.hasUnread || !canPresentReadAll(conversations))
                    .accessibilityIdentifier("im.readAll.entryButton")
                }
            }
        }
        // MP im/list/index.js:268-276: the 收件箱 tab badge sums unread over unmuted conversations.
        .preference(key: MessagingInboxUnreadKey.self, value: MessagingInboxUnreadKey.unread(listModel.value))
        // Function audit P2-6 (MP-first): MP `subpackageB/pages/im/list` has no new-chat entry; a chat starts from a
        // profile's 发消息 (`cy/profile` → `/api/im/start`) or a roam row, never by typing a raw member ID. The
        // `IMStartConversationView` entry is gone from the inbox; `IMConversationStarter` stays for those callers.
        .navigationDestination(item: $newConversation) { id in
            MessagingHistoryView(conversationID: id, reader: reader, sender: senderForConversation?(id), mediaReader: mediaReader, expanded: expanded,
                onConversationMutationAccepted: conversationInvalidation(for: id))
        }
        // mp-nav r3: MP im/list onEmptyCta leaves the inbox for a feed page (switchTab, not a popup): push it with system back.
        .navigationDestination(isPresented: $showsSquare) {
            if let squareDestination { squareDestination { showsSquare = false } }
        }
        .cySheet(item: $rowAction) { presentation in
            let owner = listModel
            IMConversationRowActionsView(actions: presentation.actions) { [weak owner] in
                // The retained list owner validates exact source/account even if
                // this sheet is closed. Invalidation itself never starts a read.
                owner?.invalidate(reader: reader, identity: presentation.actions.identity)
            }
        }
        .cySheet(item: $readAll) { presentation in
            let owner = listModel
            IMConversationReadAllView(batch: presentation.batch) { [weak owner] in
                owner?.invalidate(reader: reader, identity: presentation.batch.identity)
            }
        }
        .cySheet(item: $safety) { presentation in
            let owner = listModel
            IMSafetyReviewView(owner: presentation.owner) { [weak owner] action in
                // Hidden rows leave only through a fresh /conversations reread.
                if case .hide = action { owner?.invalidate(reader: reader, identity: presentation.owner.scope.identity) }
            }
        }
        .onChange(of: reader.identity) { _, _ in rowAction = nil }
        .onChange(of: reader.identity) { _, _ in showsSquare = false; safety = nil; selectedTab = nil; selectedHub = .messages; collapsedCategories = [] }
        .onChange(of: MessagingReadScreenInput(reader: reader, refreshRevision: 0)) { _, _ in retireReviews() }
        .onDisappear { readAll?.batch.stop() }
        .onChange(of: query) { _, _ in displayLimit = 30 }
        .onChange(of: selectedTab) { _, _ in displayLimit = 30 }
        .onChange(of: selectedHub) { _, _ in displayLimit = 30 }
    }

    // MARK: - Discord Left Server / DM Rail

    private var discordServerRail: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: CYDS.Space.x3) {
                railButton(
                    hub: .messages,
                    systemImage: "bubble.left.and.bubble.right.fill",
                    monogram: nil,
                    label: "私信与消息",
                    hasUnread: inboxUnread > 0
                )

                Divider()
                    .frame(width: 28)

                ForEach(channelSpaces) { space in
                    let unread = unreadCount(in: space.channels)
                    railButton(
                        hub: .space(space.id),
                        systemImage: spaceSymbol(for: space.kind),
                        monogram: String(space.name.prefix(1)),
                        label: space.name,
                        hasUnread: unread > 0
                    )
                }

                railButton(
                    hub: .official,
                    systemImage: "megaphone.fill",
                    monogram: nil,
                    label: "官方频道",
                    hasUnread: unreadCount(in: hubConversations(loadedConversations, hub: .official)) > 0
                )

                railButton(
                    hub: .activity,
                    systemImage: "bell.badge.fill",
                    monogram: nil,
                    label: "活动通知",
                    hasUnread: unreadCount(in: hubConversations(loadedConversations, hub: .activity)) > 0
                )

                railButton(
                    hub: .community,
                    systemImage: "number",
                    monogram: nil,
                    label: "同城闲聊",
                    hasUnread: unreadCount(in: hubConversations(loadedConversations, hub: .community)) > 0
                )
            }
            .padding(.top, CYDS.Space.x2)
            .padding(.bottom, CYDS.Space.x6)
        }
        .frame(width: 60)
        .background(CYDS.Tone.bg)
    }

    private func railButton(
        hub: MessagingRailHub,
        systemImage: String,
        monogram: String?,
        label: String,
        hasUnread: Bool
    ) -> some View {
        let isActive = selectedHub == hub
        return Button {
            withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
                selectedHub = hub
                if box != .inbox { box = .inbox }
            }
        } label: {
            ZStack(alignment: .leading) {
                if isActive {
                    Capsule()
                        .fill(CYDS.Tone.accent)
                        .frame(width: 4, height: 34)
                } else if hasUnread {
                    Capsule()
                        .fill(CYDS.Tone.accent)
                        .frame(width: 4, height: 8)
                }

                RoundedRectangle(cornerRadius: isActive ? CYDS.Radius.inner + 2 : CYDS.Radius.pill, style: .continuous)
                    .fill(isActive ? CYDS.Tone.accent : CYDS.Tone.card)
                    .frame(width: 44, height: 44)
                    .overlay {
                        if let monogram, !monogram.isEmpty {
                            Text(verbatim: monogram)
                                .cyText(.cardTitle)
                                .foregroundStyle(isActive ? CYDS.Tone.onAccent : CYDS.Tone.text)
                        } else {
                            Image(systemName: systemImage)
                                .cyText(.cardTitle)
                                .foregroundStyle(isActive ? CYDS.Tone.onAccent : CYDS.Tone.text2)
                        }
                    }
                    .frame(maxWidth: .infinity)
            }
            .frame(width: 60, height: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isActive)
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    // MARK: - Discord Right Dark Panel

    private var discordRightPanel: some View {
        let panelShape = UnevenRoundedRectangle(
            topLeadingRadius: 20,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: 0,
            style: .continuous
        )
        return VStack(spacing: 0) {
            panelHeader
            darkSearchBar
            boxTabBar
            if let predictionEntry {
                predictionEntry()
                    .padding(.horizontal, CYDS.Space.x4)
                    .padding(.bottom, CYDS.Space.x2)
            }
            Divider()
            switch box {
            case .inbox:
                if let coopInviteStrip {
                    coopInviteStrip()
                        .environment(\.imCoopInviteDirection, .received)
                        .padding(.horizontal, CYDS.Space.x4)
                        .padding(.top, CYDS.Space.x2)
                }
                MessagingReadScreen(
                    reader: reader,
                    accessibilityPrefix: "messaging.list",
                    failureTitleKey: "messaging.list.loadFailed",
                    model: listModel,
                    load: { try await reader.messagingConversations() }
                ) { conversations in
                    flatConversationList(conversations)
                }
            case .outbox:
                outboxPanel
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CYDS.Tone.card, in: panelShape)
        .clipShape(panelShape)
    }

    private var panelHeader: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x2) {
            Text(verbatim: activeHubTitle)
                .cyText(.sectionTitle)
                .foregroundStyle(CYDS.Tone.text)
                .lineLimit(1)
            Spacer(minLength: 0)
            if inboxUnread > 0, selectedHub == .messages {
                Text(verbatim: "\(inboxUnread)")
                    .cyText(.caption)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text)
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, 2)
                    .background(CYDS.Tone.danger, in: Capsule())
            }
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.top, CYDS.Space.x4)
        .padding(.bottom, CYDS.Space.x2)
    }

    private var darkSearchBar: some View {
        HStack(spacing: CYDS.Space.x2) {
            Image(systemName: "magnifyingglass")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityHidden(true)
            TextField("messaging.searchPrompt", text: $query)
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text)
                .textFieldStyle(.plain)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: "清空"))
            }
        }
        .padding(.horizontal, CYDS.Space.x3)
        .frame(height: 36)
        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.bottom, CYDS.Space.x2)
    }

    private var boxTabBar: some View {
        let inboxItem: CYTabBarItem<MessagingBox> = inboxUnread > 0
            ? CYTabBarItem(MessagingBox.inbox, "im.list.box.inboxBadge \(inboxUnread)")
            : CYTabBarItem(MessagingBox.inbox, "im.list.box.inbox")
        return CYTextTabBar(
            [inboxItem, CYTabBarItem(MessagingBox.outbox, "im.list.box.outbox")],
            selection: $box
        )
        .padding(.horizontal, CYDS.Space.x4)
        .accessibilityLabel(Text("messaging.scope"))
        .accessibilityIdentifier("messaging.list.scope")
    }

    private func flatConversationList(_ conversations: [MessagingConversation]) -> some View {
        let tab = currentTab
        let scoped = hubConversations(conversations, hub: selectedHub)
        let rows = filtered(scoped, tab: tab)
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if tab.rows(scoped).isEmpty {
                    emptyState(tab: tab, conversations: scoped)
                        .frame(maxWidth: .infinity)
                        .padding(.top, CYDS.Space.x8)
                } else if rows.isEmpty {
                    emptyState(title: "messaging.noMatches", identifier: "messaging.list.noMatches")
                        .frame(maxWidth: .infinity)
                        .padding(.top, CYDS.Space.x8)
                } else {
                    let visible = Array(rows.prefix(displayLimit))
                    let isChannelHub = isChannelStyleHub(selectedHub)
                    if tab == .channels || isChannelHub {
                        ForEach(discordCategorySections(visible), id: \.id) { section in
                            if let title = section.title {
                                discordCategoryHeader(id: section.id, title: title)
                            }
                            if !collapsedCategories.contains(section.id) {
                                ForEach(section.rows) { conversation in
                                    flatConversationRow(conversation, channelStyle: true)
                                }
                            }
                        }
                    } else {
                        ForEach(visible) { conversation in
                            flatConversationRow(conversation, channelStyle: false)
                        }
                    }
                    if displayLimit < rows.count {
                        CYLoadMoreRow("messaging.moreConversations") { displayLimit += 30 }
                            .padding(.horizontal, CYDS.Space.x4)
                            .padding(.vertical, CYDS.Space.x3)
                            .accessibilityIdentifier("messaging.list.more")
                    }
                }
            }
            .padding(.bottom, CYDS.Space.x6)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CYDS.Tone.card)
    }

    private var outboxPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                if let coopInviteStrip {
                    coopInviteStrip()
                        .environment(\.imCoopInviteDirection, .sent)
                        .padding(.horizontal, CYDS.Space.x4)
                        .padding(.top, CYDS.Space.x3)
                } else {
                    ContentUnavailableView("im.list.box.outboxEmpty", systemImage: "tray")
                        .frame(maxWidth: .infinity)
                        .padding(.top, CYDS.Space.x8)
                        .accessibilityIdentifier("messaging.list.outboxEmpty")
                }
            }
        }
        .background(CYDS.Tone.card)
    }

    @ViewBuilder
    private func flatConversationRow(_ conversation: MessagingConversation, channelStyle: Bool) -> some View {
        UGCBlockedFilterContainer(
            memberID: conversation.kind == .direct ? conversation.counterparty?.id : nil,
            authorName: conversation.kind == .direct ? conversation.counterparty?.nickname : nil
        ) {
            VStack(spacing: 0) {
                NavigationLink {
                    MessagingHistoryView(
                        conversationID: conversation.id,
                        conversation: conversation,
                        reader: reader,
                        sender: senderForConversation?(conversation.id),
                        mediaReader: mediaReader,
                        expanded: expanded,
                        directory: messagingHistoryDirectoryRequest(reader: reader, conversation: conversation),
                        onConversationMutationAccepted: conversationInvalidation(for: conversation.id)
                    )
                } label: {
                    if channelStyle {
                        discordChannelRow(conversation)
                    } else {
                        IMInboxRow(conversation: conversation)
                            .padding(.horizontal, CYDS.Space.x4)
                            .padding(.vertical, CYDS.Space.x3)
                            .contentShape(Rectangle())
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("messaging.conversation.\(conversation.id)")
                .contextMenu { rowActions(for: conversation) }

                Divider()
                    .padding(.leading, channelStyle ? 44 : 84)
            }
        }
    }

    private func discordCategoryHeader(id: String, title: String) -> some View {
        let isCollapsed = collapsedCategories.contains(id)
        return Button {
            withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
                if isCollapsed {
                    collapsedCategories.remove(id)
                } else {
                    collapsedCategories.insert(id)
                }
            }
        } label: {
            HStack(spacing: CYDS.Space.x1) {
                Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .frame(width: 12, alignment: .center)
                    .accessibilityHidden(true)
                Text(verbatim: title)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.top, CYDS.Space.x4)
            .padding(.bottom, CYDS.Space.x1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isCollapsed)
        .accessibilityAddTraits(.isHeader)
    }

    private func discordChannelRow(_ conversation: MessagingConversation) -> some View {
        let hasUnread = (conversation.unread ?? 0) > 0 && conversation.muted != true
        return HStack(spacing: CYDS.Space.x3) {
            Image(systemName: "number")
                .cyText(.cardTitle)
                .foregroundStyle(hasUnread ? CYDS.Tone.text : CYDS.Tone.text3)
                .frame(width: 20, alignment: .center)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                    MessagingConversationName(conversation: conversation)
                        .cyText(hasUnread ? .cardTitle : .bodyCompact)
                        .foregroundStyle(hasUnread ? CYDS.Tone.text : CYDS.Tone.text2)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    IMInboxTimeLabel(raw: conversation.lastMessageAt)
                        .cyText(.caption)
                        .monospacedDigit()
                        .foregroundStyle(CYDS.Tone.text3)
                        .fixedSize()
                }
                HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                    MessagingPreview(conversation: conversation)
                        .cyText(.meta)
                        .foregroundStyle(hasUnread ? CYDS.Tone.text2 : CYDS.Tone.text3)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    CYUnreadBadge(count: conversation.unread, style: conversation.muted == true ? .muted : .danger)
                }
            }
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x3)
        .contentShape(Rectangle())
    }

    private var activeHubTitle: String {
        switch selectedHub {
        case .messages: return appLocalized("messaging.title", locale: locale)
        case .official: return "官方频道"
        case .activity: return "活动通知"
        case .community: return "同城闲聊"
        case .space(let id):
            return channelSpaces.first(where: { $0.id == id })?.name ?? appLocalized("messaging.segment.channels", locale: locale)
        }
    }

    private func isChannelStyleHub(_ hub: MessagingRailHub) -> Bool {
        switch hub {
        case .community, .space: return true
        default: return false
        }
    }

    private func spaceSymbol(for kind: NativeChannelSpace.Kind) -> String {
        switch kind {
        case .club: return "person.3.fill"
        case .team: return "flag.fill"
        case .hangout: return "sparkles"
        }
    }

    private func unreadCount(in conversations: [MessagingConversation]) -> Int {
        conversations.reduce(0) { sum, row in
            row.muted == true ? sum : sum + max(0, row.unread ?? 0)
        }
    }

    private func hubConversations(_ conversations: [MessagingConversation], hub: MessagingRailHub) -> [MessagingConversation] {
        switch hub {
        case .messages:
            return conversations
        case .official:
            return conversations.filter { $0.kind == .merchant || $0.kind == .system }
        case .activity:
            return conversations.filter { $0.kind == .system }
        case .community:
            return conversations.filter { $0.kind == .group }
        case .space(let id):
            if let match = NativeChannelSpace.project(conversations).first(where: { $0.id == id }) {
                return match.channels
            }
            return []
        }
    }
    private struct DiscordCategorySection { let id: String; let title: String?; let rows: [MessagingConversation] }
    /// Discord category grouping: `俱乐部频道` and `活动与组队` with server ordering preserved.
    private func discordCategorySections(_ rows: [MessagingConversation]) -> [DiscordCategorySection] {
        let spaces = NativeChannelSpace.project(rows)
        let clubIDs = Set(spaces.filter { $0.kind == .club }.flatMap(\.channels).map(\.id))
        let activityIDs = Set(spaces.filter { $0.kind == .team || $0.kind == .hangout }.flatMap(\.channels).map(\.id))

        let clubRows = rows.filter { clubIDs.contains($0.id) }
        let activityRows = rows.filter { activityIDs.contains($0.id) && !clubIDs.contains($0.id) }
        let ungrouped = rows.filter { !clubIDs.contains($0.id) && !activityIDs.contains($0.id) }

        var sections: [DiscordCategorySection] = []
        let primaryClubRows = clubRows + ungrouped
        if !primaryClubRows.isEmpty {
            sections.append(DiscordCategorySection(id: "club", title: "俱乐部频道", rows: primaryClubRows))
        }
        if !activityRows.isEmpty {
            sections.append(DiscordCategorySection(id: "activity", title: "活动与组队", rows: activityRows))
        }
        return sections
    }
    private var currentTab: MessagingSegment { selectedTab ?? .all }
    /// Mini-program empty copy; All and Direct offer Square only when the host
    /// grants it (source `communityPostRead`).
    @ViewBuilder private func emptyState(tab: MessagingSegment, conversations: [MessagingConversation]) -> some View {
        switch tab {
        case .all: emptyState(title: "messaging.empty.all", identifier: "messaging.list.empty", tab: tab)
        case .channels: emptyState(title: "im.inbox.emptyGroup", identifier: "messaging.list.empty", tab: tab)
        case .direct: emptyState(title: "im.inbox.emptyDirect", identifier: "messaging.list.empty", tab: tab)
        }
    }
    @ViewBuilder private func emptyState(title: LocalizedStringKey, identifier: String, tab: MessagingSegment? = nil) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: "bubble.left.and.bubble.right")
        } actions: { CYStateActions {
            // P032: only a successfully loaded, genuinely empty direct-message list
            // offers Square. Search misses, errors and missing grants do not.
            if tab == .direct || tab == .all, query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               squareDestination != nil || emptyFeedAction != nil {
                Button("im.inbox.emptySquare", systemImage: "person.2") {
                    guard query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                          listModel.appearance != nil, !showsSquare,
                          reader.isConfigured, reader.identity != nil,
                          listModel.loadedInput == MessagingReadScreenInput(reader: reader, refreshRevision: 0),
                          let conversations = listModel.value,
                          currentTab != .channels, currentTab.rows(conversations).isEmpty,
                          IMInboxSummary(conversations: conversations).rows(for: .direct).isEmpty else { return }
                    if let emptyFeedAction { emptyFeedAction(); return }
                    showsSquare = true
                }
                .buttonStyle(.cy(.primary, fullWidth: false))
                .accessibilityIdentifier("messaging.list.emptySquare")
            }
        } }
        .accessibilityIdentifier(identifier)
    }
    @ViewBuilder private func rowActions(for conversation: MessagingConversation) -> some View {
        if let identity = reader.identity, let coordinator = expanded?.coordinator(conversation.id) {
            let actions = IMConversationRowActions(conversation: conversation, identity: identity,
                coordinator: coordinator, reader: reader)
            ForEach(Array(IMConversationRowAction.available(for: conversation).enumerated()), id: \.offset) { _, action in
                Button {
                    guard readAll == nil else { return }
                    if actions.prepare(action) { rowAction = .init(actions: actions) }
                } label: {
                    Label(LocalizedStringKey(action.titleKey), systemImage: action.symbolName)
                }
                .disabled(!actions.canPrepare)
                .accessibilityIdentifier("im.row.\(conversation.id).\(action == .markRead ? "read" : "mute")")
            }
        }
        if let owner = expanded?.safetyCoordinator?(conversation.id),
           owner.permits(.hide(conversationID: conversation.id)) {
            Button(role: .destructive) {
                guard rowAction == nil, readAll == nil, safety == nil, owner.isCurrent else { return }
                if case .outcomeUnknown = owner.visibleState { safety = .init(owner: owner); return }
                if owner.review(.hide(conversationID: conversation.id)) { safety = .init(owner: owner) }
            } label: { Label("im.safety.hide.rowAction", systemImage: "trash") }
            .accessibilityLabel(Text("im.safety.hide.rowAction"))
            .accessibilityIdentifier("im.row.\(conversation.id).delete")
        }
    }
    private func canPresentReadAll(_ conversations: [MessagingConversation]) -> Bool {
        guard reader.isConfigured, let identity = reader.identity, let expanded else { return false }
        return IMConversationReadAll.eligible(conversations).contains { conversation in
            guard let owner = expanded.coordinator(conversation.id) else { return false }
            return owner.isCurrent && owner.writer.isConfigured && owner.scope.identity == identity
                && owner.scope.conversationID == conversation.id
        }
    }
    private func presentReadAll(_ conversations: [MessagingConversation]) {
        // A toolbar closure may be queued while a newer list is loading. Require
        // the exact currently published source snapshot before freezing this batch.
        guard rowAction == nil, readAll == nil, let identity = reader.identity,
              listModel.value == conversations,
              listModel.loadedInput == MessagingReadScreenInput(reader: reader, refreshRevision: 0),
              listModel.appearance != nil, let expanded else { return }
        let batch = IMConversationReadAll(conversations: conversations, identity: identity,
            reader: reader, coordinator: expanded.coordinator)
        guard !batch.items.isEmpty else { return }
        readAll = .init(batch: batch)
    }
    private func conversationInvalidation(for conversationID: Int) -> (IMScope) -> Void {
        let source = reader, identity = reader.identity, owner = listModel
        return { [weak owner] scope in
            guard scope.conversationID == conversationID, scope.identity == identity else { return }
            // Exact reader/account/epoch validation lives in the retained list owner.
            // Invalidation preserves this view's search, filter and display window.
            owner?.invalidate(reader: source, identity: scope.identity)
        }
    }
    private func retireReviews() {
        readAll?.batch.stop(); readAll = nil; rowAction = nil; safety = nil
    }
    private func filtered(_ conversations: [MessagingConversation], tab: MessagingSegment) -> [MessagingConversation] {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return tab.rows(conversations).filter { conversation in
            if keyword.isEmpty { return true }
            // Search covers the conversation names and previews already loaded, not history.
            return searchName(conversation).localizedCaseInsensitiveContains(keyword)
                || searchPreview(conversation).localizedCaseInsensitiveContains(keyword)
        }
    }
    private func searchName(_ conversation: MessagingConversation) -> String {
        // OR-023: the system conversation is always 城瘾小助手, never the counterparty nickname.
        if IMConversationTitlePolicy.usesAssistantTitle(conversation) { return appLocalized("messaging.system", locale: locale) }
        if let name = conversation.counterparty?.nickname, !name.isEmpty { return name }
        switch conversation.kind {
        case .system: return appLocalized("messaging.system",locale:locale)
        case .merchant: return appLocalized("messaging.official",locale:locale)
        case .group: return appLocalized("messaging.group",locale:locale)
        default: return appLocalized("messaging.member",locale:locale)
        }
    }
    private func searchPreview(_ conversation: MessagingConversation) -> String {
        if let text = conversation.lastMessageText, !text.isEmpty { return text }
        if conversation.lastMessageType == 2 { return appLocalized("messaging.image",locale:locale) }
        if conversation.lastMessageType == 4 { return appLocalized("poll.title",locale:locale) }
        if conversation.lastMessageType == 3 { return appLocalized("messaging.card",locale:locale) }
        return ""
    }
}

/// Messages list segments: All, Channels and Direct. System notices travel
/// with Direct under the assistant name; channels are the server's group rows.
/// R7-PC-D8-1: the MP list's two tabs (`im/list/index.js:276-279`).
enum MessagingBox: Hashable { case inbox, outbox }

enum MessagingSegment: String, CaseIterable, Hashable {
    case all, channels, direct

    func rows(_ conversations: [MessagingConversation]) -> [MessagingConversation] {
        switch self {
        case .all: return conversations
        case .channels: return conversations.filter { IMInboxTab.tab(for: $0) == .group }
        case .direct: return conversations.filter { IMInboxTab.tab(for: $0) != .group }
        }
    }
    func badge(_ summary: IMInboxSummary) -> Int {
        switch self {
        case .all: return summary.badge(for: .direct) + summary.badge(for: .system) + summary.badge(for: .group)
        case .channels: return summary.badge(for: .group)
        case .direct: return summary.badge(for: .direct) + summary.badge(for: .system)
        }
    }
    /// Reads IMListPageReady.unreadTotalText per tab: an unknown unread is an em dash, a real 0 shows no badge.
    func badgeText(_ conversations: [MessagingConversation]) -> String? {
        let tabs: [IMInboxTab]
        switch self {
        case .all: tabs = [.direct, .system, .group]
        case .channels: tabs = [.group]
        case .direct: tabs = [.direct, .system]
        }
        let texts = tabs.map { IMListPageReady.unreadTotalText(conversations, tab: $0) }
        if texts.contains(IMListPageReady.unknownMark) { return IMListPageReady.unknownMark }
        return IMInboxSummary.badgeText(texts.compactMap(Int.init).reduce(0, +))
    }
    /// A single Text: segmented pickers only render Text/Image segment labels.
    func label(badgeText text: String?) -> Text {
        let title: Text
        switch self {
        case .all: title = Text("messaging.segment.all")
        case .channels: title = Text("messaging.segment.channels")
        case .direct: title = Text("messaging.segment.direct")
        }
        // Unknown unread: label only, the dash belongs inside rows and stats.
        guard let text, text != IMListPageReady.unknownMark else { return title }
        return title + Text(verbatim: " \(text)")
    }
}

/// Uses the channel and space already on this conversation. Missing guild kind or guild id stays closed.
@MainActor func messagingHistoryDirectoryRequest(reader: any MessagingReading, conversation: MessagingConversation) -> ChannelDirectoryAdmissionRequest? {
    guard let context = conversation.directoryContext,
          let hold = (reader as? MessagingSessionReader)?.directoryTransportHold() else { return nil }
    return ChannelDirectoryTransportInjection.request(
        configuration: hold.configuration, transport: hold.transport, token: hold.token,
        accountID: hold.accountID, epoch: hold.epoch,
        selection: ChannelDirectorySelection(channelID: context.channelID, spaceID: context.spaceID, kind: context.kind))
}

/// MP im/list/index.js:271 `unread`: muted conversations never count toward the 收件箱 badge.
struct MessagingInboxUnreadKey: PreferenceKey {
    static var defaultValue = 0
    static func reduce(value: inout Int, nextValue: () -> Int) { value = max(value, nextValue()) }
    static func unread(_ conversations: [MessagingConversation]?) -> Int {
        (conversations ?? []).reduce(0) { sum, row in row.muted == true ? sum : sum + max(0, row.unread ?? 0) }
    }
}
