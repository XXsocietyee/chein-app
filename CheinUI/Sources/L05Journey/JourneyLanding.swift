import SwiftUI
import CheinDesign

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

struct PlayModePicker: View {
    @Binding var mode: Int
    @Environment(\.cheinLang) private var lang

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: CheinSpace.cardGap), GridItem(.flexible(), spacing: CheinSpace.cardGap)], spacing: CheinSpace.cardGap) {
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
        } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Image(systemName: item.symbol)
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(item.enabled ? CheinColor.textPrimary : CheinColor.textTertiary)
                L05Text(copy: item.title, style: .subhead, weight: .semibold, color: item.enabled ? CheinColor.textPrimary : CheinColor.textTertiary)
                L05Text(copy: item.detail, style: .caption, color: CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .overlay {
                CheinRadius.continuous(CheinRadius.m)
                    .stroke(selected ? CheinColor.primaryFill : CheinColor.primaryFill.opacity(0), lineWidth: 1.5)
            }
            .opacity(item.enabled ? 1 : 0.45)
        }
        .allowsHitTesting(item.enabled)
        .modifier(L05Rise(delay: Double(item.id) * 0.09 + 0.12))
        .accessibilityHint(Text(item.detail.text(lang)))
    }
}

private struct RuleRise: ViewModifier {
    var pass: Int
    var delay: Double
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .opacity(pass == 0 || on ? 1 : 0)
            .offset(y: pass == 0 || on ? 0 : CheinSpace.side)
            .onAppear {
                guard pass > 0 else { return }
                withAnimation(CheinMotion.push.delay(delay)) { on = true }
            }
    }
}

private struct L05Rise: ViewModifier {
    var delay: Double
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(y: on ? 0 : CheinSpace.side)
            .onAppear {
                withAnimation(CheinMotion.push.delay(delay)) { on = true }
            }
    }
}

struct InviteCard: View {
    let state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang

    private var gift: Bool { state == "gift" }
    private var claimed: Bool { state == "claimed" }

    var body: some View {
        if claimed {
            L05HitButton(action: openLobby) { face }
                .accessibilityLabel(Text(CheinCopy(zh: "去开局大厅", en: "Go to the game lobby").text(lang)))
        } else {
            face
        }
    }

    private var face: some View {
        VStack(spacing: CheinSpace.cardGap) {
            hero
            if !gift {
                L05Text(copy: CheinCopy(zh: "阿柚", en: "A-You"), style: .body, weight: .semibold, align: .center)
            }
            L05Pill(copy: L05ReportData.theme)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    private var hero: some View {
        HStack(spacing: CheinSpace.cardGap) {
            avatar(gift: gift)
            HStack(spacing: CheinRadius.xs) {
                ForEach(0..<3, id: \.self) { _ in
                    Circle()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                }
            }
            you
        }
    }

    private func avatar(gift: Bool) -> some View {
        ZStack {
            Circle().fill(CheinColor.surface)
            if gift {
                Image(systemName: "gift")
                    .font(.chein(.title2, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            } else {
                Text("柚")
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
            }
        }
        .frame(width: CheinSpace.rowHeight + CheinSpace.side, height: CheinSpace.rowHeight + CheinSpace.side)
        .overlay { Circle().stroke(CheinColor.textTertiary, lineWidth: 1) }
    }

    private var you: some View {
        ZStack {
            if claimed {
                Circle().fill(CheinColor.primaryFill)
                Text("2")
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
            } else {
                Circle().stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [CheinRadius.xs, CheinRadius.xs]))
                Image(systemName: "plus")
                    .font(.chein(.title2, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .frame(width: CheinSpace.rowHeight + CheinSpace.side, height: CheinSpace.rowHeight + CheinSpace.side)
    }

    private func openLobby() {
        l05.open(CheinLink.to("journey-seats"))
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

    var body: some View {
        L05Screen(title: CheinCopy(zh: "同行邀请", en: "Walk invite")) {
            if state == "normal" || state == "claimed" || state == "gift" {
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
            L05Skeleton(rows: 3)
        case "missing-param":
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back"), boxed: true) { l05.back() }
        case "error":
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接暂未读取", en: "Link not read yet"), actionTitle: CheinCopy(zh: "重试", en: "Retry"), boxed: true, busy: true) { state = "normal" }
        case "gift-claimed":
            L05Status(symbol: "gift", title: CheinCopy(zh: "礼物已被领取", en: "Gift has been claimed"), actionTitle: CheinCopy(zh: "先逛逛", en: "Browse first"), boxed: true) { l05.swap(CheinLink.to("home")) }
        case "expired":
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "邀请已过期", en: "Invite expired"), boxed: true)
        default:
            EmptyView()
        }
    }

    private var liveBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            L05CenteredTitle(copy: headline)
            InviteCard(state: state)
            L05BlockTitle(title: CheinCopy(zh: "怎么玩", en: "How to play"), top: CheinSpace.cardGap)
            PlayModePicker(mode: $mode)
            VStack(spacing: 0) {
                ForEach(Array(activeRules.enumerated()), id: \.offset) { index, rule in
                    HStack(spacing: CheinRadius.s) {
                        Circle()
                            .fill(rule.1 ? CheinColor.success : CheinColor.textTertiary)
                            .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                        L05Text(copy: rule.0, style: .footnote)
                        Spacer(minLength: CheinRadius.xs)
                        L05Text(
                            copy: rule.1 ? CheinCopy(zh: "开", en: "On") : CheinCopy(zh: "关", en: "Off"),
                            style: .footnote,
                            color: CheinColor.textSecondary
                        )
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinRadius.xs)
                    .modifier(RuleRise(pass: rulePass, delay: Double(index) * 0.06))
                }
            }
            .id(rulePass)
            .padding(.top, CheinRadius.xs)
            .onChange(of: mode) { _ in rulePass += 1 }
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
            }
            .padding(.top, CheinSpace.cardGap)
            .padding(.bottom, CheinSpace.sectionTop)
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
        state = state == "gift" ? "gift-claimed" : "claimed"
    }

    private var claimBar: some View {
        let gift = state == "gift"
        let claimed = state == "claimed"
        return L05CTA {
            if claimed {
                CheinButton(CheinCopy(zh: "去开局大厅", en: "Go to the game lobby").text(lang)) {
                    l05.open(CheinLink.to("journey-seats"))
                }
            } else {
                L05BusyButton(title: gift ? CheinCopy(zh: "领取礼物", en: "Claim gift") : CheinCopy(zh: "领取同行席位", en: "Claim companion seat")) {
                    claim()
                }
            }
            L05LinkButton(title: CheinCopy(zh: "先逛逛", en: "Browse first")) {
                l05.swap(CheinLink.to("home"))
            }
            .frame(maxWidth: .infinity)
        }
    }

}

private struct MapDirections: View {
    var chosen: (CheinCopy) -> Void
    @Environment(\.l05DismissSheet) private var dismissSheet

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            choice(CheinCopy(zh: "苹果地图", en: "Apple Maps"), CheinCopy(zh: "打开苹果地图", en: "Open Apple Maps"))
            choice(CheinCopy(zh: "高德地图", en: "Amap"), CheinCopy(zh: "打开高德地图", en: "Open Amap"))
            L05HitButton { dismissSheet() } label: {
                L05Text(copy: CheinCopy(zh: "取消", en: "Cancel"), style: .body, weight: .semibold, color: CheinColor.textSecondary, align: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.textPrimary.opacity(0.07), in: Capsule())
            }
        }
        .padding(CheinSpace.side)
    }

    private func choice(_ title: CheinCopy, _ outcome: CheinCopy) -> some View {
        L05HitButton {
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
