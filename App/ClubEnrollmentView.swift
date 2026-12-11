import SwiftUI
import UIKit

struct ClubEnrollmentProfileContext {
    let reader: any SocialAccountReading
    let squareReader: any SquareReading
    var actions: SocialActionCoordinator? = nil
}
private struct ClubEnrollmentProfileKey: EnvironmentKey {
    static let defaultValue: ClubEnrollmentProfileContext? = nil
}
extension EnvironmentValues {
    var clubEnrollmentProfile: ClubEnrollmentProfileContext? {
        get { self[ClubEnrollmentProfileKey.self] }
        set { self[ClubEnrollmentProfileKey.self] = newValue }
    }
}

/// Replacing a reader or its authorization creates a new page-scoped reader.
@MainActor struct ClubEnrollmentHostContext: @preconcurrency Equatable, @preconcurrency Hashable {
    let clubID: Int
    let focusTopicID: Int?
    let identity: ClubReadIdentity?
    let accessID: ObjectIdentifier
    let authorization: UUID?
    let namespace: String
    let realm: String
    let configured: Bool
    let profileID: ObjectIdentifier?
    let profileIdentity: SocialAccountIdentity?
    let profileRevision: UInt64?
    let profileConfigured: Bool
    let squareID: ObjectIdentifier?
    let squareScope: UUID?
    init(clubID: Int, focusTopicID: Int?, identity: ClubReadIdentity?, access: any ClubGovernanceAccess,
         profile: ClubEnrollmentProfileContext?) {
        self.clubID = clubID; self.focusTopicID = focusTopicID; self.identity = identity
        accessID = ObjectIdentifier(access); authorization = access.authorizationGeneration
        namespace = access.storageNamespace; realm = access.journalRealm; configured = access.isConfigured
        profileID = profile.map { ObjectIdentifier($0.reader) }; profileIdentity = profile?.reader.identity
        profileRevision = profile?.reader.presentationRevision; profileConfigured = profile?.reader.isConfigured == true
        squareID = profile.map { ObjectIdentifier($0.squareReader) }; squareScope = profile?.squareReader.scope
    }
    var permitsProfile: Bool {
        identity?.isSignedIn == true && profileConfigured && profileID != nil && squareID != nil &&
            profileIdentity?.accountID == identity?.accountID && profileIdentity?.epoch == identity?.epoch
    }
}

@MainActor struct ClubEnrollmentView: View {
    let clubID: Int
    var focusTopicID: Int? = nil
    let identity: ClubReadIdentity?
    let access: any ClubGovernanceAccess
    let coordinator: ClubGovernanceCoordinator
    @Environment(\.clubEnrollmentProfile) private var profile
    var body: some View {
        let context = ClubEnrollmentHostContext(clubID: clubID, focusTopicID: focusTopicID, identity: identity, access: access, profile: profile)
        ClubEnrollmentContent(clubID: clubID, focusTopicID: focusTopicID, identity: identity,
                              access: access, coordinator: coordinator, host: context).id(context)
    }
}

/// Club-wide roster. Financial actions are intentionally absent from roster rows.
@MainActor private struct ClubEnrollmentContent: View {
    let clubID: Int
    let identity: ClubReadIdentity?
    let access: any ClubGovernanceAccess
    let coordinator: ClubGovernanceCoordinator
    @Environment(\.clubEnrollmentProfile) private var profile
    @State private var reader: ClubEnrollmentReader
    let host: ClubEnrollmentHostContext
    let focusTopicID: Int?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @QuestifyReduceMotion private var reduceMotion
    @StateObject private var navigation = ClubEnrollmentNavigation()
    private var liveHost: ClubEnrollmentHostContext {
        .init(clubID: clubID, focusTopicID: focusTopicID, identity: identity, access: access, profile: profile)
    }
    init(clubID: Int, focusTopicID: Int?, identity: ClubReadIdentity?, access: any ClubGovernanceAccess, coordinator: ClubGovernanceCoordinator, host: ClubEnrollmentHostContext) {
        self.clubID = clubID; self.identity = identity; self.access = access; self.coordinator = coordinator
        self.host = host; self.focusTopicID = focusTopicID
        _reader = State(initialValue: ClubEnrollmentReader(clubID: clubID, focusTopicID: focusTopicID, access: access))
    }
    var body: some View {
        ScrollView {
            // vf 12-11 (MP enroll wxss): team cards 24 rpx apart (`.team` margin-bottom space-3) on the black page.
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x3) {
                // mp-club r3 (MP enroll wxml:17-20): the sub line comes first, then 正在更新报名名册…, then the stale error.
                if host == liveHost, scenePhase == .active, reader.isCurrentAccess, identity == reader.identity, identity == access.identity, reader.hasLoaded {
                    // Mini-program sub line: 「俱乐部名 · N 个团」 (俱乐部名 falls back to 我的俱乐部); MP enroll wxml:17 has no escrow note.
                    // Plain page sub line under the title (MP `.sub`), not a card row that reads like a disabled field.
                    subLine
                        .padding(.horizontal, CYDS.Space.pageX)
                        .accessibilityIdentifier("club.enroll.headerLine")
                }
                if reader.confirmingRosterPermission {
                    // MP enroll wxml: permissionState === 'loading', before the roster read starts.
                    CYSkeleton(variant: .row, label: "club.pp2.enroll.checkingPermission")
                        .accessibilityIdentifier("club.enroll.permission")
                        .padding(.horizontal, CYDS.Space.pageX)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else if reader.loading, reader.hasLoaded {
                    // CLB-r9-enroll-01 (MP enroll wxml:18): a refresh over a loaded roster says 正在更新报名名册… and keeps it.
                    // vf 12-11 (MP `.refreshing`): a centred elevated pill, 8 / 24 rpx padding, caption tertiary text.
                    Text("club.enroll.refreshing")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .padding(.vertical, CYDS.Space.x1)
                        .padding(.horizontal, CYDS.Space.x3)
                        .background(CYDS.Tone.card, in: Capsule())
                        .frame(maxWidth: .infinity)
                        .accessibilityAddTraits(.updatesFrequently)
                        .accessibilityIdentifier("club.enroll.refreshing")
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else if reader.loading {
                    // MP enroll wxml: teamsState === 'loading' after permission is ready. 正在加载报名名册.
                    CYSkeleton(variant: .row, label: "club.enroll.loading")
                        .accessibilityIdentifier("club.enroll.loading")
                        .padding(.horizontal, CYDS.Space.pageX)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
                if let issue = reader.failure { failureSection(issue) }
                if host == liveHost, scenePhase == .active, reader.isCurrentAccess, identity == reader.identity, identity == access.identity, reader.hasLoaded {
                    if reader.teams.isEmpty {
                        // MP enroll wxml:30 cy-empty fill lg kind=empty: the empty art (520 rpx), 还没有城市定向团, the club
                        // name as its sub line, and the solid 返回 CTA — on the page, not in a card.
                        ContentUnavailableView {
                            Label { Text("club.enroll.emptyTeams").accessibilityIdentifier("club.enroll.emptyTeams") } icon: {
                                CYEmptyIllustration(kind: .generic, size: ClubMP.rpx(520) / 1.2)
                            }
                        } description: {
                            if let name = reader.clubName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
                                Text(verbatim: name)
                            }
                        } actions: { CYStateActions {
                            Button { dismiss() } label: { Text("action.back") }
                                .buttonStyle(.cy(.primary))
                                .accessibilityIdentifier("club.enroll.emptyBack")
                        } }
                        .frame(maxWidth: .infinity)
                    }
                    ForEach(reader.teams) { team in
                        // vf 12-11 (MP enroll wxss `.team`): bg-elevated, radius-lg, clipped; the head carries its own
                        // space-4 padding and the open body sits under a full-width hairline with space-4 sides.
                        VStack(alignment: .leading, spacing: 0) {
                            Button { Task { if canRead { await reader.toggle(topicID: team.id) } } } label: {
                                teamHeader(team)
                                    .padding(CYDS.Space.x4)
                            }
                            // Sweep 1300a48db d4-enroll: the row read as tint-blue text; titles stay primary, meta secondary.
                            // MP `.team-head--pressed`: scale .99.
                            .buttonStyle(CYPressScaleStyle(scale: 0.99))
                            .tint(CYDS.Tone.text)
                            .disabled(reader.loading)
                            .accessibilityValue(Text(reader.expanded.contains(team.id) ? "club.enroll.expanded" : "club.enroll.collapsed"))
                            .accessibilityIdentifier("club.enroll.team.\(team.id)")
                            if reader.expanded.contains(team.id) {
                                Divider().overlay(CYDS.Tone.hairline)
                                VStack(alignment: .leading, spacing: 0) { detail(team) }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, CYDS.Space.x4)
                                    .padding(.bottom, CYDS.Space.x1)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                        .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                        .padding(.horizontal, CYDS.Space.pageX)
                    }
                }
            }
            .padding(.top, CYDS.Space.x1)
            // MP `.page` padding-bottom: space-5 (48 rpx) + safe area.
            .padding(.bottom, CYDS.Space.x6)
        }
        .socialLiquidCanvas()
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: reader.loading)
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: reader.expanded)
        // The enrollment UI test addresses navigationBars["Enrollment roster"].
        // That bar title is the one screen title; a second hero would duplicate it.
        .navigationTitle("club.enroll.title").navigationBarTitleDisplayMode(.inline)
        .background {
            if let attachment = navigation.attachment {
                ClubEnrollmentLifetime {
                    if navigation.depart(attachment) { reader.invalidatePresentation() }
                }.frame(width: 0, height: 0).id(attachment)
            }
            if let item = navigation.item {
                ClubEnrollmentDestinationOwner(item: item, owner: navigation,
                    source: { currentSource(item.source) }, didClose: { closed(item) }) {
                        destination(item)
                            .cyPushedChrome()
                    }.id(item.id)
            }
        }
        .onChange(of: liveHost) { _, _ in
            if let attachment = navigation.attachment { _ = navigation.depart(attachment) }
            reader.invalidatePresentation()
        }
        .onChange(of: reader.presentationRevision) { _, _ in navigation.retire() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { navigation.retire(); navigation.pauseReturnRead(); reader.invalidatePresentation() }
            else { Task { await activateAndReturn() } }
        }
        .onAppear { navigation.appear(); Task { await activateAndReturn() } }
        .accessibilityIdentifier("club.enroll.screen")
        .refreshable { await refreshVisible() }
        .task(id: host) { await activateAndReturn() }
        .onDisappear { reader.suspend() }
        .onDisappear { navigation.hide(); navigation.pauseReturnRead() }
    }
    private var canRead: Bool { host == liveHost && navigation.visible && scenePhase == .active }
    @MainActor private func refreshVisible() async {
        guard canRead, !Task.isCancelled else { return }
        if navigation.hasPendingReturn { await readReturnedRoster() }
        else { await reader.refresh() }
    }
    @MainActor private func activateAndReturn() async {
        guard host == liveHost, navigation.visible, scenePhase == .active else { return }
        await reader.activate(identity: identity)
        guard host == liveHost, navigation.visible, scenePhase == .active, !Task.isCancelled else { return }
        await readReturnedRoster()
    }
    @MainActor private func readReturnedRoster() async {
        await navigation.refreshReturn(using: reader, active: { scenePhase == .active }, isCurrent: { host == liveHost })
    }
    private func source(topicID: Int, registrant: ClubEnrollmentRegistrant) -> ClubEnrollmentNavigation.Source? {
        guard host == liveHost else { return nil }
        return .init(host: host, reader: reader, access: access, topicID: topicID, registrant: registrant)
    }
    private func currentSource(_ expected: ClubEnrollmentNavigation.Source) -> ClubEnrollmentNavigation.Source? {
        source(topicID: expected.topicID, registrant: expected.registrant)
    }
    private func open(_ kind: ClubEnrollmentNavigation.Kind, source: ClubEnrollmentNavigation.Source?) {
        navigation.open(kind, source: source, current: source.flatMap { currentSource($0) }, active: scenePhase == .active)
    }
    private func closed(_ item: ClubEnrollmentNavigation.Item) {
        guard let kind = navigation.closed(item, source: currentSource(item.source)) else { return }
        if kind == .checkin { Task { await activateAndReturn() } }
    }
    @ViewBuilder private func destination(_ item: ClubEnrollmentNavigation.Item) -> some View {
        if navigation.current(item, source: currentSource(item.source)), scenePhase == .active {
            switch item.kind {
            case .profile:
                if let profile, let memberID = item.source.registrant.memberID {
                    SocialPublicProfileView(memberID: memberID, reader: profile.reader,
                        squareReader: profile.squareReader, actions: profile.actions,
                        isCurrent: { scenePhase == .active && navigation.current(item, source: currentSource(item.source)) })
                }
            case .checkin:
                ClubGovernanceReadView(operation: .checkin,
                    scope: .init(clubID: clubID, registrationID: item.source.registrant.id),
                    identity: identity, access: access, coordinator: coordinator)
            }
        } else { Color.clear }
    }
    private func teamHeader(_ team: ClubEnrollmentTeam) -> some View {
        let expanded = reader.expanded.contains(team.id)
        // vf 12-11 (MP enroll wxss `.team-name` / `.team-meta`): title-size (36 rpx) 600 primary, then the body-size
        // tertiary 「日期 · 已报名 N 人」 12 rpx below.
        let text = VStack(alignment: .leading, spacing: ClubMP.rpx(12)) {
            title(team.name, fallback: "club.enroll.unnamedTeam")
                .cyText(.sectionTitle, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                signupLine(team)
                VStack(alignment: .leading, spacing: CYSpacing.xs) { signupLine(team) }
            }
        }
        // MP `.team-arrow`: cy-icon arrow-right 32 rpx in the placeholder colour, turned down when closed and up when open.
        let arrow = Image(systemName: "chevron.right")
            .cyText(.cardTitle, weight: .semibold)
            .foregroundStyle(CYDS.Tone.text3)
            .rotationEffect(.degrees(expanded ? -90 : 90))
            .accessibilityHidden(true)
        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    cover(team)
                    text
                    arrow
                }
            } else {
                // MP `.team-head`: align-items center; `.team-main` has space-3 sides.
                HStack(alignment: .center, spacing: CYDS.Space.x3) {
                    cover(team)
                    text
                    Spacer(minLength: 0)
                    arrow
                }
            }
        }
        .cyHaptic(.selection, trigger: expanded)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
    private func cover(_ team: ClubEnrollmentTeam) -> some View {
        Group {
            if let image = team.image { SquareImage(source: image) }
            // Round 2 MP asset: `team.imgUrl || '/images/route_city_cover.png'` (enroll wxml:37).
            else { MPAsset.BannerCover.routeCityCover.resizable().scaledToFill() }
        }
        // vf 12-11 (MP `.team-cover`): 200 rpx square, radius-sm (16 rpx).
        .frame(width: ClubMP.rpx(200), height: ClubMP.rpx(200))
        .clipShape(RoundedRectangle(cornerRadius: ClubMP.rpx(16), style: .continuous))
        .accessibilityHidden(true)
    }
    private func signupLine(_ team: ClubEnrollmentTeam) -> some View {
        HStack(spacing: CYSpacing.xs) {
            // r4 · MC-25 / handbook dates: 「11月15日 周六」, not 2026-11-15 (unparseable source text stays as sent).
            title(team.date.map { ClubR4Date.day($0, locale: locale) }, fallback: "club.enroll.dateUnknown")
            Text(verbatim: "·").accessibilityHidden(true)
            // Source team-meta: 已报名 N 人, or 已报名 — when the count is unknown.
            if let count = team.signupCount, count >= 0 { Text("u9cde.clubEnroll.signups \(count)").monospacedDigit() }
            else { Text("club.enroll.signups"); Text("club.enroll.unknown") }
        }
        .cyText(.bodyCompact)
        .foregroundStyle(CYDS.Tone.text3)
        .fixedSize(horizontal: false, vertical: true)
    }
    /// MP enroll wxml:26 cy-error 报名名册加载失败 · 重新加载 on a first read that failed; a failure over a
    /// loaded roster keeps the wxml:19 inline 报名名册暂未更新 · 重试更新 form below.
    @ViewBuilder private func failureSection(_ issue: ClubGovernanceFailure) -> some View {
        if !reader.hasLoaded, ClubEnrollmentReader.failureTitle(for: issue) != nil {
            // mp-states r3: MP enroll wxml:12-13 cy-error denied (fill, size lg, retry="" → back only): one full state,
            // no retry row; the system back button leaves the page. vf 12-11: drawn on the page, not in a card.
            ContentUnavailableView {
                Label("club.enroll.denied", systemImage: "lock")
                    .accessibilityIdentifier("club.enroll.deniedTitle")
            } description: {
                Text(LocalizedStringKey(issue.localizationKey))
            }
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("club.enroll.denied")
        } else if !reader.hasLoaded, Self.isLoadFailure(issue) {
            // vf 12-11 (MP cy-error load-failure): title, sub and the solid 重新加载 pill on the page, not in a card.
            Group {
                ContentUnavailableView {
                    // MP enroll wxml:26-27: a network failure reads 网络连接失败; a business failure 报名名册加载失败.
                    if ClubOpsNetworkFailureClassifier.kind(issue) == .network {
                        Label("clubR8b.notify.networkFailed", systemImage: "wifi.exclamationmark")
                    } else {
                        Label("club.enroll.loadFailed", systemImage: "exclamationmark.triangle")
                    }
                } description: {
                    if let message = issue.message { Text(verbatim: message) } else { Text(LocalizedStringKey(issue.localizationKey)) }
                } actions: { CYStateActions {
                    Button("club.enroll.retry") { Task { await refreshVisible() } }
                        .buttonStyle(.cy(.secondary))
                        .disabled(reader.loading)
                        .accessibilityIdentifier("club.enroll.loadRetry")
                } }
                .accessibilityIdentifier("club.enroll.loadFailed")
            }
            .frame(maxWidth: .infinity)
        } else {
            CYGroupedSectionCard {
                if reader.hasLoaded {
                    Label {
                        Text("club.enroll.stale")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle").foregroundStyle(CYColor.warningText)
                    }
                    .accessibilityIdentifier("club.enroll.stale")
                }
                // Core's denied title is a Chinese literal; show the localized equivalent.
                if ClubEnrollmentReader.failureTitle(for: issue) != nil {
                    Text("club.enroll.denied")
                        .cyText(.cardTitle)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("club.enroll.deniedTitle")
                }
                Label {
                    Text(LocalizedStringKey(issue.localizationKey))
                } icon: {
                    Image(systemName: "exclamationmark.circle").foregroundStyle(CYColor.dangerText)
                }
                if let message = issue.message {
                    Text(verbatim: message)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // A Settings-style row action.
                Button {
                    Task { await refreshVisible() }
                } label: {
                    // mp-club r3 (MP enroll wxml:20): over a loaded roster the inline error's action is 重试更新.
                    Label(reader.hasLoaded ? "club.enroll.retryUpdate" : "club.enroll.retry", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.cy(.secondary))
                .disabled(reader.loading)
            }
        }
    }
    /// Server, decoding and unknown read failures; sign-in, permission and stale-target issues keep their own copy.
    private static func isLoadFailure(_ issue: ClubGovernanceFailure) -> Bool {
        switch issue {
        case .rejected, .unknown, .malformed, .conflict: return true
        default: return false
        }
    }
    @ViewBuilder private func detail(_ team: ClubEnrollmentTeam) -> some View {
        if reader.detailLoading.contains(team.id) {
            CYSkeleton(variant: .row, label: "club.enroll.detailLoading")
                .padding(.vertical, CYDS.Space.x3)
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        }
        if let issue = reader.detailFailures[team.id], reader.rosters[team.id] == nil, Self.isLoadFailure(issue) {
            // MP enroll wxml:48-49 cy-error 报名详情加载失败 (a network failure: 网络连接失败) · 重试 inside the expanded team.
            ContentUnavailableView {
                if ClubOpsNetworkFailureClassifier.kind(issue) == .network {
                    Label("clubR8b.notify.networkFailed", systemImage: "wifi.exclamationmark")
                } else {
                    Label("club.enroll.detailFailed", systemImage: "exclamationmark.triangle")
                }
            } description: {
                if let message = issue.message { Text(verbatim: message) }
            } actions: { CYStateActions {
                // vf 12-11: MP `.cy-error-retry` is a solid pill; native keeps secondary (v3 §5: one primary per screen, teams can fail together).
                Button("club.enroll.detailRetry") { Task { if canRead { await reader.loadDetail(topicID: team.id) } } }
                    .buttonStyle(.cy(.secondary))
                    .disabled(reader.detailLoading.contains(team.id))
                    .accessibilityIdentifier("club.enroll.retry.\(team.id)")
            } }
        } else if let issue = reader.detailFailures[team.id] {
            if reader.rosters[team.id] != nil {
                Text("club.enroll.stale").font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Text(LocalizedStringKey(issue.localizationKey))
                .fixedSize(horizontal: false, vertical: true)
            Button {
                Task { if canRead { await reader.loadDetail(topicID: team.id) } }
            } label: {
                Label("club.enroll.retry", systemImage: "arrow.clockwise")
            }
            .disabled(reader.detailLoading.contains(team.id))
            .accessibilityIdentifier("club.enroll.retry.\(team.id)")
        }
        if let roster = reader.rosters[team.id] {
            // vf 12-11 (MP enroll wxml:52-55 `.team-summary`): one line 「已支付 N 人 · 可退款 N 人 · 截止 …」 (nil stays —).
            VStack(alignment: .leading, spacing: 0) {
                summaryLine(roster)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("club.enroll.paidRefundSummary.\(team.id)")
            }
            .padding(.top, CYDS.Space.x3)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("club.enroll.summary.\(team.id)")
            // CLB-enroll-05: the MP removed the 团状态 row (enroll/index.js teamStatusText is gone).
            // CLB-enroll-01: MP C-13 per-session money, matched to the books to the cent (owner only).
            // vf 12-11 (MP `.money`): 8 / 16 rpx padding and a bottom hairline; each `.money-row` 16 rpx tall padding,
            // body-500 label (+ caption tertiary 已取消), caption secondary numbers with the net in primary 600.
            if !roster.sessionMoney.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(roster.sessionMoney) { money in
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                                Group {
                                    if let label = money.label { Text(verbatim: label).lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1) } else { Text("club.enroll.money.session") }
                                }
                                .cyText(.bodyCompact, weight: .medium)
                                .foregroundStyle(CYDS.Tone.text)
                                if money.cancelled { Text("club.enroll.money.cancelled").cyText(.caption).foregroundStyle(CYDS.Tone.text3) }
                            }
                            Text("club.enroll.money.line \(ClubMoneyText.twoDecimals(money.paidText)) \(ClubMoneyText.twoDecimals(money.refundedText)) \(ClubMoneyText.twoDecimals(money.netText))")
                                .cyText(.caption)
                                .monospacedDigit()
                                .foregroundStyle(CYDS.Tone.text2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, CYDS.Space.x2)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("club.enroll.money.\(money.id)")
                    }
                }
                .padding(.top, CYDS.Space.x1)
                .padding(.bottom, CYDS.Space.x2)
                Divider().overlay(CYDS.Tone.hairline)
            }
            if roster.tickets.isEmpty {
                // MP wxml:63 cy-empty size sm: caption 500 tertiary, centred, 16 / 24 rpx padding.
                inlineEmpty("club.enroll.emptyTickets")
            }
            // MP enroll js:421-422 (hideEmpty): once any ticket has signups, tickets with none are not listed.
            let tickets = visibleTickets(roster.tickets)
            ForEach(tickets) { ticket in
                // vf 12-11 (MP `.ticket`): 24 rpx vertical padding, hairline between tickets (none after the last).
                VStack(alignment: .leading, spacing: 0) {
                    // Mini-program ticket row: name left, 「已报名 / 上限」 as one right-aligned fraction.
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .center, spacing: ClubMP.rpx(20)) {
                            ticketTitle(ticket)
                            Spacer(minLength: 0)
                            capacity(ticket)
                        }
                        VStack(alignment: .leading, spacing: CYSpacing.xs) {
                            ticketTitle(ticket)
                            capacity(ticket)
                        }
                    }
                    if ticket.registrants.isEmpty {
                        inlineEmpty("club.enroll.emptyRegistrants")
                    } else {
                        // MP `.regs` 18 rpx below the ticket line; `.reg + .reg` 16 rpx apart.
                        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                            ForEach(ticket.registrants) { registrant in row(registrant, topicID: team.id) }
                        }
                        .padding(.top, ClubMP.rpx(18))
                    }
                }
                .padding(.vertical, CYDS.Space.x3)
                if ticket.id != tickets.last?.id {
                    Divider().overlay(CYDS.Tone.hairline)
                }
            }
        }
    }
    /// MP enroll wxml:52-55: 已支付 N 人 · 可退款 N 人, then · 截止 … when the deadline is known.
    private func summaryLine(_ roster: ClubEnrollmentRoster) -> Text {
        var line = Text("club.vf.enroll.paid \(roster.paidCount)") + Text(verbatim: " · ")
        if let refundable = roster.refundableCount, refundable >= 0 {
            line = line + Text("club.vf.enroll.refundable \(refundable)")
        } else {
            line = line + Text("club.enroll.refundable") + Text(verbatim: " ") + Text("club.enroll.unknown")
        }
        if let deadline = roster.deadline {
            line = line + Text(verbatim: " · ") + Text("club.vf.enroll.deadline \(LocaleDisplay.civil(deadline, locale: locale))")
        }
        return line
    }
    /// MP cy-empty size sm inside a team: one caption-500 tertiary line, centred, 16 / 24 rpx padding.
    private func inlineEmpty(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .cyText(.caption, weight: .medium)
            .foregroundStyle(CYDS.Tone.text3)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.vertical, CYDS.Space.x2)
            .padding(.horizontal, CYDS.Space.x3)
    }
    private func visibleTickets(_ tickets: [ClubEnrollmentTicket]) -> [ClubEnrollmentTicket] {
        let anySignup = tickets.contains { !$0.registrants.isEmpty }
        return anySignup ? tickets.filter { !$0.registrants.isEmpty } : tickets
    }
    private func ticketTitle(_ ticket: ClubEnrollmentTicket) -> some View {
        title(ticket.name, fallback: "club.enroll.unnamedTicket")
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("club.enroll.ticket.\(ticket.id)")
    }
    /// CLB-r8-enroll-01 (fix-r8-club): MP enroll wxml:70 shows 「n / 上限」 only for a positive totalInventory;
    /// 0 or nil reads 「n 人」.
    private func capacity(_ ticket: ClubEnrollmentTicket) -> some View {
        HStack(spacing: 2) {
            Text(ticket.registrants.count, format: .number)
            if let capacity = ticket.capacity, capacity > 0 {
                Text(verbatim: "/")
                Text(capacity, format: .number)
            } else {
                Text("club.enroll.registrants")
            }
        }
        // vf 12-11 (MP `.ticket-num`): body size, 600, primary, tabular digits.
        .cyText(.bodyCompact, weight: .semibold)
        .foregroundStyle(CYDS.Tone.text)
        .monospacedDigit()
        .fixedSize(horizontal: false, vertical: true)
        // a11y-dt r3 run 41: 「n / 上限」 was read "n slash m" in three pieces; one element "n of m" / "n，共 m".
        .accessibilityElement(children: .combine)
        .modifier(EnrollmentCapacitySpoken(count: ticket.registrants.count, capacity: ticket.capacity))
        .accessibilityIdentifier("club.enroll.capacity.\(ticket.id)")
    }
    @ViewBuilder private func teamStatusText(_ status: Int) -> some View {
        switch status {
        case 0: Text("club.enroll.teamStatus.0")
        case 1: Text("club.enroll.teamStatus.1")
        case 2: Text("club.enroll.teamStatus.2")
        default: Text(verbatim: "—").accessibilityLabel(PageTemplateVoiceOver.spoken(optional: nil))
        }
    }
    private func fact(_ title: LocalizedStringKey, value: some View) -> some View {
        ViewThatFits(in: .horizontal) {
            LabeledContent(title) { value }
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text(title).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                value
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    @ViewBuilder private func row(_ registrant: ClubEnrollmentRegistrant, topicID: Int) -> some View {
        let source = source(topicID: topicID, registrant: registrant)
        // Mini-program registrant row: avatar + name (opens profile) left, check-in status (opens detail) right.
        let wide = !dynamicTypeSize.isAccessibilitySize
        Group {
            if wide {
                // vf 12-11 (MP `.reg`): min-height 88 rpx, 12 rpx vertical padding; the check-in word 16 rpx from the edge.
                HStack(spacing: CYDS.Space.x2) {
                    profileControl(registrant, source: source)
                    Spacer(minLength: CYDS.Space.x2)
                    checkinControl(registrant, source: source)
                        .padding(.trailing, CYDS.Space.x2)
                }
                .padding(.vertical, ClubMP.rpx(12))
                .frame(minHeight: ClubMP.rpx(88))
            } else {
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    profileControl(registrant, source: source)
                    checkinControl(registrant, source: source)
                }
            }
        }
        .disabled(source == nil || navigation.item != nil)
    }
    /// CLB-enroll-02 (fix-r8-club): MP enroll wxml:75 `reg-l bindtap="goCheckinDetail"`: the person opens 核销详情
    /// (报名与退款), the same destination as the status chip; the roster no longer opens the public profile.
    @ViewBuilder private func profileControl(_ registrant: ClubEnrollmentRegistrant, source: ClubEnrollmentNavigation.Source?) -> some View {
        Button { open(.checkin, source: source) } label: { attendee(registrant) }
            .buttonStyle(CYPressScaleStyle())
            // G6-a11y: one VoiceOver stop per person; the check-in status chip (same destination) is read as this value.
            .accessibilityValue(Text(checkinKey(registrant)))
            .accessibilityIdentifier("club.enroll.profile.\(registrant.id)")
    }
    private func checkinControl(_ registrant: ClubEnrollmentRegistrant, source: ClubEnrollmentNavigation.Source?) -> some View {
        Button { open(.checkin, source: source) } label: { checkinChip(registrant) }
            .buttonStyle(CYPressScaleStyle())
            .accessibilityHidden(true)  // G6-a11y: duplicate of the person button, which speaks this status as its value
            .accessibilityIdentifier("club.enroll.checkin.\(registrant.id)")
    }
    private func checkinKey(_ registrant: ClubEnrollmentRegistrant) -> LocalizedStringKey {
        switch registrant.checkin {
        case .done: return "club.enroll.checkin.done"
        case .pending: return "club.enroll.checkin.pending"
        case .unknown: return "club.enroll.checkin.unknown"
        }
    }
    private func checkinChip(_ registrant: ClubEnrollmentRegistrant) -> some View {
        let key: LocalizedStringKey
        let tint: Color
        switch registrant.checkin {
        // a11y-dt r3 run 41: system .green / .orange text measured ~2:1 on white; the CY text tokens keep ≥ 4.5:1.
        // vf 12-11 (MP `.reg-checkin--*`): the caption word alone, success / warning / tertiary, no glyph.
        case .done: key = "club.enroll.checkin.done"; tint = CYColor.successText
        case .pending: key = "club.enroll.checkin.pending"; tint = CYColor.warningText
        case .unknown: key = "club.enroll.checkin.unknown"; tint = CYDS.Tone.text3
        }
        return Text(key)
            .cyText(.caption)
            .foregroundStyle(tint)
            .cyTextSwap(value: registrant.checkin)
    }
    private func attendee(_ value: ClubEnrollmentRegistrant) -> some View {
        HStack(spacing: 0) {
            // Round 2 MP asset: `r.avatar || '/images/d_profile.png'` (enroll wxml:76).
            Group {
                if let avatar = value.avatar { SquareImage(source: avatar) }
                else { MPAsset.AvatarDefault.dProfile.resizable().scaledToFill() }
            }
            // vf 12-11 (MP `.reg-ava`): 56 rpx circle.
            .frame(width: ClubMP.rpx(56), height: ClubMP.rpx(56))
            .clipShape(Circle())
            .accessibilityHidden(true)
            // MP `.reg-name`: label size, body-text colour, 14 rpx from the avatar.
            title(value.nickname, fallback: "club.enroll.player")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, ClubMP.rpx(14))
        }
    }
    /// The team total is a real count: 0 stays 0.
    @ViewBuilder private var subLine: some View {
        let name = reader.clubName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        Group {
            if name.isEmpty { Text("u9cde.clubEnroll.subLineMine \(reader.teams.count)") }
            else { Text("u9cde.clubEnroll.subLine \(name) \(reader.teams.count)") }
        }
        // vf 12-11 (MP `.sub`): label size, `--cy-text-secondary` (= tertiary).
        .cyText(.meta)
        .monospacedDigit()
        .foregroundStyle(CYDS.Tone.text3)
        .fixedSize(horizontal: false, vertical: true)
    }
    @ViewBuilder private func title(_ text: String?, fallback: LocalizedStringKey) -> some View {
        if let text { Text(verbatim: text) } else { Text(fallback) }
    }
    /// Nil is the catalog em dash. A real count, including 0, keeps its digits.
    @ViewBuilder private func number(_ count: Int?) -> some View {
        if let count, count >= 0 { Text(count, format: .number).monospacedDigit() } else { Text("club.enroll.unknown") }
    }
}

/// Speaks a positive-capacity ticket as "n of m"; without a capacity the visible 「n 人」 already reads well.
private struct EnrollmentCapacitySpoken: ViewModifier {
    let count: Int
    let capacity: Int?
    func body(content: Content) -> some View {
        if let capacity, capacity > 0 {
            content.accessibilityLabel(Text("a11y.value.ofTotal \(count) \(capacity)"))
        } else {
            content
        }
    }
}

@MainActor final class ClubEnrollmentNavigation: ObservableObject {
    enum Kind: Equatable { case profile, checkin }
    struct Source: Equatable {
        let host: ClubEnrollmentHostContext
        let revision: UInt64
        let topicID: Int
        let roster: ClubEnrollmentRoster
        let registrant: ClubEnrollmentRegistrant
        @MainActor init?(host: ClubEnrollmentHostContext, reader: ClubEnrollmentReader, access: any ClubGovernanceAccess,
                         topicID: Int, registrant: ClubEnrollmentRegistrant) {
            guard host.configured, host.identity?.isSignedIn == true,
                  reader.usesAccess(access), host.accessID == ObjectIdentifier(access),
                  host.identity == access.identity, host.authorization == access.authorizationGeneration,
                  host.namespace == access.storageNamespace, host.realm == access.journalRealm,
                  host.identity == reader.identity, host.clubID == reader.clubID, reader.isCurrentAccess,
                  reader.hasLoaded, !reader.loading, reader.failure == nil,
                  reader.teams.filter({ $0.id == topicID }).count == 1, reader.expanded.contains(topicID),
                  !reader.detailLoading.contains(topicID), reader.detailFailures[topicID] == nil,
                  let roster = reader.rosters[topicID], roster.clubID == host.clubID, roster.topicID == topicID,
                  roster.tickets.flatMap(\.registrants).filter({ $0.id == registrant.id }).count == 1,
                  roster.tickets.flatMap(\.registrants).contains(registrant) else { return nil }
            self.host = host; revision = reader.presentationRevision; self.topicID = topicID
            self.roster = roster; self.registrant = registrant
        }
    }
    struct Item: Identifiable {
        let id = UUID()
        let attachment: UUID
        let source: Source
        let kind: Kind
    }
    struct ReturnRead: Equatable {
        let id = UUID()
        let request: UUID
        let attachment: UUID
    }
    @Published private(set) var pendingReturn: UUID?
    @Published private(set) var returnRead: ReturnRead?
    var hasPendingReturn: Bool { pendingReturn != nil }
    @Published private(set) var item: Item?
    @Published private(set) var isPresented = false
    @Published private(set) var visible = false
    @Published private(set) var attachment: UUID?
    func appear() { visible = true; if attachment == nil { attachment = UUID() } }
    func hide() { visible = false }
    @discardableResult func depart(_ expected: UUID) -> Bool {
        guard attachment == expected else { return false }
        visible = false; attachment = nil; pendingReturn = nil; returnRead = nil; retire(); return true
    }
    func open(_ kind: Kind, source: Source?, current: Source?, active: Bool) {
        guard visible, active, let attachment, item == nil, let source, source == current else { return }
        if kind == .profile { guard source.host.permitsProfile, (source.registrant.memberID ?? 0) > 0 else { return } }
        item = .init(attachment: attachment, source: source, kind: kind); isPresented = true
    }
    func current(_ expected: Item, source: Source?) -> Bool {
        item?.id == expected.id && attachment == expected.attachment && expected.source == source
    }
    func binding(_ expected: Item, source: @escaping () -> Source?) -> Binding<Bool> {
        Binding(get: { self.isPresented && self.current(expected, source: source()) }, set: { shown in
            guard !shown, self.current(expected, source: source()) else { return }
            self.isPresented = false
        })
    }
    func closed(_ expected: Item, source: Source?) -> Kind? {
        guard !isPresented, current(expected, source: source) else { return nil }
        let kind = expected.kind; retire()
        if kind == .checkin { pendingReturn = UUID() }
        return kind
    }
    func beginReturnRead(active: Bool) -> ReturnRead? {
        guard visible, active, let attachment, let request = pendingReturn, returnRead == nil else { return nil }
        let ticket = ReturnRead(request: request, attachment: attachment); returnRead = ticket; return ticket
    }
    func finishReturnRead(_ ticket: ReturnRead, completed: Bool) {
        guard returnRead == ticket, attachment == ticket.attachment, pendingReturn == ticket.request else { return }
        returnRead = nil
        if completed { pendingReturn = nil }
    }
    func pauseReturnRead() { returnRead = nil }
    func refreshReturn(using reader: ClubEnrollmentReader, active: () -> Bool, isCurrent: () -> Bool) async {
        guard visible, active(), isCurrent(), !Task.isCancelled, let ticket = beginReturnRead(active: true) else { return }
        let completed = reader.completedRefreshRevision
        await reader.refresh()
        finishReturnRead(ticket, completed: visible && active() && isCurrent() && !Task.isCancelled && reader.completedRefreshRevision > completed)
    }
    func retire(_ expected: Item) { if item?.id == expected.id { retire() } }
    func retire() { item = nil; isPresented = false }
}

@MainActor private struct ClubEnrollmentDestinationOwner<Content: View>: View {
    let item: ClubEnrollmentNavigation.Item
    @ObservedObject var owner: ClubEnrollmentNavigation
    let source: () -> ClubEnrollmentNavigation.Source?
    let didClose: () -> Void
    @ViewBuilder let content: () -> Content
    var body: some View {
        Color.clear.frame(width: 0, height: 0)
            .onChange(of: owner.isPresented) { _, shown in if !shown { didClose() } }
            .navigationDestination(isPresented: owner.binding(item, source: source)) {
                content().id(item.id)
                    .onChange(of: owner.current(item, source: source()), initial: true) { _, current in
                        if !current { owner.retire(item) }
                    }
                    .onDisappear { didClose() }
            }
    }
}

@MainActor private struct ClubEnrollmentLifetime: UIViewControllerRepresentable {
    let leave: () -> Void
    func makeUIViewController(context: Context) -> Controller { Controller(leave: leave) }
    func updateUIViewController(_ controller: Controller, context: Context) { controller.leave = leave }
    static func dismantleUIViewController(_ controller: Controller, coordinator: ()) { controller.leave() }
    @MainActor final class Controller: UIViewController {
        var leave: () -> Void
        private var wasAttached = false
        init(leave: @escaping () -> Void) { self.leave = leave; super.init(nibName: nil, bundle: nil) }
        required init?(coder: NSCoder) { fatalError("init(coder:) unavailable") }
        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            if parent != nil { wasAttached = true } else if wasAttached { leave() }
        }
        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            var current: UIViewController? = self
            while let controller = current {
                if controller.isBeingDismissed || controller.isMovingFromParent { leave(); return }
                current = controller.parent
            }
        }
    }
}
