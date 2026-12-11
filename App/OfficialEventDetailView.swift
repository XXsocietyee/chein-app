import SwiftUI

/// A readback ticket grants no write authority and survives only its detail visit.
struct OfficialDetailReturnLease {
    let eventID: Int
    let scope: UUID
    let visit: UUID
    func permits(eventID currentEventID: Int, scope currentScope: UUID, visit currentVisit: UUID,
                 visible: Bool, active: Bool) -> Bool {
        eventID == currentEventID && scope == currentScope && visit == currentVisit && visible && active
    }
}

/// `official.detail.*` leaf identifiers. Composed from the catalog-backed prefix so the
/// static localization scan never mistakes an identifier for user-facing copy.
enum OfficialDetailID {
    static let organizer = leaf("organizer"), facts = leaf("facts"), overview = leaf("overview")
    static let story = leaf("story"), cards = leaf("cards"), tasks = leaf("tasks"), rewards = leaf("rewards")
    static let collective = leaf("collective"), rewardFootnote = leaf("rewardFootnote"), cta = leaf("cta"), share = leaf("share")
    static let unavailable = leaf("unavailable"), backToList = leaf("backToList"), network = leaf("network")
    static let service = leaf("service"), topicNameError = leaf("topicNameError"), ctaTopic = leaf("ctaTopic")
    static let empty = leaf("empty"), unknown = leaf("unknown")
    static func leaf(_ name: String) -> String { "official.detail" + "." + name }
}

@MainActor struct OfficialEventDetailView: View {
    /// MP _collectiveRewardText: enabled and a positive threshold.
    private static func collectiveGoalEnabled(_ collective: OfficialCollectiveProgress?) -> Bool {
        guard let collective, collective.enabled, let threshold = collective.threshold else { return false }
        return threshold > 0
    }
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.rootSignIn) private var rootSignIn
    let id: Int
    let reader: any OfficialEventReading
    var actions: OfficialActionCoordinator? = nil
    var onLogin: (() -> Void)? = nil
    /// Optional bound-topic names and route; without it THEME missions stay plain rows.
    var topicLinks: OfficialTopicLinks? = nil
    /// Optional Roam jump callback (`goRoam(missionCode)`); falls back to `rootTabSwitch(.roam)`.
    var onOpenRoam: ((Int, String?) -> Void)? = nil
    /// MP official-detail/index.wxml:1: `theme-merchant` for a merchant viewer, `theme-dark` otherwise.
    var viewerDomain: ThemeDomain = .player
    @StateObject private var sourceObservation = OfficialReadInvalidationObserver()
    @State private var topicNames: [Int: String] = [:]
    @State private var topicNameFailed = false
    @State private var topicNamesScope: UUID?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    @State private var visit = UUID()
    @State private var readback = UUID()
    @State private var visible = false
    @State private var heroScrolledAway = false
    @State private var loadedEventTitle = ""
    /// PC-C-4-3: MP share button in the CTA bar opens the share card for the loaded event.
    @State private var shareEvent: OfficialEvent?
    /// K50-P03: one SIGNUP command flow per page; its recovery card is the first row (MP od-root `recoveryShown`).
    @State private var signupFlow: OfficialSignupCommandFlow?
    /// MP `policyChecked`: the 安全须知 box starts unchecked. The pinned 立即报名 toasts until it is on.
    @State private var safetyConsented = false
    /// MP `doSignup` toast (请先勾选安全须知 / 参与资格已失效 / 该任务类型暂不支持核验).
    @State private var signupNotice: LocalizedStringKey?
    /// Guest 立即报名: sign in, then continue the same free signup (MP `ensureLoginFor('signup', doSignup)`).
    @State private var resumeSignupAfterLogin = false
    @State private var pendingSignupEvent: OfficialEvent?
    @Environment(\.playerGapService) private var gapService
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The MP token colours of the domain this page renders in (`theme-dark` / `theme-merchant`).
    private var palette: CYDomainPalette { CYDomainPalette(viewerDomain) }
    /// Source official-detail: a missing event exits to the list; a network failure keeps retry.
    nonisolated static func issueCopy(_ error: Error) -> OfficialIssueCopy? {
        switch OfficialDetailLoadFailure(error) {
        case .unavailable:
            return OfficialIssueCopy(title: "official.detailParity.unavailable.title", detail: "official.detailParity.unavailable.detail",
                                     identifier: OfficialDetailID.unavailable, backTitle: "official.detailParity.unavailable.back",
                                     backIdentifier: OfficialDetailID.backToList)
        case .network:
            return OfficialIssueCopy(title: "official.detailParity.network.title", detail: "official.detailParity.network.detail",
                                     identifier: OfficialDetailID.network)
        case .other:
            guard OfficialDetailServiceFailure.matches(error) else { return nil }
            return OfficialIssueCopy(title: "official.w206.detail.service.title", detail: "official.w206.detail.service.detail",
                                     identifier: OfficialDetailID.service)
        }
    }
    /// PC-C-4-3: share card for an official event. Unknown facts stay out (em dash on the card, never a guess).
    /// Split out of `body` so the detail scroll view type-checks in reasonable time.
    @ViewBuilder private func safetyNotice(event: OfficialEvent) -> some View {
        // MP official-detail/index.wxml:180-184: 安全须知 holds the unchecked consent, and the
        // neutral block line after ORIENT_SAFETY_BLOCKED. The pinned 立即报名 reads this flag.
        let notice = event.safetyNoticeTitle
        let showConsent = notice != nil && event.signed != true && pinsFreeSignup(event)
        let showTitle = notice != nil && event.signed != true && !pinsFreeSignup(event)
        let blocked = signupFlow?.safetyBlocked == true
        if showConsent || showTitle || blocked {
            OfficialDetailSection {
                Text(verbatim: OfficialReadCopy.safetyNoticeHeading(locale: locale))
                    .officialDetailHeading()
                    .accessibilityIdentifier(OfficialDetailID.leaf("safetyNotice"))
                if showTitle, let notice {
                    Text(verbatim: notice)
                        .cyText(.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
                if showConsent, let notice {
                    Toggle(isOn: $safetyConsented) {
                        Text("official.safetyNotice.agree \(notice)")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityIdentifier("officialAction.safetyNotice.consent")
                }
                if blocked {
                    OfficialDetailNote(text: Text("playerGap.signup.safetyBlocked"))
                }
            }
        }
    }
    /// Split out of `body` so the detail scroll view type-checks in reasonable time.
    @ViewBuilder private func rewardsAndCollective(event: OfficialEvent, presentation: OfficialEventDetailPresentation) -> some View {
        // R7-PC-C4-3 (MP official-detail/index.wxml:155-156): no configured reward, no section.
        if !event.rewards.isEmpty {
            // MP `.od-reward-list`: bordered rows (2 rpx `--cy-color-border-strong`) 24 rpx apart, name left, gift right.
            OfficialDetailSection(Text("official.detailParity.rewards.heading")) {
                // MP _rewards: settlement badge / coupon / growth points, then the collective coupon with its conditions.
                VStack(alignment: .leading, spacing: vfOfficialDetailRpx(24)) {
                    ForEach(Array(event.rewards.enumerated()), id: \.offset) { _, reward in
                        rewardRow(rewardTitle(reward, collective: event.collective))
                    }
                }
            }
            .accessibilityIdentifier(OfficialDetailID.rewards)
        }
        if let collective = event.collective, collective.enabled {
            // MP `.od-progress-head` / `.od-progress-track` / `.od-progress-tip`: no heading, the big percent leads.
            OfficialDetailSection {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top, spacing: vfOfficialDetailRpx(20)) {
                        OfficialCollectiveHeadline(percent: collective.percent)
                        Spacer(minLength: 0)
                        if collective.threshold != nil {
                            OfficialCollectiveCount(current: collective.current, threshold: collective.threshold)
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text)
                                .padding(.vertical, vfOfficialDetailRpx(12))
                                .padding(.horizontal, vfOfficialDetailRpx(22))
                                .background(palette.bgSurfaceSubtle, in: Capsule())
                                .padding(.top, vfOfficialDetailRpx(10))
                        }
                    }
                    OfficialDetailProgressTrack(fraction: collective.displayFraction ?? 0)
                        .padding(.top, vfOfficialDetailRpx(22))
                        .accessibilityHidden(true)
                    Text(LocalizedStringKey(presentation.collectiveTipKey))
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, vfOfficialDetailRpx(12))
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(OfficialDetailID.collective)
            }
        }
    }
    private func rewardTitle(_ reward: OfficialReward, collective: OfficialCollectiveProgress?) -> Text {
        switch reward {
        case .badge: return Text("activityR3.official.detail.reward.badge")
        case .coupon: return Text("activityR3.official.detail.reward.coupon")
        case .experience(let amount): return Text("activityR3.official.detail.reward.xp \(amount)")
        case .collectiveCoupon:
            return Self.collectiveGoalEnabled(collective)
                ? Text("activityR3.official.detail.reward.collective")
                : Text("activityR3.official.detail.reward.collectiveOff")
        }
    }
    /// MP `.od-reward-row`: min 98 rpx, 0 30 rpx padding, `--cy-type-body` name, the gift icon trailing.
    private func rewardRow(_ title: Text) -> some View {
        HStack(spacing: vfOfficialDetailRpx(20)) {
            title
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: "gift")
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, vfOfficialDetailRpx(30))
        .padding(.vertical, CYDS.Space.x2)
        .frame(maxWidth: .infinity, minHeight: vfOfficialDetailRpx(98), alignment: .leading)
        .background(palette.bgSurface)
        .overlay { Rectangle().strokeBorder(palette.borderStrong, lineWidth: vfOfficialDetailRpx(2)) }
        .accessibilityElement(children: .combine)
    }
    private func shareContent(_ event: OfficialEvent) -> CYShareCardContent {
        CYShareCardContent(
            kind: .activity,
            eyebrow: appLocalized("official.title", locale: locale),
            title: event.title.isEmpty ? "—" : event.title,
            subtitle: event.subtitle,
            place: event.city,
            artSeed: event.title,
            artSymbol: "flag.checkered",
            brand: appLocalized("share.card.brand", locale: locale))
    }
    var body: some View {
        OfficialReadScreen(reader: reader, requestID: "event.\(id).\(readback)", onLogin: onLogin,
                           issueCopy: OfficialEventDetailView.issueCopy, onBack: { dismiss() },
                           refreshingLabel: "mpr3.official.detail.refreshing",
                           load: { try await reader.detail(id: id) }) { event in
            let presentation = OfficialEventDetailPresentation(event: event, now: Date())
            let namesKey = OfficialTopicNamesKey(eventID: event.id, ids: OfficialDetailTopicLinks.topicIDs(event),
                                                scope: reader.scope, topicScope: topicLinks?.reader.scope)
            let namesVisit = visit
            // pages/activity/official-detail/index phase: an incomplete record is the source empty
            // shell (back to list), an unclassified record keeps em dashes and says so.
            let page = OfficialEventDetailPageState.project(loading: false, event: event)
            if page.phase == .empty {
                ContentUnavailableView {
                    Label("official.detailParity.unavailable.title", systemImage: "calendar.badge.exclamationmark")
                } description: {
                    Text("official.detailParity.unavailable.detail")
                } actions: { CYStateActions {
                    Button { dismiss() } label: { Text("official.detailParity.unavailable.back") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier(OfficialDetailID.backToList)
                } }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier(OfficialDetailID.empty)
            } else {
                // pp1: the MP share button lives in the bottom `od-cta-bar` (left of the CTA), not in the nav bar.
                detailScroll(event: event, presentation: presentation, page: page)
                    .onAppear { loadedEventTitle = event.title }
                    .onChange(of: event.title) { _, next in loadedEventTitle = next }
                    .task(id: namesKey) {
                        await loadTopicNames(namesKey, detailVisit: namesVisit)
                    }
            }
        }
        .navigationTitle(heroScrolledAway ? loadedEventTitle : "")
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .cyPushedChrome(domain: viewerDomain)
        // v3 §10.1: the share composer switches templates, so it rides the floating card (drag up for a full page).
        .cyCardSheet(isPresented: Binding(get: { shareEvent != nil }, set: { if !$0 { shareEvent = nil } }), expandable: true) {
            if let event = shareEvent {
                CYFloatingCard {
                    CatalogShareCardView(content: shareContent(event), tint: .sunset, link: PublicContentShareLink.officialEvent(id: event.id))
                        .themeDomain(.player)
                } footer: { EmptyView() }
            }
        }
        .task(id: signupFlowKey) { makeSignupFlow() }
        .cyToast(message: $signupNotice)
        .onChange(of: id) { _, _ in
            safetyConsented = false
            resumeSignupAfterLogin = false
            pendingSignupEvent = nil
            visit = UUID()
        }
        .onChange(of: reader.isAuthenticated) { _, _ in consumePendingSignup() }
        .onAppear { visible = true }
        .onDisappear { visible = false; visit = UUID() }
        .onChange(of: reader.scope) { _, _ in visit = UUID() }
        .onChange(of: scenePhase) { _, _ in visit = UUID() }
        .onAppear { sourceObservation.bind(reader) }
        .onChange(of: ObjectIdentifier(reader)) { _, _ in sourceObservation.bind(reader) }
        .onChange(of: sourceObservation.revision) { _, _ in
            guard sourceObservation.isBound(to: reader) else { return }
            if topicNamesScope != reader.scope {
                topicNames = [:]; topicNameFailed = false; topicNamesScope = nil
            }
        }
        .onDisappear { sourceObservation.stop() }
    }
}
extension OfficialEventDetailView {
    /// Source _loadBoundTopicNames: signed-in viewers only; a stale or failed read never blocks the row.
    func loadTopicNames(_ key: OfficialTopicNamesKey, detailVisit: UUID) async {
        // Capture the rendered event/source before enqueueing; an old view task
        // must not resolve its topic IDs under a newly selected official source.
        guard !Task.isCancelled, key.eventID == id, key.scope == reader.scope, visit == detailVisit else { return }
        topicNames = [:]; topicNameFailed = false; topicNamesScope = nil
        guard let topicLinks, reader.isAuthenticated, !key.ids.isEmpty,
              key.topicScope == topicLinks.reader.scope else { return }
        let scope = topicLinks.reader.scope, officialScope = key.scope
        let ids = key.ids
        var names: [Int: String] = [:], failed = false
        for id in ids {
            do {
                let name = try await topicLinks.reader.topicDetail(id: id).name.trimmingCharacters(in: .whitespacesAndNewlines)
                if name.isEmpty { failed = true } else { names[id] = name }
            } catch { if error is CancellationError { return }; failed = true }
            guard !Task.isCancelled, topicLinks.reader.scope == scope,
                  reader.scope == officialScope, visit == detailVisit else { return }
        }
        guard !Task.isCancelled, reader.scope == officialScope, visit == detailVisit else { return }
        topicNames = names; topicNameFailed = failed; topicNamesScope = officialScope
    }
}
struct OfficialTopicNamesKey: Hashable {
    let eventID: Int
    let ids: [Int]
    let scope: UUID
    let topicScope: UUID?
}
/// Session-provided topic read and destination for missions bound to a topic.
struct OfficialTopicLinks {
    let reader: any TopicReading
    let destination: (Int) -> AnyView
}
/// Source facts: horizontal scrolling big-number `od-facts` stat strip (MP `official-detail/index.wxml:24-57`).
/// MP `.od-facts`: full-bleed 164 rpx band on `--cy-color-bg-surface-strong`; 208 rpx centred cells (label caption,
/// value `--cy-type-sheet-title` 700 or `--cy-type-body` for the compact facts, sub caption), split by 1 rpx
/// `--cy-color-text-disabled` rules 64 rpx tall, 50 rpx from the top.
struct OfficialDetailFactsStrip: View {
    let facts: [OfficialDetailFact]
    var countdownTarget: Date? = nil
    @Environment(\.cyPalette) private var palette
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(facts.enumerated()), id: \.element.id) { index, fact in
                    factCell(fact)
                        .overlay(alignment: .topLeading) {
                            if index > 0 {
                                Rectangle()
                                    .fill(palette.textDisabled)
                                    .frame(width: CYDS.Size.hairline, height: vfOfficialDetailRpx(64))
                                    .padding(.top, vfOfficialDetailRpx(50))
                                    .accessibilityHidden(true)
                            }
                        }
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: vfOfficialDetailRpx(164))
        .background(palette.bgStrong)
    }
    /// MP `.od-fact-value--compact`: progress, period, dates and scope read at body size; counts stay big.
    private static func isCompact(_ fact: OfficialDetailFact) -> Bool {
        fact.id != "participants" && fact.id != "tasks"
    }
    private func factCell(_ fact: OfficialDetailFact) -> some View {
        let valueStyle: CYTextStyle = Self.isCompact(fact) ? .body : .sheetTitle
        return VStack(alignment: .center, spacing: 0) {
            Text(LocalizedStringKey(fact.labelKey))
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
            Group {
                if let count = fact.count {
                    // G6-a11y: "N/M" is spoken "N of M", not "N slash M".
                    value(fact.value)
                        .accessibilityLabel(Text("a11y.value.ofTotal \(count.done) \(count.total)"))
                } else {
                    value(fact.value)
                }
            }
            .cyText(valueStyle, weight: .bold)
            .monospacedDigit()
            .foregroundStyle(CYDS.Tone.text)
            .padding(.top, vfOfficialDetailRpx(5))
            .padding(.bottom, vfOfficialDetailRpx(2))
            sub(fact.sub)
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
        }
        .multilineTextAlignment(.center)
        .padding(.top, vfOfficialDetailRpx(18))
        .padding(.horizontal, vfOfficialDetailRpx(12))
        .padding(.bottom, vfOfficialDetailRpx(14))
        .frame(minWidth: vfOfficialDetailRpx(208), minHeight: vfOfficialDetailRpx(164), alignment: .top)
        .accessibilityElement(children: .combine)
    }
    @ViewBuilder private func value(_ value: OfficialDetailFactValue) -> some View {
        switch value {
        case .verbatim(let text): Text(verbatim: text)
        case .key(let key): Text(LocalizedStringKey(key))
        case .days(let count): Text("official.detailParity.duration.days \(count)")
        case .hours(let count): Text("official.detailParity.duration.hours \(count)")
        }
    }
    @ViewBuilder private func sub(_ sub: OfficialDetailFactSub) -> some View {
        switch sub {
        case .key(let key): Text(LocalizedStringKey(key))
        case .countdown(let countdown): OfficialCountdownText(value: countdown, target: countdownTarget)
        case .hidden: EmptyView()
        }
    }
}
struct OfficialDetailTextView: View {
    let value: OfficialDetailText
    var body: some View {
        switch value {
        case .verbatim(let text): Text(verbatim: text)
        case .key(let key): Text(LocalizedStringKey(key))
        case .numberedTask(let number): Text("official.detailParity.card.numbered \(number)")
        }
    }
}
/// Read of an enabled leaderboard, including the source empty line when the server sent no rows.
struct OfficialEventLeaderboardRead: View {
    let board: OfficialEventLeaderboard
    @Environment(\.locale) private var locale
    var body: some View {
        // MP 赛事榜单 `.od-section--divided`: heading, rows; no rows = the `.od-note` 暂无成绩 line.
        if board.isEmptyBoard {
            OfficialDetailSection(Text("official.leaderboard.title")) {
                OfficialDetailNote(text: Text(verbatim: OfficialReadCopy.emptyLeaderboard(locale: locale)))
                    .accessibilityIdentifier("official.leaderboard" + "." + "empty")
            }
        } else {
            OfficialDetailSection {
                OfficialEventLeaderboardSection(rows: board.presentedRows(locale: locale), chipText: board.presentedChip(locale: locale), myRank: board.myRank, isFinal: board.isFinal)
            }
            .accessibilityIdentifier("official.leaderboard")
        }
    }
}
/// MP `.od-task`: min 104 rpx row, 16 rpx gap; a 44 rpx index disc (`--cy-color-bg-surface-subtle`, or the
/// text-primary disc with a check once verified), body 700 title, caption tertiary subs, caption secondary action.
struct OfficialDetailMissionRow: View {
    let mission: OfficialDetailMission
    var topicName: String? = nil
    @Environment(\.cyPalette) private var palette
    var body: some View {
        HStack(alignment: .center, spacing: vfOfficialDetailRpx(16)) {
            Group {
                if mission.action == .verified {
                    Image(systemName: "checkmark")
                        .foregroundStyle(palette.textInverse)
                } else {
                    Text(verbatim: String(mission.index + 1))
                        .monospacedDigit()
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
            .cyText(.caption, weight: .bold)
            .frame(width: vfOfficialDetailRpx(44), height: vfOfficialDetailRpx(44))
            .background(mission.action == .verified ? CYDS.Tone.text : palette.bgSurfaceSubtle, in: Circle())
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: vfOfficialDetailRpx(5)) {
                OfficialDetailTextView(value: mission.title)
                    .cyText(.body, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text)
                if let topicName {
                    Text("official.w206.detail.boundTopic \(topicName)")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                }
                OfficialDetailTextView(value: mission.description)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(LocalizedStringKey(mission.action.key))
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
        }
        .padding(.vertical, CYDS.Space.x2)
        .frame(minHeight: vfOfficialDetailRpx(104))
        .accessibilityElement(children: .combine)
    }
}

/// R7-PC-C4-2: the pinned source CTA bar (MP `od-cta-bar`).
extension OfficialEventDetailView {
    private var signupFlowKey: String { "\(id).\(gapService?.accountID ?? -1)" }

    private func makeSignupFlow() {
        guard let service = gapService, let account = service.accountID else { signupFlow = nil; return }
        signupFlow = OfficialSignupCommandFlow(service: service, store: OfficialSignupCommandDefaultsStore(),
                                               accountID: account, eventID: id)
        consumePendingSignup()
    }

    /// MP `od-cta-bar` shows 立即报名 for status 2 or 3 while the player is not signed up.
    /// A guest uses it to sign in and continue. The participation sheet stays for an account that has no signup command grant.
    private func pinsFreeSignup(_ event: OfficialEvent) -> Bool {
        guard event.detailCTA == .signup else { return false }
        if !reader.isAuthenticated { return true }
        return gapService != nil
    }

    private var freeSignupCanStart: Bool {
        guard let phase = signupFlow?.phase else { return true }
        if case .idle = phase { return true }
        return false
    }

    /// MP `onMissionTap` before a signup exists: invalid and paused/settled toasts, unsupported types say so, otherwise `doSignup`.
    private func unsignedMissionTapped(event: OfficialEvent, mission: OfficialDetailMission) {
        if event.participationInvalid {
            signupNotice = "activityR3.official.detail.participationInvalid"
            return
        }
        if event.paused || (event.status ?? -1) >= 4 {
            signupNotice = LocalizedStringKey(event.detailCTA.key)
            return
        }
        if mission.action == .unsupported {
            signupNotice = "official.detail.mission.unsupportedVerify"
            return
        }
        beginFreeSignup(event: event)
    }

    /// MP `doSignup`: login first, then the invalid and 安全须知 checks, then the SIGNUP command.
    private func beginFreeSignup(event: OfficialEvent) {
        if !reader.isAuthenticated {
            pendingSignupEvent = event
            resumeSignupAfterLogin = true
            (onLogin ?? rootSignIn.signedOutAction(fallback: rootTabSwitch))?()
            return
        }
        if event.participationInvalid {
            signupNotice = "activityR3.official.detail.participationInvalid"
            return
        }
        if event.safetyNoticeTitle != nil, event.signed != true, !safetyConsented {
            signupNotice = "official.safetyNotice.required"
            return
        }
        guard freeSignupCanStart, let flow = signupFlow else { return }
        Task { await runPinnedSignup(flow) }
    }

    private func consumePendingSignup() {
        guard resumeSignupAfterLogin, reader.isAuthenticated, signupFlow != nil, let event = pendingSignupEvent else { return }
        resumeSignupAfterLogin = false
        pendingSignupEvent = nil
        beginFreeSignup(event: event)
    }

    private func runPinnedSignup(_ flow: OfficialSignupCommandFlow) async {
        guard let state = await flow.start() else { return }
        if case .applied = state {
            try? await NativeNotificationPermissionAdapter().requestFromUserAction()
        }
        signupSettled(OfficialDetailReturnLease(eventID: id, scope: reader.scope, visit: visit))
    }

    @ViewBuilder private func pinnedSignupButton(event: OfficialEvent) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            if case .storageError? = signupFlow?.phase {
                Text("playerGap.signup.storageError")
                    .cyText(.meta)
                    .foregroundStyle(CYColor.dangerText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("gap.signup.storageError")
            }
            let busy: Bool = { if case .busy? = signupFlow?.phase { return true }; return false }()
            Button {
                beginFreeSignup(event: event)
            } label: {
                CYBusyLabel(busy: busy) {
                    Text(busy ? LocalizedStringKey("playerGap.signup.busy") : LocalizedStringKey(OfficialDetailCTA.signup.key))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary))
            .disabled(!freeSignupCanStart)
            .accessibilityIdentifier(busy ? "gap.signup.busy" : "gap.signup.submit")
        }
    }

    /// MP official-detail/index.wxml:2 `recoveryShown`: the kept request (UNKNOWN, or a result to confirm)
    /// is the first card on the page, above the facts, whatever the event's signup state is now.
    @ViewBuilder private func signupRecovery() -> some View {
        if let flow = signupFlow, OfficialSignupCommandPart.isRecovery(flow.phase) {
            let lease = OfficialDetailReturnLease(eventID: id, scope: reader.scope, visit: visit)
            OfficialDetailInsetCard {
                Text("official.signupRecovery.heading")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                OfficialSignupCommandSection(eventID: id, onSettled: { signupSettled(lease) }, part: .recovery, sharedFlow: flow)
            }
            .accessibilityIdentifier(OfficialDetailID.leaf("signupRecovery"))
        }
    }

    /// MP `official-detail/index.wxml` order on the flat `--cy-color-bg-surface` page: the photo hero, the facts band,
    /// then full-width `.od-section` blocks split by hairlines (no floating cards, no progressive blur).
    private func detailScroll(event: OfficialEvent, presentation: OfficialEventDetailPresentation, page: OfficialEventDetailPageState) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                officialFullBleedHero(event: event, presentation: presentation)
                signupRecovery()
                if page.phase == .unknown {
                    OfficialDetailInsetCard {
                        Label("official.detailPage.unknown", systemImage: "questionmark.circle")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier(OfficialDetailID.unknown)
                    }
                }
                // MP `od-facts`: horizontal scrolling big-number stat strip directly beneath the hero.
                OfficialDetailFactsStrip(facts: presentation.facts, countdownTarget: event.countdownTarget)
                    .accessibilityIdentifier(OfficialDetailID.facts)
                // MP `od-overview` (wxml:59-80): title, subtitle or story, then the city strip with its map pin.
                overviewSection(event: event, presentation: presentation)
                // MP cy-event-attendance sits right after the overview and only for v2 events.
                if event.isV2 && reader.isAuthenticated {
                    OfficialDetailSection {
                        OfficialAttendanceSectionView(
                            eventID: id,
                            activityID: OfficialDetailTopicLinks.ctaTopic(event, cta: presentation.cta) ?? id,
                            organizer: false
                        )
                    }
                }
                if !presentation.cards.isEmpty {
                    activityCards(event: event, cards: presentation.cards)
                }
                if let story = presentation.storyDetail {
                    OfficialDetailSection(Text("official.detailParity.storyHeading")) {
                        Text(verbatim: story)
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text2)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                            .accessibilityIdentifier(OfficialDetailID.story)
                    }
                }
                if event.isV2 {
                    tasksSection(event: event, presentation: presentation)
                }
                // R9-PC-C4-1: MP 赛事榜单 follows 我的活动任务 (pages/activity/official-detail/index.wxml:143-153).
                if let board = event.leaderboard {
                    OfficialEventLeaderboardRead(board: board)
                }
                rewardsAndCollective(event: event, presentation: presentation)
                // R3: no reward footnote: the MP shows none (each reward line already states its condition).
                safetyNotice(event: event)
                // MP order: 主办控制台 follows 安全须知 (official-detail/index.wxml od-organizer-entry).
                // The entry row draws its own full-width section (hairline, heading, pill button; vf 12-11).
                OfficialOrganizerEntryRow(eventID: event.id, access: actions?.organizer, detailSection: true)
                participationSection(event: event, page: page)
                if reader.isAuthenticated, let actions {
                    participationActionsBlock(event: event, actions: actions)
                }
                if reader.isOfflineExample {
                    OfficialDetailInsetCard { OfficialReadOnlyNotice(offline: true) }
                }
            }
            // MP `.od-bottom-space`: the content clears the pinned bar.
            .padding(.bottom, CYDS.Space.x4)
            // The screen identifier sits on the stack, not the ScrollView: an identifier on a platform-backed scroll/list
            // container is not exposed on iOS 27 even with `.contain` (the hub List's `roam.experience.hub` is absent while
            // its rows are found); a contained SwiftUI stack is (`roam.home.peek`).
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("official.detail.content")
        }
        .background(palette.bgSurface)
        .ignoresSafeArea(edges: .top)
        .cyTracksHeroScroll($heroScrolledAway)
        .themeDomain(viewerDomain)
        // R7-PC-C4-2 (MP official-detail/index.wxml:199-207 `od-cta-bar`): the share circle, then the CTA, 4 rpx apart.
        // The bar is always there because the share button always is (MP P-8).
        .cyFloatingPrimary {
            HStack(alignment: .center, spacing: vfOfficialDetailRpx(4)) {
                // MP `.od-share`: a `--cy-btn-h` text-primary disc with the inverse share glyph.
                Button { shareEvent = event } label: {
                    Image(systemName: "square.and.arrow.up")
                        .cyText(.cardTitle, weight: .medium)
                        .foregroundStyle(palette.textInverse)
                        .frame(width: CYDS.Size.button, height: CYDS.Size.button)
                        .background(CYDS.Tone.text, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.cyPressable)
                .accessibilityLabel(Text("activity.share"))
                .accessibilityIdentifier(OfficialDetailID.share)
                if hasCTABar(event: event, presentation: presentation) {
                    ctaBar(event: event, presentation: presentation)
                        .frame(maxWidth: .infinity)
                } else {
                    Spacer(minLength: 0)
                }
            }
        }
    }

    /// MP `.od-overview`: `--cy-type-section-title` 800 title, the `.od-copy` subtitle (body, secondary, 1.62),
    /// and the `.od-location` city strip.
    private func overviewSection(event: OfficialEvent, presentation: OfficialEventDetailPresentation) -> some View {
        OfficialDetailSection(divided: false, topPadding: vfOfficialDetailRpx(30)) {
            Text(verbatim: event.title.isEmpty ? "—" : event.title)
                .cyText(.sectionTitle, weight: .heavy)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let intro = presentation.intro {
                Text(verbatim: intro)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier(OfficialDetailID.overview)
            }
            if let city = event.city?.trimmingCharacters(in: .whitespacesAndNewlines), !city.isEmpty {
                overviewLocation(city: city)
            }
        }
    }

    /// MP `od-location` (official-detail/index.wxml:71-79): a 106 rpx `--cy-color-bg-surface-subtle` strip, the city
    /// (body 700) on the left, a sketched map with two `--cy-color-border-strong` roads and a round pin on the right.
    private func overviewLocation(city: String) -> some View {
        Text(verbatim: city)
            .cyText(.body, weight: .bold)
            .foregroundStyle(CYDS.Tone.text)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, vfOfficialDetailRpx(18))
            .padding(.leading, vfOfficialDetailRpx(16))
            .padding(.trailing, vfOfficialDetailRpx(100))
            .frame(maxWidth: .infinity, minHeight: vfOfficialDetailRpx(106), alignment: .leading)
            .background {
                GeometryReader { proxy in
                    let mapX = proxy.size.width * 0.48
                    ZStack(alignment: .topLeading) {
                        palette.bgSurfaceSubtle
                        Rectangle()
                            .fill(palette.borderStrong)
                            .frame(width: vfOfficialDetailRpx(240), height: vfOfficialDetailRpx(2))
                            .rotationEffect(.degrees(26), anchor: .leading)
                            .offset(x: mapX + vfOfficialDetailRpx(4), y: vfOfficialDetailRpx(20))
                        Rectangle()
                            .fill(palette.borderStrong)
                            .frame(width: vfOfficialDetailRpx(240), height: vfOfficialDetailRpx(2))
                            .rotationEffect(.degrees(-18), anchor: .leading)
                            .offset(x: mapX + vfOfficialDetailRpx(30), y: vfOfficialDetailRpx(82))
                    }
                }
                .accessibilityHidden(true)
            }
            .overlay(alignment: .topTrailing) {
                Image(systemName: "mappin")
                    .cyText(.cardTitle, weight: .medium)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(width: vfOfficialDetailRpx(54), height: vfOfficialDetailRpx(54))
                    .background(palette.bgSurface, in: Circle())
                    .padding(.top, vfOfficialDetailRpx(28))
                    .padding(.trailing, vfOfficialDetailRpx(22))
                    .accessibilityHidden(true)
            }
            .clipShape(RoundedRectangle(cornerRadius: vfOfficialDetailRpx(4), style: .continuous))
            .padding(.top, vfOfficialDetailRpx(22) - vfOfficialDetailRpx(18))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(OfficialDetailID.leaf("location"))
    }

    /// MP 活动介绍 (official-detail/index.wxml:86-103): a horizontal rail of cover cards (cover, title, description)
    /// that runs to the screen edge (`.od-card-scroll` margin-right -26 rpx), cards 24 rpx apart.
    private func activityCards(event: OfficialEvent, cards: [OfficialDetailCard]) -> some View {
        OfficialDetailSection(Text("official.detailParity.cardsHeading")) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: vfOfficialDetailRpx(24)) {
                    ForEach(cards, id: \.index) { card in
                        activityCard(event: event, card: card)
                    }
                }
                .padding(.trailing, vfOfficialDetailRpx(26))
            }
            .padding(.trailing, -vfOfficialDetailRpx(26))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(OfficialDetailID.cards)
    }

    /// MP `.od-activity-card`: a 332 x 260 rpx square-cornered cover, body 700 title, caption tertiary line.
    private func activityCard(event: OfficialEvent, card: OfficialDetailCard) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            activityCardCover(event: event)
                .frame(height: vfOfficialDetailRpx(260))
                .frame(maxWidth: .infinity)
                .clipped()
                .accessibilityHidden(true)
            OfficialDetailTextView(value: card.title)
                .cyText(.body, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, vfOfficialDetailRpx(14))
            OfficialDetailTextView(value: card.description)
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, vfOfficialDetailRpx(4))
        }
        .frame(width: vfOfficialDetailRpx(332), alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func activityCardCover(event: OfficialEvent) -> some View {
        if !reader.isOfflineExample, let cover = event.coverImage, !cover.isEmpty, let url = QuestifyCardArtwork.safeURL(cover) {
            Color.clear.overlay {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        palette.bgSurfaceSubtle
                    }
                }
            }
        } else {
            palette.bgSurfaceSubtle.overlay {
                Image(systemName: "flag")
                    .cyText(.sectionTitle, weight: .medium)
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
            }
        }
    }

    /// MP `.od-hero`: a 454 rpx photo straight under the overlay nav bar, a bottom scrim (transparent 42% ->
    /// `--cy-color-overlay`), and the media labels in the bottom corners: the category on `--cy-color-bg-glass`
    /// and the 城瘾官方 发起 organizer on `--cy-color-overlay`, both 4 rpx corners. The title lives in the overview.
    private func officialFullBleedHero(event: OfficialEvent, presentation: OfficialEventDetailPresentation) -> some View {
        Color.clear
            .frame(height: vfOfficialDetailRpx(dynamicTypeSize.isAccessibilitySize ? 560 : 454))
            .frame(maxWidth: .infinity)
            .background { heroPhoto(event: event) }
            .clipped()
            .cyMediaScrim(.bottom, extent: 0.58)
            .overlay(alignment: .bottom) {
                HStack(alignment: .center, spacing: vfOfficialDetailRpx(20)) {
                    Text(LocalizedStringKey(presentation.categoryKey))
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.onMedia)
                        .padding(.vertical, vfOfficialDetailRpx(5))
                        .padding(.horizontal, vfOfficialDetailRpx(10))
                        .background(palette.bgGlass, in: RoundedRectangle(cornerRadius: vfOfficialDetailRpx(4), style: .continuous))
                    Spacer(minLength: 0)
                    // MP official-detail/index.wxml:31: the 城瘾官方 organizer logo, name and role.
                    HStack(spacing: vfOfficialDetailRpx(8)) {
                        ZStack {
                            Circle()
                                .fill(palette.bgSurface)
                            MPAsset.BrandLogo.cyLogoMark
                                .renderingMode(.template)
                                .resizable()
                                .scaledToFit()
                                .foregroundStyle(CYDS.Tone.text)
                                .padding(vfOfficialDetailRpx(4))
                        }
                        .frame(width: vfOfficialDetailRpx(30), height: vfOfficialDetailRpx(30))
                        .accessibilityHidden(true)
                        Text("official.detailParity.organizer")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.onMedia)
                    }
                    .padding(.vertical, vfOfficialDetailRpx(5))
                    .padding(.horizontal, vfOfficialDetailRpx(8))
                    .background(palette.overlay, in: RoundedRectangle(cornerRadius: vfOfficialDetailRpx(4), style: .continuous))
                    // The city moved to the overview location strip under the facts (MP `od-location`).
                }
                .padding(.horizontal, vfOfficialDetailRpx(14))
                .padding(.bottom, vfOfficialDetailRpx(10))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(OfficialDetailID.organizer)
            }
    }

    /// MP `.od-hero-image` (aspectFill) or `.od-hero-placeholder` (`--cy-color-bg-surface-strong` with the image glyph).
    @ViewBuilder private func heroPhoto(event: OfficialEvent) -> some View {
        if !reader.isOfflineExample, let cover = event.coverImage, !cover.isEmpty, let url = QuestifyCardArtwork.safeURL(cover) {
            CYAsyncImage(url: url) { phase in
                if let image = phase.image {
                    image
                        .resizable()
                        .scaledToFill()
                } else {
                    heroPlaceholder
                }
            }
        } else {
            heroPlaceholder
        }
    }

    private var heroPlaceholder: some View {
        palette.bgStrong.overlay {
            Image(systemName: "photo")
                .cyText(.sheetTitle, weight: .regular)
                .foregroundStyle(CYDS.Tone.onMedia)
                .accessibilityHidden(true)
        }
    }

    /// MP 我的活动任务: `.od-section-head` (heading + `.od-eligible` pill), `.od-note` lines, then the `.od-task` list.
    private func tasksSection(event: OfficialEvent, presentation: OfficialEventDetailPresentation) -> some View {
        OfficialDetailSection {
            HStack(alignment: .top, spacing: vfOfficialDetailRpx(20)) {
                Text("official.detailParity.tasks.heading")
                    .officialDetailHeading()
                Spacer(minLength: 0)
                if let key = presentation.eligibilityKey {
                    let eligible = event.eligible == true
                    Text(LocalizedStringKey(key))
                        .cyText(.caption)
                        .foregroundStyle(eligible ? palette.success : CYDS.Tone.text3)
                        .padding(.vertical, vfOfficialDetailRpx(7))
                        .padding(.horizontal, vfOfficialDetailRpx(14))
                        .background(eligible ? palette.successSoft : palette.bgSurfaceSubtle, in: Capsule())
                }
            }
            .accessibilityIdentifier(OfficialDetailID.tasks)
            if event.signed != true {
                OfficialDetailNote(text: Text("roam.official.signupFirst"))
            }
            if event.paused {
                if let reason = presentation.pausedReason {
                    OfficialDetailNote(text: Text("official.detailParity.tasks.paused \(reason)"), danger: true)
                } else {
                    OfficialDetailNote(text: Text("official.detailParity.tasks.pausedDefault"), danger: true)
                }
            }
            // MP order (wxml:117-139): the bound-topic inline error sits above the list; an empty list is the 暂无任务 note.
            if topicNameFailed {
                VStack(alignment: .leading, spacing: 2) {
                    Text("official.w206.detail.topicName.failed").cyText(.label)
                    Text("official.w206.detail.topicName.stillOpen").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(OfficialDetailID.topicNameError)
            }
            if presentation.missions.isEmpty {
                OfficialDetailNote(text: Text("activityR3.official.detail.tasks.empty"))
            }
            // MP `.od-task-list` (margin-top 8 rpx): rows split by 2 rpx `--cy-color-border-subtle`, none after the last.
            VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(presentation.missions.enumerated()), id: \.element.index) { position, mission in
                let topicID = mission.binding?.themeTopicID
                let linked = event.missions.indices.contains(mission.index)
                    ? OfficialDetailTopicLinks.linkedTopic(event.missions[mission.index], signed: event.signed == true) : nil
                VStack(alignment: .leading, spacing: 0) {
                if let topicLinks, let linked {
                    NavigationLink { topicLinks.destination(linked) } label: {
                        HStack {
                            OfficialDetailMissionRow(mission: mission, topicName: topicID.flatMap { topicNames[$0] })
                            Image(systemName: "chevron.right").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text3).accessibilityHidden(true)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("official.mission.\(mission.index)")
                } else if event.signed != true, mission.action != .verified {
                    // MP onMissionTap: an incomplete task before signup starts the free SIGNUP command.
                    Button {
                        unsignedMissionTapped(event: event, mission: mission)
                    } label: {
                        OfficialDetailMissionRow(mission: mission, topicName: topicID.flatMap { topicNames[$0] })
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("official.mission.\(mission.index)")
                } else {
                    OfficialDetailMissionRow(mission: mission, topicName: topicID.flatMap { topicNames[$0] })
                        .accessibilityIdentifier("official.mission.\(mission.index)")
                    OfficialMissionRoamJumpButton(event: event, missionIndex: mission.index, action: mission.action, onOpenRoam: onOpenRoam)
                }
                }
                .overlay(alignment: .bottom) {
                    if position < presentation.missions.count - 1 {
                        Rectangle()
                            .fill(palette.borderSubtle)
                            .frame(height: vfOfficialDetailRpx(2))
                            .accessibilityHidden(true)
                    }
                }
            }
            }
        }
    }

    private func participationSection(event: OfficialEvent, page: OfficialEventDetailPageState) -> some View {
        OfficialDetailSection(Text("official.participation")) {
            Text(LocalizedStringKey(reader.isAuthenticated ? event.participationKey : event.statusKey))
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityIdentifier("official.participationState")
            if event.paused, let reason = event.pausedReason, !reason.isEmpty {
                Text(verbatim: reason).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
            }
            if reader.isAuthenticated {
                if event.signed == true {
                    if event.isV2 {
                        LabeledContent {
                            Text(verbatim: "\(event.completedMissionCount)/\(event.missions.count)")
                                .monospacedDigit()
                                .accessibilityLabel(Text("g6a11y.official.tasksOf \(event.completedMissionCount) \(event.missions.count)"))
                        } label: { Text("official.completedTasks") }
                        .cyText(.body)
                    }
                    // Missing progress is an em dash (page state), a literal 0 stays "0".
                    else { LabeledContent("official.progress", value: page.progressText).cyText(.body) }
                }
                if let eligible = event.eligible {
                    Text(eligible ? "official.eligible" : "official.notEligible")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            } else {
                Text("official.signInForProgress")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                // mp-states r3: entries without `onLogin` (广场 upcoming, player gap) fall back to the root sign-in sheet.
                if let signIn = onLogin ?? rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                    Button("official.signIn", action: signIn)
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier(OfficialDetailID.leaf("signIn"))
                }
            }
        }
    }

    @ViewBuilder private func participationActionsBlock(event: OfficialEvent, actions: OfficialActionCoordinator) -> some View {
        let hasAction = !event.paused && (
            (event.signed == false && [2, 3].contains(event.status ?? -1)) ||
            (event.signed == true && event.status == 3 && !event.isV2 && !event.roamEnabled)
        )
        // Pinned 立即报名 owns the free SIGNUP command. Complete / explore stays in this card.
        if hasAction, !pinsFreeSignup(event) {
            let lease = OfficialDetailReturnLease(eventID: id, scope: reader.scope, visit: visit)
            OfficialDetailSection {
                OfficialParticipationActions(coordinator: actions, event: event, onReturn: {
                    guard lease.permits(eventID: id, scope: reader.scope, visit: visit,
                                        visible: visible, active: scenePhase == .active) else { return }
                    // Reuse the existing detail GET. Never repeat the action or
                    // infer settlement from its acknowledgement/unknown result.
                    readback = UUID()
                }, signupFlow: signupFlow)
            }
        }
    }

    /// Same guarded read-back as the 参与情况 return: re-read the detail, never infer settlement.
    private func signupSettled(_ lease: OfficialDetailReturnLease) {
        guard lease.permits(eventID: id, scope: reader.scope, visit: visit,
                            visible: visible, active: scenePhase == .active) else { return }
        readback = UUID()
    }

    private func hasCTABar(event: OfficialEvent, presentation: OfficialEventDetailPresentation) -> Bool {
        if topicLinks != nil, OfficialDetailTopicLinks.ctaTopic(event, cta: presentation.cta) != nil { return true }
        if !presentation.cta.isSourceAction { return true }
        if pinsFreeSignup(event) { return true }
        return (presentation.cta == .roamArrival || presentation.cta == .roamLight) && (onOpenRoam != nil || rootTabSwitch.isAvailable)
    }
    /// Source CTA wording. The theme CTA navigates to its bound topic. 立即报名 runs the free SIGNUP command.
    /// A label that cannot act here is not drawn as a button: waiting and ended states stay plain status text.
    @ViewBuilder private func ctaBar(event: OfficialEvent, presentation: OfficialEventDetailPresentation) -> some View {
        if let topicLinks, let topic = OfficialDetailTopicLinks.ctaTopic(event, cta: presentation.cta) {
            OfficialDetailTopicCTA(titleKey: presentation.cta.key) { topicLinks.destination(topic) }
        } else if presentation.cta == .signup, pinsFreeSignup(event) {
            pinnedSignupButton(event: event)
        } else if !presentation.cta.isSourceAction {
            // MP `.od-cta.wait` / `.od-cta.ended`: the pill on `--cy-color-bg-surface-subtle`, tertiary body 800.
            Text(LocalizedStringKey(presentation.cta.key))
                .cyText(.body, weight: .heavy)
                .foregroundStyle(CYDS.Tone.text3)
                .multilineTextAlignment(.center)
                .padding(.horizontal, CYDS.Space.x4)
                .frame(maxWidth: .infinity, minHeight: CYDS.Size.button)
                .background(palette.bgSurfaceSubtle, in: Capsule())
                .accessibilityIdentifier(OfficialDetailID.cta)
        } else {
            OfficialDetailRoamJumpSection(event: event, cta: presentation.cta, onOpenRoam: onOpenRoam)
        }
    }
}

/// v3 §5: the bar's one white primary when the CTA opens the bound topic (the free sign-up is the other, exclusive state).
private struct OfficialDetailTopicCTA: View {
    let titleKey: String
    let destination: () -> AnyView

    var body: some View {
        NavigationLink { destination() } label: {
            Text(LocalizedStringKey(titleKey)).frame(maxWidth: .infinity)
        }
        .buttonStyle(.cy(.primary))
        .accessibilityIdentifier(OfficialDetailID.ctaTopic)
    }
}

/// MP od-progress-value (official-detail wxml:169): the reported percent over 全城已点亮. A missing percent
/// reads as pending copy, never a bare "—%" (P0: no placeholder shown as data).
/// MP `.od-progress-value` `--cy-type-data-xl` 800, `.od-progress-label` caption tertiary 4 rpx below.
struct OfficialCollectiveHeadline: View {
    let percent: Int?
    var body: some View {
        if let percent {
            VStack(alignment: .leading, spacing: vfOfficialDetailRpx(4)) {
                Text(verbatim: "\(percent)%")
                    .cyText(.dataXL, weight: .heavy)
                    .foregroundStyle(CYDS.Tone.text)
                Text("official.detailParity.collective.lit")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
            }
        } else {
            Text("activityR3.official.detail.collective.pending")
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text3)
        }
    }
}

/// MP od-progress-count (wxml:172) `current / threshold`. Both known: the pair; only the target known: 目标 N;
/// otherwise nothing, instead of "— / —".
struct OfficialCollectiveCount: View {
    let current: Int?
    let threshold: Int?
    var body: some View {
        if let current, let threshold {
            Text(verbatim: "\(current) / \(threshold)").monospacedDigit()
                .accessibilityLabel(Text("g6a11y.official.collective.ofGoal \(current) \(threshold)"))
        } else if let threshold {
            Text("activityR3.official.detail.collective.goal \(threshold)").monospacedDigit().foregroundStyle(CYDS.Tone.text3)
        }
    }
}

/// MP `official-detail` rpx literals where no token exists: rpx -> pt on the 375 pt design width.
fileprivate func vfOfficialDetailRpx(_ value: CGFloat) -> CGFloat { value * 0.5 }

/// MP `.od-section` (+ `.od-section--divided`): a full-width block on `--cy-color-bg-surface`, padding 28 x 26 rpx,
/// a 2 rpx `--cy-color-border-subtle` top rule, the optional `.od-heading` and its content 18 rpx apart.
private struct OfficialDetailSection<Content: View>: View {
    private let heading: Text?
    private let divided: Bool
    private let topPadding: CGFloat?
    private let content: Content
    @Environment(\.cyPalette) private var palette

    init(_ heading: Text? = nil, divided: Bool = true, topPadding: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.heading = heading
        self.divided = divided
        self.topPadding = topPadding
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: vfOfficialDetailRpx(18)) {
            if let heading {
                heading.officialDetailHeading()
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, topPadding ?? vfOfficialDetailRpx(28))
        .padding(.bottom, vfOfficialDetailRpx(28))
        .padding(.horizontal, vfOfficialDetailRpx(26))
        .background(palette.bgSurface)
        .overlay(alignment: .top) {
            if divided {
                Rectangle()
                    .fill(palette.borderSubtle)
                    .frame(height: vfOfficialDetailRpx(2))
                    .accessibilityHidden(true)
            }
        }
    }
}

fileprivate extension View {
    /// MP `.od-heading`: `--cy-type-card-title` 800, text-primary.
    func officialDetailHeading() -> some View {
        cyText(.cardTitle, weight: .heavy)
            .foregroundStyle(CYDS.Tone.text)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// MP `.od-note` (+ `--danger`): `--cy-type-label` on `--cy-color-bg-surface-subtle`, 16 x 18 rpx padding,
/// `--cy-radius-sm` corners; the danger note takes the danger soft fill and colour.
private struct OfficialDetailNote: View {
    let text: Text
    var danger = false
    @Environment(\.cyPalette) private var palette

    var body: some View {
        text
            .cyText(.meta)
            .foregroundStyle(danger ? palette.danger : CYDS.Tone.text2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, vfOfficialDetailRpx(16))
            .padding(.horizontal, vfOfficialDetailRpx(18))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(danger ? palette.dangerSoft : palette.bgSurfaceSubtle,
                        in: RoundedRectangle(cornerRadius: vfOfficialDetailRpx(16), style: .continuous))
    }
}

/// MP `.od-card` (the recovery card): `--cy-space-4` margin and padding, `--cy-radius-sm`, `--cy-color-bg-surface-subtle`.
private struct OfficialDetailInsetCard<Content: View>: View {
    private let content: Content
    @Environment(\.cyPalette) private var palette

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            content
        }
        .padding(CYDS.Space.x4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: vfOfficialDetailRpx(16), style: .continuous))
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.vertical, CYDS.Space.x4)
    }
}

/// MP `.od-progress-track`: a 12 rpx pill on `--cy-color-bg-surface-subtle` with the text-primary fill.
private struct OfficialDetailProgressTrack: View {
    let fraction: Double
    @Environment(\.cyPalette) private var palette

    var body: some View {
        Capsule()
            .fill(palette.bgSurfaceSubtle)
            .frame(height: vfOfficialDetailRpx(12))
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(CYDS.Tone.text)
                        .frame(width: proxy.size.width * CGFloat(min(1, max(0, fraction))))
                }
            }
            .clipShape(Capsule())
    }
}
