import SwiftUI

@MainActor struct SocialInviteHistoryView: View {
    let reader: any SocialAccountReading
    let squareReader: any SquareReading
    var actions: SocialActionCoordinator? = nil
    /// FIN-20-4: MP 登录 on the signed-out state. Nil keeps the state without a button.
    var onSignIn: (() -> Void)? = nil
    @StateObject private var model = SocialInviteHistoryModel()
    @State private var showInviteCard = false
    @State private var inviteCopied = false
    /// A2-03: re-applied on each pushed profile so 发消息 opens the chat in place.
    @Environment(\.socialConversationDestination) private var conversationDestination
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    private var groups: [(String, [SocialInvitedMember])] {
        (model.timeline(reader)?.months ?? []).map { ($0.id, $0.members) }
    }
    /// FIN-20-6: MP `myinvite` `onShareAppMessage` (`/pages/index/index?inviter=`).
    /// The account is already on this screen. Nil hides the toolbar share; no host is invented.
    var personalInviteLink: MemberInviteShareLink? {
        guard let accountID = reader.identity.accountID else { return nil }
        return MemberInviteShareLink(userID: String(accountID))
    }
    /// https when one verified origin exists; otherwise the mini-program path.
    var personalInviteShareText: String? {
        guard let link = personalInviteLink else { return nil }
        return link.httpsURL()?.absoluteString ?? link.path
    }
    /// Camera-scannable invite. `httpsURL()` stays nil while verified origins are empty; the scan URL is still
    /// `https://www.chengyinhub.com` + `/pages/index/index?inviter=`. That page opens in Safari until the
    /// association file is hosted. `personalInviteShareText` is unchanged for callers that read the path.
    var personalInviteCard: (scan: URL, content: CYShareCardContent)? {
        guard let link = personalInviteLink, let scan = PlayerShareScanLink.https(link.path) else { return nil }
        let content = CYShareCardContent(
            kind: .activity,
            eyebrow: appLocalized("playerShare.inviteLink", locale: locale),
            title: appLocalized("playerShare.inviteEyebrow", locale: locale),
            subtitle: appLocalized("playerGap.invite.description", locale: locale),
            showsPlace: false,
            artSeed: link.path,
            artSymbol: "link",
            brand: appLocalized("share.card.brand", locale: locale),
            mpRouteArt: true,
            scanURL: scan
        )
        return (scan, content)
    }
    var body: some View {
        let binding = model.bind(reader)
        let permit = model.permit(reader)
        List {
            if reader.isOfflineExample { Label("social.offline", systemImage: "wifi.slash").foregroundStyle(.secondary) }
            if reader.identity.accountID == nil { ProfileInviteHistoryIssueView(error: APIError.unauthorized) }
            else if !reader.isConfigured { SocialIssueView(error: APIError.notConfigured) }
            else if !model.matches(reader) { CYSkeleton(variant: .row, label: "social.loading").listRowBackground(Color.clear) }
            else if model.accessDenied, let error = model.error {
                ProfileInviteHistoryIssueView(error: error)
            }
            else {
                if let card = personalInviteCard {
                    // MP `subpackageJourney/pages/promo/index.wxml` 我的邀请链接, and myinvite `onShareAppMessage`
                    // (`/pages/index/index?inviter=`). The affiliate list has no plaintext token, so this row is the
                    // link the player can copy. The https URL opens in Safari until the association file is hosted.
                    Section {
                        Button {
                            LocalPasteboard.copy(card.scan.absoluteString)
                            inviteCopied = true
                        } label: {
                            Label {
                                Text(LocalizedStringKey(inviteCopied ? "playerShare.copied" : "playerShare.copy"))
                            } icon: {
                                Image(systemName: inviteCopied ? "checkmark" : "doc.on.doc")
                            }
                        }
                        .accessibilityIdentifier("social.invites.copy")
                        Button { showInviteCard = true } label: {
                            Label("playerShare.shareImage", systemImage: "square.and.arrow.up")
                        }
                        .accessibilityIdentifier("social.invites.card")
                    } header: {
                        Text("playerShare.inviteLink")
                    }
                }
                // FIN-20-4: with no rows the failure is the full-page state at the top; a next-page failure sits below the rows.
                if let error = model.error, model.pagination.members.isEmpty {
                    inviteHistoryIssue(error, permit: permit)
                }
                // FIN-20-2: one hero (首购奖励积分 / 已邀请 N 人 · 已到账 M 人); no duplicate 累计邀请 row.
                // mp-mine r3: MP myinvite shows the hero only once there are invitees (`groups.length`); none = the empty state alone.
                if !groups.isEmpty {
                ProfileInviteRewardReviewSection(review: .init(scan: model.scan), total: model.pagination.total,
                                                 coverageIncomplete: ProfileInviteHistoryPageReady.rewardCoverage(model.scan) != .complete,
                                                 isLoading: model.loading) {
                    model.start(reader, permit: permit, reset: true)
                }
                }
                // R7-MEM-20-1: the latest real first-purchase reward (MP ir-earn), without the scan animation.
                if let latest = latestEarn { ProfileInviteLatestEarnCard(member: latest.0, reward: latest.1) }
                ForEach(groups, id: \.0) { group in
                    Section {
                        ForEach(group.1) { member in
                            NavigationLink {
                                SocialPublicProfileView(memberID: member.id, reader: reader, squareReader: squareReader, actions: actions)
                                    .environment(\.socialConversationDestination, conversationDestination) // A2-03 发消息
                                    .cyPushedChrome(domain: .player)
                            } label: { memberRow(member) }.accessibilityIdentifier("social.invite.\(member.id)")
                        }
                    } header: {
                        // a11y-dt r3: month and its reward stack at accessibility sizes (same order).
                        memberColumns {
                            if group.0.isEmpty { Text("social.invites.otherMonth") }
                            else { Text(verbatim: group.0) }
                            if !typeSize.isAccessibilitySize { Spacer() }
                            ProfileInviteMonthReward(month: ProfileInviteRewardReview(scan: model.scan).month(members: group.1))
                        }
                    }
                }
                if !model.loading && model.pagination.members.isEmpty && model.error == nil { ProfileInviteHistoryEmptyView() }
                if model.loading && model.pagination.members.isEmpty { CYSkeleton(variant: .row, label: "social.loading").listRowBackground(Color.clear) }
                else if model.loading { ProgressView { Text("social.loading") }.frame(maxWidth: .infinity).listRowBackground(Color.clear) }
                if model.pagination.continuationInvalid { Label("social.invites.continuationInvalid", systemImage: "exclamationmark.triangle").foregroundStyle(CYColor.dangerText) }
                // K50 myinvite (MP scene-member-invite-history wxml:57-59): a next-page failure is one row where 加载更多
                // sat, 没加载出来 · 重试, which reads the same page again (no second error card above it).
                if !model.loading && model.pagination.hasMore && (model.error == nil || !model.pagination.members.isEmpty) {
                    samePageEntry(permit: permit, failed: model.error != nil)
                }
            }
        }
            // FIN-20-3: inline bar title, no second title in the content (type-and-chrome §2).
            // FIN-20-4: with no rows the issue view becomes the MP full-page cy-error (登录 / 重试); with rows it stays inline.
            .environment(\.inviteHistoryIssueFullPage, model.pagination.members.isEmpty)
            .environment(\.inviteHistorySignIn, onSignIn)
            .socialLiquidCanvas()
            .cyPageTitle("social.invites.title").cyPushedChrome(domain: .player).privacySensitive()
            .toolbar {
                if personalInviteCard != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showInviteCard = true } label: {
                            Label("mp.common.share", systemImage: "square.and.arrow.up")
                        }
                        .privacySensitive()
                        .accessibilityIdentifier("social.invites.share")
                    }
                }
            }
            .cySheet(isPresented: $showInviteCard) {
                if let card = personalInviteCard {
                    PlayerShareCardSheet(
                        content: card.content,
                        titleKey: "playerShare.inviteLink",
                        saveKey: "playerShare.session.save",
                        backKey: "action.done",
                        showsCopy: true
                    )
                    .cySheet()
                }
            }
            .onAppear { model.appear(reader) }
            .onChange(of: binding) { _, _ in model.replaceReader(reader) }
            .refreshable { await model.refresh(reader, permit: permit) }
            .onDisappear { model.suspend() }
            .accessibilityIdentifier("social.invites")
    }
    /// Empty-list failure retries this issue entry (no rows → reset, which is still page 1).
    private func inviteHistoryIssue(_ error: Error, permit: SocialInviteHistoryModel.LoadPermit?) -> some View {
        ProfileInviteHistoryIssueView(error: error) { model.start(reader, permit: permit, reset: model.pagination.members.isEmpty) }
    }
    /// Next-page failure keeps the 加载更多 entry and reads that same page again.
    private func samePageEntry(permit: SocialInviteHistoryModel.LoadPermit?, failed: Bool) -> some View {
        let title: LocalizedStringKey = failed ? "social.invites.moreFailed" : "wallet.loadMore"
        return Button { model.start(reader, permit: permit, reset: false) } label: { Text(title) }
            .accessibilityIdentifier("social.invites.more")
    }
    private var latestEarn: (SocialInvitedMember, SocialInviteReward)? {
        guard let rewards = model.scan?.rewards, !rewards.isEmpty else { return nil }
        let earned = model.pagination.members.compactMap { member in rewards[String(member.id)].map { (member, $0) } }
        return earned.max { ($0.1.createdAt ?? "") < ($1.1.createdAt ?? "") }
    }
    private var memberColumns: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
    }
    private func memberRow(_ member: SocialInvitedMember) -> some View {
        // Source myinvite row: initial avatar, name over the timeline line, reward chip on the right.
        // a11y-dt r3: at accessibility sizes the reward goes under the name and dates (same order) instead of
        // squeezing the name to a few letters a line.
        memberColumns {
            HStack(alignment: .top, spacing: 12) {
                CYAvatarView(url: member.avatar.flatMap { URL(string: $0) }, name: member.nickname ?? "—", size: .md)
                    .accessibilityHidden(true) // G6-a11y: the row already reads the name; the avatar's label repeated it.
                VStack(alignment: .leading, spacing: 4) {
                    if let nickname = member.nickname { Text(verbatim: nickname).font(.headline).fixedSize(horizontal: false, vertical: true) }
                    else { Text("profile.inviteHistory.nicknameUnknown").font(.headline).fixedSize(horizontal: false, vertical: true) }
                    ProfileInviteTimelineDates(invitationTime: member.createdAt,
                        reward: model.scan?.rewards[String(member.id)])
                }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 4) {
                if let reward = model.scan?.rewards[String(member.id)] {
                    // Source reward: +N 积分.
                    Text("u9cde.invite.points \(NSDecimalNumber(decimal: reward.points).stringValue)")
                        .font(.subheadline.weight(.semibold)).monospacedDigit()
                    Label("social.invites.earned", systemImage: "checkmark").font(.caption).foregroundStyle(CYColor.successText)
                } else {
                    Label(LocalizedStringKey(model.scan?.isComplete == true ? "social.invites.pending" : "social.invites.synchronizing"), systemImage: "clock")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }.accessibilityElement(children: .combine)
    }
}

/// Every request belongs to one model, one visible presentation, one reader and
/// one request generation. Cancellation is useful but never the only fence.
@MainActor final class SocialInviteHistoryModel: ObservableObject {
    struct ReaderBinding: Equatable {
        let id = UUID()
        let key: SocialReadPresentationKey
    }
    struct LoadPermit: Equatable {
        let owner: UUID
        let presentation: UUID
        let binding: ReaderBinding
    }
    @Published private(set) var pagination = SocialInvitePagination()
    @Published private(set) var scan: SocialRewardScan?
    @Published private(set) var loading = false
    @Published private(set) var error: Error?
    var accessDenied: Bool {
        guard let error else { return false }
        let kind = ProfileInviteHistoryIssueKind(error)
        return kind == .signIn || kind == .denied
    }
    @Published private var presentation: LoadPermit?
    @Published private var loadedBinding: ReaderBinding?
    private var boundReader: ReaderBinding?
    private let owner = UUID()
    private var requestID: UUID?
    private var task: Task<Void, Never>?

    static func key(_ reader: any SocialAccountReading) -> SocialReadPresentationKey {
        .init(reader: reader, request: "invitation-history", requiresSignIn: true)
    }
    /// Bind during body evaluation, before onChange or old async completions can
    /// run. Only non-published fencing state changes here; UI state reloads later.
    /// A new ID also retires an observed reader A-B-A before lifecycle callbacks.
    @discardableResult
    func bind(_ reader: any SocialAccountReading) -> ReaderBinding {
        let key = Self.key(reader)
        if let boundReader, boundReader.key == key { return boundReader }
        let current = ReaderBinding(key: key)
        boundReader = current
        task?.cancel()
        return current
    }
    func matches(_ reader: any SocialAccountReading) -> Bool {
        reader.identity.accountID != nil && reader.isConfigured && loadedBinding == boundReader
            && loadedBinding?.key == Self.key(reader)
    }
    /// Never project the retained rows into a replacement reader's visible timeline.
    func timeline(_ reader: any SocialAccountReading) -> ProfileInviteTimeline? {
        guard matches(reader) else { return nil }
        return .init(members: pagination.members)
    }
    func permit(_ reader: any SocialAccountReading) -> LoadPermit? {
        guard let presentation, presentation.owner == owner, presentation.binding == boundReader,
              presentation.binding.key == Self.key(reader), reader.identity.accountID != nil, reader.isConfigured else { return nil }
        return presentation
    }
    /// Called synchronously by appearance, not by a potentially queued Task.
    @discardableResult
    func appear(_ reader: any SocialAccountReading) -> Task<Void, Never>? {
        let key = Self.key(reader)
        if boundReader == nil { bind(reader) }
        guard let binding = boundReader, binding.key == key, presentation?.binding != binding else { return nil }
        suspend()
        let current = LoadPermit(owner: owner, presentation: UUID(), binding: binding)
        presentation = current; loadedBinding = binding
        pagination = SocialInvitePagination(); scan = nil; error = nil
        return start(reader, permit: current, reset: true)
    }
    @discardableResult
    func replaceReader(_ reader: any SocialAccountReading) -> Task<Void, Never>? {
        guard presentation != nil else { return nil } // A covered/closed screen cannot restart itself.
        return appear(reader)
    }
    /// Keep scoped rows that own pushed NavigationLinks. Reappearance starts a
    /// new presentation and resets them; hidden work has no right to change them.
    func suspend() {
        presentation = nil; requestID = nil
        task?.cancel(); task = nil; loading = false
    }
    @discardableResult
    func start(_ reader: any SocialAccountReading, permit: LoadPermit?, reset: Bool) -> Task<Void, Never>? {
        guard let permit, self.permit(reader) == permit, !loading || reset,
              reset || pagination.hasMore else { return nil }
        task?.cancel()
        let request = UUID(); requestID = request
        if reset { pagination = SocialInvitePagination(); scan = nil }
        error = nil; loading = true
        let page = pagination.nextPage
        let work = Task { [weak self] in
            guard let self else { return }
            await self.load(reader, permit: permit, request: request, page: page)
        }
        task = work
        return work
    }
    func refresh(_ reader: any SocialAccountReading, permit: LoadPermit?) async {
        guard !Task.isCancelled, let work = start(reader, permit: permit, reset: true) else { return }
        await withTaskCancellationHandler {
            await work.value
        } onCancel: {
            work.cancel()
        }
    }
    private func owns(_ reader: any SocialAccountReading, permit: LoadPermit, request: UUID) -> Bool {
        self.permit(reader) == permit && requestID == request
    }
    private func load(_ reader: any SocialAccountReading, permit: LoadPermit, request: UUID, page: Int) async {
        defer {
            if owns(reader, permit: permit, request: request) {
                loading = false; requestID = nil; task = nil
            }
        }
        do {
            try Task.checkCancellation()
            guard owns(reader, permit: permit, request: request) else { return }
            let value = try await reader.invitationHistory(page: page)
            try Task.checkCancellation()
            guard owns(reader, permit: permit, request: request) else { return }
            try pagination.accept(value.page); scan = value.rewardScan
        } catch is CancellationError { }
        catch {
            guard !Task.isCancelled, owns(reader, permit: permit, request: request) else { return }
            let kind = ProfileInviteHistoryIssueKind(error)
            if kind == .signIn || kind == .denied { pagination = SocialInvitePagination(); scan = nil }
            // Ordinary failures leave nextPage on this request, so both retries read that same entry.
            self.error = error
        }
    }
}
