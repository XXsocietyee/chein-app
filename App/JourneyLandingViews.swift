import SwiftUI

// Mini-program `subpackageJourney/pages/landing` (referral / gift / seat invite landing, P1 + P4 + P5),
// `pages/seats` (opening lobby, P5) and `pages/promo` (invites and earnings, P2).
// Opening a link is read-only. Gift and seat claims stay OFF (`MPCommerceGate.claimsEnabled`); promo is read-only and
// never offers a withdrawal. Facts come from the bindings; unknown counts render as an em dash.

// MARK: - Shared: play-mode tiles (join-view)

enum JourneyScopeText: String, Equatable {
    case perMember = "PER_MEMBER", perTeam = "PER_TEAM", sharedWorld = "SHARED_WORLD"
    var label: LocalizedStringKey {
        switch self {
        case .perMember: "mp.journey.scope.perMember"
        case .perTeam: "mp.journey.scope.perTeam"
        case .sharedWorld: "mp.journey.scope.sharedWorld"
        }
    }
}

struct JourneyModeRule: Identifiable, Equatable {
    enum Kind: String { case hint, progress, score, team }
    let kind: Kind
    /// Scope for hint / progress / score; nil for the team row.
    let scope: JourneyScopeText?
    /// "3/5" for the team row.
    let teamText: String?
    let on: Bool
    var id: String { kind.rawValue }

    var title: LocalizedStringKey {
        switch kind {
        case .hint: "mp.journey.rule.hint"
        case .progress: "mp.journey.rule.progress"
        case .score: "mp.journey.rule.score"
        case .team: "mp.journey.rule.team"
        }
    }
}

struct JourneyModeTile: Identifiable, Equatable {
    enum Name: Equatable { case together, compete, solo }
    enum Sub: Equatable { case teamScore, rankAfter }
    let key: String
    let name: Name
    let sub: Sub?
    /// Unavailable reason sentence ("team mode is off for this theme", "update the app"...).
    let reason: String?
    let available: Bool
    let rules: [JourneyModeRule]
    var id: String { key }

    var nameText: Text {
        switch name {
        case .together: Text("mp.journey.mode.together")
        case .compete: Text("mp.journey.mode.compete")
        case .solo: Text("mp.journey.mode.solo")
        }
    }
    var symbol: String {
        switch name {
        case .together: "person.3.fill"
        case .compete: "flag.checkered"
        case .solo: "figure.walk"
        }
    }
    var subText: Text? {
        if let reason { return Text(verbatim: reason) }
        switch sub {
        case .teamScore: return Text("mp.journey.mode.sub.teamScore")
        case .rankAfter: return Text("mp.journey.mode.sub.rankAfter")
        case nil: return nil
        }
    }
}

/// "How to play" tiles. More than one tile is a radio group that only switches the rules below (nothing is written).
struct JourneyModeTilesView: View {
    let tiles: [JourneyModeTile]
    @Binding var active: String?
    var showsRules = true
    /// Lobby tiles (seats page) are informational only: no radio, no selection.
    var selectable = true
    @Namespace private var ring
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @QuestifyReduceMotion private var reduceMotion

    private var activeTile: JourneyModeTile? { tiles.first { $0.key == active } }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            // N-r11-3: a plain system section heading.
            Text("mp.journey.howToPlay").font(.headline).accessibilityAddTraits(.isHeader)
            let tileLayout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.md)) : AnyLayout(HStackLayout(spacing: CYSpacing.md))
            tileLayout {
                ForEach(Array(tiles.enumerated()), id: \.element.id) { index, tile in
                    tileView(tile, multi: selectable && tiles.count > 1).cyStaggerAppear(index)
                }
            }
            if showsRules, let tile = activeTile, !tile.rules.isEmpty {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    ForEach(Array(tile.rules.enumerated()), id: \.element.id) { offset, rule in
                        if offset > 0 { Divider() }
                        LabeledContent {
                            if let scope = rule.scope { Text(scope.label) } else { Text(verbatim: MPText.orDash(rule.teamText)) }
                        } label: {
                            Label {
                                Text(rule.title)
                            } icon: {
                                Image(systemName: rule.on ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(rule.on ? CYColor.brand : CYDS.Tone.text2)
                            }
                        }
                        .accessibilityElement(children: .combine)
                        // a11y-dt r3: on / off was only the circle glyph; VoiceOver now says it before the scope.
                        .accessibilityValue(Text(rule.on ? "a11y.value.on" : "a11y.value.off") + Text(verbatim: ", ")
                            + (rule.scope.map { Text($0.label) } ?? Text(verbatim: MPText.orDash(rule.teamText))))
                    }
                }
                .padding(CYDS.Space.x3)
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                .id(tile.key)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .cyAnimation(value: active)
    }

    /// Lobby tiles (not selectable) are plain information, not disabled buttons, so VoiceOver does not say "dimmed, button".
    @ViewBuilder private func tileView(_ tile: JourneyModeTile, multi: Bool) -> some View {
        let on = tile.key == active
        if multi {
            Button {
                guard tile.key != active else { return }
                active = tile.key
            } label: { tileLabel(tile, multi: multi, on: on) }
            .buttonStyle(.plain)
            .accessibilityAddTraits(on ? [.isSelected] : [])
            .accessibilityIdentifier("journey.mode.\(tile.key)")
            .cyHaptic(.impactLight, trigger: on)
        } else {
            tileLabel(tile, multi: multi, on: on)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("journey.mode.\(tile.key)")
        }
    }

    private func tileLabel(_ tile: JourneyModeTile, multi: Bool, on: Bool) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            HStack {
                Image(systemName: tile.symbol).font(CYTypography.cardTitle).accessibilityHidden(true)
                Spacer()
                if multi {
                    ZStack {
                        Circle().strokeBorder(CYColor.borderStrong, lineWidth: 2).frame(width: 22, height: 22)
                        if on { Circle().fill(CYColor.selection).frame(width: 12, height: 12).matchedGeometryEffect(id: "dot", in: ring) }
                    }
                    .accessibilityHidden(true)
                }
            }
            tile.nameText.cyText(.sectionTitle)
            if let sub = tile.subText { sub.cyText(.meta).foregroundStyle(CYColor.textSecondary).fixedSize(horizontal: false, vertical: true) }
        }
        .foregroundStyle(tile.available ? CYColor.textPrimary : CYColor.textTertiary)
        .padding(CYSpacing.lg)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
        .background(CYNight.ink1, in: RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous)
            .strokeBorder(on && multi ? CYColor.selection : CYColor.borderSubtle, lineWidth: on && multi ? 2 : 1))
    }
}

// MARK: - Landing

/// Landing link (`k` r / g / s, `t` token, `aid`, `tid`).
struct JourneyLandingLink: Hashable {
    enum Kind: String { case referral = "r", gift = "g", seat = "s" }
    let kind: Kind
    let token: String
    let activityID: String?
    let topicID: String?

    init?(query: [String: String]) {
        let activity = Self.optionalID(query["aid"])
        let topic = Self.optionalID(query["tid"])
        guard let raw = query["k"], let kind = Kind(rawValue: raw), let token = query["t"], Self.token(token),
              activity != .invalid, topic != .invalid else { return nil }
        self.kind = kind
        self.token = token
        self.activityID = activity.value
        self.topicID = topic.value
    }

    /// Same bounds as a custom-scheme token, plus path metacharacters that must not survive into a later request.
    private static func token(_ value: String) -> Bool {
        guard !value.isEmpty, value.utf16.count <= 512,
              value.unicodeScalars.allSatisfy({ $0.value >= 32 && $0.value != 127 }),
              value != ".", value != "..", !value.contains(".."), !value.contains("\\") else { return false }
        let lowered = value.lowercased()
        return !lowered.contains("%2e") && !lowered.contains("%2f") && !lowered.contains("%5c") && !lowered.contains("%00")
    }

    /// Missing or empty is absent. A present value must be a positive canonical decimal.
    private static func optionalID(_ raw: String?) -> ParsedID {
        guard let raw, !raw.isEmpty else { return .absent }
        guard raw.utf8.count <= 18, raw.utf8.allSatisfy({ (48...57).contains($0) }),
              let value = Int(raw), value > 0, String(value) == raw else { return .invalid }
        return .value(raw)
    }

    private enum ParsedID: Equatable {
        case absent, invalid, value(String)
        var value: String? { if case .value(let id) = self { return id }; return nil }
    }
}

struct JourneyPerson: Equatable {
    let name: String
    let avatarURL: URL?
    var initial: String { String(name.trimmingCharacters(in: .whitespaces).prefix(1)) }
}

struct JourneyFact: Identifiable, Equatable {
    enum Kind: String { case inviteValid, signupClosed, claimBy, seat }
    let kind: Kind
    /// Formatted Beijing time for `inviteValid` / `claimBy`; unused for `signupClosed`.
    let value: String
    var id: String { kind.rawValue }
    var title: LocalizedStringKey {
        switch kind {
        case .inviteValid: "mp.landing.fact.invite"
        case .signupClosed: "mp.landing.fact.signup"
        case .claimBy: "mp.landing.fact.claim"
        case .seat: "mp.landing.fact.seat"
        }
    }
    /// Mini-program fact values: "… 前有效", "… 前领取", "已关闭".
    var valueText: Text {
        switch kind {
        case .inviteValid: Text("mp.seats.validUntil \(value)")
        case .claimBy: Text("mp.landing.fact.claimBy \(value)")
        case .signupClosed: Text("mp.landing.fact.closed")
        case .seat: Text(verbatim: value)
        }
    }
}

enum JourneyLandingHeadline: Equatable {
    case referral, gift, seat, seatClaimed, giftClaimed
    var text: Text {
        switch self {
        case .referral: Text("mp.landing.headline.referral")
        case .gift: Text("mp.landing.headline.gift")
        case .seat: Text("mp.landing.headline.seat")
        case .seatClaimed: Text("mp.landing.headline.seatClaimed")
        case .giftClaimed: Text("mp.landing.headline.giftClaimed")
        }
    }
}

enum JourneyLandingPrimary: Equatable {
    case view, claimGift, claimSeat, checkClaimResult, buyOwn, enterRun
    var isClaim: Bool { self == .claimGift || self == .claimSeat || self == .checkClaimResult }
    var title: LocalizedStringKey {
        switch self {
        case .view: "mp.landing.view"
        case .claimGift: "mp.landing.claim"
        case .claimSeat: "mp.landing.claimSeat"
        case .checkClaimResult: "mp.landing.checkResult"
        case .buyOwn: "mp.landing.buyOwn"
        case .enterRun: "mp.landing.enterRun"
        }
    }
}

struct JourneyLandingContent: Equatable {
    var headline: JourneyLandingHeadline
    var inviter: JourneyPerson?
    var title: String?
    var seatNo: String?
    var facts: [JourneyFact]
    var tiles: [JourneyModeTile]
    var activeMode: String?
    var primary: JourneyLandingPrimary?
    var busy = false
    var claimDone = false
    var actionError: String?
}

enum JourneyLandingPhase: Equatable {
    case loading
    case missing
    case failed
    /// Server state sentence (expired / revoked / already claimed). `success` draws the calm "claimed" art.
    case invalid(reason: String, success: Bool)
    case ready(JourneyLandingContent)
}

/// Logic stub for Cursor: `/api/referral/landing/referral|gift`, `/api/play/player-journey/choices`; claims stay unbound.
@MainActor protocol JourneyLandingBinding: AnyObject, Observable {
    var phase: JourneyLandingPhase { get }
    /// Page the primary opens (去看看 → activity / topic). The host pushes it and clears it on back.
    var route: MPParityRoute? { get set }
    func load()
    func selectMode(_ key: String)
    func primary()
}

@MainActor struct JourneyLandingHost: View {
    let binding: any JourneyLandingBinding
    var onBrowse: (() -> Void)? = nil
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        JourneyLandingView(phase: binding.phase, onRetry: { binding.load() }, onSelectMode: { binding.selectMode($0) }, onPrimary: { binding.primary() },
                           // JLAND-10: MP 先逛逛 = switchTab home; without a root tab switch it still closes the landing.
                           onBrowse: onBrowse ?? (rootTabSwitch.isAvailable ? { dismiss(); rootTabSwitch(.home) } : { dismiss() }))
            .task { binding.load() }
            // JLAND-r7-1: account switch re-reads stay here (landing onShow after the sign-in sheet closes).
            .onChange(of: PlayerJourneySignInBridge.shared.presented) { was, now in if was && !now { binding.load() } }
            .mpParityRouteDestination(Binding(get: { binding.route }, set: { binding.route = $0 }))
            .cyPlainPlayer()
    }
}

struct JourneyLandingView: View {
    @Environment(\.dismiss) private var backFromMissing
    /// MP missing link: navigateBack (the sheet / push closes).
    private func missingBack() { backFromMissing() }
    static func claimLanded(_ was: Bool, _ now: Bool) -> Bool { !was && now }
    static func claimRefused(_ was: String?, _ now: String?) -> Bool { now != nil && now != was }
    let phase: JourneyLandingPhase
    let onRetry: () -> Void
    let onSelectMode: (String) -> Void
    let onPrimary: () -> Void
    /// "Browse first": back to Home without claiming. Nil hides it.
    let onBrowse: (() -> Void)?
    @State private var heroScrolledAway = false

    var body: some View {
        Group {
            switch phase {
            case .loading:
                CYLoadingStateView(rows: 3).padding(CYSpacing.pageHorizontal).frame(maxHeight: .infinity, alignment: .top)
                    .accessibilityIdentifier("journeyLanding.loading")
            case .missing:
                // QA-226: MP landing onStateCta: back when a page is below, else 首页. The landing's 先逛逛 goes home
                // (`onBrowse`), so a link opened on its own leaves through it.
                if let onBrowse {
                    CYEmptyState(systemImage: "link", "mp.common.linkExpired", messageIdentifier: "journeyLanding.missing",
                                 actionTitle: "topic.detail.backHome", actionIdentifier: "journeyLanding.back", action: onBrowse).frame(maxHeight: .infinity)
                } else {
                    CYEmptyState(systemImage: "link", "mp.common.linkExpired", messageIdentifier: "journeyLanding.missing",
                                 actionTitle: "action.back", actionIdentifier: "journeyLanding.back", action: { missingBack() }).frame(maxHeight: .infinity)
                }
            case .failed:
                CYErrorState("mp.landing.error", onRetry: onRetry).frame(maxHeight: .infinity).accessibilityIdentifier("journeyLanding.error")
            case .invalid(let reason, let success):
                CYStateLayout(kind: success ? .notices : .generic, title: Text(verbatim: reason))
                    .frame(maxHeight: .infinity).accessibilityIdentifier("journeyLanding.invalid")
            case .ready(let content):
                ready(content)
            }
        }
        .background(CYDS.Tone.bg)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func ready(_ content: JourneyLandingContent) -> some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                landingHero(content)
                if !content.tiles.isEmpty {
                    CYGroupedSectionCard {
                        JourneyModeTilesView(tiles: content.tiles, active: Binding(get: { content.activeMode }, set: { if let key = $0 { onSelectMode(key) } }))
                    }
                }
                if !content.facts.isEmpty {
                    CYGroupedSectionCard {
                        ForEach(Array(content.facts.enumerated()), id: \.element.id) { offset, fact in
                            if offset > 0 { Divider() }
                            LabeledContent { fact.valueText.monospacedDigit() } label: { Text(fact.title) }
                        }
                    }
                }
            }
            .padding(.bottom, (content.primary != nil || content.actionError != nil) ? 148 : CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg)
        .ignoresSafeArea(edges: .top)
        .toolbarBackground(heroScrolledAway ? .visible : .hidden, for: .navigationBar)
        .cyTracksHeroScroll($heroScrolledAway)
        .cyFloatingPrimary {
            if content.primary != nil || content.actionError != nil {
                VStack(spacing: CYDS.Space.x2) {
                    if let primary = content.primary {
                        // JLAND-r11-1 / -2: seat and gift claims are live (`seatClaimsEnabled`, `journeyGiftClaimsEnabled`).
                        // A 查询领取结果 only follows a sent claim.
                        if primary == .claimGift && !MPCommerceGate.journeyGiftClaimsEnabled {
                            MPGatedNote(text: Text("mp.gate.claim"), identifier: "journeyLanding.claimOff")
                        } else {
                            Button(action: onPrimary) {
                                HStack(spacing: CYDS.Space.x2) {
                                    if content.busy { ProgressView() }
                                    else if content.claimDone { Image(systemName: "checkmark").accessibilityHidden(true) }
                                    Text(primary.title)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.cy(.primary))
                            .disabled(content.busy || content.claimDone)
                            .accessibilityIdentifier("journeyLanding.primary")
                            // Next round (motion): success when the claim lands, warning with the MP inline error.
                            .cyHaptic(.success, trigger: content.claimDone, where: Self.claimLanded)
                            .cyHaptic(.warning, trigger: content.actionError, where: Self.claimRefused)
                        }
                    }
                    if let error = content.actionError { MPInlineError(text: Text(verbatim: error)) }
                    if let onBrowse {
                        Button("mp.landing.browse", action: onBrowse)
                            .buttonStyle(.cy(.text, fullWidth: false))
                            .accessibilityIdentifier("journeyLanding.browse")
                    }
                }
            }
        }
    }

    private func landingHero(_ content: JourneyLandingContent) -> some View {
        CYFullBleedHero(height: 360, blurStart: 0.34) {
            MPAsset.BannerCover.coverRoute
                .resizable()
                .scaledToFill()
        } caption: {
            VStack(spacing: CYDS.Space.x3) {
                content.headline.text
                    .cyText(.pageTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.center)
                    .contentTransition(.opacity)
                    .accessibilityAddTraits(.isHeader)
                    .cyHeroTitleRise()
                JourneyDuoView(inviter: content.inviter, seatNo: content.seatNo)
                if let name = content.inviter?.name {
                    Text(verbatim: name)
                        .cyText(.label)
                        .foregroundStyle(CYDS.Tone.text.opacity(0.85))
                }
                if let title = content.title {
                    // JLAND-9: a long route name wraps to two centred lines instead of overflowing the pill.
                    // mp-journey r3: MP `jn-pill jl-pill` — the route name sits in a capsule under the inviter.
                    Text(verbatim: title)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CYDS.Space.x3)
                        .padding(.vertical, CYDS.Space.x1)
                        .cyGlass(in: Capsule())
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}

private extension JourneyLandingPhase {
    var isReady: Bool { if case .ready = self { return true } else { return false } }
}

/// Inviter ↔ you, with three lights travelling the link; your side turns into the seat number once claimed.
struct JourneyDuoView: View {
    let inviter: JourneyPerson?
    let seatNo: String?
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            seat(ringDelay: 0) {
                if let inviter { MPAvatar(url: inviter.avatarURL, initial: inviter.initial, size: 72) }
                else { Image(systemName: "person.2.fill").font(CYTypography.sectionTitle).foregroundStyle(CYColor.textSecondary) }
            }
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(CYColor.borderSubtle).frame(height: 2)
                        ForEach(0..<3, id: \.self) { index in
                            let phase = reduceMotion ? Double(index + 1) / 4 : ((t / 1.8) + Double(index) / 3).truncatingRemainder(dividingBy: 1)
                            Circle().fill(CYNight.lantern).frame(width: 6, height: 6)
                                .offset(x: geo.size.width * phase - 3)
                                .opacity(reduceMotion ? 0.8 : sin(phase * .pi))
                        }
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .frame(height: 20)
            seat(ringDelay: 1.2) {
                if let seatNo {
                    Text(verbatim: seatNo).cyText(.dataXL).foregroundStyle(CYNight.ink0).monospacedDigit()
                        .transition(.scale.combined(with: .opacity))
                } else {
                    Image(systemName: "plus").font(CYTypography.sectionTitle).foregroundStyle(CYColor.textSecondary)
                }
            }
            .background { if seatNo != nil { Circle().fill(CYNight.lantern).frame(width: 72, height: 72) } }
            .cyAnimation(CYMotion.seal, value: seatNo)
        }
        .padding(.horizontal, CYSpacing.xl)
        .accessibilityHidden(true)
    }

    private func seat<Content: View>(ringDelay: Double, @ViewBuilder _ content: () -> Content) -> some View {
        ZStack {
            Circle().strokeBorder(CYColor.borderStrong, lineWidth: 1.5).frame(width: 88, height: 88)
            // jl-ring: each end breathes outward every 2.4 s, the two ends half a beat apart. Reduce Motion: no ring.
            if !reduceMotion {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                    let p = ((context.date.timeIntervalSinceReferenceDate + ringDelay) / 2.4).truncatingRemainder(dividingBy: 1)
                    Circle().strokeBorder(CYNight.lantern.opacity(0.6), lineWidth: 1.5)
                        .frame(width: 88, height: 88).scaleEffect(1 + p * 0.4).opacity(1 - p)
                }
                .allowsHitTesting(false)
            }
            Circle().fill(CYNight.ink2).frame(width: 72, height: 72)
            content()
        }
        .frame(width: 88, height: 88)
    }
}

// MARK: - Seats (opening lobby)

enum JourneySeatKind: String, Equatable {
    case me, verified, reserved, open, expired, invited, claimed
    var label: LocalizedStringKey {
        switch self {
        case .me: "mp.seats.state.me"
        case .verified: "mp.seats.state.verified"
        case .reserved: "mp.seats.state.reserved"
        case .open: "mp.seats.state.open"
        case .expired: "mp.seats.state.expired"
        case .invited: "mp.seats.state.invited"
        case .claimed: "mp.seats.state.claimed"
        }
    }
}

struct JourneySeatCircle: Identifiable, Equatable {
    let no: Int
    let kind: JourneySeatKind
    let avatarURL: URL?
    /// Only for the buyer; claimed seats show the seat number (recipient identity is not sent).
    let initial: String?
    let tappable: Bool
    var id: Int { no }
}

struct JourneyTransferSeat: Identifiable, Equatable {
    let no: Int
    var id: Int { no }
}

struct JourneyInvitedRow: Identifiable, Equatable {
    let invitationID: String
    let no: Int
    let kind: JourneySeatKind
    let expiresText: String?
    let canCancel: Bool
    /// JSEAT-r8-1: a phone-transferred seat (INVITED / CLAIMED) shows 称呼 + the server-masked number (MP `who`).
    var who: String? = nil
    var id: String { invitationID }
}

struct JourneySeatsContent: Equatable {
    var headName: String?
    var headCoverURL: String?
    var me: JourneyPerson?
    /// One-person tickets hide the party block.
    var showsParty: Bool
    var occupied: Int?
    var seatCount: Int?
    var circles: [JourneySeatCircle]
    var canInvite: Bool
    var openCount: Int
    var invited: [JourneyInvitedRow]
    /// Mode tiles show only for two or more seats.
    var multi: Bool
    var tiles: [JourneyModeTile]
    var canGoToStart: Bool
    var actionError: String?
    /// Share link for the invite card once the server issued a seat token; nil hides "send to a friend".
    var inviteShareURL: URL?
    /// 怎么玩 facts (Figma `204:15032`): stops and estimated minutes. The seats read does not return them today, so
    /// they stay nil there and the card is hidden rather than printing "—".
    var stopCount: Int? = nil
    var estimatedMinutes: Int? = nil
    /// JSEAT-r8-1: open seats (not seat 1) the buyer may transfer by phone (`seatPhoneTransferSupported`, MP `canTransfer`).
    var transferable: [Int] = []
}

enum JourneySeatsPhase: Equatable {
    case loading
    case missing
    /// JSEAT-6: no valid token is `.auth`. 403 stays `.denied`. A 401 that still had a session is `.failed`.
    case auth
    case denied(String?)
    case failed
    case ready(JourneySeatsContent)
}

/// Logic stub for Cursor: `/api/play/player-journey/seats`, choices, `/api/user/info`; invite / cancel writes are not in Core yet.
@MainActor protocol JourneySeatsBinding: AnyObject, Observable {
    var phase: JourneySeatsPhase { get }
    /// Page 去起点 / 编辑 opens. The host pushes it and clears it on back.
    var route: MPParityRoute? { get set }
    func load()
    func requestInvite()
    func cancelInvitation(_ id: String)
    func goToStart()
    func editMe()
    /// JSEAT-r8-1b (MP seats index.js:161-180): 转赠第 N 席 by phone. nil hides 转赠给同伴.
    var transferSeat: ((Int, String, String) async -> JourneySeatTransferOutcome)? { get }
    /// wave2 (MP seats `onShareAppMessage`): the held seat link was handed to the share sheet.
    func inviteShared()
    /// wave2 (MP seats `onShow`, skipping the first): back from another page or the background.
    func reloadOnShow()
}

extension JourneySeatsBinding {
    func inviteShared() {}
    func reloadOnShow() { load() }
}

@MainActor struct JourneySeatsHost: View {
    let binding: any JourneySeatsBinding
    /// JSEAT-r8-1b: the sheet's request id is ignored; Core keeps the MP retained id per form (JourneyLoopSource.swift:265).
    private var transferHandler: ((Int, String, String, String) async -> JourneySeatTransferOutcome)? {
        guard let transfer = binding.transferSeat else { return nil }
        return { seatNo, name, phone, _ in await transfer(seatNo, name, phone) }
    }
    @Environment(\.scenePhase) private var scenePhase
    /// MP `_deferShowRefresh`: the first show follows the load and does not read the seats twice.
    @State private var shown = false
    var body: some View {
        JourneySeatsView(phase: binding.phase, onRetry: { binding.load() }, onInvite: { binding.requestInvite() },
                         onCancel: { binding.cancelInvitation($0) }, onStart: { binding.goToStart() }, onEditMe: { binding.editMe() },
                         onSignIn: { PlayerJourneySignInBridge.shared.request() }, onTransfer: transferHandler,
                         onInviteShared: { binding.inviteShared() })
            .onAppear {
                if shown { binding.reloadOnShow() } else { shown = true; binding.load() }
            }
            .onChange(of: scenePhase) { was, now in if now == .active && was == .background { binding.reloadOnShow() } }
            // JSEAT-6: re-read once the shared sign-in sheet closes (MP onShow re-reads after login).
            .onChange(of: PlayerJourneySignInBridge.shared.presented) { was, now in if was && !now { binding.load() } }
            .mpParityRouteDestination(Binding(get: { binding.route }, set: { binding.route = $0 }))
            .cyPlainPlayer()
    }
}

struct JourneySeatsView: View {
    @Environment(\.dismiss) private var backFromMissing
    /// MP missing link: navigateBack (the sheet / push closes).
    private func missingBack() { backFromMissing() }
    let phase: JourneySeatsPhase
    let onRetry: () -> Void
    let onInvite: () -> Void
    let onCancel: (String) -> Void
    let onStart: () -> Void
    let onEditMe: () -> Void
    var onSignIn: () -> Void = {}
    /// JSEAT-r8-1: `POST /api/play/seat-invitations/transfer-phone` (seat no, 称呼, phone, request id). nil hides 转赠给同伴.
    var onTransfer: ((Int, String, String, String) async -> JourneySeatTransferOutcome)? = nil
    /// wave2: the seat link went out through the share sheet (one token per empty seat).
    var onInviteShared: () -> Void = {}
    @State private var inviteShown = false
    @State private var cancelTarget: JourneyInvitedRow?
    @State private var transferSeat: JourneyTransferSeat?
    /// N-JOURNEY-2 (r10): the start asks once in a system dialog instead of a hold gesture.
    @State private var confirmStart = false
    @State private var heroScrolledAway = false

    var body: some View {
        Group {
            switch phase {
            case .loading:
                CYLoadingStateView(rows: 3).padding(CYSpacing.pageHorizontal).frame(maxHeight: .infinity, alignment: .top)
                    .accessibilityIdentifier("journeySeats.loading")
            case .missing:
                CYEmptyState(systemImage: "link", "mp.common.linkExpired", messageIdentifier: "journeySeats.missing",
                             actionTitle: "action.back", actionIdentifier: "journeySeats.back", action: { missingBack() }).frame(maxHeight: .infinity)
            case .auth:
                CYEmptyState(systemImage: "person.crop.circle", "mp.seats.auth", messageIdentifier: "journeySeats.auth",
                             actionTitle: "mp.common.signIn", actionIdentifier: "journeySeats.signIn", action: onSignIn)
                    .frame(maxHeight: .infinity)
            case .denied(let message):
                CYStateLayout(kind: .generic, title: message.map { Text(verbatim: $0) } ?? Text("mp.seats.denied"))
                    .frame(maxHeight: .infinity).accessibilityIdentifier("journeySeats.denied")
            case .failed:
                CYErrorState("mp.seats.error", retryTitle: "mp.common.reload", onRetry: onRetry).frame(maxHeight: .infinity)
                    .accessibilityIdentifier("journeySeats.error")
            case .ready(let content):
                ready(content)
            }
        }
        .cyPushedChrome(domain: .player)
        // JSEAT-8: MP subpackageJourney/pages/seats/index.wxml:3-4 — the bar title is 开局大厅.
        .navigationTitle(Text("mp.seats.title"))
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if let target = cancelTarget {
                PlayAreaSeatCancelModal(seatNo: target.no, onConfirm: {
                    onCancel(target.invitationID)
                    cancelTarget = nil
                }, onCancel: { cancelTarget = nil })
            }
        }
        .cyDomainScreen(.player)
    }

    static func inviteIssued(_ was: URL?, _ now: URL?) -> Bool { was == nil && now != nil }
    static func invitationWithdrawn(_ was: Int, _ now: Int) -> Bool { now < was }
    static func seatActionRefused(_ was: String?, _ now: String?) -> Bool { now != nil && now != was }

    private func ready(_ content: JourneySeatsContent) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                // mp-journey r3: MP seats wxml order — 1 主题头 (cover above name) + 以谁身份游玩, 2 一起玩的人, 3 怎么玩.
                seatsHero(content)
                if let me = content.me, !me.name.isEmpty {
                    CYGroupedSectionCard {
                        Button(action: onEditMe) {
                            LabeledContent {
                                HStack(spacing: CYDS.Space.x1) {
                                    Text("mp.seats.edit")
                                    Image(systemName: "chevron.right").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text3).accessibilityHidden(true)
                                }
                            } label: { Text("mp.seats.playAs \(me.name)") }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    // MP seats wxml `lb-me` aria-label: 以 {{me.name}} 身份游玩，编辑.
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(G1TJ.text("g1tj.seats.playAsEdit \(me.name)"))
                    .accessibilityIdentifier("journeySeats.editMe")
                }
                if content.showsParty {
                    CYGroupedSectionCard { party(content) }
                }
                // MP section 3 怎么玩: the route facts card sits in the same slot, above the mode tiles.
                JourneyLobbyHowToCard(stops: content.stopCount, minutes: content.estimatedMinutes)
                if content.multi && !content.tiles.isEmpty {
                    CYGroupedSectionCard {
                        JourneyModeTilesView(tiles: content.tiles, active: .constant(nil), showsRules: false, selectable: false)
                    }
                }
                if content.showsParty && (!content.invited.isEmpty || content.actionError != nil || (onTransfer != nil && !content.transferable.isEmpty)) {
                    if let error = content.actionError {
                        MPInlineError(text: Text(verbatim: error))
                            .padding(.horizontal, CYDS.Space.pageX)
                    }
                    if !content.invited.isEmpty {
                        CYGroupedSectionCard {
                            ForEach(Array(content.invited.enumerated()), id: \.element.id) { offset, row in
                                if offset > 0 { Divider() }
                                HStack(spacing: CYDS.Space.x3) {
                                    Text(verbatim: String(row.no)).cyText(.cardTitle).monospacedDigit().frame(minWidth: 28)
                                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                        // JSEAT-r8-1 (MP `item.who || item.label`, then label as the sub line).
                                        if let who = row.who {
                                            Text(verbatim: who).cyText(.body)
                                            Text(row.kind.label).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                                        } else {
                                            Text(row.kind.label).cyText(.body)
                                            if let expires = row.expiresText { Text("mp.seats.validUntil \(expires)").cyText(.meta).foregroundStyle(CYDS.Tone.text2) }
                                        }
                                    }
                                    Spacer()
                                    if row.canCancel {
                                        // verify-r1 2.4 / MC-20 pattern: 撤回 lives in the row's ⋯ menu, not as a small red word.
                                        Menu {
                                            Button("mp.seats.cancel", role: .destructive) { cancelTarget = row }
                                                .accessibilityIdentifier("journeySeats.cancel.\(row.no)")
                                        } label: {
                                            Image(systemName: "ellipsis")
                                                .cyText(.body)
                                                .foregroundStyle(CYDS.Tone.text2)
                                                .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                                                .contentShape(Rectangle())
                                        }
                                        // MP seats wxml aria-label 撤回第{{item.no}}席邀请 (the menu holds only 撤回).
                                        .accessibilityLabel(G1TJ.text("g1tj.seats.cancelSeat \(row.no)"))
                                        .accessibilityIdentifier("journeySeats.more.\(row.no)")
                                    }
                                }
                            }
                        }
                    }
                    if onTransfer != nil && !content.transferable.isEmpty {
                        CYGroupedSectionCard {
                            ForEach(Array(content.transferable.map(JourneyTransferSeat.init).enumerated()), id: \.element.id) { offset, seat in
                                if offset > 0 { Divider() }
                                HStack(spacing: CYDS.Space.x3) {
                                    Text(verbatim: String(seat.no)).cyText(.cardTitle).monospacedDigit().frame(minWidth: 28)
                                    Text("mp.seats.transferable").cyText(.body)
                                    Spacer()
                                    Button("mp.seats.transfer.open") { transferSeat = seat }
                                        .buttonStyle(.cy(.text, fullWidth: false))
                                        .accessibilityLabel(Text("mp.seats.transfer.a11y \(seat.no)"))
                                        .accessibilityIdentifier("journeySeats.transfer.\(seat.no)")
                                }
                            }
                        }
                    }
                }
            }
            .padding(.bottom, content.canGoToStart ? 112 : CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg)
        .ignoresSafeArea(edges: .top)
        .toolbarBackground(heroScrolledAway ? .visible : .hidden, for: .navigationBar)
        .cyTracksHeroScroll($heroScrolledAway)
        .cyRefreshable { onRetry() }
        .cyFloatingPrimary {
            if content.canGoToStart {
                // N-JOURNEY-2 (r10): floating 52pt primary 去起点 (MP subpackageJourney/pages/seats/index.wxml goStart)
                // and a system confirmation dialog in place of the hold gesture; the caption is the dialog message.
                Button { confirmStart = true } label: {
                    Label("mp.seats.goStart", systemImage: "flag.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary))
                .accessibilityIdentifier("journeySeats.start")
            }
        }
        .cyDialogSheet(Text("mp.seats.goStart"), isPresented: $confirmStart, titleVisibility: .visible) {
            Button("mp.seats.goStart") { onStart() }
        } message: {
            Text("mp.seats.holdCaption")
        }
        // Next round (motion): success when the server issues the invite link, success when a 撤回 lands, warning with the MP inline error.
        .cyHaptic(.success, trigger: content.inviteShareURL, where: Self.inviteIssued)
        .cyHaptic(.success, trigger: content.invited.count, where: Self.invitationWithdrawn)
        .cyHaptic(.warning, trigger: content.actionError, where: Self.seatActionRefused)
        .cySheet(isPresented: $inviteShown) { JourneyInviteSheet(content: content, onShared: onInviteShared) }
        .cySheet(item: $transferSeat) { seat in
            if let onTransfer {
                JourneySeatTransferSheet(seatNo: seat.no, submit: { name, phone, id in await onTransfer(seat.no, name, phone, id) },
                                         onDone: onRetry)
            }
        }
    }

    private func seatsHero(_ content: JourneySeatsContent) -> some View {
        CYFullBleedHero(height: content.headCoverURL != nil ? 260 : 200, blurStart: 0.36) {
            if let cover = content.headCoverURL, !cover.isEmpty {
                CYCachedAsyncImage(cover, role: .cover)
            } else {
                MPAsset.BannerCover.coverRoute
                    .resizable()
                    .scaledToFill()
            }
        } caption: {
            // JSEAT-8: 开局大厅 is the navigation title; the topic name stays as a headline.
            if let name = content.headName {
                Text(verbatim: name)
                    .cyText(.pageTitle)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .cyHeroTitleRise()
            }
        }
    }

    private func party(_ content: JourneySeatsContent) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            HStack {
                // JSEAT-9: MP seats.wxss `.lb-party__h` is body size, bold; the count `.lb-party__n` is body, secondary.
                Text("mp.seats.party").cyText(.bodyMedium).accessibilityAddTraits(.isHeader)
                Text(verbatim: content.occupied.map { o in "\(o)/\(MPText.orDash(content.seatCount))" } ?? MPText.orDash(content.seatCount))
                    .cyText(.body).monospacedDigit().foregroundStyle(CYColor.textSecondary)
                Spacer()
                if content.openCount > 0 {
                    CYStatusTag("mp.seats.waiting", state: .neutral).accessibilityIdentifier("journeySeats.waiting")
                }
                if content.canInvite || !content.invited.isEmpty {
                    Button("mp.seats.invite") { openInvite(content) }
                        .cyText(.body).frame(minHeight: CYSpacing.minTouchTarget)
                        .disabled(!content.canInvite)
                        .accessibilityIdentifier("journeySeats.invite")
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CYSpacing.lg) {
                    ForEach(content.circles) { circle in
                        // verify-r1 2.4: a seat you cannot tap is not a disabled button. A disabled plain button dims
                        // its whole label, which is what made the 房主 badge and the 我 seat unreadable.
                        Group {
                            if circle.tappable {
                                Button { openInvite(content) } label: { seatCircle(circle) }
                                    .buttonStyle(.plain)
                            } else {
                                seatCircle(circle)
                                    .accessibilityElement(children: .ignore)
                            }
                        }
                        .accessibilityLabel(Text("mp.seats.seatLabel \(circle.no)") + Text(verbatim: " ") + Text(circle.kind.label))
                        .accessibilityIdentifier("journeySeats.seat.\(circle.no)")
                    }
                }
                .padding(.vertical, CYSpacing.xs)
                // The "me" ring draws 3 pt outside its 56 pt circle; inset the row so the first seat is not clipped.
                .padding(.horizontal, CYSpacing.xs)
            }
        }
    }

    private func seatCircle(_ circle: JourneySeatCircle) -> some View {
        VStack(spacing: CYSpacing.xs) {
            ZStack(alignment: .bottom) {
                if circle.kind == .open {
                    Circle().strokeBorder(CYColor.borderStrong, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])).frame(width: 56, height: 56)
                    Image(systemName: "plus").accessibilityHidden(true).foregroundStyle(CYColor.textSecondary).frame(width: 56, height: 56)
                } else if circle.kind == .invited {
                    Circle().strokeBorder(CYColor.textPrimary, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])).frame(width: 56, height: 56)
                        .overlay(Text(verbatim: String(circle.no)).cyText(.cardTitle).monospacedDigit())
                } else if circle.kind == .me {
                    MPAvatar(url: circle.avatarURL, initial: circle.initial ?? "", size: 56)
                        .overlay(Circle().strokeBorder(CYColor.textPrimary, lineWidth: 2).padding(-3))
                } else {
                    Circle().fill(CYColor.bgElevated).frame(width: 56, height: 56)
                        .overlay(Text(verbatim: String(circle.no)).cyText(.cardTitle).monospacedDigit())
                }
                if circle.kind == .me {
                    // verify-r1 2.4: 房主 was brown text on a brown fill. Neutral tag with a crown: ink on a light chip.
                    Label { Text("mp.seats.host") } icon: { Image(systemName: "crown.fill") }
                        .labelStyle(.titleAndIcon)
                        .cyText(.micro, weight: .semibold)
                        .foregroundStyle(CYDomainPalette(.player).actionPrimaryFg)
                        .padding(.horizontal, CYSpacing.xs).padding(.vertical, 2)
                        .background(CYDomainPalette(.player).actionPrimaryBg, in: Capsule()).offset(y: CYSpacing.sm)
                }
            }
            // polish-d-r1: every seat reserves the 房主 badge's overhang, so the badge never sits on the label and
            // all labels stay on one baseline.
            .padding(.bottom, CYSpacing.md)
            // JSEAT-11: only the expired circle dims; its 已过期 label keeps textSecondary contrast.
            .opacity(circle.kind == .expired ? 0.45 : 1)
            Text(circle.kind.label).cyText(.caption).foregroundStyle(CYColor.textSecondary)
        }
        .frame(minWidth: CYSpacing.minTouchTarget)
    }

    private func openInvite(_ content: JourneySeatsContent) {
        guard content.canInvite else { return }
        if content.inviteShareURL == nil { onInvite() }
        inviteShown = true
    }
}

/// 怎么玩 (Figma `204:15032`): N 站 · 约 N 分钟 · 需要到场. Rows with unknown facts are left out; with neither fact known the
/// card is not drawn (the arrival row alone would not explain the play).
struct JourneyLobbyHowToCard: View {
    let stops: Int?
    let minutes: Int?
    var body: some View {
        if stops != nil || minutes != nil {
            CYGroupedSectionCard {
                if let stops { row("point.topleft.down.to.point.bottomright.curvepath", Text("mp.seats.howTo.stops \(stops)"), Text("mp.seats.howTo.stopsNote")) }
                if let minutes { row("clock", Text("mp.seats.howTo.minutes \(minutes)"), Text("mp.seats.howTo.minutesNote")) }
                row("mappin", Text("mp.seats.howTo.arrive"), Text("mp.seats.howTo.arriveNote"))
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("journeySeats.howTo")
        }
    }
    private func row(_ symbol: String, _ title: Text, _ note: Text) -> some View {
        HStack(alignment: .top, spacing: CYDS.Space.x3) {
            Image(systemName: symbol).cyText(.body).foregroundStyle(CYDS.Tone.text2).frame(width: 24).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                title.cyText(.label, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                note.cyText(.meta).foregroundStyle(CYDS.Tone.text2)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Unified invite card (cover, inviter, seats left) with a system share for the seat link.
private struct JourneyInviteSheet: View {
    let content: JourneySeatsContent
    /// wave2 (MP seats `onShareAppMessage`): called after the system share completes with the current link.
    var onShared: () -> Void = {}
    /// The link handed to the open share sheet; it stays fixed while the next seat's link is requested.
    @State private var sharing: JourneySharedLink?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    /// seats-save (r10): the invite card rendered once for the system share sheet (Save Image lives there).
    @State private var inviteImage: Image?

    var body: some View {
        VStack(spacing: CYSpacing.lg) {
            // G8-J: MP share-card `sc-h` heading 邀请好友 (subpackageRoam/components/cy/share-card/index.js:98).
            G8JJ.text("g8jj.invite.heading").font(.headline).accessibilityAddTraits(.isHeader)
            inviteCard
            if let url = content.inviteShareURL {
                // wave2: a system share with a completion, so a sent link is spent and the next empty seat gets a new one.
                Button { sharing = JourneySharedLink(url: url) } label: {
                    Label("mp.seats.invite.send", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary))
                .accessibilityIdentifier("journeySeats.invite.send")
            } else if let error = content.actionError {
                MPInlineError(text: Text(verbatim: error))
            } else {
                // G8-J: MP share-card wxml:55 — no unused seat link yet reads 正在准备下一席.
                // cloud-1205 page-motion: the shape of the send button that is about to arrive, with the MP words on it.
                CYSkeletonPlaceholder(.button, label: G8JJ.text("g8jj.invite.preparing"))
                    .overlay {
                        G8JJ.text("g8jj.invite.preparing")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    .accessibilityIdentifier("journeySeats.invite.preparing")
            }
            // seats-save (r10): MP seats 保存邀请图 (subpackageJourney/pages/seats/index.wxml) via ImageRenderer + ShareLink.
            if let inviteImage {
                ShareLink(item: inviteImage, preview: SharePreview(Text("mp.seats.invite.fallbackTitle"), image: inviteImage)) {
                    Label("gap.team.saveInviteImage", systemImage: "photo").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("journeySeats.invite.saveImage")
            }
            Button("action.close") { dismiss() }.frame(minHeight: CYSpacing.minTouchTarget)
        }
        .padding(CYSpacing.pageHorizontal)
        .sheet(item: $sharing) { link in
            JourneyCompletingShareSheet(items: [link.url]) { completed in
                sharing = nil
                if completed { onShared() }
            }
            .cySheet()
        }
        .task(id: content) { await renderInviteImage() }
        // JSEAT-10: large Dynamic Type can grow the card past half height.
        .cySheet(detents: [.medium, .large])
        .cyPlayerSheetGlass()
    }

    /// MP share-card `inviterLine(inviter, seatsLeft)`.
    private var inviterLine: Text {
        if let me = content.me?.name.trimmingCharacters(in: .whitespacesAndNewlines), !me.isEmpty {
            return G8JJ.text("g8jj.invite.inviterSeats \(me) \(content.openCount)")
        }
        return Text("mp.seats.invite.left \(content.openCount)")
    }

    @MainActor private func renderInviteImage() {
        let renderer = ImageRenderer(content: inviteCard.environment(\.locale, locale).frame(width: 340))
        renderer.scale = 3
        inviteImage = renderer.cgImage.map { Image(decorative: $0, scale: 3) }
    }

    private var inviteCard: some View {
            VStack(spacing: CYSpacing.md) {
                Image(systemName: "envelope.open.fill").font(CYTypography.display).foregroundStyle(CYNight.lanternHot)
                    .background { Circle().fill(CYNight.glow(radius: 40)).frame(width: 140, height: 140) }
                    .accessibilityHidden(true)
                // G8-J: MP share-card invite `sc-inv-eb` 邀请 · 和我一起走这条路, the title, then `inviterLine`
                // (「X 邀请你 · 还有 N 个席位」) and the 城瘾 mark (share-card/index.js:41-53, wxml:17-23).
                G8JJ.text("g8jj.invite.eyebrow").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                (content.headName.map { Text(verbatim: $0) } ?? Text("mp.seats.invite.fallbackTitle")).cyText(.sectionTitle)
                    .multilineTextAlignment(.center)
                inviterLine.cyText(.bodyMedium).foregroundStyle(CYColor.textSecondary).multilineTextAlignment(.center)
                G8JJ.text("g8jj.brand").cyText(.label, weight: .semibold).foregroundStyle(CYNight.lanternHot)
            }
            .padding(CYSpacing.xl)
            .frame(maxWidth: .infinity)
            .background(CYColor.bgElevated, in: RoundedRectangle(cornerRadius: CYRadius.sheet, style: .continuous))
    }
}

// MARK: - Promo (invites and earnings)

struct JourneyPromoBucket: Identifiable, Equatable {
    enum Kind: String { case pending, confirmed, paid, reversed }
    let kind: Kind
    /// Formatted amount; nil with `multiCurrency` reads "not summed across currencies", otherwise an em dash.
    let amountText: String?
    let multiCurrency: Bool
    let count: Int?
    var id: String { kind.rawValue }
    var title: LocalizedStringKey {
        switch kind {
        case .pending: "mp.promo.bucket.pending"
        case .confirmed: "mp.promo.bucket.confirmed"
        case .paid: "mp.promo.bucket.paid"
        case .reversed: "mp.promo.bucket.reversed"
        }
    }
}

struct JourneyPromoCampaign: Identifiable, Equatable {
    let id: String
    let title: String?
    let attributed: Int?
    let paid: Int?
    let refunded: Int?
}

struct JourneyPromoLink: Identifiable, Equatable {
    let id: String
    let title: String?
    let active: Bool
    let expiresText: String?
    /// The landing link of this invitation (`k=r&t=`), when the server sent a token that parses back to one.
    var shareURL: JourneyPromoShareURL? = nil
}

struct JourneyPromoContent: Equatable {
    var buckets: [JourneyPromoBucket]
    var heldOrders: Int?
    var campaigns: [JourneyPromoCampaign]
    var links: [JourneyPromoLink]
    /// Mini-program `hasRecords`: allocations or deals. Links alone still show "no verifiable records".
    var hasRecords: Bool { !buckets.isEmpty || !campaigns.isEmpty }
}

enum JourneyPromoPhase: Equatable {
    case loading
    case auth
    case failed
    case ready(JourneyPromoContent)
}

/// Logic stub for Cursor: Core `PWaveP2AffiliateCenter` (read only). No payout channel is ever offered here.
@MainActor protocol JourneyPromoBinding: AnyObject, Observable {
    var phase: JourneyPromoPhase { get }
    func load()
    func signIn()
}

@MainActor struct JourneyPromoHost: View {
    let binding: any JourneyPromoBinding
    /// Signed-in account id for 我的邀请链接. Nil hides the copy row (the affiliate list has no plaintext token).
    var inviteUserID: String? = nil
    var body: some View {
        JourneyPromoView(phase: binding.phase, inviteUserID: inviteUserID, onRetry: { binding.load() }, onSignIn: { binding.signIn() }).task { binding.load() }
            // Reload once the shared sign-in sheet closes (MP onShow re-reads after login).
            .onChange(of: PlayerJourneySignInBridge.shared.presented) { was, now in if was && !now { binding.load() } }
            .cyPlainPlayer()
    }
}

struct JourneyPromoView: View {
    @Environment(\.locale) private var locale
    let phase: JourneyPromoPhase
    var inviteUserID: String? = nil
    let onRetry: () -> Void
    let onSignIn: () -> Void
    @State private var heroScrolledAway = false
    @State private var showInviteCard = false
    @State private var inviteCopied = false

    var body: some View {
        // JPROMO-6: the whole-page states fill the screen (centred, native state layout); only the content scrolls.
        Group {
            switch phase {
            case .loading:
                CYLoadingStateView(rows: 3).padding(CYSpacing.pageHorizontal).frame(maxHeight: .infinity, alignment: .top)
                    .accessibilityIdentifier("journeyPromo.loading")
            case .auth:
                CYEmptyState(systemImage: "person.crop.circle", "mp.promo.auth", messageIdentifier: "journeyPromo.auth",
                             actionTitle: "mp.common.signIn", actionIdentifier: "journeyPromo.signIn", action: onSignIn)
                    .frame(maxHeight: .infinity)
            case .failed:
                CYErrorState("mp.promo.error", retryTitle: "mp.common.reload", onRetry: onRetry).frame(maxHeight: .infinity)
                    .accessibilityIdentifier("journeyPromo.error")
            case .ready(let content):
                ScrollView {
                    VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                        promoHero
                        ready(content)
                    }
                    .padding(.bottom, CYDS.Space.x8)
                }
                .background(CYDS.Tone.bg)
                .ignoresSafeArea(edges: .top)
                .toolbarBackground(heroScrolledAway ? .visible : .hidden, for: .navigationBar)
                .cyTracksHeroScroll($heroScrolledAway)
                .cyRefreshable { onRetry() }
            }
        }
        .background(CYDS.Tone.bg)
        .cyPageTitle("mp.promo.title")
        .cyDomainScreen(.player)
    }

    private var promoHero: some View {
        CYFullBleedHero(height: 220, blurStart: 0.34) {
            MPAsset.BannerCover.coverRoute
                .resizable()
                .scaledToFill()
        } caption: {
            Text("mp.promo.title")
                .cyText(.display)
                .accessibilityAddTraits(.isHeader)
                .cyHeroTitleRise()
        }
    }

    /// MP promo wxml:19: a count the server did not send reads 未知, not a dash.
    static func countOrUnknown(_ value: Int?) -> String {
        value.map(String.init) ?? appLocalized("mp.promo.unknown", locale: .current)
    }

    @ViewBuilder private func ready(_ content: JourneyPromoContent) -> some View {
        if let invite = personalInvite {
            // MP promo/index.wxml heading 我的邀请链接 is a status list and has no copy control.
            // The plaintext referral token is not on these rows (it is returned once at issue), so this row
            // copies and shares the player's home invite link.
            CYGroupedSectionCard("playerShare.inviteLink") {
                Button {
                    LocalPasteboard.copy(invite.scan.absoluteString)
                    inviteCopied = true
                } label: {
                    Label {
                        Text(LocalizedStringKey(inviteCopied ? "playerShare.copied" : "playerShare.copy"))
                    } icon: {
                        Image(systemName: inviteCopied ? "checkmark" : "doc.on.doc")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityIdentifier("journeyPromo.invite.copy")
                Button { showInviteCard = true } label: {
                    Label("playerShare.shareImage", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityIdentifier("journeyPromo.invite.share")
            }
            .cySheet(isPresented: $showInviteCard) {
                PlayerShareCardSheet(
                    content: invite.content,
                    titleKey: "playerShare.inviteLink",
                    saveKey: "playerShare.session.save",
                    backKey: "action.done",
                    showsCopy: true
                )
                .cySheet(detents: [.large])
            }
        }
        if !content.buckets.isEmpty || content.heldOrders != nil {
            CYGroupedSectionCard {
                ForEach(Array(content.buckets.enumerated()), id: \.element.id) { offset, bucket in
                    if offset > 0 { Divider() }
                    LabeledContent {
                        // MP journey-view.js:373-377 `money`: an unreadable amount is 未知 (UNKNOWN), not a dash.
                        (bucket.amountText.map { Text(verbatim: LocaleDisplay.yuanAmounts(in: $0, locale: locale)) } ?? (bucket.multiCurrency ? Text("mp.promo.multiCurrency") : Text("mp.promo.unknown")))
                            .monospacedDigit()
                    } label: {
                        Text(bucket.title)
                        if let count = bucket.count { Text("mp.promo.count \(count)") }
                    }
                }
                if let held = content.heldOrders {
                    if !content.buckets.isEmpty { Divider() }
                    LabeledContent { Text("mp.promo.heldCount \(held)") } label: { Text("mp.promo.held") }
                }
            }
            // JPROMO-r11-1: no payout footer; the MP promo page has none (subpackageJourney/pages/promo/index.wxml:6-13).
        }
        if !content.campaigns.isEmpty {
            CYGroupedSectionCard("mp.promo.deals") {
                ForEach(Array(content.campaigns.enumerated()), id: \.element.id) { offset, campaign in
                    if offset > 0 { Divider() }
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        (campaign.title.map { Text(verbatim: $0) } ?? Text("mp.promo.topic"))
                            .cyText(.cardTitle)
                        (Text("mp.promo.deal.line \(Self.countOrUnknown(campaign.attributed)) \(Self.countOrUnknown(campaign.paid))")
                            + (campaign.refunded.flatMap { $0 > 0 ? $0 : nil }.map { Text(verbatim: " · ") + Text("mp.promo.deal.refunded \($0)") } ?? Text(verbatim: "")))
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        if !content.links.isEmpty {
            CYGroupedSectionCard("mp.promo.links") {
                ForEach(Array(content.links.enumerated()), id: \.element.id) { offset, link in
                    if offset > 0 { Divider() }
                    LabeledContent {
                        link.active ? Text("mp.promo.link.active") : Text("mp.promo.link.inactive")
                    } label: {
                        link.title.map { Text(verbatim: $0) } ?? Text("mp.promo.topic")
                        if let expires = link.expiresText { Text("mp.promo.link.expires \(expires)") }
                    }
                }
            }
        }
        if !content.hasRecords {
            CYGroupedSectionCard {
                CYEmptyState(systemImage: "tray", "mp.promo.empty", messageIdentifier: "journeyPromo.empty")
            }
        }
    }

    private var personalInvite: (scan: URL, content: CYShareCardContent)? {
        guard let inviteUserID, let link = MemberInviteShareLink(userID: inviteUserID),
              let scan = PlayerShareScanLink.https(link.path) else { return nil }
        let card = CYShareCardContent(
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
        return (scan, card)
    }
}
