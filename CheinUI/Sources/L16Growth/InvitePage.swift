import SwiftUI
import CheinDesign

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
    @State private var shareClose = 0
    @State private var cardClose = 0
    @State private var closeCardAfterShare = false

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var syncing: Bool { phase == "pending-sync" }
    private var months: [L16InviteMonth] { L16Library.invites + (more ? [L16Library.moreInvites] : []) }

    var body: some View {
        L16Page(title: CheinCopy(zh: "邀请记录", en: "Invite history"), trail: {
            L16IconButton(systemName: "square.and.arrow.up", label: CheinCopy(zh: "邀请好友", en: "Invite friends")) {
                shareCard = true
            }
        }) {
            switch phase {
            case "signed-out":
                L16Status(symbol: "person", title: CheinCopy(zh: "登录后查看邀请记录", en: "Sign in to view invitation records"), actionTitle: CheinCopy(zh: "登录", en: "Sign in")) { bus.push(CheinLink.to("login"), lang: lang) }
            case "loading":
                L16Skeleton()
            case "error":
                L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "邀请记录加载失败", en: "Couldn't load invite history"), detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."), actionTitle: CheinCopy(zh: "重试", en: "Retry")) { phase = "normal" }
            case "empty":
                L16Status(symbol: "gift", title: CheinCopy(zh: "还没有人接受你的邀请", en: "Nobody has accepted your invite yet"), detail: CheinCopy(zh: "好友通过你的邀请首次购买后，你会获得积分", en: "You'll earn points after a friend makes their first purchase through your invite"), actionTitle: CheinCopy(zh: "邀请好友", en: "Invite friends")) { shareCard = true }
            case "normal", "pending-sync":
                summary
                if !syncing { earn }
                ForEach(months) { month in
                    monthBlock(month)
                }
                if more {
                    Text(CheinCopy(zh: "已经到底了", en: "You've reached the end").text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(maxWidth: .infinity)
                } else {
                    L16TextButton(title: loadingMore
                        ? CheinCopy(zh: "正在加载…", en: "Loading…").text(lang)
                        : (failedOnce ? CheinCopy(zh: "没加载出来 · 重试", en: "Didn't load · Retry").text(lang) : CheinCopy(zh: "加载更多", en: "Load more").text(lang))) {
                        loadMore()
                    }
                }
            default:
                EmptyView()
            }
        }
        .l16EdgeBack(enabled: !shareCard && !shareOpen)
        .overlay {
            ZStack {
                if shareCard {
                    L16MotionSheet(recessed: shareOpen, dismissSignal: cardClose, onDismiss: { shareCard = false }) {
                        L16HeadedSheet(title: CheinCopy(zh: "邀请好友", en: "Invite friends")) {
                            VStack(spacing: CheinSpace.side) {
                                Text(CheinCopy(zh: "我的邀请码", en: "My invite code").text(lang))
                                    .font(.chein(.caption))
                                    .foregroundStyle(CheinColor.textTertiary)
                                Text("CY8816")
                                    .font(.chein(.largeTitle, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                Text(CheinCopy(zh: "好友首次购买后，你获得 120 积分", en: "You earn 120 points after a friend's first purchase").text(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(CheinSpace.side)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                            HStack(spacing: CheinSpace.side) {
                                CheinButton(CheinCopy(zh: "复制邀请码", en: "Copy invite code").text(lang), kind: .secondary) {
                                    bus.say(CheinCopy(zh: "已复制邀请码 CY8816", en: "Copied invite code CY8816"), lang: lang)
                                    cardClose += 1
                                }
                                CheinButton(CheinCopy(zh: "分享给好友", en: "Share with friends").text(lang)) {
                                    shareOpen = true
                                }
                            }
                        }
                    }
                }
                if shareOpen {
                    L16MotionSheet(dismissSignal: shareClose, onDismiss: {
                        shareOpen = false
                        if closeCardAfterShare {
                            closeCardAfterShare = false
                            shareCard = false
                        }
                    }) {
                        L16HeadedSheet(title: CheinCopy(zh: "分享", en: "Share")) {
                            L16ShareCover {
                                closeCardAfterShare = true
                                shareClose += 1
                            }
                        }
                    }
                }
            }
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack {
                Text(CheinCopy(zh: "首购奖励积分", en: "First purchase reward points").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                L16HitButton {
                    bus.push(CheinLink.to("points-history"), lang: lang)
                } label: {
                    HStack(spacing: CheinRadius.xs) {
                        Image(systemName: "star.fill")
                            .font(.chein(.caption))
                        Text(CheinCopy(zh: "余额 1,280", en: "Balance 1,280").text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
                }
            }
            Text(syncing ? CheinCopy(zh: "待同步", en: "Pending sync").text(lang) : "+360")
                .font(syncing ? .chein(.title1, weight: .bold) : .chein(.largeTitle, weight: .bold))
                .foregroundStyle(syncing ? CheinColor.textTertiary : CheinColor.textPrimary)
            HStack(spacing: CheinSpace.side) {
                HStack(spacing: -CheinRadius.s) {
                    ForEach(faceMarks, id: \.self) { mark in
                        Text(mark)
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinSpace.titleToContent + CheinRadius.s, height: CheinSpace.titleToContent + CheinRadius.s)
                            .background(CheinColor.warning, in: Circle())
                            .overlay(Circle().stroke(CheinColor.ground, lineWidth: CheinRadius.xs / 2))
                    }
                }
                Text(syncing
                    ? CheinCopy(zh: "已邀请 4 人", en: "4 invited").text(lang)
                    : CheinCopy(zh: "已邀请 4 人 · 已到账 3 人", en: "4 invited · Received by 3").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private var faceMarks: [String] {
        L16Library.invites.flatMap(\.people).prefix(4).map(\.mark)
    }

    private var earn: some View {
        let person = L16Library.invites[0].people[0]
        return Button {
            bus.push(CheinLink.to("user-profile"), lang: lang)
        } label: {
            HStack(spacing: CheinSpace.side) {
                Text(person.mark)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.success, in: Circle())
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "checkmark")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinRadius.l, height: CheinRadius.l)
                            .background(CheinColor.success, in: Circle())
                    }
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(CheinCopy(zh: "+120 积分", en: "+120 pts").text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(CheinCopy(zh: "阿柚 · 首购奖励已到账", en: "A-You · First purchase reward received").text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: CheinSpace.side)
                Text(CheinCopy(zh: "12月9日", en: "Dec 9").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
        }
        .buttonStyle(L16Press())
    }

    private func monthBlock(_ month: L16InviteMonth) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                Text(month.label.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                Spacer()
                Text(syncing ? CheinCopy(zh: "待同步", en: "Pending sync").text(lang) : month.reward.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side * 2)
            L16Group {
                ForEach(month.people) { person in
                    Button {
                        bus.push(CheinLink.to("user-profile"), lang: lang)
                    } label: {
                        HStack(spacing: CheinSpace.side) {
                            Text(person.mark)
                                .font(.chein(.body, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: Circle())
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                Text(shownName(person))
                                    .font(.chein(.body, weight: .medium))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text("\(person.when.text(lang)) · \(person.status.text(lang))")
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textTertiary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: CheinSpace.side)
                            Text(syncing ? CheinCopy(zh: "待同步", en: "Pending sync").text(lang) : person.reward.text(lang))
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle((person.muted || syncing) ? CheinColor.textSecondary : CheinColor.success)
                                .multilineTextAlignment(.trailing)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, CheinRadius.s)
                                .padding(.vertical, CheinRadius.xs)
                                .background((person.muted || syncing) ? CheinColor.secondaryFill : CheinColor.success.opacity(0.16), in: Capsule())
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                        .padding(.horizontal, CheinSpace.side)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L16Press())
                    .l16Settle()
                }
            }
        }
    }

    private func shownName(_ person: L16InvitePerson) -> String {
        if lang == .en, person.name.zh == "阿柚" { return "A-You" }
        return person.name.text(lang)
    }

    private func loadMore() {
        loadingMore = true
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
