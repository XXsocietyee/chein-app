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
    @State private var showRulesSheet: Bool = false
    @State private var showMemberRosterSheet: Bool = false
    @State private var activeChannelTool: ChannelToolbarTool?
    @State private var showRoutePickerSheet: Bool = false
    @State private var showReportChannelDialog: Bool = false
    /// mp-club r3 pass 118: the channel-row 举报该频道 names its own channel (not always the open one).
    @State private var reportChannelTargetID: Int64?
    @State private var reportChannelTargetName: String = ""
    /// mp-club r3 pass 118 (MP `onReportPost` / `onReportComment`: 确认举报？平台将尽快处理。; delete behind a confirm):
    /// message report / block / delete wait for a confirmation instead of acting on the first tap.
    @State private var pendingMessageReport: MessagingMessage?
    @State private var pendingMessageDelete: MessagingMessage?
    @State private var pendingBlockAuthorID: Int?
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

    private func copy(_ zh: String, _ en: String) -> String { ChannelCopy.text(zh, en, locale: locale) }

    private enum ChannelToolbarTool: String, Identifiable {
        case search
        case pins
        case progress

        var id: String { rawValue }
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
                let emptyTitle = copy("暂无频道", "No channels yet")
                let emptyDesc = copy("主理人创建频道后，这里会显示频道列表。", "Channels will appear here once the club owner creates them.")
                ContentUnavailableView(
                    emptyTitle,
                    systemImage: "number",
                    description: Text(verbatim: emptyDesc)
                )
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
        .cyDialogSheet(
            copy("举报频道「#\(reportDialogChannelName)」", "Report channel #\(reportDialogChannelName)"),
            isPresented: $showReportChannelDialog,
            titleVisibility: .visible
        ) {
            Button(appLocalized("club.channel.report.spam", locale: locale), role: .destructive) {
                submitChannelReport(reasonCode: "SPAM_SCAM", detail: "频道内容涉及垃圾广告或诈骗")
            }
            Button(appLocalized("club.channel.report.harassment", locale: locale), role: .destructive) {
                submitChannelReport(reasonCode: "HARASSMENT", detail: "频道内容涉及骚扰或辱骂")
            }
            Button(appLocalized("club.channel.report.illegal", locale: locale), role: .destructive) {
                submitChannelReport(reasonCode: "OBJECT_CONTENT", detail: "频道内容违法或令人反感")
            }
            Button("action.cancel", role: .cancel) {}
        } message: {
            Text(verbatim: copy("平台将尽快处理。", "We'll review it as soon as possible."))
        }
        .onChange(of: showReportChannelDialog) { _, isShown in
            if !isShown { reportChannelTargetID = nil }
        }
        .cySheet(isPresented: $showRulesSheet) {
            NavigationStack {
                List {
                    Section {
                        Text(verbatim: rulesFullText)
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                    }
                    .listRowBackground(CYDS.Tone.card)
                }
                .scrollContentBackground(.hidden)
                .background(CYDS.Tone.bg)
                .navigationTitle(copy("俱乐部频道公约与安全守则", "Club channel rules & safety EULA"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("action.cancel") { showRulesSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(copy("同意", "Accept")) {
                            moderationCoordinator.acceptChannelRules(locale: locale)
                            showRulesSheet = false
                        }
                        .accessibilityLabel(Text(verbatim: copy("我已阅读并同意频道公约", "Accept the channel rules & EULA")))
                        .accessibilityIdentifier("club.channel.rulesGate.accept")
                    }
                }
            }
            .themeDomain(.player)
            .presentationDetents([.medium, .large])
        }
        .cySheet(isPresented: $showMemberRosterSheet) {
            ClubChannelMemberRosterSheet(
                clubName: club.name,
                sections: ChannelMemberRoleRoster.buildSections(from: effectiveMemberRoster, locale: locale),
                activeChannelID: Int(selectedChannelID),
                coordinator: moderationCoordinator
            )
        }
        .cySheet(item: $activeChannelTool) { tool in
            channelToolSheet(for: tool)
                .presentationDetents(tool == .search ? [.large] : [.medium, .large])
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
                Button(copy("重试", "Retry")) {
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
                Text(copy("关闭", "Dismiss"))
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

    private var selectedChannelName: String { selectedChannel?.name ?? "" }

    private var reportDialogChannelName: String {
        reportChannelTargetID == nil ? selectedChannelName : reportChannelTargetName
    }

    /// mp-club r3 pass 27 (sweep ad55acd94, d4-channel-chat): in a read-only announcement channel a member cannot post,
    /// so the rules gate (which only unlocks posting) is not asked twice; the composer says who can post instead.
    private var isReadOnlyForViewer: Bool {
        selectedChannel?.isReadOnlyAnnouncement == true && !safetyPolicy.canModerateMessages
    }

    private var composerPlaceholder: String {
        guard let name = selectedChannel?.name else { return copy("发消息…", "Message…") }
        return copy("发消息至 #\(name)…", "Message #\(name)…")
    }

    private func replyLine(_ target: MessagingMessage) -> String {
        let id = target.senderID ?? 0
        let name = target.senderName ?? copy("成员 #\(id)", "Member #\(id)")
        let body = target.content ?? ""
        return copy("回复 \(name)：\(body)", "Replying to \(name): \(body)")
    }

    private var rulesFullText: String {
        copy(
            "参与频道发言与治理前，请确认遵守社区安全准则：严禁发布违法违规、骚扰辱骂、欺诈广告及令人反感的内容。被举报内容将在 24 小时内由安全团队审核并处理，违规成员将被删帖并移出或封禁。", "Before posting or moderating, you must agree to our zero-tolerance policy against objectionable content, harassment, and spam. Reported content is reviewed within 24 hours and violators will be removed or banned."
        )
    }

    /// One compact row; the full EULA text opens in a sheet. Accepting stays mandatory before posting.
    private var channelRulesGateRow: some View {
        ViewThatFits(in: .horizontal) {
            rulesRowContent(horizontal: true)
            rulesRowContent(horizontal: false)
        }
        .padding(.horizontal)
        .padding(.vertical, CYSpacing.sm)
        .background(CYDS.Tone.card)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("club.channel.rulesGate")
    }

    @ViewBuilder private func rulesRowContent(horizontal: Bool) -> some View {
        let label = Label {
            Text(copy("发言前请先阅读频道公约", "Review the channel rules to post"))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(horizontal ? 1 : nil)
                .fixedSize(horizontal: !horizontal ? false : true, vertical: true)
        } icon: {
            Image(systemName: "hand.raised.shield.fill").foregroundStyle(CYColor.warningText)
        }
        let button = Button {
            showRulesSheet = true
        } label: {
            Text(copy("查看公约", "Review rules"))
                .frame(maxWidth: horizontal ? nil : .infinity)
        }
        .buttonStyle(.cy(.primary))
        .accessibilityIdentifier("club.channel.rulesGate.review")
        if horizontal {
            HStack(spacing: CYSpacing.sm) { label; Spacer(minLength: CYSpacing.sm); button }
        } else {
            VStack(alignment: .leading, spacing: CYSpacing.sm) { label; button }
        }
    }

    /// ADA 1128 d4-channel-chat: one header only. The channel name, list button and ··· live in the navigation bar
    /// (`channelTopBar`), so no second bar sits under it.
    @ViewBuilder private var conversationColumn: some View {
        VStack(spacing: 0) {
            if !moderationCoordinator.hasAcceptedRules && !isReadOnlyForViewer {
                channelRulesGateRow
                Divider()
            }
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
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: copy("返回消息列表", "Back to messages")))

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
                .buttonStyle(.plain)
                .accessibilityLabel(copy("频道列表", "Channel list"))
                .accessibilityIdentifier("club.channel.backToList")
            }
        }
        ToolbarItem(placement: .principal) {
            if let channel = selectedChannel {
                let onlineCount = max(1, effectiveMemberRoster.count)
                VStack(alignment: .center, spacing: 2) {
                    HStack(spacing: CYDS.Space.x1) {
                        Image(systemName: channel.isReadOnlyAnnouncement ? "megaphone.fill" : "number")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityHidden(true)
                        Text(channel.name)
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text)
                            .lineLimit(1)
                    }
                    HStack(spacing: CYDS.Space.x1) {
                        HStack(spacing: CYDS.Space.x1) {
                            Circle()
                                .fill(CYDS.Tone.success)
                                .frame(width: 6, height: 6)
                                .accessibilityHidden(true)
                            Text(verbatim: copy("\(onlineCount) 在线", "\(onlineCount) online"))
                                .cyText(.caption)
                                .monospacedDigit()
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, 2)
                        .background(CYDS.Tone.raised, in: Capsule())

                        if channel.isReadOnlyAnnouncement {
                            Text(verbatim: copy("公告", "Read only"))
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text3)
                        } else if channel.isMuted {
                            Image(systemName: "bell.slash.fill")
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text3)
                                .accessibilityLabel(Text(verbatim: copy("已开启免打扰", "Muted")))
                        }
                    }
                }
                .multilineTextAlignment(.center)
                // a11y-dt r3 run 77: the navigation bar has a fixed height, so a wrapping AX5 headline spilled over the
                // transcript. Cap it like the system inline title; long-press shows the Large Content Viewer.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityShowsLargeContentViewer()
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            if messageSearchDestination != nil {
                Button {
                    activeChannelTool = .search
                } label: {
                    Image(systemName: "magnifyingglass")
                        .imageScale(.medium)
                        .foregroundStyle(CYDS.Tone.text)
                        .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: copy("搜索消息", "Search messages")))
                .accessibilityIdentifier("club.channel.toolbarSearchButton")
            }

            if pinnedMessagesDestination != nil {
                Button {
                    activeChannelTool = .pins
                } label: {
                    Image(systemName: "pin")
                        .imageScale(.medium)
                        .foregroundStyle(CYDS.Tone.text)
                        .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: copy("置顶消息", "Pinned messages")))
                .accessibilityIdentifier("club.channel.toolbarPinsButton")
            }

            if progressBoardDestination != nil {
                Button {
                    activeChannelTool = .progress
                } label: {
                    Image(systemName: "chart.bar")
                        .imageScale(.medium)
                        .foregroundStyle(CYDS.Tone.text)
                        .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: copy("进度榜", "Progress board")))
                .accessibilityIdentifier("club.channel.toolbarProgressButton")
            }

            Button {
                showMemberRosterSheet = true
            } label: {
                Image(systemName: "person.2")
                    .imageScale(.medium)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: copy("成员名册 · \(effectiveMemberRoster.count)", "Members & roles · \(effectiveMemberRoster.count)")))
            .accessibilityIdentifier("club.channel.toolbarRosterButton")

            Menu {
                if messageSearchDestination != nil {
                    Button {
                        activeChannelTool = .search
                    } label: {
                        Label {
                            Text(verbatim: copy("搜索消息", "Search messages"))
                        } icon: {
                            Image(systemName: "magnifyingglass")
                        }
                    }
                    .accessibilityIdentifier("club.channel.menuSearchButton")
                }

                if pinnedMessagesDestination != nil {
                    Button {
                        activeChannelTool = .pins
                    } label: {
                        Label {
                            Text(verbatim: copy("置顶消息", "Pinned messages"))
                        } icon: {
                            Image(systemName: "pin")
                        }
                    }
                    .accessibilityIdentifier("club.channel.menuPinsButton")
                }

                if progressBoardDestination != nil {
                    Button {
                        activeChannelTool = .progress
                    } label: {
                        Label {
                            Text(verbatim: copy("进度榜", "Progress board"))
                        } icon: {
                            Image(systemName: "chart.bar")
                        }
                    }
                    .accessibilityIdentifier("club.channel.menuProgressButton")
                }

                Button {
                    showMemberRosterSheet = true
                } label: {
                    Label {
                        Text(verbatim: copy("成员名册 · \(effectiveMemberRoster.count)", "Members & roles · \(effectiveMemberRoster.count)"))
                    } icon: {
                        Image(systemName: "person.2")
                    }
                }
                .accessibilityIdentifier("club.channel.memberRosterButton")

                Divider()

                Button {
                    guard let channel = selectedChannel else { return }
                    let nextMuted = !channel.isMuted
                    Task {
                        let ok = await moderationCoordinator.muteChannel(
                            conversationID: Int(channel.id),
                            muted: nextMuted,
                            locale: locale
                        )
                        if ok { refreshDirectoryProjection() }
                    }
                } label: {
                    Label(selectedChannel?.isMuted == true ? copy("取消频道免打扰", "Unmute channel") : copy("频道免打扰", "Mute channel"),
                          systemImage: selectedChannel?.isMuted == true ? "bell.slash.fill" : "bell")
                }
                .accessibilityIdentifier("club.channel.muteButton")

                Button(role: .destructive) {
                    showReportChannelDialog = true
                } label: {
                    Label(copy("举报当前频道", "Report channel"), systemImage: "flag")
                }
                .accessibilityLabel(Text(verbatim: copy("举报当前频道", "Report channel")))
                .accessibilityIdentifier("club.channel.reportChannelButton")
            } label: {
                Image(systemName: "ellipsis.circle")
                    .imageScale(.large)
                    .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(copy("更多", "More"))
            .accessibilityIdentifier("club.channel.overflowMenu")
        }
    }

    private var hasChannelToolDestinations: Bool {
        messageSearchDestination != nil || pinnedMessagesDestination != nil || progressBoardDestination != nil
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

    @ViewBuilder
    private var channelQuickToolStrip: some View {
        if hasChannelToolDestinations {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CYDS.Space.x2) {
                    if messageSearchDestination != nil {
                        channelQuickToolChip(
                            title: copy("搜索消息", "Search"),
                            symbol: "magnifyingglass",
                            id: "club.channel.quickTool.search"
                        ) {
                            activeChannelTool = .search
                        }
                    }
                    if pinnedMessagesDestination != nil {
                        channelQuickToolChip(
                            title: copy("置顶消息", "Pinned"),
                            symbol: "pin.fill",
                            id: "club.channel.quickTool.pins"
                        ) {
                            activeChannelTool = .pins
                        }
                    }
                    if progressBoardDestination != nil {
                        channelQuickToolChip(
                            title: copy("进度榜", "Progress"),
                            symbol: "chart.bar.fill",
                            id: "club.channel.quickTool.progress"
                        ) {
                            activeChannelTool = .progress
                        }
                    }
                    channelQuickToolChip(
                        title: copy("成员名册", "Members"),
                        symbol: "person.2.fill",
                        id: "club.channel.quickTool.members"
                    ) {
                        showMemberRosterSheet = true
                    }
                }
                .padding(.horizontal, CYDS.Space.x4)
                .padding(.vertical, CYDS.Space.x2)
            }
            .background(CYDS.Tone.bg)
            .sensoryFeedback(.selection, trigger: activeChannelTool)
            .accessibilityIdentifier("club.channel.quickToolStrip")
        }
    }

    private func channelQuickToolChip(
        title: String,
        symbol: String,
        id: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: CYDS.Space.x1) {
                Image(systemName: symbol)
                    .cyText(.caption)
                    .accessibilityHidden(true)
                Text(verbatim: title)
                    .cyText(.label)
                    .lineLimit(1)
            }
            .foregroundStyle(CYDS.Tone.text)
            .padding(.horizontal, CYDS.Space.x3)
            .frame(minHeight: CYDS.Size.chip)
            .cyGlass(in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityIdentifier(id)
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
                Button {
                    showMemberRosterSheet = true
                } label: {
                    HStack(spacing: CYDS.Space.x1) {
                        Image(systemName: "person.2")
                            .cyText(.caption)
                        Text(verbatim: "\(effectiveMemberRoster.count)")
                            .cyText(.caption)
                            .monospacedDigit()
                    }
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(.horizontal, CYDS.Space.x2)
                    .frame(minHeight: CYDS.Size.chip)
                    .background(CYDS.Tone.raised, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: copy("频道成员与身份组 · \(effectiveMemberRoster.count)", "Members & roles · \(effectiveMemberRoster.count)")))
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
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue(Text(verbatim: channelSpokenValue(channel)))
        .contextMenu {
            Button(role: .destructive) {
                reportChannelTargetID = channel.id
                reportChannelTargetName = channel.name
                showReportChannelDialog = true
            } label: {
                Label(copy("举报该频道", "Report channel"), systemImage: "flag")
            }
            .accessibilityLabel(Text(verbatim: copy("举报该频道", "Report channel")))
            .accessibilityIdentifier("club.channel.report")
        }
    }

    /// a11y-dt r3 run 41: VoiceOver read the badge as a bare "2" / "@2" ("at 2"); speak what the count means.
    private func mentionSpoken(_ count: Int) -> String {
        copy("\(count) 条@提及", count == 1 ? "1 mention" : "\(count) mentions")
    }

    private func channelSpokenValue(_ channel: ChannelDiscordItemProjection) -> String {
        if channel.mentionBadgeText != nil {
            return mentionSpoken(channel.mentionCount)
        }
        if channel.unreadBadgeText != nil {
            let unread = channel.unreadCount ?? 0
            return copy("\(unread) 条未读", "\(unread) unread")
        }
        if channel.isMuted {
            return copy("免打扰", "Muted")
        }
        return ""
    }

    // MARK: - Transcript + Paging Up + New-Message Jump + Composer

    private var channelTranscriptColumn: some View {
        VStack(spacing: 0) {
            channelQuickToolStrip
            ZStack(alignment: .bottom) {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: CYSpacing.xl) {
                            if viewportState.hasMoreOlderPages {
                                Button {
                                    viewportState.prependOlderPage([], hasMore: false, currentTopVisibleMessageID: viewportState.oldestCursorID)
                                } label: {
                                    Label(copy("加载更早的频道消息", "Load earlier messages"), systemImage: "arrow.up.circle")
                                        .font(.footnote)
                                        .frame(maxWidth: .infinity)
                                    .frame(minHeight: CYSpacing.minTouchTarget)
                                }
                                .buttonStyle(.plain)
                            }

                            if burstGroups.isEmpty {
                                let emptyTitle = copy("还没有消息", "No messages yet")
                                let emptyDesc = copy("发送第一条消息，开启这个频道的讨论。", "Send the first message to start the conversation.")
                                ContentUnavailableView(
                                    emptyTitle,
                                    systemImage: "bubble.left.and.bubble.right",
                                    description: Text(verbatim: emptyDesc)
                                )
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
                                    onBlockAuthor: { authorID in
                                        pendingBlockAuthorID = authorID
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
                            copy("\(viewportState.pendingNewMessageCount) 条新消息 · 点击跳转到底部", "\(viewportState.pendingNewMessageCount) new messages · Jump to present"),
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
            pendingBlockAuthorID: $pendingBlockAuthorID,
            viewerMemberID: viewerMemberID,
            authorName: { authorID in blockNickname(authorID) },
            onReport: { msg, reason in submitMessageReport(msg, reason: reason) },
            onDelete: { msg in submitMessageDelete(msg) },
            onBlock: { authorID in submitBlock(authorID) }
        )
    }

    private func blockNickname(_ authorID: Int) -> String {
        effectiveMemberRoster.first(where: { $0.memberID == authorID })?.nickname
            ?? copy("成员 #\(authorID)", "Member #\(authorID)")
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

    private func submitBlock(_ authorID: Int) {
        let nickname = blockNickname(authorID)
        let channelID = Int(selectedChannelID)
        Task {
            let didBlock = await moderationCoordinator.blockUser(
                targetMemberID: authorID,
                nickname: nickname,
                shouldBlock: true,
                activeChannelID: channelID,
                locale: locale
            )
            if didBlock {
                ugcSafety?.blockedStore.recordLocalBlock(memberID: authorID, authorName: nickname)
            }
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
                    .buttonStyle(.plain)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                    .accessibilityLabel(copy("取消回复", "Cancel reply"))
                }
                .accessibilityElement(children: .contain)
                .padding(.horizontal, 12)
                .padding(.top, 6)
            }

            if !moderationCoordinator.hasAcceptedRules && !isReadOnlyForViewer {
                HStack(spacing: 6) {
                    Image(systemName: "lock.shield")
                        .accessibilityHidden(true).foregroundStyle(CYColor.warningText)
                    Text(copy("请先在上方阅读并同意《俱乐部频道公约》后再发言。", "Please accept the Channel Rules & EULA above before sending messages."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("club.channel.composer.rulesLocked")
            } else if isReadOnlyForViewer {
                HStack(spacing: 6) {
                    Image(systemName: "megaphone")
                        .accessibilityHidden(true).foregroundStyle(.secondary)
                    Text(copy("当前为公告频道，仅主理人与管理员可发布通知", "This is an announcement channel. Only club owners and admins can post notices."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .accessibilityElement(children: .combine)
            } else {
                let isEmptyDraft = composerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                HStack(alignment: .bottom, spacing: CYDS.Space.x2) {
                    if topicReader != nil {
                        Button {
                            showRoutePickerSheet = true
                        } label: {
                            Image(systemName: "plus")
                                .cyText(.cardTitle)
                                .foregroundStyle(CYDS.Tone.text2)
                                .frame(width: 38, height: 38)
                                .background(CYDS.Tone.raised, in: Circle())
                                .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(copy("分享路线", "Share route"))
                        .accessibilityIdentifier("club.channel.composer.routePicker")
                    } else {
                        Menu {
                            if pinnedMessagesDestination != nil {
                                Button {
                                    activeChannelTool = .pins
                                } label: {
                                    Label(copy("置顶消息", "Pinned messages"), systemImage: "pin")
                                }
                            }
                            if progressBoardDestination != nil {
                                Button {
                                    activeChannelTool = .progress
                                } label: {
                                    Label(copy("进度榜", "Progress board"), systemImage: "chart.bar")
                                }
                            }
                            Button {
                                showMemberRosterSheet = true
                            } label: {
                                Label(copy("成员名册", "Members"), systemImage: "person.2")
                            }
                        } label: {
                            Image(systemName: "plus")
                                .cyText(.cardTitle)
                                .foregroundStyle(CYDS.Tone.text2)
                                .frame(width: 38, height: 38)
                                .background(CYDS.Tone.raised, in: Circle())
                                .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel(copy("更多操作", "More actions"))
                    }

                    TextField(composerPlaceholder, text: $composerText, axis: .vertical)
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
                    .accessibilityLabel(copy("发送", "Send"))
                    .disabled(isEmptyDraft)
                }
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.vertical, CYDS.Space.x2)
            }
        }
    }

    // MARK: - Actions

    private func submitChannelReport(reasonCode: String, detail: String) {
        let targetID: Int64
        let targetName: String
        if let rowID = reportChannelTargetID {
            targetID = rowID
            targetName = reportChannelTargetName
        } else if let channel = selectedChannel {
            targetID = channel.id
            targetName = channel.name
        } else {
            return
        }
        Task {
            _ = await moderationCoordinator.reportChannel(
                channelID: Int(targetID),
                channelName: targetName,
                reasonCode: reasonCode,
                detail: detail,
                locale: locale
            )
        }
    }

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
        guard moderationCoordinator.hasAcceptedRules else { return }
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
        guard moderationCoordinator.hasAcceptedRules else { return }
        let body = copy("【路线分享】\(topic.name) (#\(topic.id))", "[Route] \(topic.name) (#\(topic.id))")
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
                reason: copy("发信服务不可用", "Send service unavailable")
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
                reason: copy("发送失败，请重试", "Send failed, please retry")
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
    let onBlockAuthor: (Int) -> Void
    let onDeleteMessage: (MessagingMessage) -> Void
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize

    private func copy(_ zh: String, _ en: String) -> String { ChannelCopy.text(zh, en, locale: locale) }

    /// a11y-dt r3: header / reply / attachment / send-state lines stack at AX sizes instead of squeezing side by side.
    private var lineLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 6))
    }

    private var effectiveRoleBadge: String? {
        if let badge = group.senderRoleBadge, !badge.isEmpty {
            return badge
        }
        return group.isSystemGroup ? copy("官方", "Official") : nil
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
                    let isOfficial = group.isSystemGroup || badge.contains("官方") || badge.contains("主理人")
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
                        Text(copy("\(reply.threadReplyCount) 条串内回复", "\(reply.threadReplyCount) thread replies"))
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
        .accessibilityAction(named: Text(verbatim: copy("回复", "Reply"))) {
            onReply(item.message)
        }
        .contextMenu {
            ForEach(Self.quickReactionEmojis, id: \.self) { emoji in
                Button {
                    onToggleReaction(emoji, item.id)
                } label: {
                    Text(verbatim: "\(emoji) \(copy("回应", "React"))")
                }
            }

            Divider()

            Button {
                onReply(item.message)
            } label: {
                Label(copy("回复 / 串联讨论", "Reply / Start thread"), systemImage: "arrowshape.turn.up.left")
            }

            let senderID = item.message.senderID ?? 0
            if senderID != viewerMemberID && senderID > 0 {
                Button(role: .destructive) {
                    onReportMessage(item.message)
                } label: {
                    Label(copy("举报该消息", "Report message"), systemImage: "exclamationmark.bubble")
                }
                .accessibilityLabel(Text(verbatim: copy("举报该消息", "Report message")))
                .accessibilityIdentifier("club.channel.message.report")

                Button(role: .destructive) {
                    onBlockAuthor(senderID)
                } label: {
                    Label(copy("拉黑该用户", "Block user"), systemImage: "hand.raised.fill")
                }
                .accessibilityLabel(Text(verbatim: copy("拉黑该用户", "Block user")))
                .accessibilityIdentifier("club.channel.message.block")
            }

            if senderID == viewerMemberID || policy.canModerateMessages {
                Button(role: .destructive) {
                    onDeleteMessage(item.message)
                } label: {
                    Label(senderID == viewerMemberID ? copy("撤回消息", "Recall message") : copy("管理员删除消息", "Delete message (admin)"), systemImage: "trash")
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
                Text(sendState == ChannelOutboundSendPhase.verifyingReceipt.rawValue ? copy("正在校验发送回执…", "Verifying send receipt…") : copy("发送中…", "Sending…"))
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
            case ChannelOutboundSendPhase.failed.rawValue:
                Image(systemName: "exclamationmark.circle.fill")
                    .accessibilityHidden(true)
                    .foregroundStyle(CYDS.Tone.danger)
                    .cyText(.caption)
                Text(copy("发送失败", "Failed to send"))
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.danger)
                if let cid = clientMessageID {
                    Button(copy("重试（先核对回执）", "Retry (check receipt first)")) {
                        onRetrySend(cid)
                    }
                    .cyText(.caption)
                    .buttonStyle(.plain)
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
                            .buttonStyle(.plain)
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
                            .buttonStyle(.plain)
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

    private func copy(_ zh: String, _ en: String) -> String { ChannelCopy.text(zh, en, locale: locale) }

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
                                Button(copy("重试", "Retry")) {
                                    Task {
                                        _ = await coordinator.retryLastFailedAction(locale: locale)
                                    }
                                }
                                .accessibilityIdentifier("club.channel.roster.retryButton")
                            }
                            Button(copy("关闭", "Dismiss")) {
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
                                                Text(copy("已拉黑", "Blocked"))
                                                    .font(.caption)
                                                    .foregroundStyle(CYColor.dangerText)
                                            }
                                        }
                                        if let expires = member.expiresText, !expires.isEmpty {
                                            Text(copy("角色有效期至 \(expires)", "Role valid until \(expires)"))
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
                                        let isBlocked = coordinator.blockedSenderIDs.contains(member.memberID)
                                        Button(isBlocked ? copy("取消拉黑", "Unblock") : copy("拉黑", "Block")) {
                                            Task {
                                                _ = await coordinator.blockUser(
                                                    targetMemberID: member.memberID,
                                                    nickname: member.nickname,
                                                    shouldBlock: !isBlocked,
                                                    activeChannelID: activeChannelID,
                                                    locale: locale
                                                )
                                            }
                                        }
                                        // a11y-dt r3: white swipe label on orange was ~2.2:1; dark grey keeps it above 4.5:1.
                                        .tint(Color(uiColor: .darkGray))
                                        .accessibilityLabel(Text(verbatim: isBlocked ? copy("取消拉黑", "Unblock") : copy("拉黑", "Block")))
                                        .accessibilityIdentifier("club.channel.roster.block")

                                        Button(copy("举报", "Report")) {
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
                                        .accessibilityLabel(Text(verbatim: copy("举报", "Report")))
                                        .accessibilityIdentifier("club.channel.roster.report")

                                        if policy.canRemoveOrBanMembers {
                                            // mp-club r3 pass 117 (MP governance banMember modal / club detail remove): confirm first.
                                            Button(copy("移除", "Remove"), role: .destructive) {
                                                pendingRemoval = member
                                            }

                                            Button(copy("封禁", "Ban"), role: .destructive) {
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
                        Section(copy("封禁名单（管理员）", "Active Bans (Admin)")) {
                            ForEach(coordinator.activeBans) { ban in
                                banRowLayout {
                                    VStack(alignment: .leading, spacing: 2) {
                                        tagLayout {
                                            Text(ban.nickname)
                                            Text(ban.platformOnly ? copy("平台封禁", "Platform Ban") : copy("俱乐部封禁", "Club Ban"))
                                                .font(.caption)
                                                .foregroundStyle(CYColor.dangerText)
                                        }
                                        Text(verbatim: ChannelBanReasonCopy.line(code: ban.reasonCode, text: ban.reasonText, locale: locale))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    .accessibilityElement(children: .combine)
                                    Spacer(minLength: 0)
                                    Button(copy("解除封禁", "Unban")) {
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
            .navigationTitle(copy("\(clubName) · 成员与身份组", "\(clubName) · Members & Roles"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(copy("完成", "Done")) { dismiss() }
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

    private func copy(_ zh: String, _ en: String) -> String { ChannelCopy.text(zh, en, locale: locale) }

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
                Text(verbatim: copy("移出 \(removalName)？", "Remove \(removalName)?")),
                isPresented: flag($pendingRemoval)
            ) {
                Button(copy("取消", "Cancel"), role: .cancel) { pendingRemoval = nil }
                Button(copy("移出", "Remove"), role: .destructive) { confirmRemoval() }
            } message: {
                Text(verbatim: copy("对方会离开俱乐部和群聊，之后可以重新申请加入。", "They leave the club and its chats. They can apply to join again later."))
            }
            .cyDialogSheet(
                Text(verbatim: copy("确认封禁 \(banName)", "Ban \(banName)?")),
                isPresented: flag($pendingBan)
            ) {
                TextField(copy("填写封禁原因（必填）", "Reason for the ban (required)"), text: $banReason)
                Button(copy("取消", "Cancel"), role: .cancel) { pendingBan = nil }
                Button(copy("确认封禁", "Ban"), role: .destructive) { confirmBan() }
                    .disabled(trimmedBanReason.isEmpty)
            } message: {
                Text(verbatim: copy("封禁后对方立即失去成员身份与群聊入口；解封只恢复申请资格，成员身份不会自动恢复。", "They lose membership and chat access at once. Lifting the ban only lets them apply again; membership is not restored."))
            }
            .cyDialogSheet(
                Text(verbatim: copy("解除 \(unbanName) 的封禁", "Lift the ban on \(unbanName)?")),
                isPresented: unbanShown
            ) {
                TextField(copy("填写复核说明（可选）", "Review note (optional)"), text: $unbanNote)
                Button(copy("取消", "Cancel"), role: .cancel) { pendingUnban = nil }
                Button(copy("解除封禁", "Unban")) { confirmUnban() }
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

    private func copy(_ zh: String, _ en: String) -> String { ChannelCopy.text(zh, en, locale: locale) }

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
                let titleText = copy("频道加载失败", "Couldn't load channels")
                let retryText = copy("重试", "Retry")
                ContentUnavailableView {
                    Label(titleText, systemImage: "exclamationmark.triangle")
                } description: {
                    Text(verbatim: message)
                } actions: { CYStateActions {
                    Button(retryText) { reloadRevision &+= 1 }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                } }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("club.channels.error")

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
        .navigationTitle(copy("\(club.name) · 频道", "\(club.name) · Channels"))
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
            phase = .failed(copy("加入俱乐部后即可访问频道消息。", "Join the club to access channel messages."), retry: nil)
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
                    badge = copy("主理人", "Owner")
                } else if member.isAdmin {
                    tier = .operatorAdmin
                    code = "CLUB_OPERATOR"
                    badge = copy("管理员", "Admin")
                } else {
                    tier = .member
                    code = "MEMBER"
                    badge = copy("成员", "Member")
                }
                return ChannelMemberRoleItem(
                    memberID: member.memberId,
                    nickname: member.trimmedNickname ?? copy("成员 #\(member.memberId)", "Member #\(member.memberId)"),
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
            phase = .failed(copy("登录状态已失效，请重新登录后重试。", "Your session expired. Please sign in again."), retry: nil)
            return
        } catch {
            mappedRoster = [
                ChannelMemberRoleItem(
                    memberID: viewerID,
                    nickname: club.isOwner ? (club.leaderName ?? copy("主理人", "Owner")) : copy("成员 #\(viewerID)", "Member #\(viewerID)"),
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
            phase = .failed(copy("无法加载俱乐部频道列表，请点击重试。", "Failed to load club channels. Tap Retry to try again."), retry: nil)
        }
    }
}

/// mp-club r3 pass 118: confirmations for the channel chat message menu. MP `pages/club/detail` reports a post or comment
/// only after 确认举报？平台将尽快处理。 and deletes behind a confirm; the app adds the reason choice the toolbar
/// 举报当前频道 already offers, and the reason text sent is the fixed Chinese label the review desk reads.
struct ChannelMessageModerationPrompts: ViewModifier {
    @Binding var pendingReport: MessagingMessage?
    @Binding var pendingDelete: MessagingMessage?
    @Binding var pendingBlockAuthorID: Int?
    let viewerMemberID: Int
    let authorName: (Int) -> String
    let onReport: (MessagingMessage, String) -> Void
    let onDelete: (MessagingMessage) -> Void
    let onBlock: (Int) -> Void

    @Environment(\.locale) private var locale

    private func copy(_ zh: String, _ en: String) -> String { ChannelCopy.text(zh, en, locale: locale) }

    private var reportShown: Binding<Bool> {
        Binding(get: { pendingReport != nil }, set: { if !$0 { pendingReport = nil } })
    }

    private var deleteShown: Binding<Bool> {
        Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } })
    }

    private var blockShown: Binding<Bool> {
        Binding(get: { pendingBlockAuthorID != nil }, set: { if !$0 { pendingBlockAuthorID = nil } })
    }

    private var deleteIsOwn: Bool {
        (pendingDelete?.senderID ?? 0) == viewerMemberID
    }

    private var blockName: String {
        authorName(pendingBlockAuthorID ?? 0)
    }

    func body(content: Content) -> some View {
        content
            .cyDialogSheet(
                copy("举报该消息", "Report message"),
                isPresented: reportShown,
                titleVisibility: .visible,
                presenting: pendingReport
            ) { msg in
                Button(copy("垃圾广告或诈骗", "Spam or scam"), role: .destructive) {
                    onReport(msg, "垃圾广告或诈骗")
                }
                Button(copy("骚扰或辱骂", "Harassment or abuse"), role: .destructive) {
                    onReport(msg, "骚扰或辱骂")
                }
                Button(copy("违法或令人反感的内容", "Illegal or objectionable content"), role: .destructive) {
                    onReport(msg, "违法或令人反感的内容")
                }
                Button("action.cancel", role: .cancel) {}
            } message: { _ in
                Text(verbatim: copy("确认举报？平台将尽快处理。", "Report this message? We'll review it as soon as possible."))
            }
            .cyDialogSheet(
                deleteIsOwn ? copy("撤回这条消息？", "Recall this message?") : copy("删除这条消息？", "Delete this message?"),
                isPresented: deleteShown,
                titleVisibility: .visible,
                presenting: pendingDelete
            ) { msg in
                Button(deleteIsOwn ? copy("撤回", "Recall") : copy("删除", "Delete"), role: .destructive) {
                    onDelete(msg)
                }
                .accessibilityIdentifier("club.channel.message.deleteConfirm")
                Button("action.cancel", role: .cancel) {}
            } message: { _ in
                Text(verbatim: copy("频道里的所有人都将看不到这条消息，此操作无法撤销。", "Everyone in the channel will stop seeing it. This can't be undone."))
            }
            .cyDialogSheet(
                copy("拉黑 \(blockName)？", "Block \(blockName)?"),
                isPresented: blockShown,
                titleVisibility: .visible,
                presenting: pendingBlockAuthorID
            ) { authorID in
                Button(copy("拉黑", "Block"), role: .destructive) {
                    onBlock(authorID)
                }
                .accessibilityIdentifier("club.channel.message.blockConfirm")
                Button("action.cancel", role: .cancel) {}
            } message: { _ in
                Text(verbatim: copy("你将不再看到 TA 的消息。", "You won't see their messages anymore."))
            }
    }
}
