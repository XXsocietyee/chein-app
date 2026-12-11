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
    init(reader:any MessagingReading,mediaReader:(any SocialMessageMediaReading)?=nil,senderForConversation:((Int)->MessageActionCoordinator?)?=nil,expanded:IMExpandedNavigationContext?=nil,squareDestination:((@escaping () -> Void) -> AnyView)?=nil,emptyFeedAction:(() -> Void)?=nil,predictionEntry:(() -> AnyView)?=nil,merchantChrome:Bool=false) { self.reader=reader;self.mediaReader=mediaReader;self.senderForConversation=senderForConversation;self.expanded=expanded;self.squareDestination=squareDestination;self.emptyFeedAction=emptyFeedAction;self.predictionEntry=predictionEntry;self.merchantChrome=merchantChrome;identity=reader.identity }
    /// MP im/list index.wxml (top to bottom): 消息 title, 收件箱/发件箱 tabs, 预测待答 (merchant, pending only),
    /// the 协作邀请 strip (host `imCoopInviteStrip`, reads the existing `/api/coop/list`), then conversation rows.
    /// 收件箱 lists conversations; 发件箱 shows only the invites I sent.
    @State private var box: MessagingBox = .inbox
    @State private var inboxUnread = 0
    /// pq-social (MP im/list/index.js:316-319): received invites waiting for my answer join the 收件箱 badge.
    /// Kept while the 发件箱 tab unmounts the received strip; only a received strip's own read changes it.
    @State private var pendingInvites = 0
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
        .onChange(of: identity) { _, _ in box = .inbox; inboxUnread = 0; pendingInvites = 0 }
        .onPreferenceChange(MessagingInboxUnreadKey.self) { inboxUnread = $0 }
        .onPreferenceChange(IMCoopPendingInviteKey.self) { value in if let value { pendingInvites = value } }
        .socialLiquidCanvas()
        .navigationTitle(Text("messaging.title"))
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
            inboxUnread: inboxUnread + pendingInvites
        )
        .id(identity)
    }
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
    /// pp8 (MP im/list/index.wxml:30-73): the host's coop-invite strip; nil keeps the plain column.
    @Environment(\.imCoopInviteStrip) private var coopInviteStrip
    @State private var showsSquare = false
    @State private var opened: OpenedConversation?
    @State private var rowAction: IMConversationRowActionPresentation?
    @State private var readAll: IMConversationReadAllPresentation?
    @StateObject private var listModel = MessagingReadScreenModel<[MessagingConversation]>()
    @Environment(\.locale) private var locale
    @Environment(\.themeDomain) private var themeDomain
    @State private var safety: IMSafetyPresentation?

    /// Same conversation id is the same row. The chat destination keeps the snapshot from the tap.
    private struct OpenedConversation: Identifiable, Hashable {
        let conversation: MessagingConversation
        var id: Int { conversation.id }
        static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    var body: some View {
        VStack(spacing: 0) {
            boxTabBar
            mpHeaderEntries
            MessagingReadScreen(
                reader: reader,
                accessibilityPrefix: "messaging.list",
                failureTitleKey: "messaging.list.loadFailed",
                model: listModel, load: { try await reader.messagingConversations() }
            ) { conversations in
                switch box {
                case .inbox:
                    inboxList(conversations)
                case .outbox:
                    outboxContent
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // MP im/list/index.wxml: the cy-nav-bar title is only 消息.
        // MP im/list/index.js:268-276: the 收件箱 tab badge sums unread over unmuted conversations.
        .preference(key: MessagingInboxUnreadKey.self, value: MessagingInboxUnreadKey.unread(listModel.value))
        .navigationDestination(item: $opened) { opened in
            openChat(opened.conversation)
        }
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
        .onChange(of: reader.identity) { _, _ in showsSquare = false; safety = nil; opened = nil }
        .onChange(of: MessagingReadScreenInput(reader: reader, refreshRevision: 0)) { _, _ in retireReviews() }
        .onDisappear { readAll?.batch.stop() }
    }

    private var boxTabBar: some View {
        let inboxItem: CYTabBarItem<MessagingBox> = inboxUnread > 0
            ? CYTabBarItem(MessagingBox.inbox, "im.list.box.inboxBadge \(inboxUnread)")
            : CYTabBarItem(MessagingBox.inbox, "im.list.box.inbox")
        return CYTextTabBar(
            [inboxItem, CYTabBarItem(MessagingBox.outbox, "im.list.box.outbox")],
            selection: $box
        )
        // vf 12-11 (MP im/list wxss `.message-tools`): the tabs sit right under the nav bar, `--cy-page-x` sides.
        .padding(.horizontal, CYDS.Space.pageX)
        .accessibilityLabel(Text("messaging.scope"))
        .accessibilityIdentifier("messaging.list.scope")
    }

    /// pp8 (MP im/list/index.wxml:15-73): 预测待答 sits under the tabs, then the 收件箱 invite strip, above every row.
    @ViewBuilder private var mpHeaderEntries: some View {
        if let predictionEntry {
            predictionEntry()
                .padding(.horizontal, CYDS.Space.x4)
                .padding(.top, CYDS.Space.x2)
        }
        if box == .inbox, let coopInviteStrip {
            coopInviteStrip()
                .environment(\.imCoopInviteDirection, .received)
                .padding(.horizontal, CYDS.Space.x4)
        }
    }

    /// MP im/list/index.wxml:30,108-114: 发件箱 shows my sent invites (strip) or 还没有发出的邀请.
    @ViewBuilder private var outboxContent: some View {
        if let coopInviteStrip {
            ScrollView {
                coopInviteStrip()
                    .environment(\.imCoopInviteDirection, .sent)
                    .padding(.horizontal, CYDS.Space.x4)
            }
        } else {
            outboxEmpty
        }
    }

    /// MP index.js isVisible: type 4 group chats are not painted in this list.
    private func visibleConversations(_ conversations: [MessagingConversation]) -> [MessagingConversation] {
        conversations.filter { $0.kind != .group }
    }

    private func inboxList(_ conversations: [MessagingConversation]) -> some View {
        let rows = visibleConversations(conversations)
        return List {
            if rows.isEmpty {
                inboxEmpty(conversations)
                    .frame(maxWidth: .infinity, minHeight: 280)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            } else {
                ForEach(rows) { conversation in
                    UGCBlockedFilterContainer(
                        memberID: conversation.kind == .direct ? conversation.counterparty?.id : nil,
                        authorName: conversation.kind == .direct ? conversation.counterparty?.nickname : nil
                    ) {
                        conversationRow(conversation)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        rowSwipeActions(for: conversation)
                    }
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                    // MP `.conv`: every row on `--cy-bg-card` (= `--cy-color-bg-surface`), edge to edge, no dividers.
                    .listRowBackground(Theme.Color.bgSurface(in: themeDomain))
                }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.horizontal, 0, for: .scrollContent)
        .contentMargins(.top, 0, for: .scrollContent)
        .scrollContentBackground(.hidden)
    }

    private func conversationRow(_ conversation: MessagingConversation) -> some View {
        Button {
            opened = OpenedConversation(conversation: conversation)
        } label: {
            // MP `.conv`: `--cy-space-4` above and below, `--cy-page-x` sides.
            IMInboxRow(conversation: conversation)
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
                .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
        .accessibilityLabel(Text(verbatim: IMInboxRow.openConversationLabel(conversation, locale: locale)))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("messaging.conversation.\(conversation.id)")
    }

    private func openChat(_ conversation: MessagingConversation) -> some View {
        MessagingHistoryView(
            conversationID: conversation.id,
            conversation: conversation,
            reader: reader,
            sender: senderForConversation?(conversation.id),
            mediaReader: mediaReader,
            expanded: expanded,
            directory: messagingHistoryDirectoryRequest(reader: reader, conversation: conversation),
            onConversationMutationAccepted: conversationInvalidation(for: conversation.id))
    }

    private var outboxEmpty: some View {
        ScrollView {
            CYLiquidEmptyState(systemImage: "tray", title: "im.list.box.outboxEmpty")
                .frame(maxWidth: .infinity, minHeight: 280)
                .padding(.horizontal, CYDS.Space.x4)
                .accessibilityIdentifier("messaging.list.outboxEmpty")
        }
    }

    /// Mini-program inbox empty: 还没有消息, and 去发现找人 when the host grants the feed.
    /// Liquid Dark empty card (std-refs §10); the CTA shows only when the host grants the feed.
    @ViewBuilder private func inboxEmpty(_ conversations: [MessagingConversation]) -> some View {
        let offersFeed = squareDestination != nil || emptyFeedAction != nil
        let feedTitle: LocalizedStringKey? = offersFeed ? LocalizedStringKey("im.inbox.emptySquare") : nil
        let feedAction: (() -> Void)? = offersFeed ? { openEmptyFeed(conversations) } : nil
        CYLiquidEmptyState(
            systemImage: "bubble.left.and.bubble.right",
            title: "messaging.empty.all",
            actionTitle: feedTitle,
            showsOr: false,
            actionIdentifier: "messaging.list.emptySquare",
            action: feedAction
        )
        .accessibilityIdentifier("messaging.list.empty")
    }

    private func openEmptyFeed(_ conversations: [MessagingConversation]) {
        guard listModel.appearance != nil, !showsSquare,
              reader.isConfigured, reader.identity != nil,
              listModel.loadedInput == MessagingReadScreenInput(reader: reader, refreshRevision: 0),
              let loaded = listModel.value,
              visibleConversations(loaded).isEmpty,
              visibleConversations(conversations).isEmpty,
              IMInboxSummary(conversations: conversations).rows(for: .direct).isEmpty else { return }
        if let emptyFeedAction { emptyFeedAction(); return }
        showsSquare = true
    }

    /// MP index.wxml swipe panel, trailing edge first: 删除, then 免打扰 / 恢复提醒, then 标已读.
    @ViewBuilder private func rowSwipeActions(for conversation: MessagingConversation) -> some View {
        if let owner = expanded?.safetyCoordinator?(conversation.id),
           owner.permits(.hide(conversationID: conversation.id)) {
            Button(role: .destructive) {
                guard rowAction == nil, readAll == nil, safety == nil, owner.isCurrent else { return }
                if case .outcomeUnknown = owner.visibleState { safety = .init(owner: owner); return }
                if owner.review(.hide(conversationID: conversation.id)) { safety = .init(owner: owner) }
            } label: {
                Label("im.safety.hide.rowAction", systemImage: "trash")
            }
            .accessibilityLabel(Text("im.safety.hide.rowAction"))
            .accessibilityIdentifier("im.row.\(conversation.id).delete")
        }
        if let identity = reader.identity, let coordinator = expanded?.coordinator(conversation.id) {
            let actions = IMConversationRowActions(conversation: conversation, identity: identity,
                coordinator: coordinator, reader: reader)
            let available = IMConversationRowAction.available(for: conversation)
            if let mute = available.first(where: { if case .setMuted = $0 { return true }; return false }) {
                Button {
                    guard readAll == nil else { return }
                    if actions.prepare(mute) { rowAction = .init(actions: actions) }
                } label: {
                    Label(LocalizedStringKey(mute.titleKey), systemImage: "bell")
                }
                .disabled(!actions.canPrepare)
                .accessibilityIdentifier("im.row.\(conversation.id).mute")
            }
            if available.contains(.markRead) {
                Button {
                    guard readAll == nil else { return }
                    if actions.prepare(.markRead) { rowAction = .init(actions: actions) }
                } label: {
                    Label("im.full.read", systemImage: "checkmark")
                }
                .disabled(!actions.canPrepare)
                .accessibilityIdentifier("im.row.\(conversation.id).read")
            }
        }
    }

    private func conversationInvalidation(for conversationID: Int) -> (IMScope) -> Void {
        let source = reader, identity = reader.identity, owner = listModel
        return { [weak owner] scope in
            guard scope.conversationID == conversationID, scope.identity == identity else { return }
            owner?.invalidate(reader: source, identity: scope.identity)
        }
    }
    private func retireReviews() {
        readAll?.batch.stop(); readAll = nil; rowAction = nil; safety = nil
    }
}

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

/// pq-social (MP im/list/index.js:316 `pendingIn`): received invites still waiting for my answer, reported by the
/// received coop-invite strip after its read. Nil = no received strip has read (the badge keeps its last count).
struct IMCoopPendingInviteKey: PreferenceKey {
    static let defaultValue: Int? = nil
    static func reduce(value: inout Int?, nextValue: () -> Int?) { value = nextValue() ?? value }
}

/// MP im/list/index.js:271 `unread`: muted conversations never count toward the 收件箱 badge.
struct MessagingInboxUnreadKey: PreferenceKey {
    static var defaultValue = 0
    static func reduce(value: inout Int, nextValue: () -> Int) { value = max(value, nextValue()) }
    static func unread(_ conversations: [MessagingConversation]?) -> Int {
        (conversations ?? []).reduce(0) { sum, row in row.muted == true ? sum : sum + max(0, row.unread ?? 0) }
    }
}
