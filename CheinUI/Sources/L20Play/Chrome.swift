import CheinDesign
import SwiftUI

// Token stand-ins, called out for the lane:
// Explore purple, orient orange, monopoly red and roam teal have no tokens — accent, warning, destructive, success.
// Stamp red #C8102E uses sealInk. Gold medal uses warning.
// Gaps of 6–14 use cardGap. Gameplay cards use the 22pt card radius.
// Seal hold is 0.6s (prototype). CheinDesign has springs, not a duration token.
// Foil tear and the large-title glide use CheinMotion.pop / push.
// The too-far Directions control is primary text. The prototype link was blue.
// Monopoly, fog and orienteering are CheinLink destinations, not screens in this lane.

enum Ink {
    case primary, secondary, tertiary, success, warning, destructive, inverse, accent
    var color: Color {
        switch self {
        case .primary: CheinColor.textPrimary
        case .secondary: CheinColor.textSecondary
        case .tertiary: CheinColor.textTertiary
        case .success: CheinColor.success
        case .warning: CheinColor.warning
        case .destructive: CheinColor.destructive
        case .inverse: CheinColor.primaryText
        case .accent: CheinColor.accent
        }
    }
}

enum L20Open {
    static func outcome(for id: String) -> String {
        switch id {
        case "login": return "已打开登录"
        case "play-session": return "已打开这一局"
        case "channel-chat": return "已打开队伍频道"
        case "leaderboard": return "已打开排行榜"
        case "roam-start": return "已打开城市漫游"
        case "roam-history": return "已打开漫游记录"
        case "roam-passport": return "已打开漫游护照"
        case "theme-picker": return "已打开全部主题"
        case "topic-list": return "已打开主题列表"
        case "orienteering": return "已打开计分定向"
        case "monopoly": return "已打开城市大富翁"
        case "citynode-code": return "已打开核销码"
        case "journey-report": return "已打开旅程手记"
        case "order-detail": return "已打开订单"
        case "topic-pricing": return "已打开权益包"
        case "refund": return "已打开退款"
        case "city-stamp": return "已打开城市签"
        case "badges": return "已打开徽章墙"
        case "home": return "已回到首页"
        case "post-compose": return "已打开发帖"
        default: return "已打开下一页"
        }
    }
}

enum L20Dialog: Identifiable {
    case merchantArrive
    case merchantConsent
    case withdrawAuth
    case unlockChapter
    case endSession
    case cancelBooking
    case waiveCancel
    case swapShop(String)

    var id: String {
        switch self {
        case .merchantArrive: return "arrive"
        case .merchantConsent: return "consent"
        case .withdrawAuth: return "withdraw"
        case .unlockChapter: return "unlock"
        case .endSession: return "end"
        case .cancelBooking: return "cancel"
        case .waiveCancel: return "waive"
        case .swapShop(let name): return "swap-\(name)"
        }
    }
}

enum L20Sheet: Identifiable, Equatable {
    case share
    case appeal
    case whyArrive
    case appealPhoto
    case broadcast
    case releaseStops
    case kitIndex
    case merchantGame
    case merchantTask
    case merchantMore
    case merchantCode
    case merchantRate
    case feTools
    case feRules
    case feCode
    case poster
    case hubRules(String)
    case orientPick
    case exploreDate
    case exploreSwap
    case exploreReview
    case exploreRefund
    case reserveActions

    var id: String {
        switch self {
        case .share: return "share"
        case .appeal: return "appeal"
        case .whyArrive: return "why"
        case .appealPhoto: return "appeal-photo"
        case .broadcast: return "broadcast"
        case .releaseStops: return "release"
        case .kitIndex: return "kits"
        case .merchantGame: return "game"
        case .merchantTask: return "task"
        case .merchantMore: return "more"
        case .merchantCode: return "code"
        case .merchantRate: return "rate"
        case .feTools: return "fe-tools"
        case .feRules: return "fe-rules"
        case .feCode: return "fe-code"
        case .poster: return "poster"
        case .hubRules(let mode): return "rules-\(mode)"
        case .orientPick: return "orient"
        case .exploreDate: return "date"
        case .exploreSwap: return "swap"
        case .exploreReview: return "review"
        case .exploreRefund: return "refund"
        case .reserveActions: return "reserve-actions"
        }
    }
}

final class L20Session: ObservableObject {
    @Published var pageID: String
    @Published var state: String
    @Published var outcome: CheinCopy?
    @Published var sheet: L20Sheet?
    @Published var dialog: L20Dialog?
    @Published var heroID: String?
    @Published var link: String
    @Published var shopID = 0
    @Published var released: Set<Int> = [0, 1, 2]
    @Published var doneNodes: Set<String> = ["n4"]
    @Published var hideEnds = true
    @Published var reserveStore = 0
    @Published var reserveDate = "12月14日 周六"
    @Published var reserveTime = "14:00"
    @Published var sensorDone: Set<String> = []
    @Published var appealText = "我在老码头门口，手机定位漂到了江边。"
    @Published var broadcastText = "19:50 在老码头 3 号门集合，等齐了一起开第四章。"
    @Published var reviewText = ""
    @Published var reviewStars = 0
    @Published var pendingLeft = 5
    @Published var verified: Set<String> = ["老周", "阿柚", "探索者"]
    @Published var chapterUnlocked = false
    @Published var roundStarted = true
    @Published var posterStyle = 0

    private var stack: [(String, String)] = []

    init(pageID: String, state: String) {
        self.pageID = pageID
        self.state = state
        self.link = CheinLink.to(pageID)
        apply(state)
    }

    var shop: ShopSpot { Shops.all[min(max(shopID, 0), Shops.all.count - 1)] }

    func report(_ zh: String) { outcome = L20Copy.s(zh) }
    func report(_ copy: CheinCopy) { outcome = copy }

    func setState(_ next: String) {
        state = next
        apply(next)
    }

    func open(_ id: String, state next: String? = nil, outcome zh: String? = nil) {
        link = CheinLink.to(id)
        if L20Play.pages.contains(where: { $0.id == id }) {
            stack.append((pageID, state))
            pageID = id
            let resolved = next ?? L20Play.pages.first { $0.id == id }?.states.first ?? "normal"
            state = resolved
            sheet = nil
            heroID = nil
            dialog = nil
            apply(resolved)
            if let zh { report(zh) }
        } else {
            report(zh ?? L20Open.outcome(for: id))
        }
    }

    func back() {
        sheet = nil
        heroID = nil
        dialog = nil
        if let prev = stack.popLast() {
            pageID = prev.0
            state = prev.1
            link = CheinLink.to(pageID)
        } else {
            report("已返回")
        }
    }

    func perform(_ item: L20Dialog) {
        dialog = nil
        switch item {
        case .merchantArrive:
            setState("arrived")
            report("已确认到店")
        case .merchantConsent:
            sheet = .merchantCode
        case .withdrawAuth:
            report("已撤回当前门店授权")
        case .unlockChapter:
            chapterUnlocked = true
            report("第四章已对全队解锁")
        case .endSession:
            setState("settled")
        case .cancelBooking:
            setState("pending")
        case .waiveCancel:
            report("已豁免取消")
        case .swapShop:
            sheet = nil
            report("已更换商家")
        }
    }

    private func apply(_ next: String) {
        switch (pageID, next) {
        case ("fe-play", "all-done"):
            doneNodes = Set(ExplorePack.nodes.map(\.id))
            heroID = nil
        case ("fe-play", "expired"):
            doneNodes = ["n1", "n4"]
            heroID = nil
        case ("fe-play", "station-done"):
            doneNodes.insert("n1")
            heroID = "n1"
        case ("fe-play", "station"):
            heroID = "n1"
        case ("fe-play", "pack"), ("fe-play", "dealt"), ("fe-play", "offline"), ("fe-play", "loading"), ("fe-play", "empty"), ("fe-play", "signed-out"):
            if next != "expired" { doneNodes = ["n4"] }
            heroID = nil
        case ("play-lead", "broadcast"):
            sheet = .broadcast
        case ("play-lead", "not-started"):
            roundStarted = false
        case ("play-lead", "leader"):
            roundStarted = true
        default:
            break
        }
    }
}

struct PlayScrollKey: PreferenceKey {
    static var defaultValue: CGFloat = .zero
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

enum PlayTrail {
    case filter, scan, chat, rank, tools
}

struct Txt: View {
    @Environment(\.cheinLang) private var lang
    let copy: CheinCopy
    var style: CheinTextStyle = .body
    var weight: Font.Weight?
    var role: Ink = .primary
    var align: TextAlignment = .leading

    init(_ zh: String, en: String? = nil, style: CheinTextStyle = .body, weight: Font.Weight? = nil, role: Ink = .primary, align: TextAlignment = .leading) {
        self.copy = en == nil ? L20Copy.s(zh) : L20Copy.both(zh, en ?? zh)
        self.style = style
        self.weight = weight
        self.role = role
        self.align = align
    }

    init(copy: CheinCopy, style: CheinTextStyle = .body, weight: Font.Weight? = nil, role: Ink = .primary, align: TextAlignment = .leading) {
        self.copy = copy
        self.style = style
        self.weight = weight
        self.role = role
        self.align = align
    }

    @ViewBuilder var body: some View {
        Text(copy.text(lang))
            .font(.chein(style, weight: weight))
            .foregroundStyle(role.color)
            .multilineTextAlignment(align)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct PButton: View {
    @Environment(\.cheinLang) private var lang
    let zh: String
    var en: String?
    var kind: CheinButton.Kind = .primary
    var enabled: Bool = true
    var reason: String?
    var haptic: CheinHaptic = .medium
    let action: () -> Void

    init(_ zh: String, en: String? = nil, kind: CheinButton.Kind = .primary, enabled: Bool = true, reason: String? = nil, haptic: CheinHaptic = .medium, action: @escaping () -> Void) {
        self.zh = zh
        self.en = en
        self.kind = kind
        self.enabled = enabled
        self.reason = reason
        self.haptic = haptic
        self.action = action
    }

    @ViewBuilder var body: some View {
        CheinButton(
            (en == nil ? L20Copy.s(zh) : L20Copy.both(zh, en ?? zh)).text(lang),
            kind: kind,
            enabled: enabled,
            disabledReason: reason.map { L20Copy.s($0).text(lang) },
            haptic: haptic,
            action: action
        )
    }
}

struct GateButton: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    let title: String
    let ready: Bool
    let missing: String
    var haptic: CheinHaptic = .medium
    let action: () -> Void

    @ViewBuilder var body: some View {
        ZStack(alignment: .top) {
            CheinButton(
                L20Copy.s(title).text(lang),
                enabled: ready,
                disabledReason: ready ? nil : L20Copy.s(missing).text(lang),
                haptic: haptic,
                action: action
            )
            .accessibilityHint(Text(ready ? "" : L20Copy.s(missing).text(lang)))
            if !ready {
                Color.clear
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .contentShape(Rectangle())
                    .onTapGesture { session.report(missing) }
                    .accessibilityLabel(Text(L20Copy.s(missing).text(lang)))
            }
        }
    }
}

struct DangerButton: View {
    @Environment(\.cheinLang) private var lang
    let zh: String
    let action: () -> Void
    @State private var taps = 0

    @ViewBuilder var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(L20Copy.s(zh).text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.destructive, in: Capsule())
        }
        .buttonStyle(.plain)
        .cheinHaptic(.warning, trigger: taps)
    }
}

struct Tap<Label: View>: View {
    let action: () -> Void
    var haptic: CheinHaptic = .light
    @ViewBuilder var label: () -> Label
    @State private var taps = 0

    @ViewBuilder var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            label()
        }
        .buttonStyle(.plain)
        .cheinHaptic(haptic, trigger: taps)
    }
}

struct SealHold: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    let title: String
    let done: String
    let action: () -> Void
    @State private var holding = false
    @State private var taps = 0
    @State private var armed = false

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(L20Copy.s(title).text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Capsule())
                .opacity(holding ? 1 : 1)
                .animation(CheinMotion.press, value: holding)
                .contentShape(Capsule())
                .gesture(
                    LongPressGesture(minimumDuration: 0.6)
                        .onEnded { _ in
                            taps += 1
                            armed = true
                            session.report(done)
                            action()
                        }
                )
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in holding = true }
                        .onEnded { _ in
                            let was = holding
                            holding = false
                            if was && !armed {
                                session.report("按住盖印才会落下")
                            }
                            armed = false
                        }
                )
                .accessibilityLabel(Text(L20Copy.s(title).text(lang)))
                .accessibilityHint(Text(L20Copy.s("按住盖印才会落下").text(lang)))
            .cheinHaptic(.heavy, trigger: taps)
        }
    }
}

struct PlayCard<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            content()
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}

struct KV: View {
    let key: String
    let value: String
    var valueEn: String?

    @ViewBuilder var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.cardGap) {
            Txt(key, role: .secondary)
            Spacer(minLength: CheinSpace.side)
            Txt(value, en: valueEn, weight: .semibold, align: .trailing)
        }
        .frame(minHeight: CheinHit.minimum)
    }
}

struct Banner: View {
    let zh: String
    var en: String?
    var role: Ink = .warning
    var system: String = "exclamationmark.triangle"

    @ViewBuilder var body: some View {
        HStack(alignment: .top, spacing: CheinSpace.cardGap) {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(role.color)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            Txt(zh, en: en, style: .subhead, role: role)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
        .accessibilityElement(children: .combine)
    }
}

struct StateBox: View {
    let system: String
    let title: String
    var detail: String?
    var action: String?
    var go: (() -> Void)?

    @ViewBuilder var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            Image(systemName: system)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            Txt(title, style: .title3, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            if let detail {
                Txt(detail, role: .secondary, align: .center)
                    .frame(maxWidth: .infinity)
            }
            if let action, let go {
                PButton(action, action: go)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
        .padding(.top, CheinSpace.sectionTop)
    }
}

struct SkeletonBlock: View {
    @Environment(\.cheinLang) private var lang
    var rows: Int = 4
    @ViewBuilder var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            ForEach(0..<rows, id: \.self) { _ in
                CheinRadius.continuous(CheinRadius.m)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.rowHeight)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(Text(L20Copy.s("正在加载").text(lang)))
    }
}

struct FixtureCode: View {
    @ViewBuilder var body: some View {
        Canvas { context, size in
            let n: CGFloat = 7
            let cell = size.width / n
            let ink = GraphicsContext.Shading.color(CheinColor.primaryText)
            let on: Set<Int> = [0, 1, 2, 3, 4, 5, 6, 7, 13, 14, 20, 21, 27, 28, 34, 35, 36, 37, 38, 39, 40, 41, 42, 10, 16, 18, 22, 24, 30]
            for i in on {
                let row = CGFloat(i / 7)
                let col = CGFloat(i % 7)
                let rect = CGRect(x: col * cell, y: row * cell, width: cell, height: cell)
                context.fill(Path(rect), with: ink)
            }
        }
        .padding(CheinSpace.side)
        .frame(width: PlayMeasure.code, height: PlayMeasure.code)
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
    }
}

struct Flow: Layout {
    var spacing: CGFloat = CheinSpace.cardGap

    #if os(Linux)
    init(spacing: CGFloat = CheinSpace.cardGap, @ViewBuilder content: () -> some View) {
        self.spacing = spacing
    }
    #endif

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .zero
        let child = width > 0 ? ProposedViewSize(width: width, height: nil) : ProposedViewSize.unspecified
        var x: CGFloat = .zero
        var y: CGFloat = .zero
        var row: CGFloat = .zero
        for view in subviews {
            let size = view.sizeThatFits(child)
            if x > .zero, x + size.width > width {
                x = .zero
                y += row + spacing
                row = .zero
            }
            row = max(row, size.height)
            x += size.width + spacing
        }
        return CGSize(width: width, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let child = ProposedViewSize(width: bounds.width, height: nil)
        var x = bounds.minX
        var y = bounds.minY
        var row: CGFloat = .zero
        for view in subviews {
            let size = view.sizeThatFits(child)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += row + spacing
                row = .zero
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
            row = max(row, size.height)
            x += size.width + spacing
        }
    }
}

struct PlayNav: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    var title: String?
    var trailing: PlayTrail?
    var showTitle: Bool = true

    @ViewBuilder var body: some View {
        HStack(spacing: 0) {
            CheinBackButton { session.back() }
            Spacer(minLength: 0)
            if showTitle, let title {
                Text(L20Copy.s(title).text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            trail
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinHit.minimum)
    }

    @ViewBuilder private var trail: some View {
        switch trailing {
        case .filter:
            icon("line.3.horizontal.decrease", "切换玩法") { session.sheet = .kitIndex }
        case .scan:
            icon("qrcode.viewfinder", "扫码到达") { session.open("play-scan") }
        case .chat:
            icon("bubble.left", "队伍频道") { session.open("channel-chat") }
        case .rank:
            icon("medal", "排行榜") { session.open("leaderboard") }
        case .tools:
            icon("ellipsis", "游玩工具") { session.sheet = .feTools }
        case nil:
            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
    }

    private func icon(_ system: String, _ label: String, action: @escaping () -> Void) -> some View {
        Tap(action: action, haptic: .selection) {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(L20Copy.s(label).text(lang)))
    }
}

struct PlayScreen<Content: View, Bottom: View>: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    var navTitle: String?
    var largeTitle: String?
    var trailing: PlayTrail?
    private let content: Content
    private let bottom: Bottom
    @State private var collapsed = false

    init(navTitle: String? = nil, largeTitle: String? = nil, trailing: PlayTrail? = nil, @ViewBuilder content: () -> Content, @ViewBuilder bottom: () -> Bottom) {
        self.navTitle = navTitle
        self.largeTitle = largeTitle
        self.trailing = trailing
        self.content = content()
        self.bottom = bottom()
    }

    @ViewBuilder var body: some View {
        VStack(spacing: 0) {
            PlayNav(title: navTitle ?? largeTitle, trailing: trailing, showTitle: largeTitle == nil || collapsed)
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: PlayScrollKey.self,
                            value: proxy.frame(in: .named("play-scroll")).minY
                        )
                    }
                    .frame(height: 0)
                    if let largeTitle, !collapsed {
                        Text(L20Copy.s(largeTitle).text(lang))
                            .font(.chein(.largeTitle, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.bottom, CheinSpace.titleToContent)
                    }
                    content
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .coordinateSpace(name: "play-scroll")
            .onPreferenceChange(PlayScrollKey.self) { y in
                let next = y < 0
                if next != collapsed {
                    withAnimation(CheinMotion.push) { collapsed = next }
                }
            }
            bottom
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
                .background(CheinColor.ground)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground.ignoresSafeArea())
    }
}

extension PlayScreen where Bottom == EmptyView {
    init(navTitle: String? = nil, largeTitle: String? = nil, trailing: PlayTrail? = nil, @ViewBuilder content: () -> Content) {
        self.init(navTitle: navTitle, largeTitle: largeTitle, trailing: trailing, content: content, bottom: { EmptyView() })
    }
}

struct OutcomeToast: View {
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        if let outcome = session.outcome {
            Tap(action: { session.outcome = nil }, haptic: .selection) {
                Txt(copy: outcome, style: .subhead, weight: .semibold, align: .center)
                    .frame(maxWidth: .infinity)
                    .padding(CheinSpace.side)
                    .background(.ultraThinMaterial, in: Capsule())
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
            .accessibilityAddTraits(.isStaticText)
        }
    }
}

struct SheetScaffold<Content: View>: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    let title: String
    var complete: Bool?
    var missing: String = ""
    var onConfirm: (() -> Void)?
    @ViewBuilder var content: () -> Content

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(spacing: 0) {
                CheinGlassClose { session.sheet = nil }
                Spacer(minLength: 0)
                Text(L20Copy.s(title).text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let onConfirm, let complete {
                    CheinFormConfirm(isComplete: complete, missing: L20Copy.s(missing).text(lang), action: onConfirm)
                } else {
                    Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    content()
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground.ignoresSafeArea())
        .overlay(alignment: .bottom) { OutcomeToast() }
    }
}

struct ShareSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session

    private let items: [(String, String, String)] = [
        ("bubble.left", "微信好友", "已发送给微信好友"),
        ("sparkles", "朋友圈", "已分享到朋友圈"),
        ("link", "复制链接", "已复制链接"),
        ("photo", "生成海报", "海报已生成，长按可保存"),
        ("square.and.arrow.down", "保存图片", "已保存到相册")
    ]

    @ViewBuilder var body: some View {
        SheetScaffold(title: "分享") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                    ForEach(items, id: \.1) { icon, label, result in
                        Tap(action: { session.report(result) }, haptic: .success) {
                            VStack(spacing: CheinSpace.cardGap) {
                                Image(systemName: icon)
                                    .font(.chein(.body, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    .background(.ultraThinMaterial, in: Circle())
                                Txt(label, style: .caption, role: .secondary, align: .center)
                                    .frame(minWidth: CheinHit.minimum)
                            }
                        }
                        .accessibilityLabel(Text(L20Copy.s(label).text(lang)))
                    }
                }
            }
        }
    }
}

struct DialogCard: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    let dialog: L20Dialog

    @ViewBuilder var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
            VStack(spacing: CheinSpace.cardGap) {
                Txt(title, style: .title3, weight: .bold, align: .center)
                    .frame(maxWidth: .infinity)
                if let message {
                    Txt(message, role: .secondary, align: .center)
                        .frame(maxWidth: .infinity)
                }
                if destructive {
                    DangerButton(zh: confirm) { session.perform(dialog) }
                } else {
                    PButton(confirm, haptic: .success) { session.perform(dialog) }
                }
                PButton("取消", kind: .secondary, haptic: .light) { session.dialog = nil }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(CheinSpace.side)
        }
        .accessibilityAddTraits(.isModal)
    }

    private var title: String {
        switch dialog {
        case .merchantArrive: return "用一次位置确认你到店了"
        case .merchantConsent: return "仅授权当前门店"
        case .withdrawAuth: return "撤回授权？"
        case .unlockChapter: return "为全队解锁第四章？"
        case .endSession: return "结束这一局？"
        case .cancelBooking: return "确认取消预约？"
        case .waiveCancel: return "使用本月豁免取消预约？"
        case .swapShop: return "更换商家？"
        }
    }

    private var message: String? {
        switch dialog {
        case .merchantArrive: return nil
        case .merchantConsent:
            return "为现场叫号与核销，同意向「\(session.shop.name)」提供你的姓名、头像、到店/核销状态和报名手机号。不会授权其他门店，可随时撤回。"
        case .withdrawAuth: return "已撤回当前门店授权，门店名单将不再显示你"
        case .unlockChapter: return "还有 1 人没到老码头。解锁后他也能直接看到第四章。"
        case .endSession: return "全队计时停下，按当前进度结算，不能撤回。"
        case .cancelBooking: return "当前可免费取消，不扣本次权益。"
        case .waiveCancel: return "将使用 2026-12 月的免费取消机会（每月一次）。"
        case .swapShop(let name): return "改选\(name)，有效期不变。"
        }
    }

    private var confirm: String {
        switch dialog {
        case .merchantArrive: return "确认位置"
        case .merchantConsent: return "同意并继续"
        case .withdrawAuth: return "撤回"
        case .unlockChapter: return "解锁"
        case .endSession: return "结束并结算"
        case .cancelBooking: return "取消预约"
        case .waiveCancel: return "使用"
        case .swapShop: return "确定更换"
        }
    }

    private var destructive: Bool {
        switch dialog {
        case .withdrawAuth, .endSession, .cancelBooking: return true
        default: return false
        }
    }
}

struct LeadBroadcastSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    private let presets = ["集合了，快到老码头", "下一章开了", "注意安全，靠右走", "十分钟后结束"]

    @ViewBuilder var body: some View {
        SheetScaffold(title: "广播给全队") {
            Flow {
                ForEach(presets, id: \.self) { line in
                    CheinChip(L20Copy.s(line).text(lang), isOn: session.broadcastText == line) {
                        session.broadcastText = line
                    }
                }
            }
            Txt("内容", style: .footnote, weight: .semibold, role: .secondary)
            NoteField(prompt: "例如：19:50 在老码头 3 号门集合", text: $session.broadcastText, minHeight: CheinSpace.fieldHeight * 2)
            PButton("发送广播", haptic: .success) {
                session.sheet = nil
                session.report("已广播 · 4 人收到")
            }
        }
    }
}

struct L20SheetHost: View {
    @EnvironmentObject private var session: L20Session
    let sheet: L20Sheet

    @ViewBuilder var body: some View {
        Group {
            switch sheet {
            case .share: ShareSheet()
            case .appeal: AppealSheet()
            case .whyArrive: WhyArriveSheet()
            case .appealPhoto: AppealPhotoSheet()
            case .broadcast: LeadBroadcastSheet()
            case .releaseStops: ReleaseSheet()
            case .kitIndex: KitIndexSheet()
            case .merchantGame: MerchantGameSheet()
            case .merchantTask: MerchantTaskSheet()
            case .merchantMore: MerchantMoreSheet()
            case .merchantCode: MerchantCodeSheet()
            case .merchantRate: MerchantRateSheet()
            case .feTools: FEToolsSheet()
            case .feRules: FERulesSheet()
            case .feCode: FECodeSheet()
            case .poster: PosterSheet()
            case .hubRules(let mode): HubRulesSheet(mode: mode)
            case .orientPick: OrientPickSheet()
            case .exploreDate: ExploreDateSheet()
            case .exploreSwap: ExploreSwapSheet()
            case .exploreReview: ExploreReviewSheet()
            case .exploreRefund: ExploreRefundSheet()
            case .reserveActions: ReserveActionsSheet()
            }
        }
        #if os(iOS)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        #endif
    }
}

struct L20Router: View {
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        ZStack(alignment: .bottom) {
            page.frame(maxWidth: .infinity, maxHeight: .infinity)
            if session.heroID != nil, session.pageID == "fe-play" {
                FEHero()
            }
            if let dialog = session.dialog {
                DialogCard(dialog: dialog)
            }
            OutcomeToast()
        }
        .sheet(item: $session.sheet) { item in
            L20SheetHost(sheet: item)
        }
        .background(CheinColor.ground.ignoresSafeArea())
    }

    @ViewBuilder private var page: some View {
        switch session.pageID {
        case "play-kit": PlayKitPage()
        case "play-arrive": PlayArrivePage()
        case "play-scan": PlayScanPage()
        case "play-proof": PlayProofPage()
        case "play-lead": PlayLeadPage()
        case "play-sensor": PlaySensorPage()
        case "play-merchant": PlayMerchantPage()
        case "play-circle": PlayCirclePage()
        case "play-hub": PlayHubPage()
        case "play-recap": PlayRecapPage()
        case "fe-play": FEPlayPage()
        case "free-explore": FreeExplorePage()
        case "poi-challenge": PoiChallengePage()
        default: PlayHubPage()
        }
    }
}

struct NoteField: View {
    @Environment(\.cheinLang) private var lang
    let prompt: String
    @Binding var text: String
    var minHeight: CGFloat = CheinSpace.fieldHeight

    @ViewBuilder var body: some View {
        TextField(L20Copy.s(prompt).text(lang), text: $text, axis: .vertical)
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(CheinSpace.side)
            .frame(minHeight: minHeight, alignment: .topLeading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}

struct PosterSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    private let styles = ["纸本", "夜色", "印章"]

    @ViewBuilder var body: some View {
        SheetScaffold(title: "分享海报") {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Txt("自由探索", style: .caption, weight: .semibold, role: session.posterStyle == 1 ? .primary : .inverse)
                Txt("自由探索 · 城市附近发现", style: .title3, weight: .bold, role: session.posterStyle == 1 ? .primary : .inverse)
                Txt("一只猫咖啡 · 第一章", role: session.posterStyle == 1 ? .secondary : .inverse)
                HStack {
                    FixtureCode()
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Txt("CY-FE01", style: .title3, weight: .bold, role: session.posterStyle == 1 ? .primary : .inverse)
                        Txt("扫码查看主题，一起走一趟", role: session.posterStyle == 1 ? .secondary : .inverse)
                    }
                    Spacer(minLength: 0)
                    Text("印")
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.sealInk)
                        .accessibilityLabel(Text("印"))
                }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(session.posterStyle == 1 ? CheinColor.ground : CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
            .overlay {
                if session.posterStyle == 2 {
                    CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.sealInk, lineWidth: CheinRadius.xs)
                }
            }
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(Array(styles.enumerated()), id: \.offset) { index, name in
                    CheinChip(L20Copy.s(name).text(lang), isOn: session.posterStyle == index) {
                        session.posterStyle = index
                    }
                }
            }
            PButton("保存到相册", kind: .secondary, haptic: .success) { session.report("已保存到相册") }
            PButton("分享到…", kind: .secondary) { session.sheet = .share }
            PButton("发到帖文", kind: .primary) {
                session.sheet = nil
                session.open("post-compose")
            }
        }
    }
}
