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

/// iOS segmented control skinned per direction A (`00-r5a-kit.js` / `safety.js .sfy .seg`): 36 pt track of ink at 8 %,
/// 10 radius, 2 pt inset; 32 pt thumb #4A3F35 (strong + ink 6 %), 8 radius, soft shadow; 14 semibold labels, ink2 → ink.
/// Labels stay on one line (shrinking slightly, e.g. 1900–1929); English and accessibility sizes wrap instead of clipping.
struct L01ImpactSegmented: View {
    let titles: [CheinCopy]
    @Binding var index: Int
    var haptic: CheinHaptic = .selection
    var onPick: ((Int) -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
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
                        .font(.chein(.subhead, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(lang == .zh && !typeSize.isAccessibilitySize ? 1 : nil)
                        .minimumScaleFactor(0.8)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(index == i ? CheinColor.textPrimary : CheinColor.textSecondary)
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background {
                            if index == i {
                                CheinRadius.continuous(CheinRadius.xs)
                                    .fill(CheinColor.strong)
                                    .overlay(CheinRadius.continuous(CheinRadius.xs).fill(CheinColor.textPrimary.opacity(0.06)))
                                    .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01ImpactFadePress())
                .accessibilityAddTraits(index == i ? .isSelected : [])
            }
        }
        .padding(2)
        .frame(minHeight: 36)
        .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(10))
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
            .compositingGroup()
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
                    // `.cell.icon .ic`: 36 pt rounded tile on --card2
                    .frame(width: 36, height: 36)
                    .background(CheinColor.raised, in: CheinRadius.continuous(10))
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
                    // `.cell.icon .ic`: 36 pt rounded tile on --card2
                    .frame(width: 36, height: 36)
                    .background(CheinColor.raised, in: CheinRadius.continuous(10))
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
                    .toggleStyle(CheinToggleStyle())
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
    @Environment(\.cheinPushedPage) private var pushed
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @StateObject private var deck = L01Deck()
    @State private var shownWhole = 0
    @ScaledMetric(relativeTo: .largeTitle) private var distanceWhole: CGFloat = 112
    @ScaledMetric(relativeTo: .largeTitle) private var distanceFraction: CGFloat = 60
    @State private var grown = false
    /// Live monthly recap (L01FrameData); nil while no provider is registered (previews, CheinHost, tests).
    @State private var live: CheinLoad<L01LiveMonth>? = nil
    @State private var liveSignedIn = true
    @State private var reloads = 0

    init(state: String) {
        self.state = state
        // Live: the first frame is the loading state, never the sample.
        _live = State(initialValue: L01Live.firstFrame(state))
    }

    /// What the page draws: with a provider the first frame, before `.task` has run, is the loading state
    /// (never the sample month, its share icon or 分享足迹卡); nil only without a provider.
    private var shown: CheinLoad<L01LiveMonth>? {
        if let live { return live }
        return L01Live.provider == nil ? nil : .loading
    }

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

    /// Pull to refresh (audit 21): the same live read. The month on screen stays while it reads, and after a failed
    /// read it stays too, with the app's one line 刷新失败，请重试.
    private func refresh() async {
        guard let provider = L01Live.provider else { return }
        liveSignedIn = provider.l01IsSignedIn
        guard liveSignedIn else {
            live = .empty
            return
        }
        let result = await provider.l01Month()
        guard !Task.isCancelled else { return }
        if case .failed = result {
            switch live {
            case .some(.loaded), .some(.empty):
                session.toast(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again"))
                return
            default:
                break
            }
        }
        live = result
    }

    /// The kicker: the prototype month in previews; live only the month the loaded recap gives
    /// (nothing while loading, after a failure or signed out: never an invented month or city).
    private var dateLine: CheinCopy? {
        // Live before the first read: loading, no month yet.
        if live == nil, shown != nil { return nil }
        guard let live else { return CheinCopy(zh: "2026 年 12 月 · 上海", en: "December 2026 · Shanghai") }
        if case .loaded(let value) = live, liveSignedIn {
            return CheinCopy(zh: "\(value.year) 年 \(value.month) 月", en: "\(L01ImpactMonthLiveBody.monthName(value.month)) \(value.year)")
        }
        return nil
    }

    /// Live body: signed-out, loading, failed, empty (the prototype's empty body) or the recap.
    @ViewBuilder
    private func liveBody(_ value: CheinLoad<L01LiveMonth>) -> some View {
        if !liveSignedIn {
            L01ClubsStateBox(
                symbol: "person.fill",
                title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                detail: CheinCopy(zh: "登录后查看本月足迹", en: "Sign in to see this month"),
                actionTitle: CheinCopy(zh: "登录", en: "Sign in"),
                halo: true
            ) { session.open("login") }
            .padding(.top, CheinSpace.sectionTop)
        } else {
            switch value {
            case .loading:
                L01ClubsSkeleton(kind: .impactMonth)
                    .padding(.top, CheinSpace.titleToContent)
            case .empty:
                emptyBody
            case .failed(let message):
                let copy = L01Live.failedCopy(message)
                L01ClubsStateBox(
                    symbol: "wifi.exclamationmark",
                    title: CheinCopy(zh: "本月足迹加载失败", en: "Couldn't load this month"),
                    detail: CheinCopy(zh: copy.zh, en: copy.en),
                    actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                    halo: true
                ) { reloads += 1 }
                .padding(.top, CheinSpace.sectionTop)
            case .loaded(let month):
                if month.isEmpty { emptyBody } else { L01ImpactMonthLiveBody(month: month) }
            }
        }
    }

    /// Only a sample month with walks has a card to share.
    private var sharesMonth: Bool { shown == nil && (state == "normal" || state == "first-month") }

    private var shareCardButton: some View {
        L01IconButton(system: "square.and.arrow.up", label: CheinCopy(zh: "分享本月足迹卡", en: "Share this month's footprint card")) {
            openCard()
        }
    }

    private var month: L01Fixtures.Month { state == "first-month" ? L01Fixtures.monthFirst : L01Fixtures.monthNormal }
    private var mine: [L01Fixtures.Building] { state == "first-month" ? Array(L01Fixtures.buildings.prefix(2)) : L01Fixtures.buildings }
    private var whole: Int { Int(month.km) }
    private var decimal: Int { Int(((month.km - Double(Int(month.km))) * 10).rounded()) }

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                if pushed {
                    // FRAME-STACK-29: a system push; title and share go into the system bar.
                    // The live page has no share: then no bar item at all (an item without content is an empty circle).
                    if sharesMonth {
                        Color.clear.frame(height: 0).accessibilityHidden(true)
                            .l01SystemTitle(CheinCopy(zh: "本月足迹", en: "This month")) { shareCardButton }
                    } else {
                        Color.clear.frame(height: 0).accessibilityHidden(true)
                            .l01SystemTitle(CheinCopy(zh: "本月足迹", en: "This month")) { EmptyView() }
                    }
                } else {
                    HStack {
                        CheinBackButton { session.back() }
                        Spacer(minLength: CheinSpace.side)
                        // The share card draws prototype numbers only, so a live page leaves it out.
                        if sharesMonth {
                            shareCardButton
                                .background(CheinColor.textPrimary.opacity(0.06), in: Circle())
                                .overlay(Circle().strokeBorder(CheinColor.textPrimary.opacity(0.12), lineWidth: 0.5))
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L01Text(CheinCopy(zh: "本月足迹", en: "This month"))
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinRadius.s)
                        .accessibilityAddTraits(.isHeader)
                }
                // `.r5-kick`: the month in accent
                if let dateLine {
                    G1BKicker(text: dateLine)
                }
                if let shown {
                    liveBody(shown)
                } else if state == "loading" {
                    // State gap (create area): the month is the player's own data; it loads, can fail, needs sign-in.
                    L01ClubsSkeleton(kind: .impactMonth)
                        .padding(.top, CheinSpace.titleToContent)
                } else if state == "error" {
                    L01ClubsStateBox(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                        detail: CheinCopy(zh: "检查网络后重试", en: "Check your connection and try again"),
                        actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                        halo: true
                    ) { session.setState("impact-month", "normal") }
                } else if state == "signed-out" {
                    L01ClubsStateBox(
                        symbol: "person.fill",
                        title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                        detail: CheinCopy(zh: "登录后查看本月足迹", en: "Sign in to see this month"),
                        actionTitle: CheinCopy(zh: "登录", en: "Sign in"),
                        halo: true
                    ) { session.open("login") }
                } else if state == "empty" || state == "empty-live" {
                    emptyBody
                } else {
                    filledBody
                }
            }
        }
        .refreshable { await refresh() }
        .background(CheinColor.ground.ignoresSafeArea())
        // `.r5-cta` 分享足迹卡: fixture months only (the card draws prototype numbers).
        .g1bDockCTA(CheinCopy(zh: "分享足迹卡", en: "Share card"), enabled: sharesMonth) {
            openCard()
        }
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

    // MARK: empty (`P.r5.empty` seal 足 + one action, then the 老城记忆地图 row)

    /// 老城记忆地图 only where samples are allowed: no server stores building years yet, so a live or Release
    /// player gets no way into 老城记忆 from here (coordinator decision 12-23). The list goes with it, no gap.
    /// `empty-live` (CheinHost picture state, host-states.txt) draws the empty month the way a live player sees it.
    static func showsMemoryRow(samplesAllowed: Bool, state: String) -> Bool {
        samplesAllowed && state != "empty-live"
    }

    private var emptyBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            // `.r5-empty`: a 64 pt unlit seal, the 22 pt title and a small secondary button, 12 pt apart.
            VStack(spacing: CheinRadius.s) {
                CheinSeal("足", size: 64, off: true).accessibilityHidden(true)
                L01Text(CheinCopy(zh: "这个月还没有出门", en: "No walks yet this month"))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityAddTraits(.isHeader)
                L01ImpactPill(title: CheinCopy(zh: "开始漫游", en: "Start roaming"), kind: .secondary, tall: false) { session.open(CheinLink.to("roam")) }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, CheinSpace.sectionTop * 2)
            .padding(.bottom, CheinSpace.sectionTop)
            if Self.showsMemoryRow(samplesAllowed: CheinData.samplesAllowed, state: state) {
                G1BList {
                    G1BRow(title: CheinCopy(zh: "老城记忆地图", en: "Old City Memory map"), action: { session.open(CheinLink.to("impact-memory")) }) {
                        G1BIconTile(symbol: "map.fill", tint: G1BTone.goldTile)
                    }
                }
            }
        }
    }

    // MARK: filled (impact.js normal / first-month, R5 direction A)

    private var filledBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            hero.padding(.top, CheinRadius.xs)
            G1BDailyChart(
                title: CheinCopy(zh: "每日距离", en: "Daily distance"),
                daily: month.daily,
                days: 31,
                start: CheinCopy(zh: "12月1日", en: "Dec 1"),
                end: CheinCopy(zh: "12月31日", en: "Dec 31"),
                grown: grown
            )
            .padding(.top, CheinSpace.titleToContent)
            G1BStats(items: [
                G1BStat(value: "\(month.years)", label: CheinCopy(zh: "建筑年份", en: "Building years")) { session.open(CheinLink.to("impact-memory")) },
                G1BStat(value: "\(month.club)", label: CheinCopy(zh: "俱乐部同行", en: "Club walks")) {
                    if month.club > 0 { session.open(CheinLink.to("club-detail"), params: ["id": "c1"]) } else { session.open(CheinLink.to("clubs")) }
                },
                G1BStat(value: "\(month.lit)", label: CheinCopy(zh: "新点亮街区", en: "New blocks lit")) { session.open(CheinLink.to("roam-history")) },
            ])
            if state == "first-month" {
                firstMonthCard.padding(.top, CheinSpace.side)
            }
            shops
            heritage
            club
            G1BList {
                G1BRow(title: CheinCopy(zh: "本月路线", en: "This month's routes"), action: { session.open(CheinLink.to("roam-history")) }) {
                    G1BIconTile(symbol: "point.topleft.down.curvedto.point.bottomright.up", tint: G1BTone.jadeTile)
                }
                G1BRow(title: CheinCopy(zh: "完整月度数据", en: "Full monthly stats"), action: { session.open(CheinLink.to("tools-monthly-recap")) }) {
                    G1BIconTile(symbol: "calendar", tint: G1BTone.stoneTile)
                }
            }
            .padding(.top, CheinSpace.titleToContent + 4)
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            L01Text(CheinCopy(zh: "这个月你走了", en: "This month you walked"))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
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
                    .foregroundStyle(CheinColor.textPrimary)
                Text("km")
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.leading, 2)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.vertical, -min(11, distanceWhole * 0.1))
            heroShops
                .font(.cheinSerif(24, relativeTo: .title2))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(
            zh: "这个月你走了 \(month.km) 公里，光顾了 \(month.shops) 家独立小店",
            en: "This month you walked \(month.km) km and supported \(month.shops) independent \(month.shops == 1 ? "shop" : "shops")"
        ).text(lang)))
    }

    private var heroShops: Text {
        let count = Text(" \(month.shops) ").foregroundStyle(CheinColor.accent)
        if lang == .en {
            return count + Text("independent \(month.shops == 1 ? "shop" : "shops") supported")
        }
        return Text("光顾了") + count + Text("家独立小店")
    }

    /// `.imp-first`: seal 初 + 第一个月 / 每一步都算数 on a card.
    private var firstMonthCard: some View {
        HStack(spacing: 14) {
            CheinSeal("初", size: 40, rotation: -6).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                L01Text(CheinCopy(zh: "第一个月", en: "Your first month"))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(CheinCopy(zh: "每一步都算数", en: "Every step counts"))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    // MARK: shops

    private var shops: some View {
        VStack(alignment: .leading, spacing: 0) {
            G1BSection(
                title: CheinCopy(zh: "独立小店", en: "Independent shops"),
                link: CheinCopy(zh: "\(month.list.count) 家", en: "\(month.list.count)")
            ) { session.open(CheinLink.to("roam-history")) }
            G1BList(foot: CheinCopy(zh: "非连锁 · 店主自营 · 经城瘾核实", en: "Not a chain · owner-run · verified by Chein")) {
                ForEach(Array(month.list.enumerated()), id: \.element.id) { index, shop in
                    G1BRow(
                        title: shop.name,
                        subtitle: shop.did,
                        value: shop.visits > 1
                            ? CheinCopy(zh: "\(shop.when.zh) ×\(shop.visits)", en: "\(shop.when.en) ×\(shop.visits)")
                            : shop.when,
                        action: { session.open(CheinLink.to(shop.page), params: L01Pictures.dShopParams(shop.id)) }
                    ) {
                        shopThumb(index)
                    }
                }
            }
        }
    }

    /// `.r5-im`: each shop's own photo from impact.js `SHOPS[].img`, 44 pt, 12 radius.
    private func shopThumb(_ index: Int) -> some View {
        CheinPicture(L01Pictures.dShop(index))
            .frame(width: G1BMetrics.media, height: G1BMetrics.media)
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            .accessibilityHidden(true)
    }

    // MARK: heritage (`.imp-card` > `.imp-her` big number + mini map, `.imp-tl` timeline of seals)

    private var heritage: some View {
        VStack(alignment: .leading, spacing: 0) {
            G1BSection(title: CheinCopy(zh: "老城记忆", en: "Old City Memory"))
            Button { session.open(CheinLink.to("impact-memory")) } label: {
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(month.years)")
                                .font(.cheinSealNumber(size: 40))
                                .monospacedDigit()
                                .foregroundStyle(CheinColor.textPrimary)
                            L01Text(CheinCopy(zh: "个建筑年份已上图", en: "building years on the map"))
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 18)
                        .padding(.bottom, CheinRadius.s)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        miniMap
                            .frame(width: 124)
                            .frame(maxHeight: .infinity)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    timeline
                        .frame(height: 56)
                        .padding(.horizontal, 18)
                        .padding(.bottom, CheinRadius.s)
                }
                .background(CheinColor.surface)
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .contentShape(CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L01ImpactSpringPress(scale: 0.985))
            .padding(.horizontal, CheinSpace.side)
            .accessibilityLabel(Text(CheinCopy(zh: "打开老城记忆地图", en: "Open the Old City Memory map").text(lang)))
        }
    }

    private var miniMap: some View {
        GeometryReader { geo in
            ZStack {
                L01ImpactMapArt(zoom: 3, focus: UnitPoint(x: 0.58, y: 0.3))
                ForEach(mine) { building in
                    G1BMemorySeal(size: 9, pending: false)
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
                    .position(x: geo.size.width / 2, y: 24)
                ForEach(mine) { building in
                    G1BMemorySeal(size: 10, pending: !building.confirmed, ring: false)
                        .position(x: geo.size.width * yearPosition(building.year), y: 24)
                }
                ForEach([1870, 1900, 1930], id: \.self) { year in
                    Text(verbatim: "\(year)")
                        .font(.chein(.caption, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textTertiary)
                        .position(x: geo.size.width * yearPosition(year), y: 44)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func yearPosition(_ year: Int) -> CGFloat {
        min(1, max(0, CGFloat(year - 1860) / CGFloat(1950 - 1860)))
    }

    // MARK: club (`P.r5.list`: the club row with faces, then the three walks)

    private var club: some View {
        VStack(alignment: .leading, spacing: 0) {
            G1BSection(title: CheinCopy(zh: "和俱乐部一起走", en: "Walks with your club"))
            if month.club == 0 {
                G1BList {
                    G1BRow(
                        title: CheinCopy(zh: "还没加入俱乐部", en: "Not in a club yet"),
                        value: CheinCopy(zh: "找俱乐部", en: "Find a club"),
                        action: { session.open(CheinLink.to("clubs")) }
                    ) {
                        G1BIconTile(symbol: "person.2.fill", tint: G1BTone.stoneTile)
                    }
                }
            } else {
                G1BList {
                    HStack(spacing: 0) {
                        G1BRow(
                            title: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"),
                            subtitle: CheinCopy(zh: "一起走了 \(month.club) 次", en: "\(month.club) \(month.club == 1 ? "walk" : "walks") together"),
                            chevron: false,
                            action: { session.open(CheinLink.to("club-detail"), params: ["id": "c1"]) }
                        ) {
                            CheinPicture(L01Pictures.club("c1"))
                                .frame(width: G1BMetrics.media, height: G1BMetrics.media)
                                .clipShape(CheinRadius.continuous(CheinRadius.s))
                                .accessibilityHidden(true)
                        }
                        .overlay(alignment: .trailing) {
                            L01DFaces(paths: L01Pictures.dWalkers)
                                .padding(.trailing, CheinSpace.side + 2)
                                .allowsHitTesting(false)
                        }
                    }
                    walkRow(CheinCopy(zh: "外滩源", en: "Rockbund"), CheinCopy(zh: "12月3日", en: "Dec 3"))
                    walkRow(CheinCopy(zh: "苏州河", en: "Suzhou Creek"), CheinCopy(zh: "12月6日", en: "Dec 6"))
                    walkRow(CheinCopy(zh: "北外滩", en: "North Bund"), CheinCopy(zh: "12月10日", en: "Dec 10"))
                }
            }
        }
    }

    private func walkRow(_ title: CheinCopy, _ date: CheinCopy) -> some View {
        G1BRow(title: title, value: date, action: { session.open(CheinLink.to("roam-history")) }) {
            G1BIconTile(symbol: "point.topleft.down.curvedto.point.bottomright.up", tint: CheinColor.accent.opacity(0.32))
        }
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
            en: "Share card: \(month.km) km, \(month.shops) independent \(month.shops == 1 ? "shop" : "shops"), \(month.years) building \(month.years == 1 ? "year" : "years")"
        ).text(lang)))
    }

    private var cardShops: Text {
        let count = Text(" \(month.shops) ").font(.chein(.title3, weight: .heavy)).fontDesign(.default).foregroundStyle(CheinColor.warning)
        if lang == .en {
            return Text("and") + count + Text(month.shops == 1 ? "independent shop along the way" : "independent shops along the way")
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
                        openHow()
                    }
                    .background(CheinColor.textPrimary.opacity(0.06), in: Circle())
                    .overlay(Circle().strokeBorder(CheinColor.textPrimary.opacity(0.12), lineWidth: 0.5))
                }
                .padding(.bottom, CheinSpace.side)
                if state == "loading" {
                    // State gap (create area): the community map is fetched; a first open waits, a dropped network fails.
                    L01ClubsSkeleton(kind: .impactMemory)
                } else if state == "error" {
                    L01ClubsStateBox(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                        detail: CheinCopy(zh: "检查网络后重试", en: "Check your connection and try again"),
                        actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                        halo: true
                    ) { session.setState("impact-memory", "normal") }
                } else {
                    memoryBody
                }
            }
        }
        .background(CheinColor.ground.ignoresSafeArea())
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
                        CheinCopy(zh: "1930 后", en: "1930+")
                    ],
                    index: $session.memoryEra
                ) { _ in
                    withAnimation(reduce ? nil : CheinMotion.pop) { session.memoryID = nil }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 18)
                G1BStats(items: [
                    G1BStat(value: "3,482", label: CheinCopy(zh: "个年份已上图", en: "years on the map")),
                    G1BStat(value: "1,206", label: CheinCopy(zh: "位玩家贡献", en: "contributors")),
                    G1BStat(value: "\(mine.count)", label: CheinCopy(zh: "来自你", en: "from you")),
                ])
                histogram
                contributions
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

    private func openHow() {
        deck.present(G1BMemoryHowSheet())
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
        .clipShape(CheinRadius.continuous(CheinRadius.l))
        .padding(.horizontal, CheinSpace.side)
        .animation(reduce ? nil : CheinMotion.pop, value: session.memoryID)
        .animation(reduce ? nil : CheinMotion.pop, value: session.memoryEra)
    }

    private func dotButton(id: String, year: Int, mine: Bool, pending: Bool, at point: CGPoint, label: CheinCopy) -> some View {
        let off = !inEra(year)
        let selected = session.memoryID == id
        return Button { select(selected ? nil : id) } label: {
            Group {
                if mine {
                    // `.imp-dot.me i`: 12 pt turned seal square; pending finds are hollow with a gold ring
                    G1BMemorySeal(size: 12, pending: pending)
                } else {
                    // `.imp-dot i`: 7 pt gold dot at 60 %
                    Circle()
                        .fill(G1BTone.gold.opacity(0.6))
                        .frame(width: 7, height: 7)
                }
            }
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
                    zh: "\(building.found.zh) · \(building.confirmed ? "已上图" : "待确认")",
                    en: "Found \(building.found.en) · \(building.confirmed ? "on the map" : "pending")"
                ),
                mine: true
            )
            .id(id)
            .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)))
        } else if let id = session.memoryID, let dot = L01Fixtures.community.first(where: { $0.id == id }) {
            popCard(
                year: dot.year,
                title: CheinCopy(zh: "其他玩家的发现", en: "Found by other players"),
                detail: CheinCopy(zh: "\(dot.count) 位玩家确认", en: "Confirmed by \(dot.count) \(dot.count == 1 ? "player" : "players")"),
                mine: false
            )
            .id(id)
            .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)))
        }
    }

    /// `.imp-pop`: card surface, 28 heavy year (accent for yours, gold for the community), 15 / 13 text.
    private func popCard(year: Int, title: CheinCopy, detail: CheinCopy, mine: Bool) -> some View {
        HStack(spacing: 14) {
            Text(verbatim: "\(year)")
                .font(.chein(.title1, weight: .heavy))
                .tracking(-1)
                .monospacedDigit()
                .foregroundStyle(mine ? CheinColor.accent : G1BTone.gold)
            VStack(alignment: .leading, spacing: 0) {
                L01Text(title).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                L01Text(detail).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .shadow(color: .black.opacity(0.4), radius: 12, y: 8)
        .accessibilityElement(children: .combine)
    }

    /// `.imp-legend`: seal square · gold dot · gold ring square, 13 ink2.
    private var legend: some View {
        L01ImpactFlow(spacing: 18) {
            legendItem(CheinCopy(zh: "你的发现", en: "Your finds")) { G1BMemorySeal(size: 9, ring: false) }
            legendItem(CheinCopy(zh: "其他玩家", en: "Other players")) { Circle().fill(G1BTone.gold.opacity(0.7)).frame(width: 9, height: 9) }
            legendItem(CheinCopy(zh: "待确认", en: "Pending")) {
                CheinRadius.continuous(2).strokeBorder(G1BTone.gold, lineWidth: 1.5).frame(width: 9, height: 9)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func legendItem<Mark: View>(_ title: CheinCopy, @ViewBuilder mark: () -> Mark) -> some View {
        HStack(spacing: 6) {
            mark().accessibilityHidden(true)
            L01Text(title).font(.chein(.footnote, weight: .medium)).foregroundStyle(CheinColor.textSecondary)
        }
    }

    /// `上海的年轮`: `.r5-card` with gold community columns, your finds in accent, a two-line grid.
    private var histogram: some View {
        let mineCounts = decades.map { decade in mine.filter { $0.year >= decade && $0.year < decade + 10 }.count }
        let communityCounts = decades.map { decade in L01Fixtures.community.filter { $0.year >= decade && $0.year < decade + 10 }.count }
        let maxBar = max((0..<decades.count).map { communityCounts[$0] + mineCounts[$0] }.max() ?? 1, 1)
        let height: CGFloat = 96
        let top: CGFloat = 4
        return VStack(alignment: .leading, spacing: 0) {
            G1BSection(title: CheinCopy(zh: "上海的年轮", en: "Shanghai by decade"))
            VStack(spacing: 0) {
                HStack(alignment: .bottom, spacing: 5) {
                    ForEach(decades.indices, id: \.self) { i in
                        let total = CGFloat(communityCounts[i] + mineCounts[i]) / CGFloat(maxBar)
                        let mineShare = CGFloat(mineCounts[i]) / CGFloat(maxBar)
                        ZStack(alignment: .bottom) {
                            UnevenRoundedRectangle(cornerRadii: .init(topLeading: top, topTrailing: top), style: .continuous)
                                .fill(G1BTone.gold.opacity(0.38))
                                .frame(height: height * total)
                                .scaleEffect(x: 1, y: grown || reduce ? 1 : 0.001, anchor: .bottom)
                                .animation(reduce ? nil : CheinMotion.push.delay(Double(i) * L01ImpactTime.histStagger), value: grown)
                            if mineCounts[i] > 0 {
                                UnevenRoundedRectangle(cornerRadii: .init(topLeading: top, topTrailing: top), style: .continuous)
                                    .fill(CheinColor.accent)
                                    .frame(height: height * mineShare)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    }
                }
                .frame(height: height, alignment: .bottom)
                .background(alignment: .top) {
                    VStack(spacing: 0) {
                        Rectangle().fill(CheinColor.separator).frame(height: 1)
                        Spacer(minLength: 0)
                        Rectangle().fill(CheinColor.separator).frame(height: 1)
                        Spacer(minLength: 0)
                        Rectangle().fill(CheinColor.separator).frame(height: 1)
                    }
                }
                .accessibilityHidden(true)
                HStack(spacing: 5) {
                    ForEach(decades.indices, id: \.self) { i in
                        Text(verbatim: i % 3 == 0 ? "\(decades[i])" : "")
                            .font(.chein(.caption, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize()
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, CheinRadius.xs)
                .accessibilityHidden(true)
            }
            .padding(18)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.l))
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var contributions: some View {
        let confirmed = mine.filter(\.confirmed).count
        return VStack(alignment: .leading, spacing: 0) {
            G1BSection(
                title: CheinCopy(zh: "你的贡献", en: "Your finds"),
                link: mine.isEmpty ? nil : CheinCopy(zh: "\(confirmed) 个已确认", en: "\(confirmed) confirmed")
            )
            if mine.isEmpty {
                // `P.r5.empty`: seal 年, one line, one action
                VStack(spacing: CheinSpace.side) {
                    CheinSeal("年", size: 56, rotation: -6).accessibilityHidden(true)
                    L01Text(CheinCopy(zh: "还没有贡献年份", en: "No years found yet"))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01ImpactPill(title: CheinCopy(zh: "试试「老建筑年份线索」", en: "Try the building-year clue"), kind: .primary, tall: false) {
                        session.open(CheinLink.to("topic-detail"))
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, CheinSpace.titleToContent)
            } else {
                G1BList {
                    ForEach(mine) { building in yearRow(building) }
                }
            }
        }
    }

    /// `.r5-item`: building, date · status dot, the year as the trailing value.
    private func yearRow(_ building: L01Fixtures.Building) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                L01Text(building.name)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                HStack(spacing: 6) {
                    Circle()
                        .fill(building.confirmed ? CheinColor.success : CheinColor.warning)
                        .frame(width: 7, height: 7)
                    L01Text(building.confirmed ? CheinCopy(zh: "已上图", en: "On the map") : CheinCopy(zh: "待确认", en: "Pending"))
                    Text(verbatim: "·").foregroundStyle(CheinColor.textTertiary)
                    L01Text(building.found)
                }
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: "\(building.year)")
                .font(.chein(.title3, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: G1BMetrics.row)
        .accessibilityElement(children: .combine)
    }

    private var credits: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            G1BList {
                G1BRow(title: CheinCopy(zh: "贡献怎么被使用", en: "How finds are used"), action: { openHow() }) {
                    G1BIconTile(symbol: "info", tint: G1BTone.stoneTile)
                }
                G1BRow(
                    title: CheinCopy(zh: "署名方式", en: "Credit as"),
                    value: session.creditAnonymous ? CheinCopy(zh: "匿名", en: "Anonymous") : CheinCopy(zh: "探索者", en: "Explorer"),
                    action: {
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
                ) {
                    G1BIconTile(symbol: "person.fill", tint: G1BTone.stoneTile)
                }
                .cheinMenuSource()
            }
            G1BList {
                G1BRow(title: CheinCopy(zh: "撤回我的全部贡献", en: "Withdraw all my finds"), destructive: true, chevron: false, action: {
                    deck.ask = L01Ask(
                        title: CheinCopy(zh: "撤回全部贡献？", en: "Withdraw all contributions?"),
                        message: CheinCopy(zh: "已被其他玩家确认的年份会保留，但不再显示你的署名。", en: "Years other players have also confirmed will stay, but without your name."),
                        confirm: CheinCopy(zh: "撤回", en: "Withdraw"),
                        destructive: true
                    ) {
                        session.withdrawn = true
                        session.toast(CheinCopy(zh: "已撤回，地图会在几分钟内更新", en: "Withdrawn. The map will update in a few minutes"))
                    }
                })
            }
        }
        .padding(.top, CheinSpace.titleToContent + 4)
    }
}

/// `imp-how` sheet: how finds are used, as a key–value card (`P.r5.kv`).
struct G1BMemoryHowSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "贡献怎么被使用", en: "How finds are used"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                let rows: [(CheinCopy, CheinCopy)] = [
                    (CheinCopy(zh: "收录", en: "Collected"), CheinCopy(zh: "照片里读到的年份 + 建筑大致位置", en: "The year read from your photo + rough building location")),
                    (CheinCopy(zh: "确认", en: "Confirmed"), CheinCopy(zh: "2 位玩家拍到同一年份", en: "Two players photograph the same year")),
                    (CheinCopy(zh: "不收录", en: "Never collected"), CheinCopy(zh: "人脸、车牌、轨迹、账号", en: "Faces, plates, tracks, account")),
                    (CheinCopy(zh: "用途", en: "Use"), CheinCopy(zh: "免费开放，不出售，不做广告", en: "Free to all; never sold or used for ads")),
                    (CheinCopy(zh: "研究", en: "Research"), CheinCopy(zh: "研究使用会先通知你，可退出", en: "Research use is announced first; you can opt out")),
                ]
                ForEach(rows.indices, id: \.self) { i in
                    if i > 0 {
                        Rectangle().fill(CheinColor.separator).frame(height: 0.5).padding(.leading, 18)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        L01Text(rows[i].0)
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        L01Text(rows[i].1)
                            .fontWeight(.medium)
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.trailing)
                    }
                    .font(.chein(.subhead))
                    .padding(.horizontal, 18)
                    .padding(.vertical, CheinRadius.s)
                    .frame(minHeight: 52)
                    .accessibilityElement(children: .combine)
                }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .padding(.bottom, CheinSpace.titleToContent)
    }
}

// MARK: - safety-share

private struct L01SafetyAvatar: View {
    let contact: L01Fixtures.Contact
    let size: CGFloat

    private var fill: Color {
        switch contact.id {
        case "mom": CheinPaper.seal
        case "you": CheinColor.swipeMute
        case "lin": CheinColor.swipePin
        default: CheinColor.strong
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
                        // #B5577B rose: seal ink mixed toward the indigo swipe tone (no rose token in the kit)
                        if #available(iOS 18.0, *) {
                            Circle().fill(CheinPaper.seal)
                        } else {
                            Circle().fill(CheinPaper.seal)
                        }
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
    @Environment(\.cheinPushedPage) private var pushed
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @ScaledMetric(relativeTo: .largeTitle) private var countdownSize: CGFloat = 56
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
                if pushed {
                    // FRAME-STACK-29: a system push; the title goes into the system bar.
                    Color.clear.frame(height: 0).accessibilityHidden(true)
                        .l01SystemTitle(CheinCopy(zh: "夜行安全", en: "Night safety")) { EmptyView() }
                } else {
                    CheinBackButton { session.back() }
                        .padding(.leading, CheinRadius.xs)
                    L01Text(CheinCopy(zh: "夜行安全", en: "Night safety"))
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .accessibilityAddTraits(.isHeader)
                }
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
            .padding(.horizontal, CheinSpace.side)
            L01Text(durationNote)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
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
                    locked: true,
                    isOn: .constant(true)
                )
                L01ImpactDivider(inset: CheinSpace.side * 2 + CheinSpace.hit)
                L01SafetyToggleRow(
                    symbol: "battery.75percent",
                    title: CheinCopy(zh: "手机电量", en: "Phone battery"),
                    isOn: animated($session.seeBattery)
                )
                L01ImpactDivider(inset: CheinSpace.side * 2 + CheinSpace.hit)
                L01SafetyToggleRow(
                    symbol: "clock",
                    title: CheinCopy(zh: "预计到达时间", en: "Estimated arrival"),
                    isOn: animated($session.seeETA)
                )
            }
            if !noContacts {
                label(CheinCopy(zh: "\(contact.name.zh) 会收到", en: "\(contact.name.en) will receive"))
                bubble
            }
            L01ImpactPill(
                title: CheinCopy(zh: "开始共享", en: "Start sharing"),
                symbol: "location.north.fill",
                busy: starting,
                enabled: !noContacts,
                haptic: nil
            ) { start() }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 22)
            L01Text(CheinCopy(zh: "结束后 24 小时内删除路线", en: "Route deleted within 24 h of ending"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                .padding(.top, 10)
            sos
        }
    }

    private func animated(_ binding: Binding<Bool>) -> Binding<Bool> {
        Binding(
            get: { binding.wrappedValue },
            set: { next in withAnimation(reduce ? nil : CheinMotion.glass) { binding.wrappedValue = next } }
        )
    }

    /// `.sfy-head`: 52 pt jade badge with the shield, 22 bold 分享实时路线.
    private var head: some View {
        HStack(spacing: 14) {
            Image(systemName: "checkmark.shield.fill")
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: 52, height: 52)
                .background(CheinSealTone.tileJade, in: CheinRadius.continuous(CheinRadius.m))
                .accessibilityHidden(true)
            L01Text(CheinCopy(zh: "分享实时路线", en: "Share live route"))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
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
            // safety.js no-contacts: one 添加联系人 cell in a group
            L01ImpactGroup {
                L01SafetyCell(
                    symbol: "plus",
                    title: CheinCopy(zh: "添加联系人", en: "Add a contact"),
                    subtitle: CheinCopy(zh: "还没有可以分享的好友", en: "No one to share with yet")
                ) { session.open(CheinLink.to("im-new")) }
            }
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
        case 0: CheinCopy(zh: "到达外滩源后自动结束", en: "Ends automatically when you reach Rockbund")
        case 1: CheinCopy(zh: "1 小时后自动结束", en: "Ends automatically after 1 hour")
        default: CheinCopy(zh: "一直共享，直到你关闭；每过 1 小时会提醒你一次", en: "Keeps sharing until you turn it off — we'll remind you every hour")
        }
    }

    private var previewText: CheinCopy {
        var zh = "探索者 正在夜行，和你共享了实时路线。"
        var en = "Explorer is walking at night and shared their live route with you."
        if session.seeETA {
            zh += "预计 21:40 到达外滩源。"
            en += " Expected at Rockbund around 21:40."
        }
        if session.seeBattery {
            zh += "手机电量 64%。"
            en += " Battery 64%."
        }
        return CheinCopy(zh: zh, en: en)
    }

    /// `.sfy-prev`: 32 pt avatar + `.r5-quote` bubble (card2, 18 / 6 corners).
    private var bubble: some View {
        let bubbleShape = UnevenRoundedRectangle(
            cornerRadii: .init(topLeading: 18, bottomLeading: 6, bottomTrailing: 18, topTrailing: 18),
            style: .continuous
        )
        return HStack(alignment: .bottom, spacing: 10) {
            L01SafetyAvatar(contact: contact, size: 32)
                .id(contact.id)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            L01Text(previewText)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, 14)
                .background(CheinColor.raised, in: bubbleShape)
        }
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
                    L01Text(CheinCopy(zh: "2 分钟前看过", en: "Viewed 2 min ago"))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            remain.padding(.top, CheinRadius.s + 2)
            L01ImpactFlow(spacing: CheinSpace.side) {
                chip("point.topleft.down.curvedto.point.bottomright.up", CheinCopy(zh: "实时路线", en: "Live route"))
                if session.seeBattery { chip("battery.75percent", CheinCopy(zh: "手机电量", en: "Phone battery")) }
                if session.seeETA { chip("clock", CheinCopy(zh: "预计到达", en: "ETA")) }
            }
            .padding(.top, CheinRadius.s)
        }
        .padding(CheinSpace.side + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        // `.sfy-live-card`: plain card, 26 radius
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.l))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs / 2)
        .accessibilityElement(children: .combine)
    }

    /// `P.r5.badge('#5FC2A4', …)`: jade dot + 13 pt word.
    private func chip(_ symbol: String, _ title: CheinCopy) -> some View {
        HStack(spacing: 5) {
            Circle().fill(CheinColor.success).frame(width: 7, height: 7).accessibilityHidden(true)
            L01Text(title)
        }
        .font(.chein(.footnote, weight: .medium))
        .foregroundStyle(CheinColor.textSecondary)
    }

    @ViewBuilder
    private var remain: some View {
        switch session.safetyDur {
        case 0:
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs - 2) {
                L01Text(CheinCopy(zh: "到达外滩源", en: "Until you reach Rockbund"))
                    .font(.chein(.title2, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(CheinCopy(zh: "后自动结束", en: "then it ends"))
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

    /// `sosHtml`: 紧急情况 · one destructive 拨打 110 cell.
    private var sos: some View {
        VStack(alignment: .leading, spacing: 0) {
            label(CheinCopy(zh: "紧急情况", en: "Emergency"))
            L01ImpactGroup {
                L01SafetyCell(symbol: "phone.fill", title: CheinCopy(zh: "拨打 110", en: "Call 110"), accessory: .none, destructive: true) {
                    deck.ask = L01Ask(
                        title: CheinCopy(zh: "拨打 110？", en: "Call 110?"),
                        message: CheinCopy(zh: "通话时，实时路线继续分享给已选的朋友。", en: "During the call, your live route keeps being shared with the friend you chose."),
                        confirm: CheinCopy(zh: "拨打 110", en: "Call 110"),
                        destructive: true
                    ) {
                        session.toast(CheinCopy(zh: "正在呼叫 110", en: "Calling 110"))
                    }
                }
            }
        }
    }

    private var footLinks: some View {
        VStack(alignment: .leading, spacing: 0) {
            label(CheinCopy(zh: "更多", en: "More"))
            L01ImpactGroup {
                L01SafetyCell(symbol: "eye.slash", title: CheinCopy(zh: "附近可见与位置模糊", en: "Nearby visibility & location blur")) {
                    session.open(CheinLink.to("privacy-nearby"))
                }
                L01SafetyCell(symbol: "nosign", title: CheinCopy(zh: "黑名单", en: "Blocked")) {
                    session.open(CheinLink.to("blocked-users"))
                }
                if L01Live.helpEntryOpen("report-list") {
                    L01SafetyCell(symbol: "flag.fill", title: CheinCopy(zh: "我的举报", en: "My reports")) {
                        session.open(CheinLink.to("report-list"))
                    }
                }
            }
        }
    }
}

// MARK: - privacy-nearby

struct PrivacyNearbyPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var pickTicks = 0
    @StateObject private var deck = L01Deck()

    private let who: [CheinCopy] = [
        CheinCopy(zh: "没有人", en: "Nobody"),
        CheinCopy(zh: "互相关注的好友", en: "Mutual follows"),
        CheinCopy(zh: "同俱乐部成员", en: "Club members")
    ]

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                L01PushedHeader(title: CheinCopy(zh: "附近可见", en: "Nearby visibility"))
                if state == "signed-out" {
                    L01SignedOut(detail: CheinCopy(zh: "登录后管理谁能在附近看到你", en: "Sign in to choose who can see you nearby"))
                } else {
                    content
                }
            }
        }
        .accessibilityHidden(!deck.cards.isEmpty)
        .overlay { L01DeckHost(deck: deck) }
        .cheinHaptic(.light, trigger: pickTicks)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            // `.sfy-intro`: one 15 pt ink2 line under the large title
            L01Text(CheinCopy(zh: "默认不出现在「附近的局」", en: "Hidden from Nearby games by default"))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinFormMetrics.titleToSubtitle)
                .padding(.bottom, CheinSpace.side)
            HStack(spacing: CheinRadius.xs) {
                fuzzTile(real: true)
                fuzzTile(real: false)
            }
            .padding(.horizontal, CheinSpace.side)
            .animation(reduce ? nil : CheinMotion.pop, value: session.nearbyWho == 0)
            L01Text(CheinCopy(zh: "范围随机偏移 · 每 15 分钟更新", en: "Randomly offset · updates every 15 min"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .padding(.horizontal, CheinSpace.side + CheinSpace.side + 4)
                .padding(.top, 10)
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
                    subtitle: CheinCopy(zh: "21:00 – 06:00", en: "21:00 – 06:00"),
                    isOn: toasting(\.hideNight)
                )
                L01ImpactDivider(inset: CheinSpace.side + CheinRadius.xs / 4)
                L01SafetyToggleRow(
                    title: CheinCopy(zh: "漫游时一律隐藏", en: "Always hide while roaming"),
                    subtitle: CheinCopy(zh: "任何时间", en: "Any time"),
                    isOn: toasting(\.hideRoam)
                )
                L01ImpactDivider(inset: CheinSpace.side + CheinRadius.xs / 4)
                L01SafetyCell(
                    symbol: "checkmark.shield.fill",
                    title: CheinCopy(zh: "分享实时路线给朋友", en: "Share your live route with a friend")
                ) { session.open(CheinLink.to("safety-share")) }
            }
            L01ImpactGroupTitle(title: CheinCopy(zh: "举报与拉黑", en: "Report & block"))
            L01ImpactGroup {
                L01SafetyCell(symbol: "nosign", title: CheinCopy(zh: "黑名单", en: "Blocked")) { session.open(CheinLink.to("blocked-users")) }
                L01ImpactDivider(inset: CheinSpace.side * 2 + 36)
                if L01Live.helpEntryOpen("report-list") {
                    L01SafetyCell(symbol: "flag.fill", title: CheinCopy(zh: "我的举报", en: "My reports")) { session.open(CheinLink.to("report-list")) }
                    L01ImpactDivider(inset: CheinSpace.side * 2 + 36)
                }
                L01SafetyCell(symbol: "info", title: CheinCopy(zh: "拉黑与举报规则", en: "Block and report rules")) { deck.present(G1BRulesSheet()) }
            }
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

    /// `.sfy-who .cell`: title only, accent check on the chosen row (radio group).
    private func whoRow(_ index: Int) -> some View {
        let on = session.nearbyWho == index
        return Button { pick(index) } label: {
            HStack(spacing: CheinSpace.side) {
                L01Text(who[index])
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "checkmark")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.accent)
                    .opacity(on ? 1 : 0)
                    .animation(reduce ? nil : CheinMotion.glass, value: on)
                    .accessibilityHidden(true)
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
                    .background(CheinColor.ground.opacity(0.42)) // `.hide`: the map stays readable through the blur (reference)
                    .background(.ultraThinMaterial)
                    .transition(.opacity)
                }
                if real {
                    Circle()
                        .fill(CheinPaper.discBlue.opacity(0.22))
                        .frame(width: CheinRadius.m * 2, height: CheinRadius.m * 2)
                        .position(pin)
                    Circle()
                        .fill(CheinPaper.discBlue)
                        .overlay(Circle().strokeBorder(CheinColor.primaryFill, lineWidth: 3))
                        .frame(width: CheinRadius.m + 2, height: CheinRadius.m + 2)
                        .shadow(color: CheinColor.ground.opacity(0.5), radius: 3, y: 2)
                        .position(pin)
                } else {
                    Circle()
                        .strokeBorder(CheinColor.textPrimary.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                        .frame(width: CheinRadius.s - 2, height: CheinRadius.s - 2)
                        .opacity(hidden ? 0 : 1)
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
                L01Text(real ? CheinCopy(zh: "你看到的", en: "You see") : CheinCopy(zh: "别人看到的", en: "Others see"))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(hidden ? CheinColor.textTertiary : CheinColor.textPrimary)
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.bottom, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            }
        }
        .aspectRatio(1 / 1.08, contentMode: .fit)
        .clipShape(CheinRadius.continuous(22))
        .accessibilityElement(children: .combine)
    }
}

/// `sfy-rules` sheet: 拉黑 / 举报 as two key–value cards (`P.r5.kv`).
struct G1BRulesSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01Text(CheinCopy(zh: "拉黑与举报规则", en: "Block and report rules"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .accessibilityAddTraits(.isHeader)
            group(CheinCopy(zh: "拉黑", en: "Block"), [
                (CheinCopy(zh: "附近", en: "Nearby"), CheinCopy(zh: "对方看不到你", en: "They can't see you")),
                (CheinCopy(zh: "帖文与组局", en: "Posts and games"), CheinCopy(zh: "对方看不到", en: "Hidden from them")),
                (CheinCopy(zh: "私信", en: "Messages"), CheinCopy(zh: "对方不能私信你", en: "They can't message you")),
                (CheinCopy(zh: "通知", en: "Notice"), CheinCopy(zh: "对方不会收到", en: "They aren't notified")),
            ])
            group(CheinCopy(zh: "举报", en: "Report"), [
                (CheinCopy(zh: "入口", en: "Where"), CheinCopy(zh: "主页、消息或附近的局里长按", en: "Long-press on a profile, message or Nearby game")),
                (CheinCopy(zh: "处理", en: "Handled"), CheinCopy(zh: "24 小时内", en: "Within 24 hours")),
                (CheinCopy(zh: "匿名", en: "Anonymous"), CheinCopy(zh: "对方看不到是谁举报", en: "They can't see who reported")),
                (CheinCopy(zh: "紧急情况", en: "Emergency"), CheinCopy(zh: "直接拨打 110", en: "Call 110 directly")),
            ])
        }
        .padding(.bottom, CheinSpace.titleToContent)
    }

    private func group(_ title: CheinCopy, _ rows: [(CheinCopy, CheinCopy)]) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L01Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side + 4)
                .padding(.top, CheinSpace.side)
            VStack(spacing: 0) {
                ForEach(rows.indices, id: \.self) { i in
                    if i > 0 {
                        Rectangle().fill(CheinColor.separator).frame(height: 0.5).padding(.leading, 18)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        L01Text(rows[i].0)
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        L01Text(rows[i].1)
                            .fontWeight(.medium)
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.trailing)
                    }
                    .font(.chein(.subhead))
                    .padding(.horizontal, 18)
                    .padding(.vertical, CheinRadius.s)
                    .frame(minHeight: 52)
                    .accessibilityElement(children: .combine)
                }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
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
