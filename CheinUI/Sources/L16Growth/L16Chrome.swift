import CheinRoute
import SwiftUI
import CheinDesign

enum L16Network {
    static let detail = CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later.")
    /// A pull to refresh that failed on the connection or the server: the shown content stays and this is said
    /// once (the line of the club, team, project and publishing pages).
    static let refreshFailed = CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")

    /// A refusal (signed out, no permission, not open) changes the page as the first read does; only a connection
    /// or server failure keeps what a pull to refresh had shown.
    static func keepsPage(_ message: String) -> Bool {
        !["signed-out", "no-permission", "not-open"].contains(message)
    }
}

enum L16Tone {
    case warning, success, accent, seal, destructive, secondary

    var color: Color {
        switch self {
        case .warning: CheinColor.warning
        case .success: CheinColor.success
        case .accent: CheinColor.accent
        case .seal: CheinColor.textSecondary
        case .destructive: CheinColor.destructive
        case .secondary: CheinColor.textSecondary
        }
    }
}

enum L16Format {
    static func grouped(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        formatter.usesGroupingSeparator = true
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    /// Prototype growth-board multiplier. Not a layout token.
    static func growthPoints(_ points: Int) -> Int {
        Int((Double(points) * 1.7).rounded())
    }
}

enum L16Outside {
    static func message(for pageID: String) -> CheinCopy {
        switch pageID {
        case "login":
            CheinCopy(zh: "已打开登录", en: "Opened sign-in")
        case "roam":
            CheinCopy(zh: "已打开漫游", en: "Opened Roam")
        case "play-session":
            CheinCopy(zh: "已打开对局", en: "Opened the run")
        case "play-hub":
            CheinCopy(zh: "已打开玩法", en: "Opened games")
        case "city-stamp":
            CheinCopy(zh: "已打开邮票册", en: "Opened the stamp album")
        case "roam-passport":
            CheinCopy(zh: "已打开漫游护照", en: "Opened the roam passport")
        case "user-profile":
            CheinCopy(zh: "已打开个人主页", en: "Opened the profile")
        case "points-history":
            CheinCopy(zh: "已打开积分明细", en: "Opened points history")
        default:
            CheinCopy(zh: "已打开下一页", en: "Opened the next page")
        }
    }
}

struct L16Dest: Identifiable {
    let id = UUID()
    var pageID: String
    var state: String
    var param: String?
    /// QA-256: the server member a `report` page reports (from a live profile). A label in `param` never is one.
    var memberID: Int? = nil
    /// Further ids for another lane's page (`play-session` reads `topicId`); empty hands `param` over as `id`.
    var params: [String: String] = [:]

    /// The theme a `character` page was opened with: digits only, else nil.
    var characterTopic: String? {
        guard pageID == "character", let raw = param, let topic = Int(raw), topic > 0, String(topic) == raw else { return nil }
        return raw
    }

    /// Only the host can supply the campaign, participation or appeal record.
    var growthSessionID: String? {
        switch pageID {
        case "video-bounty", "appeal": pageID
        case "orient-score", "character": "participation-list"
        case "badge-3d": "badges"
        case "collection-book":
            // Only select the section. The host resolves earned items and eligible roles.
            switch param {
            case "badge": "badges"
            case "post": "p3-object-cards"
            case "char": "participation-list"
            default: "p3-stamp-album"
            }
        default: nil
        }
    }

    /// One badge wall in the app (coordinator 12-25, QA-497): with live data every way to `badges` shows `p3-badge-wall`.
    var showsBadgeWall: Bool { pageID == "badges" || (pageID == "collection-book" && growthSessionID == "badges") }

    /// With live data registered (signed in): the native page shown instead of the borrowed old screen.
    /// Own pages read L16GrowthData; borrowed sections open the other lane's native page (all in
    /// `CheinSessionPage.nativeWhenLive`, so the central router does not bridge them either).
    var liveTargetID: String? {
        switch pageID {
        case "video-bounty", "appeal", "badge-3d": pageID
        // The role card belongs to a theme. Without its id, and for the orient score (topic + activity), the live entry
        // is the native participation list, as the old bridge did.
        case "character": characterTopic == nil ? "participation-list" : pageID
        case "orient-score": "participation-list"
        case "collection-book": growthSessionID
        default: nil
        }
    }
}

enum L16ReportRoute: Equatable {
    case preview, missingTarget, history
    /// QA-256: a new report against a real member, submitted through the registered `CheinSafetyData`.
    case member(Int)

    init(_ dest: L16Dest, hosted: Bool, live: Bool = false, safety: Bool = false) {
        let records = dest.pageID == "report-list" || dest.pageID == "report-detail"
        if safety, dest.pageID == "report", let member = dest.memberID, member > 0 { self = .member(member); return }
        // A prototype label or case number cannot identify a real report target.
        if !hosted { self = .preview }
        // The native list and detail read the app's report reader (L16GrowthData.reports / report(id:)).
        else if live && records { self = .preview }
        else if dest.pageID == "report-list" || dest.pageID == "report-detail" { self = .history }
        else { self = .missingTarget }
    }
}

struct L16DialogSpec: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let message: CheinCopy
    let confirm: CheinCopy
    var cancel: CheinCopy = CheinCopy(zh: "取消", en: "Cancel")
    var destructive = false
    let onConfirm: () -> Void
}

@MainActor
final class L16Bus: ObservableObject {
    @Published var toast: String?
    @Published var showShare = false
    @Published var dialog: L16DialogSpec?
    @Published var pending: L16Dest?
    @Published var pushToken = 0
    @Published var popToken = 0
    private var toastNonce = 0

    func say(_ copy: CheinCopy, lang: CheinLang) {
        toast = copy.text(lang)
        toastNonce += 1
        let nonce = toastNonce
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if self.toastNonce == nonce { self.toast = nil }
        }
    }

    func share() { showShare = true }

    func ask(_ spec: L16DialogSpec) { dialog = spec }

    func closeDialog() { dialog = nil }

    func push(_ pageID: String, state: String = "normal", param: String? = nil, params: [String: String] = [:], lang: CheinLang) {
        let id = CheinLink.to(pageID)
        if L16Growth.pages.contains(where: { $0.id == id }) || CheinRoute.canOpen(id) {
            pending = L16Dest(pageID: id, state: state, param: param, params: params)
            pushToken += 1
        } else {
            say(L16Outside.message(for: id), lang: lang)
        }
    }

    func pop() { popToken += 1 }
}

enum L16Feel {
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

struct L16Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L16Page<Content: View>: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    @Environment(\.l16Pushed) private var pushed
    @Environment(\.cheinPushedPage) private var hostPushed
    let title: CheinCopy
    var large: Bool
    private let trail: () -> AnyView
    private let hasTrail: Bool
    private let footer: () -> AnyView
    private let content: () -> Content

    init(title: CheinCopy, large: Bool = true, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.large = large
        self.trail = { AnyView(EmptyView()) }
        self.hasTrail = false
        self.footer = { AnyView(EmptyView()) }
        self.content = content
    }

    init<Trail: View>(title: CheinCopy, large: Bool = true, @ViewBuilder trail: @escaping () -> Trail, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.large = large
        self.trail = { AnyView(trail()) }
        self.hasTrail = Trail.self != EmptyView.self
        self.footer = { AnyView(EmptyView()) }
        self.content = content
    }

    init<Footer: View>(title: CheinCopy, large: Bool = true, @ViewBuilder footer: @escaping () -> Footer, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.large = large
        self.trail = { AnyView(EmptyView()) }
        self.hasTrail = false
        self.footer = { AnyView(footer()) }
        self.content = content
    }

    /// The title is the system bar's; a pushed page has the system back, the lane root draws one that leaves the lane.
    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    content()
                    Color.clear.frame(height: CheinSpace.sectionTop)
                }
                // Pictures 27: the approved pages leave about 26 pt between the large title and the first block; the
                // system bar ends about 10 pt above the content, so a large page adds the rest once, here.
                .padding(.top, large ? CheinSpace.cardGap : 0)
            }
            footer()
        }
        .background { CheinAmbientGround() }
        .navigationTitle(title.text(lang))
        .l16TitleMode(large: large)
        .toolbar {
            if !pushed && !hostPushed {
                ToolbarItem(placement: .l16Lead) { CheinBackButton { bus.pop() } }
            }
            if hasTrail {
                ToolbarItem(placement: .l16Trail) { trail() }
            }
        }
    }
}

/// A bar button: every caller is an `L16Page` trail, a `ToolbarItem`, where the system draws the glass button. A plain
/// symbol, as `L04Header` does it; a disc of its own would be a second ring (pictures 27).
struct L16IconButton: View {
    @Environment(\.cheinLang) private var lang
    let systemName: String
    let label: CheinCopy
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: systemName)
        }
        .foregroundStyle(CheinColor.textPrimary)
        .accessibilityLabel(Text(label.text(lang)))
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// 分享 of the badge pages. Live and in Release `L16ShareSheet` holds only 分享到… and 复制链接, so the tap opens the
/// system share sheet at once (`CheinShareNow`); previews keep the prototype sheet. A share carries the thing on the
/// page: `subject` (the badge's name, or how many are lit) before 城瘾 · 我的徽章. Without a subject there is no 分享.
@MainActor enum L16ShareNow {
    static var direct: Bool { L16Live.data != nil || !CheinData.samplesAllowed }
    static func text(_ lang: CheinLang) -> String { CheinCopy(zh: "城瘾 · 我的徽章", en: "Chein · My badges").text(lang) }
    static func text(_ subject: String, _ lang: CheinLang) -> String { subject + " · " + text(lang) }
    static var link: String? { CheinShareLink.link() }

    /// The badge wall's subject: how many badges are lit.
    static func lit(_ count: Int) -> CheinCopy {
        CheinCopy(zh: "已点亮 \(count) 枚勋章", en: count == 1 ? "1 badge lit" : "\(count) badges lit")
    }
}

/// The head's 分享 circle: `L16IconButton` with the share symbol, straight to the system sheet when `L16ShareNow.direct`.
struct L16ShareIconButton: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    /// What the page shares (the badge's name, the lit count); nil draws no 分享.
    let subject: CheinCopy?
    private let label = CheinCopy(zh: "分享", en: "Share")

    var body: some View {
        if let subject, !subject.text(lang).isEmpty {
            share(subject.text(lang))
        }
    }

    @ViewBuilder private func share(_ subject: String) -> some View {
        if L16ShareNow.direct {
            CheinShareNow(title: subject, text: L16ShareNow.text(subject, lang), link: L16ShareNow.link) {
                // A plain bar symbol, as `L16IconButton` draws it: the system draws the glass.
                Image(systemName: "square.and.arrow.up")
            }
            .foregroundStyle(CheinColor.textPrimary)
            .accessibilityLabel(Text(label.text(lang)))
        } else {
            L16IconButton(systemName: "square.and.arrow.up", label: label) { bus.share() }
        }
    }
}

/// A full-width 分享 (`CheinButton`), straight to the system sheet when `L16ShareNow.direct`.
struct L16ShareButton: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let title: CheinCopy
    var kind: CheinButton.Kind = .primary
    /// What the page shares (the badge's name); nil or empty draws no 分享.
    let subject: CheinCopy?

    var body: some View {
        if let subject, !subject.text(lang).isEmpty {
            let shown = subject.text(lang)
            if L16ShareNow.direct {
                CheinButton.share(title.text(lang), kind: kind, shareTitle: shown, text: L16ShareNow.text(shown, lang), link: L16ShareNow.link)
            } else {
                CheinButton(title.text(lang), kind: kind) { bus.share() }
            }
        }
    }
}

struct L16ActionButton: View {
    let title: String
    var systemName: String?
    var kind: CheinButton.Kind = .secondary
    var trailing = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            HStack(spacing: CheinRadius.xs) {
                if let systemName, !trailing {
                    Image(systemName: systemName)
                        .font(.chein(.body, weight: .semibold))
                }
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let systemName, trailing {
                    Image(systemName: systemName)
                        .font(.chein(.footnote, weight: .semibold))
                }
            }
            .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .padding(.horizontal, CheinSpace.side)
            .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L16Press())
        .cheinHaptic(.medium, trigger: taps)
    }
}

struct L16CompactButton: View {
    let title: String
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L16Press())
        .cheinHaptic(.medium, trigger: taps)
    }
}

struct L16Link: View {
    let title: String
    var centered = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            Text(title)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(centered ? .center : .leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: centered ? .infinity : nil, minHeight: CheinHit.minimum, alignment: centered ? .center : .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(L16Press())
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L16FillTabs: View {
    @Environment(\.cheinLang) private var lang
    let titles: [CheinCopy]
    @Binding var index: Int
    @State private var taps = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(titles.indices, id: \.self) { i in
                    Button {
                        index = i
                        taps += 1
                    } label: {
                        Text(titles[i].text(lang))
                            .font(.chein(.subhead, weight: index == i ? .bold : .semibold))
                            .foregroundStyle(index == i ? CheinColor.textPrimary : CheinColor.textTertiary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .padding(.horizontal, CheinRadius.xs)
                            .overlay(alignment: .bottom) {
                                Capsule()
                                    .fill(index == i ? CheinColor.textPrimary : Color.clear)
                                    .frame(height: CheinRadius.xs / 2)
                            }
                    }
                    .buttonStyle(L16Press())
                    .accessibilityAddTraits(index == i ? .isSelected : AccessibilityTraits())
                }
            }
            Rectangle()
                .fill(CheinColor.secondaryFill)
                .frame(height: CheinRadius.xs / CheinRadius.xs)
        }
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L16Segment: View {
    @Environment(\.cheinLang) private var lang
    let titles: [CheinCopy]
    let index: Int
    let select: (Int) -> Void
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { i in
                Button {
                    select(i)
                    taps += 1
                } label: {
                    Text(titles[i].text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(index == i ? CheinColor.primaryText : CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: CheinHit.minimum)
                        .padding(.horizontal, CheinSpace.side)
                        .background(index == i ? CheinColor.primaryFill : Color.clear, in: Capsule())
                }
                .buttonStyle(L16Press())
                .accessibilityAddTraits(index == i ? .isSelected : AccessibilityTraits())
            }
        }
        .padding(CheinRadius.xs / 2)
        .background(CheinColor.surface, in: Capsule())
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L16Wrap: Layout {
    var spacing: CGFloat = CheinSpace.side

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 0
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }
        return CGSize(width: maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }
    }
}

struct L16Confetti: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let token: Int
    @State private var falling = false

    private let tones: [Color] = [
        CheinColor.warning, CheinColor.success, CheinColor.accent,
        CheinColor.textTertiary, CheinColor.textSecondary, CheinColor.textPrimary
    ]

    var body: some View {
        Group {
            if token > 0, !reduceMotion {
                GeometryReader { geo in
                    ZStack {
                        ForEach(0..<24, id: \.self) { index in
                            Capsule()
                                .fill(tones[index % tones.count])
                                .frame(width: CheinRadius.xs, height: CheinRadius.s)
                                .rotationEffect(.degrees(Double(index * 15)))
                                .position(
                                    x: geo.size.width * xFraction(index),
                                    y: falling ? geo.size.height + CheinSpace.rowHeight : -CheinSpace.side
                                )
                                .animation(CheinMotion.pop.delay(Double(index % 8) * 0.04), value: falling)
                        }
                    }
                }
                .allowsHitTesting(false)
                .onAppear { falling = true }
            }
        }
        .id(token)
    }

    private func xFraction(_ index: Int) -> CGFloat {
        CGFloat((index * 37 % 90) + 5) / 100
    }
}

struct L16TextButton: View {
    let title: String
    var systemName: String?
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            HStack(spacing: CheinRadius.xs) {
                if let systemName {
                    Image(systemName: systemName)
                        .font(.chein(.body, weight: .semibold))
                }
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16Press())
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L16Submit: View {
    let title: String
    let ready: Bool
    let missing: String
    let action: () -> Void
    @State private var note: String?
    @State private var warn = 0

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            CheinButton(title) {
                if ready {
                    note = nil
                    action()
                } else {
                    note = missing
                    warn += 1
                }
            }
            .opacity(ready ? 1 : 0.35)
            .cheinHaptic(.warning, trigger: warn)
            if let note {
                Text(note)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

struct L16Card<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L16Group<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }
}

struct L16Section: View {
    let title: String
    var trailing: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinSpace.side)
            if let trailing {
                Text(trailing)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.trailing)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }
}

struct L16Meter: View {
    let fraction: Double
    var fill: Color = CheinColor.success

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.secondaryFill)
                Capsule()
                    .fill(fill)
                    .frame(width: max(0, geo.size.width * fraction))
            }
        }
        .frame(height: CheinRadius.xs)
        .accessibilityValue(Text("\(Int((fraction * 100).rounded()))"))
    }
}

struct L16Tag: View {
    let text: String
    var tone: L16Tone = .secondary

    var body: some View {
        Text(text)
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(tone.color)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.xs)
            .background(CheinColor.secondaryFill, in: Capsule())
    }
}

struct L16Status: View {
    @Environment(\.cheinLang) private var lang
    var symbol: String = "tray"
    var spinning = false
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        L16StateLayout(symbol: symbol, spinning: spinning, title: title, detail: detail) {
            if let actionTitle, let action {
                L16StatePill(title: actionTitle.text(lang), action: action)
                    .l16StateActionGap()
            }
        }
    }
}

struct L16Skeleton: View {
    var rows: Int = 4

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            ForEach(0..<rows, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.rowHeight)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .l16LoadingLabel()
    }
}

struct L16ListSkeleton: View {
    var body: some View {
        VStack(spacing: CheinSpace.side) {
            ForEach(0..<5, id: \.self) { _ in
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                        .fill(CheinColor.surface)
                        .frame(width: CheinSpace.rowHeight * 2 - CheinRadius.s, height: CheinSpace.rowHeight + CheinRadius.xs)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                            .fill(CheinColor.surface)
                            .frame(maxWidth: .infinity)
                            .frame(height: CheinSpace.side)
                            .padding(.trailing, CheinSpace.rowHeight)
                        RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                            .fill(CheinColor.surface)
                            .frame(maxWidth: .infinity)
                            .frame(height: CheinRadius.s)
                            .padding(.trailing, CheinSpace.rowHeight + CheinSpace.titleToContent)
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .l16LoadingLabel()
    }
}

struct L16Banner: View {
    let text: String
    var systemName: String = "exclamationmark.triangle"
    var tone: Color = CheinColor.warning

    var body: some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Image(systemName: systemName)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(tone)
            Text(text)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L16LinkRow: View {
    let title: String
    var subtitle: String?
    var value: String?
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    // `.cell .tx b { font: 500 17px }`
                    Text(title)
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: CheinSpace.side)
                if let value {
                    Text(value)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.trailing)
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16Press())
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L16TextArea: View {
    let placeholder: String
    @Binding var text: String
    var limit: Int

    var body: some View {
        VStack(alignment: .trailing, spacing: CheinRadius.xs) {
            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, CheinRadius.xs)
                        .padding(.leading, CheinRadius.xs)
                }
                TextEditor(text: $text)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: CheinSpace.fieldHeight * 2)
                    .onChange(of: text) { _, newValue in
                        if newValue.count > limit {
                            text = String(newValue.prefix(limit))
                        }
                    }
            }
            Text("\(min(text.count, limit))/\(limit)")
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}

struct L16Segments: View {
    @Environment(\.cheinLang) private var lang
    let titles: [CheinCopy]
    @Binding var index: Int
    @State private var taps = 0

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(titles.indices, id: \.self) { i in
                    CheinChip(titles[i].text(lang), isOn: index == i) {
                        index = i
                        taps += 1
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .cheinHaptic(.selection, trigger: taps)
    }
}

final class L16Covers: ObservableObject {
    @Published var depth = 0
}


struct L16Spin: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.8) / 0.8
            Circle()
                .trim(from: 0, to: 0.72)
                .stroke(CheinColor.textSecondary, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .frame(width: CheinSpace.titleToContent + CheinRadius.xs, height: CheinSpace.titleToContent + CheinRadius.xs)
                .rotationEffect(.degrees(reduceMotion ? 0 : turn * 360))
        }
        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        .l16LoadingLabel()
    }
}

struct L16Arrive<Content: View>: View {
    var index: Int = 0
    @ViewBuilder var content: () -> Content
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content()
            .opacity(shown || reduceMotion ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : CheinRadius.xs)
            .scaleEffect(shown || reduceMotion ? 1 : 0.98)
            .onAppear {
                withAnimation(reduceMotion ? nil : CheinMotion.push.delay(Double(index) * 0.04)) {
                    shown = true
                }
            }
    }
}

struct L16PopIn<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content()
            .scaleEffect(shown || reduceMotion ? 1 : 0.4)
            .opacity(shown || reduceMotion ? 1 : 0)
            .onAppear {
                withAnimation(reduceMotion ? nil : CheinMotion.pop) { shown = true }
            }
    }
}

struct L16GlassIn<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content()
            .opacity(shown || reduceMotion ? 1 : 0.6)
            .onAppear {
                withAnimation(reduceMotion ? nil : CheinMotion.glass.delay(0.17)) { shown = true }
            }
    }
}

/// Native sheet. `covers.depth` counts open sheets so share opens from the topmost one.
struct L16SheetHost<Item: Identifiable, Sheet: View, Base: View>: View {
    var base: Base
    @Binding var item: Item?
    var full: Bool
    var sheet: (Item) -> Sheet
    @EnvironmentObject private var covers: L16Covers
    @EnvironmentObject private var bus: L16Bus
    @State private var level: Int?

    var body: some View {
        base.sheet(item: $item) { value in
            sheet(value)
                .cheinPresentation(full ? .tall : .medium)
                .overlay { L16ShareLayer(level: (level ?? covers.depth) + 1) }
                .environmentObject(covers)
                .environmentObject(bus)
                .onAppear {
                    guard level == nil else { return }
                    level = covers.depth
                    covers.depth += 1
                }
                .onDisappear {
                    guard level != nil else { return }
                    covers.depth = max(0, covers.depth - 1)
                    level = nil
                }
        }
    }
}

/// Share (C), presented from whichever level is on top.
struct L16ShareLayer: View {
    let level: Int
    @EnvironmentObject private var covers: L16Covers
    @EnvironmentObject private var bus: L16Bus

    var body: some View {
        if bus.showShare, covers.depth == level {
            CheinSheetHost(kind: .medium, onClose: { bus.showShare = false }) {
                L16ShareSheet().environmentObject(bus)
            }
        }
    }
}

extension View {
    func l16Sheet<Item: Identifiable, Sheet: View>(item: Binding<Item?>, full: Bool = false, @ViewBuilder content: @escaping (Item) -> Sheet) -> some View {
        L16SheetHost(base: self, item: item, full: full, sheet: content)
    }

    func l16Sheet<Sheet: View>(isPresented: Binding<Bool>, full: Bool = false, @ViewBuilder content: @escaping () -> Sheet) -> some View {
        let binding = Binding<L16Flag?>(
            get: { isPresented.wrappedValue ? L16Flag() : nil },
            set: { isPresented.wrappedValue = $0 != nil }
        )
        return l16Sheet(item: binding, full: full) { _ in content() }
    }
}

private struct L16Flag: Identifiable {
    let id = "presented"
}

struct L16Sheet<Content: View>: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    let title: CheinCopy
    /// A short sheet: header and content are one kit `cheinSheetBody`, so the medium sheet is as tall as its content.
    var fits = false
    var ready: Bool?
    var missing: String?
    var onConfirm: (() -> Void)?
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                // UI-STANDARD §7, as the kit's sheet bar: Close leading, the confirm trailing.
                CheinRoundButton(systemName: "xmark", label: CheinCopy(zh: "关闭", en: "Close").text(lang)) { dismiss() }
                Text(title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityHidden(title.zh.isEmpty)
                if let onConfirm {
                    CheinFormConfirm(isComplete: ready ?? true, missing: missing ?? "", action: onConfirm)
                }
            }
            .padding(.top, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
            L16SheetScroll(fits: fits) {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    content()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, CheinSpace.sectionTop + CheinSpace.side)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .padding(.horizontal, CheinSpace.side)
        .l16FitsContent(fits)
    }
}

/// The body scroll of an L16 sheet. A short sheet (`fits`) has none of its own: the whole sheet is one kit
/// `cheinSheetBody` (`l16FitsContent`), never a scroll view inside another.
struct L16SheetScroll<Content: View>: View {
    var fits: Bool
    @ViewBuilder var content: () -> Content

    var body: some View {
        if fits {
            content()
        } else {
            ScrollView { content() }
        }
    }
}

extension View {
    /// A short L16 sheet as tall as its content: the kit's `cheinSheetBody`, which scrolls only when the content
    /// outgrows the sheet (largest text, keyboard up). Other sheets stay as they are.
    @ViewBuilder
    func l16FitsContent(_ fits: Bool) -> some View {
        if fits {
            cheinSheetBody()
                .scrollDismissesKeyboard(.interactively)
        } else {
            self
        }
    }
}

struct L16ShareSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus

    private let items: [(CheinCopy, String, CheinCopy)] = [
        (CheinCopy(zh: "微信好友", en: "WeChat friends"), "bubble.left", CheinCopy(zh: "已发送给微信好友", en: "Sent to a WeChat friend")),
        (CheinCopy(zh: "朋友圈", en: "Moments"), "sparkles", CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")),
        (CheinCopy(zh: "复制链接", en: "Copy link"), "link", CheinCopy(zh: "已复制链接", en: "Link copied")),
        (CheinCopy(zh: "生成海报", en: "Create poster"), "photo", CheinCopy(zh: "海报已生成，长按可保存", en: "Poster is ready. Touch and hold to save it.")),
        (CheinCopy(zh: "保存图片", en: "Save image"), "square.and.arrow.down", CheinCopy(zh: "已保存到相册", en: "Saved to Photos")),
    ]

    var body: some View {
        L16Sheet(title: CheinCopy(zh: "分享", en: "Share"), fits: true) {
            if L16Live.data != nil || !CheinData.samplesAllowed {
                // Live and Release: the system share sheet and a real copy, not the prototype targets' banner-only success.
                let text = L16ShareNow.text(lang)
                CheinShareTargets(title: text, text: text, link: L16ShareNow.link) {
                    bus.showShare = false
                    bus.say(CheinShareTargets.copied, lang: lang)
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        ForEach(items.indices, id: \.self) { i in
                            shareButton(items[i])
                        }
                    }
                }
            }
        }
    }

    private func shareButton(_ item: (CheinCopy, String, CheinCopy)) -> some View {
        Button {
            bus.showShare = false
            bus.say(item.2, lang: lang)
        } label: {
            VStack(spacing: CheinRadius.xs) {
                L16GlassIn {
                    Image(systemName: item.1)
                        .font(.chein(.title3))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                        .background(.ultraThinMaterial, in: Circle())
                }
                Text(item.0.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: CheinSpace.rowHeight + CheinSpace.titleToContent)
            }
            .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L16Press())
        .accessibilityLabel(Text(item.0.text(lang)))
    }
}

struct L16DialogView: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let spec: L16DialogSpec

    var body: some View {
        CheinAlertHost(
            spec.title.text(lang),
            message: spec.message.text(lang),
            actions: [
                CheinPopupAction(spec.confirm.text(lang), role: spec.destructive ? .destructive : .standard) {
                    let action = spec.onConfirm
                    bus.closeDialog()
                    action()
                }
            ],
            cancel: spec.cancel.text(lang),
            onClose: bus.closeDialog
        )
        .id(spec.id)
    }
}

extension View {
    @ViewBuilder
    func l16SheetChrome(full: Bool = false) -> some View {
        #if os(iOS)
        self
            .presentationDetents(full ? [.large] : [.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(CheinColor.ground)
        #else
        self.presentationBackground(CheinColor.ground)
        #endif
    }
}

struct L16Toast: View {
    let text: String
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack {
            Spacer()
            Text(text)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.primaryFill, in: Capsule())
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.sectionTop)
                .offset(y: shown || reduceMotion ? 0 : CheinSpace.sectionTop)
                .opacity(shown || reduceMotion ? 1 : 0)
        }
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { shown = true }
        }
    }
}

struct L16Push: Hashable {
    let id: UUID
}

private enum L16PushedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// A destination this lane pushed onto the navigation stack: the system bar and back pop it.
    var l16Pushed: Bool {
        get { self[L16PushedKey.self] }
        set { self[L16PushedKey.self] = newValue }
    }
}

extension ToolbarItemPlacement {
    static var l16Lead: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .navigation
        #endif
    }

    static var l16Trail: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}

extension View {
    @ViewBuilder
    func l16TitleMode(large: Bool) -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(large ? .large : .inline)
        #else
        self
        #endif
    }
}

/// True while a page's own sheet or layer is up, so the system swipe must not pop the page under it.
struct L16SwipeLocked: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// The one system-swipe gate of a page: a sheet or layer of the page itself, a cover or a dialog holds the swipe.
enum L16SwipeGate {
    static func holds(locked: Bool, coverDepth: Int, dialog: Bool) -> Bool {
        locked || coverDepth > 0 || dialog
    }
}

/// The lane's first page, with the same system-swipe gate as a pushed page: when another lane pushed this lane, the
/// swipe on the first page pops the whole lane, so a cover or dialog over it must hold it (lane-back-1224).
private struct L16RootPage<Page: View>: View {
    @ObservedObject var covers: L16Covers
    @ObservedObject var bus: L16Bus
    @ViewBuilder let page: () -> Page
    @State private var locked = false

    var body: some View {
        page()
            .onPreferenceChange(L16SwipeLocked.self) { locked = $0 }
            .cheinSystemSwipeBack(L16SwipeGate.holds(locked: locked, coverDepth: covers.depth, dialog: bus.dialog != nil) ? false : nil)
    }
}

/// A pushed destination, with the one system-swipe gate for its page.
private struct L16PushedPage<Page: View>: View {
    let push: L16Push
    let stack: [L16Dest]
    @ObservedObject var covers: L16Covers
    @ObservedObject var bus: L16Bus
    @ViewBuilder let page: (L16Dest) -> Page
    @State private var locked = false

    var body: some View {
        if let dest = stack.first(where: { $0.id == push.id }) {
            page(dest)
                .environment(\.l16Pushed, true)
                .onPreferenceChange(L16SwipeLocked.self) { locked = $0 }
                .cheinSystemSwipeBack(L16SwipeGate.holds(locked: locked, coverDepth: covers.depth, dialog: bus.dialog != nil) ? false : nil)
        }
    }
}

public struct L16Screen: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLocalBack) private var localBack
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var bus = L16Bus()
    @StateObject private var covers = L16Covers()
    @State private var stack: [L16Dest]

    public init(pageID: String, state: String = "normal", param: String? = nil, memberID: Int? = nil) {
        var shown = state
        var member = memberID
        var subject = param
        #if DEBUG
        // `<page>@live` (CheinHost, previews): the page's live view with scripted answers (L16LiveSample.swift).
        if state == "live", CheinData.samplesAllowed {
            L16LiveSample.install()
            shown = "normal"
            if pageID == "report" { member = member ?? L16LiveSample.reportedMember }
            if pageID == "character" { subject = subject ?? L16LiveSample.characterTopic }
            if pageID == "report-detail" { subject = subject ?? L16LiveSample.decidedReport }
        }
        #endif
        _stack = State(initialValue: [L16Dest(pageID: pageID, state: shown, param: subject, memberID: member)])
    }

    public var body: some View {
        // Each destination is a real navigation push: the system back and edge swipe pop exactly one.
        CheinLaneStack(path: pushes) {
            if let root = stack.first {
                L16RootPage(covers: covers, bus: bus) { page(root) }
            }
        } destination: { push in
            L16PushedPage(push: push, stack: stack, covers: covers, bus: bus) { page($0) }
        } chrome: { content in
            content
                .overlay { if let dialog = bus.dialog { L16DialogView(spec: dialog) } }
                .overlay { if let toast = bus.toast { L16Toast(text: toast) } }
                .environmentObject(bus)
                .environmentObject(covers)
        }
        .overlay { L16ShareLayer(level: 0) }
        .environmentObject(bus)
        .environmentObject(covers)
        .preference(key: CheinInnerNavigation.self, value: stack.count > 1 || covers.depth > 0)
        .onChange(of: bus.pushToken) { _, _ in
            guard let dest = bus.pending else { return }
            bus.pending = nil
            if dest.pageID == "roam", let rootTab {
                rootTab("roam", nil, nil)
                return
            }
            stack.append(dest)
        }
        .onChange(of: bus.popToken) { _, _ in
            guard stack.count > 1 else {
                if let localBack { localBack(); return }
                if !CheinRoute.exitRoute() {
                    bus.say(CheinCopy(zh: "已返回", en: "Went back"), lang: lang)
                }
                return
            }
            stack.removeLast()
        }
    }

    /// The destinations above the root as the lane path; a system pop drops them from the stack.
    private var pushes: Binding<[L16Push]> {
        Binding(
            get: { stack.dropFirst().map { L16Push(id: $0.id) } },
            set: { next in
                let kept = Set(next.map(\.id))
                stack = Array(stack.prefix(1)) + stack.dropFirst().filter { kept.contains($0.id) }
            }
        )
    }

    @ViewBuilder
    private func page(_ dest: L16Dest) -> some View {
        if L16Live.data != nil, sessionPage != nil, dest.showsBadgeWall {
            CheinRoutedPage(id: "p3-badge-wall")
                .environment(\.cheinLocalBack, { bus.pop() })
        } else if L16Live.data != nil, let target = dest.liveTargetID {
            livePage(dest, target: target)
        } else if let sessionPage, let entry = dest.growthSessionID {
            if let path = CheinSessionPage.path(for: entry) {
                sessionPage(path)
                    .environment(\.cheinLocalBack, { bus.pop() })
            } else {
                L16Page(title: CheinCopy(zh: "暂不可用", en: "Unavailable"), large: false) {
                    L16Status(
                        title: CheinCopy(zh: "暂时无法查看记录", en: "Records are unavailable"),
                        detail: CheinCopy(zh: "未提交任何内容。", en: "Nothing was submitted.")
                    )
                }
            }
        } else {
            localPage(dest)
        }
    }

    /// Live replacement for a bridged destination: the lane's own native page, or another lane's native page for a
    /// borrowed section (never an old screen: those ids are in `nativeWhenLive`).
    @ViewBuilder
    private func livePage(_ dest: L16Dest, target: String) -> some View {
        if target == dest.pageID {
            localPage(dest)
        } else if L16Growth.pages.contains(where: { $0.id == target }) {
            localPage(L16Dest(pageID: target, state: dest.state, param: nil))
        } else {
            CheinRoutedPage(id: target, state: dest.state) {
                L16Page(title: CheinCopy(zh: "暂不可用", en: "Unavailable"), large: false) {
                    L16Status(title: CheinCopy(zh: "暂时无法查看记录", en: "Records are unavailable"))
                }
            }
            .environment(\.cheinLocalBack, { bus.pop() })
        }
    }

    @ViewBuilder
    private func localPage(_ dest: L16Dest) -> some View {
        switch dest.pageID {
        case "character":
            CharacterPage(state: dest.state, topicID: dest.characterTopic)
        case "orient-score":
            OrientScorePage(state: dest.state)
        case "badges":
            BadgesPage(state: dest.state)
        case "badge-3d":
            Badge3DPage(state: dest.state, name: dest.param)
        case "growth":
            GrowthCenterPage(state: dest.state)
        case "leaderboard":
            LeaderboardPage(state: dest.state)
        case "video-bounty":
            VideoBountyPage(state: dest.state, campaign: dest.param)
        case "collection-book":
            CollectionBookPage(state: dest.state, deck: dest.param)
        case "report", "report-list", "report-detail":
            reportPage(dest)
        case "complaint":
            ComplaintPage(state: dest.state)
        case "appeal":
            AppealPage(state: dest.state)
        case "invite":
            InvitePage(state: dest.state)
        default:
            CheinRoutedPage(id: dest.pageID, state: dest.state, params: dest.params.isEmpty ? dest.param.map { ["id": $0] } ?? [:] : dest.params) {
                L16Status(
                    symbol: "questionmark",
                    title: CheinCopy(zh: "页面未完成", en: "This page is not ready"),
                    detail: CheinCopy(zh: dest.pageID, en: dest.pageID)
                )
            }
        }
    }

    @ViewBuilder
    private func reportPage(_ dest: L16Dest) -> some View {
        let history = CheinSessionPage.path(for: "report-list")
        switch L16ReportRoute(dest, hosted: sessionPage != nil, live: L16Live.data != nil, safety: L16Live.safety != nil) {
        case .member(let memberID):
            ReportPage(state: "normal", target: "用户", memberID: memberID)
        case .missingTarget:
            L16MissingReportTarget(canViewHistory: history != nil && (L16Live.data?.reportHistoryOpen ?? true))
        case .history:
            if let sessionPage, let history {
                sessionPage(history)
                    .environment(\.cheinLocalBack, { bus.pop() })
            } else {
                L16Page(title: CheinCopy(zh: "我的举报", en: "My reports")) {
                    L16Status(title: CheinCopy(zh: "举报记录暂不可用", en: "Report history is unavailable"))
                }
            }
        case .preview:
            switch dest.pageID {
            case "report-list": ReportListPage(state: dest.state)
            case "report-detail": ReportDetailPage(state: dest.state, reportID: dest.param)
            default: ReportPage(state: dest.state, target: dest.param)
            }
        }
    }
}

/// VoiceOver for a loading placeholder or a busy control, in the player's language (was "Loading" in English only).
private struct L16LoadingSpeech: ViewModifier {
    @Environment(\.cheinLang) private var lang
    /// nil: the element's name is 正在加载; true / false: a value that says 正在加载 only while busy.
    let busy: Bool?

    func body(content: Content) -> some View {
        let text = CheinCopy(zh: "正在加载", en: "Loading").text(lang)
        if let busy {
            content.accessibilityValue(Text(busy ? text : ""))
        } else {
            content.accessibilityLabel(Text(text))
        }
    }
}

extension View {
    /// The element is a loading placeholder: VoiceOver says 正在加载 / Loading.
    func l16LoadingLabel() -> some View {
        modifier(L16LoadingSpeech(busy: nil))
    }

    /// The control says 正在加载 / Loading as its value while `busy`.
    func l16LoadingValue(_ busy: Bool) -> some View {
        modifier(L16LoadingSpeech(busy: busy))
    }
}
