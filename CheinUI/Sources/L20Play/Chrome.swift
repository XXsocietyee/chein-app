import CheinRoute
import CheinDesign
import Combine
import SwiftUI

// Token stand-ins, called out for the lane:
// Outside the Explore note, purple, orient orange, monopoly red and roam teal use accent, warning, destructive, success.
// Stamps use the grey CheinPaper.seal (U10, no red). Gold medal uses warning.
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

private struct L20KitFrameKey: EnvironmentKey {
    static let defaultValue = false
}

private struct L20SystemBarKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True on a page shown in the kit's frame (`L20Play.kitFramed`): `PlayScreen` uses the system navigation bar.
    var l20KitFrame: Bool {
        get { self[L20KitFrameKey.self] }
        set { self[L20KitFrameKey.self] = newValue }
    }

    /// True on a pushed L20 page outside the kit's frame (lane-back-1224): the system bar shows the back, so the page's
    /// title and trailing tool go into that bar too, and no drawn header row stands under it.
    var l20SystemBar: Bool {
        get { self[L20SystemBarKey.self] }
        set { self[L20SystemBarKey.self] = newValue }
    }
}

/// How a play page draws its header (lane-back-1224).
enum L20Header: Equatable {
    /// System bar with a system title (large or inline) and the trailing tool: the kit's frame, or a pushed page.
    case systemBar
    /// The picture runs up to the top edge under a clear system bar; only the tool is in the bar, and the title shows
    /// once the picture has scrolled away.
    case clearSystemBar
    /// The drawn row (back, title, tool) at the bottom of a stack or in previews outside one.
    case drawn
    /// The drawn glass row over a full-bleed picture.
    case drawnClear

    /// `PlayScreen`'s header.
    static func screen(kitFrame: Bool, systemBar: Bool, clear: Bool) -> L20Header {
        if kitFrame { return .systemBar }
        if clear { return systemBar ? .clearSystemBar : .drawnClear }
        return systemBar ? .systemBar : .drawn
    }

    /// A page that draws `PlayNav` itself (station-reveal, fe-play, the camera pages, the merchant page).
    static func nav(systemBar: Bool, glass: Bool) -> L20Header {
        switch (systemBar, glass) {
        case (true, true): return .clearSystemBar
        case (true, false): return .systemBar
        case (false, true): return .drawnClear
        case (false, false): return .drawn
        }
    }
}

/// The play records of one L20 push chain (lane-back-1224). In place, the pages swapped inside one session and shared
/// these; as real pushes each page has its own session, and the pages of a chain share this one log.
final class L20PlayLog: ObservableObject {
    @Published var playRun: L20PlayRun? = L20PlayRun.seed
    @Published var playHistory: [RecapFix] = HubGames.history
    @Published var playLast: RecapFix?
    @Published var doneNodes: Set<String> = ["n4"]
}

/// A page that a framed L20 page pushed (`L20Session.framed`).
struct L20Push: Identifiable, Hashable {
    let pageID: String
    let state: String
    let params: [String: String]
    let id = UUID()
}

final class L20Session: ObservableObject {
    @Published var pageID: String
    @Published var state: String
    @Published var outcome: CheinCopy?
    /// Bumped on every `report`, so the same note shown twice still gets its own timer and announcement.
    @Published var outcomeID = 0
    @Published var feel: CheinHaptic = .light
    @Published var feelTick = 0
    @Published var sheet: L20Sheet?
    @Published var dialog: L20Dialog?
    @Published var heroID: String?
    @Published var link: String
    @Published var released: Set<Int> = [0, 1, 2]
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
    @Published var seal: L20Seal?
    /// Route parameters restored with the current page on back navigation.
    @Published var params: [String: String] = [:]
    /// `P.play`: the active run, the finished runs (newest first) and the one just finished, and fe-play's stamped
    /// nodes. They live in `log`, which every page of one push chain shares (lane-back-1224).
    let log: L20PlayLog
    private var logWatch: AnyCancellable?
    var playRun: L20PlayRun? {
        get { log.playRun }
        set { log.playRun = newValue }
    }
    var playHistory: [RecapFix] {
        get { log.playHistory }
        set { log.playHistory = newValue }
    }
    var playLast: RecapFix? {
        get { log.playLast }
        set { log.playLast = newValue }
    }
    var doneNodes: Set<String> {
        get { log.doneNodes }
        set { log.doneNodes = newValue }
    }

    private var stack: [(String, String, [String: String])] = []

    var canGoBack: Bool { !stack.isEmpty }

    /// The kit's frame (`L20Play.kitFramed`, opened from the app's router inside its stack): `open` pushes a real page
    /// (`pushed`, system back and swipe pop it) instead of swapping in place, and `back` with nothing swapped leaves
    /// through `leave` (the pop of the page that pushed this one). Set by `L20PlayHost`.
    var framed = false
    @Published var pushed: L20Push?
    var leave: (() -> Void)?

    /// `log`: the records of the page that pushed this one; nil starts a new chain.
    init(pageID: String, state: String, params: [String: String] = [:], log: L20PlayLog? = nil) {
        // Direct fe-play links show the dealt board. The hub explicitly requests pack for a new run.
        // play-proof (preview-only walkthrough) opens on the prototype's default render: the scored retake (fail).
        let requested = state != "normal" ? state : pageID == "fe-play" ? "dealt" : pageID == "play-proof" ? "fail" : state
        let states: [String] = L20Play.pages.first { $0.id == pageID }?.states ?? []
        // CheinHost play-kit `<kit>-denied` / `<kit>-ax5` (Debug fixtures only) resolve to a known kit.
        let hostKit = pageID == "play-kit" && KitHostState(requested).kit != requested && states.contains(KitHostState(requested).kit)
        let resolved = states.isEmpty || states.contains(requested) || hostKit ? requested : states[0]
        self.pageID = pageID
        self.state = resolved
        self.params = params
        self.link = CheinLink.to(pageID)
        let records = log ?? L20PlayLog()
        self.log = records
        apply(resolved)
        // A change on any page of the chain redraws this page too.
        logWatch = records.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
    }

    var shopID: Int {
        guard let raw = params["id"], let id = Int(raw), Shops.all.indices.contains(id) else { return 0 }
        return id
    }

    var shop: ShopSpot { Shops.all[shopID] }

    /// How long a note stays up before it goes away by itself (`L20Router` runs the timer).
    static let outcomeSeconds: Double = 2.5

    func report(_ zh: String, haptic: CheinHaptic? = nil) {
        report(L20Copy.s(zh), haptic: haptic)
    }

    func report(_ copy: CheinCopy, haptic: CheinHaptic? = nil) {
        outcome = copy
        outcomeID += 1
        pulse(haptic)
    }

    /// Clears the note shown by report number `id`; a newer note keeps its own time on screen.
    func expireOutcome(_ id: Int) {
        guard id == outcomeID else { return }
        outcome = nil
    }

    func pulse(_ haptic: CheinHaptic?) {
        guard let haptic else { return }
        feel = haptic
        feelTick += 1
    }

    func setState(_ next: String) {
        state = next
        apply(next)
    }

    func open(_ id: String, state next: String? = nil, params query: [String: String] = [:], outcome zh: String? = nil) {
        if framed {
            if L20Play.pages.contains(where: { $0.id == id }) || CheinRoute.canOpen(id) {
                sheet = nil
                dialog = nil
                pushed = L20Push(pageID: id, state: next ?? L20Play.pages.first { $0.id == id }?.states.first ?? "normal", params: query)
                if let zh, !zh.hasPrefix("已打开") { report(zh) }
            } else {
                report(zh ?? L20Open.outcome(for: id))
            }
            return
        }
        link = CheinLink.to(id)
        if L20Play.pages.contains(where: { $0.id == id }) || CheinRoute.canOpen(id) {
            stack.append((pageID, state, params))
            pageID = id
            params = query
            let resolved = next ?? L20Play.pages.first { $0.id == id }?.states.first ?? "normal"
            state = resolved
            sheet = nil
            heroID = nil
            dialog = nil
            apply(resolved)
            // The pushed page is the outcome; only keep notes that say something the page does not.
            if let zh, !zh.hasPrefix("已打开") { report(zh) }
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
            params = prev.2
            link = CheinLink.to(pageID)
        } else if let leave {
            leave()
        } else if !CheinRoute.exitRoute() {
            report("已返回")
        }
    }

    func perform(_ item: L20Dialog) {
        dialog = nil
        switch item {
        case .merchantArrive:
            setState("arrived")
            report("已确认到店", haptic: .success)
        case .merchantConsent:
            sheet = .merchantCode
        case .withdrawAuth:
            report("已撤回当前门店授权", haptic: .success)
        case .unlockChapter:
            chapterUnlocked = true
            report("第四章已对全队解锁", haptic: .success)
        case .endSession:
            setState("settled")
        case .cancelBooking:
            setState("pending")
        case .waiveCancel:
            report("已豁免取消", haptic: .success)
        case .swapShop:
            sheet = nil
            report("已更换商家", haptic: .success)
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
            // A direct preview has a sample stamp. Resuming a live pack must keep its own stamps.
            if playRun?.mode != "explore" { doneNodes = ["n4"] }
            heroID = nil
        case ("play-hub", "no-active"):
            playRun = nil
        case ("play-hub", "active"):
            if playRun == nil { playRun = L20PlayRun.seed }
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
    case filter, scan, chat, rank, tools, share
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
        VStack(spacing: CheinRadius.xs / 2) {
            CheinButton(
                (en == nil ? L20Copy.s(zh) : L20Copy.both(zh, en ?? zh)).text(lang),
                kind: kind,
                enabled: enabled,
                haptic: haptic,
                action: action
            )
            if !enabled, let reason, !reason.isEmpty {
                Txt(reason, style: .footnote, role: .secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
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
        VStack(spacing: CheinRadius.xs / 2) {
            ZStack(alignment: .top) {
                CheinButton(
                    L20Copy.s(title).text(lang),
                    enabled: ready,
                    haptic: haptic,
                    action: action
                )
                .accessibilityHint(Text(ready ? "" : L20Copy.s(missing).text(lang)))
                if !ready {
                    Color.clear
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .contentShape(Rectangle())
                        .onTapGesture { session.report(missing, haptic: .warning) }
                        .accessibilityLabel(Text(L20Copy.s(missing).text(lang)))
                }
            }
            if !ready {
                Txt(missing, style: .footnote, role: .secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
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
                .foregroundStyle(CheinColor.destructive)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.destructive.opacity(0.16), in: Capsule())
        }
        .buttonStyle(PlayPressStyle())
        .cheinHaptic(.light, trigger: taps)
    }
}

enum L20Feel {
    static func spring(response: Double, dampingFraction: Double, velocity: CGFloat) -> Animation {
        let omega = 2 * Double.pi / response
        let stiffness = omega * omega
        let damping = dampingFraction * 2 * omega
        return .interpolatingSpring(mass: 1, stiffness: stiffness, damping: damping, initialVelocity: Double(velocity))
    }

    /// 1:1 inside range. Past either end, resistance. Live finger only — the settled target stays inside the legal range.
    static func resist(_ raw: CGFloat, range: ClosedRange<CGFloat>) -> CGFloat {
        if raw < range.lowerBound {
            let past = range.lowerBound - raw
            return range.lowerBound - pow(past, 0.7)
        }
        if raw > range.upperBound {
            let past = raw - range.upperBound
            return range.upperBound + pow(past, 0.7)
        }
        return raw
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
        .buttonStyle(PlayPressStyle())
        .cheinHaptic(haptic, trigger: taps)
    }
}

struct PlayPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L20Seal {
    let glyph: String
    let title: String
    let detail: String
    let go: () -> Void
}

struct SealHold: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    let title: String
    let glyph: String
    let seal: String
    let detail: String
    let action: () -> Void
    @State private var holding = false
    @State private var progress: CGFloat = 0
    @State private var began: Date?
    @State private var fired = false

    @ViewBuilder var body: some View {
        Text(L20Copy.s(title).text(lang))
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinColor.primaryText)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.primaryFill, in: Capsule())
            .overlay {
                Capsule()
                    .trim(from: 0, to: progress)
                    .stroke(CheinColor.primaryText, lineWidth: CheinRadius.xs)
            }
            .scaleEffect(holding ? 0.97 : 1)
            .animation(CheinMotion.press, value: holding)
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard began == nil else { return }
                        began = Date()
                        fired = false
                        holding = true
                    }
                    .onEnded { _ in
                        holding = false
                        if !fired {
                            progress = 0
                            began = nil
                            session.report("按住按钮盖印")
                        }
                    }
            )
            .background {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !holding)) { timeline in
                    Color.clear
                        .onChange(of: timeline.date) { _, date in
                            guard holding, let began, !fired else { return }
                            let amount = min(1, date.timeIntervalSince(began) / 0.6)
                            progress = amount
                            if amount >= 1 {
                                fired = true
                                holding = false
                                progress = 0
                                self.began = nil
                                session.seal = L20Seal(glyph: glyph, title: seal, detail: detail, go: action)
                            }
                        }
                }
            }
            .accessibilityLabel(Text(L20Copy.s(title).text(lang)))
            .accessibilityHint(Text(L20Copy.s("按住按钮盖印").text(lang)))
            .accessibilityAction {
                session.seal = L20Seal(glyph: glyph, title: seal, detail: detail, go: action)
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
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: system)
                .font(.chein(.subhead))
                .foregroundStyle(role.color)
                .accessibilityHidden(true)
            Txt(zh, en: en, style: .footnote, role: role)
        }
        .padding(.horizontal, CheinSpace.bannerInset)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(role.color.opacity(CheinColor.bannerOpacity), in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .combine)
    }
}

/// `.state-box` (core c7 kit, proto `P.ui.empty/error/signedOut`): no card, a 64 pt raised tile with two hairline rings,
/// 20 pt bold title, 15 pt secondary line, one auto-width 44 pt white pill, optional plain text link under it.
/// Rings are drawn as an overlay so `.padding(.top)` places the tile itself.
struct StateBox: View {
    let system: String
    let title: String
    var detail: String?
    var action: String?
    var busy: Bool
    var go: (() -> Void)?
    var link: String?
    var linkGo: (() -> Void)?

    /// Pill only. `go` is the last parameter so a trailing closure binds to the pill action (12-21 parity: with an
    /// optional `linkGo` after it, Swift 5's backward scan bound trailing closures to `linkGo`, and every
    /// `StateBox(…, action: "登录") { … }` lost its button).
    init(system: String, title: String, detail: String? = nil, action: String? = nil, busy: Bool = false,
         go: (() -> Void)? = nil) {
        self.init(system: system, title: title, detail: detail, action: action, busy: busy, go: go, link: nil, linkGo: nil)
    }

    /// Pill plus the plain secondary link under it (both labelled at the call site).
    init(system: String, title: String, detail: String? = nil, action: String? = nil, busy: Bool = false,
         go: (() -> Void)?, link: String?, linkGo: (() -> Void)?) {
        self.system = system
        self.title = title
        self.detail = detail
        self.action = action
        self.busy = busy
        self.link = link
        self.linkGo = linkGo
        self.go = go
    }

    @ViewBuilder var body: some View {
        VStack(spacing: CheinRadius.xs) {
            StateTile(system: system)
                .padding(.bottom, CheinRadius.xs + 2)
            Txt(title, style: .title3, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            if let detail {
                Txt(detail, style: .subhead, role: .secondary, align: .center)
                    .frame(maxWidth: StateMeasure.detailWidth)
            }
            if let action, let go {
                StatePill(title: action, busy: busy, action: go)
                    .padding(.top, CheinRadius.s + 2)
            }
            if let link, let linkGo {
                Tap(action: linkGo, haptic: .light) {
                    Txt(link, weight: .semibold, role: .secondary, align: .center)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .padding(.top, CheinSpace.cta + 4)
            }
        }
        .padding(.horizontal, CheinSpace.side + 4)
        .frame(maxWidth: .infinity)
        .padding(.top, CheinSpace.sectionTop)
        .accessibilityElement(children: .contain)
    }
}

enum StateMeasure {
    static let tile: CGFloat = 64
    static let innerRing: CGFloat = 104
    static let outerRing: CGFloat = 148
    static let detailWidth: CGFloat = 300
    static let card: CGFloat = 180
    static let thumbWidth: CGFloat = 112
    static let thumbHeight: CGFloat = 70
    static let barLong: CGFloat = 200
    static let barShort: CGFloat = 136
}

/// `.state-box .ico`: 64 pt tile, 20 pt radius, raised-to-surface gradient, two concentric hairline rings.
struct StateTile: View {
    let system: String

    @ViewBuilder var body: some View {
        // The prototype's state icons are solid glyphs (person / triangle / gift filled in ink).
        Image(systemName: system)
            .symbolVariant(.fill)
            .font(.chein(.title2, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: StateMeasure.tile, height: StateMeasure.tile)
            .background(
                LinearGradient(colors: [CheinColor.raised, CheinColor.surface], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: CheinRadius.continuous(CheinRadius.card)
            )
            .overlay(
                CheinRadius.continuous(CheinRadius.card)
                    .strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
            )
            .background {
                ZStack {
                    Circle().strokeBorder(CheinColor.textPrimary.opacity(0.07), lineWidth: 1)
                        .frame(width: StateMeasure.innerRing, height: StateMeasure.innerRing)
                    Circle().strokeBorder(CheinColor.textPrimary.opacity(0.035), lineWidth: 1)
                        .frame(width: StateMeasure.outerRing, height: StateMeasure.outerRing)
                }
                .allowsHitTesting(false)
            }
            .accessibilityHidden(true)
    }
}

/// `.state-box .btn`: auto-width white capsule, 22 pt side padding, 44 pt tall, spinner while busy.
struct StatePill: View {
    @Environment(\.cheinLang) private var lang
    let title: String
    var busy: Bool = false
    let action: () -> Void
    @State private var taps = 0

    @ViewBuilder var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            ZStack {
                Text(L20Copy.s(title).text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView().tint(CheinColor.primaryText)
                }
            }
            .foregroundStyle(CheinColor.primaryText)
            .padding(.horizontal, CheinSpace.side + 6)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.primaryFill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(PlayPressStyle())
        .cheinHaptic(.medium, trigger: taps)
        .accessibilityValue(Text(busy ? L20Copy.s("正在加载").text(lang) : ""))
    }
}

/// Loading placeholders (`ui.skeleton(kind)`): shapes only, the page's own layout; pulses unless Reduce Motion.
struct StateSkeleton: View {
    enum Kind {
        /// `skeleton('cards')`: full-width 180 pt cards, 12 pt apart.
        case cards(Int)
        /// `skeleton('list')`: 112 × 70 thumbnails with a long and a short bar, 12 pt apart.
        case rows(Int)
    }

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var dim = false
    let kind: Kind

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            switch kind {
            case .cards(let count):
                ForEach(0..<count, id: \.self) { _ in
                    CheinRadius.continuous(CheinRadius.m)
                        .fill(CheinColor.surface)
                        .frame(height: StateMeasure.card)
                }
            case .rows(let count):
                ForEach(0..<count, id: \.self) { _ in
                    HStack(spacing: CheinRadius.xs + 2) {
                        CheinRadius.continuous(CheinRadius.s)
                            .fill(CheinColor.surface)
                            .frame(width: StateMeasure.thumbWidth, height: StateMeasure.thumbHeight)
                        VStack(alignment: .leading, spacing: CheinRadius.xs + 2) {
                            Capsule().fill(CheinColor.surface)
                                .frame(width: StateMeasure.barLong, height: CheinSpace.bannerInset)
                            Capsule().fill(CheinColor.surface)
                                .frame(width: StateMeasure.barShort, height: CheinRadius.s - 2)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(dim ? 0.55 : 1)
        .onAppear {
            guard !reduce else { return }
            withAnimation(CheinMotion.sheet.speed(0.3).repeatForever(autoreverses: true)) { dim = true }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(L20Copy.s("正在加载").text(lang)))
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
    /// `nav.clear` hero pages: glass circle buttons over the picture.
    var glass: Bool = false
    /// Direction A play skin: the trailing tool is a glass circle with the `--glass-edge` hairline.
    var paper: Bool = false
    /// The kit's frame: only the trailing tool, as a toolbar item of the system bar.
    var trailOnly: Bool = false
    @Environment(\.l20SystemBar) private var systemBar

    @ViewBuilder var body: some View {
        if trailOnly {
            if trailing != nil { trail }
        } else if systemBar {
            barItems
        } else {
            row
        }
    }

    /// A pushed page (lane-back-1224): the title and the tool go into the system bar beside its back; over a picture
    /// (`glass`) the bar stays clear and the title shows only when the page says so (`showTitle`).
    private var barItems: some View {
        let header = L20Header.nav(systemBar: true, glass: glass)
        let shownTitle = showTitle ? title.map { L20Copy.s($0).text(lang) } : nil
        return Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .navigationTitle(shownTitle ?? "")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(header == .clearSystemBar && shownTitle == nil ? .hidden : .automatic, for: .navigationBar)
            #endif
            .toolbar {
                if trailing != nil {
                    ToolbarItem(placement: .primaryAction) { trail }
                }
            }
    }

    private var row: some View {
        HStack(spacing: 0) {
            CheinBackButton { session.back() }
                .background {
                    if glass { Circle().fill(.ultraThinMaterial) }
                }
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
            icon("qrcode", "扫码到达") { session.open("play-scan") }
        case .chat:
            icon("bubble.left", "队伍频道") { session.open("channel-chat", params: ["id": "c1"]) }
        case .rank:
            icon("medal", "排行榜") { session.open("leaderboard") }
        case .tools:
            icon("ellipsis", "游玩工具") { session.sheet = .feTools }
        case .share:
            icon("square.and.arrow.up", "分享") { session.sheet = .share }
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
                .background {
                    if glass || paper { Circle().fill(.ultraThinMaterial) }
                }
                .overlay {
                    if paper { Circle().strokeBorder(CheinPaper.ink.opacity(0.16), lineWidth: 0.5) }
                }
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
    /// `nav: { clear: true }`: the nav floats over a full-bleed hero; its title and glass backing
    /// fade in once the hero has scrolled under it (`.screen.hero-past`).
    var clear: Bool = false
    /// Direction A 朱印 ground and ink (proto `zzzz-r4-1219f.js` `.screen.r4s`), 20 pt title margin.
    var paper: Bool = false
    private let content: Content
    private let bottom: Bottom
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var scrollY: CGFloat = 0
    @State private var titleSize: CGSize = .zero
    // proto.js bindLargeTitle covers 56 pt before handing off to the navigation title.
    private var titleTravel: CGFloat { CheinSpace.cta + CheinRadius.xs / 2 }
    @State private var heroPast = false

    init(navTitle: String? = nil, largeTitle: String? = nil, trailing: PlayTrail? = nil, clear: Bool = false, paper: Bool = false, @ViewBuilder content: () -> Content, @ViewBuilder bottom: () -> Bottom) {
        self.navTitle = navTitle
        self.largeTitle = largeTitle
        self.trailing = trailing
        self.clear = clear
        self.paper = paper
        self.content = content()
        self.bottom = bottom()
    }

    @Environment(\.l20KitFrame) private var kitFrame
    @Environment(\.l20UnderBar) private var underBar

    @Environment(\.l20SystemBar) private var systemBar

    @ViewBuilder var body: some View {
        switch L20Header.screen(kitFrame: kitFrame, systemBar: systemBar, clear: clear) {
        case .systemBar:
            kitBody
        case .drawnClear, .clearSystemBar:
            // Pushed, the overlay's `PlayNav` puts its tool (and, past the picture, its title) into the system bar.
            clearBody
        case .drawn:
            plainBody
        }
    }

    /// The kit's frame (`L20Play.kitFramed`): the system navigation bar carries the title, the system back and the
    /// trailing tool; the large title is the system's own (it grows with Dynamic Type and collapses on scroll).
    @ViewBuilder private var kitBody: some View {
        let title = largeTitle ?? navTitle ?? ""
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    content
                }
                .padding(.bottom, scrollEnd)
            }
            if hasBottom {
                bottom
                    .padding(.horizontal, titleSide)
                    .padding(.bottom, CheinSpace.side)
                    .cheinBottomFade(overlaysContent: true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            if paper { CheinPaper.ground.ignoresSafeArea() } else { CheinAmbientGround() }
        }
        .navigationTitle(title.isEmpty ? "" : L20Copy.s(title).text(lang))
        #if os(iOS)
        .navigationBarTitleDisplayMode(largeTitle != nil ? .large : .inline)
        #endif
        .toolbar {
            if trailing != nil {
                ToolbarItem(placement: .primaryAction) {
                    PlayNav(trailing: trailing, paper: paper, trailOnly: true)
                }
            }
        }
    }

    @ViewBuilder private var clearBody: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: PlayScrollKey.self,
                            value: proxy.frame(in: .named("play-scroll")).minY
                        )
                    }
                    .frame(height: 0)
                    content
                }
                .padding(.bottom, scrollEnd)
            }
            .coordinateSpace(name: "play-scroll")
            .ignoresSafeArea(edges: .top)
            .onPreferenceChange(PlayScrollKey.self) { y in
                let next = y < -(PlayMeasure.hero - CheinSpace.rowHeight * 2)
                if next != heroPast {
                    withAnimation(CheinMotion.glass) { heroPast = next }
                }
            }
            .overlay(alignment: .top) {
                PlayNav(title: navTitle, trailing: trailing, showTitle: heroPast, glass: !heroPast)
                    .background {
                        ZStack {
                            LinearGradient(colors: [CheinColor.ground.opacity(0.45), CheinColor.ground.opacity(0)], startPoint: .top, endPoint: .bottom)
                                .opacity(heroPast ? 0 : 1)
                            Rectangle().fill(.ultraThinMaterial).opacity(heroPast ? 1 : 0)
                        }
                        .ignoresSafeArea(edges: .top)
                        .allowsHitTesting(false)
                    }
            }
            if hasBottom {
                bottom
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.side)
                    .cheinBottomFade(overlaysContent: true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private var titleSide: CGFloat { PlayMeasure.edge(paper: paper) }

    /// The one bottom bar of every play page: the kit's soft edge (`cheinBottomFade`) over the scroll view's last
    /// points, solid page ground behind the buttons (a dimmed button never shows text through it).
    private var hasBottom: Bool { Bottom.self != EmptyView.self }

    /// The scroll content ends at least one fade band deep, so its last line can scroll clear of the bar.
    private var scrollEnd: CGFloat {
        hasBottom ? max(CheinSpace.sectionTop, CheinBottomFade.band(overlapping: 0)) : CheinSpace.sectionTop
    }

    private func heading(_ title: String) -> some View {
        Text(L20Copy.s(title).text(lang))
            .font(.chein(.largeTitle, weight: .bold))
            .foregroundStyle(paper ? CheinPaper.ink : CheinColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var plainBody: some View {
        let reduceMotion = systemReduceMotion || typeSize.isAccessibilitySize
        let progress = min(1, max(0, -scrollY / titleTravel))
        let compact = !typeSize.isAccessibilitySize && progress >= 0.92
        VStack(spacing: 0) {
            PlayNav(title: largeTitle == nil ? navTitle : nil, trailing: trailing, paper: paper)
                .overlay {
                    if let largeTitle, compact {
                        Text(L20Copy.s(navTitle ?? largeTitle).text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .padding(.horizontal, CheinHit.minimum + CheinSpace.side)
                            .accessibilityAddTraits(.isHeader)
                            .allowsHitTesting(false)
                    }
                }
            ScrollView {
                VStack(alignment: .leading, spacing: largeTitle == nil ? CheinSpace.cardGap : 0) {
                    if largeTitle != nil || !underBar { Color.clear.frame(height: 0) }
                    if let largeTitle {
                        // Preserve scroll geometry, including multi-line Dynamic Type titles.
                        heading(largeTitle)
                            .onGeometryChange(for: CGSize.self) { $0.size } action: { titleSize = $0 }
                            .opacity(reduceMotion && !compact ? 1 : 0)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityHidden(!reduceMotion || compact)
                            .padding(.horizontal, titleSide)
                            .padding(.bottom, CheinSpace.titleToContent)
                    }
                    content
                }
                .padding(.bottom, scrollEnd)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.frame(in: .scrollView).minY
                } action: { y in
                    if largeTitle != nil { scrollY = max(-titleTravel, y) }
                }
            }
            .overlay(alignment: .topLeading) {
                if let largeTitle, !reduceMotion {
                    GeometryReader { proxy in
                        let p = progress
                        let dx = (proxy.size.width - titleSize.width) / 2 - titleSide
                        let dy = (CheinHit.minimum + titleSize.height) / 2
                        let fade = Double(min(1, (1 - p) / 0.08))
                        heading(largeTitle)
                            .scaleEffect(1 - 0.5 * p)
                            .offset(x: dx * p, y: max(0, scrollY) - dy * p)
                            .opacity(fade)
                            .padding(.horizontal, titleSide)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityHidden(compact)
                    }
                    .allowsHitTesting(false)
                }
            }
            if hasBottom {
                bottom
                    .padding(.horizontal, titleSide)
                    .padding(.bottom, CheinSpace.side)
                    .cheinBottomFade(overlaysContent: true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            if paper { CheinPaper.ground.ignoresSafeArea() } else { CheinAmbientGround() }
        }
    }
}

extension PlayScreen where Bottom == EmptyView {
    init(navTitle: String? = nil, largeTitle: String? = nil, trailing: PlayTrail? = nil, clear: Bool = false, paper: Bool = false, @ViewBuilder content: () -> Content) {
        self.init(navTitle: navTitle, largeTitle: largeTitle, trailing: trailing, clear: clear, paper: paper, content: content, bottom: { EmptyView() })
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
    @EnvironmentObject private var session: L20Session
    let title: String
    var complete: Bool?
    var missing: String = ""
    var onConfirm: (() -> Void)?
    @ViewBuilder var content: () -> Content

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L20SheetHeader(title: title, complete: complete, missing: missing, onConfirm: onConfirm) { session.sheet = nil }
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    content()
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground.ignoresSafeArea())
        .overlay(alignment: .bottom) { OutcomeToast() }
    }
}

struct PlaySheets: View {
    @EnvironmentObject private var session: L20Session
    @State private var layers: [L20Sheet] = []

    @ViewBuilder var body: some View {
        PlaySheetLevel(layers: layers, depth: 0)
            .onAppear { if layers.isEmpty, session.sheet != nil { sync(session.sheet) } }
            .onChange(of: session.sheet) { _, next in sync(next) }
    }

    /// `session.sheet` is the top sheet; clearing it closes only that one and uncovers the one below.
    private func sync(_ next: L20Sheet?) {
        if let next {
            if let index = layers.firstIndex(of: next) {
                layers = Array(layers.prefix(index + 1))
            } else {
                layers.append(next)
            }
        } else if !layers.isEmpty {
            layers.removeLast()
            if let prev = layers.last { session.sheet = prev }
        }
    }
}

/// One play sheet as a native sheet (D), presenting the next from inside it.
private struct PlaySheetLevel: View {
    @EnvironmentObject private var session: L20Session
    let layers: [L20Sheet]
    let depth: Int

    @ViewBuilder var body: some View {
        if depth < layers.count {
            let sheet = layers[depth]
            let next = PlaySheetLevel(layers: layers, depth: depth + 1)
            if sheet == .reserveActions {
                ReserveActionsSheet()
                    .id("\(depth)-\(sheet.id)")
                    .overlay { next }
            } else {
                CheinSheetHost(kind: .tall, onClose: { if depth == layers.count - 1 { session.sheet = nil } }) {
                    L20SheetHost(sheet: sheet)
                        .environmentObject(session)
                        .overlay { next.environmentObject(session) }
                }
                .id("\(depth)-\(sheet.id)")
            }
        }
    }
}

struct SealCeremony: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @EnvironmentObject private var session: L20Session
    let seal: L20Seal
    @State private var landed = false
    @State private var washed = false
    @State private var heavy = 0

    @ViewBuilder var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()
                .opacity(washed ? 1 : 0)
                .animation(CheinMotion.glass, value: washed)
            VStack(spacing: CheinSpace.cardGap) {
                Text(seal.glyph)
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.primaryFill)
                    .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
                    .background(CheinPaper.seal, in: CheinRadius.continuous(CheinRadius.l))
                    .scaleEffect(landed || reduce ? 1 : 1.4)
                    .rotationEffect(.degrees(landed || reduce ? -2 : -8))
                    .animation(CheinMotion.pop, value: landed)
                Txt(seal.title, style: .title3, weight: .bold, align: .center)
                if !seal.detail.isEmpty {
                    Txt(seal.detail, style: .footnote, role: .secondary, align: .center)
                }
            }
            .padding(CheinSpace.side)
        }
        .onAppear {
            heavy += 1
            withAnimation(CheinMotion.glass) { washed = true }
            withAnimation(CheinMotion.pop, completionCriteria: .logicallyComplete) {
                landed = true
            } completion: {
                let go = seal.go
                session.seal = nil
                go()
            }
        }
        .cheinHaptic(.heavy, trigger: heavy)
        .accessibilityAddTraits(.isModal)
    }
}

struct ShareSheet: View {
    @ViewBuilder var body: some View {
        SheetScaffold(title: "分享") {
            L20ShareActions()
        }
    }
}

struct DialogCard: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    let dialog: L20Dialog

    @ViewBuilder var body: some View {
        CheinAlertHost(
            L20Copy.s(title).text(lang),
            message: message.map { L20Copy.s($0).text(lang) },
            actions: [CheinPopupAction(L20Copy.s(confirm).text(lang), role: destructive ? .destructive : .standard) { session.perform(dialog) }],
            cancel: L20Copy.s("取消").text(lang),
            onClose: { session.dialog = nil }
        )
        .id(dialog.id)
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
        SheetScaffold(title: "广播给全队", complete: !session.broadcastText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, missing: "先写下要广播的内容", onConfirm: {
            session.sheet = nil
            session.report("已广播 · 4 人收到")
        }) {
            Flow {
                ForEach(presets, id: \.self) { line in
                    CheinChip(L20Copy.s(line).text(lang), isOn: session.broadcastText == line) {
                        session.broadcastText = line
                    }
                }
            }
            Txt("内容", style: .footnote, weight: .semibold, role: .secondary)
            NoteField(prompt: "例如：19:50 在老码头 3 号门集合", text: $session.broadcastText, minHeight: CheinSpace.fieldHeight * 2)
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
    }
}

struct L20Router: View {
    @EnvironmentObject private var session: L20Session
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLang) private var lang

    @ViewBuilder var body: some View {
        let showsHero = session.heroID != nil && session.pageID == "fe-play"
        ZStack(alignment: .bottom) {
            page
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .allowsHitTesting(!showsHero && session.dialog == nil)
                .accessibilityHidden(showsHero || session.dialog != nil)
            if showsHero {
                FEHero()
            }
            PlaySheets()
            if let seal = session.seal {
                SealCeremony(seal: seal)
            }
            if let dialog = session.dialog {
                DialogCard(dialog: dialog)
                    .transition(.opacity)
            }
            OutcomeToast()
        }
        .animation(CheinMotion.pop, value: session.dialog?.id)
        .animation(CheinMotion.push, value: session.pageID)
        .animation(CheinMotion.sheet, value: session.outcome == nil)
        .background(CheinColor.ground.ignoresSafeArea())
        .cheinHaptic(session.feel, trigger: session.feelTick)
        // QA-332: a note used to stay until tapped. Each one is announced once (VoiceOver) and goes away by itself.
        .task(id: session.outcomeID) {
            let id = session.outcomeID
            guard let outcome = session.outcome else { return }
            KitSpeak.say(outcome.text(lang))
            guard (try? await Task.sleep(nanoseconds: UInt64(L20Session.outcomeSeconds * 1_000_000_000))) != nil else { return }
            session.expireOutcome(id)
        }
    }

    private var codeBack: (@MainActor @Sendable () -> Void)? {
        guard session.pageID == "citynode-code", session.canGoBack else { return nil }
        return { [weak session] in
            guard session?.pageID == "citynode-code", session?.canGoBack == true else { return }
            session?.back()
        }
    }

    @ViewBuilder private var page: some View {
        if L20Play.showsUnavailable(session.pageID, hosted: sessionPage != nil) {
            CheinUnavailable(actionTitle: CheinCopy(zh: "返回", en: "Back")) { session.back() }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        } else {
            routed
        }
    }

    @ViewBuilder private var routed: some View {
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
        case "playkit-holder": PlaykitHolderPage()
        case "station-reveal": StationRevealPage()
        case "ar-reveal": ARRevealPage()
        case "studio2-test": Studio2TestPage()
        default:
            CheinRoutedPage(id: session.pageID, state: session.state, params: session.params) { PlayHubPage() }
                .environment(\.cheinLocalBack, codeBack.map { back in { @MainActor @Sendable in back() } })
                // QA-349: another lane's page shown in place (登录 from a play page) pops one play page, not the whole lane;
                // the system swipe is off here, so it draws its own back (`cheinPushedPage` false).
                .environment(\.cheinInPlacePage, inPlaceBack.map { CheinInPlacePage(id: session.pageID, back: $0) })
                .environment(\.cheinPushedPage, inPlaceBack == nil ? pushed : false)
        }
    }

    @Environment(\.cheinPushedPage) private var pushed

    private var inPlaceBack: (@MainActor @Sendable () -> Void)? {
        guard session.canGoBack else { return nil }
        return { [weak session] in
            guard session?.canGoBack == true else { return }
            session?.back()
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
                        .foregroundStyle(session.posterStyle == 1 ? CheinColor.textPrimary : CheinColor.primaryText)
                        .accessibilityLabel(Text("印"))
                }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(session.posterStyle == 1 ? CheinColor.ground : CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
            .overlay {
                if session.posterStyle == 2 {
                    CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.primaryText, lineWidth: CheinRadius.xs)
                }
            }
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(Array(styles.enumerated()), id: \.offset) { index, name in
                    CheinChip(L20Copy.s(name).text(lang), isOn: session.posterStyle == index) {
                        session.posterStyle = index
                    }
                }
            }
            PButton("保存到相册", kind: .secondary, haptic: .light) { L20ShareSave.card(session, lang: lang) }
            PButton("分享到…", kind: .secondary) { session.sheet = .share }
            PButton("发到帖文", kind: .primary) {
                session.sheet = nil
                session.open("post-compose")
            }
        }
    }
}
