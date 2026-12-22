import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// MARK: - W6 / G2 Apple-Native Discord-Style Club Channel Messaging, Safety (1.2), and Club Admin Views

/// Embedded Discord-style channel messaging view inside Club Detail (Deliverables 2 & 3, App Store Guideline 1.2).
public struct ClubChannelMessagingView: View {
    public let club: ClubRecord
    public let viewerMemberID: Int
    public let viewerRoleTier: ChannelMemberRoleTier
    public let capabilities: ChannelModerationCapabilities
    @StateObject private var moderationCoordinator: ClubChannelModerationCoordinator
    @State private var directoryProjection: ChannelCategoryDirectoryProjection
    @State private var selectedChannelID: Int64
    @State private var messagesByChannelID: [Int64: [ChannelTranscriptMessage]]
    @State private var viewportState: ChannelTranscriptViewportState
    @State private var sendStateMachine: ChannelSendStateMachine
    @State private var contentFilter: ChannelContentFilterHook
    @State private var pollingSchedule = ChannelPollingBackoffSchedule()
    @State private var memberRoster: [ChannelMemberRoleItem]
    @State private var replyReferences: [Int: ChannelReplyThreadReference] = [:]
    @State private var activeReplyTarget: MessagingMessage?
    @State private var composerText: String = ""
    @State private var showChannelList: Bool
    @State private var showMemberRosterSheet: Bool = false
    @State private var activeChannelTool: ChannelToolbarTool?
    @State private var showRoutePickerSheet: Bool = false
    @State private var showPlusSheet: Bool = false
    @State private var showMoreSheet: Bool = false
    /// Message report and delete wait for a confirmation. Block and hide stay on the IM history.
    @State private var pendingMessageReport: MessagingMessage?
    @State private var pendingMessageDelete: MessagingMessage?
    @State private var unreadByChannelID: [Int64: Int] = [:]
    @State private var mentionByChannelID: [Int64: Int] = [:]
    @State private var reactionCountsByMessageID: [String: [String: Int]] = [:]
    @State private var viewerReactedKeys: Set<String> = []
    @State private var activeReactionPickerMessageID: String?
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var composerTypeSize
    @Environment(\.ugcSafetyContext) private var ugcSafety

    private enum ChannelToolbarTool: String, Identifiable {
        case search
        case pins
        case progress

        var id: String { rawValue }
    }

    /// QA-244 (OD #47): the club channel's ⋯ is the group channel menu — 成员, 通知 (所有消息 / 频道免打扰 over
    /// api/im/mute), 搜索消息, 置顶消息 — then 举报这条消息. A channel has no single 对方, so the 1-to-1 rows
    /// (举报对方, 拉黑, 隐藏会话) are not offered here.
    private enum ChannelMoreAction: Hashable {
        case members
        case mute
        case unmute
        case search
        case pins
        case reportMessage
    }

    private let rawListing: ChannelDirectoryListing
    private let roleBadgesByMemberID: [Int: String]
    private let safetyService: (any ClubChannelSafetyServing)?
    private let topicReader: (any TopicReading)?
    private let messageSearchDestination: ((Int64) -> AnyView)?
    private let pinnedMessagesDestination: ((Int64) -> AnyView)?
    private let progressBoardDestination: ((Int64) -> AnyView)?

    public init(
        club: ClubRecord,
        viewerMemberID: Int,
        viewerRoleTier: ChannelMemberRoleTier = .member,
        capabilities: ChannelModerationCapabilities = ChannelModerationCapabilities(),
        listing: ChannelDirectoryListing,
        startsInChannelList: Bool = true,
        initialMessages: [ChannelTranscriptMessage] = [],
        initialMessagesByChannelID: [Int64: [ChannelTranscriptMessage]] = [:],
        memberRoster: [ChannelMemberRoleItem] = [],
        mentionCountsByChannelID: [Int64: Int] = [:],
        blockedSenderIDs: Set<Int> = [],
        activeBans: [ChannelModerationBanRecord] = [],
        rulesVersion: Int = 1,
        rulesStore: any ChannelRulesAcceptanceStoring = UserDefaultsChannelRulesAcceptanceStore(),
        blockedUsersStore: any ChannelBlockedUsersStoring = UserDefaultsChannelBlockedUsersStore(),
        safetyService: (any ClubChannelSafetyServing)? = nil,
        topicReader: (any TopicReading)? = nil,
        messageSearchDestination: ((Int64) -> AnyView)? = nil,
        pinnedMessagesDestination: ((Int64) -> AnyView)? = nil,
        progressBoardDestination: ((Int64) -> AnyView)? = nil
    ) {
        self.club = club
        _showChannelList = State(initialValue: startsInChannelList)
        self.viewerMemberID = viewerMemberID
        self.viewerRoleTier = viewerRoleTier
        self.capabilities = capabilities
        self.rawListing = listing
        self.memberRoster = memberRoster
        self.safetyService = safetyService
        self.topicReader = topicReader
        self.messageSearchDestination = messageSearchDestination
        self.pinnedMessagesDestination = pinnedMessagesDestination
        self.progressBoardDestination = progressBoardDestination

        for senderID in blockedSenderIDs where senderID > 0 {
            blockedUsersStore.addBlockedUser(
                targetMemberID: senderID,
                clubID: club.id,
                viewerMemberID: viewerMemberID
            )
        }
        let persistedBlocked = blockedUsersStore.blockedUserIDs(
            clubID: club.id,
            viewerMemberID: viewerMemberID
        ).union(blockedSenderIDs)

        let badges = Dictionary(
            uniqueKeysWithValues: memberRoster.map { ($0.memberID, $0.badgeLabel) }
        )
        self.roleBadgesByMemberID = badges
        let initialProjection = ChannelCategoryDirectoryProjection(
            listing: listing,
            mentionCountsByChannelID: mentionCountsByChannelID
        )
        _directoryProjection = State(initialValue: initialProjection)
        let firstChannelID = initialProjection.groups.first?.channels.first?.id ?? listing.channels.first?.id ?? 1
        _selectedChannelID = State(initialValue: firstChannelID)

        var mergedByChannel = initialMessagesByChannelID
        if mergedByChannel[firstChannelID] == nil && !initialMessages.isEmpty {
            mergedByChannel[firstChannelID] = initialMessages
        }
        _messagesByChannelID = State(initialValue: mergedByChannel)
        let startingMessages = mergedByChannel[firstChannelID] ?? initialMessages
        _viewportState = State(initialValue: ChannelTranscriptViewportState(initialMessages: startingMessages, hasMoreOlderPages: true))
        _sendStateMachine = State(initialValue: ChannelSendStateMachine(conversationID: Int(firstChannelID)))
        _contentFilter = State(initialValue: ChannelContentFilterHook(blockedSenderIDs: persistedBlocked))
        _mentionByChannelID = State(initialValue: mentionCountsByChannelID)

        let initialMuted = Set(
            listing.channels.compactMap { entry in
                entry.myState?.notifyPref == 2 ? entry.id : nil
            }
        )
        _moderationCoordinator = StateObject(
            wrappedValue: ClubChannelModerationCoordinator(
                clubID: club.id,
                viewerMemberID: viewerMemberID,
                viewerRoleTier: viewerRoleTier,
                capabilities: capabilities,
                isChannelAccessRevoked: false,
                rulesVersion: rulesVersion,
                rulesStore: rulesStore,
                blockedUsersStore: blockedUsersStore,
                service: safetyService,
                initialMutedChannelIDs: initialMuted,
                initialActiveBans: activeBans
            )
        )
    }

    private var selectedChannel: ChannelDiscordItemProjection? {
        for group in directoryProjection.groups {
            if let match = group.channels.first(where: { $0.id == selectedChannelID }) {
                return match
            }
        }
        return directoryProjection.groups.first?.channels.first
    }

    private var safetyPolicy: ChannelSafetyModerationPolicy {
        moderationCoordinator.policy
    }

    private var effectiveMemberRoster: [ChannelMemberRoleItem] {
        memberRoster.filter { !moderationCoordinator.removedMemberIDs.contains($0.memberID) }
    }

    private var burstGroups: [ChannelMessageBurstGroup] {
        var machine = sendStateMachine
        let visibleServerMessages = viewportState.messages.filter { item in
            !moderationCoordinator.deletedMessageIDs.contains(item.wireMessage.id)
        }
        let combined = machine.mergedTranscript(serverMessages: visibleServerMessages)
        return ChannelMessageBurstGrouper.group(
            messages: combined,
            roleBadgeByMemberID: roleBadgesByMemberID,
            replyReferencesByMessageID: replyReferences,
            contentFilter: localizedFilter
        )
    }

    private var localizedFilter: ChannelContentFilterHook {
        let globalBlocked = ugcSafety?.blockedStore.blockedMemberIDs ?? []
        return ChannelContentFilterHook(
            blockedSenderIDs: moderationCoordinator.blockedSenderIDs
                .union(contentFilter.blockedSenderIDs)
                .union(globalBlocked),
            mutedKeywords: contentFilter.mutedKeywords,
            maskObjectionableContent: contentFilter.maskObjectionableContent,
            locale: locale
        )
    }

    private var mutedByChannelID: [Int64: Bool] {
        var map: [Int64: Bool] = [:]
        for channel in rawListing.channels {
            map[channel.id] = moderationCoordinator.mutedChannelIDs.contains(channel.id)
        }
        return map
    }

    private var isCompact: Bool { sizeClass != .regular }

    public var body: some View {
        VStack(spacing: 0) {
            if let banner = moderationCoordinator.feedbackBanner {
                moderationBannerView(banner)
            }
            if directoryProjection.groups.isEmpty {
                let emptyTitle = appLocalized("club.channel.empty.title", locale: locale)
                let emptyDesc = appLocalized("club.channel.empty.message", locale: locale)
                CYEmptyState(systemImage: "number", verbatimTitle: emptyTitle, verbatimSubtitle: emptyDesc)
                    .frame(maxHeight: .infinity)
            } else if isCompact && showChannelList {
                // iPhone: Discord 2-pane rail + dark channel tree.
                discordCompactChannelWorkspace
            } else {
                conversationColumn
                    .toolbar { channelTopBar }
                    // Discord: an open channel is read. The first channel opens without `selectChannel`, so clear it here too.
                    .onAppear { markOpenChannelRead() }
            }
        }
        .background(CYDS.Tone.bg)
        .cyTransparentEdgeNav()
        .themeDomain(.player)
        .cySheet(isPresented: $showMemberRosterSheet) {
            ClubChannelMemberRosterSheet(
                clubName: club.name,
                sections: ChannelMemberRoleRoster.buildSections(from: effectiveMemberRoster, locale: locale),
                activeChannelID: Int(selectedChannelID),
                coordinator: moderationCoordinator
            )
            .cySheet()
        }
        .cySheet(item: $activeChannelTool) { tool in
            channelToolSheet(for: tool)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .themeDomain(.player)
        }
        .cySheet(isPresented: $showRoutePickerSheet) {
            if let topicReader {
                CYIMRoutePickerSheet(reader: topicReader) { topic in
                    sendRouteShareChannelMessage(topic)
                }
            }
        }
    }

    /// MP im/chat plus sheet: title 发送, items 图片 / 位置 / 路线, immediate select.
    private var plusSheetItems: [CYOptionSheetItem<IMComposerPlusItem>] {
        [
            CYOptionSheetItem(id: .image, title: appLocalized("im.composer.plus.image", locale: locale), identifier: "im.composer.plus.image"),
            CYOptionSheetItem(id: .location, title: appLocalized("im.composer.plus.location", locale: locale), identifier: "im.composer.plus.location"),
            CYOptionSheetItem(id: .route, title: appLocalized("im.composer.plus.route", locale: locale), identifier: "im.composer.plus.route")
        ]
    }

    /// QA-244: the group channel menu. Each row is offered only when this screen can run it: 搜索消息 / 置顶消息 need
    /// the host's destination (api/im/search and api/im/pins are `.missing` on chengyin, so the production host passes
    /// none and the rows stay hidden instead of dead); 通知 needs the safety service that sends api/im/mute.
    private var moreSheetItems: [CYOptionSheetItem<ChannelMoreAction>] {
        var items: [CYOptionSheetItem<ChannelMoreAction>] = [
            CYOptionSheetItem(id: .members, title: appLocalized("club.channel.members", locale: locale), systemImage: "person.2", identifier: "im.chat.more.members")
        ]
        if safetyService != nil {
            let muted = moderationCoordinator.mutedChannelIDs.contains(selectedChannelID)
            items.append(muted
                ? CYOptionSheetItem(id: .unmute, title: appLocalized("club.channel.unmute", locale: locale), systemImage: "bell", identifier: "im.chat.more.unmute")
                : CYOptionSheetItem(id: .mute, title: appLocalized("club.channel.mute", locale: locale), systemImage: "bell.slash", identifier: "im.chat.more.mute"))
        }
        if messageSearchDestination != nil {
            items.append(CYOptionSheetItem(id: .search, title: appLocalized("club.channel.search", locale: locale), systemImage: "magnifyingglass", identifier: "im.chat.more.search"))
        }
        if pinnedMessagesDestination != nil {
            items.append(CYOptionSheetItem(id: .pins, title: appLocalized("club.channel.pins", locale: locale), systemImage: "pin", identifier: "im.chat.more.pins"))
        }
        if latestOtherMessage != nil {
            items.append(CYOptionSheetItem(id: .reportMessage, title: appLocalized("im.chat.more.report", locale: locale), isDanger: true, identifier: "im.chat.more.report"))
        }
        return items
    }

    private func openPlusItem(_ item: IMComposerPlusItem) {
        switch item {
        case .route:
            guard topicReader != nil else { return }
            showRoutePickerSheet = true
        case .image, .location, .poll:
            break
        }
    }

    private func openMoreItem(_ action: ChannelMoreAction) {
        switch action {
        case .members:
            showMemberRosterSheet = true
        case .mute, .unmute:
            let channelID = Int(selectedChannelID)
            let muted = action == .mute
            let locale = locale
            Task { await moderationCoordinator.muteChannel(conversationID: channelID, muted: muted, locale: locale) }
        case .search:
            activeChannelTool = .search
        case .pins:
            activeChannelTool = .pins
        case .reportMessage:
            if let message = latestOtherMessage {
                pendingMessageReport = message
            }
        }
    }

    /// MP `doReport` / `doReportPeer`: the latest message from someone else, never the viewer's own row.
    private var latestOtherMessage: MessagingMessage? {
        viewportState.messages.map(\.wireMessage).last { message in
            guard let sender = message.senderID else { return false }
            return message.id > 0 && sender > 0 && sender != viewerMemberID
        }
    }

    @ViewBuilder
    private func moderationBannerView(_ banner: ChannelModerationFeedbackBanner) -> some View {
        HStack(spacing: CYSpacing.sm) {
            Image(systemName: banner.isError ? "exclamationmark.triangle.fill" : "checkmark.shield.fill")
                .accessibilityHidden(true)
                .foregroundStyle(banner.isError ? CYColor.dangerText : CYColor.successText)
            Text(banner.message)
                .font(.footnote)
            Spacer()
            if banner.canRetry {
                Button(appLocalized("action.retry", locale: locale)) {
                    Task {
                        _ = await moderationCoordinator.retryLastFailedAction(locale: locale)
                        refreshDirectoryProjection()
                    }
                }
                .buttonStyle(.cy(.text, fullWidth: false))
                .accessibilityIdentifier("club.channel.moderation.retryButton")
            }
            Button {
                moderationCoordinator.clearBanner()
            } label: {
                Text(appLocalized("action.close", locale: locale))
                    .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.cy(.text, fullWidth: false))
            .font(.footnote)
        }
        .padding(.horizontal)
        .padding(.vertical, CYSpacing.sm)
        .background(CYDS.Tone.card)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("club.channel.moderation.banner")
    }

    /// mp-club r3 pass 27 (sweep ad55acd94, d4-channel-chat): in a read-only announcement channel a member cannot post,
    /// so the rules gate (which only unlocks posting) is not asked twice; the composer says who can post instead.
    private var isReadOnlyForViewer: Bool {
        selectedChannel?.isReadOnlyAnnouncement == true && !safetyPolicy.canModerateMessages
    }

    private func replyLine(_ target: MessagingMessage) -> String {
        let id = target.senderID ?? 0
        let name = target.senderName ?? appLocalized("club.channel.member.fallback \(String(id))", locale: locale)
        let body = target.content ?? ""
        return appLocalized("club.channel.reply.line \(name) \(body)", locale: locale)
    }

    /// ADA 1128 d4-channel-chat: one header only. The channel name, list button and 更多 live in the navigation bar
    /// (`channelTopBar`), so no second bar sits under it.
    @ViewBuilder private var conversationColumn: some View {
        VStack(spacing: 0) {
            if isCompact {
                channelTranscriptColumn
            } else {
                HStack(spacing: 0) {
                    discordServerRail
                    channelCategorySidebar
                        .frame(width: 260)
                    Divider()
                    channelTranscriptColumn
                }
            }
        }
        .background(CYDS.Tone.bg)
    }

    // MARK: - Discord Compact 2-Pane Rail + Channel Tree

    private var discordCompactChannelWorkspace: some View {
        let panelShape = UnevenRoundedRectangle(
            topLeadingRadius: CYDS.Radius.sheet,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: 0,
            style: .continuous
        )
        return HStack(spacing: 0) {
            discordServerRail
            channelCategorySidebar
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(CYDS.Tone.card, in: panelShape)
                .clipShape(panelShape)
        }
        .background(CYDS.Tone.bg)
    }

    private var discordServerRail: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: CYDS.Space.x3) {
                Button {
                    dismiss()
                } label: {
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: CYDS.Radius.pill, style: .continuous)
                            .fill(CYDS.Tone.card)
                            .frame(width: 44, height: 44)
                            .overlay {
                                Image(systemName: "bubble.left.and.bubble.right.fill")
                                    .cyText(.cardTitle)
                                    .foregroundStyle(CYDS.Tone.text2)
                            }
                            .frame(maxWidth: .infinity)
                    }
                    .frame(width: 60, height: 46)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.cyPressable)
                .accessibilityLabel(Text(verbatim: appLocalized("club.channel.backToMessages", locale: locale)))

                Divider()
                    .frame(width: 28)

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(CYDS.Tone.accent)
                        .frame(width: 4, height: 34)

                    RoundedRectangle(cornerRadius: CYDS.Radius.inner + 2, style: .continuous)
                        .fill(CYDS.Tone.accent)
                        .frame(width: 44, height: 44)
                        .overlay {
                            Image(systemName: "person.3.fill")
                                .cyText(.cardTitle)
                                .foregroundStyle(CYDS.Tone.onAccent)
                        }
                        .frame(maxWidth: .infinity)
                }
                .frame(width: 60, height: 46)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: club.name))
                .accessibilityAddTraits(.isSelected)
            }
            .padding(.top, CYDS.Space.x2)
            .padding(.bottom, CYDS.Space.x6)
        }
        .frame(width: 60)
        .background(CYDS.Tone.bg)
    }

    // MARK: - Top Header Bar

    @ToolbarContentBuilder private var channelTopBar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            if isCompact {
                Button {
                    showChannelList = true
                } label: {
                    Image(systemName: "list.bullet")
                        .imageScale(.large)
                        .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.cyPressable)
                .accessibilityLabel(appLocalized("club.channel.list", locale: locale))
                .accessibilityIdentifier("club.channel.backToList")
            }
        }
        ToolbarItem(placement: .principal) {
            if let channel = selectedChannel {
                // MP im/chat hero is the conversation name alone.
                Text(channel.name)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(composerTypeSize.isAccessibilitySize ? 1 : 2)
                    .multilineTextAlignment(.center)
                    // a11y-dt r3 run 77: the navigation bar has a fixed height, so a wrapping AX5 headline spilled over the
                    // transcript. Cap it like the system inline title; long-press shows the Large Content Viewer.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .accessibilityShowsLargeContentViewer()
                    .accessibilityAddTraits(.isHeader)
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            // QA-244: one 更多 control holding the group channel menu (members, notifications, search, pins, report).
            Button {
                showMoreSheet = true
            } label: {
                Text("im.chat.more")
                    .cyText(.bodyMedium)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.cyPressable)
            .accessibilityIdentifier("im.chat.more")
            .cyOptionDialog(
                appLocalized("im.chat.more", locale: locale),
                isPresented: $showMoreSheet,
                items: moreSheetItems,
                onSelect: openMoreItem
            )
        }
    }

    @ViewBuilder
    private func channelToolSheet(for tool: ChannelToolbarTool) -> some View {
        NavigationStack {
            Group {
                switch tool {
                case .search:
                    if let destination = messageSearchDestination {
                        destination(selectedChannelID)
                    }
                case .pins:
                    if let destination = pinnedMessagesDestination {
                        destination(selectedChannelID)
                    }
                case .progress:
                    if let destination = progressBoardDestination {
                        destination(selectedChannelID)
                    }
                }
            }
            .background(CYDS.Tone.bg)
            .cyPlainPlayer()
        }
    }

    // MARK: - Category-Grouped Sidebar

    private var channelCategorySidebar: some View {
        VStack(spacing: 0) {
            HStack(spacing: CYDS.Space.x2) {
                Text(verbatim: club.name)
                    .cyText(.sectionTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.vertical, CYDS.Space.x3)

            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    ForEach(directoryProjection.groups) { group in
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            HStack(spacing: CYDS.Space.x2) {
                                Text(group.title)
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text2)
                                Spacer(minLength: 0)
                                if group.totalMentionCount > 0 {
                                    Text(verbatim: "@\(group.totalMentionCount)")
                                        .cyText(.caption)
                                        .monospacedDigit()
                                        .foregroundStyle(CYDS.Tone.danger)
                                        .accessibilityLabel(Text(verbatim: mentionSpoken(group.totalMentionCount)))
                                }
                            }
                            .padding(.horizontal, CYDS.Space.x3)
                            .padding(.top, CYDS.Space.x2)
                            .accessibilityAddTraits(.isHeader)

                            ForEach(group.channels) { channel in
                                channelSidebarRow(channel)
                            }
                        }
                    }
                }
                .padding(.horizontal, CYDS.Space.x2)
                .padding(.vertical, CYDS.Space.x3)
            }
        }
        .background(CYDS.Tone.card)
    }

    private func channelSidebarRow(_ channel: ChannelDiscordItemProjection) -> some View {
        let isSelected = channel.id == selectedChannelID
        let isUnread = (channel.unreadCount ?? 0) > 0 && !channel.isMuted
        let badgeText = channel.mentionBadgeText ?? channel.unreadBadgeText
        return Button {
            withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
                selectChannel(channel.id)
            }
        } label: {
            HStack(spacing: CYDS.Space.x2) {
                if channel.isReadOnlyAnnouncement {
                    Image(systemName: "megaphone.fill")
                        .cyText(.meta)
                        .foregroundStyle(isSelected || isUnread ? CYDS.Tone.text : CYDS.Tone.text3)
                        .frame(width: 20, alignment: .center)
                        .accessibilityHidden(true)
                } else {
                    Text(verbatim: "#")
                        .cyText(.cardTitle)
                        .foregroundStyle(isSelected || isUnread ? CYDS.Tone.text : CYDS.Tone.text3)
                        .frame(width: 20, alignment: .center)
                        .accessibilityHidden(true)
                }

                Text(channel.name)
                    .cyText(isUnread || isSelected ? .bodyMedium : .bodyCompact)
                    .foregroundStyle(isUnread || isSelected ? CYDS.Tone.text : CYDS.Tone.text2)
                    .cyWrapText()

                Spacer(minLength: 4)

                if let badgeText {
                    Text(verbatim: badgeText)
                        .cyText(.caption)
                        .monospacedDigit()
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, 2)
                        .background(CYDS.Tone.danger, in: Capsule())
                } else if channel.isMuted {
                    Image(systemName: "bell.slash")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .accessibilityLabel(Text("messaging.muted"))
                        .accessibilityIdentifier("club.channel.muteButton")
                }
            }
            .padding(.horizontal, CYDS.Space.x3)
            .padding(.vertical, CYDS.Space.x2)
            .frame(minHeight: CYDS.Size.touch)
            .background(
                isSelected ? CYDS.Tone.raised : Color.clear,
                in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
        .sensoryFeedback(.selection, trigger: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue(Text(verbatim: channelSpokenValue(channel)))
    }

    /// a11y-dt r3 run 41: VoiceOver read the badge as a bare "2" / "@2" ("at 2"); speak what the count means.
    private func mentionSpoken(_ count: Int) -> String {
        appLocalized("club.channel.mentions \(count)", locale: locale)
    }

    private func channelSpokenValue(_ channel: ChannelDiscordItemProjection) -> String {
        if channel.mentionBadgeText != nil {
            return mentionSpoken(channel.mentionCount)
        }
        if channel.unreadBadgeText != nil {
            let unread = channel.unreadCount ?? 0
            return appLocalized("club.channel.unread \(unread)", locale: locale)
        }
        if channel.isMuted {
            return appLocalized("club.channel.muted", locale: locale)
        }
        return ""
    }

    // MARK: - Transcript + Paging Up + New-Message Jump + Composer

    private var channelTranscriptColumn: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottom) {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: CYSpacing.xl) {
                            if viewportState.hasMoreOlderPages {
                                CYLoadMoreRow("messaging.earlier") {
                                    viewportState.prependOlderPage([], hasMore: false, currentTopVisibleMessageID: viewportState.oldestCursorID)
                                }
                            }

                            if burstGroups.isEmpty {
                                // MP im/chat wxml:43 — cy-empty title 还没有消息, no subtitle.
                                CYEmptyState("messaging.history.empty")
                                    .frame(maxWidth: .infinity, minHeight: 200)
                            }

                            ForEach(burstGroups) { group in
                                ChannelBurstGroupCard(
                                    group: group,
                                    viewerMemberID: viewerMemberID,
                                    policy: safetyPolicy,
                                    reactionCountsByMessageID: reactionCountsByMessageID,
                                    viewerReactedKeys: viewerReactedKeys,
                                    activeReactionPickerMessageID: activeReactionPickerMessageID,
                                    onToggleReactionPicker: { messageID in
                                        withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
                                            activeReactionPickerMessageID = activeReactionPickerMessageID == messageID ? nil : messageID
                                        }
                                    },
                                    onToggleReaction: { emoji, messageID in
                                        toggleReaction(emoji, for: messageID)
                                    },
                                    onReply: { target in
                                        activeReplyTarget = target
                                    },
                                    onRetrySend: { clientMessageID in
                                        retryFailedMessage(clientMessageID: clientMessageID)
                                    },
                                    onReportMessage: { msg in
                                        pendingMessageReport = msg
                                    },
                                    onDeleteMessage: { msg in
                                        pendingMessageDelete = msg
                                    }
                                )
                            }
                        }
                        .padding(CYSpacing.lg)
                    }
                    .onChange(of: viewportState.pendingNewMessageCount) { _, _ in
                        if viewportState.isNearBottom, let lastID = burstGroups.last?.items.last?.id {
                            withAnimation(reduceMotion ? nil : CYMotion.smooth) {
                                proxy.scrollTo(lastID, anchor: .bottom)
                            }
                        }
                    }
                }

                if viewportState.showNewMessageJumpBanner {
                    Button {
                        _ = viewportState.jumpToBottomClearingNewMessages()
                    } label: {
                        Label(
                            appLocalized("club.channel.newMessages.jump \(viewportState.pendingNewMessageCount)", locale: locale),
                            systemImage: "arrow.down.circle.fill"
                        )
                        .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.cy(.primary))
                    .frame(minHeight: 44)
                    .padding(.bottom, 10)
                }
            }

            Divider()
            channelComposerBar
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CYDS.Tone.bg)
        }
        .background(CYDS.Tone.bg)
        .modifier(messageModerationPrompts)
    }

    private var messageModerationPrompts: ChannelMessageModerationPrompts {
        ChannelMessageModerationPrompts(
            pendingReport: $pendingMessageReport,
            pendingDelete: $pendingMessageDelete,
            viewerMemberID: viewerMemberID,
            onReport: { msg, reason in submitMessageReport(msg, reason: reason) },
            onDelete: { msg in submitMessageDelete(msg) }
        )
    }

    private func submitMessageReport(_ msg: MessagingMessage, reason: String) {
        let channelID = Int(selectedChannelID)
        Task {
            _ = await moderationCoordinator.reportMessage(
                message: msg,
                reason: reason,
                activeChannelID: channelID,
                locale: locale
            )
        }
    }

    private func submitMessageDelete(_ msg: MessagingMessage) {
        let channelID = Int(selectedChannelID)
        Task {
            _ = await moderationCoordinator.deleteMessage(
                channelID: channelID,
                message: msg,
                locale: locale
            )
        }
    }

    private var channelComposerBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let replyTarget = activeReplyTarget {
                HStack(spacing: 6) {
                    Image(systemName: "arrowshape.turn.up.left.fill")
                        .accessibilityHidden(true).font(.caption)
                        .foregroundStyle(.tint)
                    Text(replyLine(replyTarget))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(composerTypeSize.isAccessibilitySize ? 4 : 2)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button {
                        activeReplyTarget = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.cyPressable)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                    .accessibilityLabel(appLocalized("club.channel.reply.cancel", locale: locale))
                }
                .accessibilityElement(children: .contain)
                .padding(.horizontal, 12)
                .padding(.top, 6)
            }

            if isReadOnlyForViewer {
                HStack(spacing: 6) {
                    Image(systemName: "megaphone")
                        .accessibilityHidden(true).foregroundStyle(.secondary)
                    Text(appLocalized("club.channel.announcement.notice", locale: locale))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .accessibilityElement(children: .combine)
            } else {
                let isEmptyDraft = composerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                HStack(alignment: .bottom, spacing: CYDS.Space.x2) {
                    Button {
                        showPlusSheet = true
                    } label: {
                        Image(systemName: "plus")
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text2)
                            .frame(width: 38, height: 38)
                            .background(CYDS.Tone.raised, in: Circle())
                            .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.cyPressable)
                    .accessibilityLabel(Text(verbatim: appLocalized("club.channel.composer.attach", locale: locale)))
                    .accessibilityIdentifier("im.composer.plus")
                    .cyOptionDialog(
                        appLocalized("message.send.button", locale: locale),
                        isPresented: $showPlusSheet,
                        items: plusSheetItems,
                        onSelect: openPlusItem
                    )

                    TextField("message.send.placeholder", text: $composerText, axis: .vertical)
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(composerTypeSize.isAccessibilitySize ? 1...3 : 1...5)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, CYDS.Space.x4)
                        .padding(.vertical, 10)
                        .background(
                            CYDS.Tone.raised,
                            in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
                                .stroke(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
                        )

                    Button {
                        sendOptimisticChannelMessage()
                    } label: {
                        Image(systemName: "arrow.up")
                            .cyText(.label)
                            .foregroundStyle(isEmptyDraft ? CYDS.Tone.text3 : CYDS.Tone.onAccent)
                            .frame(width: 38, height: 38)
                            .background(isEmptyDraft ? CYDS.Tone.raised : CYDS.Tone.accent, in: Circle())
                            .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(.impact(weight: .light), trigger: sendStateMachine.recordsByClientID.count)
                    .accessibilityLabel(appLocalized("club.channel.send", locale: locale))
                    .disabled(isEmptyDraft)
                }
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.vertical, CYDS.Space.x2)
            }
        }
    }

    // MARK: - Actions

    private func toggleReaction(_ emoji: String, for messageID: String) {
        let key = "\(messageID)|\(emoji)"
        var counts = reactionCountsByMessageID[messageID] ?? [:]
        withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
            if viewerReactedKeys.contains(key) {
                viewerReactedKeys.remove(key)
                let next = max(0, (counts[emoji] ?? 1) - 1)
                if next == 0 {
                    counts.removeValue(forKey: emoji)
                } else {
                    counts[emoji] = next
                }
            } else {
                viewerReactedKeys.insert(key)
                counts[emoji] = (counts[emoji] ?? 0) + 1
            }
            if counts.isEmpty {
                reactionCountsByMessageID.removeValue(forKey: messageID)
            } else {
                reactionCountsByMessageID[messageID] = counts
            }
            activeReactionPickerMessageID = nil
        }
    }

    private func selectChannel(_ channelID: Int64) {
        showChannelList = false
        activeReplyTarget = nil
        activeReactionPickerMessageID = nil
        composerText = ""
        messagesByChannelID[selectedChannelID] = viewportState.messages
        selectedChannelID = channelID
        unreadByChannelID[channelID] = 0
        mentionByChannelID[channelID] = 0
        let nextMessages = messagesByChannelID[channelID] ?? []
        viewportState = ChannelTranscriptViewportState(initialMessages: nextMessages, hasMoreOlderPages: true)
        sendStateMachine = ChannelSendStateMachine(conversationID: Int(channelID))
        refreshDirectoryProjection()
    }

    private func markOpenChannelRead() {
        guard (unreadByChannelID[selectedChannelID] ?? -1) != 0 || (mentionByChannelID[selectedChannelID] ?? -1) != 0 else { return }
        unreadByChannelID[selectedChannelID] = 0
        mentionByChannelID[selectedChannelID] = 0
        refreshDirectoryProjection()
    }

    private func refreshDirectoryProjection() {
        directoryProjection = ChannelCategoryDirectoryProjection(
            listing: rawListing,
            mentionCountsByChannelID: mentionByChannelID,
            mutedOverrideByChannelID: mutedByChannelID,
            unreadOverrideByChannelID: unreadByChannelID,
            locale: locale
        )
    }

    private func sendOptimisticChannelMessage() {
        let trimmed = composerText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let replyID = activeReplyTarget?.id
        let body: String
        if let reply = activeReplyTarget {
            body = "> #\(reply.id) \(trimmed)"
        } else {
            body = trimmed
        }
        let channelID = Int(selectedChannelID)
        // One stable 32-hex idempotency id per draft; retries reuse it (see CoreClubChannelSafetyService.sendChannelMessage).
        let clientID = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        _ = sendStateMachine.enqueueOptimistic(
            clientMessageID: clientID,
            senderID: viewerMemberID,
            content: body,
            replyToMessageID: replyID
        )
        _ = sendStateMachine.markSending(clientMessageID: clientID)
        composerText = ""
        activeReplyTarget = nil

        Task {
            await dispatchOutboundMessage(
                channelID: channelID,
                clientMessageID: clientID,
                content: body,
                replyToMessageID: replyID
            )
        }
    }

    private func sendRouteShareChannelMessage(_ topic: TopicSummary) {
        let body = appLocalized("club.channel.routeShare.body \(topic.name) \(String(topic.id))", locale: locale)
        let channelID = Int(selectedChannelID)
        let clientID = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        _ = sendStateMachine.enqueueOptimistic(
            clientMessageID: clientID,
            senderID: viewerMemberID,
            content: body,
            replyToMessageID: nil
        )
        _ = sendStateMachine.markSending(clientMessageID: clientID)
        Task {
            await dispatchOutboundMessage(
                channelID: channelID,
                clientMessageID: clientID,
                content: body,
                replyToMessageID: nil
            )
        }
    }

    private func retryFailedMessage(clientMessageID: String) {
        guard let existing = sendStateMachine.recordsByClientID[clientMessageID] else { return }
        guard sendStateMachine.beginRetryWithReceiptCheck(clientMessageID: clientMessageID) else { return }
        _ = sendStateMachine.resolveRetryAfterReceiptCheck(
            clientMessageID: clientMessageID,
            receiptResult: .notFound
        )
        let channelID = Int(selectedChannelID)
        Task {
            await dispatchOutboundMessage(
                channelID: channelID,
                clientMessageID: clientMessageID,
                content: existing.content,
                replyToMessageID: existing.replyToMessageID
            )
        }
    }

    private func dispatchOutboundMessage(
        channelID: Int,
        clientMessageID: String,
        content: String,
        replyToMessageID: Int?
    ) async {
        guard let safetyService else {
            _ = sendStateMachine.markFailed(
                clientMessageID: clientMessageID,
                reason: appLocalized("club.channel.send.unavailable", locale: locale)
            )
            return
        }
        do {
            let serverID = try await safetyService.sendChannelMessage(
                clubID: club.id,
                channelID: channelID,
                clientMessageID: clientMessageID,
                content: content,
                replyToMessageID: replyToMessageID
            )
            let serverMessage = ChannelTranscriptMessage.make(
                id: max(serverID, 1),
                conversationID: max(channelID, 1),
                senderID: viewerMemberID,
                type: 1,
                content: content,
                clientMessageID: clientMessageID
            ).wireMessage
            _ = sendStateMachine.markSent(clientMessageID: clientMessageID, serverMessage: serverMessage)
        } catch {
            _ = sendStateMachine.markFailed(
                clientMessageID: clientMessageID,
                reason: appLocalized("club.channel.send.failedRetry", locale: locale)
            )
        }
    }
}

// MARK: - Author/Time Burst Card

private struct ChannelBurstGroupCard: View {
    private static let quickReactionEmojis = ["🔥", "👍", "❤️", "🎉"]

    let group: ChannelMessageBurstGroup
    let viewerMemberID: Int
    let policy: ChannelSafetyModerationPolicy
    let reactionCountsByMessageID: [String: [String: Int]]
    let viewerReactedKeys: Set<String>
    let activeReactionPickerMessageID: String?
    let onToggleReactionPicker: (String) -> Void
    let onToggleReaction: (String, String) -> Void
    let onReply: (MessagingMessage) -> Void
    let onRetrySend: (String) -> Void
    let onReportMessage: (MessagingMessage) -> Void
    let onDeleteMessage: (MessagingMessage) -> Void
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize

    /// a11y-dt r3: header / reply / attachment / send-state lines stack at AX sizes instead of squeezing side by side.
    private var lineLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 6))
    }

    /// Official / owner badges get the info tint. Badges can be built in either UI language, so both catalog values match.
    private static func isOfficialBadge(_ badge: String, locale: Locale) -> Bool {
        let keys: [String.LocalizationValue] = ["club.channel.badge.official", "club.channel.badge.owner"]
        let locales = [locale, Locale(identifier: "zh-Hans"), Locale(identifier: "en")]
        return keys.contains { key in locales.contains { badge.contains(appLocalized(key, locale: $0)) } }
    }

    private var effectiveRoleBadge: String? {
        if let badge = group.senderRoleBadge, !badge.isEmpty {
            return badge
        }
        return group.isSystemGroup ? appLocalized("club.channel.badge.official", locale: locale) : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            if let dividerText = group.precedingDividerText {
                HStack(spacing: CYDS.Space.x2) {
                    VStack { Divider() }
                    Text(dividerText)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                    VStack { Divider() }
                }
                // a11y-dt r3 run 77: the date divider is a heading, so the VoiceOver headings rotor jumps by day.
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                .padding(.vertical, CYDS.Space.x1)
            }

            HStack(alignment: .top, spacing: CYDS.Space.x3) {
                avatarView
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    authorHeader

                    ForEach(group.items) { item in
                        messageItemView(item)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private var avatarView: some View {
        if group.isSystemGroup {
            Circle()
                .fill(CYDS.Tone.warning.opacity(0.18))
                .frame(width: 38, height: 38)
                .overlay(
                    Text(String(group.senderName.prefix(1)))
                        .cyText(.label)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(CYDS.Tone.warning)
                )
                .accessibilityHidden(true)
        } else {
            // MP im/chat `cy-avatar src="{{item.senderAvatar || '/images/d_profile.png'}}"`: the sender's
            // photo or the one default face, never a letter monogram.
            ClubMPAvatar(url: QuestifyCardArtwork.safeURL(group.senderAvatar), name: group.senderName, size: .md)
                .frame(width: 38, height: 38)
                .clipShape(Circle())
                .accessibilityHidden(true)
        }
    }

    private var authorHeader: some View {
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
            lineLayout {
                Text(group.senderName)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let badge = effectiveRoleBadge {
                    let isOfficial = group.isSystemGroup || Self.isOfficialBadge(badge, locale: locale)
                    Text(verbatim: badge)
                        .cyText(.caption)
                        .foregroundStyle(isOfficial ? CYDS.Tone.info : CYDS.Tone.text2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            isOfficial ? CYDS.Tone.info.opacity(0.16) : CYDS.Tone.raised,
                            in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous)
                        )
                }
            }
            Spacer(minLength: CYDS.Space.x1)
            // Discord: every author header shows its compact timestamp on the right; the day lives in the divider.
            Text(group.headerTimestampText)
                .cyText(.caption)
                .monospacedDigit()
                .foregroundStyle(CYDS.Tone.text3)
                .fixedSize()
        }
        // a11y-dt r3: author, role and time read as one header element before the messages.
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private func messageItemView(_ item: ChannelBurstMessageItem) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            if let reply = item.replyReference {
                lineLayout {
                    Image(systemName: "arrowshape.turn.up.left")
                        .accessibilityHidden(true)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                    Text(verbatim: "\(reply.replyAuthorName): \(reply.replyPreviewText)")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if reply.threadReplyCount > 1 {
                        Text(appLocalized("club.channel.thread.replies \(reply.threadReplyCount)", locale: locale))
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.info)
                    }
                }
            }

            Text(item.displayBody)
                .cyText(.body)
                .foregroundStyle(item.message.isPayloadVisible ? CYDS.Tone.text : CYDS.Tone.text3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(Array(item.attachments.enumerated()), id: \.offset) { _, attachment in
                lineLayout {
                    Image(systemName: attachment.kind == .image ? "photo" : "link")
                        .accessibilityHidden(true)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                    Text(attachment.title)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text)
                        .cyWrapText()
                    if let sub = attachment.subtitle, !sub.isEmpty {
                        Text(sub)
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if let sendState = item.transcriptMessage.sendState {
                sendStateView(sendState, clientMessageID: item.transcriptMessage.clientMessageID)
            }

            reactionBar(for: item.id)
        }
        .id(item.id)
        .contentShape(Rectangle())
        .onTapGesture {
            onToggleReactionPicker(item.id)
        }
        // a11y-dt r3: Reply is reachable from the VoiceOver actions rotor, not only the long-press menu.
        .accessibilityAction(named: Text(verbatim: appLocalized("club.channel.reply", locale: locale))) {
            onReply(item.message)
        }
        .contextMenu {
            ForEach(Self.quickReactionEmojis, id: \.self) { emoji in
                Button {
                    onToggleReaction(emoji, item.id)
                } label: {
                    Text(verbatim: "\(emoji) \(appLocalized("club.channel.react", locale: locale))")
                }
            }

            Divider()

            Button {
                onReply(item.message)
            } label: {
                Label(appLocalized("club.channel.reply.thread", locale: locale), systemImage: "arrowshape.turn.up.left")
            }

            let senderID = item.message.senderID ?? 0
            if senderID != viewerMemberID && senderID > 0 {
                Button(role: .destructive) {
                    onReportMessage(item.message)
                } label: {
                    Label("im.chat.more.report", systemImage: "exclamationmark.bubble")
                }
                .accessibilityIdentifier("club.channel.message.report")
            }

            if senderID == viewerMemberID || policy.canModerateMessages {
                Button(role: .destructive) {
                    onDeleteMessage(item.message)
                } label: {
                    Label(senderID == viewerMemberID ? appLocalized("club.channel.message.recall", locale: locale) : appLocalized("club.channel.message.adminDelete", locale: locale), systemImage: "trash")
                }
            }
        }
    }

    @ViewBuilder
    private func sendStateView(_ sendState: String, clientMessageID: String?) -> some View {
        lineLayout {
            switch sendState {
            case ChannelOutboundSendPhase.pending.rawValue,
                 ChannelOutboundSendPhase.sending.rawValue,
                 ChannelOutboundSendPhase.verifyingReceipt.rawValue:
                ProgressView()
                    .controlSize(.mini)
                Text(sendState == ChannelOutboundSendPhase.verifyingReceipt.rawValue ? appLocalized("club.channel.send.verifying", locale: locale) : appLocalized("club.channel.send.sending", locale: locale))
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
            case ChannelOutboundSendPhase.failed.rawValue:
                Image(systemName: "exclamationmark.circle.fill")
                    .accessibilityHidden(true)
                    .foregroundStyle(CYDS.Tone.danger)
                    .cyText(.caption)
                Text(appLocalized("club.channel.send.failed", locale: locale))
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.danger)
                if let cid = clientMessageID {
                    Button(appLocalized("club.channel.send.retryChecked", locale: locale)) {
                        onRetrySend(cid)
                    }
                    .cyText(.caption)
                    .buttonStyle(.cyPressable)
                    .frame(minHeight: CYSpacing.minTouchTarget)
                    .contentShape(Rectangle())
                }
            default:
                EmptyView()
            }
        }
    }

    @ViewBuilder
    private func reactionBar(for messageID: String) -> some View {
        let counts = reactionCountsByMessageID[messageID] ?? [:]
        let activeEmojis = Self.quickReactionEmojis.filter { (counts[$0] ?? 0) > 0 }
        let showPicker = activeReactionPickerMessageID == messageID

        if !activeEmojis.isEmpty || showPicker {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                if !activeEmojis.isEmpty {
                    HStack(spacing: CYDS.Space.x1) {
                        ForEach(activeEmojis, id: \.self) { emoji in
                            let count = counts[emoji] ?? 0
                            let reacted = viewerReactedKeys.contains("\(messageID)|\(emoji)")
                            Button {
                                onToggleReaction(emoji, messageID)
                            } label: {
                                HStack(spacing: CYDS.Space.x1) {
                                    Text(verbatim: emoji)
                                        .cyText(.caption)
                                    Text(verbatim: "\(count)")
                                        .cyText(.caption)
                                        .monospacedDigit()
                                        .foregroundStyle(reacted ? CYDS.Tone.text : CYDS.Tone.text2)
                                }
                                .padding(.horizontal, CYDS.Space.x2)
                                .padding(.vertical, CYDS.Space.x1)
                                .background(
                                    reacted ? CYDS.Tone.fieldFocused : CYDS.Tone.raised,
                                    in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous)
                                        .stroke(reacted ? CYDS.Tone.accent.opacity(0.45) : CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
                                )
                            }
                            .buttonStyle(.cyPressable)
                            .sensoryFeedback(.selection, trigger: reacted)
                        }
                    }
                    .padding(.top, 2)
                }

                if showPicker {
                    HStack(spacing: CYDS.Space.x1) {
                        ForEach(Self.quickReactionEmojis, id: \.self) { emoji in
                            let reacted = viewerReactedKeys.contains("\(messageID)|\(emoji)")
                            Button {
                                onToggleReaction(emoji, messageID)
                            } label: {
                                Text(verbatim: emoji)
                                    .cyText(.bodyCompact)
                                    .padding(.horizontal, CYDS.Space.x2)
                                    .padding(.vertical, CYDS.Space.x1)
                                    .background(
                                        reacted ? CYDS.Tone.fieldFocused : CYDS.Tone.raised,
                                        in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous)
                                    )
                            }
                            .buttonStyle(.cyPressable)
                            .sensoryFeedback(.selection, trigger: reacted)
                        }
                    }
                    .padding(.top, 2)
                }
            }
        }
    }
}

// MARK: - Member List with Roles & Safety/Moderation Sheet

public struct ClubChannelMemberRosterSheet: View {
    public let clubName: String
    public let sections: [ChannelMemberRoleSection]
    public let activeChannelID: Int
    @ObservedObject public var coordinator: ClubChannelModerationCoordinator
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var pendingRemoval: ChannelMemberRoleItem?
    @State private var pendingBan: ChannelMemberRoleItem?
    @State private var banReason = ""
    @State private var pendingUnban: ChannelModerationBanRecord?
    @State private var unbanNote = ""

    /// a11y-dt r3: name + role tag (and the ban row's Unban button) stack at AX sizes.
    private var tagLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 6))
    }

    private var banRowLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm)) : AnyLayout(HStackLayout())
    }

    public init(
        clubName: String,
        sections: [ChannelMemberRoleSection],
        activeChannelID: Int,
        coordinator: ClubChannelModerationCoordinator
    ) {
        self.clubName = clubName
        self.sections = sections
        self.activeChannelID = activeChannelID
        self.coordinator = coordinator
    }

    public var body: some View {
        let policy = coordinator.policy
        NavigationStack {
                List {
                    if let banner = coordinator.feedbackBanner {
                        Section {
                            Label {
                                Text(banner.message)
                            } icon: {
                                Image(systemName: banner.isError ? "exclamationmark.triangle.fill" : "checkmark.shield.fill")
                                    .foregroundStyle(banner.isError ? CYColor.dangerText : CYColor.successText)
                            }
                            if banner.canRetry {
                                Button(appLocalized("action.retry", locale: locale)) {
                                    Task {
                                        _ = await coordinator.retryLastFailedAction(locale: locale)
                                    }
                                }
                                .accessibilityIdentifier("club.channel.roster.retryButton")
                            }
                            Button(appLocalized("action.close", locale: locale)) {
                                coordinator.clearBanner()
                            }
                        }
                    }

                    ForEach(sections) { section in
                        Section(section.title) {
                            ForEach(section.members) { member in
                                HStack(spacing: 10) {
                                    ClubMPAvatar(url: QuestifyCardArtwork.safeURL(member.avatar), name: member.nickname, size: .sm)
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 2) {
                                        tagLayout {
                                            Text(member.nickname)
                                            Text(member.badgeLabel)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                            if coordinator.blockedSenderIDs.contains(member.memberID) {
                                                Text(appLocalized("club.channel.blocked", locale: locale))
                                                    .font(.caption)
                                                    .foregroundStyle(CYColor.dangerText)
                                            }
                                        }
                                        if let expires = member.expiresText, !expires.isEmpty {
                                            Text(appLocalized("club.channel.role.validUntil \(expires)", locale: locale))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                }
                                // a11y-dt r3: one VoiceOver element per member; swipe actions stay as custom actions.
                                .accessibilityElement(children: .combine)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    if member.memberID != policy.viewerMemberID {
                                        Button(appLocalized("club.channel.report", locale: locale)) {
                                            Task {
                                                _ = await coordinator.reportUser(
                                                    targetMemberID: member.memberID,
                                                    nickname: member.nickname,
                                                    reasonCode: "HARASSMENT",
                                                    detail: "Channel member report",
                                                    activeChannelID: activeChannelID,
                                                    locale: locale
                                                )
                                            }
                                        }
                                        // a11y-dt r3: white swipe label on yellow was ~1.5:1; indigo is ~6:1 (light) / ~5:1 (dark).
                                        .tint(.indigo)
                                        .accessibilityLabel(Text(verbatim: appLocalized("club.channel.report", locale: locale)))
                                        .accessibilityIdentifier("club.channel.roster.report")

                                        if policy.canRemoveOrBanMembers {
                                            // mp-club r3 pass 117 (MP governance banMember modal / club detail remove): confirm first.
                                            Button(appLocalized("club.channel.remove", locale: locale), role: .destructive) {
                                                pendingRemoval = member
                                            }

                                            Button(appLocalized("club.channel.ban", locale: locale), role: .destructive) {
                                                banReason = ""
                                                pendingBan = member
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    if policy.canRemoveOrBanMembers && !coordinator.activeBans.isEmpty {
                        Section(appLocalized("club.channel.bans.section", locale: locale)) {
                            ForEach(coordinator.activeBans) { ban in
                                banRowLayout {
                                    VStack(alignment: .leading, spacing: 2) {
                                        tagLayout {
                                            Text(ban.nickname)
                                            Text(ban.platformOnly ? appLocalized("club.channel.ban.platform", locale: locale) : appLocalized("club.channel.ban.club", locale: locale))
                                                .font(.caption)
                                                .foregroundStyle(CYColor.dangerText)
                                        }
                                        Text(verbatim: ChannelBanReasonCopy.line(code: ban.reasonCode, text: ban.reasonText, locale: locale))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    .accessibilityElement(children: .combine)
                                    Spacer(minLength: 0)
                                    Button(appLocalized("club.channel.unban", locale: locale)) {
                                        unbanNote = ""
                                        pendingUnban = ban
                                    }
                                    .buttonStyle(.cy(.secondary))
                                    .disabled(ban.platformOnly)
                                }
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .background(CYDS.Tone.bg)
            .navigationTitle(appLocalized("club.channel.roster.title \(clubName)", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(appLocalized("action.done", locale: locale)) { dismiss() }
                }
            }
            .modifier(
                ChannelRosterModerationPrompts(
                    pendingRemoval: $pendingRemoval,
                    pendingBan: $pendingBan,
                    banReason: $banReason,
                    pendingUnban: $pendingUnban,
                    unbanNote: $unbanNote,
                    activeChannelID: activeChannelID,
                    coordinator: coordinator
                )
            )
        }
        .themeDomain(.player)
    }
}

/// mp-club r3 pass 117: the roster's remove / ban / unban each ask first, as the MP does
/// (`pages/club/governance` banMember: consequence + required reason, 确认封禁; unbanMember: optional 复核说明).
/// Before this, one swipe removed or banned a member at once with a canned reason.
private struct ChannelRosterModerationPrompts: ViewModifier {
    @Binding var pendingRemoval: ChannelMemberRoleItem?
    @Binding var pendingBan: ChannelMemberRoleItem?
    @Binding var banReason: String
    @Binding var pendingUnban: ChannelModerationBanRecord?
    @Binding var unbanNote: String
    let activeChannelID: Int
    @ObservedObject var coordinator: ClubChannelModerationCoordinator
    @Environment(\.locale) private var locale

    private var removalName: String { pendingRemoval?.nickname ?? "" }
    private var banName: String { pendingBan?.nickname ?? "" }
    private var unbanName: String { pendingUnban?.nickname ?? "" }

    private var trimmedBanReason: String { banReason.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func flag(_ item: Binding<ChannelMemberRoleItem?>) -> Binding<Bool> {
        Binding(get: { item.wrappedValue != nil }, set: { shown in if !shown { item.wrappedValue = nil } })
    }

    private var unbanShown: Binding<Bool> {
        Binding(get: { pendingUnban != nil }, set: { shown in if !shown { pendingUnban = nil } })
    }

    func body(content: Content) -> some View {
        content
            .cyDialogSheet(
                Text(verbatim: appLocalized("club.channel.remove.confirm \(removalName)", locale: locale)),
                isPresented: flag($pendingRemoval)
            ) {
                Button(appLocalized("action.cancel", locale: locale), role: .cancel) { pendingRemoval = nil }
                Button(appLocalized("club.channel.remove.action", locale: locale), role: .destructive) { confirmRemoval() }
            } message: {
                Text(verbatim: appLocalized("club.channel.remove.message", locale: locale))
            }
            .cyDialogSheet(
                Text(verbatim: appLocalized("club.channel.ban.confirm \(banName)", locale: locale)),
                isPresented: flag($pendingBan)
            ) {
                TextField(appLocalized("club.channel.ban.reason", locale: locale), text: $banReason)
                Button(appLocalized("action.cancel", locale: locale), role: .cancel) { pendingBan = nil }
                Button(appLocalized("club.channel.ban.action", locale: locale), role: .destructive) { confirmBan() }
                    .disabled(trimmedBanReason.isEmpty)
            } message: {
                Text(verbatim: appLocalized("club.channel.ban.message", locale: locale))
            }
            .cyDialogSheet(
                Text(verbatim: appLocalized("club.channel.unban.confirm \(unbanName)", locale: locale)),
                isPresented: unbanShown
            ) {
                TextField(appLocalized("club.channel.unban.note", locale: locale), text: $unbanNote)
                Button(appLocalized("action.cancel", locale: locale), role: .cancel) { pendingUnban = nil }
                Button(appLocalized("club.channel.unban", locale: locale)) { confirmUnban() }
            }
    }

    private func confirmRemoval() {
        guard let member = pendingRemoval else { return }
        pendingRemoval = nil
        let channel = activeChannelID
        let viewLocale = locale
        Task {
            _ = await coordinator.removeMember(target: member, activeChannelID: channel, locale: viewLocale)
        }
    }

    private func confirmBan() {
        guard let member = pendingBan else { return }
        let reason = trimmedBanReason
        guard !reason.isEmpty else { return }
        pendingBan = nil
        let channel = activeChannelID
        let viewLocale = locale
        Task {
            _ = await coordinator.banMember(
                target: member,
                reasonCode: "HARASSMENT",
                reasonText: reason,
                activeChannelID: channel,
                locale: viewLocale
            )
        }
    }

    private func confirmUnban() {
        guard let ban = pendingUnban else { return }
        let note = unbanNote.trimmingCharacters(in: .whitespacesAndNewlines)
        pendingUnban = nil
        let channel = activeChannelID
        let viewLocale = locale
        Task {
            _ = await coordinator.unbanMember(banRow: ban, reason: note, activeChannelID: channel, locale: viewLocale)
        }
    }
}

// MARK: - Club Detail Host Entry (`ClubChannelMessagingHostView`)

/// Loads club member roster and real channel directory via `ClubReading` and injected `ClubChannelSafetyServing`,
/// with loading, empty, and error-with-retry states built on `App/DesignSystem`.
@MainActor
public struct ClubChannelMessagingHostView<Reader: ClubReading>: View {
    public let club: ClubRecord
    public let reader: Reader
    public let manageGrant: ClubDetailManageGrant?
    public let safetyService: (any ClubChannelSafetyServing)?
    public let rulesStore: any ChannelRulesAcceptanceStoring
    public let blockedUsersStore: any ChannelBlockedUsersStoring
    public var onSignIn: (() -> Void)?
    public var messageSearchDestination: ((Int64) -> AnyView)?
    public var pinnedMessagesDestination: ((Int64) -> AnyView)?
    public var progressBoardDestination: ((Int64) -> AnyView)?

    private struct LoadedContext {
        let workspace: ClubChannelWorkspacePayload
        let roster: [ChannelMemberRoleItem]
        let viewerMemberID: Int
        let viewerTier: ChannelMemberRoleTier
        let capabilities: ChannelModerationCapabilities
    }

    @State private var phase: CYPhase<LoadedContext, String> = .loading
    @State private var reloadRevision: UInt64 = 0
    @Environment(\.locale) private var locale

    public init(
        club: ClubRecord,
        reader: Reader,
        manageGrant: ClubDetailManageGrant? = nil,
        safetyService: (any ClubChannelSafetyServing)? = nil,
        rulesStore: any ChannelRulesAcceptanceStoring = UserDefaultsChannelRulesAcceptanceStore(),
        blockedUsersStore: any ChannelBlockedUsersStoring = UserDefaultsChannelBlockedUsersStore(),
        onSignIn: (() -> Void)? = nil,
        messageSearchDestination: ((Int64) -> AnyView)? = nil,
        pinnedMessagesDestination: ((Int64) -> AnyView)? = nil,
        progressBoardDestination: ((Int64) -> AnyView)? = nil
    ) {
        self.club = club
        self.reader = reader
        self.manageGrant = manageGrant
        self.safetyService = safetyService
        self.rulesStore = rulesStore
        self.blockedUsersStore = blockedUsersStore
        self.onSignIn = onSignIn
        self.messageSearchDestination = messageSearchDestination
        self.pinnedMessagesDestination = pinnedMessagesDestination
        self.progressBoardDestination = progressBoardDestination
    }

    public var body: some View {
        Group {
            switch phase {
            case .idle, .loading, .empty:
                CYSkeleton(variant: .detail, label: "clubChannels.loading")
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .accessibilityIdentifier("club.channels.loading")

            case let .failed(message, _):
                let titleText = appLocalized("club.channel.load.failed", locale: locale)
                let retryText = appLocalized("action.retry", locale: locale)
                CYEmptyState(
                    systemImage: "exclamationmark.triangle",
                    LocalizedStringKey(stringLiteral: titleText),
                    detailVerbatim: message,
                    messageIdentifier: "club.channels.error",
                    actionTitle: LocalizedStringKey(stringLiteral: retryText),
                    action: { reloadRevision &+= 1 }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            case let .loaded(context):
                let workspace = context.workspace, roster = context.roster, viewerMemberID = context.viewerMemberID
                let viewerTier = context.viewerTier, capabilities = context.capabilities
                let firstChannelID = workspace.listing.channels.first?.id ?? 1
                ClubChannelMessagingView(
                    club: club,
                    viewerMemberID: viewerMemberID,
                    viewerRoleTier: viewerTier,
                    capabilities: capabilities,
                    listing: workspace.listing,
                    initialMessages: workspace.initialMessagesByChannelID[firstChannelID] ?? [],
                    initialMessagesByChannelID: workspace.initialMessagesByChannelID,
                    memberRoster: roster,
                    activeBans: workspace.activeBans,
                    rulesVersion: workspace.rulesVersion,
                    rulesStore: rulesStore,
                    blockedUsersStore: blockedUsersStore,
                    safetyService: safetyService,
                    messageSearchDestination: messageSearchDestination,
                    pinnedMessagesDestination: pinnedMessagesDestination,
                    progressBoardDestination: progressBoardDestination
                )
                .accessibilityIdentifier("club.channels.ready")
            }
        }
        .background(CYDS.Tone.bg)
        .navigationTitle(appLocalized("club.channel.title \(club.name)", locale: locale))
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .cyPushedChrome()
        .themeDomain(.player)
        .task(id: reloadRevision) {
            await loadChannelContext()
        }
    }

    private func loadChannelContext() async {
        phase = .loading
        let identity = reader.clubIdentity
        guard identity.isSignedIn, (club.isOwner || club.isJoined) else {
            phase = .failed(appLocalized("club.channel.joinRequired", locale: locale), retry: nil)
            return
        }
        let viewerID = max(1, identity.accountID ?? 1)
        let viewerTier: ChannelMemberRoleTier
        let capabilities: ChannelModerationCapabilities
        if club.isOwner {
            viewerTier = .owner
            capabilities = ChannelModerationCapabilities(
                canManageMembers: true,
                canManageBans: true,
                canManageContent: true,
                canManageRoles: true
            )
        } else if club.viewerIsAdmin || manageGrant?.allowsManage == true {
            viewerTier = .operatorAdmin
            capabilities = ChannelModerationCapabilities(
                canManageMembers: true,
                canManageBans: true,
                canManageContent: true,
                canManageRoles: false
            )
        } else {
            viewerTier = .member
            capabilities = ChannelModerationCapabilities()
        }

        var mappedRoster: [ChannelMemberRoleItem] = []
        do {
            let memberDir = try await reader.clubMembers(id: club.id) { [weak reader] in
                reader?.clubIdentity == identity
            }
            guard !Task.isCancelled, reader.clubIdentity == identity else { return }
            mappedRoster = memberDir.members.map { member in
                let tier: ChannelMemberRoleTier
                let code: String
                let badge: String
                if member.isOwner {
                    tier = .owner
                    code = "CLUB_OWNER"
                    badge = appLocalized("club.channel.badge.owner", locale: locale)
                } else if member.isAdmin {
                    tier = .operatorAdmin
                    code = "CLUB_OPERATOR"
                    badge = appLocalized("club.channel.badge.admin", locale: locale)
                } else {
                    tier = .member
                    code = "MEMBER"
                    badge = appLocalized("club.channel.badge.member", locale: locale)
                }
                return ChannelMemberRoleItem(
                    memberID: member.memberId,
                    nickname: member.trimmedNickname ?? appLocalized("club.channel.member.fallback \(String(member.memberId))", locale: locale),
                    avatar: member.avatar ?? "",
                    tier: tier,
                    roleCode: code,
                    badgeLabel: badge
                )
            }
        } catch is CancellationError {
            return
        } catch let failure as ClubReadFailure where failure.isUnauthorized {
            onSignIn?()
            phase = .failed(appLocalized("club.channel.sessionExpired", locale: locale), retry: nil)
            return
        } catch {
            mappedRoster = [
                ChannelMemberRoleItem(
                    memberID: viewerID,
                    nickname: club.isOwner ? (club.leaderName ?? appLocalized("club.channel.badge.owner", locale: locale)) : appLocalized("club.channel.member.fallback \(String(viewerID))", locale: locale),
                    tier: viewerTier,
                    roleCode: viewerTier == .owner ? "CLUB_OWNER" : (viewerTier == .operatorAdmin ? "CLUB_OPERATOR" : "MEMBER"),
                    badgeLabel: viewerTier.sectionTitle(locale: locale)
                )
            ]
        }

        guard let safetyService else {
            phase = .failed(
                ChannelSafetyServiceError.channelDirectoryUnavailable.localizedDescription(locale: locale), retry: nil
            )
            return
        }

        do {
            let workspace = try await safetyService.loadChannelWorkspace(club: club, viewerMemberID: viewerID)
            guard !Task.isCancelled, reader.clubIdentity == identity else { return }
            phase = .loaded(LoadedContext(
                workspace: workspace,
                roster: mappedRoster,
                viewerMemberID: viewerID,
                viewerTier: viewerTier,
                capabilities: capabilities
            ))
        } catch is CancellationError {
            return
        } catch let serviceError as ChannelSafetyServiceError {
            phase = .failed(serviceError.localizedDescription(locale: locale), retry: nil)
        } catch {
            phase = .failed(appLocalized("club.channel.load.failedRetry", locale: locale), retry: nil)
        }
    }
}

/// Confirmations for the channel message menu. Report uses the live wording 举报这条消息.
/// Block and hide stay on the IM history.
struct ChannelMessageModerationPrompts: ViewModifier {
    @Binding var pendingReport: MessagingMessage?
    @Binding var pendingDelete: MessagingMessage?
    let viewerMemberID: Int
    let onReport: (MessagingMessage, String) -> Void
    let onDelete: (MessagingMessage) -> Void

    @Environment(\.locale) private var locale

    private var reportShown: Binding<Bool> {
        Binding(get: { pendingReport != nil }, set: { if !$0 { pendingReport = nil } })
    }

    private var deleteShown: Binding<Bool> {
        Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } })
    }

    private var deleteIsOwn: Bool {
        (pendingDelete?.senderID ?? 0) == viewerMemberID
    }

    func body(content: Content) -> some View {
        content
            .confirmationDialog(
                appLocalized("im.chat.more.report", locale: locale),
                isPresented: reportShown,
                titleVisibility: .visible,
                presenting: pendingReport
            ) { msg in
                Button(appLocalized("club.channel.message.report.spam", locale: locale), role: .destructive) {
                    onReport(msg, appLocalized("club.channel.message.report.spam", locale: locale))
                }
                Button(appLocalized("club.channel.message.report.harassment", locale: locale), role: .destructive) {
                    onReport(msg, appLocalized("club.channel.message.report.harassment", locale: locale))
                }
                Button(appLocalized("club.channel.message.report.illegal", locale: locale), role: .destructive) {
                    onReport(msg, appLocalized("club.channel.message.report.illegal", locale: locale))
                }
                Button("action.cancel", role: .cancel) {}
            } message: { _ in
                Text(verbatim: appLocalized("club.channel.message.report.confirm", locale: locale))
            }
            .cyDialogSheet(
                deleteIsOwn ? appLocalized("club.channel.message.recall.confirm", locale: locale) : appLocalized("club.channel.message.delete.confirm", locale: locale),
                isPresented: deleteShown,
                titleVisibility: .visible,
                presenting: pendingDelete
            ) { msg in
                Button(deleteIsOwn ? appLocalized("club.channel.recall", locale: locale) : appLocalized("club.channel.delete", locale: locale), role: .destructive) {
                    onDelete(msg)
                }
                .accessibilityIdentifier("club.channel.message.deleteConfirm")
                Button("action.cancel", role: .cancel) {}
            } message: { _ in
                Text(verbatim: appLocalized("club.channel.message.delete.message", locale: locale))
            }
    }
}
