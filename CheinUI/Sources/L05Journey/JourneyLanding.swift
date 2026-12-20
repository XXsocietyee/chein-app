import SwiftUI
import CheinDesign
import CheinAssets

struct PlayMode: Identifiable {
    let id: Int
    let symbol: String
    let title: CheinCopy
    let detail: CheinCopy
    let enabled: Bool
}

enum L05Modes {
    static let all: [PlayMode] = [
        PlayMode(id: 0, symbol: "person.2", title: CheinCopy(zh: "一起玩", en: "Play together"), detail: CheinCopy(zh: "同一张地图，分头找线索", en: "The same map, search for clues separately"), enabled: true),
        PlayMode(id: 1, symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "各玩各的", en: "Everyone plays solo"), detail: CheinCopy(zh: "各自一条路线，终点会合", en: "Each takes their own route and meets at the finish"), enabled: true),
        PlayMode(id: 2, symbol: "flag", title: CheinCopy(zh: "竞速", en: "Race"), detail: CheinCopy(zh: "人数不足 3 人", en: "Fewer than 3 people"), enabled: false)
    ]

    static let rules: [[(CheinCopy, Bool)]] = [
        [
            (CheinCopy(zh: "同一张地图", en: "The same map"), true),
            (CheinCopy(zh: "线索共享", en: "Clue sharing"), true),
            (CheinCopy(zh: "分数合计", en: "Total score"), true)
        ],
        [
            (CheinCopy(zh: "各自路线", en: "Individual routes"), true),
            (CheinCopy(zh: "终点会合", en: "Meet at the finish"), true),
            (CheinCopy(zh: "分数各算", en: "Scores counted separately"), false)
        ]
    ]
}

/// `tilesHtml` — the 2-column mode tiles (`.§mtiles`). Tiles rise in one after another; the selected tile wears a
/// white 1.5 pt border; 竞速 is dimmed and not tappable, with its reason ("人数不足 3 人") printed on the tile.
struct PlayModePicker: View {
    @Binding var mode: Int
    /// Called on every tap of an enabled tile (the prototype re-renders the rules even when the same tile is tapped).
    var onPick: ((Int) -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    var body: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: CheinRadius.xs + CheinRadius.xs / 4),
                GridItem(.flexible(), spacing: CheinRadius.xs + CheinRadius.xs / 4)
            ],
            spacing: CheinRadius.xs + CheinRadius.xs / 4
        ) {
            ForEach(L05Modes.all) { item in
                modeTile(item)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func modeTile(_ item: PlayMode) -> some View {
        let selected = mode == item.id
        return L05HitButton {
            guard item.enabled else { return }
            mode = item.id
            onPick?(item.id)
        } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs - CheinRadius.xs / 4) {
                Image(systemName: item.symbol)
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                L05Text(copy: item.title, style: .subhead, weight: .semibold)
                L05Text(copy: item.detail, style: .caption, color: CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .topLeading)
            .padding(CheinRadius.s + CheinRadius.xs / 4)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .overlay {
                CheinRadius.continuous(CheinRadius.m)
                    .stroke(CheinColor.primaryFill.opacity(selected ? 1 : 0), lineWidth: 1.5)
            }
            .animation(CheinMotion.glass, value: selected)
            .opacity(item.enabled ? 1 : 0.45)
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .disabled(!item.enabled)
        .modifier(L05InvRise(delay: L05InvBeat.tileDelay(item.id)))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(Text(item.detail.text(lang)))
    }
}

/// `.§rule` row. After a mode change every row re-enters with `.§rise` (i × 0.06 s).
private struct L05InvRuleRow: View {
    let rule: (CheinCopy, Bool)
    let index: Int
    let rises: Bool

    var body: some View {
        HStack(spacing: CheinRadius.xs + CheinRadius.xs / 4) {
            Circle()
                .fill(rule.1 ? CheinColor.success : CheinColor.textPrimary.opacity(0.25))
                .frame(width: CheinRadius.xs, height: CheinRadius.xs)
            L05Text(copy: rule.0, style: .footnote)
            Spacer(minLength: CheinRadius.xs)
            L05Text(
                copy: rule.1 ? CheinCopy(zh: "开", en: "On") : CheinCopy(zh: "关", en: "Off"),
                style: .footnote,
                color: CheinColor.textSecondary
            )
        }
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
        .padding(.vertical, CheinRadius.xs)
        .accessibilityElement(children: .combine)
        .modifier(L05InvRise(delay: L05InvBeat.ruleDelay(index), active: rises))
    }
}

/// `.§duo` — inviter avatar, three breathing link dots, and the seat waiting for you (dashed +, or a white "2").
struct InviteCard: View {
    let state: String
    @Environment(\.cheinLang) private var lang

    private var gift: Bool { state == "gift" }
    private var claimed: Bool { state == "claimed" }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: L05InvSize.dotGap) {
                inviter
                L05InvLinkDots()
                you
            }
            .frame(maxWidth: .infinity)
            .padding(.top, L05InvSize.dotGap)
            .padding(.bottom, CheinRadius.s)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(duoLabel.text(lang)))
            if !gift {
                L05Text(copy: CheinCopy(zh: "阿柚", en: "Ayou"), style: .subhead, weight: .semibold, align: .center)
                    .frame(maxWidth: .infinity)
            }
            L05Pill(copy: L05ReportData.theme)
                .padding(.top, CheinRadius.xs)
                .padding(.bottom, CheinSpace.side + CheinRadius.xs / 4)
                .frame(maxWidth: .infinity)
        }
    }

    private var duoLabel: CheinCopy {
        if gift { return CheinCopy(zh: "朋友送你一张票", en: "A friend sent you a ticket") }
        if claimed { return CheinCopy(zh: "阿柚和你 · 第 2 席", en: "A-You and you · Seat 2") }
        return CheinCopy(zh: "阿柚邀请你同行", en: "A-You invites you along")
    }

    private var inviter: some View {
        ZStack {
            L05InvRing()
            if gift {
                Circle().fill(CheinColor.secondaryFill)
                Image(systemName: "gift")
                    .font(.chein(.title1, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            } else {
                Circle().fill(CheinColor.primaryFill)
                CheinPicture(L05Pic.memoji(0), mode: .fit)
                    .clipShape(Circle())
            }
        }
        .frame(width: L05InvSize.avatar, height: L05InvSize.avatar)
    }

    private var you: some View {
        ZStack {
            L05InvRing()
            if claimed {
                Circle()
                    .fill(CheinColor.primaryFill)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                Text("2")
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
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
        .animation(CheinMotion.pop, value: claimed)
    }
}

struct JourneyLandingPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var mode = 0
    @State private var rulePass = 0
    @State private var covers: [L05Cover] = []
    @State private var toast: CheinCopy?

    private var live: Bool {
        switch state {
        case "normal", "claimed", "gift", "pending", "claim-fail", "closed":
            return true
        default:
            return false
        }
    }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "同行邀请", en: "Walk invite"), showsLargeTitle: false) {
            if live {
                ScrollView { liveBody }
                    .safeAreaInset(edge: .bottom, spacing: 0) { claimBar }
            } else {
                ScrollView { blockedBody }
            }
        }
        .overlay {
            L05SheetStack(covers: $covers) { _ in
                MapDirections { toast = $0 }
            }
        }
        .l05Toast($toast)
    }

    @ViewBuilder
    private var blockedBody: some View {
        switch state {
        case "loading":
            L05InvSkeleton(kind: .profile)
        case "missing-param":
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back"), boxed: true) { l05.back() }
        case "error":
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接暂未读取", en: "Link not read yet"), actionTitle: CheinCopy(zh: "重试", en: "Retry"), boxed: true, busy: true) { state = "normal" }
        case "gift-claimed":
            L05Status(symbol: "gift", title: CheinCopy(zh: "礼物已被领取", en: "Gift has been claimed"), actionTitle: CheinCopy(zh: "先逛逛", en: "Browse first"), boxed: true) { l05.swap(CheinLink.to("home")) }
        case "expired":
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "邀请已过期", en: "Invite expired"), boxed: true)
        case "signed-out":
            // State-gap lane (play): a guest opens the invite link — the seat waits for an account.
            L05Status(symbol: "person", title: CheinCopy(zh: "登录后领取同行席位", en: "Log in to claim your seat"), detail: CheinCopy(zh: "阿柚给你留了一席，登录后回到这里领取", en: "Ayou saved you a seat. Log in and come back here to claim it"), actionTitle: CheinCopy(zh: "登录", en: "Log in"), boxed: true) { l05.open(CheinLink.to("login")) }
        case "gift-signed-out":
            L05Status(symbol: "gift", title: CheinCopy(zh: "登录后领取礼物", en: "Sign in to claim the gift"), detail: CheinCopy(zh: "登录后回到这里领取", en: "登录后回到这里领取"), actionTitle: CheinCopy(zh: "登录", en: "Log in"), boxed: true) { l05.open(CheinLink.to("login")) }
        case "full":
            // State-gap lane (play): every companion seat was claimed before this player opened the link.
            L05Status(symbol: "person.2", title: CheinCopy(zh: "席位已经领完了", en: "All seats are taken"), detail: CheinCopy(zh: "这一局的同行席位都有人了，可以请阿柚再开一局", en: "Every seat in this round is taken. Ask Ayou to start another"), actionTitle: CheinCopy(zh: "先逛逛", en: "Browse first"), boxed: true) { l05.swap(CheinLink.to("home")) }
        default:
            EmptyView()
        }
    }

    private var liveBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            L05CenteredTitle(copy: headline)
                .animation(CheinMotion.glass, value: state)
            InviteCard(state: state)
            L05BlockTitle(title: CheinCopy(zh: "怎么玩", en: "How to play"), top: 0)
            PlayModePicker(mode: $mode) { _ in
                rulePass += 1
            }
            VStack(spacing: 0) {
                ForEach(Array(activeRules.enumerated()), id: \.offset) { index, rule in
                    L05InvRuleRow(rule: rule, index: index, rises: rulePass > 0)
                }
            }
            .id(rulePass)
            .padding(.vertical, CheinRadius.xs)
            L05Group {
                L05Cell(title: CheinCopy(zh: "时间", en: "Time"), value: L05ReportData.meetTime, strong: true)
                L05Cell(title: CheinCopy(zh: "集合", en: "Meet"), value: CheinCopy(zh: "外滩源 · 圆明园路口", en: "Rockbund · Yuanmingyuan Road corner"), strong: true, chevron: true) {
                    covers.append(L05Cover(kind: "maps", full: false, title: CheinCopy(zh: "导航", en: "Directions")))
                }
                L05Cell(
                    title: CheinCopy(zh: "席位", en: "Seats"),
                    value: state == "claimed" ? CheinCopy(zh: "第 2 席 · 已领取", en: "Seat 2 · claimed") : CheinCopy(zh: "剩 2 席", en: "2 spots left"),
                    strong: true
                )
                if state == "closed" {
                    L05Cell(
                        title: CheinCopy(zh: "报名", en: "Sign up"),
                        value: CheinCopy(zh: "已关闭", en: "Off"),
                        strong: true
                    )
                }
            }
            .padding(.bottom, CheinSpace.titleToContent)
        }
    }

    private var headline: CheinCopy {
        if state == "gift" { return CheinCopy(zh: "朋友送你一张票", en: "A friend sent you a ticket") }
        if state == "claimed" { return CheinCopy(zh: "已领取同行席位", en: "Companion seat claimed") }
        return CheinCopy(zh: "阿柚邀请你同行", en: "A-You invites you along")
    }

    private var activeRules: [(CheinCopy, Bool)] {
        let index = min(mode, L05Modes.rules.count - 1)
        return L05Modes.rules[index]
    }

    private func claim() {
        mode = 0
        rulePass = 0
        state = state == "gift" ? "gift-claimed" : "claimed"
    }

    private var claimTitle: CheinCopy {
        if state == "gift" { return CheinCopy(zh: "领取礼物", en: "Claim gift") }
        return CheinCopy(zh: "领取同行席位", en: "Claim companion seat")
    }

    private func claimLine(_ copy: CheinCopy) -> some View {
        L05Text(copy: copy, style: .footnote, color: CheinColor.destructive, align: .center)
            .frame(maxWidth: .infinity)
    }

    private var claimBar: some View {
        L05InvCTA {
            switch state {
            case "pending":
                claimLine(CheinCopy(zh: "结果还没确认，请稍后查询", en: "The result isn't confirmed yet. Check again shortly."))
                L05BusyButton(title: CheinCopy(zh: "查询领取结果", en: "Check the claim result")) {
                    state = "claimed"
                }
            case "claim-fail":
                claimLine(CheinCopy(zh: "领取失败", en: "Couldn't claim it"))
                L05BusyButton(title: CheinCopy(zh: "自己购买", en: "Buy it yourself"), kind: .secondary) {
                    state = "claimed"
                }
            case "claimed":
                CheinButton(CheinCopy(zh: "去开局大厅", en: "Go to the game lobby").text(lang)) {
                    l05.open(CheinLink.to("journey-seats"))
                }
            default:
                L05BusyButton(title: claimTitle) { claim() }
            }
            L05LinkButton(title: CheinCopy(zh: "先逛逛", en: "Browse first")) {
                l05.swap(CheinLink.to("home"))
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// `data-asheet` 导航 — Revolut-style action card: grey pills for each map, a ghost 取消, each tap reports what opened.
private struct MapDirections: View {
    var chosen: (CheinCopy) -> Void
    @Environment(\.l05DismissSheet) private var dismissSheet

    var body: some View {
        VStack(spacing: CheinRadius.xs + CheinRadius.xs / 4) {
            choice(CheinCopy(zh: "苹果地图", en: "Apple Maps"), CheinCopy(zh: "打开苹果地图", en: "Open Apple Maps"))
            choice(CheinCopy(zh: "高德地图", en: "Amap"), CheinCopy(zh: "打开高德地图", en: "Open Amap"))
            L05HitButton(haptic: .light) { dismissSheet() } label: {
                L05Text(copy: CheinCopy(zh: "取消", en: "Cancel"), style: .body, weight: .semibold, color: CheinColor.textSecondary, align: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.textPrimary.opacity(0.07), in: Capsule())
            }
        }
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
        .padding(.top, CheinRadius.xs)
        .padding(.bottom, CheinSpace.side + CheinRadius.xs / 4)
    }

    private func choice(_ title: CheinCopy, _ outcome: CheinCopy) -> some View {
        L05HitButton(haptic: .light) {
            dismissSheet()
            chosen(outcome)
        } label: {
            L05Text(copy: title, style: .body, weight: .semibold, align: .center)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
    }
}
