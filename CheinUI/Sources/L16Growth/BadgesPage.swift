import SwiftUI
import CheinDesign

struct L16BadgeDetail: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let badge: L16Badge
    var onClose: () -> Void
    @State private var share = false

    var body: some View {
        L16Sheet(title: CheinCopy(zh: "", en: "")) {
            VStack(spacing: CheinSpace.side) {
                medalFace(badge, lockedGlyph: false, side: CheinSpace.rowHeight * 2, corner: CheinRadius.sheet)
                    .frame(maxWidth: .infinity)
                Text(badge.name.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                L16Tag(text: badge.rarity.text(lang), tone: rarityTone)
                Text(badge.about.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            L16Group {
                infoRow(CheinCopy(zh: "获得时间", en: "Earned on").text(lang), badge.locked ? CheinCopy(zh: "未点亮", en: "Not lit").text(lang) : (badge.earned?.text(lang) ?? ""))
                infoRow(badge.locked ? CheinCopy(zh: "如何点亮", en: "How to light it up").text(lang) : CheinCopy(zh: "获得条件", en: "How to earn").text(lang), badge.condition.text(lang))
            }
            if badge.locked {
                CheinButton(CheinCopy(zh: "去点亮", en: "Light up").text(lang)) {
                    onClose()
                    bus.push(CheinLink.to("roam"), lang: lang)
                }
            } else {
                L16ActionButton(title: CheinCopy(zh: "查看 3D 徽章", en: "View 3D badge").text(lang), systemName: "chevron.right", kind: .primary, trailing: true) {
                    onClose()
                    bus.push(CheinLink.to("badge-3d"), param: badge.name.zh, lang: lang)
                }
                CheinButton(CheinCopy(zh: "分享徽章", en: "Share badge").text(lang), kind: .secondary) {
                    share = true
                }
            }
        }
        .l16SheetChrome(full: true)
        .sheet(isPresented: $share) {
            L16ShareSheet().l16SheetChrome()
        }
    }

    private var rarityTone: L16Tone {
        switch badge.rarity.zh {
        case "稀有": .accent
        case "史诗": .warning
        case "限定": .destructive
        default: .secondary
        }
    }

    private func medalFace(_ badge: L16Badge, lockedGlyph: Bool, side: CGFloat, corner: CGFloat = CheinRadius.l) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(badge.locked ? CheinColor.secondaryFill : CheinColor.surface)
                .frame(width: side, height: side)
            Circle()
                .fill(badge.locked ? CheinColor.secondaryFill : badge.tone.color)
                .frame(width: side * 0.65, height: side * 0.65)
            if badge.locked && lockedGlyph {
                Image(systemName: "lock")
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textTertiary)
            } else {
                Text(badge.glyph)
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(badge.locked ? CheinColor.textTertiary : CheinColor.primaryText)
            }
        }
        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            Text(title)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinSpace.side)
            Text(value)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
    }
}

struct BadgesPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var tab = 0
    @State private var selected: L16Badge?

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var title: CheinCopy { CheinCopy(zh: "收集册", en: "Collection") }
    private var all: [L16Badge] { L16Library.allBadges }
    private var lit: Int { all.filter { !$0.locked }.count }

    var body: some View {
        L16Page(title: title, collapses: false, trail: {
            L16IconButton(systemName: "square.and.arrow.up", label: CheinCopy(zh: "分享", en: "Share")) {
                bus.share()
            }
        }) {
            L16FillTabs(titles: [
                CheinCopy(zh: "勋章", en: "Badges"),
                CheinCopy(zh: "邮票", en: "Stamps"),
                CheinCopy(zh: "藏品", en: "Collection"),
            ], index: $tab)
            if phase == "signed-out" {
                L16Status(symbol: "person", title: CheinCopy(zh: "登录后查看我的勋章", en: "Sign in to view my badges"), actionTitle: CheinCopy(zh: "登录", en: "Sign in")) {
                    bus.push(CheinLink.to("login"), lang: lang)
                }
            } else if tab == 0 {
                medals
            } else if tab == 1 {
                linkCard(
                    CheinCopy(zh: "城市邮票 · 6 枚", en: "City stamps · 6"),
                    CheinCopy(zh: "上海 4 · 杭州 1 · 苏州 1", en: "Shanghai 4 · Hangzhou 1 · Suzhou 1"),
                    CheinCopy(zh: "打开邮票册", en: "Open stamp album")
                ) { bus.push(CheinLink.to("city-stamp"), lang: lang) }
            } else {
                linkCard(
                    CheinCopy(zh: "藏品 · 3 件", en: "Collection · 3 items"),
                    CheinCopy(zh: "旧码头铜钥匙 · 胶片盒 · 夜行灯", en: "Old Dock brass key · Film canister · Night-walk lantern"),
                    CheinCopy(zh: "查看藏品", en: "View collectible")
                ) { bus.push(CheinLink.to("roam-passport"), lang: lang) }
            }
        }
        .sheet(item: $selected) { badge in
            L16BadgeDetail(badge: badge) { selected = nil }
        }
    }

    @ViewBuilder
    private var medals: some View {
        switch phase {
        case "loading":
            L16ListSkeleton()
            Text(CheinCopy(zh: "正在加载勋章", en: "Loading badges").text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity)
        case "error":
            L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "勋章数据没有到达", en: "Badge data didn't arrive"), detail: L16Network.detail, actionTitle: CheinCopy(zh: "重试", en: "Retry")) { reload() }
        case "partial":
            L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "部分勋章数据未到达，当前结果不完整", en: "Some badge data didn't arrive, so the result is incomplete"), detail: L16Network.detail, actionTitle: CheinCopy(zh: "重试", en: "Retry")) { reload() }
        case "empty":
            ring(lit: 0, total: 0)
            L16Status(symbol: "star", title: CheinCopy(zh: "还没有点亮勋章", en: "No badges lit up yet"), detail: CheinCopy(zh: "完成第一次打卡就能点亮「开始在场」", en: "Make your first check-in to light up “Start Being Here”"), actionTitle: CheinCopy(zh: "去探索", en: "Explore")) { bus.push(CheinLink.to("roam"), lang: lang) }
        case "normal":
            ring(lit: lit, total: all.count)
            ForEach(L16Library.badges) { group in
                Text(group.title.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.sectionTop)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinSpace.cardGap), count: 3), spacing: CheinSpace.cardGap) {
                    ForEach(group.items) { badge in
                        Button {
                            selected = badge
                        } label: {
                            medal(badge)
                        }
                        .buttonStyle(L16Press())
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        default:
            EmptyView()
        }
    }

    private func ring(lit: Int, total: Int) -> some View {
        let fraction = total == 0 ? 0 : Double(lit) / Double(total)
        return ZStack {
            Circle().stroke(CheinColor.secondaryFill, lineWidth: CheinRadius.xs)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(CheinColor.warning, style: StrokeStyle(lineWidth: CheinRadius.xs, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: CheinRadius.xs) {
                Text("\(lit)")
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(lang == .en ? "of \(total)" : "共 \(total)")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .frame(width: CheinSpace.rowHeight + CheinSpace.titleToContent, height: CheinSpace.rowHeight + CheinSpace.titleToContent)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .accessibilityLabel(Text(lang == .en ? "\(lit) of \(total)" : "\(lit) 共 \(total)"))
    }

    private func reload() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            phase = "normal"
        }
    }

    private func medal(_ badge: L16Badge) -> some View {
        let side = CheinSpace.rowHeight + CheinRadius.l
        return VStack(spacing: CheinRadius.xs) {
            ZStack {
                RoundedRectangle(cornerRadius: CheinRadius.l, style: .continuous)
                    .fill(badge.locked ? CheinColor.secondaryFill : CheinColor.surface)
                    .frame(width: side, height: side)
                Circle()
                    .fill(badge.locked ? CheinColor.secondaryFill : badge.tone.color)
                    .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                if badge.locked {
                    Image(systemName: "lock")
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textTertiary)
                } else {
                    Text(badge.glyph)
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                }
            }
            .frame(minHeight: CheinHit.minimum)
            Text(badge.name.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(badge.locked ? badge.condition.text(lang) : (badge.earned?.text(lang) ?? ""))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        .accessibilityLabel(Text(badge.name.text(lang)))
    }

    private func linkCard(_ title: CheinCopy, _ detail: CheinCopy, _ action: CheinCopy, go: @escaping () -> Void) -> some View {
        L16Card {
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(detail.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            L16ActionButton(title: action.text(lang), systemName: "chevron.right", kind: .secondary, trailing: true, action: go)
        }
    }
}

struct Badge3DPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var bus: L16Bus
    let state: String
    let name: String?
    @State private var phase: String
    @State private var angle: Double = 0
    @State private var dragStart: Double = 0
    @State private var dragging = false
    @State private var held = false

    init(state: String, name: String?) {
        self.state = state
        self.name = name
        _phase = State(initialValue: state)
    }

    private var badge: L16Badge { L16Library.badge(named: name) }
    private var title: CheinCopy { CheinCopy(zh: "徽章", en: "Badges") }

    var body: some View {
        L16Page(title: title, trail: {
            L16IconButton(systemName: "square.and.arrow.up", label: CheinCopy(zh: "分享", en: "Share")) {
                bus.share()
            }
        }) {
            if phase == "missing-param" {
                L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
            } else if phase == "normal" || phase == "loading" || phase == "fallback" {
                stage
                VStack(spacing: CheinRadius.xs) {
                    Text(badge.name.text(lang))
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(badge.rarity.text(lang)) · \(badge.locked ? CheinCopy(zh: "未点亮", en: "Not lit").text(lang) : (badge.earned?.text(lang) ?? ""))")
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(status.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinSpace.side)
                HStack(spacing: CheinSpace.side) {
                    CheinButton(CheinCopy(zh: "翻面", en: "Flip over").text(lang), kind: .secondary) { flip() }
                    CheinButton(CheinCopy(zh: "分享", en: "Share").text(lang)) { bus.share() }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private var status: CheinCopy {
        if phase == "loading" { return CheinCopy(zh: "正在准备 3D 徽章…", en: "Preparing 3D badge…") }
        if phase == "fallback" { return CheinCopy(zh: "静态预览", en: "Static preview") }
        return CheinCopy(zh: "拖动可以转动徽章", en: "Drag to rotate the badge")
    }

    private var spins: Bool {
        phase != "loading" && phase != "fallback" && !dragging && !held && !reduceMotion
    }

    private var liveSpin: Double {
        guard phase != "loading", phase != "fallback", !reduceMotion else { return 0 }
        return Date().timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 6) / 6 * 360
    }

    @ViewBuilder
    private var stage: some View {
        ZStack {
            if phase == "loading" {
                ProgressView()
                    .tint(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !spins)) { context in
                    let spin = spins ? context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 6) / 6 * 360 : 0
                    coin(displayed: angle + spin)
                }
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if !dragging {
                                if !held {
                                    angle += liveSpin
                                    held = true
                                }
                                dragStart = angle
                                dragging = true
                            }
                            angle = dragStart + value.translation.width * 0.8
                        }
                        .onEnded { _ in
                            dragStart = angle
                            dragging = false
                        }
                )
                .accessibilityLabel(Text(status.text(lang)))
            }
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 6 - CheinRadius.s)
    }

    private var backLabel: String {
        let name = badge.name.text(lang)
        guard let earned = badge.earned else { return name }
        return "\(name)\n\(earned.text(lang))"
    }

    private func coin(displayed: Double) -> some View {
        let front = !isBack(displayed)
        return ZStack {
            coinFace(badge.glyph, large: true)
                .opacity(front ? 1 : 0)
            coinFace(backLabel, large: false)
                .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                .opacity(front ? 0 : 1)
        }
        .rotation3DEffect(.degrees(displayed), axis: (x: 0, y: 1, z: 0))
    }

    private func coinFace(_ text: String, large: Bool) -> some View {
        Circle()
            .fill(CheinColor.warning)
            .overlay {
                Text(text)
                    .font(large ? .chein(.largeTitle, weight: .bold) : .chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(CheinSpace.side)
            }
            .frame(width: CheinSpace.rowHeight * 3 + CheinSpace.titleToContent, height: CheinSpace.rowHeight * 3 + CheinSpace.titleToContent)
    }

    private func isBack(_ degrees: Double) -> Bool {
        let turns = abs(degrees.truncatingRemainder(dividingBy: 360))
        return turns > 90 && turns < 270
    }

    private func flip() {
        guard phase != "loading" else { return }
        if !held {
            angle += liveSpin
            held = true
        }
        withAnimation(CheinMotion.pop) {
            angle += 180
            dragStart = angle
        }
    }
}
