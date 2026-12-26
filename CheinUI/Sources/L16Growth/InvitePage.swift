import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

struct InvitePage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var more = false
    @State private var loadingMore = false
    @State private var failedOnce = false
    @State private var retried = false
    @State private var moreTaps = 0
    /// Live invitees (L16GrowthData); nil keeps the prototype sample.
    @State private var liveInvitees: [L16LiveInvitee]?
    @State private var liveTotal: Int?
    /// 已到账 of the whole ledger (people, points); nil counts the loaded rows.
    @State private var livePaid: (people: Int, points: String)?
    /// 积分余额; nil leaves its column away.
    @State private var liveBalance: Int?
    @State private var livePage = 1
    @State private var liveTick = 0

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var syncing: Bool { phase == "pending-sync" }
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
        guard liveInvitees != nil || L16Live.data != nil else { return "+360" }
        if let livePaid { return "+" + livePaid.points }
        var sum = Decimal(0)
        for value in liveEarned { sum += Decimal(string: value) ?? 0 }
        return "+" + NSDecimalNumber(decimal: sum).stringValue
    }

    private var invitedLine: CheinCopy {
        // Live before (or without) the read counts nothing, never the prototype's 4 / 3.
        guard let liveInvitees = liveInvitees ?? (L16Live.data != nil ? [L16LiveInvitee]() : nil) else {
            return syncing
                ? CheinCopy(zh: "已邀请 4 人", en: "4 invited")
                : CheinCopy(zh: "已邀请 4 人 · 已到账 3 人", en: "4 invited · 3 paid")
        }
        let invited = liveTotal ?? liveInvitees.count
        let paid = livePaid?.people ?? liveEarned.count
        return syncing
            ? CheinCopy(zh: "已邀请 \(invited) 人", en: "\(invited) invited")
            : CheinCopy(zh: "已邀请 \(invited) 人 · 已到账 \(paid) 人", en: "\(invited) invited · \(paid) paid")
    }

    static func paid(_ page: L16LiveInvitePage) -> (people: Int, points: String)? {
        guard let people = page.paidCount, let points = page.paidPoints else { return nil }
        return (people: people, points: points)
    }

    /// `refreshing`: pull to refresh, which keeps the shown content while reading and after a failed read.
    private func loadLive(refreshing: Bool = false) async {
        guard state == "normal", let data = L16Live.data else { return }
        guard data.isSignedIn else { phase = "signed-out"; return }
        if !refreshing { phase = "loading" }
        let result = await data.invites(page: 1)
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let page):
            var seen = Set<String>()
            liveInvitees = page.invitees.filter { seen.insert($0.id).inserted }
            liveTotal = page.total
            livePaid = Self.paid(page)
            livePage = 1
            more = !page.hasMore
            phase = page.invitees.isEmpty ? "empty" : (page.rewardsReady ? "normal" : "pending-sync")
        case .empty:
            liveInvitees = []
            livePaid = nil
            phase = "empty"
        case .failed(let message):
            if refreshing, L16Network.keepsPage(message) {
                bus.say(L16Network.refreshFailed, lang: lang)
                return
            }
            phase = message == "signed-out" ? "signed-out" : (message == "no-permission" ? "no-permission" : "error")
        case .loading:
            break
        }
        await loadBalance(data)
    }

    /// 积分余额 has a read of its own and comes after the history; a failed one keeps what was read before.
    private func loadBalance(_ data: any L16GrowthData) async {
        guard phase == "normal" || phase == "pending-sync" else { return }
        guard let balance = await data.pointsBalance(), !Task.isCancelled else { return }
        liveBalance = balance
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
                livePaid = Self.paid(page) ?? livePaid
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

    private static let title = CheinCopy(zh: "邀请记录", en: "Invite history")

    /// The words of a shared invite link: the subject, then the line that stands next to the link.
    static let shareTitle = CheinCopy(zh: "邀请好友", en: "Invite friends")
    static let shareText = CheinCopy(zh: "城瘾 · 邀请你一起探索城市", en: "Chein · Come explore the city with me")

    /// Only a read history offers the share (also an empty one: nobody has accepted yet).
    static func sharesLink(_ phase: String) -> Bool { ["normal", "pending-sync", "empty"].contains(phase) }

    /// The player's own invite link (L16GrowthData.inviteLink). The sample page has none and keeps the bar of trust.js
    /// `invite`, which carries only the title.
    private var shareLink: String? {
        guard liveInvitees != nil, Self.sharesLink(phase), let link = L16Live.data?.inviteLink, !link.isEmpty else { return nil }
        return link
    }

    var body: some View {
        page
            // Invitees come from the server: pull to read them again (what is shown stays while reading).
            .refreshable { if !loadingMore { await loadLive(refreshing: true) } }
            .task(id: liveTick) { await loadLive() }
            .animation(CheinMotion.push, value: more)
            .animation(CheinMotion.push, value: phase)
    }

    /// Without a link the bar has no trailing item at all (an empty one would still draw its glass).
    @ViewBuilder
    private var page: some View {
        if let shareLink {
            L16Page(title: Self.title, trail: {
                CheinShareNow(title: Self.shareTitle.text(lang), text: Self.shareText.text(lang), link: shareLink) {
                    // A plain bar symbol, as `L16ShareIconButton` draws it: the system draws the glass.
                    Image(systemName: "square.and.arrow.up")
                }
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityLabel(Text(Self.shareTitle.text(lang)))
            }) { states }
        } else {
            L16Page(title: Self.title) { states }
        }
    }

    @ViewBuilder
    private var states: some View {
        switch phase {
        case "signed-out":
            L16ComplStateBox(symbol: "person", title: CheinCopy(zh: "登录后查看邀请记录", en: "Sign in to view invite history"), actionTitle: CheinCopy(zh: "登录", en: "Sign in")) {
                bus.push(CheinLink.to("login"), lang: lang)
            }
        case "no-permission":
            // trust.js `invite` no-permission: `ui.error` (warning tile), no line, 重试.
            L16ComplStateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "当前身份不能查看邀请记录", en: "This account can’t view invite history"), actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: true) {
                if L16Live.data != nil, state == "normal" { liveTick += 1 } else { phase = "normal" }
            }
        case "loading":
            // trust.js: four 64 pt blocks.
            L16ComplSkeleton(kind: .blocks(4, CheinSpace.rowHeight + 2))
        case "error":
            L16ComplStateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "邀请记录加载失败", en: "Couldn't load invite history"), actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: true) {
                if L16Live.data != nil, state == "normal" { liveTick += 1 } else { phase = "normal" }
            }
        case "empty":
            // trust.js `ui.artEmpty`: the two-layer empty drawing and one line, no action.
            CheinEmptyArt(CheinCopy(zh: "还没有人接受你的邀请", en: "Nobody has accepted your invite yet").text(lang))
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

    /// Direction A hero (`.g5-kick` + `.g5-big` + `R.stats`): accent kicker (opens the points history), the reward
    /// total in the display figure, the avatar stack with the invited line, then 已邀请 / 已到账 / 积分余额 columns.
    private var summary: some View {
        VStack(alignment: .leading, spacing: 0) {
            L16Kicker(text: CheinCopy(zh: "首购奖励积分", en: "First-purchase rewards").text(lang)) {
                bus.push(CheinLink.to("points-history"), lang: lang)
            }
            if syncing {
                Text(CheinCopy(zh: "待同步", en: "Syncing").text(lang))
                    .font(.chein(.largeTitle, weight: .heavy))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinRadius.xs)
            } else {
                L16BigNumber(value: rewardTotal, unit: CheinCopy(zh: "积分", en: "pts").text(lang), size: L16StateMetric.tile)
            }
            L16StackRow(spacing: CheinRadius.s) {
                HStack(spacing: -CheinRadius.xs) {
                    // `.member-stack img`: round photos with a ground ring, −8 pt overlap.
                    ForEach(Array(faces.enumerated()), id: \.offset) { offset, person in
                        face(person, size: faceSize)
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
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
            // trust.js: 积分余额, the third column, opens 积分明细.
            L16StatGrid(stats: heroStats, action: { _ in
                bus.push(CheinLink.to("points-history"), lang: lang)
            }, opens: { $0 == 2 })
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var heroStats: [L16Stat] {
        let people = months.flatMap(\.people)
        let invited = liveInvitees == nil ? people.count : (liveTotal ?? people.count)
        let paid = liveInvitees == nil ? people.filter { !$0.muted }.count : (livePaid?.people ?? liveEarned.count)
        var stats = [
            L16Stat(value: "\(invited)", label: CheinCopy(zh: "已邀请", en: "Invited").text(lang)),
            // trust.js: 已到账 is — while the rewards are syncing.
            L16Stat(value: syncing ? "—" : "\(paid)", label: CheinCopy(zh: "已到账", en: "Paid out").text(lang)),
        ]
        // Live: the balance the server named, or no column.
        let live: String? = liveBalance.map { L16Format.grouped($0) }
        let sample: String? = liveInvitees == nil && L16Live.data == nil ? "1280" : nil
        if let balance = live ?? sample {
            stats.append(L16Stat(value: balance, label: CheinCopy(zh: "积分余额", en: "Balance").text(lang)))
        }
        return stats
    }

    /// `.r5-inv-av img` 30 pt.
    private var faceSize: CGFloat { CheinSpace.sectionTop }

    private func faceTone(_ index: Int) -> Color {
        switch index % 4 {
        case 0: return CheinColor.warning
        case 1: return CheinColor.success
        case 2: return CheinColor.accent
        default: return CheinColor.textSecondary
        }
    }

    private var faces: [L16InvitePerson] {
        Array(months.flatMap(\.people).prefix(4))
    }

    /// An invitee's picture: the prototype file in the sample; live the server's picture, else the letter circle.
    @ViewBuilder
    private func face(_ person: L16InvitePerson, size: CGFloat) -> some View {
        if !person.avatar.isEmpty {
            CheinPicture(person.avatar)
                .frame(width: size, height: size)
        } else {
            CheinRemotePicture(url: person.avatarURL.flatMap { URL(string: $0) }) { _ in
                Text(person.mark)
                    .font(.chein(size < L16Metric.tile ? .caption : .body, weight: .bold))
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge) // the circle keeps its size
                    .foregroundStyle(L16Ink.avatarInk)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(L16Ink.avatar(person.mark))
            }
            .frame(width: size, height: size)
        }
    }

    /// trust.js `invStatus`: 已加入 · 奖励发放中 while syncing, 已加入 · 首购待完成, else 首购奖励已到账.
    private func statusWord(_ person: L16InvitePerson) -> CheinCopy {
        if syncing || person.syncing { return CheinCopy(zh: "已加入 · 奖励发放中", en: "Joined · reward on its way") }
        if person.muted { return CheinCopy(zh: "已加入 · 首购待完成", en: "Joined · first purchase pending") }
        return CheinCopy(zh: "首购奖励已到账", en: "First-purchase reward paid")
    }

    /// trust.js `invReward`: 发放中 while syncing, 待解锁 before the first purchase, else `+120 积分`.
    private func rewardWord(_ person: L16InvitePerson) -> String {
        if syncing || person.syncing { return CheinCopy(zh: "发放中", en: "Paying out").text(lang) }
        if person.muted { return CheinCopy(zh: "待解锁", en: "Locked").text(lang) }
        return "\(person.reward.text(lang)) \(CheinCopy(zh: "积分", en: "pts").text(lang))"
    }

    /// trust.js month total: `N 人` while syncing or when nobody in the month was paid, else the month's reward.
    private func monthTotal(_ month: L16InviteMonth) -> String {
        let paid = month.people.contains { !$0.muted && !$0.syncing }
        if syncing || !paid { return CheinCopy(zh: "\(month.people.count) 人", en: "\(month.people.count) \(month.people.count == 1 ? "person" : "people")").text(lang) }
        return month.reward.text(lang)
    }

    /// The profile an invitee row opens: live only with the server's member id (digits), the sample its demo profile.
    private func profileID(_ person: L16InvitePerson) -> String? {
        if liveInvitees != nil || L16Live.data != nil {
            guard let key = person.key, let member = Int(key), member > 0, String(member) == key else { return nil }
            return key
        }
        switch person.name.zh {
        case "阿柚": return "u2"
        case "老周": return "u3"
        case "一颗橙": return "u4"
        default: return "u6"
        }
    }

    /// Month header (`.r5-sec`: 17 pt bold label, secondary total) over one `.r5-list` card.
    private func monthBlock(_ month: L16InviteMonth) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L16StackRow(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                if !month.label.zh.isEmpty {
                    Text(month.label.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                }
                Text(monthTotal(month))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: month.label.zh.isEmpty ? .infinity : nil, alignment: typeSize.isAccessibilitySize ? .leading : .trailing)
                    .contentTransition(.opacity)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side + CheinRadius.xs / 2)
            L16ListCard {
                ForEach(Array(month.people.enumerated()), id: \.element.id) { offset, person in
                    if offset > 0 { L16Hairline(leading: L16Metric.rowInset + L16Metric.tile + CheinRadius.s) }
                    personRow(person)
                }
            }
        }
    }

    /// `.r5-item`: 44 pt avatar, name, the status dot line, the reward trailing (`chev: false`). The row opens the
    /// profile only when there is one to open.
    @ViewBuilder
    private func personRow(_ person: L16InvitePerson) -> some View {
        if let id = profileID(person) {
            Button {
                if liveInvitees != nil || L16Live.data != nil {
                    bus.push("member-profile", param: id, lang: lang)
                } else {
                    bus.push(CheinLink.to("user-profile"), param: id, lang: lang)
                }
            } label: {
                personLine(person)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L16ComplRowPress())
            .l16Settle()
        } else {
            personLine(person)
                .accessibilityElement(children: .combine)
                .l16Settle()
        }
    }

    private func personLine(_ person: L16InvitePerson) -> some View {
        let mute = person.muted || person.syncing || syncing
        return HStack(spacing: CheinRadius.s) {
            face(person, size: L16Metric.tile)
                .background(CheinColor.secondaryFill)
                .clipShape(Circle())
                .accessibilityHidden(true)
            // At the accessibility sizes the reward stands under the name and status.
            (typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))
                : AnyLayout(HStackLayout(spacing: CheinRadius.s))) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    Text(shownName(person))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    // scene-member-invite-history `timeText`: when the invitee joined; nothing when the server has no time.
                    L16DotStatus(word: statusWord(person).text(lang), tone: mute ? CheinColor.warning : CheinColor.success,
                                 rest: [person.when.text(lang)], lines: 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(rewardWord(person))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(mute ? CheinColor.textTertiary : CheinColor.accent)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, L16Metric.rowInset)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: L16Metric.rowHeight)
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
                    : (failedOnce && !retried ? CheinCopy(zh: "加载失败 · 重试", en: "Couldn't load · Retry").text(lang) : CheinCopy(zh: "加载更多", en: "Load more").text(lang)))
                    .font(.chein(.subhead))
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
