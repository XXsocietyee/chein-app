import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

struct InvitePage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var more = false
    @State private var loadingMore = false
    @State private var failedOnce = false
    @State private var shareCard = false
    @State private var shareOpen = false
    @State private var retried = false
    @State private var moreTaps = 0
    /// Live invitees (L16GrowthData); nil keeps the prototype sample.
    @State private var liveInvitees: [L16LiveInvitee]?
    @State private var liveTotal: Int?
    @State private var livePage = 1
    @State private var liveTick = 0

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var syncing: Bool { phase == "pending-sync" }
    /// QA-164: the invite code is prototype-only (preview / DEBUG samples). The backend issues no personal invite
    /// code, so live mode (or Release without a provider) hides the code, its reward line and the copy button.
    private var sampleInviteCode: String? {
        L16Live.data == nil && CheinData.samplesAllowed ? "CY8816" : nil
    }
    private var months: [L16InviteMonth] {
        if let liveInvitees { return L16LiveMap.inviteMonths(liveInvitees) }
        if L16Live.data != nil { return [] }
        return L16Library.invites + (more ? [L16Library.moreInvites] : [])
    }

    private var liveEarned: [String] {
        (liveInvitees ?? []).compactMap { item in
            if case .earned(let points) = item.reward { return points }
            return nil
        }
    }

    private var rewardTotal: String {
        guard liveInvitees != nil else { return "+360" }
        var sum = Decimal(0)
        for value in liveEarned { sum += Decimal(string: value) ?? 0 }
        return "+" + NSDecimalNumber(decimal: sum).stringValue
    }

    private var invitedLine: CheinCopy {
        guard let liveInvitees else {
            return syncing
                ? CheinCopy(zh: "已邀请 4 人", en: "4 invited")
                : CheinCopy(zh: "已邀请 4 人 · 已到账 3 人", en: "4 invited · Received by 3")
        }
        let invited = liveTotal ?? liveInvitees.count
        let paid = liveEarned.count
        return syncing
            ? CheinCopy(zh: "已邀请 \(invited) 人", en: "\(invited) invited")
            : CheinCopy(zh: "已邀请 \(invited) 人 · 已到账 \(paid) 人", en: "\(invited) invited · Received by \(paid)")
    }

    private func loadLive() async {
        guard state == "normal", let data = L16Live.data else { return }
        guard data.isSignedIn else { phase = "signed-out"; return }
        phase = "loading"
        let result = await data.invites(page: 1)
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let page):
            var seen = Set<String>()
            liveInvitees = page.invitees.filter { seen.insert($0.id).inserted }
            liveTotal = page.total
            livePage = 1
            more = !page.hasMore
            phase = page.invitees.isEmpty ? "empty" : (page.rewardsReady ? "normal" : "pending-sync")
        case .empty:
            liveInvitees = []
            phase = "empty"
        case .failed(let message):
            phase = message == "signed-out" ? "signed-out" : "error"
        case .loading:
            break
        }
    }

    private func loadMoreLive(_ data: any L16GrowthData) {
        Task { @MainActor in
            let next = livePage + 1
            let result = await data.invites(page: next)
            loadingMore = false
            switch result {
            case .loaded(let page):
                // QA-150: append like the MP points-history page, keyed by member id. A page that repeats rows
                // already shown (server ignoring pageNum) adds nothing and ends paging instead of looping.
                let current = liveInvitees ?? []
                var seen = Set(current.map(\.id))
                let fresh = page.invitees.filter { seen.insert($0.id).inserted }
                livePage = next
                if !fresh.isEmpty { liveInvitees = current + fresh }
                liveTotal = page.total ?? liveTotal
                more = !page.hasMore || fresh.isEmpty
                failedOnce = false
                retried = false
            case .empty:
                more = true
            case .failed, .loading:
                failedOnce = true
                retried = false
            }
        }
    }

    var body: some View {
        L16Page(title: CheinCopy(zh: "邀请记录", en: "Invite history"), trail: {
            L16IconButton(systemName: "square.and.arrow.up", label: CheinCopy(zh: "邀请好友", en: "Invite friends")) {
                shareCard = true
            }
        }) {
            switch phase {
            case "signed-out":
                L16ComplStateBox(symbol: "person", title: CheinCopy(zh: "登录后查看邀请记录", en: "Sign in to view invitation records"), actionTitle: CheinCopy(zh: "登录", en: "Sign in")) {
                    bus.push(CheinLink.to("login"), lang: lang)
                }
            case "loading":
                L16ComplSkeleton(kind: .list)
            case "error":
                L16ComplStateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "邀请记录加载失败", en: "Couldn't load invite history"), detail: L16Network.detail, actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: true) {
                    if L16Live.data != nil, state == "normal" { liveTick += 1 } else { phase = "normal" }
                }
            case "empty":
                L16ComplStateBox(symbol: "gift", title: CheinCopy(zh: "还没有人接受你的邀请", en: "Nobody has accepted your invite yet"), detail: CheinCopy(zh: "好友通过你的邀请首次购买后，你会获得积分", en: "You'll earn points after a friend makes their first purchase through your invite"), actionTitle: CheinCopy(zh: "邀请好友", en: "Invite friends")) {
                    shareCard = true
                }
            case "normal", "pending-sync":
                L16Arrive(index: 0) { summary }
                ForEach(Array(months.enumerated()), id: \.element.id) { offset, month in
                    L16Arrive(index: offset + 2) { monthBlock(month) }
                }
                if more {
                    L16ComplEnd()
                } else {
                    loadMoreButton
                }
                Color.clear.frame(height: CheinSpace.sectionTop)
            default:
                EmptyView()
            }
        }
        .task(id: liveTick) { await loadLive() }
        .animation(CheinMotion.push, value: more)
        .animation(CheinMotion.push, value: phase)
        .l16SwipeBack(enabled: !shareCard && !shareOpen)
        .l16Sheet(isPresented: $shareCard) {
            L16Sheet(title: CheinCopy(zh: "邀请好友", en: "Invite friends"), onConfirm: { shareOpen = true }) {
                VStack(spacing: CheinSpace.side) {
                    if let code = sampleInviteCode {
                        Text(CheinCopy(zh: "我的邀请码", en: "My invite code").text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                        Text(code)
                            .font(Font.chein(.largeTitle, weight: .heavy).monospacedDigit())
                            .tracking(CheinRadius.xs / 2)
                            .foregroundStyle(CheinColor.textPrimary)
                            .textSelection(.enabled)
                        Text(CheinCopy(zh: "好友首次购买后，你获得 120 积分", en: "You earn 120 points after a friend's first purchase").text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        // QA-164: the backend has no personal invite code or fixed reward (MP myinvite shares
                        // `/pages/index/index?inviter=<userId>`); live mode shows no code and no made-up amount.
                        Text(CheinCopy(zh: "好友通过你的邀请首次购买后，你会获得积分", en: "You'll earn points after a friend makes their first purchase through your invite").text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                HStack(spacing: CheinSpace.side) {
                    if let code = sampleInviteCode {
                        CheinButton(CheinCopy(zh: "复制邀请码", en: "Copy invite code").text(lang), kind: .secondary) {
                            L16GrowClipboard.copy(code)
                            bus.say(CheinCopy(zh: "已复制邀请码 \(code)", en: "Copied invite code \(code)"), lang: lang)
                            shareCard = false
                        }
                    }
                    CheinButton(CheinCopy(zh: "分享给好友", en: "Share with friends").text(lang)) {
                        shareOpen = true
                    }
                }
            }
            .l16Sheet(isPresented: $shareOpen) {
                L16Sheet(title: CheinCopy(zh: "分享", en: "Share")) {
                    L16ShareCover {
                        shareOpen = false
                        shareCard = false
                    }
                }
            }
        }
    }

    /// Reference 12-20 (`.member-inv`): no card — accent 首购奖励积分 caption, the total at display size with 积分,
    /// the avatar stack line, then 已邀请 / 已到账 / 积分余额 in three equal columns.
    private var summary: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(CheinCopy(zh: "首购奖励积分", en: "First purchase reward points").text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.accent)
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .lastTextBaseline, spacing: CheinRadius.xs) {
                Text(syncing ? CheinCopy(zh: "待同步", en: "Pending sync").text(lang) : rewardTotal)
                    .font(syncing ? Font.chein(.title1, weight: .heavy) : Font.cheinDisplay(InviteMetric.total, relativeTo: .largeTitle).monospacedDigit())
                    .foregroundStyle(syncing ? CheinColor.textTertiary : CheinColor.textPrimary)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if !syncing {
                    Text(CheinCopy(zh: "积分", en: "pts").text(lang))
                        .font(.chein(.title3, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            HStack(spacing: CheinRadius.s) {
                HStack(spacing: -CheinRadius.xs) {
                    // `.member-stack img`: 30 pt round photos, 2 pt ground ring, −8 pt overlap.
                    ForEach(Array(faceAvatars.enumerated()), id: \.offset) { offset, path in
                        CheinPicture(path)
                            .frame(width: faceSize, height: faceSize)
                            .background(faceTone(offset))
                            .clipShape(Circle())
                            .overlay(Circle().stroke(CheinColor.ground, lineWidth: CheinRadius.xs / 4))
                    }
                }
                .accessibilityHidden(true)
                Text(invitedLine.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .top, spacing: CheinRadius.s) {
                inviteStat(invitedCount, CheinCopy(zh: "已邀请", en: "Invited"))
                inviteStat(paidCount, CheinCopy(zh: "已到账", en: "Received"))
                if liveInvitees == nil {
                    inviteStat("1 280", CheinCopy(zh: "积分余额", en: "Points balance"))
                } else {
                    // Live: no balance read here; the column opens the points history instead.
                    Button {
                        bus.push(CheinLink.to("points-history"), lang: lang)
                    } label: {
                        HStack(spacing: 2) {
                            Text(CheinCopy(zh: "积分明细", en: "Points history").text(lang))
                                .font(.chein(.subhead, weight: .semibold))
                            Image(systemName: "chevron.forward")
                                .font(.chein(.caption, weight: .semibold))
                                .accessibilityHidden(true)
                        }
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L16Press())
                }
            }
            .padding(.top, CheinRadius.s)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
    }

    private var invitedCount: String {
        guard let liveInvitees else { return "4" }
        return String(liveTotal ?? liveInvitees.count)
    }

    private var paidCount: String {
        guard liveInvitees != nil else { return "3" }
        return syncing ? CheinCopy(zh: "待同步", en: "Pending").text(lang) : String(liveEarned.count)
    }

    private func inviteStat(_ figure: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(figure)
                .font(.chein(.title1, weight: .bold).monospacedDigit())
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            Text(label.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var faceSize: CGFloat { CheinSpace.titleToContent + CheinRadius.xs - CheinRadius.xs / 4 }

    private func faceTone(_ index: Int) -> Color {
        switch index % 4 {
        case 0: return CheinColor.warning
        case 1: return CheinColor.success
        case 2: return CheinColor.accent
        default: return CheinColor.textSecondary
        }
    }

    private var faceAvatars: [String] {
        months.flatMap(\.people).prefix(4).map(\.avatar)
    }

    /// Newest live invitee whose reward arrived.
    private var newestEarned: L16InvitePerson? {
        guard let liveInvitees else { return nil }
        for item in liveInvitees {
            if case .earned = item.reward { return L16LiveMap.invitePerson(item) }
        }
        return nil
    }

    /// `.member-earn`: the newest reward, with the green scan beam over the avatar and the check that pops in after it.
    private var earn: some View {
        Button {
            // Live rows carry no member link the profile page can open safely; the sample keeps its demo profile.
            if liveInvitees == nil { bus.push(CheinLink.to("user-profile"), param: "u2", lang: lang) }
        } label: {
            HStack(spacing: CheinSpace.side - CheinRadius.xs / 4) {
                L16InvScan(avatar: newestEarned?.avatar ?? L16Library.invites[0].people[0].avatar)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    Text((newestEarned.map { CheinCopy(zh: "\($0.reward.zh) 积分", en: "\($0.reward.en) pts") } ?? CheinCopy(zh: "+120 积分", en: "+120 pts")).text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text((newestEarned.map { CheinCopy(zh: "\($0.name.zh) · 首购奖励已到账", en: "\($0.name.en) · First purchase reward received") } ?? CheinCopy(zh: "阿柚 · 首购奖励已到账", en: "A-You · First purchase reward received")).text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text((newestEarned.map { CheinCopy(zh: String($0.when.zh.prefix(10)), en: String($0.when.en.prefix(10))) } ?? CheinCopy(zh: "12月9日", en: "Dec 9")).text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(CheinRadius.s + CheinRadius.xs / 4)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .contentShape(CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
        }
        .buttonStyle(L16Press())
    }

    private func monthBlock(_ month: L16InviteMonth) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            // Reference 12-20: the month is a 20 pt bold section title, its total 15 pt semibold grey.
            HStack(alignment: .firstTextBaseline) {
                Text(month.label.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(syncing ? CheinCopy(zh: "待同步", en: "Pending sync").text(lang) : month.reward.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .contentTransition(.opacity)
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.top, CheinSpace.titleToContent)
            .padding(.bottom, CheinRadius.xs)
            L16Group {
                ForEach(Array(month.people.enumerated()), id: \.element.id) { offset, person in
                    if offset > 0 { L16ComplDivider() }
                    personRow(person)
                }
            }
        }
    }

    private func personRow(_ person: L16InvitePerson) -> some View {
        let mute = person.muted || syncing
        return Button {
            bus.push(CheinLink.to("user-profile"), param: "u2", lang: lang)
        } label: {
            HStack(spacing: CheinRadius.s) {
                // trust.js: `<img src="${x.a}" style="width:40px;height:40px;border-radius:50%">`.
                CheinPicture(person.avatar)
                    .frame(width: CheinHit.minimum - CheinRadius.xs / 2, height: CheinHit.minimum - CheinRadius.xs / 2)
                    .background(CheinColor.secondaryFill)
                    .clipShape(Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    Text(shownName(person))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    L16DotLine(dot: mute ? CheinColor.warning : CheinColor.success, parts: [person.status.text(lang)])
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // Reference 12-20: an arrived reward is accent 「+120 积分」; a pending one is grey text, no chip.
                Text(syncing ? CheinCopy(zh: "待同步", en: "Pending sync").text(lang) : rewardText(person, muted: mute))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(mute ? CheinColor.textSecondary : CheinColor.accent)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.xs / 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16ComplRowPress())
        .l16Settle()
    }

    /// `member-lnk` 加载更多 → 正在加载… → (once, sometimes) 没加载出来 · 重试.
    private var loadMoreButton: some View {
        Button {
            guard !loadingMore else { return }
            moreTaps += 1
            loadMore()
        } label: {
            HStack(spacing: CheinRadius.xs) {
                if loadingMore {
                    ProgressView()
                        .tint(CheinColor.textSecondary)
                }
                Text(loadingMore
                    ? CheinCopy(zh: "正在加载…", en: "Loading…").text(lang)
                    : (failedOnce && !retried ? CheinCopy(zh: "没加载出来 · 重试", en: "Didn't load · Retry").text(lang) : CheinCopy(zh: "加载更多", en: "Load more").text(lang)))
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16Press())
        .disabled(loadingMore)
        .padding(.vertical, CheinRadius.xs)
        .cheinHaptic(.selection, trigger: moreTaps)
    }

    private func rewardText(_ person: L16InvitePerson, muted: Bool) -> String {
        let raw = person.reward.text(lang)
        guard !muted, raw.hasPrefix("+"), !raw.contains("积分"), !raw.contains("pts") else { return raw }
        return raw + CheinCopy(zh: " 积分", en: " pts").text(lang)
    }

    private func shownName(_ person: L16InvitePerson) -> String {
        if lang == .en, person.name.zh == "阿柚" { return "A-You" }
        return person.name.text(lang)
    }

    private func loadMore() {
        loadingMore = true
        if failedOnce { retried = true }
        if liveInvitees != nil, let data = L16Live.data {
            loadMoreLive(data)
            return
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            loadingMore = false
            if !failedOnce, Double.random(in: 0..<1) < 0.35 {
                failedOnce = true
                return
            }
            more = true
        }
    }
}

private enum InviteMetric {
    /// Reference 12-20 reward total, ~64 pt.
    static let total: CGFloat = 64
}

/// `.member-scan`: a 52 pt avatar with a green beam that sweeps down and back twice (1.4 s each),
/// then a check badge that pops in with the spring at 2.6 s. Reduce Motion shows the badge with no beam.
private struct L16InvScan: View {
    let avatar: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var down = false
    @State private var beamOn = true
    @State private var badge = false

    private var size: CGFloat { CheinHit.minimum + CheinRadius.xs }

    var body: some View {
        ZStack(alignment: .top) {
            // `.member-scan img`: 52 pt round photo of the invitee.
            CheinPicture(avatar)
                .frame(width: size, height: size)
                .background(CheinColor.secondaryFill)
                .clipShape(Circle())
            if !reduceMotion && beamOn {
                LinearGradient(colors: [Color.clear, CheinColor.success, Color.clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: size, height: CheinRadius.xs / 2 - CheinRadius.xs / 8)
                    .offset(y: down ? size - CheinRadius.xs / 2 : 0)
                    .transition(.opacity)
            }
        }
        .frame(width: size, height: size)
        .overlay(alignment: .bottomTrailing) {
            Image(systemName: "checkmark")
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinRadius.card, height: CheinRadius.card)
                .background(CheinColor.success, in: Circle())
                .offset(x: CheinRadius.xs / 2, y: CheinRadius.xs / 2)
                .scaleEffect(badge || reduceMotion ? 1 : 0.4)
                .opacity(badge || reduceMotion ? 1 : 0)
        }
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            // member-beam: 1.4 s ease-in-out, down and back, two runs.
            withAnimation(.easeInOut(duration: 0.7).repeatCount(4, autoreverses: true)) { down = true }
            withAnimation(CheinMotion.pop.delay(2.6)) { badge = true }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 2_800_000_000)
                withAnimation(CheinMotion.glass) { beamOn = false }
            }
        }
    }
}
