import SwiftUI

/// The public branch never constructs ClubGovernancePermissions or a member action.
/// Profiles reuse the existing public reader with chat/actions intentionally absent.
@MainActor struct ClubPublicRosterView<Reader: ClubReading & ObservableObject>: View {
    let clubID: Int
    @ObservedObject var reader: Reader
    let source: ClubPublicRosterReader?
    let profile: ClubEnrollmentProfileContext?
    let viewerRevision: UInt64
    let isLeaderboard: Bool
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @State private var mode: ClubPublicRosterMode
    @State private var snapshot: ClubPublicRosterSnapshot?
    @State private var snapshotKey: ReadKey?
    @State private var generation: UInt64 = 0
    @State private var loading = false
    @State private var fault: RosterFault?
    @State private var active = true
    @State private var profileTarget: ProfileTarget?
    private struct ReadKey: Equatable {
        let identity: ClubReadIdentity
        let clubID: Int
        let mode: ClubPublicRosterMode
        let revision: UInt64
        let approval: ClubPublicRosterApproval?
    }
    private struct ProfileTarget: Identifiable, Hashable {
        let id = UUID()
        let memberID: Int
        let generation: UInt64
        let identity: ClubReadIdentity
        let profileRevision: UInt64
        let profileReader: ObjectIdentifier
        let squareReader: ObjectIdentifier
        let squareScope: UUID
    }
    init(clubID: Int, reader: Reader, source: ClubPublicRosterReader?, profile: ClubEnrollmentProfileContext?,
         viewerRevision: UInt64, leaderboard: Bool) {
        self.clubID = clubID; self.reader = reader; self.source = source; self.profile = profile
        self.viewerRevision = viewerRevision; isLeaderboard = leaderboard
        _mode = State(initialValue: leaderboard ? .composite : .members)
    }
    private var key: ReadKey { .init(identity: reader.clubIdentity, clubID: clubID, mode: mode, revision: viewerRevision, approval: source?.authorization) }
    private var accepted: ClubPublicRosterSnapshot? {
        guard active, scenePhase == .active, snapshotKey == key, let snapshot, snapshot.club.id == clubID,
              snapshot.identity == reader.clubIdentity, snapshot.mode == mode,
              source?.isCurrent(snapshot) == true else { return nil }
        return snapshot
    }
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var body: some View {
        Group {
            if !reader.clubIdentity.isSignedIn {
                rosterSignInGate
            } else if source?.authorization == nil {
                if isLeaderboard {
                    rosterGate(systemImage: "lock", "clubR8.lb.failed", table: nil)
                } else {
                    rosterGate(systemImage: "lock", "club.members.loadFailed", table: nil)
                }
            } else {
                rosterList
            }
        }
        .socialLiquidCanvas()
        .navigationTitle(rosterNavigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .cyHideTabBar()
        .accessibilityIdentifier("club.publicRoster.root")
        .refreshable { await load() }
        .task(id: key) { active = true; await load() }
        .onChange(of: scenePhase) { _, phase in
            invalidate()
            if phase == .active { active = true; Task { await load() } }
        }
        .onAppear { active = true }
        // A pushed member profile keeps the roster (like the former sheet); leaving the roster itself still resets it.
        .onDisappear { if profileTarget == nil { active = false; invalidate() } }
        // mp-nav r3: MP club/detail index.js:2506 goMemberProfile = navigateTo pages/userinfo/userinfo, so the
        // public profile is a push (system back), not a sheet.
        .navigationDestination(item: $profileTarget) { target in Group {
            if let profile, current(target) {
                SocialPublicProfileView(memberID: target.memberID, reader: profile.reader, squareReader: profile.squareReader,
                                        actions: nil, showsStartChat: false, isCurrent: { current(target) })
            } else { Color.clear.onAppear { profileTarget = nil } }
        }.cyPushedChrome()
        }
        .cyDomainScreen(.player)
    }
    /// Signed out on this pushed page uses the club page line (`index.wxml` loginRequired): 登录后查看俱乐部, button 登录.
    /// The roster is pushed while signed in; after a sign-out or account change it offered no way back (dead end).
    private var rosterSignInGate: some View {
        let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch)
        return ContentUnavailableView {
            Label("club.detail.signIn", systemImage: "person.crop.circle.badge.exclamationmark")
        } actions: { CYStateActions {
            if let signIn {
                Button("mp.common.signIn", action: signIn)
                    .buttonStyle(.cy(.primary))
                    .accessibilityIdentifier("club.publicRoster.signIn")
            }
        } }
    }
    /// Live block title. Members: `成员 · N` once the club is loaded; the board title is already `本团贡献榜 · 本周`.
    private var rosterNavigationTitle: Text {
        if isLeaderboard { return Text("club.detail.leaderboard.title") }
        if let count = accepted?.club.memberCount { return Text("club.detail.membersCount \(count)") }
        return Text("club.members")
    }
    private func rosterGate(systemImage: String, _ message: LocalizedStringKey, table: String?) -> some View {
        ContentUnavailableView {
            Label { Text(message, tableName: table) } icon: { Image(systemName: systemImage) }
        }
    }
    private var rosterList: some View {
        List {
            if isLeaderboard {
                Section {
                    // RANK_TABS: 综合 / 里程 / 完成用时. 配速 is not a live sort.
                    Picker("club.detail.leaderboard.sortTitle", selection: $mode) {
                        Text("club.gov.sort.composite").tag(ClubPublicRosterMode.composite)
                        Text("club.gov.sort.mileage").tag(ClubPublicRosterMode.mileage)
                        Text("club.detail.leaderboard.sort.duration").tag(ClubPublicRosterMode.duration)
                    }
                    .accessibilityIdentifier("club.publicRoster.sort")
                }
            }
            if loading { rosterLoading }
            if fault == .locked { rosterLocked }
            else if fault != nil { rosterError }
            else if let current = accepted { rosterRows(current) }
        }
    }
    private var rosterLoading: some View {
        CYSkeleton(variant: .row, label: "club.loading")
            .accessibilityElement(children: .combine)
    }
    /// Members: 成员列表加载失败 / 网络连接失败, retry 重新加载. Board: 榜单加载失败 plus the live subtitle, retry 重试.
    private var rosterError: some View {
        Section {
            CYSectionFailure(detail: isLeaderboard ? leaderboardFailureDetail : nil) {
                if isLeaderboard {
                    Text("clubR8.lb.failed")
                } else if case .network? = fault {
                    Text("club.topic.director.network")
                } else {
                    Text("club.members.loadFailed")
                }
            } actions: {
                Button { Task { await load() } } label: {
                    if isLeaderboard {
                        Label("action.retry", systemImage: "arrow.clockwise")
                    } else {
                        Label("club.members.reload", systemImage: "arrow.clockwise")
                    }
                }
                .disabled(loading)
            }
            .accessibilityIdentifier("club.publicRoster.error")
        }
    }
    private var leaderboardFailureDetail: Text {
        switch fault {
        case .network?:
            return Text(verbatim: locale.pick("网络异常，榜单加载失败", "Network error. The board failed to load."))
        case .rejected(let message)?:
            let trimmed = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !trimmed.isEmpty { return Text(verbatim: trimmed) }
            return Text(verbatim: locale.pick("榜单没能加载出来", "The board did not load."))
        case .locked?, nil:
            return Text(verbatim: locale.pick("榜单没能加载出来", "The board did not load."))
        }
    }
    /// `canSeeRoster` false inside the member list is 加入俱乐部后可查看成员. The board uses 加入后可看贡献榜.
    private var rosterLocked: some View {
        ContentUnavailableView {
            Label {
                Group {
                    if isLeaderboard { Text("club.detail.leaderboard.locked") }
                    else { Text("club.members.joinToView") }
                }
                .accessibilityIdentifier("club.publicRoster.locked")
            } icon: { Image(systemName: isLeaderboard ? "trophy" : "person.2") }
        }
    }
    /// de13d8e3 overview expand (`#club-member-list`) paints member rows only: no club name, role summary, or 邀请成员.
    @ViewBuilder private func rosterRows(_ current: ClubPublicRosterSnapshot) -> some View {
        Section {
            if current.memberIDs.isEmpty { rosterEmpty }
            ForEach(current.members) { member in
                memberLink(id: member.memberId, nickname: member.nickname, avatar: member.avatar) {
                    memberMeta(member).fixedSize(horizontal: false, vertical: true)
                }
            }
            // Mini `foldLeaderboard`: top 3, a hidden-count gap, then the tail (viewer id is not in the snapshot).
            ForEach(Array(ClubDetailRankingPort.fold(current.ranks.map(\.memberId), me: nil).enumerated()), id: \.offset) { _, row in
                switch row {
                case .gap(let hidden):
                    Text("clubR8.lb.gap \(hidden)").font(.footnote)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("club.publicRoster.rankGap")
                case .member(let rank, let memberID, _):
                    if let member = current.ranks.first(where: { $0.memberId == memberID }) {
                        memberLink(id: member.memberId, nickname: member.nickname, avatar: member.avatar) {
                            rankFacts(rank: rank, member: member)
                        }
                    }
                }
            }
        }
    }
    @ViewBuilder private var rosterEmpty: some View {
        if isLeaderboard {
            ContentUnavailableView {
                Label {
                    Text(LocalizedStringKey("club.publicRoster.emptyRank." + ClubDetailRankingPort.emptyKey(sort: mode.rawValue)), tableName: "ClubPublicRoster")
                        .accessibilityIdentifier("club.publicRoster.empty")
                } icon: { Image(systemName: "trophy") }
            }
        } else {
            ContentUnavailableView {
                Label { Text("club.emptyMembers").accessibilityIdentifier("club.publicRoster.empty") } icon: { Image(systemName: "person.2") }
            }
        }
    }
    /// Live member meta: `Lv.N · 公开资料 · 加入 {joinTime}`. No owner flag on this read, so 创建俱乐部 is not guessed.
    private func memberMeta(_ member: ClubPublicRosterMember) -> Text {
        let profile = Text("club.detail.leaderboard.member.public", tableName: "ClubPublicRoster")
        let head: Text
        if let level = member.levelId, level > 0 {
            head = Text("club.memberLevel \(level)") + Text(verbatim: " · ") + profile
        } else {
            head = profile
        }
        let time = member.joinTime?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if time.isEmpty { return head }
        return head + Text(verbatim: " · ") + Text("club.memberJoined \(time)")
    }
    private func rankFacts(rank: Int, member: ClubPublicRosterRank) -> some View {
        let rankLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))
            : AnyLayout(HStackLayout(spacing: CYSpacing.sm))
        return rankLayout {
            Text(verbatim: String(rank)).monospacedDigit()
            rankValue(member).monospacedDigit()
        }.font(.subheadline)
    }
    /// Live primary: mileage `N.N km`, duration `N小时M分` / `N分`, otherwise `N.N 分`.
    private func rankValue(_ member: ClubPublicRosterRank) -> Text {
        let metric = member.metric(mode)
        if mode == .duration {
            return Text(verbatim: ClubDetailRankingPort.durationText(minutes: metric))
        }
        let number = metric.map { ClubDetailRankingPort.oneDecimal($0) } ?? "—"
        if mode == .mileage { return Text(verbatim: number + " km") }
        return Text(verbatim: String(format: appLocalized("clubR8.lb.points %@", locale: locale), number))
    }
    @ViewBuilder private func memberLink<Detail: View>(id: Int, nickname: String?, avatar: String? = nil, @ViewBuilder detail: () -> Detail) -> some View {
        let trimmed = nickname?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        Button { Task { await load(selecting: id) } } label: {
            HStack {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        if trimmed.isEmpty { Text("clubOpsJN.join.playerFallback", tableName: "ClubOpsJoinNotify") } else { Text(verbatim: trimmed) }
                        detail().font(.subheadline).foregroundStyle(.secondary)
                    }
                } icon: {
                    memberPortrait(avatar, name: trimmed.isEmpty ? String(id) : trimmed)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary).accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
        }
        .foregroundStyle(.primary)
        .disabled(loading || !profileMatches || profileTarget != nil)
        .accessibilityIdentifier("club.publicRoster.member.\(id)")
    }
    private func memberPortrait(_ avatar: String?, name: String) -> some View {
        // Round 2 MP asset: club detail members `item.avatar || '/images/d_profile.png'` (detail wxml:295).
        ClubMPAvatar(url: ClubCloud14HTTPS.url(avatar), name: name, size: .md)
            .accessibilityHidden(true)
    }
    private var profileMatches: Bool {
        guard let profile else { return false }
        return profile.reader.isConfigured && profile.reader.identity.accountID == reader.clubIdentity.accountID &&
            profile.reader.identity.epoch == reader.clubIdentity.epoch
    }
    private func current(_ target: ProfileTarget) -> Bool {
        guard let snapshot = accepted, let profile else { return false }
        return target.identity == reader.clubIdentity && target.generation == generation && snapshot.memberIDs.contains(target.memberID) &&
            profileMatches && profile.reader.presentationRevision == target.profileRevision &&
            ObjectIdentifier(profile.reader) == target.profileReader && ObjectIdentifier(profile.squareReader) == target.squareReader &&
            profile.squareReader.scope == target.squareScope
    }
    private func invalidate() {
        generation &+= 1; snapshot = nil; snapshotKey = nil; profileTarget = nil; loading = false; fault = nil
    }
    private func load(selecting memberID: Int? = nil) async {
        invalidate()
        guard active, scenePhase == .active, let source, source.authorization != nil else { return }
        let operation = generation, expected = key
        loading = true
        defer { if generation == operation { loading = false } }
        do {
            let value = try await source.read(clubID: clubID, mode: mode, isCurrent: {
                active && scenePhase == .active && generation == operation && key == expected
            })
            guard active, scenePhase == .active, generation == operation, key == expected, !Task.isCancelled else { return }
            snapshot = value; snapshotKey = expected
            if let memberID, value.memberIDs.contains(memberID), profileMatches, let profile {
                profileTarget = .init(memberID: memberID, generation: operation, identity: reader.clubIdentity,
                    profileRevision: profile.reader.presentationRevision, profileReader: ObjectIdentifier(profile.reader),
                    squareReader: ObjectIdentifier(profile.squareReader), squareScope: profile.squareReader.scope)
            }
        } catch {
            guard active, generation == operation, key == expected, !Task.isCancelled else { return }
            if let url = error as? URLError, url.code == .cancelled { return }
            snapshot = nil; profileTarget = nil; fault = Self.fault(for: error)
        }
    }
    private static func fault(for error: Error) -> RosterFault {
        if error is URLError { return .network }
        if let failure = error as? ClubReadFailure {
            if case .membershipRequired = failure { return .locked }
            return .rejected(failure.message)
        }
        return .rejected(nil)
    }
}

/// What the live list says when a read fails. A transport error is 网络连接失败 / 网络异常，榜单加载失败.
/// `membershipRequired` is the list's not-visible line, not a load failure.
private enum RosterFault: Equatable {
    case network
    case rejected(String?)
    case locked
}

private enum ClubCloud14HTTPS {
    static func url(_ raw: String?) -> URL? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty,
              let url = URL(string: raw), url.scheme?.lowercased() == "https" else { return nil }
        return url
    }
}

#if DEBUG
// C44's actual club-name fixture only. No roster, reader, profile target or request.
#Preview("C44 · public-roster heading · player") {
    Text(verbatim: "城瘾夜行俱乐部").cyText(.cardTitle)
        .fixedSize(horizontal: false, vertical: true)
        .padding(CYSpacing.pageHorizontal).themeDomain(.player)
}
#Preview("C44 · public-roster heading · merchant") {
    Text(verbatim: "城瘾夜行俱乐部").cyText(.cardTitle)
        .fixedSize(horizontal: false, vertical: true)
        .padding(CYSpacing.pageHorizontal).themeDomain(.merchant)
}
#endif
