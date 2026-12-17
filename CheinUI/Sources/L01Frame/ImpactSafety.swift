import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - Shared helpers for impact-*, safety-share, privacy-nearby and widgets-gallery

/// Prototype timings from `proto/pages/impact/*.js` that CheinMotion does not tokenise.
enum L01ImpactTime {
    /// `impact-month` hero count-up (ease-out cubic).
    static let countUp: TimeInterval = 0.9
    /// Per-bar delay of the daily spark (`animation-delay: i * 25ms`).
    static let barStagger: Double = 0.025
    /// Per-decade delay of the 老城记忆 histogram (`i * 40ms`).
    static let histStagger: Double = 0.04
    /// 老城记忆 points at the newest find after this delay on first open.
    static let firstFind: TimeInterval = 0.7
    /// 开始共享 shows a busy spinner this long before sharing starts.
    static let startShare: TimeInterval = 0.7
    /// Frame step for the count-up.
    static let frame: TimeInterval = 1.0 / 60.0
}

/// iOS segmented control from `proto.css .seg`: surface track, white thumb that slides with a spring.
/// English labels wrap instead of clipping.
struct L01ImpactSegmented: View {
    let titles: [CheinCopy]
    @Binding var index: Int
    var haptic: CheinHaptic = .selection
    var onPick: ((Int) -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Namespace private var thumb
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { i in
                Button {
                    guard index != i else { return }
                    taps += 1
                    withAnimation(reduce ? nil : CheinMotion.push) { index = i }
                    onPick?(i)
                } label: {
                    Text(titles[i].text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(index == i ? CheinColor.primaryText : CheinColor.textSecondary)
                        .padding(.horizontal, CheinRadius.xs / 2)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum - CheinRadius.xs / 2)
                        .background {
                            if index == i {
                                Capsule()
                                    .fill(CheinColor.primaryFill)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                        .padding(.vertical, CheinRadius.xs / 4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01ImpactFadePress())
                .accessibilityAddTraits(index == i ? .isSelected : [])
            }
        }
        .padding(.horizontal, CheinRadius.xs / 4)
        .background(CheinColor.surface, in: Capsule())
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// `.seg button:active{opacity:.62}` and similar fade-on-press controls.
struct L01ImpactFadePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.62 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Spring press used by `.imp-card`, `.imp-pill`, `.btn` (`transform .2s var(--spring)`).
struct L01ImpactSpringPress: ButtonStyle {
    var scale: CGFloat = 0.95
    @Environment(\.accessibilityReduceMotion) private var reduce

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduce || !configuration.isPressed ? 1 : scale)
            .animation(reduce ? nil : (configuration.isPressed ? CheinMotion.press : CheinMotion.pop), value: configuration.isPressed)
    }
}

/// Row highlight on touch-down (`.imp-shop:active`, `.cell:active`).
struct L01ImpactRowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(CheinColor.textPrimary.opacity(configuration.isPressed ? 0.06 : 0))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Wrapping row of chips/pills (`flex-wrap: wrap`).
struct L01ImpactFlow: Layout {
    var spacing: CGFloat = CheinRadius.xs

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: maxWidth.isFinite ? maxWidth : nil, height: nil))
            let width = min(size.width, maxWidth)
            if x > 0, x + width > maxWidth {
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: maxWidth.isFinite ? maxWidth : widest, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            let width = min(size.width, bounds.width)
            if x > bounds.minX, x + width > bounds.maxX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: width, height: size.height))
            x += width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// The prototype's dark city tile (`assets/gameplay/map-9914601-dark.jpg`) behind 老城记忆, the fuzz tiles and the share card.
/// `zoom` / `focus` reproduce CSS `background-size: N%` and `background-position: x% y%`; `lift` brightens it.
struct L01ImpactMapArt: View {
    var lift: Double = 1
    var zoom: CGFloat = 1
    var focus: UnitPoint = .center

    var body: some View {
        GeometryReader { geo in
            let w: CGFloat = geo.size.width
            let h: CGFloat = geo.size.height
            let bw: CGFloat = w * zoom
            let bh: CGFloat = h * zoom
            let dx: CGFloat = (w - bw) * focus.x
            let dy: CGFloat = (h - bh) * focus.y
            CheinPicture(L01Pictures.darkMap)
                .frame(width: bw, height: bh)
                .offset(x: dx, y: dy)
                .frame(width: w, height: h, alignment: .topLeading)
                .brightness(min(0.35, max(0, (lift - 1) * 0.15)))
                .clipped()
        }
        .background(CheinColor.surface)
        .accessibilityHidden(true)
    }
}

/// White / secondary / danger pill with an optional leading symbol and a busy spinner (`.btn`, `.imp-pill`).
struct L01ImpactPill: View {
    enum Kind { case primary, secondary, danger, quiet }

    let title: CheinCopy
    var symbol: String? = nil
    var kind: Kind = .primary
    var tall = true
    var busy = false
    var enabled = true
    var reason: CheinCopy? = nil
    var haptic: CheinHaptic? = .medium
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    private var fill: Color {
        switch kind {
        case .primary: CheinColor.primaryFill
        case .secondary: CheinColor.textPrimary.opacity(0.08)
        case .danger: CheinColor.destructive.opacity(0.16)
        case .quiet: CheinColor.textPrimary.opacity(0.1)
        }
    }

    private var ink: Color {
        switch kind {
        case .primary: CheinColor.primaryText
        case .danger: CheinColor.destructive
        default: CheinColor.textPrimary
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            Button {
                taps += 1
                action()
            } label: {
                HStack(spacing: CheinRadius.xs) {
                    if busy {
                        ProgressView().tint(ink)
                    } else {
                        if let symbol {
                            Image(systemName: symbol)
                                .font(.chein(tall ? .body : .subhead, weight: .semibold))
                        }
                        Text(title.text(lang))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .font(.chein(tall ? .body : .subhead, weight: .semibold))
                .foregroundStyle(ink)
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
                .frame(maxWidth: tall ? .infinity : nil, minHeight: tall ? CheinSpace.cta : CheinHit.minimum)
                .background(fill, in: Capsule())
                .overlay {
                    if kind == .secondary {
                        Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
                    }
                }
                .contentShape(Capsule())
            }
            .buttonStyle(L01ImpactSpringPress(scale: 0.96))
            .disabled(!enabled || busy)
            .opacity(enabled ? 1 : 0.4)
            .cheinHaptic(haptic ?? .selection, trigger: haptic == nil ? 0 : taps)
            if !enabled, let reason {
                L01Text(reason)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
    }
}

/// `.group` (Revolut rhythm): surface, 22 radius, 6pt inner padding, 16 side margin.
struct L01ImpactGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .padding(.vertical, CheinRadius.xs / 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }
}

/// `.group-title` (15 semibold, ink2, 30 above / 12 below).
struct L01ImpactGroupTitle: View {
    let title: CheinCopy

    var body: some View {
        L01Text(title)
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textSecondary)
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.s)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// `.imp-note` / `.group-foot` explanatory box.
struct L01ImpactNote: View {
    let text: CheinCopy
    var boxed = true

    var body: some View {
        L01Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textTertiary)
            .padding(.horizontal, boxed ? CheinRadius.s + CheinRadius.xs / 4 : CheinSpace.side + CheinRadius.xs / 2)
            .padding(.vertical, boxed ? CheinRadius.s : 0)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.textPrimary.opacity(boxed ? 0.04 : 0), in: CheinRadius.continuous(CheinRadius.s))
            .padding(.horizontal, boxed ? CheinSpace.side : 0)
    }
}

/// `ui.cell`: 40pt round icon well, title, sub, chevron / value, pressed highlight.
struct L01SafetyCell: View {
    enum Accessory { case chevron, none, value(CheinCopy) }

    var symbol: String? = nil
    let title: CheinCopy
    var subtitle: CheinCopy? = nil
    var accessory: Accessory = .chevron
    var destructive = false
    var action: (() -> Void)? = nil
    @State private var taps = 0

    var body: some View {
        if let action {
            Button {
                taps += 1
                action()
            } label: { row }
                .buttonStyle(L01ImpactRowPress())
                .cheinHaptic(.selection, trigger: taps)
        } else {
            row
        }
    }

    private var row: some View {
        HStack(spacing: CheinSpace.side) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(destructive ? CheinColor.destructive : CheinColor.textPrimary)
                    .frame(width: CheinSpace.hit - CheinRadius.xs / 2, height: CheinSpace.hit - CheinRadius.xs / 2)
                    .background(CheinColor.textPrimary.opacity(0.08), in: Circle())
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L01Text(title)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(destructive ? CheinColor.destructive : CheinColor.textPrimary)
                if let subtitle {
                    L01Text(subtitle)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            Spacer(minLength: CheinRadius.xs)
            switch accessory {
            case .chevron:
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            case .value(let value):
                HStack(spacing: CheinRadius.xs) {
                    L01Text(value)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textTertiary)
                        .multilineTextAlignment(.trailing)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            case .none:
                EmptyView()
            }
        }
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// `.cell` with a native switch (`.toggle`), or the 「始终包含」 lock when the item cannot be turned off.
struct L01SafetyToggleRow: View {
    var symbol: String? = nil
    let title: CheinCopy
    var subtitle: CheinCopy? = nil
    var locked = false
    @Binding var isOn: Bool
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: CheinSpace.side) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.hit - CheinRadius.xs / 2, height: CheinSpace.hit - CheinRadius.xs / 2)
                    .background(CheinColor.textPrimary.opacity(0.1), in: Circle())
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L01Text(title)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                if let subtitle {
                    L01Text(subtitle)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            Spacer(minLength: CheinRadius.xs)
            if locked {
                HStack(spacing: CheinRadius.xs / 2) {
                    Image(systemName: "lock.fill")
                    L01Text(CheinCopy(zh: "始终包含", en: "Always on"))
                }
                .font(.chein(.caption, weight: .medium))
                .foregroundStyle(CheinColor.textTertiary)
            } else {
                Toggle(title.text(lang), isOn: $isOn)
                    .labelsHidden()
                    .tint(CheinColor.success)
                    .accessibilityLabel(Text(title.text(lang)))
            }
        }
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}

struct L01ImpactDivider: View {
    var inset: CGFloat = CheinSpace.side

    var body: some View {
        Rectangle()
            .fill(CheinColor.textPrimary.opacity(0.08))
            .frame(height: 0.5)
            .padding(.leading, inset)
    }
}

// MARK: - impact-month

struct ImpactMonthPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @StateObject private var deck = L01Deck()
    @State private var shownWhole = 0
    @ScaledMetric(relativeTo: .largeTitle) private var distanceWhole: CGFloat = 104
    @ScaledMetric(relativeTo: .largeTitle) private var distanceFraction: CGFloat = 56
    @State private var grown = false
    /// Live monthly recap (L01FrameData); nil while no provider is registered (previews, CheinHost, tests).
    @State private var live: CheinLoad<L01LiveMonth>? = nil
    @State private var liveSignedIn = true
    @State private var reloads = 0

    private func load() async {
        guard let provider = L01Live.provider else {
            live = nil
            return
        }
        liveSignedIn = provider.l01IsSignedIn
        guard liveSignedIn else {
            live = .empty
            return
        }
        if live == nil { live = .loading }
        let result = await provider.l01Month()
        guard !Task.isCancelled else { return }
        live = result
    }

    private var dateLine: CheinCopy {
        if case .loaded(let value)? = live {
            return CheinCopy(zh: "\(value.year) 年 \(value.month) 月", en: "\(L01ImpactMonthLiveBody.monthName(value.month)) \(value.year)")
        }
        return CheinCopy(zh: "2026 年 12 月 · 上海", en: "December 2026 · Shanghai")
    }

    /// Live body: signed-out, loading, failed, empty (the prototype's empty body) or the recap.
    @ViewBuilder
    private func liveBody(_ value: CheinLoad<L01LiveMonth>) -> some View {
        if !liveSignedIn {
            L01ClubsStateBox(
                symbol: "person",
                title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                detail: CheinCopy(zh: "登录后查看你这个月走过的路线", en: "Sign in to see the routes you walked this month"),
                actionTitle: CheinCopy(zh: "登录", en: "Sign in")
            ) { session.open("login") }
            .padding(.top, CheinSpace.sectionTop)
        } else {
            switch value {
            case .loading:
                L01ClubsSkeleton(kind: .cards)
                    .padding(.top, CheinSpace.titleToContent)
            case .empty:
                emptyBody
            case .failed(let message):
                let copy = L01Live.failedCopy(message)
                L01ClubsStateBox(
                    symbol: "wifi.exclamationmark",
                    title: CheinCopy(zh: "本月足迹加载失败", en: "Couldn't load this month"),
                    detail: CheinCopy(zh: copy.zh, en: copy.en),
                    actionTitle: CheinCopy(zh: "重试", en: "Retry")
                ) { reloads += 1 }
                .padding(.top, CheinSpace.sectionTop)
            case .loaded(let month):
                if month.isEmpty { emptyBody } else { L01ImpactMonthLiveBody(month: month) }
            }
        }
    }

    private var month: L01Fixtures.Month { state == "first-month" ? L01Fixtures.monthFirst : L01Fixtures.monthNormal }
    private var mine: [L01Fixtures.Building] { state == "first-month" ? Array(L01Fixtures.buildings.prefix(2)) : L01Fixtures.buildings }
    private var whole: Int { Int(month.km) }
    private var decimal: Int { Int(((month.km - Double(Int(month.km))) * 10).rounded()) }

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    CheinBackButton { session.back() }
                    Spacer(minLength: CheinSpace.side)
                    // The share card draws prototype numbers only, so a live page leaves it out.
                    if live == nil {
                        L01IconButton(system: "square.and.arrow.up", label: CheinCopy(zh: "分享本月足迹卡", en: "Share this month's card")) {
                            openCard()
                        }
                        .background(CheinColor.textPrimary.opacity(0.06), in: Circle())
                        .overlay(Circle().strokeBorder(CheinColor.textPrimary.opacity(0.12), lineWidth: 0.5))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                L01Text(CheinCopy(zh: "本月足迹", en: "This month"))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityAddTraits(.isHeader)
                L01Text(dateLine)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.titleToContent - 6) // prototype: date line sits well under the large title
                if let live {
                    liveBody(live)
                } else if state == "loading" {
                    // State gap (create area): the month is the player's own data; it loads, can fail, needs sign-in.
                    L01ClubsSkeleton(kind: .cards)
                        .padding(.top, CheinSpace.titleToContent)
                } else if state == "error" {
                    L01ClubsStateBox(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                        detail: CheinCopy(zh: "本月足迹没有加载出来，检查网络后重试", en: "This month didn't load. Check your connection and try again."),
                        actionTitle: CheinCopy(zh: "重试", en: "Retry")
                    ) { session.setState("impact-month", "normal") }
                } else if state == "signed-out" {
                    L01ClubsStateBox(
                        symbol: "person",
                        title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                        detail: CheinCopy(zh: "登录后查看你这个月走过的路、光顾的小店", en: "Sign in to see the walks and shops of your month"),
                        actionTitle: CheinCopy(zh: "登录", en: "Sign in")
                    ) { session.open("login") }
                } else if state == "empty" {
                    emptyBody
                } else {
                    filledBody
                }
            }
        }
        .background(alignment: .top) { L01DAmbient(path: L01Pictures.dMonthBackdrop) }
        .accessibilityHidden(!deck.cards.isEmpty)
        .overlay { L01DeckHost(deck: deck) }
        .task(id: reloads) { await load() }
        .task(id: state) { await countUp() }
        .onAppear {
            grown = false
            Task { @MainActor in grown = true }
        }
    }

    private func openCard() {
        deck.present(ImpactCardSheet(monthState: state))
    }

    // MARK: empty

    private var emptyBody: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: "point.topleft.down.curvedto.point.bottomright.up")
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinSpace.cta + CheinSpace.side, height: CheinSpace.cta + CheinSpace.side)
                .background(CheinColor.textPrimary.opacity(0.06), in: Circle())
            L01Text(CheinCopy(zh: "这个月还没有出门", en: "No walks yet this month"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
            L01Text(CheinCopy(zh: "走一段路，这里会记下你光顾的小店、发现的老建筑和一起走过的人。", en: "Go for a walk, and this page will remember the shops you visited, the old buildings you found and the people you walked with."))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
            L01Button(title: CheinCopy(zh: "开始漫游", en: "Start roaming")) { session.open(CheinLink.to("roam")) }
                .padding(.top, CheinRadius.xs)
            centeredLink(CheinCopy(zh: "看看大家的老城记忆地图", en: "Explore everyone's Old City Memory map"), page: "impact-memory")
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side * 2)
        .padding(.top, CheinSpace.sectionTop + CheinRadius.xs + CheinSpace.sectionTop)
    }

    // MARK: filled

    private var filledBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            hero.padding(.top, CheinSpace.titleToContent)
            spark.padding(.top, 20)
            metrics.padding(.top, 22)
            if state == "first-month" {
                firstMonthCard.padding(.top, CheinSpace.side)
            }
            shops
            heritage
            club
            L01ImpactFlow(spacing: CheinRadius.xs) {
                L01ImpactPill(title: CheinCopy(zh: "分享本月足迹卡", en: "Share this month's card"), symbol: "square.and.arrow.up", kind: .primary, tall: false, haptic: .light) { openCard() }
                L01ImpactPill(title: CheinCopy(zh: "本月路线", en: "This month's routes"), symbol: "point.topleft.down.curvedto.point.bottomright.up", kind: .quiet, tall: false, haptic: .selection) {
                    session.open(CheinLink.to("roam-history"))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            centeredLink(CheinCopy(zh: "查看完整月度数据", en: "See the full monthly numbers"), page: "tools-monthly-recap")
                .padding(.top, CheinSpace.side)
                .padding(.horizontal, CheinSpace.side)
        }
    }

    private func centeredLink(_ title: CheinCopy, page: String) -> some View {
        Button { session.open(CheinLink.to(page)) } label: {
            HStack(spacing: CheinRadius.xs / 2) {
                L01Text(title).multilineTextAlignment(.center)
                Image(systemName: "chevron.right").font(.chein(.caption, weight: .semibold))
            }
            .font(.chein(.footnote, weight: .medium))
            .foregroundStyle(CheinColor.textTertiary)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L01ImpactFadePress())
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
            L01Text(CheinCopy(zh: "这个月你走了", en: "This month you walked"))
                .font(.chein(.title3))
                .fontDesign(.serif)
                .foregroundStyle(CheinColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(shownWhole)")
                    .font(.system(size: distanceWhole, weight: .heavy))
                    .tracking(-5)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(shownWhole)))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(".\(decimal)")
                    .font(.system(size: distanceFraction, weight: .heavy))
                    .tracking(-2)
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textSecondary)
                Text("km")
                    .font(.chein(.largeTitle, weight: .bold))
                    .tracking(-1)
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.vertical, -min(11, distanceWhole * 0.1))
            heroShops
                .font(.chein(.title2))
                .fontDesign(.serif)
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(
            zh: "这个月你走了 \(month.km) 公里，光顾了 \(month.shops) 家独立小店",
            en: "This month you walked \(month.km) km and supported \(month.shops) independent shops"
        ).text(lang)))
    }

    private var heroShops: Text {
        let count = Text(" \(month.shops) ").font(.chein(.largeTitle, weight: .heavy)).fontDesign(.default).foregroundStyle(CheinColor.textPrimary)
        if lang == .en {
            return Text("and supported") + count + Text("independent \(month.shops == 1 ? "shop" : "shops")")
        }
        return Text("光顾了") + count + Text("家独立小店")
    }

    private var spark: some View {
        let maxValue = max(month.daily.max() ?? 1, 1)
        let height = CheinSpace.hit + CheinRadius.xs / 4
        return VStack(spacing: CheinRadius.xs / 2) {
            HStack(alignment: .bottom, spacing: CheinRadius.xs / 2.6) {
                ForEach(0..<31, id: \.self) { day in
                    sparkBar(day, maxValue: maxValue, height: height)
                }
            }
            .frame(height: height, alignment: .bottom)
            .accessibilityHidden(true)
            HStack {
                L01Text(CheinCopy(zh: "12月1日", en: "Dec 1"))
                Spacer()
                L01Text(CheinCopy(zh: "今天", en: "Today"))
                Spacer()
                L01Text(CheinCopy(zh: "12月31日", en: "Dec 31"))
            }
            .font(.chein(.caption, weight: .medium))
            .foregroundStyle(CheinColor.textTertiary)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private func sparkBar(_ day: Int, maxValue: Double, height: CGFloat) -> some View {
        if day >= month.daily.count {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Rectangle()
                    .stroke(CheinColor.textPrimary.opacity(0.18), style: StrokeStyle(lineWidth: 2, dash: [1, 2]))
                    .frame(height: 1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let value = month.daily[day]
            let share = value > 0 ? max(0.08, value / maxValue) : 0.06
            UnevenRoundedRectangle(cornerRadii: .init(topLeading: 3, bottomLeading: 3, bottomTrailing: 3, topTrailing: 3), style: .continuous)
                .fill(CheinColor.textPrimary.opacity(value > 0 ? 0.88 : 0.16))
                .frame(maxWidth: .infinity)
                .frame(height: max(3, height * CGFloat(share)))
                .scaleEffect(x: 1, y: grown || reduce ? 1 : 0.001, anchor: .bottom)
                .animation(reduce ? nil : CheinMotion.push.delay(Double(day) * L01ImpactTime.barStagger), value: grown)
        }
    }

    private var metrics: some View {
        HStack(spacing: CheinRadius.xs) {
            metric("\(month.years)", CheinCopy(zh: "建筑年份", en: "Building years"))
            metric("\(month.club)", CheinCopy(zh: "俱乐部同行", en: "Club walks"))
            metric("\(month.lit)", CheinCopy(zh: "新点亮街区", en: "New blocks lit"))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func metric(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
            Text(value)
                .font(.chein(.title1, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(label)
                .font(.chein(.caption, weight: .medium))
                .foregroundStyle(CheinColor.textTertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, CheinRadius.s)
        .padding(.top, 18)
        .padding(.bottom, CheinSpace.side)
        .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.m))
        .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(CheinColor.textPrimary.opacity(0.08), lineWidth: 0.5))
    }

    private var firstMonthCard: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            L01Text(CheinCopy(zh: "你在城瘾的第一个月", en: "Your first month on Chein"))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(CheinCopy(zh: "数字还小，但每一步都算数。多走几次，这一页会越来越满。", en: "The numbers are small, but every step counts. Walk a few more times and this page will fill up."))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(
            LinearGradient(colors: [CheinColor.warning.opacity(0.16), CheinColor.warning.opacity(0.04)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: CheinRadius.continuous(CheinRadius.card)
        )
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.warning.opacity(0.25), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
    }

    // MARK: shops

    private var shops: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01SectionHead(title: CheinCopy(zh: "你光顾的独立小店", en: "Independent shops you visited"))
            L01Text(CheinCopy(zh: "每一站都是店主自己开的小店。你走进去，城市就多了一点生意。", en: "Every stop was a shop run by its owner. When you walk in, the city gets a little more business."))
                .font(.chein(.subhead))
                .fontDesign(.serif)
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs / 2)
                .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
            L01ImpactGroup {
                ForEach(Array(month.list.enumerated()), id: \.element.id) { index, shop in
                    shopRow(shop, index: index)
                }
            }
            L01ImpactNote(text: CheinCopy(zh: "「独立小店」指非连锁、由店主自己经营的门店：入驻时由商家申报，城瘾到店核实后才会标注。", en: "\"Independent\" means a non-chain shop run by its owner. Shops declare it when they join, and Chein only shows the label after checking in person."))
                .padding(.top, CheinRadius.xs)
        }
    }

    private func shopRow(_ shop: L01Fixtures.Shop, index: Int) -> some View {
        Button { session.open(CheinLink.to(shop.page), params: L01Pictures.dShopParams(shop.id)) } label: {
            HStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
                shopThumb(index)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L01Text(shop.name)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(shop.whereText)
                        .font(.chein(.caption, weight: .medium))
                        .foregroundStyle(CheinColor.textTertiary)
                    L01Text(shop.did)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.top, CheinRadius.xs / 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: CheinRadius.xs / 2) {
                    L01Text(shop.when)
                    if shop.visits > 1 {
                        L01Text(CheinCopy(zh: "去了 \(shop.visits) 次", en: "\(shop.visits) visits"))
                    }
                    Image(systemName: "chevron.right")
                        .font(.chein(.caption, weight: .semibold))
                        .opacity(0.45)
                }
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.trailing)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.xs + CheinRadius.xs / 4)
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L01ImpactRowPress())
        .accessibilityLabel(Text(shop.name.text(lang)))
    }

    /// `.imp-shop img`: each shop's own photo from impact.js `SHOPS[].img`.
    private func shopThumb(_ index: Int) -> some View {
        let side: CGFloat = CheinSpace.rowHeight + CheinRadius.xs + CheinRadius.xs / 4
        return CheinPicture(L01Pictures.dShop(index))
            .frame(width: side, height: side)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .accessibilityHidden(true)
    }

    // MARK: heritage

    private var heritage: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01SectionHead(title: CheinCopy(zh: "老城记忆", en: "Old City Memory"))
                .padding(.bottom, CheinRadius.s)
            Button { session.open(CheinLink.to("impact-memory")) } label: {
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        heritageQuote
                            .font(.chein(.title3))
                            .fontDesign(.serif)
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.top, CheinSpace.side + CheinRadius.xs / 4)
                            .padding(.bottom, CheinSpace.side)
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                        miniMap
                            .frame(width: CheinSpace.rowHeight * 2 - CheinRadius.xs / 2)
                            .frame(maxHeight: .infinity)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    timeline
                        .frame(height: CheinSpace.rowHeight - CheinRadius.xs / 2)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
                }
                .background(CheinColor.textPrimary.opacity(0.06))
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
                .contentShape(CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L01ImpactSpringPress(scale: 0.985))
            .padding(.horizontal, CheinSpace.side)
            .accessibilityLabel(Text(CheinCopy(zh: "打开老城记忆地图", en: "Open the Old City Memory map").text(lang)))
        }
    }

    private var heritageQuote: Text {
        let count = Text(" \(month.years) ").font(.chein(.title2, weight: .heavy)).fontDesign(.default)
        if lang == .en {
            return Text("You uncovered") + count + Text("building years, now part of the ") + Text("Old City Memory").fontDesign(.default).bold() + Text(" map")
        }
        return Text("你发现了") + count + Text("个建筑年份，已收入") + Text("「老城记忆」") + Text("地图")
    }

    private var miniMap: some View {
        GeometryReader { geo in
            ZStack {
                L01ImpactMapArt(zoom: 3, focus: UnitPoint(x: 0.58, y: 0.3))
                ForEach(mine) { building in
                    Circle()
                        .fill(CheinColor.warning)
                        .frame(width: CheinRadius.xs - 1, height: CheinRadius.xs - 1)
                        .background(Circle().fill(CheinColor.warning.opacity(0.22)).padding(-3))
                        .position(
                            x: geo.size.width * CGFloat(min(0.92, max(0.08, (building.x - 0.4) * 3))),
                            y: geo.size.height * CGFloat(min(0.92, max(0.08, (building.y - 0.1) * 1.6)))
                        )
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var timeline: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                Rectangle()
                    .fill(CheinColor.textPrimary.opacity(0.18))
                    .frame(width: geo.size.width, height: 1)
                    .position(x: geo.size.width / 2, y: CheinSpace.titleToContent + 2)
                ForEach(mine) { building in
                    Circle()
                        .fill(building.confirmed ? CheinColor.warning : CheinColor.surface)
                        .overlay(Circle().strokeBorder(CheinColor.warning, lineWidth: building.confirmed ? 0 : 1.5))
                        .frame(width: CheinRadius.xs + 1, height: CheinRadius.xs + 1)
                        .background(Circle().fill(CheinColor.surface).padding(-2))
                        .position(x: geo.size.width * yearPosition(building.year), y: CheinSpace.titleToContent + 2)
                }
                ForEach([1870, 1900, 1930], id: \.self) { year in
                    Text(verbatim: "\(year)")
                        .font(.chein(.caption, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textTertiary)
                        .position(x: geo.size.width * yearPosition(year), y: CheinSpace.sectionTop + CheinRadius.s + 2)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func yearPosition(_ year: Int) -> CGFloat {
        min(1, max(0, CGFloat(year - 1860) / CGFloat(1950 - 1860)))
    }

    // MARK: club

    private var club: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01SectionHead(title: CheinCopy(zh: "和俱乐部一起走", en: "Walking with your club"))
                .padding(.bottom, CheinRadius.s)
            if month.club == 0 {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
                        Image(systemName: "person.2.fill")
                            .font(.chein(.title2))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinSpace.rowHeight - 2, height: CheinSpace.rowHeight - 2)
                            .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.m))
                        L01Text(CheinCopy(zh: "夜里结伴走更安心，也更好玩。找一个附近的俱乐部，下次一起出发。", en: "Walking together at night is safer, and more fun. Find a club nearby and head out with them next time."))
                            .font(.chein(.subhead))
                            .fontDesign(.serif)
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    .padding(CheinSpace.side)
                    L01ImpactPill(title: CheinCopy(zh: "找俱乐部", en: "Find a club"), kind: .quiet, tall: false, haptic: .selection) {
                        session.open(CheinLink.to("clubs"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.side)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.card))
                .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
                .padding(.horizontal, CheinSpace.side)
            } else {
                Button { session.open(CheinLink.to("club-detail"), params: ["id": "c1"]) } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
                            // `.imp-club img.c`: the club's own cover (data.clubs[0].img)
                            CheinPicture(L01Pictures.club("c1"))
                            .frame(width: CheinSpace.rowHeight - 2, height: CheinSpace.rowHeight - 2)
                            .clipShape(CheinRadius.continuous(CheinRadius.m))
                            clubQuote
                                .font(.chein(.body))
                                .fontDesign(.serif)
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(CheinSpace.side)
                        L01ImpactFlow(spacing: CheinRadius.xs) {
                            walkChip(CheinCopy(zh: "12月3日 · 外滩源", en: "Dec 3 · Rockbund"))
                            walkChip(CheinCopy(zh: "12月6日 · 苏州河", en: "Dec 6 · Suzhou Creek"))
                            walkChip(CheinCopy(zh: "12月10日 · 北外滩", en: "Dec 10 · North Bund"))
                            faces
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinSpace.side)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.card))
                    .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
                    .contentShape(CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(L01ImpactSpringPress(scale: 0.985))
                .padding(.horizontal, CheinSpace.side)
                .accessibilityLabel(Text(CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club").text(lang)))
            }
        }
    }

    private var clubQuote: Text {
        let count = Text(" \(month.club) ").font(.chein(.title2, weight: .heavy)).fontDesign(.default)
        if lang == .en {
            return Text("You walked with Bund Night Walk Club") + count + Text("times")
        }
        return Text("你和外滩夜行俱乐部一起走了") + count + Text("次")
    }

    private func walkChip(_ title: CheinCopy) -> some View {
        L01Text(title)
            .font(.chein(.caption, weight: .medium))
            .foregroundStyle(CheinColor.textSecondary)
            .padding(.horizontal, CheinRadius.s - 2)
            .padding(.vertical, CheinRadius.xs - 2)
            .background(CheinColor.textPrimary.opacity(0.08), in: Capsule())
    }

    private var faces: some View {
        L01DFaces(paths: L01Pictures.dWalkers)
            .padding(.leading, CheinRadius.xs)
    }

    private func countUp() async {
        let target = whole
        guard state != "empty", target > 0 else {
            shownWhole = target
            return
        }
        if reduce {
            shownWhole = target
            return
        }
        shownWhole = 0
        let start = Date()
        while !Task.isCancelled {
            let p = min(1, Date().timeIntervalSince(start) / L01ImpactTime.countUp)
            let eased = 1 - pow(1 - p, 3)
            let next = Int((Double(target) * eased).rounded())
            if next != shownWhole {
                withAnimation(CheinMotion.press) { shownWhole = next }
            }
            if p >= 1 { break }
            try? await Task.sleep(nanoseconds: UInt64(L01ImpactTime.frame * 1_000_000_000))
        }
    }
}

/// The enclosing vertical ScrollView supplies width only. Keep the 4:5 artwork
/// at that width, growing vertically when Dynamic Type needs more room.
private struct L01ImpactCardLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? content.sizeThatFits(.unspecified).width
        let natural = content.sizeThatFits(ProposedViewSize(width: width, height: nil))
        return CGSize(width: width, height: max(width * 5 / 4, natural.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}

/// `impact-card` sheet: the 4:5 share card, four share targets and the privacy line.
struct ImpactCardSheet: View {
    var monthState: String? = nil
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @ScaledMetric(relativeTo: .largeTitle) private var distanceSize: CGFloat = 78
    @State private var shown = false
    @State private var taps = 0

    private var month: L01Fixtures.Month {
        (monthState ?? session.state(for: "impact-month")) == "first-month" ? L01Fixtures.monthFirst : L01Fixtures.monthNormal
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "本月足迹卡", en: "This month's card"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, CheinHit.minimum)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            card
                .scaleEffect(shown || reduce ? 1 : 0.94)
                .opacity(shown || reduce ? 1 : 0)
                .animation(reduce ? nil : CheinMotion.pop, value: shown)
            targets
            L01Text(CheinCopy(zh: "卡片不显示具体路线、家附近的位置和时间，只显示本月总数。", en: "The card shows only this month's totals — no exact routes, nothing near your home, no times."))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinRadius.xs)
        }
        .onAppear { shown = true }
        .cheinHaptic(.light, trigger: taps)
    }

    private var cardContent: some View {
        ZStack(alignment: .topLeading) {
            L01ImpactMapArt().opacity(0.55)
            LinearGradient(
                colors: [CheinColor.ground.opacity(0.1), CheinColor.ground.opacity(0.92)],
                startPoint: .top,
                endPoint: UnitPoint(x: 0.5, y: 0.7)
            )
            GeometryReader { geo in
                L01ImpactRoute()
                    .stroke(CheinColor.warning, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.1, 6]))
                    .frame(width: geo.size.width, height: geo.size.height * 0.62)
            }
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(verbatim: "CHEIN · 城瘾")
                    Spacer()
                    Text(verbatim: lang == .en ? "DEC 2026" : "2026.12")
                }
                .font(.chein(.caption, weight: .semibold))
                .tracking(1)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(CheinColor.textPrimary.opacity(0.75))
                Spacer(minLength: CheinSpace.side)
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs / 2) {
                    Text(String(format: "%.1f", month.km))
                        .font(.system(size: distanceSize, weight: .heavy))
                        .tracking(-4)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                    Text(verbatim: "km")
                        .font(.chein(.title2, weight: .bold))
                        .fixedSize()
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.75))
                }
                .foregroundStyle(CheinColor.textPrimary)
                cardShops
                    .font(.chein(.body))
                    .fontDesign(.serif)
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, CheinRadius.xs)
                Rectangle()
                    .fill(CheinColor.textPrimary.opacity(0.2))
                    .frame(height: 0.5)
                    .padding(.top, CheinRadius.s + 2)
                L01ImpactFlow(spacing: CheinSpace.side + 2) {
                    cardStat("\(month.years)", CheinCopy(zh: "建筑年份", en: "building years"))
                    cardStat("\(month.club)", CheinCopy(zh: "俱乐部同行", en: "club walks"))
                    cardStat("\(month.lit)", CheinCopy(zh: "新街区", en: "new blocks"))
                }
                .padding(.top, CheinRadius.s)
            }
            .padding(CheinRadius.card)
        }
    }

    private var card: some View {
        L01ImpactCardLayout { cardContent }
        .background(CheinColor.ground)
        .clipShape(CheinRadius.continuous(CheinRadius.l))
        .shadow(color: CheinColor.ground.opacity(0.45), radius: CheinRadius.card, y: CheinSpace.side + CheinRadius.xs / 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(
            zh: "足迹卡：\(month.km) 公里，\(month.shops) 家独立小店，\(month.years) 个建筑年份",
            en: "Share card: \(month.km) km, \(month.shops) independent shops, \(month.years) building years"
        ).text(lang)))
    }

    private var cardShops: Text {
        let count = Text(" \(month.shops) ").font(.chein(.title3, weight: .heavy)).fontDesign(.default).foregroundStyle(CheinColor.warning)
        if lang == .en {
            return Text("and") + count + Text("independent shops along the way")
        }
        return Text("一路光顾了") + count + Text("家独立小店")
    }

    private func cardStat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(.chein(.title3, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(label)
                .font(.chein(.caption, weight: .medium))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.75))
        }
    }

    private var targets: some View {
        let items: [(CheinCopy, String)] = [
            (CheinCopy(zh: "微信好友", en: "WeChat friends"), "bubble.left.fill"),
            (CheinCopy(zh: "朋友圈", en: "Moments"), "sparkles"),
            (CheinCopy(zh: "小红书", en: "Xiaohongshu"), "heart.fill"),
            (CheinCopy(zh: "保存图片", en: "Save image"), "arrow.down")
        ]
        return HStack(alignment: .top, spacing: CheinRadius.xs) {
            ForEach(items.indices, id: \.self) { i in
                Button {
                    taps += 1
                    session.toast(CheinCopy(zh: "已准备：\(items[i].0.zh)", en: "Ready: \(items[i].0.en)"))
                } label: {
                    VStack(spacing: CheinRadius.xs - 2) {
                        Image(systemName: items[i].1)
                            .font(.chein(.title3, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinSpace.fieldHeight - 2, height: CheinSpace.fieldHeight - 2)
                            .background(CheinColor.textPrimary.opacity(0.1), in: Circle())
                        L01Text(items[i].0)
                            .font(.chein(.caption, weight: .medium))
                            .foregroundStyle(CheinColor.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L01ImpactSpringPress(scale: 0.92))
            }
        }
    }
}

/// The dotted route on the share card (`M18 78 C30 60 34 64 44 52 S60 40 58 28 S70 18 82 20`).
private struct L01ImpactRoute: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + rect.width * x / 100, y: rect.minY + rect.height * y / 100) }
        var path = Path()
        path.move(to: p(18, 78))
        path.addCurve(to: p(44, 52), control1: p(30, 60), control2: p(34, 64))
        path.addCurve(to: p(58, 28), control1: p(54, 40), control2: p(60, 40))
        path.addCurve(to: p(82, 20), control1: p(56, 16), control2: p(70, 18))
        return path
    }
}

// MARK: - impact-memory

struct ImpactMemoryPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @StateObject private var deck = L01Deck()
    @State private var grown = false
    @State private var showTicks = 0

    private let eras: [(Int, Int)] = [(0, 9999), (0, 1899), (1900, 1929), (1930, 9999)]
    private let decades = [1860, 1870, 1880, 1890, 1900, 1910, 1920, 1930, 1940, 1950, 1960, 1970]

    private var mine: [L01Fixtures.Building] { state == "mine-empty" ? [] : L01Fixtures.buildings }

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                L01PushedHeader(title: CheinCopy(zh: "老城记忆", en: "Old City Memory")) {
                    L01IconButton(system: "info.circle", label: CheinCopy(zh: "贡献怎么被使用", en: "How contributions are used")) {
                        session.toast(CheinCopy(zh: "向下滑动查看说明", en: "Scroll down for the explanation"))
                    }
                }
                L01Text(CheinCopy(zh: "玩家在门牌、奠基石和铭牌上读到的年份，一点点拼出这座城的年轮。", en: "Year by year, from door plates, foundation stones and plaques, players are piecing together the age rings of the city."))
                    .font(.chein(.subhead))
                    .fontDesign(.serif)
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.titleToContent - 2) // prototype: intro a section gap under the large title
                    .padding(.bottom, CheinRadius.s + 4)
                if state == "loading" {
                    // State gap (create area): the community map is fetched; a first open waits, a dropped network fails.
                    L01ClubsSkeleton(kind: .cards)
                } else if state == "error" {
                    L01ClubsStateBox(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                        detail: CheinCopy(zh: "老城记忆地图没有加载出来，检查网络后重试", en: "The Old City Memory map didn't load. Check your connection and try again."),
                        actionTitle: CheinCopy(zh: "重试", en: "Retry")
                    ) { session.setState("impact-memory", "normal") }
                } else {
                    memoryBody
                }
            }
        }
        .background(alignment: .top) { L01DAmbient(path: L01Pictures.darkMap) }
        .overlay { L01DeckHost(deck: deck) }
        .cheinHaptic(.light, trigger: showTicks)
        .task(id: state) { await pointAtNewest() }
        .onAppear {
            grown = false
            Task { @MainActor in grown = true }
        }
    }

    @ViewBuilder
    private var memoryBody: some View {
                map
                legend.padding(.top, CheinRadius.s)
                L01ImpactSegmented(
                    titles: [
                        CheinCopy(zh: "全部", en: "All"),
                        CheinCopy(zh: "1900 前", en: "Before 1900"),
                        CheinCopy(zh: "1900–1929", en: "1900–1929"),
                        CheinCopy(zh: "1930 后", en: "1930 on")
                    ],
                    index: $session.memoryEra
                ) { _ in
                    withAnimation(reduce ? nil : CheinMotion.pop) { session.memoryID = nil }
                }
                .padding(.horizontal, CheinSpace.side * 2) // prototype shot: era track inset 32 pt
                .padding(.top, CheinSpace.side)
                stats.padding(.top, CheinSpace.side + 2)
                histogram
                contributions
                how
                credits
    }

    private func pointAtNewest() async {
        guard !mine.isEmpty else {
            session.memoryID = nil
            return
        }
        session.memoryID = nil
        if !reduce {
            try? await Task.sleep(nanoseconds: UInt64(L01ImpactTime.firstFind * 1_000_000_000))
        }
        guard !Task.isCancelled else { return }
        select("m8")
    }

    private func select(_ id: String?) {
        withAnimation(reduce ? nil : CheinMotion.pop) { session.memoryID = id }
        if id != nil { showTicks += 1 }
    }

    // MARK: map

    private var era: (Int, Int) { eras[min(max(session.memoryEra, 0), eras.count - 1)] }

    private func inEra(_ year: Int) -> Bool { year >= era.0 && year <= era.1 }

    private var map: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                L01ImpactMapArt(lift: 1.9).contrast(1.15).saturation(1.1)
                RadialGradient(
                    colors: [Color.clear, CheinColor.ground.opacity(0.35)],
                    center: UnitPoint(x: 0.6, y: 0.4),
                    startRadius: geo.size.width * 0.5,
                    endRadius: geo.size.width
                )
                .allowsHitTesting(false)
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { select(nil) }
                ForEach(L01Fixtures.community) { dot in
                    dotButton(
                        id: dot.id,
                        year: dot.year,
                        mine: false,
                        pending: false,
                        at: CGPoint(x: geo.size.width * dot.x, y: geo.size.height * dot.y),
                        label: CheinCopy(zh: "社区贡献：\(dot.year) 年", en: "Community find: \(dot.year)")
                    )
                }
                ForEach(mine) { building in
                    dotButton(
                        id: building.id,
                        year: building.year,
                        mine: true,
                        pending: !building.confirmed,
                        at: CGPoint(x: geo.size.width * building.x, y: geo.size.height * building.y),
                        label: CheinCopy(zh: "你的发现：\(building.name.zh) \(building.year) 年", en: "Your find: \(building.year)")
                    )
                }
            }
            .overlay(alignment: .bottom) {
                popup
                    .padding(CheinRadius.s)
            }
        }
        .aspectRatio(1 / 1.02, contentMode: .fit)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .animation(reduce ? nil : CheinMotion.pop, value: session.memoryID)
        .animation(reduce ? nil : CheinMotion.pop, value: session.memoryEra)
    }

    private func dotButton(id: String, year: Int, mine: Bool, pending: Bool, at point: CGPoint, label: CheinCopy) -> some View {
        let off = !inEra(year)
        let selected = session.memoryID == id
        let size = mine ? CheinRadius.s - 1 : CheinRadius.xs - 1
        return Button { select(selected ? nil : id) } label: {
            Circle()
                .fill(mine ? (pending ? CheinColor.ground : CheinColor.warning) : CheinColor.warning.opacity(0.62))
                .overlay {
                    if pending {
                        Circle().strokeBorder(CheinColor.warning, lineWidth: 2)
                    }
                }
                .frame(width: size, height: size)
                .background {
                    if mine {
                        Circle().fill(CheinColor.warning.opacity(0.28)).padding(-3)
                    }
                }
                .shadow(color: CheinColor.warning.opacity(mine ? 0.7 : 0.55), radius: mine ? 7 : 4)
                .scaleEffect(selected ? 1.5 : 1)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(off ? 0.08 : 1)
        .scaleEffect(off ? 0.6 : 1)
        .allowsHitTesting(!off)
        .position(point)
        .zIndex(mine ? 2 : 1)
        .accessibilityLabel(Text(label.text(lang)))
        .accessibilityHidden(off)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private var popup: some View {
        if let id = session.memoryID, let building = mine.first(where: { $0.id == id }) {
            popCard(
                year: building.year,
                title: building.name,
                detail: CheinCopy(
                    zh: "你在 \(building.found.zh) 发现 · \(building.confirmed ? "已确认" : "等待第 2 位玩家确认")",
                    en: "You found it on \(building.found.en) · \(building.confirmed ? "confirmed" : "waiting for a second player")"
                ),
                mine: true
            )
            .id(id)
            .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)))
        } else if let id = session.memoryID, let dot = L01Fixtures.community.first(where: { $0.id == id }) {
            popCard(
                year: dot.year,
                title: CheinCopy(zh: "其他玩家的发现", en: "Found by other players"),
                detail: CheinCopy(zh: "\(dot.count) 位玩家确认", en: "Confirmed by \(dot.count) players"),
                mine: false
            )
            .id(id)
            .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)))
        }
    }

    private func popCard(year: Int, title: CheinCopy, detail: CheinCopy, mine: Bool) -> some View {
        HStack(spacing: CheinRadius.s) {
            Text(verbatim: "\(year)")
                .font(.chein(.title1, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(mine ? CheinColor.warning : CheinColor.warning.opacity(0.75))
            VStack(alignment: .leading, spacing: 0) {
                L01Text(title).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                L01Text(detail).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinRadius.s + CheinRadius.xs / 4)
        .padding(.vertical, CheinRadius.s)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
        .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5))
        .accessibilityElement(children: .combine)
    }

    private var legend: some View {
        L01ImpactFlow(spacing: CheinSpace.side) {
            legendDot(CheinColor.warning, CheinCopy(zh: "你的发现", en: "Your finds"), ring: false)
            legendDot(CheinColor.warning.opacity(0.7), CheinCopy(zh: "其他玩家", en: "Other players"), ring: false)
            legendDot(CheinColor.warning, CheinCopy(zh: "待确认", en: "Pending"), ring: true)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func legendDot(_ color: Color, _ title: CheinCopy, ring: Bool) -> some View {
        HStack(spacing: CheinRadius.xs - 2) {
            Circle()
                .fill(ring ? Color.clear : color)
                .overlay(Circle().strokeBorder(color, lineWidth: ring ? 1.5 : 0))
                .frame(width: CheinRadius.xs + 1, height: CheinRadius.xs + 1)
            L01Text(title).font(.chein(.caption, weight: .medium)).foregroundStyle(CheinColor.textTertiary)
        }
    }

    private var stats: some View {
        HStack(alignment: .top, spacing: CheinSpace.side + CheinRadius.xs - 2) {
            stat("3,482", CheinCopy(zh: "个年份已上图", en: "years on the map"))
            stat("1,206", CheinCopy(zh: "位玩家贡献", en: "contributors"))
            stat("\(mine.count)", CheinCopy(zh: "来自你", en: "from you"))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func stat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: value)
                .font(.chein(.title1, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(label).font(.chein(.caption, weight: .medium)).foregroundStyle(CheinColor.textTertiary)
        }
    }

    private var histogram: some View {
        let mineCounts = decades.map { decade in mine.filter { $0.year >= decade && $0.year < decade + 10 }.count }
        let communityCounts = decades.map { decade in L01Fixtures.community.filter { $0.year >= decade && $0.year < decade + 10 }.count }
        let maxBar = max((0..<decades.count).map { communityCounts[$0] + mineCounts[$0] }.max() ?? 1, 1)
        let height = CheinSpace.cta * 2 - CheinRadius.xs
        let top = CheinRadius.xs / 2
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                L01Text(CheinCopy(zh: "上海的年轮", en: "Shanghai's age rings"))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer(minLength: CheinSpace.side)
                L01Text(CheinCopy(zh: "按年代", en: "by decade"))
                    .font(.chein(.footnote, weight: .medium))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop + CheinRadius.xs / 2)
            HStack(alignment: .bottom, spacing: CheinRadius.xs - 3) {
                ForEach(decades.indices, id: \.self) { i in
                    let total = CGFloat(communityCounts[i] + mineCounts[i]) / CGFloat(maxBar)
                    let mineShare = CGFloat(mineCounts[i]) / CGFloat(maxBar)
                    ZStack(alignment: .bottom) {
                        UnevenRoundedRectangle(cornerRadii: .init(topLeading: top, topTrailing: top), style: .continuous)
                            .fill(CheinColor.warning.opacity(0.34))
                            .frame(height: height * total)
                            .scaleEffect(x: 1, y: grown || reduce ? 1 : 0.001, anchor: .bottom)
                            .animation(reduce ? nil : CheinMotion.push.delay(Double(i) * L01ImpactTime.histStagger), value: grown)
                        if mineCounts[i] > 0 {
                            UnevenRoundedRectangle(cornerRadii: .init(topLeading: top, topTrailing: top), style: .continuous)
                                .fill(CheinColor.warning)
                                .frame(height: height * mineShare)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
            }
            .frame(height: height, alignment: .bottom)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s + 2)
            .accessibilityHidden(true)
            HStack(spacing: CheinRadius.xs - 3) {
                ForEach(decades.indices, id: \.self) { i in
                    Text(verbatim: i % 3 == 0 ? "\(decades[i])" : "")
                        .font(.chein(.caption, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize()
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs - 2)
            .accessibilityHidden(true)
        }
    }

    private var contributions: some View {
        let confirmed = mine.filter(\.confirmed).count
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                L01Text(CheinCopy(zh: "你的贡献", en: "Your contributions"))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer(minLength: CheinSpace.side)
                if !mine.isEmpty {
                    L01Text(CheinCopy(zh: "\(confirmed) 个已确认", en: "\(confirmed) confirmed"))
                        .font(.chein(.footnote, weight: .medium))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop + CheinRadius.xs / 2)
            .padding(.bottom, CheinRadius.xs + 2)
            if mine.isEmpty {
                L01ImpactNote(text: CheinCopy(zh: "你还没有贡献年份。下次走到老建筑门口，留意门楣、奠基石或铭牌上的数字，打卡时拍下来就会出现在这里。", en: "You haven't added any years yet. Next time you reach an old building, look for a date over the door, on the foundation stone or on a plaque — photograph it when you check in and it will appear here."))
                L01Button(title: CheinCopy(zh: "试试「老建筑年份线索」", en: "Try \"Old Building Year Clues\"")) { session.open(CheinLink.to("topic-detail")) }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.s + 2)
            } else {
                L01ImpactGroup {
                    ForEach(Array(mine.enumerated()), id: \.element.id) { index, building in
                        if index > 0 { L01ImpactDivider() }
                        yearRow(building)
                    }
                }
            }
        }
    }

    private func yearRow(_ building: L01Fixtures.Building) -> some View {
        HStack(spacing: CheinRadius.s + 2) {
            Text(verbatim: "\(building.year)")
                .font(.chein(.title3, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(CheinColor.warning)
                .frame(minWidth: CheinSpace.fieldHeight, alignment: .leading)
            VStack(alignment: .leading, spacing: 0) {
                L01Text(building.name).font(.chein(.subhead, weight: .medium)).foregroundStyle(CheinColor.textPrimary)
                L01Text(CheinCopy(
                    zh: "\(building.found.zh) · \(building.confirmed ? "已确认" : "等待第 2 位玩家确认")",
                    en: "\(building.found.en) · \(building.confirmed ? "Confirmed" : "Waiting for a second player to confirm")"
                ))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: CheinRadius.xs / 2) {
                if building.confirmed {
                    Image(systemName: "checkmark").font(.chein(.caption, weight: .bold))
                }
                L01Text(building.confirmed ? CheinCopy(zh: "已上图", en: "On the map") : CheinCopy(zh: "待确认", en: "Pending"))
            }
            .font(.chein(.caption, weight: .medium))
            .foregroundStyle(building.confirmed ? CheinColor.success : CheinColor.textPrimary)
            .padding(.horizontal, CheinRadius.xs + 1)
            .padding(.vertical, CheinRadius.xs / 2 - 1)
            .background(building.confirmed ? CheinColor.success.opacity(0.16) : CheinColor.textPrimary.opacity(0.12), in: Capsule())
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s - 1)
        .frame(minHeight: CheinHit.minimum)
        .accessibilityElement(children: .combine)
    }

    private var how: some View {
        let steps: [(CheinCopy, CheinCopy)] = [
            (CheinCopy(zh: "收录什么", en: "What we keep"), CheinCopy(zh: "只收录你在打卡照片里读到的年份，和这栋建筑的大致位置。", en: "Only the year you read in your check-in photo and the approximate location of the building.")),
            (CheinCopy(zh: "怎么确认", en: "How it's confirmed"), CheinCopy(zh: "至少 2 位玩家拍到同一个年份才会上图。还没对上的标「待确认」，不会算你答错。", en: "A year goes on the map once at least 2 players have photographed it. Until then it's marked \"Pending\" — it never counts against you.")),
            (CheinCopy(zh: "不收录什么", en: "What we don't keep"), CheinCopy(zh: "照片里的人脸和车牌上传前会自动打码；你的轨迹、到达时间和账号信息都不进入这张地图。", en: "Faces and licence plates are blurred automatically before upload. Your route, arrival times and account details never go into this map.")),
            (CheinCopy(zh: "用在哪里", en: "Where it's used"), CheinCopy(zh: "地图对所有玩家免费开放。我们不出售这些数据，也不拿来做广告。如果档案馆或学校想用于研究，会先在这里告诉你，你可以退出。", en: "The map is free for every player. We don't sell this data or use it for ads. If an archive or school wants to use it for research, we'll tell you here first, and you can opt out."))
        ]
        return VStack(alignment: .leading, spacing: 0) {
            L01SectionHead(title: CheinCopy(zh: "你的贡献怎么被使用", en: "How your contributions are used"))
                .padding(.bottom, CheinRadius.xs / 2)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(steps.indices, id: \.self) { i in
                    if i > 0 { L01ImpactDivider(inset: 0) }
                    HStack(alignment: .top, spacing: CheinRadius.s + 2) {
                        Text(verbatim: "\(i + 1)")
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinRadius.l, height: CheinRadius.l)
                            .background(CheinColor.textPrimary.opacity(0.1), in: Circle())
                        VStack(alignment: .leading, spacing: CheinRadius.xs / 2 - 1) {
                            L01Text(steps[i].0).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                            L01Text(steps[i].1).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                    .padding(.vertical, CheinRadius.s + 2)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var credits: some View {
        L01ImpactGroup {
            L01SafetyCell(
                title: CheinCopy(zh: "署名方式", en: "Credit as"),
                accessory: .value(session.creditAnonymous ? CheinCopy(zh: "匿名", en: "Anonymous") : CheinCopy(zh: "探索者", en: "Explorer"))
            ) {
                deck.menu = L01Menu(
                    title: CheinCopy(zh: "在地图上怎么署名", en: "How should we credit you on the map?"),
                    items: [
                        L01MenuItem(title: CheinCopy(zh: "显示我的昵称", en: "Show my nickname")) {
                            session.creditAnonymous = false
                            session.toast(CheinCopy(zh: "署名：探索者", en: "Credited as Explorer"))
                        },
                        L01MenuItem(title: CheinCopy(zh: "匿名", en: "Anonymous")) {
                            session.creditAnonymous = true
                            session.toast(CheinCopy(zh: "之后的贡献将匿名显示", en: "Future contributions will be anonymous"))
                        }
                    ]
                )
            }
            L01ImpactDivider()
            L01SafetyCell(
                title: CheinCopy(zh: "撤回我的全部贡献", en: "Withdraw all my contributions"),
                accessory: .none,
                destructive: true
            ) {
                deck.ask = L01Ask(
                    title: CheinCopy(zh: "撤回全部贡献？", en: "Withdraw all contributions?"),
                    message: CheinCopy(zh: "你发现的年份会从地图上移除；已经被其他玩家确认的年份会保留，但不再显示你的署名。", en: "Years you found will be removed from the map. Years other players have also confirmed will stay, but without your name."),
                    confirm: CheinCopy(zh: "撤回", en: "Withdraw"),
                    destructive: true
                ) {
                    session.withdrawn = true
                    session.toast(CheinCopy(zh: "已撤回，地图会在几分钟内更新", en: "Withdrawn. The map will update in a few minutes"))
                }
            }
        }
        .padding(.top, CheinSpace.side + 2)
    }
}

// MARK: - safety-share

private struct L01SafetyAvatar: View {
    let contact: L01Fixtures.Contact
    let size: CGFloat

    private var fill: Color {
        switch contact.id {
        case "mom": CheinColor.sealInk.opacity(0.6)
        case "you": CheinColor.accent.opacity(0.5)
        case "lin": CheinColor.success.opacity(0.45)
        default: CheinColor.warning.opacity(0.45)
        }
    }

    /// safety.js `CONTACTS[].a` (memoji); 妈妈 keeps her initial on #B5577B.
    var body: some View {
        if let path = L01Pictures.dContact(contact.id) {
            CheinPicture(path)
                .frame(width: size, height: size)
                .background(CheinColor.textPrimary.opacity(0.12))
                .clipShape(Circle())
                .accessibilityHidden(true)
        } else {
            Text(contact.glyph)
                .font(.chein(size > CheinSpace.hit ? .title3 : .footnote, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: size, height: size)
                .background {
                    if contact.id == "mom" {
                        // #B5577B: rose = seal ink laid over accent blue
                        ZStack {
                            CheinColor.accent
                            CheinColor.sealInk.opacity(0.65)
                        }
                        .clipShape(Circle())
                    } else {
                        Circle().fill(fill)
                    }
                }
                .accessibilityHidden(true)
        }
    }
}

struct SafetySharePage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @ScaledMetric(relativeTo: .largeTitle) private var countdownSize: CGFloat = 40
    @State private var starting = false
    @State private var startTicks = 0
    @State private var pickTicks = 0
    @State private var islandShown = false
    @StateObject private var deck = L01Deck()

    private var noContacts: Bool { state == "no-contacts" && !session.sharing }
    private var contact: L01Fixtures.Contact { L01Fixtures.contacts[min(max(session.safetyPick, 0), L01Fixtures.contacts.count - 1)] }

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                CheinBackButton { session.back() }
                    .padding(.leading, CheinRadius.xs)
                L01Text(CheinCopy(zh: "夜行安全", en: "Night Walk Safety"))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityAddTraits(.isHeader)
                ZStack(alignment: .top) {
                    if session.sharing {
                        manage
                            .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
                    } else {
                        form
                            .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
                    }
                }
                .animation(reduce ? nil : CheinMotion.push, value: session.sharing)
                footLinks.padding(.top, CheinRadius.xs)
            }
        }
        .background { CheinAmbientGround() }
        .overlay(alignment: .topLeading) {
            // `.sfy-live`: blue capsule by the clock while sharing; tap scrolls back to the manage card
            L01DLiveCapsule(on: session.sharing) { islandShown = false }
                .padding(.leading, CheinSpace.side + CheinRadius.s - 1)
                .ignoresSafeArea(edges: .top)
        }
        .overlay(alignment: .top) {
            L01DIslandBanner(
                avatar: L01Pictures.dContact(contact.id),
                title: CheinCopy(zh: "正在与\(contact.name.zh)共享实时路线", en: "Sharing your live route with \(contact.name.en)"),
                detail: CheinCopy(zh: "点按时间旁的蓝色胶囊可以管理或停止", en: "Tap the blue pill by the clock to manage or stop"),
                shown: $islandShown
            )
        }
        .overlay { L01DeckHost(deck: deck) }
        .cheinHaptic(.success, trigger: startTicks)
        .cheinHaptic(.light, trigger: pickTicks)
    }

    // MARK: form

    private var form: some View {
        VStack(alignment: .leading, spacing: 0) {
            head
            label(CheinCopy(zh: "分享给", en: "Share with"))
            people
            label(CheinCopy(zh: "共享多久", en: "Share for"))
            L01ImpactSegmented(
                titles: [
                    CheinCopy(zh: "到达终点", en: "Until I arrive"),
                    CheinCopy(zh: "1 小时", en: "1 hour"),
                    CheinCopy(zh: "直到我关闭", en: "Until I stop")
                ],
                index: $session.safetyDur
            )
            .padding(.horizontal, CheinSpace.side * 2) // prototype shot: track inset 32 pt from the screen edge
            L01Text(durationNote)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .id(session.safetyDur)
                .transition(.opacity)
                .animation(reduce ? nil : CheinMotion.glass, value: session.safetyDur)
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                .padding(.top, CheinRadius.xs)
                .frame(minHeight: CheinSpace.titleToContent, alignment: .topLeading)
            label(CheinCopy(zh: "对方能看到", en: "They can see"))
            L01ImpactGroup {
                L01SafetyToggleRow(
                    symbol: "point.bottomleft.forward.to.point.topright.scurvepath",
                    title: CheinCopy(zh: "实时路线", en: "Live route"),
                    subtitle: CheinCopy(zh: "你走过的路和现在的位置", en: "Where you've walked and where you are now"),
                    locked: true,
                    isOn: .constant(true)
                )
                L01ImpactDivider(inset: CheinSpace.side * 2 + CheinSpace.hit)
                L01SafetyToggleRow(
                    symbol: "battery.75percent",
                    title: CheinCopy(zh: "手机电量", en: "Phone battery"),
                    subtitle: CheinCopy(zh: "电量低于 15% 时也会提醒对方", en: "They'll also be alerted if your battery drops below 15%"),
                    isOn: animated($session.seeBattery)
                )
                L01ImpactDivider(inset: CheinSpace.side * 2 + CheinSpace.hit)
                L01SafetyToggleRow(
                    symbol: "clock",
                    title: CheinCopy(zh: "预计到达时间", en: "Estimated arrival"),
                    subtitle: CheinCopy(zh: "按你的步速估算", en: "Based on your walking pace"),
                    isOn: animated($session.seeETA)
                )
            }
            if !noContacts {
                bubble.padding(.top, CheinSpace.side)
            }
            L01ImpactPill(
                title: CheinCopy(zh: "开始共享", en: "Start sharing"),
                symbol: "location.north.fill",
                busy: starting,
                enabled: !noContacts,
                reason: CheinCopy(zh: "还没有可以分享的好友。加一位好友，或设置一位紧急联系人。", en: "You don't have anyone to share with yet. Add a friend or set an emergency contact."),
                haptic: nil
            ) { start() }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side + 2)
            L01Text(CheinCopy(zh: "城瘾不会把你的位置给其他任何人。共享结束后，这段路线 24 小时内从服务器删除。", en: "Chein never gives your location to anyone else. When sharing ends, the route is deleted from our servers within 24 hours."))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                .padding(.top, CheinRadius.s)
            sos.padding(.top, CheinSpace.side)
        }
    }

    private func animated(_ binding: Binding<Bool>) -> Binding<Bool> {
        Binding(
            get: { binding.wrappedValue },
            set: { next in withAnimation(reduce ? nil : CheinMotion.glass) { binding.wrappedValue = next } }
        )
    }

    private var head: some View {
        VStack(spacing: 0) {
            Image(systemName: "checkmark.shield.fill")
                .font(.chein(.title1))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.rowHeight + 2, height: CheinSpace.rowHeight + 2)
                .background(
                    LinearGradient(colors: [CheinColor.accent.opacity(0.32), CheinColor.surface], startPoint: .top, endPoint: .bottom),
                    in: CheinRadius.continuous(CheinRadius.card)
                )
                .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.textPrimary.opacity(0.18), lineWidth: 0.5))
                .padding(.bottom, CheinRadius.s)
                .accessibilityHidden(true)
            L01Text(CheinCopy(zh: "把实时路线分享给朋友", en: "Share your live route with a friend"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
            L01Text(CheinCopy(zh: "夜里走路时，让一个信任的人知道你在哪。只有对方能看到，结束后立刻停止。", en: "When you walk at night, let someone you trust know where you are. Only they can see it, and it stops the moment you end it."))
                .font(.chein(.subhead))
                .lineSpacing(3)
                .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                .multilineTextAlignment(.center)
                .padding(.top, CheinRadius.xs - 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.top, CheinSpace.sectionTop) // prototype: badge sits ~30 pt under the large title
        .padding(.bottom, CheinRadius.xs)
    }

    private func label(_ title: CheinCopy) -> some View {
        L01Text(title)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textSecondary)
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.top, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.bottom, CheinRadius.xs)
    }

    @ViewBuilder
    private var people: some View {
        if noContacts {
            L01ImpactNote(text: CheinCopy(zh: "还没有可以分享的好友。加一位好友，或设置一位紧急联系人。", en: "You don't have anyone to share with yet. Add a friend or set an emergency contact."))
            L01ImpactPill(title: CheinCopy(zh: "添加联系人", en: "Add a contact"), kind: .secondary, haptic: .selection) {
                session.open(CheinLink.to("im-new"))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs + 2)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CheinRadius.s + 2) {
                    ForEach(L01Fixtures.contacts.indices, id: \.self) { i in
                        person(L01Fixtures.contacts[i], on: session.safetyPick == i) {
                            guard session.safetyPick != i else { return }
                            withAnimation(reduce ? nil : CheinMotion.pop) { session.safetyPick = i }
                            pickTicks += 1
                        }
                    }
                    Button { session.open(CheinLink.to("im-new")) } label: {
                        VStack(spacing: CheinRadius.xs - 2) {
                            Image(systemName: "plus")
                                .font(.chein(.title3, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinSpace.fieldHeight + 2, height: CheinSpace.fieldHeight + 2)
                                .background(CheinColor.textPrimary.opacity(0.08), in: Circle())
                                .frame(height: CheinSpace.fieldHeight + 2)
                            L01Text(CheinCopy(zh: "更多", en: "More"))
                                .font(.chein(.footnote, weight: .medium))
                                .foregroundStyle(CheinColor.textPrimary)
                            L01Text(CheinCopy(zh: "通讯录", en: "Contacts"))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .frame(width: CheinSpace.fieldHeight + 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L01ImpactSpringPress(scale: 0.92))
                }
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                .padding(.vertical, CheinRadius.xs / 2)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(CheinCopy(zh: "分享给", en: "Share with").text(lang)))
        }
    }

    private func person(_ item: L01Fixtures.Contact, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinRadius.xs - 2) {
                L01SafetyAvatar(contact: item, size: CheinSpace.fieldHeight - 4)
                    .padding(3)
                    .overlay(Circle().strokeBorder(on ? CheinColor.textPrimary : Color.clear, lineWidth: 2))
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "checkmark")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinSpace.titleToContent - 2, height: CheinSpace.titleToContent - 2)
                            .background(CheinColor.primaryFill, in: Circle())
                            .overlay(Circle().strokeBorder(CheinColor.settingsGround, lineWidth: 2).padding(-2))
                            .scaleEffect(on ? 1 : 0.4)
                            .opacity(on ? 1 : 0)
                            .offset(x: 2, y: 2)
                    }
                L01Text(item.name)
                    .font(.chein(.footnote, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(item.role)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(width: CheinSpace.rowHeight + CheinRadius.xs + 2) // `.sfy-p small` max-width 72
            }
            .frame(width: CheinSpace.fieldHeight + 6) // `.sfy-p` width 64
            .contentShape(Rectangle())
        }
        .buttonStyle(L01ImpactSpringPress(scale: 0.92))
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
        .accessibilityLabel(Text("\(item.name.text(lang)), \(item.role.text(lang))"))
    }

    private var durationNote: CheinCopy {
        switch session.safetyDur {
        case 0: CheinCopy(zh: "到达外滩源后自动结束", en: "Ends automatically when you reach the Bund Origin")
        case 1: CheinCopy(zh: "1 小时后自动结束", en: "Ends automatically after 1 hour")
        default: CheinCopy(zh: "一直共享，直到你关闭；每过 1 小时会提醒你一次", en: "Keeps sharing until you turn it off — we'll remind you every hour")
        }
    }

    private var previewText: CheinCopy {
        var zh = "探索者 正在夜行，和你共享了实时路线。"
        var en = "Explorer is walking at night and shared their live route with you."
        if session.seeETA {
            zh += "预计 21:40 到达外滩源。"
            en += " Expected at the Bund Origin around 21:40."
        }
        if session.seeBattery {
            zh += "手机电量 64%。"
            en += " Battery 64%."
        }
        return CheinCopy(zh: zh, en: en)
    }

    private var bubble: some View {
        let bubbleShape = UnevenRoundedRectangle(
            cornerRadii: .init(topLeading: CheinRadius.xs / 2, bottomLeading: CheinRadius.m, bottomTrailing: CheinRadius.m, topTrailing: CheinRadius.m),
            style: .continuous
        )
        return HStack(alignment: .top, spacing: CheinRadius.xs + 2) {
            L01SafetyAvatar(contact: contact, size: CheinSpace.titleToContent + CheinRadius.xs)
                .id(contact.id)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L01Text(CheinCopy(zh: "\(contact.name.zh) 会收到", en: "\(contact.name.en) will receive"))
                    .font(.chein(.caption, weight: .medium))
                    .foregroundStyle(CheinColor.textTertiary)
                L01Text(previewText)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.vertical, CheinRadius.xs + 2)
                    .background(CheinColor.secondaryFill, in: bubbleShape)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(CheinRadius.s + 2)
        .background(CheinColor.textPrimary.opacity(0.05), in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .animation(reduce ? nil : CheinMotion.glass, value: previewText)
        .animation(reduce ? nil : CheinMotion.pop, value: contact.id)
        .accessibilityElement(children: .combine)
    }

    private func start() {
        guard !starting, !noContacts else { return }
        starting = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(L01ImpactTime.startShare * 1_000_000_000))
            starting = false
            session.shareEnds = session.safetyDur == 1 ? Date().addingTimeInterval(60 * 60) : nil
            withAnimation(reduce ? nil : CheinMotion.push) { session.sharing = true }
            startTicks += 1
            // prototype: P.island.notify(...) when the island exists, the toast only as a fallback
            islandShown = true
        }
    }

    private func stop(_ message: CheinCopy) {
        withAnimation(reduce ? nil : CheinMotion.push) { session.stopSharing(message) }
    }

    // MARK: manage (sharing)

    private var manage: some View {
        VStack(alignment: .leading, spacing: 0) {
            liveCard
                .padding(.top, 18)
            VStack(spacing: CheinRadius.xs + 2) {
                L01ImpactPill(title: CheinCopy(zh: "我已安全到达", en: "I got there safely"), symbol: "checkmark", haptic: nil) {
                    let name = contact.name
                    stop(CheinCopy(zh: "已告诉\(name.zh)：你安全到达了", en: "Told \(name.en) you got there safely"))
                }
                if session.safetyDur == 1 {
                    L01ImpactPill(title: CheinCopy(zh: "延长 30 分钟", en: "Add 30 minutes"), kind: .secondary, haptic: .light) {
                        guard let ends = session.shareEnds else { return }
                        session.shareEnds = ends.addingTimeInterval(30 * 60)
                        session.toast(CheinCopy(zh: "已延长 30 分钟", en: "Extended by 30 minutes"))
                    }
                }
                L01ImpactPill(title: CheinCopy(zh: "停止共享", en: "Stop sharing"), kind: .danger, haptic: .selection) {
                    deck.ask = L01Ask(
                        title: CheinCopy(zh: "停止共享？", en: "Stop sharing?"),
                        message: CheinCopy(zh: "对方会立刻看不到你的位置，并收到一条「已停止共享」的通知。", en: "They'll stop seeing your location right away and get a \"Sharing stopped\" notification."),
                        confirm: CheinCopy(zh: "停止共享", en: "Stop sharing"),
                        destructive: true
                    ) {
                        let name = contact.name
                        stop(CheinCopy(zh: "已停止与\(name.zh)共享", en: "Stopped sharing with \(name.en)"))
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side + 2)
            .padding(.bottom, 26)
            sos.padding(.top, CheinSpace.side)
        }
    }

    private var liveCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: CheinRadius.s) {
                L01SafetyAvatar(contact: contact, size: CheinSpace.hit + CheinRadius.xs / 2)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs - 2) {
                        Circle()
                            .fill(CheinColor.success)
                            .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                            .background(Circle().fill(CheinColor.success.opacity(0.25)).padding(-3))
                            .accessibilityHidden(true)
                        L01Text(CheinCopy(zh: "正在与\(contact.name.zh)共享", en: "Sharing with \(contact.name.en)"))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    L01Text(CheinCopy(zh: "\(contact.name.zh) 2 分钟前看过你的路线", en: "\(contact.name.en) viewed your route 2 min ago"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            remain.padding(.top, CheinRadius.s + 2)
            L01ImpactFlow(spacing: CheinRadius.xs - 2) {
                chip("point.topleft.down.curvedto.point.bottomright.up", CheinCopy(zh: "实时路线", en: "Live route"))
                if session.seeBattery { chip("battery.75percent", CheinCopy(zh: "手机电量", en: "Phone battery")) }
                if session.seeETA { chip("clock", CheinCopy(zh: "预计到达", en: "ETA")) }
            }
            .padding(.top, CheinRadius.s)
        }
        .padding(CheinSpace.side + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [CheinColor.success.opacity(0.16), CheinColor.success.opacity(0.03)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: CheinRadius.continuous(CheinRadius.card)
        )
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.success.opacity(0.35), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs / 2)
        .accessibilityElement(children: .combine)
    }

    private func chip(_ symbol: String, _ title: CheinCopy) -> some View {
        HStack(spacing: CheinRadius.xs / 2 + 1) {
            Image(systemName: symbol).font(.chein(.caption, weight: .semibold))
            L01Text(title)
        }
        .font(.chein(.caption, weight: .medium))
        .foregroundStyle(CheinColor.textPrimary)
        .padding(.horizontal, CheinRadius.xs + 2)
        .padding(.vertical, CheinRadius.xs - 2)
        .background(CheinColor.textPrimary.opacity(0.1), in: Capsule())
    }

    @ViewBuilder
    private var remain: some View {
        switch session.safetyDur {
        case 0:
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs - 2) {
                L01Text(CheinCopy(zh: "到达外滩源", en: "Until you arrive"))
                    .font(.chein(.title2, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(CheinCopy(zh: "后自动结束", en: "the Bund Origin"))
                    .font(.chein(.footnote, weight: .medium))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        case 2:
            L01Text(CheinCopy(zh: "直到你关闭", en: "Until you stop"))
                .font(.chein(.title2, weight: .heavy))
                .foregroundStyle(CheinColor.textPrimary)
        default:
            TimelineView(.periodic(from: .now, by: 5)) { context in
                let left = minutesLeft(at: context.date)
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs - 2) {
                    Text(verbatim: "\(left)")
                        .font(.system(size: countdownSize, weight: .heavy))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(CheinCopy(zh: "分钟后结束", en: "min left"))
                        .font(.chein(.footnote, weight: .medium))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                .frame(minHeight: 56)
                .animation(CheinMotion.push, value: left)
            }
        }
    }

    private func minutesLeft(at date: Date) -> Int {
        guard let shareEnds = session.shareEnds else { return 0 }
        return max(0, Int(ceil(shareEnds.timeIntervalSince(date) / 60)))
    }

    private var sos: some View {
        HStack(spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                L01Text(CheinCopy(zh: "遇到危险", en: "In danger?"))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.destructive)
                L01Text(CheinCopy(zh: "请先报警，再告诉朋友。", en: "Call the police first, then tell a friend."))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                deck.ask = L01Ask(
                    title: CheinCopy(zh: "拨打 110？", en: "Call 110?"),
                    message: CheinCopy(zh: "将用电话拨打 110。通话时，你的实时路线会继续分享给已选的朋友。", en: "This will call 110. During the call, your live route keeps being shared with the friend you chose."),
                    confirm: CheinCopy(zh: "拨打 110", en: "Call 110"),
                    destructive: true
                ) {
                    session.toast(CheinCopy(zh: "正在呼叫 110（演示）", en: "Calling 110 (demo)"))
                }
            } label: {
                Text(CheinCopy(zh: "拨打 110", en: "Call 110").text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize()
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.destructive, in: Capsule())
            }
            .buttonStyle(L01ImpactSpringPress(scale: 0.94))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s + 2)
        .background(CheinColor.destructive.opacity(0.1), in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var footLinks: some View {
        L01ImpactGroup {
            L01SafetyCell(symbol: "eye.slash", title: CheinCopy(zh: "附近可见与位置模糊", en: "Nearby visibility & location blur")) {
                session.open(CheinLink.to("privacy-nearby"))
            }
            L01SafetyCell(symbol: "nosign", title: CheinCopy(zh: "黑名单", en: "Blocked")) {
                session.open(CheinLink.to("blocked-users"))
            }
            L01SafetyCell(symbol: "flag.fill", title: CheinCopy(zh: "我的举报", en: "My reports")) {
                session.open(CheinLink.to("report-list"))
            }
        }
        .padding(.top, CheinSpace.side)
    }
}

// MARK: - privacy-nearby

struct PrivacyNearbyPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var pickTicks = 0

    private let who: [(CheinCopy, CheinCopy)] = [
        (CheinCopy(zh: "没有人", en: "No one"), CheinCopy(zh: "默认。附近的局里不会出现你", en: "Default. You won't appear in Nearby")),
        (CheinCopy(zh: "好友", en: "Friends"), CheinCopy(zh: "只有互相关注的好友能看到你在附近", en: "Only friends who follow each other can see you nearby")),
        (CheinCopy(zh: "俱乐部成员", en: "Club members"), CheinCopy(zh: "同一个俱乐部的成员能看到你在附近", en: "Members of your clubs can see you nearby"))
    ]

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                L01PushedHeader(title: CheinCopy(zh: "附近可见", en: "Nearby Visibility"))
                if state == "signed-out" {
                    L01SignedOut(detail: CheinCopy(zh: "登录后管理谁能在附近看到你", en: "Sign in to choose who can see you nearby"))
                } else {
                    content
                }
            }
        }
        .cheinHaptic(.light, trigger: pickTicks)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01Text(CheinCopy(zh: "「附近的局」能帮你找到一起走的人。是否出现在里面，由你决定，默认不出现。", en: "\"Nearby\" helps you find people to walk with. Whether you appear there is up to you — by default, you don't."))
                .font(.chein(.subhead))
                .fontDesign(.serif)
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.titleToContent - 2) // prototype: intro sits a section gap under the large title
                .padding(.bottom, CheinRadius.s + 4)
            HStack(spacing: CheinRadius.xs) {
                fuzzTile(real: true)
                fuzzTile(real: false)
            }
            .padding(.horizontal, CheinSpace.side)
            .animation(reduce ? nil : CheinMotion.pop, value: session.nearbyWho == 0)
            L01Text(CheinCopy(zh: "别人只能看到一个约 200 米的范围，圆心还会随机偏移，看不出你在哪栋楼；位置每 15 分钟才更新一次，看不出你往哪走。", en: "Others only see an area about 200 m across, with its centre randomly shifted, so no one can tell which building you're in. It updates only every 15 minutes, so no one can tell which way you're going."))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                .padding(.top, CheinRadius.xs + 2)
            L01ImpactGroupTitle(title: CheinCopy(zh: "谁可以在附近看到我", en: "Who can see me nearby"))
            L01ImpactGroup {
                // `.sfy-who` radio cells run without hairlines in the prototype
                ForEach(who.indices, id: \.self) { i in
                    whoRow(i)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(CheinCopy(zh: "谁可以在附近看到我", en: "Who can see me nearby").text(lang)))
            L01ImpactGroupTitle(title: CheinCopy(zh: "夜间", en: "At night"))
            L01ImpactGroup {
                L01SafetyToggleRow(
                    title: CheinCopy(zh: "夜里漫游时隐藏我", en: "Hide me while roaming at night"),
                    subtitle: CheinCopy(zh: "每晚 21:00 – 次日 06:00 开始漫游后，附近的人看不到你", en: "From 21:00 to 06:00, once you start roaming, people nearby can't see you"),
                    isOn: toasting(\.hideNight)
                )
                L01ImpactDivider(inset: CheinSpace.side + CheinRadius.xs / 4)
                L01SafetyToggleRow(
                    title: CheinCopy(zh: "漫游时一律隐藏", en: "Always hide while roaming"),
                    subtitle: CheinCopy(zh: "只要在漫游，任何时间都不出现在附近", en: "Whenever you're roaming, at any hour, you won't appear nearby"),
                    isOn: toasting(\.hideRoam)
                )
                L01ImpactDivider(inset: CheinSpace.side + CheinRadius.xs / 4)
                L01SafetyCell(
                    symbol: "checkmark.shield.fill",
                    title: CheinCopy(zh: "分享实时路线给朋友", en: "Share your live route with a friend"),
                    subtitle: CheinCopy(zh: "只给你选的人看，和「附近」无关", en: "Only the person you choose sees it — separate from Nearby")
                ) { session.open(CheinLink.to("safety-share")) }
            }
            L01ImpactGroupTitle(title: CheinCopy(zh: "举报与拉黑", en: "Report & block"))
            HStack(alignment: .top, spacing: CheinRadius.xs) {
                explain(
                    "nosign",
                    tint: CheinColor.textPrimary,
                    CheinCopy(zh: "拉黑", en: "Block"),
                    CheinCopy(zh: "对方马上看不到你：", en: "They immediately lose sight of you:"),
                    [
                        CheinCopy(zh: "不出现在对方的「附近」", en: "You won't appear in their Nearby"),
                        CheinCopy(zh: "看不到你的帖文和组局", en: "They can't see your posts or meetups"),
                        CheinCopy(zh: "不能私信你", en: "They can't message you")
                    ],
                    CheinCopy(zh: "对方不会收到通知。", en: "They won't be notified.")
                )
                explain(
                    "flag.fill",
                    tint: CheinColor.destructive,
                    CheinCopy(zh: "举报", en: "Report"),
                    CheinCopy(zh: "在对方主页、消息或「附近的局」里长按即可举报。", en: "Long-press on their profile, a message or a Nearby card to report."),
                    [
                        CheinCopy(zh: "在 24 小时内处理", en: "Handled within 24 hours"),
                        CheinCopy(zh: "对方看不到是谁举报的", en: "They can't see who reported them"),
                        CheinCopy(zh: "可以同时拉黑", en: "You can block at the same time")
                    ],
                    CheinCopy(zh: "紧急情况请直接拨打 110。", en: "In an emergency, call 110 directly.")
                )
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinSpace.side)
            L01ImpactGroup {
                L01SafetyCell(symbol: "nosign", title: CheinCopy(zh: "黑名单", en: "Blocked")) { session.open(CheinLink.to("blocked-users")) }
                L01SafetyCell(symbol: "flag.fill", title: CheinCopy(zh: "我的举报", en: "My reports")) { session.open(CheinLink.to("report-list")) }
            }
            .padding(.top, CheinRadius.s)
        }
    }

    private func toasting(_ key: ReferenceWritableKeyPath<L01Session, Bool>) -> Binding<Bool> {
        Binding(
            get: { session[keyPath: key] },
            set: { next in
                withAnimation(reduce ? nil : CheinMotion.glass) { session[keyPath: key] = next }
                session.toast(next ? CheinCopy(zh: "已开启", en: "On") : CheinCopy(zh: "已关闭", en: "Off"))
            }
        )
    }

    private func pick(_ index: Int) {
        guard session.nearbyWho != index else { return }
        withAnimation(reduce ? nil : CheinMotion.pop) { session.nearbyWho = index }
        pickTicks += 1
        switch index {
        case 0: session.toast(CheinCopy(zh: "附近没有人能看到你", en: "Nobody nearby can see you"))
        case 1: session.toast(CheinCopy(zh: "好友可以看到你 · 约 200 米范围", en: "Visible to: Friends · about 200 m"))
        default: session.toast(CheinCopy(zh: "俱乐部成员可以看到你 · 约 200 米范围", en: "Visible to: Club members · about 200 m"))
        }
    }

    private func whoRow(_ index: Int) -> some View {
        let on = session.nearbyWho == index
        let dot = (CheinSpace.titleToContent - CheinRadius.s) / 2
        return Button { pick(index) } label: {
            HStack(spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    L01Text(who[index].0).font(.chein(.body, weight: .medium)).foregroundStyle(CheinColor.textPrimary)
                    L01Text(who[index].1).font(.chein(.subhead)).foregroundStyle(CheinColor.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                ZStack {
                    Circle().strokeBorder(on ? CheinColor.textPrimary : CheinColor.textPrimary.opacity(0.3), lineWidth: 2)
                    Circle()
                        .fill(CheinColor.textPrimary)
                        .padding(dot)
                        .scaleEffect(on ? 1 : 0.001)
                }
                .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                .animation(reduce ? nil : CheinMotion.pop, value: on)
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L01ImpactRowPress())
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }

    private func fuzzTile(real: Bool) -> some View {
        let hidden = !real && session.nearbyWho == 0
        let zone = CheinSpace.cta * 2
        return GeometryReader { geo in
            let pin = CGPoint(x: geo.size.width * 0.5, y: geo.size.height * 0.42)
            ZStack(alignment: .topLeading) {
                L01ImpactMapArt(zoom: 2.6, focus: UnitPoint(x: 0.46, y: 0.52))
                RadialGradient(
                    colors: [Color.clear, CheinColor.ground.opacity(0.6)],
                    center: UnitPoint(x: 0.5, y: 0.45),
                    startRadius: geo.size.width * 0.3,
                    endRadius: geo.size.width * 0.9
                )
                if real {
                    Circle()
                        .fill(CheinColor.accent.opacity(0.22))
                        .frame(width: CheinRadius.m * 2, height: CheinRadius.m * 2)
                        .position(pin)
                    Circle()
                        .fill(CheinColor.accent)
                        .overlay(Circle().strokeBorder(CheinColor.primaryFill, lineWidth: 3))
                        .frame(width: CheinRadius.m + 2, height: CheinRadius.m + 2)
                        .shadow(color: CheinColor.ground.opacity(0.5), radius: 3, y: 2)
                        .position(pin)
                } else {
                    Circle()
                        .strokeBorder(CheinColor.textPrimary.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                        .frame(width: CheinRadius.s - 2, height: CheinRadius.s - 2)
                        .position(pin)
                    ZStack {
                        Circle()
                            .fill(RadialGradient(
                                colors: [CheinColor.warning.opacity(0.38), CheinColor.warning.opacity(0.12), CheinColor.warning.opacity(0)],
                                center: .center,
                                startRadius: 0,
                                endRadius: zone / 2
                            ))
                        Circle()
                            .strokeBorder(CheinColor.warning.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        L01Text(CheinCopy(zh: "约 200 米", en: "~200 m"))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.warning)
                            .fixedSize()
                    }
                    .frame(width: zone, height: zone)
                    .scaleEffect(hidden ? 0.4 : 1)
                    .opacity(hidden ? 0 : 1)
                    .position(x: geo.size.width * 0.58, y: geo.size.height * 0.36)
                    VStack(alignment: .trailing, spacing: 3) {
                        Text(verbatim: "200 m")
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                        L01SafetyScaleBar()
                            .stroke(CheinColor.textPrimary.opacity(0.6), lineWidth: 1.5)
                            .frame(width: CheinSpace.cta, height: CheinRadius.xs / 2 + 1)
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(CheinRadius.s)
                }
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    L01Text(real ? CheinCopy(zh: "你的真实位置", en: "Your exact location") : CheinCopy(zh: "别人看到的", en: "What others see"))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(real ? CheinCopy(zh: "只有你自己能看到", en: "Only you can see this") : CheinCopy(zh: "一个模糊范围", en: "A blurred area"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                .padding(.horizontal, CheinRadius.s)
                .padding(.bottom, CheinRadius.xs + 2)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                if hidden {
                    VStack(spacing: CheinRadius.xs) {
                        Image(systemName: "eye.slash")
                            .font(.chein(.title2))
                        L01Text(CheinCopy(zh: "没有人能看到你", en: "No one can see you"))
                            .font(.chein(.footnote, weight: .semibold))
                            .multilineTextAlignment(.center)
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinRadius.s)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(CheinColor.ground.opacity(0.62)) // `.hide`: rgba(10,10,11,.62) over a 6 px blur
                    .background(.ultraThinMaterial)
                    .transition(.opacity)
                }
            }
        }
        .aspectRatio(1 / 1.08, contentMode: .fit)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .accessibilityElement(children: .combine)
    }

    private func explain(_ symbol: String, tint: Color, _ title: CheinCopy, _ lead: CheinCopy, _ bullets: [CheinCopy], _ foot: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: CheinSpace.sectionTop + CheinRadius.xs / 2 + 2, height: CheinSpace.sectionTop + CheinRadius.xs / 2 + 2)
                .background(tint.opacity(tint == CheinColor.destructive ? 0.16 : 0.1), in: CheinRadius.continuous(CheinRadius.s))
                .padding(.bottom, CheinRadius.xs + 2)
                .accessibilityHidden(true)
            L01Text(title)
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.bottom, CheinRadius.xs / 2)
            L01Text(lead).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                ForEach(bullets.indices, id: \.self) { i in
                    HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs - 2) {
                        Text(verbatim: "•")
                        L01Text(bullets[i])
                    }
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                }
            }
            .padding(.top, CheinRadius.xs)
            L01Text(foot)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.top, CheinRadius.xs)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, CheinRadius.s + 2)
        .padding(.vertical, CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityElement(children: .combine)
    }
}

/// The ⊔-shaped 200 m scale bar (`.sfy-scale i`).
private struct L01SafetyScaleBar: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return path
    }
}
