import SwiftUI
import CheinRoute
import CheinDesign

/// Retained by the history route. Binding is synchronous during rendering and
/// does not publish, launch work or alter SwiftUI state. Old callback closures
/// hold a lease, not the old View's immutable reader/policy as their authority.
@MainActor final class IMConversationReplyAuthority: ObservableObject {
    struct Lease: Equatable { fileprivate let id: UUID }
    private struct Input: Equatable {
        let readerID: ObjectIdentifier
        let identity: MessagingReadIdentity?
        let configured: Bool
        let ready: Bool
        let policy: IMConversationReplyPolicy
    }
    private var input: Input?
    private var lease: Lease?
    private var reader: (any MessagingReading)?

    func bind(reader: any MessagingReading, policy: IMConversationReplyPolicy, ready: Bool) -> Lease {
        let next = Input(readerID: ObjectIdentifier(reader), identity: reader.identity,
            configured: reader.isConfigured, ready: ready, policy: policy)
        let nextLease = (input == next ? lease : nil) ?? Lease(id: UUID())
        lease = nextLease
        input = next; self.reader = reader
        return nextLease
    }
    func invalidate() { lease = nil; input = nil; reader = nil }
    func isCurrent(_ expected: Lease) -> Bool {
        guard lease == expected, let input, let reader else { return false }
        return input.ready && input.configured && input.policy.isValidConversation
            && input.identity != nil && reader.identity == input.identity && reader.isConfigured
            && ObjectIdentifier(reader) == input.readerID
    }
    func permitsReply(_ expected: Lease) -> Bool {
        isCurrent(expected) && input?.policy.permitsReply == true
    }
}

private struct MessagingHistoryLoadKey: Hashable {
    let identity: MessagingReadIdentity?
    let conversationID: Int
    let readerID: ObjectIdentifier
    let configured: Bool
}

@MainActor
struct MessagingHistoryView: View {
    let conversationID: Int
    /// The conversation the opener passed (inbox rows, club chat). Nil when the link carried only the id.
    let givenConversation: MessagingConversation?
    /// QA-246 (MP im/chat `_needPeerName`, index.js:183): a link without the conversation (消息 tab, profile 发消息)
    /// reads it from the conversation list once the first page is in, so the title, avatars and names are the
    /// counterpart's and a group is known as a group.
    @State private var listedConversation: MessagingConversation?
    private var conversation: MessagingConversation? { givenConversation ?? listedConversation }
    let reader: any MessagingReading
    let sender: MessageActionCoordinator?
    let mediaReader: (any SocialMessageMediaReading)?
    let expanded: IMExpandedNavigationContext?
    let admission: ChannelAdmissionRoute?
    let directory: ChannelDirectoryAdmissionRequest?
    let onConversationMutationAccepted: (IMScope) -> Void
    @Environment(\.locale) private var locale
    @StateObject private var replyAuthority = IMConversationReplyAuthority()
    @State private var history: MessagingHistory
    @State private var loadedIdentity: MessagingReadIdentity?
    @State private var loadedReaderID: ObjectIdentifier?
    @State private var teamSource: TeamChannelReference?
    @State private var teamViewer: MessagingReadIdentity?
    @State private var showsTeamPlay = false
    /// Two independent fetch lifecycles (docs/release/state-machines/views.md): the transcript and the earlier-page fetch.
    /// Messages live in `history`, so the phases carry no value (`.loaded(())` = last fetch succeeded).
    @State private var phase: CYPhase<Void, MessagingLoadIssue> = .loading
    @State private var earlierPhase: CYPhase<Void, MessagingLoadIssue> = .idle
    private var isLoading: Bool { phase.isLoading }
    private var issue: MessagingLoadIssue? { phase.failure }
    private var isLoadingEarlier: Bool { earlierPhase.isLoading }
    private var earlierIssue: MessagingLoadIssue? { earlierPhase.failure }
    /// Guard: only an in-flight fetch falls back to idle; a failure stays visible.
    private func settleLoading() { if phase.isLoading { phase = .idle } }
    private func settleLoadingEarlier() { if earlierPhase.isLoading { earlierPhase = .idle } }
    @State private var generation: UInt64 = 0
    @State private var visibleMessageID: Int?
    @State private var showingPollComposer = false
    /// R7-PC-D9-3: the composer `+` (图片 / 位置 / 路线) pushes the conversation's existing send controls.
    @State private var showingAttachControls = false
    /// R9-PC-D9-1: the `+` item that opened the controls page; the toolbar entry opens it with nil (every control).
    @State private var attachFocus: IMComposerPlusItem?
    /// V11 Discord OLED dark IM route picker sheet.
    @State private var showingRoutePicker = false
    @State private var pageBlocked: Bool?
    /// subpackageB/pages/im/chat/index page model for the last first-page read. Unknown stays unknown:
    /// an empty first page that still reports `hasMore` is not shown as "no messages".
    @State private var sessionPage: IMChatSessionPage?
    @State private var pageBlockedByMe: Bool?
    /// QA-244: the group menu's 消息免打扰 once api/im/mute acknowledged it (the list value is older).
    @State private var mutedOverride: Bool?
    @State private var safety: IMSafetyPresentation?
    /// Set by CheinUI hosts that draw no navigation bar (消息 stack): the chat then shows back + ⋯ in its own top row.
    @Environment(\.cheinLocalBack) private var hostBack
    /// QA-257: a pushed chat has the system back; the host's back is only for a lane-root chat.
    @Environment(\.cheinPushedPage) private var pushedPage
    /// design-r2-social P13: a card answer tapped in the transcript opens its page from here.
    @State private var cardRoute: MessagingCardRoute?
    /// pq-social (MP im/chat `reviewResult`, index.wxml:217): the system card whose 生成时记录 sheet is open in place.
    @State private var recordMessageID: Int?
    /// pq-social (MP im/chat `openNotices`, index.wxml:56 / index.js:1199): 城瘾小助手 text notices shown in full.
    @State private var openNotices: Set<Int> = []
    /// Session-local quiet lines: the MP button the viewer picked, and the option they voted for (from the poll read).
    @State private var cardChoices: [Int: String] = [:]
    @State private var pollVotes: [Int: String] = [:]
    /// Telegram-style local swipe-to-reply quote and quick-reaction chips.
    @State private var replyingTo: CYIMReplyQuote?
    @State private var reactions: [Int: [String]] = [:]
    @Environment(\.dismiss) private var dismissHistory
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.ugcSafetyContext) private var ugcSafety
    /// Continuity (r1 item 9): carries the sent text from the composer into its bubble. Presentation only.
    @StateObject private var sendFlight = IMSendFlight()
    @Namespace private var sendFlightSpace
    @QuestifyReduceMotion private var reduceMotion

    init(conversationID: Int, conversation: MessagingConversation? = nil, reader: any MessagingReading, sender:MessageActionCoordinator?=nil,mediaReader:(any SocialMessageMediaReading)?=nil,expanded:IMExpandedNavigationContext?=nil, admission: ChannelAdmissionRoute? = nil, directory: ChannelDirectoryAdmissionRequest? = nil, onConversationMutationAccepted: @escaping (IMScope) -> Void = { _ in }) {
        self.conversationID = conversationID; self.givenConversation = conversation; self.reader = reader;self.sender=sender;self.mediaReader=mediaReader;self.expanded=expanded
        self.admission = admission
        self.directory = directory
        self.onConversationMutationAccepted = onConversationMutationAccepted
        _history = State(initialValue: MessagingHistory(conversationID: conversationID))
    }
    /// One builder for the toolbar entry and the composer `+` destination.
    private func conversationControls(_ owner: IMExpandedCoordinator, lease: IMConversationReplyAuthority.Lease) -> some View {
        let authority = replyAuthority
        return IMConversationControlsView(coordinator: owner, identity: reader.identity,
            uploadOwner: replyPolicy.permitsReply && replyBlock == nil ? expanded?.uploadCoordinator(conversationID) : nil,
            topicReader: expanded?.topicReader, replyPolicy: replyPolicy,
            isConversationCurrent: { authority.isCurrent(lease) },
            readCursor: channelReadCursor,
            admission: admission,
            directory: directory,
            showsAdmissionEntry: directory != nil || conversation?.kind == .group,
            isMuted: conversation?.muted, focus: attachFocus,
            onConversationMutationAccepted: onConversationMutationAccepted) { _ in Task { await reload() } }
    }
    private func openAttach(_ item: IMComposerPlusItem) {
        if item == .route, expanded?.topicReader != nil {
            showingRoutePicker = true
            return
        }
        attachFocus = item
        showingAttachControls = true
    }
    private func sendPickedRoute(_ topic: TopicSummary, lease: IMConversationReplyAuthority.Lease) async {
        guard replyAuthority.permitsReply(lease),
              let owner = expanded?.coordinator(conversationID),
              owner.isCurrent, owner.writer.isConfigured else { return }
        if owner.writer.canSendRoute && owner.writer.canReadRouteShareSource {
            await owner.reviewRoute(topicID: topic.id)
            if case .reviewing = owner.visibleState {
                await owner.confirm(stillAuthorized: { replyAuthority.permitsReply(lease) })
            }
        } else if let intent = try? IMOutgoingIntent(scope: owner.scope, payload: .route(topicID: topic.id)),
                  owner.review(.send(intent)) {
            await owner.confirm(stillAuthorized: { replyAuthority.permitsReply(lease) })
        }
        if case .acknowledged(.sent) = owner.visibleState {
            owner.finishRouteResult()
            await refreshInPlace()
        }
    }
    private var replyBlock: IMReplyBlock? {
        IMReplyBlock.from(conversation: conversation, page: pageBlocked, blockedByMe: pageBlockedByMe)
    }
    /// Type 5 only, and only after this page has loaded. Appearance does not send it.
    private var channelReadCursor: Int? {
        guard conversation?.type == 5, currentHistoryReady else { return nil }
        if let id = history.messages.last?.id, id > 0 { return id }
        return history.messages.isEmpty ? 0 : nil
    }
    private var canCreatePoll: Bool { conversation?.supportsGroupPolls == true && currentHistoryReady }
    /// Mirrors the bottom inset branches: the composer shows only when no notice replaces it.
    private var showsComposer: Bool {
        if replyPolicy.isSystemNotice, currentHistoryReady { return false }
        if let block = replyBlock, block != .systemNotice, currentHistoryReady { return false }
        return replyPolicy.permitsReply && sender != nil
    }
    /// G8 messages-square (MP im/chat/index.js:93-99 `sendBlockedMap`, index.wxml:184): why the composer is off while the
    /// conversation is not ready — loading, closed, refused or a failed read; a missing link has no line.
    private var sendBlockedReasonKey: LocalizedStringKey? {
        if isLoading { return "g8.im.chat.sendBlocked.loading" }
        guard let issue else { return nil }
        switch issue.titleKey {
        case "messaging.missing", "messaging.signInRequired", "messaging.unavailable": return nil
        case "messaging.closed": return "g8.im.chat.sendBlocked.closed"
        case "messaging.accessDenied": return "g8.im.chat.sendBlocked.denied"
        default: return "g8.im.chat.sendBlocked.error"
        }
    }
    private var replyPolicy: IMConversationReplyPolicy {
        .init(conversationID: conversationID, conversation: conversation)
    }
    private var currentHistoryReady: Bool {
        loadedIdentity != nil && loadedIdentity == reader.identity
            && loadedReaderID == ObjectIdentifier(reader) && reader.isConfigured
            && history.conversationID == conversationID && replyPolicy.isValidConversation
            && !isLoading && issue == nil
    }
    @Environment(\.imRecipientPreviewLeases) private var previewLeases
    /// E2E-20261113b N1. The lease's conversation is server-provided only: the decoded conversation record, else the
    /// decoded messages' own conversation. The route's `conversationID` is never used; `issue` re-checks each message.
    private var recipientPreviewInput: IMRecipientPreviewInput {
        guard let previewLeases, let serverConversationID = conversation?.id ?? history.messages.first?.conversationID,
              serverConversationID > 0 else { return .closed }
        if isLoading { return IMRecipientPreviewInput(phase: .loading, leases: [], now: Date()) }
        if issue != nil { return IMRecipientPreviewInput(phase: .error, leases: [], now: Date()) }
        return IMRecipientPreviewInput(phase: .ready, leases: previewLeases(Int64(serverConversationID)), now: Date())
    }

    /// O8: proto channel/_shared.js — 你已拉黑对方，无法发送消息 [解除拉黑]. The button opens the same reviewed
    /// unblock confirm as ⋯ → 解除拉黑 (解除拉黑？), and the page reads blockedByMe back afterwards.
    @ViewBuilder private func blockedComposerUnblock(_ block: IMReplyBlock) -> some View {
        if block == .blockedByMe,
           let owner = expanded?.safetyCoordinator?(conversationID), owner.isCurrent,
           owner.permits(.unblock(conversationID: conversationID, targetMemberID: 1)) {
            Button {
                safety = .init(owner: owner)
                if case .outcomeUnknown = owner.visibleState { return }
                Task { await owner.reviewBlock(unblock: true) }
            } label: {
                Text("im.chat.more.unblock").cyText(.meta).foregroundStyle(CYDS.Tone.accent)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("im.chat.replyBlocked.unblock")
        }
    }

    @ViewBuilder private var moreControls: some View {
        // MP im/chat/index.wxml:10-12: 更多 only when this is not the system notice.
        // Image / location / route stay on the composer +, which opens the same controls page.
        let createPoll: (() -> Void)? = canCreatePoll && !showsComposer ? { showingPollComposer = true } : nil
        if currentHistoryReady, !replyPolicy.isSystemNotice,
           let owner = expanded?.safetyCoordinator?(conversationID), owner.isCurrent {
            let isGroup = conversation?.kind == .group
            let controls = expanded?.coordinator(conversationID)
            IMChatMoreMenu(owner: owner, conversation: conversation, blockedByMe: pageBlockedByMe,
                           messages: history.messages, accountID: loadedIdentity?.accountID ?? 0, createPoll: createPoll,
                           openInfo: isGroup && controls != nil ? { attachFocus = nil; showingAttachControls = true } : nil,
                           muted: mutedOverride ?? conversation?.muted,
                           setMuted: isGroup && controls?.writer.isConfigured == true ? { value in setMuted(value) } : nil) { safety = .init(owner: owner) }
        } else if let createPoll {
            Button("poll.create", systemImage: "chart.bar.xaxis", action: createPoll)
                .accessibilityIdentifier("poll.createEntry")
        }
    }

    var body: some View {
        let authority = replyAuthority
        let lease = authority.bind(reader: reader, policy: replyPolicy, ready: currentHistoryReady)
        ZStack {
            if !reader.isConfigured {
                ChatHistoryStatus(issue: .init(APIError.notConfigured), identifier: "messaging.history.unconfigured", retry: {})
            } else if reader.identity == nil {
                ChatHistoryStatus(issue: .init(APIError.unauthorized), identifier: "messaging.history.signedOut", retry: {})
            } else if conversationID <= 0 || (conversation != nil && conversation?.id != conversationID) {
                ChatHistoryStatus(issue: .init(APIError.invalidRequest), identifier: "messaging.history.missing", retry: {})
            } else if isLoading {
                ChatHistoryLoading(labelKey: "messaging.loading", identifier: "messaging.history.loading")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            } else if let issue {
                // MP im/chat/index.wxml:39-42: one empty or error block, and one back action
                // (返回 / 返回消息列表). A closed hangout is not a second button under that block.
                ChatHistoryStatus(issue: issue, identifier: "messaging.history.error") { Task { await reload() } }
            } else if currentHistoryReady {
                transcript
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            } else {
                ChatHistoryLoading(labelKey: "messaging.loading", identifier: "messaging.history.loading")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // vf 12-11 (MP im/chat): the page colour only; the MP has no wallpaper pattern.
        .background(CYDS.Tone.bg)
        // QA-168: the shell's tab dock steps aside while a chat is open, so the composer (bottom safe-area inset)
        // docks to the bottom edge / keyboard instead of sitting under the dock.
        // QA-181: only while the chat is on screen; popping it brings the dock back.
        .cheinHidesDockWhileVisible()
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: currentHistoryReady)
        .safeAreaInset(edge: .top, spacing: 0) {
            // MP im/chat/index.wxml:16-18: the conversation name is a fixed band under an empty bar.
            // The 城瘾小助手 notice has no hero; its name is the bar title (wxml:9).
            if conversation != nil, !replyPolicy.isSystemNotice, currentHistoryReady {
                // vf 12-11 (MP `.chat-hero` / `.hero-name`): centred 32 rpx bold, 24 rpx above, 20 rpx below.
                MessagingConversationName(conversation: conversation)
                    .cyText(.cardTitle, weight: .bold).foregroundStyle(CYDS.Tone.text)
                    .cyWrapText()
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.top, CYDS.Space.x3)
                    .padding(.bottom, SquarePostsMP.rpx(20))
                    .background(CYDS.Tone.bg)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("messaging.history.hero")
            }
        }
        .safeAreaInset(edge:.bottom, spacing: 0) {
            if replyPolicy.isSystemNotice, currentHistoryReady {
                VStack(spacing: 0) {
                    Divider()
                    Label("im.reply.systemNotice", systemImage: "info.circle")
                        .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CYDS.Space.x4).padding(.vertical, CYDS.Space.x3)
                        .background(CYDS.Tone.card)
                }
                .accessibilityIdentifier("im.reply.systemNotice")
            } else if let block = replyBlock, block != .systemNotice, currentHistoryReady {
                VStack(spacing: 0) {
                    Divider()
                    Label {
                        Text(LocalizedStringKey(block == .blockedByMe ? "im.chat.blockedByMe" : "im.chat.peerUnavailable"))
                            .cyTextSwap(value: block)
                    } icon: {
                        Image(systemName: block == .blockedByMe ? "hand.raised.fill" : "hand.raised")
                            .cyIconSwap(value: block)
                    }
                    .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .trailing) { blockedComposerUnblock(block) }
                    .padding(.horizontal, CYDS.Space.x4).padding(.vertical, CYDS.Space.x3)
                    .background(CYDS.Tone.card)
                }
                .accessibilityIdentifier("im.chat.replyBlocked")
            } else if replyPolicy.permitsReply, let sender {
                CYTelegramMessageComposer(
                    coordinator: sender,
                    identity: reader.identity,
                    conversationReady: currentHistoryReady,
                    blockedReasonKey: sendBlockedReasonKey,
                    canReply: { authority.permitsReply(lease) },
                    createPoll: canCreatePoll ? { showingPollComposer = true } : nil,
                    flight: sendFlight,
                    attach: currentHistoryReady && expanded?.coordinator(conversationID) != nil ? { item in openAttach(item) } : nil,
                    pickRoute: currentHistoryReady && expanded?.coordinator(conversationID) != nil && expanded?.topicReader != nil ? { showingRoutePicker = true } : nil,
                    replyingTo: replyingTo,
                    onDismissReply: {
                        withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
                            replyingTo = nil
                        }
                    }
                ) { receipt in
                    replyingTo = nil
                    // The ghost lands on the acknowledged message only if its bubble is not on screen yet.
                    if history.messages.contains(where: { $0.id == receipt.id }) { sendFlight.cancel() }
                    else { sendFlight.land(on: receipt.id) }
                    Task { await refreshInPlace() }
                }
            }
        }
        .cySheet(isPresented: $showingRoutePicker) {
            if let topicReader = expanded?.topicReader {
                CYIMRoutePickerSheet(reader: topicReader) { topic in
                    Task { await sendPickedRoute(topic, lease: lease) }
                }
            }
        }
        .cySheet(isPresented: $showingPollComposer) { Group {
            NavigationStack {
                if let owner = expanded?.pollCoordinator?(conversationID, nil) { GroupPollView(owner: owner, creating: true) }
                else { GroupPollUnavailableView().toolbar { Button("action.cancel") { showingPollComposer = false } } }
            }
            .themeDomain(.player)
        }.cySheet(detents: [.large])
        }
        .navigationDestination(isPresented: $showingAttachControls) {
            if let owner = expanded?.coordinator(conversationID) { conversationControls(owner, lease: lease) }
        }
        .navigationDestination(item: $cardRoute) { route in cardRouteDestination(route) }
        // pq-social (MP im/chat/index.wxml:217-235): 生成时记录 opens over the chat as a tier-2 layered sheet.
        .cyLayeredSheet(isPresented: Binding(get: { recordMessageID != nil }, set: { if !$0 { recordMessageID = nil } })) {
            if currentHistoryReady, let messageID = recordMessageID,
               let message = history.messages.first(where: { $0.id == messageID }),
               let result = MessagingCardTap.generatedRecord(message) {
                IMGeneratedRecordSheet(result: result, cardTitle: message.card?.title)
            }
        }
        .onChange(of: cardRoute) { old, new in
            if new == nil, case .poll(let messageID) = old { readPollVote(messageID) }
        }
        .onChange(of: loadedIdentity) { _, _ in
            cardRoute = nil; cardChoices = [:]; pollVotes = [:]; replyingTo = nil; reactions = [:]
            recordMessageID = nil; openNotices = []
        }
        .privacySensitive()
        // MP im/chat/index.wxml:9 and index.json navigationBarTitleText overridden by the custom bar:
        // empty title, or 城瘾小助手 on the system notice. The name of a person chat stays in the hero.
        .navigationTitle(replyPolicy.isSystemNotice && conversation != nil ? Text("messaging.system") : Text(verbatim: ""))
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .cyHideTabBar()
        // QA-257: one bar. A lane-root chat (no system back) puts the host's back in the same system bar as ⋯;
        // a second hand-made bar under it repeated ⋯ and, on a pushed chat, the back.
        .toolbar {
            if let hostBack, !pushedPage {
                ToolbarItem(placement: .topBarLeading) { CheinBackButton { hostBack() } }
            }
            // 队伍协作 and its lobby are hard-coded Chinese; they stay behind CityPlaySwitch (off in Release) until translated.
            if CityPlaySwitch.admits(.teamCollaboration), currentHistoryReady, teamViewer == loadedIdentity,
               teamSource?.conversationID == conversationID, expanded?.teamChannelDestination != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("队伍协作", systemImage: "person.2") { showsTeamPlay = true }
                        .accessibilityIdentifier("channel.teamPlay")
                }
            }
            ToolbarItem(placement: .topBarTrailing) { moreControls }
        }
        .cySheet(isPresented: $showsTeamPlay) {
            if CityPlaySwitch.admits(.teamCollaboration), currentHistoryReady, let source = teamSource, source.conversationID == conversationID,
               let viewer = teamViewer, viewer == loadedIdentity,
               let destination = expanded?.teamChannelDestination?(source, viewer) {
                NavigationStack { destination }
            } else {
                ContentUnavailableView("队伍信息已变化", systemImage: "person.2")
            }
        }
        .cySheet(item: $safety) { presentation in
            ChatSafetySheet(owner: presentation.owner) { action in
                switch action {
                case .hide: dismissHistory()                       // source navigateBack after hide
                case .block, .unblock: Task { await reload() }     // blockedByMe is read back, not assumed
                case .report, .reportWithReason: break
                }
            }
        }
        .themeDomain(.player)
        .onChange(of: reader.identity) { _, _ in listedConversation = nil; mutedOverride = nil; showingPollComposer = false; showingRoutePicker = false; safety = nil; replyingTo = nil; reactions = [:] }
        .refreshable { if issue?.isTerminal != true { await refreshInPlace() } }
        .onAppear { sendFlight.namespace = reduceMotion ? nil : sendFlightSpace }
        .onChange(of: reduceMotion) { _, reduced in sendFlight.namespace = reduced ? nil : sendFlightSpace }
        .task(id: MessagingHistoryLoadKey(identity: reader.identity, conversationID: conversationID,
            readerID: ObjectIdentifier(reader), configured: reader.isConfigured)) {
            // Returning from a message detail keeps earlier pages and the visible anchor.
            // Only a new account epoch or an unfinished first load starts an automatic read.
            if !currentHistoryReady { await reload() }
            await resolveTeamChannel()
        }
        // MP im/chat startPoll/pollNew (index.js:1245-1320): while the chat is visible and in the foreground it
        // re-reads the newest page every 8 s, backing off 1/3/7 ticks after failures; leaving stops the timer.
        .task(id: scenePhase == .active && currentHistoryReady) { await pollWhileVisible() }
        .onDisappear { generation &+= 1; settleLoadingEarlier() }
    }

    /// The live message list and message links may pass only a conversation ID.
    /// Recover the typed group from the account's own list, never from message text.
    private func resolveTeamChannel() async {
        teamSource = nil
        teamViewer = nil
        guard currentHistoryReady, let viewer = loadedIdentity, expanded?.teamChannelDestination != nil else { return }
        let source: TeamChannelReference?
        if let conversation {
            source = TeamChannelReference(conversation)
        } else {
            guard let rows = try? await reader.messagingConversations() else { return }
            source = TeamChannelReference.lookup(conversationID, in: rows)
        }
        guard !Task.isCancelled, currentHistoryReady, loadedIdentity == viewer,
              source?.conversationID == conversationID else { return }
        teamSource = source
        teamViewer = viewer
    }
    static let pollInterval: Duration = .seconds(8)
    private func pollWhileVisible() async {
        guard scenePhase == .active, currentHistoryReady else { return }
        var skip = 0, failures = 0
        while !Task.isCancelled {
            try? await Task.sleep(for: Self.pollInterval)
            guard !Task.isCancelled, scenePhase == .active, currentHistoryReady, !isLoadingEarlier,
                  sendFlight.ghost == nil else { continue }
            if skip > 0 { skip -= 1; continue }
            if await pollNewest() { failures = 0 } else { failures = min(failures + 1, 3); skip = (1 << failures) - 1 }
        }
    }
    /// One quiet poll: a failure keeps the transcript (it only backs off); new messages merge in place and the
    /// view follows them only when the newest message was already the one in view (MP NEAR_BOTTOM_PX).
    private func pollNewest() async -> Bool {
        let request = generation, identity = reader.identity, source = ObjectIdentifier(reader)
        let followsLatest = visibleMessageID == nil || visibleMessageID == history.messages.last?.id
        do {
            let page = try await reader.messagingMessages(conversationID: conversationID, cursor: 0)
            guard isCurrent(request, identity, source: source), currentHistoryReady, !isLoadingEarlier,
                  sendFlight.ghost == nil else { return true }
            var next = history
            guard try next.mergeLatest(page) else { return true }
            if page.blocked != pageBlocked || page.blockedByMe != pageBlockedByMe { replyAuthority.invalidate() }
            withAnimation(CYMotion.token(.smooth, reduceMotion: reduceMotion)) {
                history = next
                pageBlocked = page.blocked; pageBlockedByMe = page.blockedByMe
                sessionPage = IMChatSessionWire.fromReader(conversation: conversation, page: page)
                if followsLatest { visibleMessageID = history.messages.last?.id }
            }
            return true
        } catch {
            return false
        }
    }
    private var transcript: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: CYSpacing.sm) {
                // MP im/chat/index.wxml:25-30: 我的举报 is the first row of the notice transcript, not a pinned bar.
                // The list's horizontal padding stays on the messages; this row stays full width, as the notice page draws it.
                if replyPolicy.isSystemNotice {
                    IMReportProgressEntry()
                        .padding(.horizontal, -CYSpacing.lg)
                }
                if history.hasMore {
                    if isLoadingEarlier {
                        ChatHistoryLoading(labelKey: "messaging.loadingEarlier", identifier: "messaging.history.loadingEarlier", fills: false)
                    } else {
                        if let earlierIssue {
                            // mp-states r3: MP im/chat cy-inline-error 更早消息没有加载 · sub · 重试 — one titled state
                            // with the reason once and the retry inside it.
                            ChatEarlierFailure(issue: earlierIssue) { Task { await loadEarlier() } }
                        } else {
                            Button { Task { await loadEarlier() } } label: {
                                // vf 12-11 (MP `.load-more`): one centred 24 rpx line in `--cy-color-status-info`, 88 rpx tall.
                                HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x1) {
                                    Text("messaging.earlier")
                                    if let earlierValue {
                                        Text(verbatim: earlierValue).accessibilityLabel(PageTemplateVoiceOver.spoken(optional: earlierValue))
                                            .foregroundStyle(CYDS.Tone.text3)
                                    }
                                }
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.link)
                                .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.cyPressable)
                            .accessibilityIdentifier("messaging.history.earlier")
                        }
                    }
                }
                if history.messages.isEmpty {
                    if sessionPage?.phase == .unknown {
                        ChatHistoryUnknown()
                    } else {
                        ChatHistoryEmpty()
                    }
                }
                let dividers = IMInboxTime.dividers(for: history.messages, now: Date())
                let accountID = loadedIdentity?.accountID ?? 0
                let positions = ChatGrouping.positions(history.messages)
                ForEach(history.messages) { message in
                    let blockedSenderID = message.senderID == accountID ? nil : message.senderID
                    let blockedSenderName = message.senderID == accountID ? nil : message.senderName
                    UGCBlockedFilterContainer(memberID: blockedSenderID, authorName: blockedSenderName) {
                        VStack(spacing: CYSpacing.sm) {
                            let isOwnRow = message.senderID == accountID && accountID > 0
                            let isNoticeRow = (conversation?.kind == .system || message.senderID == 0) && !isOwnRow
                            // G8 messages-square (MP im/chat/index.wxml:62,146,162): one time per 5-minute burst. Cards and
                            // notices keep the centred divider; a text / image bubble carries it in its own line above
                            // (「对方名 · 时间」 / my time, right-aligned). The 城瘾小助手 notice cards show their own time.
                            let isCardRow = message.type == 3 || isNoticeRow
                            if let divider = dividers[message.id], isCardRow, conversation?.kind != .system {
                                // MP `.time-div`: centred 24 rpx `--cy-text-secondary` (= tertiary), 24 rpx above.
                                IMChatDividerLabel(divider: divider).cyText(.meta).foregroundStyle(CYDS.Tone.text3)
                                    .frame(maxWidth: .infinity).padding(.top, CYDS.Space.x3)
                                    .accessibilityIdentifier("im.chat.divider.\(message.id)")
                            }
                            let answersInline = expanded != nil && MessagingInlineCardAnswers.hasAnswers(message)
                            messageRowLink(message, accountID: accountID, position: positions[message.id] ?? .single,
                                           answersInline: answersInline, inlineTime: isCardRow ? nil : dividers[message.id])
                                .cyTelegramSwipeToReply(enabled: showsComposer && !isNoticeRow) {
                                    beginReply(to: message, accountID: accountID)
                                }
                                .contextMenu {
                                    if !isNoticeRow {
                                        ControlGroup {
                                            ForEach(CYTelegramReactions.quickSet, id: \.self) { emoji in
                                                Button(emoji) { toggleReaction(emoji, for: message.id) }
                                            }
                                        }
                                        if showsComposer {
                                            Button {
                                                beginReply(to: message, accountID: accountID)
                                            } label: {
                                                Label { Text("club.channel.reply") } icon: { Image(systemName: "arrowshape.turn.up.left") }
                                            }
                                        }
                                    }
                                }
                            if let rowReactions = reactions[message.id], !rowReactions.isEmpty {
                                CYTelegramReactionBar(reactions: rowReactions, isOwn: isOwnRow) { emoji in
                                    toggleReaction(emoji, for: message.id)
                                }
                            }
                            // design-r2-social P13: the card's answers sit in the transcript, outside the row link,
                            // as the MP chat draws `genericButtons` inside the card.
                            if answersInline {
                                MessagingInlineCardAnswers(message: message, isOwn: isOwnRow, isNotice: isNoticeRow,
                                                           chosenLabel: cardChoices[message.id]) { action in
                                    answerCard(action, messageID: message.id)
                                }
                            } else if expanded?.pollCoordinator != nil, message.isPayloadVisible, message.type == 4, message.pollReference != nil {
                                MessagingInlinePollAnswer(message: message, isOwn: isOwnRow, isNotice: isNoticeRow,
                                                          votedOption: pollVotes[message.id]) {
                                    cardRoute = .poll(messageID: message.id)
                                }
                            }
                        }
                        .id(message.id)
                    }
                    .imChatRowTransition(landing: message.id == sendFlight.landingID)
                }
            }
            // MP `.row` / `.msgs-top`: `--cy-page-x` sides, `--cy-space-3` before the first message.
            .padding(.horizontal, CYDS.Space.pageX).padding(.top, CYDS.Space.x3).padding(.bottom, SquarePostsMP.rpx(20))
            .frame(maxWidth: .infinity, alignment: .leading)
            .scrollTargetLayout()
        }
        // Few messages sit just above the composer and grow upward, as in native chat.
        .defaultScrollAnchor(.bottom)
        .scrollPosition(id: $visibleMessageID, anchor: .top)
        .scrollDismissesKeyboard(.interactively)
        .scrollContentBackground(.hidden)
        .background(Color.clear)
    }
    private func reload() async {
        // Revoke old callbacks before state changes and before the next render.
        replyAuthority.invalidate()
        generation &+= 1
        let request = generation, identity = reader.identity, source = ObjectIdentifier(reader)
        history = MessagingHistory(conversationID: conversationID)
        loadedIdentity = nil; loadedReaderID = nil; phase = .loading; earlierPhase = .idle
        pageBlocked = nil; pageBlockedByMe = nil; sessionPage = nil
        guard reader.isConfigured, identity != nil, conversationID > 0,
              conversation == nil || conversation?.id == conversationID else { phase = .idle; return }
        defer { if generation == request { settleLoading() } }
        do {
            let page = try await reader.messagingMessages(conversationID: conversationID, cursor: 0)
            guard isCurrent(request, identity, source: source) else { return }
            try history.replace(with: page)
            pageBlocked = page.blocked; pageBlockedByMe = page.blockedByMe
            if page.blockedByMe == true, let peerID = conversation?.counterparty?.id, peerID > 0 {
                ugcSafety?.blockedStore.recordLocalBlock(memberID: peerID, authorName: conversation?.counterparty?.nickname)
            }
            sessionPage = IMChatSessionWire.fromReader(conversation: conversation, page: page)
            loadedIdentity = identity; loadedReaderID = source; visibleMessageID = history.messages.last?.id
            phase = .loaded(())
            markReadAfterFirstPage(request, identity, source: source)
            await resolveListedConversation(request, identity, source: source)
        } catch is CancellationError {} catch {
            guard isCurrent(request, identity, source: source) else { return }
            sessionPage = IMChatSessionWire.failed(error, conversation: conversation)
            phase = .failed(MessagingLoadIssue(error), retry: nil)
        }
    }
    /// QA-244: the group menu's 通知设置 sends the same reviewed api/im/mute as the 聊天信息 page's toggle.
    private func setMuted(_ value: Bool) {
        guard currentHistoryReady, let owner = expanded?.coordinator(conversationID), owner.isCurrent, owner.writer.isConfigured else { return }
        let mutation = IMMutation.mute(conversationID: conversationID, muted: value)
        guard replyPolicy.permits(mutation), owner.review(mutation) else { return }
        let accepted = onConversationMutationAccepted
        Task {
            await owner.confirm(stillAuthorized: { currentHistoryReady })
            guard owner.isCurrent, case .acknowledged(.muted(let applied)) = owner.visibleState else { return }
            mutedOverride = applied
            accepted(owner.scope)
        }
    }
    /// QA-246: only when the opener passed no conversation. A failed list read leaves the chat as it is.
    private func resolveListedConversation(_ request: UInt64, _ identity: MessagingReadIdentity?, source: ObjectIdentifier) async {
        guard givenConversation == nil, listedConversation?.id != conversationID else { return }
        guard let rows = try? await reader.messagingConversations(), isCurrent(request, identity, source: source),
              let match = rows.first(where: { $0.id == conversationID }) else { return }
        listedConversation = match
    }
    /// Same read and end state as `reload()` (first page, scrolled to the newest), but the transcript stays on screen
    /// while it loads and the new page lands in one animated step: new messages insert in place and a sent message
    /// takes over its ghost's position. Anything but a ready transcript takes the full `reload()`.
    private func refreshInPlace() async {
        guard currentHistoryReady else { sendFlight.cancel(); await reload(); return }
        generation &+= 1
        let request = generation, identity = reader.identity, source = ObjectIdentifier(reader)
        do {
            let page = try await reader.messagingMessages(conversationID: conversationID, cursor: 0)
            guard isCurrent(request, identity, source: source) else { return }
            var next = MessagingHistory(conversationID: conversationID)
            try next.replace(with: page)
            // Same rebinding as reload(): old callbacks lose their lease before the state changes.
            replyAuthority.invalidate()
            if page.blockedByMe == true, let peerID = conversation?.counterparty?.id, peerID > 0 {
                ugcSafety?.blockedStore.recordLocalBlock(memberID: peerID, authorName: conversation?.counterparty?.nickname)
            }
            // An earlier-page read started meanwhile would prepend onto the old cursor: drop it, as reload() does.
            if isLoadingEarlier { generation &+= 1 }
            withAnimation(CYMotion.token(.smooth, reduceMotion: reduceMotion)) {
                history = next
                pageBlocked = page.blocked; pageBlockedByMe = page.blockedByMe
                sessionPage = IMChatSessionWire.fromReader(conversation: conversation, page: page)
                earlierPhase = .idle
                visibleMessageID = history.messages.last?.id
                sendFlight.settle()
            }
            loadedIdentity = identity; loadedReaderID = source
            phase = .loaded(())
        } catch is CancellationError {
            if generation == request { sendFlight.cancel(); settleLoadingEarlier() }
        } catch {
            guard isCurrent(request, identity, source: source) else { return }
            replyAuthority.invalidate()
            sendFlight.cancel()
            history = MessagingHistory(conversationID: conversationID)
            loadedIdentity = nil; loadedReaderID = nil; earlierPhase = .idle
            pageBlocked = nil; pageBlockedByMe = nil
            sessionPage = IMChatSessionWire.failed(error, conversation: conversation)
            phase = .failed(MessagingLoadIssue(error), retry: nil)
        }
    }
    private func loadEarlier() async {
        guard !isLoading, !isLoadingEarlier, history.conversationID == conversationID, history.hasMore, let cursor = history.nextCursor,
              loadedIdentity != nil, loadedIdentity == reader.identity else { return }
        let request = generation, identity = loadedIdentity, source = ObjectIdentifier(reader), startAnchor = visibleMessageID
        earlierPhase = .loading
        defer { if generation == request { settleLoadingEarlier() } }
        do {
            let page = try await reader.messagingMessages(conversationID: conversationID, cursor: cursor)
            guard isCurrent(request, identity, source: source) else { return }
            // Keep the message the reader is looking at now (they may have scrolled while it loaded) pinned at the top,
            // and apply the older rows in one unanimated step so nothing slides under the finger.
            let anchor = visibleMessageID ?? startAnchor
            var still = Transaction(); still.disablesAnimations = true
            try withTransaction(still) {
                try history.prepend(page, requestedCursor: cursor)
                visibleMessageID = anchor
            }
        } catch is CancellationError {} catch {
            guard isCurrent(request, identity, source: source) else { return }
            let failure = MessagingLoadIssue(error)
            if failure.isTerminal {
                // Closed/unauthorized conversations stop showing their prior transcript.
                replyAuthority.invalidate()
                history = MessagingHistory(conversationID: conversationID); phase = .failed(failure, retry: nil)
            } else { earlierPhase = .failed(failure, retry: nil) }
        }
    }
    /// R7-PC-D9-1 (MP im/chat: `api/im/read` after the first page). With the reviewed ordinary-read grant on
    /// (`canReviewOrdinaryRead`) and the row reporting unread messages, it goes through
    /// the coordinator's own review → confirm, so the frozen cursor, journal and recovery are the explicit path's.
    private func markReadAfterFirstPage(_ request: UInt64, _ identity: MessagingReadIdentity?, source: ObjectIdentifier) {
        guard let owner = expanded?.coordinator(conversationID), owner.isCurrent else { return }
        // MP-first (chat/index.js:861-867 `markRead`): without the reviewed read-receipt/read-state reads, the chat still
        // posts the MP's plain `api/im/read` once the first page is on screen. The server decides; failures stay silent
        // like the MP (`hideLoading`, no toast).
        if !owner.canReviewOrdinaryRead {
            guard conversation?.unread != 0, let writer = owner.writer as? IMExpandedWriter, writer.canWriteInboxConversationRead else { return }
            let id = conversationID, scope = owner.scope, accepted = onConversationMutationAccepted
            Task {
                guard isCurrent(request, identity, source: source) else { return }
                do { try await writer.markInboxConversationRead(conversationID: id) } catch { return }
                // MP im/list `onShow` re-reads the list on return from the chat: mark the inbox row stale so Back shows the new unread count.
                guard isCurrent(request, identity, source: source) else { return }
                accepted(scope)
            }
            return
        }
        let policy = IMReadReceiptTriggerPolicy.autoOnLoadWhenGranted(imReadGranted: owner.canReviewOrdinaryRead)
        guard policy.shouldAutoMarkRead(unreadCount: conversation?.unread), owner.reviewOrdinaryRead() else { return }
        let accepted = onConversationMutationAccepted
        Task {
            await owner.confirm(stillAuthorized: { isCurrent(request, identity, source: source) })
            guard owner.isCurrent, case .acknowledged(.read) = owner.visibleState else { return }
            accepted(owner.scope)
        }
    }
    private func isCurrent(_ request: UInt64, _ identity: MessagingReadIdentity?, source: ObjectIdentifier) -> Bool {
        generation == request && !Task.isCancelled && identity != nil && reader.identity == identity
            && ObjectIdentifier(reader) == source && reader.isConfigured
            && history.conversationID == conversationID
    }
    /// A missing earlier failure message is unknown, so the row shows an em dash.
    private var earlierValue: String? {
        guard let earlierIssue else { return nil }
        if let message = earlierIssue.message, !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return message
        }
        return ChatDisplay.unknown
    }
    /// design-r2-social P13: the same checks and destinations as the detail page's `IMCardActionsView` handler.
    private func answerCard(_ action: IMCardAction, messageID: Int) {
        guard currentHistoryReady, let message = history.messages.first(where: { $0.id == messageID }),
              message.isPayloadVisible, IMCardAction.displayed(for: message).contains(action) else { return }
        if let id = message.card?.broadcastID {
            let sender = reader as? MessagingSessionReader
            Task { await sender?.reportBroadcastClick(id: id) }
        }
        switch action.destination {
        case .topic(let id):
            if let label = MessagingInlineCardAnswers.choiceLabel(action, in: message) { cardChoices[messageID] = label }
            cardRoute = .topic(id)
        case .activity(let id):
            if let label = MessagingInlineCardAnswers.choiceLabel(action, in: message) { cardChoices[messageID] = label }
            cardRoute = .activity(id)
        case .squarePost(let id):
            if let label = MessagingInlineCardAnswers.choiceLabel(action, in: message) { cardChoices[messageID] = label }
            cardRoute = .squarePost(id)
        case .couponWallet:
            if let label = MessagingInlineCardAnswers.choiceLabel(action, in: message) { cardChoices[messageID] = label }
            cardRoute = .couponWallet
        case .review:
            // MP index.js:1205-1214 `onCardTap`: 查看生成时记录 opens the sheet in place, not a pushed page.
            recordMessageID = messageID
        case .unsupported:
            break
        }
    }
    /// After the poll page closes, read the viewer's vote from the poll the coordinator already holds (no request).
    private func readPollVote(_ messageID: Int) {
        guard currentHistoryReady, let message = history.messages.first(where: { $0.id == messageID }),
              message.isPayloadVisible, let reference = message.pollReference,
              let owner = expanded?.pollCoordinator?(message.conversationID, reference),
              let poll = owner.visiblePoll, let mine = poll.myOptionId,
              let option = poll.options.first(where: { $0.id == mine }) else { return }
        pollVotes[messageID] = option.content
    }
    /// mp-nav r3 (MP im/chat index.js:1077-1094 `onLocationTap` / `onRouteTap`): a route / signup card opens its
    /// topic and a location card opens Maps in one tap; every other message keeps the message detail push.
    @ViewBuilder private func messageRowLink(_ message: MessagingMessage, accountID: Int, position: ChatGroupPosition,
                                             answersInline: Bool, inlineTime: IMInboxTime.DividerText? = nil) -> some View {
        let topicTap: Int? = !answersInline && expanded != nil ? MessagingCardTap.topicID(message) : nil
        let opensDetail = answersInline || (topicTap == nil && MessagingCardTap.mapItem(message) == nil)
        let togglesNotice = !answersInline && topicTap == nil && MessagingCardTap.togglesNotice(message, conversation: conversation, accountID: accountID)
        let opensRecord = expanded != nil && MessagingCardTap.generatedRecord(message) != nil
        let bubble = MessagingBubble(message: message, conversation: conversation, accountID: accountID, position: position,
                                     answersInline: answersInline, opensDetail: opensDetail && !togglesNotice && !opensRecord,
                                     inlineTime: inlineTime,
                                     noticeExpanded: togglesNotice ? openNotices.contains(message.id) : nil)
            .environment(\.imRecipientPreview, recipientPreviewInput)
            .imSendFlight(message.id, in: sendFlight.namespace)
        if opensRecord {
            // MP index.wxml:115 `bindtap="onCardTap"`: tapping a system review card opens 生成时记录 in place too.
            Button { if currentHistoryReady { recordMessageID = message.id } } label: { bubble }
                .buttonStyle(.cyPressable)
                .accessibilityHint(Text("im.full.reviewResult"))
                .accessibilityIdentifier("messaging.message.\(message.id)")
        } else if togglesNotice {
            // MP index.wxml:56 `onNoticeToggle`: a 城瘾小助手 text notice is clamped to three lines; a tap shows it all.
            let isOpen = openNotices.contains(message.id)
            Button {
                withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
                    if isOpen { openNotices.remove(message.id) } else { openNotices.insert(message.id) }
                }
            } label: { bubble }
                .buttonStyle(.cyPressable)
                .accessibilityHint(Text(LocalizedStringKey(isOpen ? "pqsocial.chat.notice.collapseHint" : "pqsocial.chat.notice.expandHint")))
                .accessibilityIdentifier("messaging.message.\(message.id)")
        } else if let topicID = topicTap {
            Button { openCardTopic(topicID, signup: MessagingCardTap.isSignup(message)) } label: { bubble }
                .buttonStyle(.cyPressable)
                .accessibilityIdentifier("messaging.message.\(message.id)")
        } else if !answersInline, let place = MessagingCardTap.mapItem(message) {
            Button { place.openInMaps(launchOptions: nil) } label: { bubble }
                .buttonStyle(.cyPressable)
                .accessibilityHint(Text("accountCollection.coupon.openInMaps"))
                .accessibilityIdentifier("messaging.message.\(message.id)")
        } else {
            NavigationLink {
                MessagingMessageDetailView(message: message, conversation: conversation,
                    reader: reader, identity: loadedIdentity, mediaReader: mediaReader, expanded: expanded,
                    currentMessage: { history.messages.first { $0.id == message.id } })
            } label: { bubble }
            .buttonStyle(.cyPressable)
            .accessibilityIdentifier("messaging.message.\(message.id)")
        }
    }
    private func openCardTopic(_ id: Int, signup: Bool) {
        guard currentHistoryReady else { return }
        cardRoute = signup ? .signupTopic(id) : .topic(id)
    }
    @ViewBuilder private func cardRouteDestination(_ route: MessagingCardRoute) -> some View {
        switch route {
        case .topic(let id):
            if currentHistoryReady, let expanded { TopicDetailView(id: id, reader: expanded.topicReader) }
        case .signupTopic(let id):
            if currentHistoryReady, let expanded {
                TopicDetailView(id: id, reader: expanded.topicReader,
                                unavailableWallet: expanded.pageDestination?("subpackageMember/signup/index", id))
            }
        case .activity(let id):
            if currentHistoryReady, let page = expanded?.pageDestination?("pages/activity/detail/index", id) { page }
        case .squarePost(let id):
            if currentHistoryReady, let page = expanded?.pageDestination?("pages/square/detail/index", id) { page }
        case .couponWallet:
            if currentHistoryReady, let page = expanded?.pageDestination?("subpackageMember/coupon-wallet/index", 0) { page }
        case .detail(let messageID):
            if let message = history.messages.first(where: { $0.id == messageID }) {
                MessagingMessageDetailView(message: message, conversation: conversation,
                    reader: reader, identity: loadedIdentity, mediaReader: mediaReader, expanded: expanded,
                    currentMessage: { history.messages.first { $0.id == messageID } })
            }
        case .poll(let messageID):
            if currentHistoryReady, let message = history.messages.first(where: { $0.id == messageID }),
               message.isPayloadVisible, let reference = message.pollReference,
               let owner = expanded?.pollCoordinator?(message.conversationID, reference) {
                GroupPollView(owner: owner, current: {
                    reader.identity == loadedIdentity && history.messages.first(where: { $0.id == messageID }) == message
                        && owner.reference == reference && owner.scope.conversationID == message.conversationID
                })
            } else {
                GroupPollUnavailableView()
            }
        }
    }
    private func rowTitle(_ message: MessagingMessage, accountID: Int) -> LocalizedStringKey {
        if !message.isPayloadVisible {
            return message.status == .recalled ? "messaging.message.recalled" : "messaging.message.withheld"
        }
        if message.senderID == accountID && accountID > 0 { return "messaging.you" }
        if message.senderID == 0 { return "messaging.system" }
        return "messaging.member"
    }
    private func rowSymbol(_ message: MessagingMessage, accountID: Int) -> String {
        if !message.isPayloadVisible { return "eye.slash" }
        if message.senderID == accountID && accountID > 0 { return "person.fill" }
        return "bubble.left"
    }
    private func beginReply(to message: MessagingMessage, accountID: Int) {
        let senderLabel: String
        if message.senderID == accountID && accountID > 0 {
            senderLabel = appLocalized("messaging.reply.me", locale: locale)
        } else if let name = message.senderName, !name.isEmpty {
            senderLabel = name
        } else if let name = conversation?.counterparty?.nickname, !name.isEmpty {
            senderLabel = name
        } else {
            senderLabel = appLocalized("messaging.reply.them", locale: locale)
        }
        let preview: String
        if !message.isPayloadVisible {
            preview = message.status == .recalled ? appLocalized("messaging.message.recalled", locale: locale) : appLocalized("messaging.message.withheld", locale: locale)
        } else if message.type == 1, let text = message.content?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
            preview = text
        } else if message.type == 2 {
            preview = appLocalized("messaging.image", locale: locale)
        } else if let title = message.card?.title, !title.isEmpty {
            preview = title
        } else if message.type == 4 {
            preview = appLocalized("messaging.reply.poll", locale: locale)
        } else if message.type == 13 {
            preview = appLocalized("messaging.reply.location", locale: locale)
        } else {
            preview = appLocalized("messaging.reply.message", locale: locale)
        }
        withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
            replyingTo = CYIMReplyQuote(messageID: message.id, senderLabel: senderLabel, preview: preview)
        }
    }
    private func toggleReaction(_ emoji: String, for messageID: Int) {
        CYHaptics.selection.play()
        withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
            var list = reactions[messageID] ?? []
            if let index = list.firstIndex(of: emoji) {
                list.remove(at: index)
            } else {
                list.append(emoji)
            }
            if list.isEmpty {
                reactions.removeValue(forKey: messageID)
            } else {
                reactions[messageID] = list
            }
        }
    }
}

private struct MessagingBubble: View {
    let message: MessagingMessage
    let conversation: MessagingConversation?
    let accountID: Int
    var position: ChatGroupPosition = .single
    /// design-r2-social: when the answers sit under the card, the bubble drops its 「点开即可回应」 hint.
    var answersInline = false
    /// G6-a11y: a topic / map card opens its own destination, so the "open message details" hint is dropped.
    var opensDetail = true
    /// G8 messages-square (MP im/chat `timeDivider`, index.wxml:146,162): the burst time drawn above this bubble.
    var inlineTime: IMInboxTime.DividerText? = nil
    /// pq-social (MP im/chat `.notice__text` / `--open`): nil = not a toggling notice; false = clamped to three lines.
    var noticeExpanded: Bool? = nil
    @Environment(\.imRecipientPreview) private var recipientPreview
    /// MP `.row-avatar` 64 rpx, 16 rpx to the bubble; `.notice__icon` 100 rpx.
    @ScaledMetric(relativeTo: .caption) private var avatarSize: CGFloat = SquarePostsMP.rpx(64)
    @ScaledMetric(relativeTo: .body) private var noticeIconSide: CGFloat = SquarePostsMP.rpx(100)
    private var isOwn: Bool { message.senderID == accountID && accountID > 0 }
    /// Received messages show a small avatar beside the bubble; only groups add the sender name.
    private var isGroup: Bool { conversation?.kind == .group }
    var body: some View {
        if (conversation?.kind == .system || message.senderID == 0) && !isOwn { noticeCard } else { bubbleRow }
    }
    /// Mini-program system notice: full-width card (icon, title, body, time) instead of a narrow bubble.
    private var noticeCard: some View {
        // vf 12-11 (MP im/chat wxss `.notice`): an open row, not a card — 48 rpx above and below, a 1 rpx
        // `--cy-color-border-subtle` line under it, `--cy-space-4` between the icon and the text.
        HStack(alignment: .top, spacing: CYDS.Space.x4) {
            // G8 messages-square (MP im/chat/index.wxss:266 `.notice__icon`): `--cy-info` bell on the info-soft disc.
            Image(systemName: "bell.fill").cyText(.cardTitle).foregroundStyle(CYColor.infoText)
                .frame(width: min(noticeIconSide, 60), height: min(noticeIconSide, 60))
                .background(CYColor.infoSoft, in: Circle()).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                    // MP `.notice__title`: 32 rpx semibold primary.
                    Text("messaging.system").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                    Spacer(minLength: 4)
                    // G8 messages-square (MP im/chat `noticeTime = fmtAbs(t)`): HH:mm / 昨天 HH:mm / M月D日 HH:mm, never the raw wire text.
                    if let date = IMInboxTime.parse(message.createdAt) {
                        IMChatDividerLabel(divider: IMInboxTime.dividerText(date, now: Date())).cyText(.caption).foregroundStyle(CYDS.Tone.text3)
                    }
                }
                // MP `.notice__text`: 28 rpx `--cy-text-secondary` (= tertiary), three lines until tapped.
                MessagingMessageContent(message: message, inTranscript: !answersInline)
                    .cyText(.body).foregroundStyle(CYDS.Tone.text3)
                    .lineLimit(noticeExpanded == false ? 3 : nil)
                    .fixedSize(horizontal: false, vertical: true)
                IMRecipientPreviewRow(message: message, input: recipientPreview)
            }
            .padding(.top, CYDS.Space.x1)
        }
        .padding(.vertical, CYDS.Space.x6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) { SquareThreadsHairline() }
        .accessibilityElement(children: .combine)
        .accessibilityHint(opensDetail ? Text("messaging.openDetail") : Text(verbatim: ""))
    }
    private var bubbleRow: some View {
        HStack(alignment: .top, spacing: SquarePostsMP.rpx(16)) {
            if !isOwn {
                // vf 12-11 (MP im/chat wxml `.row.left`): every received row carries its 64 rpx avatar at the top.
                // R7-PC-D9-4 (MP im/chat/index.wxml:160 `senderAvatar`): generated art as fallback.
                // MP im/chat/index.wxml:160: `senderAvatar || avatar || '/images/d_profile.png'`.
                IMRemoteAvatar(url: IMRemoteAvatar<EmptyView>.url(message.senderAvatar) ?? (isGroup ? nil : IMRemoteAvatar<EmptyView>.url(conversation?.counterparty?.avatar))) {
                    MPAsset.AvatarDefault.dProfile.resizable().scaledToFill()
                }
                    .frame(width: avatarSize, height: avatarSize)
                    .clipShape(Circle())
                    .accessibilityHidden(true)
            }
            // G8 messages-square (MP im/chat/index.wxml:146,162): no raw wire time under the bubble. Mine: the burst time above,
            // right-aligned; theirs: 「对方名 · 时间」 above (the name once per run, the time once per 5-minute burst).
            CYTelegramMessageBubble(
                isOwn: isOwn,
                clock: nil,
                position: position,
                inlineMeta: usesInlineMeta
            ) {
                if isOwn {
                    if let inlineTime { IMChatDividerLabel(divider: inlineTime) }
                } else {
                    HStack(spacing: 0) {
                        if isGroup { MessagingSenderName(message: message, conversation: conversation, accountID: accountID) }
                        else { MessagingConversationName(conversation: conversation) }
                        if let inlineTime {
                            Text(verbatim: " · ")
                            IMChatDividerLabel(divider: inlineTime)
                        }
                    }
                }
            } content: {
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    MessagingMessageContent(message: message, inTranscript: !answersInline)
                    IMRecipientPreviewRow(message: message, input: recipientPreview)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(opensDetail ? Text("messaging.openDetail") : Text(verbatim: ""))
    }
    private var usesInlineMeta: Bool {
        guard message.isPayloadVisible, message.type == 1,
              let text = message.content?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty, !text.contains("\n"), text.count <= 18 else { return false }
        return recipientPreview.leases.isEmpty
    }
}

/// Source chat 「更多」 option sheet. Entries are offered only when the reviewed
/// runtime grants the exact path; selection opens an explicit review sheet.
@MainActor private struct IMChatMoreMenu: View {
    let owner: IMSafetyCoordinator
    let conversation: MessagingConversation?
    let blockedByMe: Bool?
    let messages: [MessagingMessage]
    /// R8-PC-D9-1: the viewer, so 举报对方 can pick the peer like MP `doReportPeer` (index.js:961-968).
    var accountID: Int = 0
    var createPoll: (() -> Void)? = nil
    /// QA-244: group chats get the group menu — 频道信息 (members, notifications and send tools page) and 通知设置
    /// (消息免打扰 over api/im/mute) — plus 举报. Nil hides the row. Direct chats keep the DM menu.
    var openInfo: (() -> Void)? = nil
    /// The conversation's mute state as last read or acknowledged; nil is unknown (explicit mute / unmute rows).
    var muted: Bool? = nil
    var setMuted: ((Bool) -> Void)? = nil
    let present: () -> Void
    @Environment(\.locale) private var locale
    @State private var pendingSelection: Choice?
    @State private var peerReportClosed = false
    @State private var peerReportMemberID = 0
    @State private var showPeerReport = false
    @Environment(\.communityMemberReportContext) private var memberReportContext
    /// R8-PC-D9-1: 举报对方 is only offered when a live `CommunityMemberReportClient` (writesEnabled) is on the
    /// session, so the row is never a dead-end 「举报对方暂未开放」 alert. The app root injects
    /// `communityMemberReportContext` (writes on, MP-first: the MP mounts `<cy-report-sheet target-type="MEMBER">`
    /// for every signed-in member, `subpackageB/pages/im/chat/index.wxml:250`), which turns it on.
    var peerReportWritesEnabled: Bool = false

    private var offersPeerReport: Bool {
        (peerReportWritesEnabled || memberReportContext != nil) && IMSafetyMenu.offersPeerReport(conversation: conversation)
    }

    private enum Choice: Hashable {
        case poll
        case safety(IMSafetyMenu.Item)
        /// 举报对方. Not an `IMSafetyMenu.Item`: that switch stays the message/conversation grants.
        case peerReport
    }

    private var conversationID: Int { owner.scope.conversationID }
    private var isGroup: Bool { conversation?.kind == .group }
    private var offersGroupRows: Bool { isGroup && (openInfo != nil || setMuted != nil) }

    var body: some View {
        let menu = IMSafetyMenu(conversation: conversation, blockedByMe: blockedByMe)
        let items = menu.items.filter(granted)
        if !items.isEmpty || createPoll != nil || offersPeerReport || offersGroupRows {
            // System toolbar `Menu` (Messages / Mail pattern) instead of a drawn option sheet. A choice runs after the menu closes.
            Menu {
                if isGroup { groupRows }
                ForEach(buildOptionItems(from: items)) { item in
                    Button(role: item.isDanger ? .destructive : nil) {
                        pendingSelection = item.id
                        performPendingSelection()
                    } label: {
                        if let systemImage = item.systemImage {
                            Label(item.title, systemImage: systemImage)
                        } else {
                            Text(verbatim: item.title)
                        }
                    }
                    .accessibilityIdentifier(item.identifier ?? ("im.chat.more" + ".item"))
                }
            } label: {
                Label("im.chat.more", systemImage: "ellipsis.circle")
                    .labelStyle(.iconOnly)
            }
            .accessibilityLabel(Text("im.chat.more"))
            .accessibilityIdentifier("im.chat.more")
            .cyToast(message: Binding(get: { peerReportClosed ? "im.reportPeer.noPeerMessage" : nil },
                                      set: { if $0 == nil { peerReportClosed = false } }))
            .cySheet(isPresented: $showPeerReport) {
                CommunityMemberReportSheet(memberID: peerReportMemberID)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    /// QA-244: 频道信息 and 通知设置 lead the group menu. 置顶 and 搜索 have no backend route yet (api/im/pin,
    /// api/im/search are missing on chengyin), so they are not offered rather than shown as dead rows.
    @ViewBuilder private var groupRows: some View {
        if let openInfo {
            Button { openInfo() } label: {
                Label(appLocalized("im.group.more.info", locale: locale), systemImage: "info.circle")
            }
            .accessibilityIdentifier("im.chat.more.info")
        }
        if let setMuted {
            Menu {
                if let muted {
                    Toggle(isOn: Binding(get: { muted }, set: { setMuted($0) })) {
                        Label(appLocalized("d7.chatInfo.mute", locale: locale), systemImage: "bell.slash")
                    }
                    .toggleStyle(.automatic)
                    .tint(CYDS.Tone.accent)
                    .accessibilityIdentifier("im.chat.more.mute")
                } else {
                    Button { setMuted(true) } label: {
                        Label(appLocalized("d7.chatInfo.mute", locale: locale), systemImage: "bell.slash")
                    }
                    .accessibilityIdentifier("im.chat.more.mute")
                    Button { setMuted(false) } label: {
                        Label(appLocalized("d7.chatInfo.unmute", locale: locale), systemImage: "bell")
                    }
                    .accessibilityIdentifier("im.chat.more.unmute")
                }
            } label: {
                Label(appLocalized("im.group.more.notify", locale: locale), systemImage: "bell")
            }
            .accessibilityIdentifier("im.chat.more.notify")
        }
    }

    private func buildOptionItems(from items: [IMSafetyMenu.Item]) -> [CYOptionSheetItem<Choice>] {
        var result: [CYOptionSheetItem<Choice>] = []
        if createPoll != nil {
            result.append(CYOptionSheetItem(
                id: .poll,
                title: appLocalized("poll.create", locale: locale),
                systemImage: "chart.bar.xaxis",
                identifier: "poll.createEntry"
            ))
        }
        let peerReport = CYOptionSheetItem<Choice>(
            id: .peerReport,
            title: appLocalized("im.chat.more.reportPeer", locale: locale),
            systemImage: "exclamationmark.bubble",
            isDanger: true,
            identifier: "im.chat.more.reportPeer"
        )
        // MP im/chat/index.js:17 moreItems: 举报这条消息, 举报对方, 拉黑/解除拉黑, 隐藏会话.
        var placedPeerReport = false
        for item in items {
            result.append(CYOptionSheetItem(
                id: .safety(item),
                title: titleString(item),
                systemImage: symbol(item),
                isDanger: item == .hide || item == .block,
                identifier: "im.chat.more.\(identifier(item))"
            ))
            if item == .report, offersPeerReport { result.append(peerReport); placedPeerReport = true }
        }
        if offersPeerReport, !placedPeerReport {
            // Without the message-report row, 举报对方 still leads the safety rows.
            let firstSafety = result.firstIndex(where: { if case .safety = $0.id { return true }; return false }) ?? result.endIndex
            result.insert(peerReport, at: firstSafety)
        }
        return result
    }

    private func performPendingSelection() {
        guard let choice = pendingSelection else { return }
        pendingSelection = nil
        switch choice {
        case .poll:
            createPoll?()
        case .safety(let item):
            select(item)
        case .peerReport:
            // MP `doReportPeer`: the peer is the sender of the latest message that is not mine; none → toast
            // 对方还没发过消息，暂不能举报. Then the shared MEMBER report sheet (index.wxml:250).
            if let peer = messages.last(where: { ($0.senderID ?? 0) > 0 && $0.senderID != accountID })?.senderID {
                peerReportMemberID = peer
                showPeerReport = true
            } else {
                peerReportClosed = true
            }
        }
    }

    private func granted(_ item: IMSafetyMenu.Item) -> Bool {
        switch item {
        case .report: return owner.permits(.report(conversationID: conversationID, messageID: 1))
        case .block: return owner.permits(.block(conversationID: conversationID, targetMemberID: 1))
        case .unblock: return owner.permits(.unblock(conversationID: conversationID, targetMemberID: 1))
        case .hide: return owner.permits(.hide(conversationID: conversationID))
        }
    }
    private func select(_ item: IMSafetyMenu.Item) {
        if case .outcomeUnknown = owner.visibleState { present(); return }
        switch item {
        case .report: owner.reviewReport(messages: messages); present()
        case .hide: if owner.review(.hide(conversationID: conversationID)) { present() }
        case .block, .unblock:
            present()
            Task { await owner.reviewBlock(unblock: item == .unblock) }
        }
    }
    private func titleString(_ item: IMSafetyMenu.Item) -> String {
        switch item {
        case .report: return appLocalized("im.chat.more.report", locale: locale)
        case .block: return appLocalized("im.chat.more.block", locale: locale)
        case .unblock: return appLocalized("im.chat.more.unblock", locale: locale)
        case .hide: return appLocalized("im.chat.more.hide", locale: locale)
        }
    }
    private func symbol(_ item: IMSafetyMenu.Item) -> String {
        switch item { case .report: return "exclamationmark.bubble"; case .block: return "hand.raised"; case .unblock: return "hand.raised.slash"; case .hide: return "eye.slash" }
    }
    private func identifier(_ item: IMSafetyMenu.Item) -> String {
        switch item { case .report: return "report"; case .block: return "block"; case .unblock: return "unblock"; case .hide: return "hide" }
    }
}

/// Unknown chat values render as an em dash. A blank server string is unknown, not zero.
private enum ChatGrouping {
    /// Consecutive messages from one sender form a run: first / middle / last.
    static func positions(_ messages: [MessagingMessage]) -> [Int: ChatGroupPosition] {
        var out: [Int: ChatGroupPosition] = [:]
        for (i, m) in messages.enumerated() {
            let prev = i > 0 && messages[i - 1].senderID == m.senderID
            let next = i + 1 < messages.count && messages[i + 1].senderID == m.senderID
            out[m.id] = prev ? (next ? .middle : .last) : (next ? .first : .single)
        }
        return out
    }
}

private enum ChatDisplay {
    static let unknown = "—"
    static func stamp(_ value: String?) -> String {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? unknown : trimmed
    }
}

/// Layout-shaped loading. The visible label keeps the existing localization key.
private struct ChatHistoryLoading: View {
    let labelKey: LocalizedStringKey
    let identifier: String
    var fills = true
    var body: some View {
        if fills {
            // k60-states row 53 (P42): the first page shows redacted message rows, not a spinner.
            CYSkeleton(variant: .row, label: labelKey)
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .accessibilityIdentifier(identifier)
        } else {
            row
        }
    }
    private var row: some View {
        ProgressView(labelKey)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .top)
            .accessibilityIdentifier(identifier)
    }
}

/// Empty transcript. G8 messages-square (MP im/chat/index.wxml:43 `cy-empty kind="empty" title="还没有消息"`): one title, no sub.
private struct ChatHistoryEmpty: View {
    var body: some View {
        // pp8: Liquid Dark empty card (std-refs §10) in place of the system unavailable view.
        CYLiquidEmptyState(systemImage: "tray", title: "messaging.history.empty")
            .frame(minHeight: 280)
            .accessibilityIdentifier("messaging.history.empty")
    }
}

/// IMChatSessionPhase.unknown: the read answered, but the page cannot prove the chat is empty.
/// The "load earlier" row above stays the way forward; nothing is shown as zero.
private struct ChatHistoryUnknown: View {
    var body: some View {
        CYLiquidEmptyState(systemImage: "questionmark.bubble", title: "im.chat.unknown.title", message: "im.chat.unknown.hint")
            .frame(minHeight: 280)
            .accessibilityIdentifier(IMChatSessionPage.unknownAccessibilityIdentifier)
    }
}

/// Issue copy stays on the existing keys. Retry is secondary so a closed chat has one primary.
/// mp-states r3 (MP im/chat wxml:39-42): a closed or refused chat reads 这个组局已结束 / 这个会话无法打开 with
/// 返回消息列表 and no sub line; a missing link gets 返回; a failed read keeps 消息加载失败 · reason · 重试.
private struct ChatHistoryStatus: View {
    let issue: MessagingLoadIssue
    let identifier: String
    let retry: () -> Void
    @Environment(\.dismiss) private var dismiss
    private var titleKey: String {
        // G8 messages-square (MP im/chat/index.wxml:39 `cy-empty kind="missing-param"`): a bad link reads 链接已失效.
        if issue.titleKey == "messaging.missing" { return "mp.common.linkExpired" }
        return issue.titleKey == "messaging.accessDenied" ? "im.chat.denied" : issue.titleKey
    }
    private var backKey: String? {
        switch issue.titleKey {
        case "messaging.closed", "messaging.accessDenied": return "im.chat.backToList"
        case "messaging.missing": return "action.back"
        default: return nil
        }
    }
    /// pp8: drawn as the Liquid Dark empty card (std-refs §10: symbol circle, 22 pt title, grey body, one
    /// secondary capsule) because the server reason is verbatim, which `CYLiquidEmptyState` does not take.
    var body: some View {
        VStack(spacing: CYDS.Space.x3) {
            Image(systemName: issue.canRetry ? "exclamationmark.triangle" : "lock")
                .cyText(.body, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text)
                .frame(width: CYDS.Liquid.circleButton, height: CYDS.Liquid.circleButton)
                .background(CYDS.Liquid.iconCircle, in: Circle())
                .cyIconSwap(value: issue.canRetry)
                .accessibilityHidden(true)
            Text(LocalizedStringKey(titleKey))
                .cyText(.sheetTitle)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .cyTextSwap(value: titleKey)
                .accessibilityAddTraits(.isHeader)
            detailText
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if issue.canRetry {
                CYSecondaryButton("messaging.retry", fullWidth: false, action: retry)
                    .accessibilityIdentifier(identifier + ".retry")
                    .padding(.top, CYDS.Space.x2)
            } else if let backKey {
                CYSecondaryButton(LocalizedStringKey(backKey), fullWidth: false) { dismiss() }
                    .accessibilityIdentifier(identifier + ".back")
                    .padding(.top, CYDS.Space.x2)
            }
        }
        .padding(.horizontal, CYDS.Space.x6)
        .padding(.vertical, CYDS.Space.x8 + CYDS.Space.x2)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            RoundedRectangle(cornerRadius: CYDS.Liquid.tileRadius, style: .continuous)
                .strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
                .allowsHitTesting(false)
        }
        .padding(CYDS.Space.x4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }
    @ViewBuilder private var detailText: some View {
        if let message = issue.message {
            Text(verbatim: message)
        } else if backKey == nil {
            Text(LocalizedStringKey(issue.detailKey))
        }
    }
}

/// Same safety owner calls as the shared review sheet. The reviewing step is the native `MemberConfirmSheet`.
@MainActor private struct ChatSafetySheet: View {
    @StateObject private var model: IMSafetyModel
    let onSettled: (IMSafetyAction) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var task: Task<Void, Never>?

    init(owner: IMSafetyCoordinator, onSettled: @escaping (IMSafetyAction) -> Void) {
        _model = StateObject(wrappedValue: IMSafetyModel(owner: owner))
        self.onSettled = onSettled
    }

    var body: some View {
        Group {
            if case .reviewing(let action) = model.state {
                reviewing(action)
            } else {
                statusForm
            }
        }
        .themeDomain(.player)
        .accessibilityIdentifier("im.safety.sheet")
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(isInFlight)
        .onDisappear {
            if case .acknowledged(let action) = model.state { onSettled(action) }
            model.owner.cancelReview()
        }
    }

    private var isInFlight: Bool {
        switch model.state { case .submitting, .verifying, .resolving: return true; default: return false }
    }

    private func reviewing(_ action: IMSafetyAction) -> some View {
        let copy = IMSafetyCopy(action)
        let allKeys = copy.consequenceKeys
        let consequences = Array(allKeys.enumerated()).map { index, key in
            CYConfirmConsequence(
                systemImage: (confirmsDestructively(action) && index == allKeys.count - 1) ? "exclamationmark.triangle" : "info.circle",
                text: appLocalized(String.LocalizationValue(key), locale: locale)
            )
        }
        return MemberConfirmSheet(
            title: appLocalized(String.LocalizationValue(copy.titleKey), locale: locale),
            message: confirmationMessage(copy),
            confirmTitle: appLocalized(String.LocalizationValue(copy.confirmKey), locale: locale),
            isDestructive: confirmsDestructively(action),
            confirmIdentifier: "im.safety." + "confirm",
            cancelIdentifier: "im.safety." + "cancel",
            titleIdentifier: "im.safety." + "reviewTitle",
            consequences: consequences,
            onCancel: { dismiss() }
        ) {
            run { await model.owner.confirm() }
        }
    }

    /// Every non-review state stays reachable. Confirm, retry, and verify still call the owner.
    /// pp8 (std-common §6): grouped dark card on the black canvas instead of a default `Form`.
    private var statusForm: some View {
        NavigationStack {
            ScrollView {
                CYGroupedCard {
                    VStack(alignment: .leading, spacing: CYDS.Space.x3) { statusContent }
                        .padding(.horizontal, CYDS.Space.x4)
                        .padding(.vertical, CYDS.Space.x2)
                }
                .padding(.horizontal, CYDS.Space.x4)
                .padding(.top, CYDS.Space.x2)
            }
                .scrollContentBackground(.hidden)
                .background(CYDS.Tone.bg)
                .navigationTitle(Text("im.safety.title"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("action.close") { dismiss() }
                            .disabled(isInFlight)
                            .accessibilityIdentifier("im.safety.close")
                    }
                }
        }
    }

    @ViewBuilder private var statusContent: some View {
        switch model.state {
        case .idle:
            Text("im.safety.idle").accessibilityIdentifier("im.safety.idle")
        case .resolving:
            ProgressView("im.safety.resolving").accessibilityIdentifier("im.safety.resolving")
        case .unavailable(let message):
            Label("im.safety.unavailable", systemImage: "exclamationmark.circle").accessibilityIdentifier("im.safety.unavailable")
            if let message, !message.isEmpty { Text(verbatim: message).foregroundStyle(CYDS.Tone.text2) }
        case .reviewing(_):
            EmptyView()
        case .submitting:
            ProgressView("im.safety.submitting").accessibilityIdentifier("im.safety.submitting")
        case .verifying:
            ProgressView("im.safety.verifying").accessibilityIdentifier("im.safety.verifying")
        case .acknowledged(let action):
            let copy = IMSafetyCopy(action)
            Label(LocalizedStringKey(copy.doneKey), systemImage: "checkmark.circle").accessibilityIdentifier("im.safety.done")
            if let key = copy.doneDetailKey { Text(LocalizedStringKey(key)).foregroundStyle(CYDS.Tone.text2) }
            Button("action.close") { dismiss() }
                .buttonStyle(CYDSButtonStyle(kind: .primary))
                .accessibilityIdentifier("im.safety.doneClose")
        case .rejected(let action, let message):
            Label(LocalizedStringKey(IMSafetyCopy(action).failureKey), systemImage: "xmark.octagon").accessibilityIdentifier("im.safety.rejected")
            if let message, !message.isEmpty { Text(verbatim: message).foregroundStyle(CYDS.Tone.text2) }
            Button("im.safety.retrySame") { run { await model.owner.retryUnchanged() } }
                .buttonStyle(CYDSButtonStyle(kind: .secondary))
                .accessibilityIdentifier("im.safety.retry")
        case .outcomeUnknown(let action):
            Label("im.safety.unknown", systemImage: "questionmark.circle").accessibilityIdentifier("im.safety.unknown")
            if case .report = action {
                Text("im.safety.unknownReport").foregroundStyle(CYDS.Tone.text2)
            } else if case .reportWithReason = action {
                Text("im.safety.unknownReport").foregroundStyle(CYDS.Tone.text2)
            } else {
                Text("im.safety.unknownHint").foregroundStyle(CYDS.Tone.text2)
                Button("im.safety.verify") { run { await model.owner.verify() } }
                    .buttonStyle(CYDSButtonStyle(kind: .secondary))
                    .accessibilityIdentifier("im.safety.verify")
            }
            Button("im.safety.retrySame") { run { await model.owner.retryUnchanged() } }
                .buttonStyle(CYDSButtonStyle(kind: .secondary))
                .accessibilityIdentifier("im.safety.retry")
        case .notApplied:
            Label("im.safety.notApplied", systemImage: "arrow.uturn.backward.circle").accessibilityIdentifier("im.safety.notApplied")
            Button("im.safety.retrySame") { run { await model.owner.retryUnchanged() } }
                .buttonStyle(CYDSButtonStyle(kind: .secondary))
                .accessibilityIdentifier("im.safety.retry")
        }
    }

    private func confirmationMessage(_ copy: IMSafetyCopy) -> String {
        copy.contentKey.map { appLocalized(String.LocalizationValue($0), locale: locale) } ?? ""
    }

    /// Hide and block stay destructive. Report and unblock keep one primary confirm.
    private func confirmsDestructively(_ action: IMSafetyAction) -> Bool {
        switch action {
        case .hide, .block: return true
        case .report, .reportWithReason, .unblock: return false
        }
    }

    private func run(_ body: @escaping @MainActor () async -> Void) {
        guard task == nil else { return }
        task = Task { @MainActor in await body(); task = nil }
    }
}

/// mp-states r3: MP `subpackageB/pages/im/chat/index.wxml:31` cy-inline-error load-failure
/// 更早消息没有加载 · sub loadMoreError · 重试.
private struct ChatEarlierFailure: View {
    let issue: MessagingLoadIssue
    let retry: () -> Void

    var body: some View {
        CYSectionFailure(detail: detail) {
            Text("messaging.earlierFailed")
        } actions: {
            Button(action: retry) {
                Text("messaging.retry")
            }
            .accessibilityIdentifier("messaging.history.earlier")
        }
        .accessibilityIdentifier("messaging.history.earlierError")
    }

    private var detail: Text {
        if let message = issue.message {
            return Text(verbatim: message)
        }
        return Text(LocalizedStringKey(issue.detailKey))
    }
}
