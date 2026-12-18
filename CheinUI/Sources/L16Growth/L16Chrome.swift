import CheinRoute
import SwiftUI
import CheinDesign

enum L16Network {
    static let detail = CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment.")
}

enum L16Tone {
    case warning, success, accent, seal, destructive, secondary

    var color: Color {
        switch self {
        case .warning: CheinColor.warning
        case .success: CheinColor.success
        case .accent: CheinColor.accent
        case .seal: CheinColor.sealInk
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
            CheinCopy(zh: "已打开对局", en: "Opened the session")
        case "play-hub":
            CheinCopy(zh: "已打开玩法", en: "Opened play")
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

    /// With live data registered (signed in): the native page shown instead of the borrowed old screen.
    /// Own pages read L16GrowthData; borrowed sections open the other lane's native page (all in
    /// `CheinSessionPage.nativeWhenLive`, so the central router does not bridge them either).
    var liveTargetID: String? {
        switch pageID {
        case "video-bounty", "appeal", "badge-3d": pageID
        // Role card and orient score are reached from a participation (topic + activity); the live entry is the
        // native participation list, as the old bridge did (no participation id reaches this lane).
        case "orient-score", "character": "participation-list"
        case "collection-book": growthSessionID
        default: nil
        }
    }
}

enum L16ReportRoute: Equatable {
    case preview, missingTarget, history

    init(_ dest: L16Dest, hosted: Bool, live: Bool = false) {
        let records = dest.pageID == "report-list" || dest.pageID == "report-detail"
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

    func push(_ pageID: String, state: String = "normal", param: String? = nil, lang: CheinLang) {
        let id = CheinLink.to(pageID)
        if L16Growth.pages.contains(where: { $0.id == id }) || CheinRoute.canOpen(id) {
            pending = L16Dest(pageID: id, state: state, param: param)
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

/// `.glass-btn:active{transform:scale(.9)}` on the spring curve.
struct L16GlassPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L16ScrollKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct L16Page<Content: View>: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let title: CheinCopy
    var large: Bool
    var collapses: Bool
    private let trail: () -> AnyView
    private let footer: () -> AnyView
    private let content: () -> Content
    @State private var scroll: CGFloat = 0

    init(title: CheinCopy, large: Bool = true, collapses: Bool = true, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.large = large
        self.collapses = collapses
        self.trail = { AnyView(EmptyView()) }
        self.footer = { AnyView(EmptyView()) }
        self.content = content
    }

    init<Trail: View>(title: CheinCopy, large: Bool = true, collapses: Bool = true, @ViewBuilder trail: @escaping () -> Trail, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.large = large
        self.collapses = collapses
        self.trail = { AnyView(trail()) }
        self.footer = { AnyView(EmptyView()) }
        self.content = content
    }

    init<Footer: View>(title: CheinCopy, large: Bool = true, collapses: Bool = true, @ViewBuilder footer: @escaping () -> Footer, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.large = large
        self.collapses = collapses
        self.trail = { AnyView(EmptyView()) }
        self.footer = { AnyView(footer()) }
        self.content = content
    }

    var body: some View {
        VStack(spacing: 0) {
            nav
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: L16ScrollKey.self,
                            value: proxy.frame(in: .named("l16")).minY
                        )
                    }
                    .frame(height: 0)
                    if large {
                        Text(title.text(lang))
                            .font(.chein(.largeTitle, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                            .opacity(collapses ? max(0, 1 - scroll) : 1)
                            .accessibilityAddTraits(.isHeader)
                    }
                    content()
                    Color.clear.frame(height: CheinSpace.sectionTop)
                }
            }
            .coordinateSpace(name: "l16")
            .onPreferenceChange(L16ScrollKey.self) { value in
                let y = max(0, -value)
                scroll = min(1, y / CheinSpace.fieldHeight)
            }
            footer()
        }
        .background { CheinAmbientGround() }
    }

    private var nav: some View {
        ZStack {
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.rowHeight)
                .opacity(large ? (collapses ? scroll : 0) : 1)
        }
        // Full width, so the back chevron and trailing actions sit at the screen edges, not around the title.
        .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
        .background {
            if collapses && scroll > 0 {
                Rectangle().fill(.ultraThinMaterial)
            }
        }
        .overlay(alignment: .leading) {
            CheinBackButton { bus.pop() }
                .padding(.leading, CheinSpace.side)
        }
        .overlay(alignment: .trailing) {
            HStack(spacing: 0) { trail() }
                .padding(.trailing, CheinSpace.side)
        }
    }
}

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
                .font(.chein(.body, weight: .semibold))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5))
                .contentShape(Circle())
        }
        .buttonStyle(L16GlassPress())
        .foregroundStyle(CheinColor.textPrimary)
        .accessibilityLabel(Text(label.text(lang)))
        .cheinHaptic(.selection, trigger: taps)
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
        CheinColor.destructive, CheinColor.sealInk, CheinColor.textPrimary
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
        VStack(spacing: CheinSpace.side) {
            if spinning {
                L16Spin()
            } else {
                Image(systemName: symbol)
                    .font(.chein(.title1))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            }
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail, !detail.text(lang).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(detail.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                CheinButton(actionTitle.text(lang), action: action)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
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
        .accessibilityLabel(Text("Loading"))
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
        .accessibilityLabel(Text("Loading"))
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

private struct L16SheetControl {
    var move: (CGFloat) -> Void
    var end: (CGFloat, CGFloat) -> Void
    var close: () -> Void
}

private struct L16SheetControlKey: EnvironmentKey {
    static let defaultValue: L16SheetControl? = nil
}

extension EnvironmentValues {
    fileprivate var l16SheetControl: L16SheetControl? {
        get { self[L16SheetControlKey.self] }
        set { self[L16SheetControlKey.self] = newValue }
    }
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
        .accessibilityLabel(Text("Loading"))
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

private struct L16SheetHeight: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value += nextValue()
    }
}

struct L16SheetHost<Item: Identifiable, Sheet: View, Base: View>: View {
    var base: Base
    @Binding var item: Item?
    var full: Bool
    var sheet: (Item) -> Sheet
    @EnvironmentObject private var covers: L16Covers
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var mounted: Item?
    @State private var mountedFull = false
    @State private var measuredHeight: CGFloat = 0
    @State private var open = false
    @State private var drag: CGFloat = 0
    @State private var level = 0
    @State private var counted = false
    @State private var dismisses = 0
    @State private var dragOrigin: CGFloat = 0
    @State private var tracking = false
    @State private var snapArmed = false
    @State private var dismissToken = 0

    var body: some View {
        base
            .allowsHitTesting(mounted == nil)
            .accessibilityHidden(mounted != nil)
            .overlay {
                GeometryReader { geo in
                    if let mounted {
                        let medium = max(geo.size.height * 0.62, 1)
                        let expanded = mountedFull || measuredHeight > medium
                        let panel = expanded
                            ? max(geo.size.height - CheinSpace.sectionTop - CheinSpace.titleToContent, 1)
                            : (measuredHeight > 0 ? measuredHeight : medium)
                        let inset = expanded ? 0 : CheinRadius.xs
                        let covered = counted && covers.depth > level + 1
                        let y = open ? (covered ? CheinRadius.xs : drag) : panel + inset
                        let scrim = open ? max(0, 1 - max(0, drag) / panel) : 0
                        ZStack(alignment: .bottom) {
                            CheinColor.settingsGround
                                .opacity(0.5 * scrim)
                                .ignoresSafeArea()
                                .contentShape(Rectangle())
                                .onTapGesture { dismissSheet() }
                                .accessibilityHidden(true)
                            sheet(mounted)
                                .environment(\.l16SheetControl, L16SheetControl(
                                    move: { translation in
                                        guard !covered else { return }
                                        if tracking == false {
                                            tracking = true
                                            dragOrigin = drag
                                            dismissToken += 1
                                            if open == false {
                                                var reveal = Transaction()
                                                reveal.disablesAnimations = true
                                                withTransaction(reveal) { open = true }
                                            }
                                        }
                                        let raw = dragOrigin + translation
                                        var transaction = Transaction()
                                        transaction.disablesAnimations = true
                                        withTransaction(transaction) {
                                            drag = L16Feel.resist(raw, range: 0...CGFloat.greatestFiniteMagnitude)
                                        }
                                        let inZone = raw > panel * 0.45
                                        if inZone, snapArmed == false {
                                            snapArmed = true
                                            dismisses += 1
                                        } else if inZone == false {
                                            snapArmed = false
                                        }
                                    },
                                    end: { projected, velocity in
                                        guard !covered else { return }
                                        let origin = tracking ? dragOrigin : drag
                                        tracking = false
                                        if origin + projected > panel * 0.45 {
                                            if snapArmed == false { dismisses += 1 }
                                            snapArmed = false
                                            dismissSheet(velocity: velocity)
                                        } else {
                                            snapArmed = false
                                            let motion: Animation? = reduceMotion ? nil : (velocity == 0 ? CheinMotion.sheet : L16Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity))
                                            withAnimation(motion) { drag = 0 }
                                        }
                                    },
                                    close: { dismissSheet() }
                                ))
                                .onPreferenceChange(L16SheetHeight.self) { height in
                                    if height > 0 { measuredHeight = height }
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: panel, alignment: .top)
                                // Keep the measured width stable when larger type promotes a short sheet.
                                .padding(.horizontal, mountedFull ? 0 : CheinRadius.xs - inset)
                                .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
                                .padding(.horizontal, inset)
                                .padding(.bottom, inset)
                                .accessibilityElement(children: .contain)
                                .accessibilityAddTraits(.isModal)
                                .accessibilityAction(.escape) { dismissSheet() }
                                .accessibilityHidden(!open || covered)
                                .scaleEffect(covered ? 0.92 : 1, anchor: .bottom)
                                .offset(y: y)
                        }
                        .animation(reduceMotion ? nil : CheinMotion.sheet, value: covers.depth)
                        .allowsHitTesting(!covered)
                    }
                }
                .allowsHitTesting(mounted != nil)
                .ignoresSafeArea(.container)
            }
            .cheinHaptic(.light, trigger: dismisses)
            .onChange(of: item.map { String(describing: $0.id) } ?? "", initial: true) { _, newValue in
                if newValue.isEmpty {
                    if open { dismissSheet() }
                } else if let item {
                    present(item)
                }
            }
    }

    private func present(_ next: Item) {
        mounted = next
        mountedFull = full
        measuredHeight = 0
        drag = 0
        if !counted {
            level = covers.depth
            covers.depth += 1
            counted = true
        }
        guard !open else { return }
        withAnimation(reduceMotion ? nil : CheinMotion.sheet) { open = true }
    }

    private func dismissSheet(velocity: CGFloat = 0) {
        guard open else { return }
        dismissToken += 1
        let token = dismissToken
        let motion: Animation? = reduceMotion ? nil : (velocity == 0 ? CheinMotion.sheet : L16Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity))
        withAnimation(motion, completionCriteria: .logicallyComplete) {
            drag = 0
            open = false
        } completion: {
            guard token == dismissToken, open == false else { return }
            mounted = nil
            if counted {
                covers.depth = max(0, covers.depth - 1)
                counted = false
            }
        }
        if item != nil { item = nil }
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
    @Environment(\.l16SheetControl) private var control
    let title: CheinCopy
    var ready: Bool?
    var missing: String?
    var onConfirm: (() -> Void)?
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: title.zh.isEmpty ? -CheinRadius.s : 0) {
            VStack(spacing: 0) {
                if control != nil {
                    Capsule()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinSpace.side * 2 + CheinRadius.xs, height: CheinRadius.xs / 2)
                        .padding(.top, CheinRadius.xs)
                        .frame(maxWidth: .infinity)
                        .frame(height: CheinRadius.sheet, alignment: .top)
                        .accessibilityLabel(Text(CheinCopy(zh: "调整高度", en: "Adjust height").text(lang)))
                }
                if !title.zh.isEmpty {
                    HStack(spacing: CheinRadius.xs) {
                        closeButton
                        Text(title.text(lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity)
                            .accessibilityAddTraits(.isHeader)
                        if let onConfirm {
                            CheinFormConfirm(isComplete: ready ?? true, missing: missing ?? "", action: onConfirm)
                        } else {
                            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                    }
                    .padding(.bottom, CheinSpace.side)
                }
            }
            .frame(minHeight: CheinHit.minimum + CheinRadius.s, alignment: .top)
            .overlay(alignment: .topLeading) {
                if title.zh.isEmpty { closeButton.padding(.top, CheinRadius.s) }
            }
            .contentShape(Rectangle())
            .simultaneousGesture(headerDrag)
            .background {
                GeometryReader { geo in
                    Color.clear.preference(key: L16SheetHeight.self, value: geo.size.height)
                }
            }
            .zIndex(1)
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    content()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, CheinSpace.sectionTop + CheinSpace.side)
                .background {
                    GeometryReader { geo in
                        Color.clear.preference(key: L16SheetHeight.self, value: geo.size.height)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var closeButton: some View {
        L16GlassIn {
            CheinGlassClose {
                if let control { control.close() } else { dismiss() }
            }
        }
    }

    private var headerDrag: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                control?.move(value.translation.height)
            }
            .onEnded { value in
                control?.end(value.predictedEndTranslation.height, value.velocity.height)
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
        L16Sheet(title: CheinCopy(zh: "分享", en: "Share")) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    ForEach(items.indices, id: \.self) { i in
                        shareButton(items[i])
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let spec: L16DialogSpec
    @State private var taps = 0
    @State private var shown = false

    var body: some View {
        ZStack {
            CheinColor.secondaryFill
                .opacity(shown || reduceMotion ? 1 : 0)
                .ignoresSafeArea()
                .onTapGesture { bus.closeDialog() }
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if spec.destructive {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.chein(.title2))
                        .foregroundStyle(CheinColor.warning)
                        .frame(maxWidth: .infinity)
                }
                Text(spec.title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                Text(spec.message.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                if spec.destructive {
                    Button {
                        taps += 1
                        let action = spec.onConfirm
                        bus.closeDialog()
                        action()
                    } label: {
                        Text(spec.confirm.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.destructive, in: Capsule())
                    }
                    .buttonStyle(L16Press())
                    .cheinHaptic(.light, trigger: taps)
                } else {
                    CheinButton(spec.confirm.text(lang)) {
                        let action = spec.onConfirm
                        bus.closeDialog()
                        action()
                    }
                }
                CheinButton(spec.cancel.text(lang), kind: .secondary) {
                    bus.closeDialog()
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(CheinSpace.side)
            .scaleEffect(shown || reduceMotion ? 1 : 0.6)
            .opacity(shown || reduceMotion ? 1 : 0)
        }
        .accessibilityAddTraits(.isModal)
        .onAppear {
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { shown = true }
        }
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

public struct L16Screen: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLocalBack) private var localBack
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var bus = L16Bus()
    @StateObject private var covers = L16Covers()
    @State private var stack: [L16Dest]
    @State private var dragX: CGFloat = 0
    @State private var swiping = false
    @State private var width: CGFloat = 1
    @State private var leaving = false
    @State private var swipeFinish = 0
    @State private var swipeCancel = 0
    @State private var dragOrigin: CGFloat = 0
    @State private var snapArmed = false
    @State private var crossed = false
    @State private var popToken = 0
    @State private var popTask: Task<Void, Never>?

    public init(pageID: String, state: String = "normal", param: String? = nil) {
        _stack = State(initialValue: [L16Dest(pageID: pageID, state: state, param: param)])
    }

    public var body: some View {
        let topID = stack.last?.id
        let underID = stack.dropLast().last?.id
        ZStack {
            GeometryReader { geo in
                let pageWidth = max(geo.size.width, 1)
                ZStack {
                    // Keep each destination's local state until that UUID leaves the stack.
                    ForEach(stack) { dest in
                        let isTop = dest.id == topID
                        let progress = min(1, max(0, dragX / pageWidth))
                        page(dest)
                            .opacity(isTop || dest.id == underID ? 1 : 0)
                            .offset(x: isTop ? dragX : -pageWidth * 0.3 * (1 - progress))
                            .allowsHitTesting(isTop)
                            .accessibilityHidden(!isTop)
                            .gesture(backSwipe(pageWidth), including: isTop ? (covers.depth > 0 ? .subviews : .all) : .none)
                    }
                }
                .onAppear { width = pageWidth }
                .onChange(of: pageWidth) { _, newValue in width = newValue }
            }
            if let dialog = bus.dialog {
                L16DialogView(spec: dialog)
            }
            if let toast = bus.toast {
                L16Toast(text: toast)
            }
        }
        .l16Sheet(isPresented: $bus.showShare) {
            L16ShareSheet()
        }
        .environmentObject(bus)
        .environmentObject(covers)
        .cheinHaptic(.light, trigger: swipeFinish)
        .preference(key: CheinInnerNavigation.self, value: stack.count > 1 || covers.depth > 0)
        .cheinHaptic(.selection, trigger: swipeCancel)
        .onChange(of: bus.pushToken) { _, _ in
            guard let dest = bus.pending else { return }
            if dest.pageID == "roam", let rootTab {
                bus.pending = nil
                rootTab("roam", nil, nil)
                return
            }
            stack.append(dest)
            bus.pending = nil
            dragX = width
            withAnimation(reduceMotion ? nil : CheinMotion.push) { dragX = 0 }
        }
        .onChange(of: bus.popToken) { _, _ in
            guard stack.count > 1 else {
                if let localBack { localBack(); return }
                if !CheinRoute.exitRoute() {
                    bus.say(CheinCopy(zh: "已返回", en: "Went back"), lang: lang)
                }
                return
            }
            finishPop(animation: CheinMotion.push)
        }
    }

    private func finishPop(animation: Animation) {
        popTask?.cancel()
        popToken += 1
        let token = popToken
        leaving = true
        withAnimation(reduceMotion ? nil : animation) { dragX = width }
        popTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 360_000_000)
            guard Task.isCancelled == false, token == popToken else { return }
            if stack.count > 1 { stack.removeLast() }
            dragX = 0
            leaving = false
        }
    }

    private func backSwipe(_ pageWidth: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard stack.count > 1, covers.depth == 0, bus.dialog == nil else { return }
                guard value.startLocation.x < CheinSpace.titleToContent else { return }
                if swiping == false {
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    swiping = true
                    popTask?.cancel()
                    popToken += 1
                    leaving = false
                    dragOrigin = dragX
                }
                let raw = dragOrigin + value.translation.width
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    dragX = L16Feel.resist(raw, range: 0...CGFloat.greatestFiniteMagnitude)
                }
                let inZone = raw > pageWidth * 0.5
                if inZone, snapArmed == false {
                    snapArmed = true
                    crossed = true
                    swipeFinish += 1
                } else if inZone == false {
                    snapArmed = false
                }
            }
            .onEnded { value in
                guard swiping else { return }
                swiping = false
                let projected = dragOrigin + value.predictedEndTranslation.width
                let velocity = value.velocity.width
                if projected > pageWidth * 0.5 {
                    if crossed == false { swipeFinish += 1 }
                    crossed = false
                    snapArmed = false
                    let motion = velocity == 0 ? CheinMotion.swipeBackFinish : L16Feel.spring(response: 0.32, dampingFraction: 1, velocity: velocity)
                    finishPop(animation: motion)
                } else {
                    if crossed == false { swipeCancel += 1 }
                    crossed = false
                    snapArmed = false
                    let motion: Animation? = reduceMotion ? nil : (velocity == 0 ? CheinMotion.swipeBackCancel : L16Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity))
                    withAnimation(motion) { dragX = 0 }
                }
            }
    }

    @ViewBuilder
    private func page(_ dest: L16Dest) -> some View {
        if L16Live.data != nil, let target = dest.liveTargetID {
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
            CharacterPage(state: dest.state)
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
            CheinRoutedPage(id: dest.pageID, state: dest.state, params: dest.param.map { ["id": $0] } ?? [:]) {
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
        switch L16ReportRoute(dest, hosted: sessionPage != nil, live: L16Live.data != nil) {
        case .missingTarget:
            L16MissingReportTarget(canViewHistory: history != nil)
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
