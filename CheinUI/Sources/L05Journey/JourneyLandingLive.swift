import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

/// journey-landing on live data (`L05JourneyInviteData`). The layout, order and texts are the approved page's
/// (`JourneyLandingPage`); every value is the server's. A row the server did not send is not drawn.
struct JourneyLandingLivePage: View {
    let provider: any L05JourneyInviteData
    @Environment(\.l05) private var l05
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.cheinLang) private var lang
    @State private var landing: (any L05InviteLanding)?
    @State private var opened = false
    @State private var gate = L05ClaimGate()
    @State private var rulePass = 0
    @State private var successes = 0
    @State private var warnings = 0

    private var live: L05LandingLive {
        if let landing { return landing.l05Live }
        return opened ? .missing : .loading
    }

    private var signInShown: Bool { landing?.l05SignInShown ?? false }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "同行邀请", en: "Walk invite")) {
            if case .ready(let content) = live, Self.drawsContent(live) {
                ScrollView { readyBody(content) }
                    .safeAreaInset(edge: .bottom, spacing: 0) { claimBar(content) }
            } else {
                ScrollView { blockedBody }
            }
        }
        .l05TitleGap()
        .onAppear(perform: open)
        .onChange(of: live) { was, now in
            gate.observe(now)
            if Self.claimLanded(was, now) { successes += 1 }
            if Self.claimRefused(was, now) { warnings += 1 }
        }
        // A newer link while this page is open (the shell keeps the page instead of stacking a second copy).
        .onChange(of: provider.l05HandOvers) { _, _ in retake() }
        // As the old screen: once the sign-in sheet closes, the landing is read again (signed in or not).
        .onChange(of: signInShown) { was, now in
            if was && !now { landing?.l05Load() }
        }
        .cheinHaptic(.success, trigger: successes)
        .cheinHaptic(.warning, trigger: warnings)
    }

    /// The hand-over is taken once, when the page first appears.
    private func open() {
        guard !opened else { return }
        opened = true
        landing = provider.l05TakeLanding()
        landing?.l05Load()
    }

    private func retake() {
        guard opened, let next = provider.l05TakeLanding() else { return }
        landing = next
        gate = L05ClaimGate()
        rulePass = 0
        next.l05Load()
    }

    /// 先逛逛: the app's 首页 tab, as the approved page. Swapping the page for `home` drew a second 首页 without the tab
    /// bar inside this page; it stays only where no app frame is around it.
    private func browse() {
        if let rootTab { rootTab("home", nil, nil) } else { l05.swap(CheinLink.to("home")) }
    }

    /// The approved page's state for a live landing (`Catalog.swift`; `closed` here is any other server sentence).
    static func htmlState(_ live: L05LandingLive) -> String {
        switch live {
        case .loading: return "loading"
        case .missing: return "missing-param"
        case .failed: return "error"
        case .expired: return "expired"
        case .giftClaimed: return "gift-claimed"
        case .closed: return "closed"
        case .ready(let content):
            if content.primaryIsClaim && !content.signedIn { return content.kind == .gift ? "gift-signed-out" : "signed-out" }
            if content.claimed { return "claimed" }
            if content.unconfirmed { return "pending" }
            if content.actionError != nil { return "claim-fail" }
            return content.kind == .gift ? "gift" : "normal"
        }
    }

    /// The page with its content and bottom bar (every ready state but the two signed-out ones).
    static func drawsContent(_ live: L05LandingLive) -> Bool {
        guard case .ready = live else { return false }
        let state = htmlState(live)
        return state != "signed-out" && state != "gift-signed-out"
    }

    static func claimLanded(_ was: L05LandingLive, _ now: L05LandingLive) -> Bool {
        guard case .ready(let after) = now, after.claimed else { return false }
        if case .ready(let before) = was { return !before.claimed }
        return false
    }

    static func claimRefused(_ was: L05LandingLive, _ now: L05LandingLive) -> Bool {
        guard case .ready(let after) = now, let error = after.actionError else { return false }
        if case .ready(let before) = was { return before.actionError != error || before.busy }
        return false
    }

    // MARK: States

    @ViewBuilder
    private var blockedBody: some View {
        switch live {
        case .loading:
            L05InvSkeleton(kind: .profile)
        case .missing:
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back"), boxed: true) { l05.back() }
        case .failed:
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接暂未读取", en: "Couldn't load link"), actionTitle: CheinCopy(zh: "重试", en: "Retry"), boxed: true) { landing?.l05Load() }
        case .expired:
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "邀请已过期", en: "Invite expired"), boxed: true)
        case .giftClaimed:
            L05Status(symbol: "gift", title: CheinCopy(zh: "礼物已被领取", en: "Gift has been claimed"), actionTitle: CheinCopy(zh: "先逛逛", en: "Browse first"), boxed: true) { browse() }
        case .closed(let reason):
            // No HTML state: the kit's state view with the server's own short sentence and one action.
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: reason, en: reason), actionTitle: CheinCopy(zh: "先逛逛", en: "Browse first"), boxed: true) { browse() }
        case .ready(let content):
            // Signed out and the button would claim: the approved signed-out states. 登录 opens sign-in only.
            if content.kind == .gift {
                L05Status(symbol: "gift", title: CheinCopy(zh: "登录后领取礼物", en: "Sign in to claim the gift"), detail: CheinCopy(zh: "登录后回到这里领取", en: "Sign in and come back here to claim it"), actionTitle: CheinCopy(zh: "登录", en: "Sign in"), boxed: true) { landing?.l05SignIn() }
            } else {
                L05Status(symbol: "person", title: CheinCopy(zh: "登录后领取同行席位", en: "Sign in to claim your seat"), detail: CheinCopy(zh: "登录后回到这里领取", en: "Sign in and come back here to claim it"), actionTitle: CheinCopy(zh: "登录", en: "Sign in"), boxed: true) { landing?.l05SignIn() }
            }
        }
    }

    // MARK: Ready

    private func readyBody(_ content: L05LandingContent) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L05CenteredTitle(copy: Self.headline(content))
                .animation(CheinMotion.glass, value: content.claimed)
            L05LiveInviteCard(content: content)
            if !content.modes.isEmpty {
                L05BlockTitle(title: CheinCopy(zh: "怎么玩", en: "How to play"), top: 0)
                L05LiveModePicker(modes: content.modes, active: content.activeMode) { key in
                    rulePass += 1
                    landing?.l05SelectMode(key)
                }
                VStack(spacing: 0) {
                    let rules = content.modes.first(where: { $0.key == content.activeMode })?.rules ?? []
                    ForEach(Array(rules.enumerated()), id: \.element.id) { index, rule in
                        L05InvRuleRow(rule: (Self.ruleTitle(rule.kind), rule.on), index: index, rises: rulePass > 0,
                                      value: Self.ruleValue(rule))
                    }
                }
                .id(rulePass)
                .padding(.vertical, CheinRadius.xs)
            }
            if !content.facts.isEmpty {
                L05Group(inset: 6) {
                    ForEach(Array(content.facts.enumerated()), id: \.offset) { _, fact in
                        L05Cell(title: Self.factTitle(fact), value: Self.factValue(fact), strong: true)
                    }
                }
                .padding(.bottom, CheinSpace.titleToContent)
            }
        }
    }

    static func headline(_ content: L05LandingContent) -> CheinCopy {
        if content.claimed {
            return content.kind == .gift ? CheinCopy(zh: "礼物已领取", en: "Gift claimed") : CheinCopy(zh: "已领取同行席位", en: "Companion seat claimed")
        }
        if content.kind == .gift { return CheinCopy(zh: "朋友送你一张票", en: "A friend sent you a ticket") }
        if let name = content.inviterName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return CheinCopy(zh: "\(name)邀请你同行", en: "\(name) invites you along")
        }
        return CheinCopy(zh: "朋友邀请你同行", en: "A friend invites you along")
    }

    static func ruleTitle(_ kind: L05LandingRule.Kind) -> CheinCopy {
        switch kind {
        case .hint: CheinCopy(zh: "提示", en: "Hints")
        case .progress: CheinCopy(zh: "进度", en: "Progress")
        case .score: CheinCopy(zh: "计分", en: "Scoring")
        case .team: CheinCopy(zh: "队伍", en: "Team")
        }
    }

    /// The team count, or whose the hints, progress or score are (the mini-program's 各自 / 全队共享 / 全场共享): 关 would
    /// say there are none.
    static func ruleValue(_ rule: L05LandingRule) -> CheinCopy? {
        if let count = rule.count { return CheinCopy(zh: count, en: count) }
        switch rule.scope {
        case .member?: return CheinCopy(zh: "各自", en: "Each player")
        case .team?: return CheinCopy(zh: "全队共享", en: "Shared by the team")
        case .world?: return CheinCopy(zh: "全场共享", en: "Shared by everyone")
        case nil: return nil
        }
    }

    static func factTitle(_ fact: L05LandingFact) -> CheinCopy {
        switch fact {
        case .inviteValid: CheinCopy(zh: "邀请", en: "Invite")
        case .signupClosed: CheinCopy(zh: "报名", en: "Sign up")
        case .claimBy: CheinCopy(zh: "领取", en: "Claim")
        case .seat: CheinCopy(zh: "席位", en: "Seats")
        }
    }

    static func factValue(_ fact: L05LandingFact) -> CheinCopy {
        switch fact {
        case .inviteValid(let raw): Self.until(raw, zh: "前有效", en: "Valid until")
        case .signupClosed: CheinCopy(zh: "已关闭", en: "Closed")
        case .claimBy(let raw): Self.until(raw, zh: "前领取", en: "Claim by")
        case .seat(let number): CheinCopy(zh: "第 \(number) 席 · 已领取", en: "Seat \(number) · claimed")
        }
    }

    /// 12月12日 19:30 前有效 / Valid until Dec 12 19:30.
    private static func until(_ raw: String, zh: String, en: String) -> CheinCopy {
        let day = L05Day.copy(raw) ?? CheinCopy(zh: raw, en: raw)
        return CheinCopy(zh: day.zh + " " + zh, en: en + " " + day.en)
    }

    // MARK: Bottom bar

    private func claimBar(_ content: L05LandingContent) -> some View {
        L05InvCTA {
            if let error = content.actionError {
                L05Text(copy: content.unconfirmed ? CheinCopy(zh: "结果还没确认，请稍后查询", en: "The result isn't confirmed yet. Check again shortly.") : Self.refusal(error),
                        style: .footnote, color: CheinColor.destructive, align: .center)
                    .frame(maxWidth: .infinity)
            }
            if let primary = content.primary {
                // The kit's capsule: busy while the claim is on its way (no second tap), dimmed once claimed.
                CheinCapsuleButton(Self.primaryTitle(primary, kind: content.kind).text(lang),
                                   kind: primary == .buyOwn ? .secondary : .primary,
                                   isLoading: content.busy) {
                    tap(primary, content)
                }
                .disabled(content.claimed && content.primaryIsClaim)
            }
            L05LinkButton(title: CheinCopy(zh: "先逛逛", en: "Browse first")) {
                browse()
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// A claim the server refused, in its words; the English page has its own line for a Chinese one.
    static func refusal(_ message: String) -> CheinCopy {
        L05ServerLine.copy(message, or: CheinCopy(zh: "领取失败", en: "Couldn't claim it"))
    }

    static func primaryTitle(_ primary: L05LandingPrimary, kind: L05LandingKind) -> CheinCopy {
        switch primary {
        case .view: CheinCopy(zh: "去看看", en: "Take a look")
        case .claimGift: CheinCopy(zh: "领取礼物", en: "Claim gift")
        case .claimSeat: CheinCopy(zh: "领取同行席位", en: "Claim companion seat")
        case .checkResult: CheinCopy(zh: "查询领取结果", en: "Check the claim result")
        case .buyOwn: CheinCopy(zh: "自己购买", en: "Buy it yourself")
        case .enterRun: CheinCopy(zh: "进入本局", en: "Enter the run")
        }
    }

    /// The page each navigating button opens, with plain ids only; nil when there is no real id.
    static func destination(_ primary: L05LandingPrimary, _ content: L05LandingContent) -> String? {
        switch primary {
        case .view:
            guard let target = content.target, L05LandingIDs.plain(target.id) else { return nil }
            return (target.isActivity ? "activity-detail?id=" : "topic-detail?id=") + target.id
        case .buyOwn:
            if let id = content.activityID, L05LandingIDs.plain(id) { return "activity-detail?id=" + id }
            if let id = content.topicID, L05LandingIDs.plain(id) { return "topic-detail?id=" + id }
            return nil
        case .enterRun:
            var query: [String] = []
            if let id = content.activityID, L05LandingIDs.plain(id) { query.append("activityId=" + id) }
            if let id = content.topicID, L05LandingIDs.plain(id) { query.append("topicId=" + id) }
            return query.isEmpty ? nil : "play-session?" + query.joined(separator: "&")
        case .claimGift, .claimSeat, .checkResult:
            return nil
        }
    }

    private func tap(_ primary: L05LandingPrimary, _ content: L05LandingContent) {
        switch primary {
        case .claimGift, .claimSeat, .checkResult:
            // One claim per tap, never a second one while the first is on its way.
            _ = L05LandingTap.claim(&gate, landing)
        case .view, .buyOwn, .enterRun:
            guard let page = Self.destination(primary, content) else { return }
            l05.open(CheinLink.to(page))
        }
    }
}

/// The page's claim tap: through the gate, then to the adapter. Answers whether the claim went out.
enum L05LandingTap {
    @MainActor static func claim(_ gate: inout L05ClaimGate, _ landing: (any L05InviteLanding)?) -> Bool {
        guard let landing, gate.allows(landing.l05Live) else { return false }
        landing.l05Claim()
        return true
    }
}

/// Canonical positive digits, as the link rules and the play page require.
enum L05LandingIDs {
    static func plain(_ raw: String) -> Bool {
        guard raw.utf8.count <= 18, !raw.isEmpty, raw.utf8.allSatisfy({ (48...57).contains($0) }),
              let value = Int(raw), value > 0, String(value) == raw else { return false }
        return true
    }
}

/// `.§duo` with live values: the inviter's picture or letter (a gift shows the gift glyph), the link dots, and the
/// seat waiting for you (dashed +, or the seat number the server gave). The name line and pill only when sent.
struct L05LiveInviteCard: View {
    let content: L05LandingContent
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var gift: Bool { content.kind == .gift }
    private var name: String? {
        guard let name = content.inviterName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { return nil }
        return name
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: L05InvSize.dotGap) {
                inviter
                L05InvLinkDots()
                you
            }
            // Decoration like a seal (one element, read as the headline): the glyphs stay inside their fixed
            // circles at the largest text; the name and the texts below grow.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .frame(maxWidth: .infinity)
            .padding(.top, L05InvSize.dotGap)
            .padding(.bottom, CheinRadius.s)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(JourneyLandingLivePage.headline(content).text(lang)))
            if !gift, let name {
                L05Text(copy: CheinCopy(zh: name, en: name), style: .subhead, weight: .semibold, align: .center)
                    .frame(maxWidth: .infinity)
            }
            if let title = content.title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty {
                L05Pill(copy: CheinCopy(zh: title, en: title))
                    .padding(.top, CheinRadius.xs)
                    .frame(maxWidth: .infinity)
            }
            Color.clear.frame(height: CheinSpace.side + CheinRadius.xs / 4)
        }
    }

    private var inviter: some View {
        ZStack {
            L05InvRing()
            if gift {
                Circle().fill(CheinColor.secondaryFill)
                Image(systemName: "gift")
                    .font(.chein(.title1, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            } else if let avatar = content.inviterAvatar, avatar.hasPrefix("https://"), let url = URL(string: avatar) {
                CheinRemotePicture(url: url, mode: .fill, fill: CheinColor.secondaryFill, ink: CheinColor.textSecondary)
                    .clipShape(Circle())
            } else {
                Circle().fill(CheinColor.secondaryFill)
                if let letter = name?.prefix(1) {
                    Text(String(letter))
                        .font(.chein(.title1, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                } else {
                    Image(systemName: "person.fill")
                        .font(.chein(.title1, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
            }
        }
        .frame(width: L05InvSize.avatar, height: L05InvSize.avatar)
    }

    private var you: some View {
        ZStack {
            L05InvRing()
            if content.claimed {
                Circle()
                    .fill(CheinColor.primaryFill)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                if let seat = content.seatNo, !seat.isEmpty {
                    Text(seat)
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                } else {
                    Image(systemName: "checkmark")
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            } else {
                Circle()
                    .strokeBorder(CheinColor.textPrimary.opacity(0.4), style: StrokeStyle(lineWidth: 2, dash: [CheinRadius.xs / 2 + 1, CheinRadius.xs / 2]))
                    .transition(.opacity)
                Image(systemName: "plus")
                    .font(.chein(.title1))
                    .foregroundStyle(CheinColor.textPrimary)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .frame(width: L05InvSize.avatar, height: L05InvSize.avatar)
        .animation(reduceMotion ? nil : CheinMotion.pop, value: content.claimed)
    }
}

/// `tilesHtml` with the server's modes: the same 2-column tiles as `PlayModePicker`. A mode that is not available is
/// dimmed and not tappable, with the server's reason on the tile.
struct L05LiveModePicker: View {
    let modes: [L05LandingMode]
    let active: String?
    let onPick: (String) -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Two tiles a row; one at the accessibility sizes, where half the width breaks a mode's name inside its words.
    static func columns(_ size: DynamicTypeSize) -> [GridItem] {
        let gap: CGFloat = CheinRadius.xs + CheinRadius.xs / 4
        return Array(repeating: GridItem(.flexible(), spacing: gap), count: size.isAccessibilitySize ? 1 : 2)
    }

    var body: some View {
        LazyVGrid(
            columns: Self.columns(typeSize),
            spacing: CheinRadius.xs + CheinRadius.xs / 4
        ) {
            ForEach(Array(modes.enumerated()), id: \.element.id) { index, mode in
                tile(mode, index: index)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    static func title(_ name: L05LandingMode.Name) -> CheinCopy {
        switch name {
        case .together: CheinCopy(zh: "一起玩", en: "Play together")
        case .solo: CheinCopy(zh: "各玩各的", en: "Everyone plays solo")
        case .compete: CheinCopy(zh: "竞速", en: "Race")
        }
    }

    static func symbol(_ name: L05LandingMode.Name) -> String {
        switch name {
        case .together: "person.2.fill"
        case .solo: "point.topleft.down.to.point.bottomright.curvepath"
        case .compete: "flag.fill"
        }
    }

    static func detail(_ mode: L05LandingMode) -> CheinCopy? {
        if let reason = mode.reason?.trimmingCharacters(in: .whitespacesAndNewlines), !reason.isEmpty {
            return CheinCopy(zh: reason, en: reason)
        }
        switch mode.note {
        case .teamScore: return CheinCopy(zh: "全队一个分数", en: "One score for the team")
        case .rankAfter: return CheinCopy(zh: "结束后排名", en: "Ranked at the end")
        case nil: return nil
        }
    }

    private func tile(_ mode: L05LandingMode, index: Int) -> some View {
        let selected = active == mode.key
        let detail = Self.detail(mode)
        return L05HitButton {
            guard mode.available, !selected else { return }
            onPick(mode.key)
        } label: {
            L05LiveModeLabel(mode: mode, modes: modes)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .topLeading)
                .padding(CheinRadius.s + CheinRadius.xs / 4)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .overlay {
                    CheinRadius.continuous(CheinRadius.m)
                        .stroke(CheinColor.primaryFill.opacity(selected ? 1 : 0), lineWidth: 1.5)
                }
                .animation(CheinMotion.glass, value: selected)
                .opacity(mode.available ? 1 : 0.45)
                .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .disabled(!mode.available)
        .modifier(L05InvRise(delay: L05InvBeat.tileDelay(index)))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(Text(detail?.text(lang) ?? ""))
    }
}

/// Symbol, name and detail of one mode tile (同行邀请 and 开局大厅). Every tile keeps the room of the tallest one, so the
/// tiles of a row are equally high when only one mode has a detail or a name wraps (pictures of batch 28).
struct L05LiveModeLabel: View {
    let mode: L05LandingMode
    let modes: [L05LandingMode]

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(modes) { other in
                lines(other)
                    .hidden()
                    .accessibilityHidden(true)
            }
            lines(mode)
        }
    }

    private func lines(_ mode: L05LandingMode) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs - CheinRadius.xs / 4) {
            Image(systemName: L05LiveModePicker.symbol(mode.name))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinSpace.titleToContent, alignment: .leading)
                .accessibilityHidden(true)
            L05Text(copy: L05LiveModePicker.title(mode.name), style: .subhead, weight: .semibold)
            if let detail = L05LiveModePicker.detail(mode) {
                L05Text(copy: detail, style: .caption, color: CheinColor.textTertiary)
            }
        }
    }
}
