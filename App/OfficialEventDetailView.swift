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
    /// The 主办控制台 entry's `publish-check` answer, asked by the stack below (the empty entry row cannot ask).
    @State private var organizerGate = OfficialOrganizerEntryGate()
    @Environment(\.playerGapService) private var gapService
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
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
            CYGroupedSectionCard {
                Text(verbatim: OfficialReadCopy.safetyNoticeHeading(locale: locale))
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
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
                    Text("playerGap.signup.safetyBlocked")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
    /// Split out of `body` so the detail scroll view type-checks in reasonable time.
    @ViewBuilder private func rewardsAndCollective(event: OfficialEvent, presentation: OfficialEventDetailPresentation) -> some View {
        // R7-PC-C4-3 (MP official-detail/index.wxml:155-156): no configured reward, no section.
        if !event.rewards.isEmpty {
            CYGroupedSectionCard("official.detailParity.rewards.heading") {
                // MP _rewards: settlement badge / coupon / growth points, then the collective coupon with its conditions.
                // Liquid Dark: spacing separates the rows, no dividers inside the card.
                ForEach(Array(event.rewards.enumerated()), id: \.offset) { _, reward in
                    switch reward {
                    case .badge: Label("activityR3.official.detail.reward.badge", systemImage: "seal")
                    case .coupon: Label("activityR3.official.detail.reward.coupon", systemImage: "ticket")
                    case .experience(let amount): Label("activityR3.official.detail.reward.xp \(amount)", systemImage: "sparkles")
                    case .collectiveCoupon:
                        if Self.collectiveGoalEnabled(event.collective) {
                            Label("activityR3.official.detail.reward.collective", systemImage: "person.3")
                        } else {
                            Label("activityR3.official.detail.reward.collectiveOff", systemImage: "person.3")
                        }
                    }
                }
            }
            .accessibilityIdentifier(OfficialDetailID.rewards)
        }
        if let collective = event.collective, collective.enabled {
            CYGroupedSectionCard("official.collective") {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    HStack(alignment: .firstTextBaseline) {
                        OfficialCollectiveHeadline(percent: collective.percent)
                        Spacer()
                        OfficialCollectiveCount(current: collective.current, threshold: collective.threshold)
                    }
                    if let fraction = collective.displayFraction {
                        ProgressView(value: fraction).accessibilityHidden(true)
                    }
                    Text(LocalizedStringKey(presentation.collectiveTipKey))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(OfficialDetailID.collective)
            }
        }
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
/// Each cell stacks label (`.caption`) + value (`.numericTitle`) + sub (`.micro`), separated by subtle vertical dividers.
struct OfficialDetailFactsStrip: View {
    let facts: [OfficialDetailFact]
    var countdownTarget: Date? = nil
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .center, spacing: 0) {
                ForEach(Array(facts.enumerated()), id: \.element.id) { index, fact in
                    if index > 0 {
                        Divider()
                            .overlay(CYDS.Tone.hairline)
                            .frame(height: 44)
                    }
                    factCell(fact)
                }
            }
            .padding(.horizontal, CYDS.Space.x2)
            .padding(.vertical, CYDS.Space.x3)
        }
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }
    private func factCell(_ fact: OfficialDetailFact) -> some View {
        VStack(alignment: .center, spacing: CYDS.Space.x1) {
            Text(LocalizedStringKey(fact.labelKey))
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .lineLimit(1)
            if let count = fact.count {
                // G6-a11y: "N/M" is spoken "N of M", not "N slash M".
                value(fact.value)
                    .cyText(.numericTitle)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                    .accessibilityLabel(Text("a11y.value.ofTotal \(count.done) \(count.total)"))
            } else {
                value(fact.value)
                    .cyText(.numericTitle)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
            }
            sub(fact.sub)
                .cyText(.micro)
                .foregroundStyle(CYDS.Tone.text3)
                .lineLimit(1)
        }
        .frame(minWidth: 96)
        .padding(.horizontal, CYDS.Space.x3)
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
        if board.isEmptyBoard {
            CYGroupedSectionCard("official.leaderboard.title") {
                Text(verbatim: OfficialReadCopy.emptyLeaderboard(locale: locale))
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("official.leaderboard" + "." + "empty")
            }
        } else {
            CYGroupedSectionCard {
                OfficialEventLeaderboardSection(rows: board.presentedRows(locale: locale), chipText: board.presentedChip(locale: locale), myRank: board.myRank, isFinal: board.isFinal)
            }
            .accessibilityIdentifier("official.leaderboard")
        }
    }
}
struct OfficialDetailMissionRow: View {
    let mission: OfficialDetailMission
    var topicName: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            // MP od-task-index: the 1-based number, or a check once verified.
            Group {
                if mission.action == .verified { Image(systemName: "checkmark").foregroundStyle(CYColor.successText) }
                else { Text(verbatim: String(mission.index + 1)).monospacedDigit().foregroundStyle(.secondary) }
            }.font(.headline).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                OfficialDetailTextView(value: mission.title).font(.headline)
                if let topicName { Text("official.w206.detail.boundTopic \(topicName)").font(.subheadline) }
                OfficialDetailTextView(value: mission.description).font(.subheadline).foregroundStyle(.secondary)
                Label { Text(LocalizedStringKey(mission.action.key)) } icon: { Image(systemName: symbol).foregroundStyle(mission.action == .verified ? CYColor.successText : Color.secondary) }
                    .font(.subheadline)
            }
        }.accessibilityElement(children: .combine)
    }
    private var symbol: String {
        switch mission.action {
        case .verified: return "checkmark.circle"
        case .verify: return "location"
        case .automatic: return "arrow.triangle.2.circlepath"
        case .unsupported: return "nosign"
        }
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
            CYGroupedSectionCard("official.signupRecovery.heading") {
                OfficialSignupCommandSection(eventID: id, onSettled: { signupSettled(lease) }, part: .recovery, sharedFlow: flow)
            }
            .accessibilityIdentifier(OfficialDetailID.leaf("signupRecovery"))
        }
    }

    /// Full-bleed progressive-blur hero + grouped dark cards matching exact MP `official-detail/index.wxml` order.
    private func detailScroll(event: OfficialEvent, presentation: OfficialEventDetailPresentation, page: OfficialEventDetailPageState) -> some View {
        let organizerKey = OfficialOrganizerEntryGate.key(eventID: event.id, access: actions?.organizer)
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                officialFullBleedHero(event: event, presentation: presentation)
                signupRecovery()
                if page.phase == .unknown {
                    CYGroupedSectionCard {
                        Label("official.detailPage.unknown", systemImage: "questionmark.circle")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier(OfficialDetailID.unknown)
                    }
                }
                // MP `od-facts`: horizontal scrolling big-number stat strip directly beneath the hero (no duplicate title card).
                OfficialDetailFactsStrip(facts: presentation.facts, countdownTarget: event.countdownTarget)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier(OfficialDetailID.facts)
                // MP `od-overview` `od-location` (wxml:69-80): the city with its map pin follows the facts.
                // The title and subtitle stay on the hero photo card (v3 §8 title over a progressive blur).
                if let city = event.city?.trimmingCharacters(in: .whitespacesAndNewlines), !city.isEmpty {
                    overviewLocation(city: city)
                }
                // MP cy-event-attendance sits right after the overview and only for v2 events.
                if event.isV2 && reader.isAuthenticated {
                    CYGroupedSectionCard {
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
                    CYGroupedSectionCard("official.detailParity.storyHeading") {
                        Text(verbatim: story)
                            .cyText(.body)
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
                // The entry row draws its own grouped card (page margins included).
                OfficialOrganizerEntryRow(eventID: event.id, access: actions?.organizer,
                                          allowed: organizerGate.isOpen(for: organizerKey), detailSection: true)
                participationSection(event: event, page: page)
                if reader.isAuthenticated, let actions {
                    participationActionsBlock(event: event, actions: actions)
                }
                if reader.isOfflineExample {
                    CYGroupedSectionCard { OfficialReadOnlyNotice(offline: true) }
                }
            }
            .padding(.bottom, CYDS.Space.x8)
            // The screen identifier sits on the stack, not the ScrollView: an identifier on a platform-backed scroll/list
            // container is not exposed on iOS 27 even with `.contain` (the hub List's `roam.experience.hub` is absent while
            // its rows are found); a contained SwiftUI stack is (`roam.home.peek`).
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("official.detail.content")
            // On the stack, which is always drawn: a changed event or access cancels the old check and asks again.
            .task(id: organizerKey) {
                guard organizerGate.needsCheck(for: organizerKey), let access = actions?.organizer, access.enabled else { return }
                let result = try? await access.publishCheck(eventID: organizerKey.eventID)
                guard !Task.isCancelled, OfficialOrganizerEntryGate.key(eventID: organizerKey.eventID, access: actions?.organizer) == organizerKey else { return }
                organizerGate.accept(result, for: organizerKey)
            }
        }
        .background(CYDS.Tone.bg)
        .ignoresSafeArea(edges: .top)
        .cyTracksHeroScroll($heroScrolledAway)
        .themeDomain(viewerDomain)
        // R7-PC-C4-2 (MP official-detail/index.wxml:199-207 `od-cta-bar`): the share circle, then the CTA.
        // The bar is always there because the share button always is (MP P-8).
        .cyFloatingPrimary {
            HStack(alignment: .center, spacing: CYDS.Space.x3) {
                CYCircleButton(systemImage: "square.and.arrow.up", label: "activity.share") { shareEvent = event }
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

    /// MP `od-location` (official-detail/index.wxml:71-79): city name with a map pin, inside the overview.
    private func overviewLocation(city: String) -> some View {
        CYGroupedSectionCard {
            HStack(spacing: CYDS.Space.x3) {
                Text(verbatim: city)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CYDS.Space.x2)
                Image(systemName: "mappin.and.ellipse")
                    .cyText(.body, weight: .medium)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(width: 44, height: 44)
                    .background(CYDS.Tone.raised, in: Circle())
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(OfficialDetailID.leaf("location"))
        }
    }

    /// MP 活动介绍 (official-detail/index.wxml:86-103): a horizontal rail of cover cards (cover, title, description).
    private func activityCards(event: OfficialEvent, cards: [OfficialDetailCard]) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text("official.detailParity.cardsHeading")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
                .padding(.horizontal, CYDS.Space.pageX + CYDS.Space.x1)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CYDS.Space.x3) {
                    ForEach(cards, id: \.index) { card in
                        activityCard(event: event, card: card)
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(OfficialDetailID.cards)
    }

    private func activityCard(event: OfficialEvent, card: OfficialDetailCard) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            activityCardCover(event: event)
                .frame(height: 112)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                .accessibilityHidden(true)
            OfficialDetailTextView(value: card.title)
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
            OfficialDetailTextView(value: card.description)
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(CYDS.Space.x3)
        .containerRelativeFrame(.horizontal) { width, _ in width * 0.62 }
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Liquid.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func activityCardCover(event: OfficialEvent) -> some View {
        if !reader.isOfflineExample, let cover = event.coverImage, !cover.isEmpty, let url = QuestifyCardArtwork.safeURL(cover) {
            Color.clear.overlay {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        CYDS.Tone.raised
                    }
                }
            }
        } else {
            CYDS.Tone.raised.overlay {
                Image(systemName: "flag")
                    .cyText(.sectionTitle, weight: .medium)
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
            }
        }
    }

    private func officialFullBleedHero(event: OfficialEvent, presentation: OfficialEventDetailPresentation) -> some View {
        CYFullBleedHero(height: dynamicTypeSize.isAccessibilitySize ? 440 : 380, blurStart: 0.42) {
            if !reader.isOfflineExample, let cover = event.coverImage, !cover.isEmpty, let url = QuestifyCardArtwork.safeURL(cover) {
                Color.clear.overlay {
                    CYAsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image
                                .resizable()
                                .scaledToFill()
                        } else {
                            MPAsset.BannerCover.feNight
                                .resizable()
                                .scaledToFill()
                        }
                    }
                }
                .clipped()
            } else {
                MPAsset.BannerCover.feNight
                    .resizable()
                    .scaledToFill()
            }
        } caption: {
            HStack(spacing: CYDS.Space.x2) {
                if event.status != 0 {
                    OfficialEventStatusLabel(status: event.status, key: event.statusKey)
                        .cyText(.caption)
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, CYDS.Space.x1)
                        .cyGlass(in: Capsule())
                }
                if event.paused {
                    Label("official.status.paused", systemImage: "pause.circle")
                        .cyText(.caption)
                        .foregroundStyle(CYColor.warningText)
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, CYDS.Space.x1)
                        .cyGlass(in: Capsule())
                }
            }
            Text(verbatim: event.title.isEmpty ? "—" : event.title)
                .cyText(.display)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .cyHeroTitleRise()
            if let intro = presentation.intro {
                Text(verbatim: intro)
                    .cyText(.bodyCompact)
                    .opacity(0.88)
                    .lineLimit(2)
                    .accessibilityIdentifier(OfficialDetailID.overview)
            }
            HStack(spacing: CYDS.Space.x2) {
                Text(LocalizedStringKey(presentation.categoryKey))
                    .cyText(.meta)
                    .opacity(0.85)
                // MP official-detail/index.wxml:31: the 城瘾官方 organizer logo.
                ZStack {
                    Circle()
                        .fill(CYDS.Tone.raised)
                    MPAsset.BrandLogo.cyLogoMark
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(4)
                }
                .frame(width: 22, height: 22)
                .overlay(Circle().strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
                .accessibilityHidden(true)
                Text("official.detailParity.organizer")
                    .cyText(.meta)
                    .opacity(0.85)
                // The city moved to the overview location card under the facts (MP `od-location`).
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(OfficialDetailID.organizer)
            if let countdown = event.countdown(now: Date()) {
                OfficialCountdownText(value: countdown, target: event.countdownTarget)
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYColor.warningText)
            }
        }
    }

    private func tasksSection(event: OfficialEvent, presentation: OfficialEventDetailPresentation) -> some View {
        CYGroupedSectionCard {
            HStack {
                Text("official.detailParity.tasks.heading")
                    .cyText(.sectionTitle)
                Spacer()
                if let key = presentation.eligibilityKey {
                    Text(LocalizedStringKey(key))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
            .accessibilityIdentifier(OfficialDetailID.tasks)
            if event.signed != true {
                Text("roam.official.signupFirst")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            if event.paused {
                if let reason = presentation.pausedReason {
                    Text("official.detailParity.tasks.paused \(reason)").cyText(.meta).foregroundStyle(CYColor.dangerText)
                } else {
                    Text("official.detailParity.tasks.pausedDefault").cyText(.meta).foregroundStyle(CYColor.dangerText)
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
                Text("activityR3.official.detail.tasks.empty")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            ForEach(Array(presentation.missions.enumerated()), id: \.element.index) { _, mission in
                let topicID = mission.binding?.themeTopicID
                let linked = event.missions.indices.contains(mission.index)
                    ? OfficialDetailTopicLinks.linkedTopic(event.missions[mission.index], signed: event.signed == true) : nil
                if let topicLinks, let linked {
                    NavigationLink { topicLinks.destination(linked) } label: {
                        HStack {
                            OfficialDetailMissionRow(mission: mission, topicName: topicID.flatMap { topicNames[$0] })
                            Spacer(minLength: CYDS.Space.x2)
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
        }
    }

    private func participationSection(event: OfficialEvent, page: OfficialEventDetailPageState) -> some View {
        CYGroupedSectionCard("official.participation") {
            Text(LocalizedStringKey(reader.isAuthenticated ? event.participationKey : event.statusKey))
                .cyText(.body)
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
                    }
                    // Missing progress is an em dash (page state), a literal 0 stays "0".
                    else { LabeledContent("official.progress", value: page.progressText) }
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
            CYGroupedSectionCard {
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
            Text(LocalizedStringKey(presentation.cta.key))
                .cyText(.label, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
                .frame(maxWidth: .infinity, minHeight: CYDS.Size.button)
                .background(CYDS.Tone.raised, in: Capsule())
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
struct OfficialCollectiveHeadline: View {
    let percent: Int?
    var body: some View {
        if let percent {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "\(percent)%").cyText(.dataXL)
                Text("official.detailParity.collective.lit").font(.footnote).foregroundStyle(.secondary)
            }
        } else {
            Text("activityR3.official.detail.collective.pending").font(.headline).foregroundStyle(.secondary)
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
            Text("activityR3.official.detail.collective.goal \(threshold)").monospacedDigit().foregroundStyle(.secondary)
        }
    }
}
