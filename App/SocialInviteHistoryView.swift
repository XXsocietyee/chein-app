import SwiftUI

@MainActor struct SocialInviteHistoryView: View {
    let reader: any SocialAccountReading
    let squareReader: any SquareReading
    var actions: SocialActionCoordinator? = nil
    /// FIN-20-4: MP 登录 on the signed-out state. Nil keeps the state without a button.
    var onSignIn: (() -> Void)? = nil
    @StateObject private var model = SocialInviteHistoryModel()
    @State private var showInviteCard = false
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
        // vf 12-11: MP scene-member-invite-history is a flat page (`.ir-scene` padding 0 page-x, bottom space-5) of
        // hero → earn card → month groups (head over one `.ir-card`), not an inset-grouped list.
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 0) {
            if reader.isOfflineExample { Label("social.offline", systemImage: "wifi.slash").foregroundStyle(CYDS.Tone.text2) }
            if reader.identity.accountID == nil { ProfileInviteHistoryIssueView(error: APIError.unauthorized) }
            else if !reader.isConfigured { SocialIssueView(error: APIError.notConfigured) }
            else if !model.matches(reader) { CYSkeleton(variant: .row, label: "social.loading") }
            else if model.accessDenied, let error = model.error {
                ProfileInviteHistoryIssueView(error: error)
            }
            else {
                // pp9 (12-10): MP scene-member-invite-history order: hero (首购奖励积分 · 已邀请 N 人 · 已到账 M 人), latest
                // earn card, then skeleton / error / empty, then the month groups and 加载更多. The invite link is the
                // toolbar share (MP onShareAppMessage); its sheet keeps 复制链接 and the share image.
                // FIN-20-2: one hero (首购奖励积分 / 已邀请 N 人 · 已到账 M 人); no duplicate 累计邀请 row.
                // mp-mine r3: MP myinvite shows the hero only once there are invitees (`groups.length`); none = the empty state alone.
                if !groups.isEmpty {
                ProfileInviteRewardReviewSection(review: .init(scan: model.scan), total: model.pagination.total,
                                                 coverageIncomplete: ProfileInviteHistoryPageReady.rewardCoverage(model.scan) != .complete,
                                                 isLoading: model.loading) {
                    model.start(reader, permit: permit, reset: true)
                }
                // MP index.wxss:12 .ir-hero padding space-2 0 space-1
                .padding(.top, CYDS.Space.x2)
                .padding(.bottom, CYDS.Space.x1)
                }
                // R7-MEM-20-1: the latest real first-purchase reward (MP ir-earn), without the scan animation.
                // MP index.wxss:79 .ir-earn margin-top space-5
                if let latest = latestEarn { ProfileInviteLatestEarnCard(member: latest.0, reward: latest.1).padding(.top, CYDS.Space.x6) }
                // MP order: cy-skeleton (first load) → cy-error (no rows) → cy-empty, above where the groups sit.
                if model.loading && model.pagination.members.isEmpty { CYSkeleton(variant: .row, label: "social.loading") }
                // FIN-20-4: with no rows the failure is the full-page state; a next-page failure sits below the rows.
                else if let error = model.error, model.pagination.members.isEmpty {
                    inviteHistoryIssue(error, permit: permit)
                }
                else if model.pagination.members.isEmpty { ProfileInviteHistoryEmptyView() }
                ForEach(groups, id: \.0) { group in
                    // MP index.wxss:18 .ir-group margin-top space-5; :19 .ir-group-head margin-bottom space-2.
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        // a11y-dt r3: month and its reward stack at accessibility sizes (same order).
                        memberColumns {
                            Group {
                                if group.0.isEmpty { Text("social.invites.otherMonth") }
                                else { Text(verbatim: group.0) }
                            }
                            // MP index.wxss:20 .ir-group-title section-title 700, text primary.
                            .cyText(.sectionTitle, weight: .bold)
                            .foregroundStyle(CYDS.Tone.text)
                            .accessibilityAddTraits(.isHeader)
                            if !typeSize.isAccessibilitySize { Spacer() }
                            monthTotal(ProfileInviteRewardReview(scan: model.scan).month(members: group.1))
                        }
                        // MP index.wxss:22 .ir-card radius scene-card-radius(32rpx), bg surface-subtle.
                        VStack(spacing: 0) {
                            ForEach(Array(group.1.enumerated()), id: \.element.id) { index, member in
                                NavigationLink {
                                    SocialPublicProfileView(memberID: member.id, reader: reader, squareReader: squareReader, actions: actions)
                                        .environment(\.socialConversationDestination, conversationDestination) // A2-03 发消息
                                        .cyPushedChrome(domain: .player)
                                } label: { memberRow(member) }
                                    .buttonStyle(.plain)
                                    .overlay(alignment: .top) {
                                        // MP index.wxss:26 `.ir-row + .ir-row::before`: 1rpx border-subtle from the text column.
                                        if index > 0 {
                                            Rectangle().fill(CYDS.Tone.hairline).frame(height: CYDS.Size.hairline)
                                                .padding(.leading, CYDS.Space.x4 + CYAvatarSize.md.rawValue + CYDS.Space.x3)
                                        }
                                    }
                                    .accessibilityIdentifier("social.invite.\(member.id)")
                            }
                        }
                        .background(Self.cardFill, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                        .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                    }
                    .padding(.top, CYDS.Space.x6)
                }
                // MP 正在加载… row while a further page reads under the groups.
                if model.loading && !model.pagination.members.isEmpty {
                    // MP index.wxss:43-45 .ir-more--loading: btn-h row, margin-top space-3, label size, text tertiary.
                    ProgressView { Text("social.loading").cyText(.label, weight: .regular).foregroundStyle(CYDS.Tone.text3) }
                        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch).padding(.top, CYDS.Space.x3)
                }
                if model.pagination.continuationInvalid { Label("social.invites.continuationInvalid", systemImage: "exclamationmark.triangle").foregroundStyle(CYColor.dangerText).padding(.top, CYDS.Space.x3) }
                // K50 myinvite (MP scene-member-invite-history wxml:57-59): a next-page failure is one row where 加载更多
                // sat, 没加载出来 · 重试, which reads the same page again (no second error card above it).
                if !model.loading && model.pagination.hasMore && (model.error == nil || !model.pagination.members.isEmpty) {
                    samePageEntry(permit: permit, failed: model.error != nil)
                }
            }
          }
          // MP index.wxss:5 .ir-scene padding 0 page-x calc(space-5 + safe-bottom).
          .padding(.horizontal, CYDS.Space.pageX)
          .padding(.bottom, CYDS.Space.x6)
        }
            // pp9 (12-10): MP cy-page-title 邀请记录 is the Liquid large title (std-refs CYLargeTitleHeader).
            // FIN-20-4: with no rows the issue view becomes the MP full-page cy-error (登录 / 重试); with rows it stays inline.
            .environment(\.inviteHistoryIssueFullPage, model.pagination.members.isEmpty)
            .environment(\.inviteHistorySignIn, onSignIn)
            // vf 12-11: MP myinvite.wxss:3 flat `--cy-color-bg-page` (no ambient glow).
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .cyLargeTitle("social.invites.title").cyPushedChrome(domain: .player).privacySensitive()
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
        // MP index.wxss:40 .ir-more: min-height btn-h, margin-top space-3, label size, text secondary.
        return Button { model.start(reader, permit: permit, reset: false) } label: {
            Text(title).cyText(.label, weight: .regular).foregroundStyle(CYDS.Tone.text2)
                .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
        }
            .buttonStyle(.plain)
            .padding(.top, CYDS.Space.x3)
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
    /// MP index.wxss:22 `.ir-card` background `--cy-color-bg-surface-subtle` (rgb 20,20,22 on the dark page); no CYDS tone.
    static let cardFill = MemberVF.rgba(20, 20, 22)
    /// MP index.js:121 `group.rewardText`: +N 积分, else N 人; index.wxss:21 `.ir-group-total` label, text tertiary.
    private func monthTotal(_ month: ProfileInviteRewardReview.Month) -> some View {
        Group {
            if month.displaysPoints, let points = month.earnedPoints {
                Text("u9cde.invite.points \(NSDecimalNumber(decimal: points).stringValue)")
            } else {
                Text("cy.ds.invite.count \(month.loadedMemberCount)")
            }
        }
        .cyText(.label, weight: .regular, monospacedDigit: true)
        .foregroundStyle(CYDS.Tone.text3)
        .accessibilityIdentifier("profile.inviteRewards.month")
    }
    private func memberRow(_ member: SocialInvitedMember) -> some View {
        // MP scene-member-invite-history `.ir-row` (index.wxss:23-37): avatar md, name (body 650) over the status line
        // (label, text secondary); the reward pill top-right and the time under it (caption, text tertiary).
        // a11y-dt r3: at accessibility sizes the pill and time go under the name (same order) instead of
        // squeezing the name to a few letters a line.
        let reward = model.scan?.rewards[String(member.id)]
        return memberColumns {
            HStack(alignment: .center, spacing: CYDS.Space.x3) {
                CYAvatarView(url: member.avatar.flatMap { URL(string: $0) }, name: member.nickname ?? "—", size: .md)
                    .accessibilityHidden(true) // G6-a11y: the row already reads the name; the avatar's label repeated it.
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Group {
                        if let nickname = member.nickname { Text(verbatim: nickname) }
                        else { Text("profile.inviteHistory.nicknameUnknown") }
                    }
                    .cyText(.body, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                    // MP index.js:114-116 statusText.
                    Text(LocalizedStringKey(reward != nil ? "social.invites.earned"
                        : model.scan?.isComplete == true ? "social.invites.pending" : "social.invites.synchronizing"))
                        .cyText(.label, weight: .regular)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: CYDS.Space.x2) }
            VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: CYDS.Space.x2) {
                // MP index.wxss:35-36 `.ir-pill`: 6rpx × space-3 padding, pill, status-neutral-soft; `.ir-reward` label 650 tertiary.
                Group {
                    if let reward { Text("u9cde.invite.points \(NSDecimalNumber(decimal: reward.points).stringValue)") }
                    else { Text(LocalizedStringKey(model.scan?.isComplete == true ? "vfMember.myinvite.locked" : "vfMember.myinvite.issuing")) }
                }
                .cyText(.label, weight: .semibold, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text3)
                .padding(.vertical, MemberVF.rpx(6)) // MP index.wxss:35 .ir-pill padding 6rpx
                .padding(.horizontal, CYDS.Space.x3)
                .background(MemberVF.rgba(145, 145, 145, 0.16), in: Capsule()) // MP tokens.wxss:248 status-neutral-soft
                // MP index.wxss:32 `.ir-time` caption, text tertiary (shortTime; 邀请时间暂未记录 when absent).
                Group {
                    if let time = member.createdAt, !time.isEmpty { Text(verbatim: WalletPointsShortTime.text(time, locale: locale)) }
                    else { Text("social.invites.timeUnknown") }
                }
                .cyText(.caption, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text3)
            }
        }
        // MP index.wxss:23 `.ir-row` min-height 152rpx, padding space-4.
        .padding(CYDS.Space.x4)
        .frame(maxWidth: .infinity, minHeight: MemberVF.rpx(152), alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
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
