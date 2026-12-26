import CheinDesign
import SwiftUI

struct L14TitleYKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct L14Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L14LargeTitle: View {
    let text: String
    let compact: Bool

    var body: some View {
        Text(text)
            .font(.chein(.largeTitle, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, compact ? 0 : CheinRadius.xs)
            .padding(.bottom, compact ? CheinRadius.xs : CheinSpace.side)
            .background(
                GeometryReader { geo in
                    Color.clear.preference(
                        key: L14TitleYKey.self,
                        value: geo.frame(in: .named("l14")).minY
                    )
                }
            )
    }
}

struct L14Page<Content: View, Footer: View>: View {
    @ObservedObject var session: L14Session
    var showsLargeTitle = true
    @ViewBuilder var content: () -> Content
    @ViewBuilder var footer: () -> Footer

    var body: some View {
        // The footer is a bottom inset, so rows scroll on under its fade like the sticky `.ticketing-b-foot`.
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if showsLargeTitle && !session.route.hasInlineTitle {
                    L14LargeTitle(text: session.largeTitle(), compact: session.route.hasCompactInvoiceLayout)
                }
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .modifier(L14PullToRefresh(session: session))
        // Native rule (as `CheinFormPage`): dragging the page drops the keyboard (invoice-title-edit).
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // QA-150: a bare `EmptyView` as the inset takes the whole height, so a page without a footer scrolled one
            // blank screen past its last row. Inside a stack it takes none.
            VStack(spacing: 0) { footer() }
        }
    }
}

/// Native rule: the live server pages refresh on a pull, awaiting their real read (`L14Session.livePull`).
/// Other pages, samples and peeks get no refresh control.
struct L14PullToRefresh: ViewModifier {
    @ObservedObject var session: L14Session

    func body(content: Content) -> some View {
        if session.l14Pulls {
            content.refreshable { await session.livePull() }
        } else {
            content
        }
    }
}

struct L14Footer<Content: View>: View {
    var bottomPadding: CGFloat = CheinSpace.sectionTop
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, bottomPadding)
            .frame(maxWidth: .infinity)
            // `.ticketing-b-foot`, K3: the kit fade (clear over 36 pt, page ground below) instead of an own gradient
            // that left the top 35% of the bar clear, so rows could be read beside the buttons.
            .cheinBottomFade(overlapping: CheinRadius.s)
    }
}

/// Row hairline (`.ticketing-b-row + .ticketing-b-row::before`): 0.5pt line, inset from the leading edge.
struct L14Rule: View {
    var inset: CGFloat = CheinSpace.side

    var body: some View {
        Divider()
            .padding(.leading, inset)
            .accessibilityHidden(true)
    }
}

struct L14SectionTitle: View {
    let text: String
    /// The apply page's first section sits 6pt under the nav title. xs (8) is the nearest token.
    var compact = false

    var body: some View {
        Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, compact ? CheinRadius.xs : CheinSpace.titleToContent)
            .padding(.horizontal, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.xs)
    }
}

struct L14Group<Content: View>: View {
    var inset = true
    var radius: CGFloat = CheinRadius.card
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(radius))
        .padding(.horizontal, inset ? CheinSpace.side : 0)
    }
}

struct L14FootNote: View {
    let text: String
    /// Invoice group foot is ink3. Other notes stay secondary.
    var faint = false

    var body: some View {
        Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(faint ? CheinColor.textTertiary : CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.sectionTop)
            .padding(.top, CheinRadius.s)
    }
}

struct L14Pill: View {
    let text: String
    let tone: L14Tone

    var body: some View {
        Text(text)
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
            .frame(minHeight: 24)
            .background(wash, in: Capsule())
    }

    private var color: Color {
        switch tone {
        case .ok: CheinColor.success
        case .warn: CheinColor.warning
        case .err: CheinColor.destructive
        case .mute: CheinColor.textPrimary
        }
    }

    /// Cancelled uses the plain secondary fill. Other tones keep a light wash.
    private var wash: Color {
        switch tone {
        case .mute: CheinColor.secondaryFill
        default: color.opacity(0.2)
        }
    }
}

/// proto r2 `.r2-cuv` (`R2.empty` / `R2.error` / `R2.signedOut` / `R2.noPerm`): a centred column 72 pt below the
/// title, 32 pt sides. A 44 pt ink3 glyph (no well) or an off seal, 8 pt more under it, then the 22 pt bold title,
/// the 15 pt secondary line (280 pt wide at most), and at most one tinted 44 pt pill 14 pt below.
struct L14StateBox: View {
    let system: String
    let title: String
    var detail: String?
    var actionTitle: String?
    var action: (() -> Void)?
    /// `R2.empty({ seal })`: a 56 pt off seal in place of the glyph.
    var seal: String?
    /// Error retry keeps its label and shows a spinner while the reload runs.
    var busy = false

    var body: some View {
        VStack(spacing: CheinRadius.xs) {
            glyph
                .padding(.bottom, CheinRadius.xs)
            Text(title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail {
                Text(detail)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: L14StateMetric.detailWidth)
            }
            if let actionTitle, let action {
                Button {
                    if !busy { action() }
                } label: {
                    HStack(spacing: CheinRadius.xs) {
                        if busy {
                            ProgressView()
                                .tint(CheinColor.accent)
                        }
                        Text(actionTitle)
                    }
                }
                .buttonStyle(CheinPaperTintedButtonStyle())
                .disabled(busy)
                .padding(.top, L14StateMetric.actionTop - CheinRadius.xs)
            }
        }
        .padding(.top, L14StateMetric.top)
        .padding(.horizontal, L14StateMetric.side)
        .padding(.bottom, L14StateMetric.bottom)
        .frame(maxWidth: .infinity)
        .l14Arrive()
    }

    @ViewBuilder
    private var glyph: some View {
        if let seal {
            CheinSeal(seal, size: L14StateMetric.seal, off: true)
        } else {
            Image(systemName: system)
                .font(.chein(.largeTitle))
                .symbolRenderingMode(.monochrome)
                .foregroundStyle(CheinColor.textTertiary)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .accessibilityHidden(true)
        }
    }
}

/// `.r2-cuv` metrics. No CheinDesign token carries these prototype values.
enum L14StateMetric {
    static let top: CGFloat = 72
    static let side: CGFloat = 32
    static let bottom: CGFloat = 40
    static let detailWidth: CGFloat = 280
    static let actionTop: CGFloat = 14
    static let seal: CGFloat = 56
}

/// The R2 state kit's fixed copy (r2a.js `R2.error` / `R2.signedOut` / `R2.noPerm`).
enum L14StateCopy {
    static let signedOut = CheinCopy(zh: "登录后查看", en: "Sign in to continue")
    static let checkConnection = CheinCopy(zh: "检查网络后重试", en: "Check your connection and try again")
    static let tryAgain = CheinCopy(zh: "重试", en: "Try again")
    static let askAdmin = CheinCopy(zh: "请联系管理员开通", en: "Ask an admin for access")
}

@MainActor
extension L14StateBox {
    /// `R2.signedOut()`: person, 登录后查看, tinted 登录. No second line.
    static func signedOut(_ session: L14Session) -> L14StateBox {
        L14StateBox(
            system: "person.fill",
            title: session.t(L14StateCopy.signedOut),
            actionTitle: session.t(L14Copy.signIn),
            action: { session.go(CheinLink.to("login")) }
        )
    }

    /// `R2.error({ title })`: wifi.slash, the page's title, 检查网络后重试, tinted 重试.
    static func failed(_ session: L14Session, title: CheinCopy) -> L14StateBox {
        L14StateBox(
            system: "wifi.slash",
            title: session.t(title),
            detail: session.t(L14StateCopy.checkConnection),
            actionTitle: session.t(L14StateCopy.tryAgain),
            action: { session.retryPage() },
            busy: session.busyKey == "retry"
        )
    }

    /// `R2.noPerm(t)`: lock, the page's title, 请联系管理员开通, no action.
    static func noPermission(_ session: L14Session, title: CheinCopy) -> L14StateBox {
        L14StateBox(system: "lock.fill", title: session.t(title), detail: session.t(L14StateCopy.askAdmin))
    }

    /// `R2.empty({ icon: 'lock', title: 发票功能暂未开放 })`: no second line, no action.
    static func invoicesClosed(_ session: L14Session) -> L14StateBox {
        L14StateBox(system: "lock.fill", title: session.t(L14Copy.invoicesClosed))
    }
}

struct L14Banner: View {
    let title: String
    var detail: String?
    var actionTitle: String?
    var tone: L14Tone = .warn
    var busy = false
    var compact = false
    var action: (() -> Void)?

    var body: some View {
        let ink = tone == .err ? CheinColor.destructive : CheinColor.warning
        HStack(alignment: .center, spacing: compact ? 8 : CheinRadius.s) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.body))
                .symbolRenderingMode(.monochrome)
                .foregroundStyle(ink)
                // Decoration: the message says it.
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: compact ? 4 : CheinRadius.xs) {
                Text(title)
                    .font(.chein(compact ? .footnote : .subhead, weight: compact ? .regular : .semibold))
                    .foregroundStyle(ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail {
                    Text(detail)
                        .font(.chein(compact ? .caption : .footnote))
                        .foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                Button(action: { if !busy { action() } }) {
                    HStack(spacing: CheinRadius.xs) {
                        if busy {
                            ProgressView()
                                .tint(ink)
                        }
                        Text(actionTitle)
                            .font(.chein(compact ? .footnote : .subhead, weight: compact ? .regular : .semibold))
                            .foregroundStyle(compact ? CheinColor.accent : CheinColor.textPrimary)
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L14Press())
                .disabled(busy)
            }
        }
        .padding(.horizontal, compact ? 14 : CheinSpace.side)
        .padding(.vertical, compact ? 8.5 : CheinSpace.side)
        .background(ink.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L14Chips: View {
    let titles: [String]
    let selected: Int
    let onSelect: (Int) -> Void
    @State private var taps = 0

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: CheinRadius.xs) {
                ForEach(titles.indices, id: \.self) { index in
                    CheinChip(titles[index], isOn: selected == index) {
                        taps += 1
                        onSelect(index)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .scrollIndicators(.hidden)
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// proto r2 `R2.skeleton`: `.list` is one inset list card of five rows (44 pt square, a 62 % line and a 40 % line);
/// `.detail` is a 260 pt hero, a 30 pt title line, a short line, and a card of three rows. Bars are ink at 8 % and
/// pulse unless Reduce Motion is on.
struct L14Skeleton: View {
    enum Kind { case list, detail }
    var kind: Kind = .list
    var label: String?

    var body: some View {
        Group {
            switch kind {
            case .list:
                card(rows: 5)
            case .detail:
                VStack(alignment: .leading, spacing: 0) {
                    bar(radius: L14SkeletonMetric.heroRadius)
                        .frame(height: L14SkeletonMetric.hero)
                        .padding(.horizontal, L14SkeletonMetric.heroSide)
                        .padding(.bottom, L14SkeletonMetric.heroBottom)
                    L14FractionWidth(fraction: 0.6) {
                        bar().frame(height: L14SkeletonMetric.titleLine)
                    }
                    .padding(.horizontal, CheinPaperMetric.side)
                    .padding(.bottom, CheinRadius.s)
                    L14FractionWidth(fraction: 0.4) {
                        bar().frame(height: L14SkeletonMetric.line2)
                    }
                    .padding(.horizontal, CheinPaperMetric.side)
                    .padding(.bottom, CheinRadius.xs)
                    card(rows: 3)
                }
            }
        }
        .padding(.top, CheinRadius.xs)
        .modifier(L14SkeletonPulse())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label ?? ""))
        .accessibilityHidden(label == nil)
    }

    private func card(rows: Int) -> some View {
        L14Group {
            ForEach(0..<rows, id: \.self) { _ in
                HStack(alignment: .center, spacing: L14SkeletonMetric.rowGap) {
                    bar(radius: L14SkeletonMetric.squareRadius)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L14FractionWidth(fraction: 0.62) {
                            bar().frame(height: L14SkeletonMetric.line1)
                        }
                        L14FractionWidth(fraction: 0.4) {
                            bar().frame(height: L14SkeletonMetric.line2)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, L14SkeletonMetric.rowVertical)
                .padding(.horizontal, CheinRadius.m)
            }
        }
    }

    private func bar(radius: CGFloat = CheinRadius.xs) -> some View {
        CheinRadius.continuous(radius)
            .fill(CheinColor.textPrimary.opacity(0.08))
    }
}

/// `R2.skeleton` metrics. No CheinDesign token carries these prototype values.
enum L14SkeletonMetric {
    static let hero: CGFloat = 260
    static let heroSide: CGFloat = 26
    static let heroBottom: CGFloat = 22
    static let heroRadius: CGFloat = 4
    static let titleLine: CGFloat = 30
    static let line1: CGFloat = 14
    static let line2: CGFloat = 12
    static let squareRadius: CGFloat = 10
    static let rowGap: CGFloat = 14
    static let rowVertical: CGFloat = 14
}

/// Lays its one child out at a fraction of the offered width, leading-aligned (the CSS `width: 62%`).
struct L14FractionWidth: Layout {
    let fraction: CGFloat

    init(fraction: CGFloat) {
        self.fraction = fraction
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        let height = subviews.first?.sizeThatFits(ProposedViewSize(width: width * fraction, height: nil)).height ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: bounds.origin,
            anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width * fraction, height: bounds.height)
        )
    }
}

/// `@keyframes r2-sk { 50% { opacity: .45 } }`, off under Reduce Motion.
struct L14SkeletonPulse: ViewModifier {
    @State private var dim = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(dim && !reduceMotion ? 0.45 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.glass.repeatForever(autoreverses: true)) {
                    dim = true
                }
            }
    }
}

struct L14Result: View {
    let system: String
    let tone: L14Tone
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            Image(systemName: system)
                .font(.chein(.largeTitle, weight: .bold))
                .symbolRenderingMode(.monochrome)
                .foregroundStyle(tone == .err ? CheinColor.destructive : CheinColor.success)
                .frame(width: CheinSpace.cta + CheinSpace.sectionTop, height: CheinSpace.cta + CheinSpace.sectionTop)
                .background(
                    (tone == .err ? CheinColor.destructive : CheinColor.success).opacity(0.18),
                    in: Circle()
                )
                .l14PopIn()
                .accessibilityHidden(true)
            Text(title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(message)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }
}

struct L14PrimaryButton: View {
    let title: String
    var busy = false
    var compact = false
    var enabled = true
    var missing = ""
    var onMissing: () -> Void = {}
    let action: () -> Void
    @State private var note: String?
    @State private var goTaps = 0
    @State private var warnTaps = 0

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Button {
                if busy { return }
                if enabled {
                    note = nil
                    goTaps += 1
                    action()
                } else {
                    note = missing
                    warnTaps += 1
                    onMissing()
                }
            } label: {
                ZStack {
                    Text(title)
                        .font(.chein(compact ? .subhead : .body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .opacity(busy ? 0 : 1)
                    if busy {
                        ProgressView()
                            .tint(CheinColor.primaryText)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(L14Press())
            // Switched off, the finished button fades once at the app's one disabled opacity (CheinButton, 0.46: the
            // word stays black, 4.6:1 on the black ground), not the label stack layer by layer.
            .compositingGroup()
            .opacity(enabled || busy ? 1 : CheinButton.disabledOpacity)
            .cheinHaptic(.medium, trigger: goTaps)
            .cheinHaptic(.light, trigger: warnTaps)

            if let note, !note.isEmpty {
                Text(note)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

struct L14DangerButton: View {
    let title: String
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.destructive.opacity(0.16), in: Capsule())
        }
        .buttonStyle(L14Press())
        .cheinHaptic(.light, trigger: taps)
    }
}

/// Primary or secondary capsule that can show a line icon and the busy spinner.
struct L14MarkButton: View {
    let title: String
    var system: String?
    var busy = false
    var kind: CheinButton.Kind = .primary
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        let ink = kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.xs) {
                if busy {
                    ProgressView()
                        .tint(ink)
                }
                if let system {
                    Image(systemName: system)
                        .font(.chein(.body, weight: .semibold))
                        .symbolRenderingMode(.monochrome)
                }
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L14Press())
        .disabled(busy)
        .cheinHaptic(.medium, trigger: taps)
    }
}

struct L14MiniButton: View {
    let title: String
    var danger = false
    var compact = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(compact ? .caption : .footnote, weight: .semibold))
                .foregroundStyle(danger ? CheinColor.destructive : CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: !compact, vertical: true)
                .padding(.horizontal, CheinRadius.s)
                .frame(minHeight: compact ? 30 : CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L14Press())
    }
}

/// `.glass-btn` (proto.css): 44pt glass circle / capsule with a 0.5pt light edge; presses to 0.9.
struct L14GlassPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

fileprivate struct L14GlassGround: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.16), lineWidth: 0.5))
    }
}

struct L14IconButton: View {
    let system: String
    let label: String
    var tint = CheinColor.textPrimary
    /// Nav-bar trailing actions sit in the prototype's glass circle; in-row icons stay bare.
    var glass = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            if glass {
                Image(systemName: system)
                    .font(.chein(.body, weight: .semibold))
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(tint)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .modifier(L14GlassGround())
                    .contentShape(Circle())
            } else {
                Image(systemName: system)
                    .font(.chein(.body, weight: .semibold))
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(tint)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
        }
        .buttonStyle(L14Press())
        .accessibilityLabel(Text(label))
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L14TextNavButton: View {
    let title: String
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            // `.glass-btn` with text: 44pt tall capsule, 10pt side padding, 44pt minimum width.
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: true, vertical: true)
                .padding(.horizontal, CheinRadius.s)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .modifier(L14GlassGround())
                .contentShape(Capsule())
        }
        .buttonStyle(L14GlassPress())
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L14KV: View {
    let key: String
    let value: String
    var valueColor = CheinColor.textPrimary
    var strong = false
    var showsCopy = false
    /// Counts and totals roll to the new number (`.numericText`).
    var rolls = false
    /// Draws the hairline above this row (every row after the first in a group).
    var rule = false
    var action: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 0) {
            if rule { L14Rule() }
            if let action {
                Button(action: action) { label }
                    .buttonStyle(L14Press())
            } else {
                label
            }
        }
    }

    private var label: some View {
        // Largest text: the value goes under the label at full width (as `L14InvoiceRow`).
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CheinRadius.s))
        return layout {
            Text(key)
                .font(.chein(.body, weight: strong ? .bold : .regular))
                .foregroundStyle(strong ? CheinColor.textPrimary : CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                Text(value)
                    .font(.chein(.body, weight: strong ? .bold : .regular))
                    .foregroundStyle(strong ? CheinColor.textPrimary : valueColor)
                    .monospacedDigit()
                    .multilineTextAlignment(stacked ? .leading : .trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(rolls ? .numericText() : .identity)
                if showsCopy {
                    Image(systemName: "doc.on.doc")
                        .font(.chein(.footnote))
                        .symbolRenderingMode(.monochrome)
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: stacked ? .leading : .trailing)
        }
        .padding(.vertical, stacked ? CheinRadius.xs : 0)
        .frame(maxWidth: .infinity, minHeight: rolls ? 46 : CheinSpace.rowHeight, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .contentShape(Rectangle())
    }
}

struct L14EndNote: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textTertiary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.top, CheinSpace.side)
            .padding(.horizontal, CheinSpace.side)
    }
}

/// `.field` after the Revolut pass (proto.css #12): the label floats inside the field at 18/10 in 12pt ink3,
/// the input sits under it (30pt top, 12pt bottom, 62pt tall, radius 22), focus lifts the fill to
/// `--strong`, and an error tints the fill red. The hint row sits 8pt under the field.
struct L14FieldBlock: View {
    let title: String
    let required: Bool
    let text: Binding<String>
    let placeholder: String
    var hint: String
    var counter: String
    var bad = false
    var locked = false
    var capital = false

    /// Sheet content is already inset. The page field supplies its own 16pt margin.
    var inset = true
    var invoiceField = false

    /// "12/100" → 100 (the kit draws the live counter itself).
    private var limit: Int? {
        guard let slash = counter.lastIndex(of: "/") else { return nil }
        return Int(counter[counter.index(after: slash)...])
    }

    /// The shared kit field (`P.fk.field`): capsule, floating label, ⓧ clear, helper + counter, inline red error.
    var body: some View {
        CheinTextField(
            title,
            text: text,
            helper: bad ? nil : hint,
            limit: limit,
            error: bad ? hint : nil,
            keyboard: capital ? .capitals : .text
        )
        .disabled(locked)
        .padding(.horizontal, inset ? CheinSpace.side : 0)
        .padding(.top, CheinFormMetrics.fieldGap)
        .accessibilityHint(Text(required ? placeholder : ""))
    }
}

struct L14Choice: View {
    let titles: [String]
    let selected: Int
    var locked = false
    /// Equal columns when the words fit. Intrinsic width when they must scroll instead of clipping.
    var sharesWidth = true
    var compact = false
    var shortLabels = false
    /// The title editor's segment: the picked pill is the raised surface with an ink label, not the white fill.
    var quiet = false
    let onSelect: (Int) -> Void
    @State private var taps = 0

    var body: some View {
        HStack(spacing: compact ? 0 : CheinRadius.xs) {
            ForEach(titles.indices, id: \.self) { index in
                let on = selected == index
                Button {
                    guard !locked else { return }
                    taps += 1
                    onSelect(index)
                } label: {
                    Text(titles[index])
                        .font(.chein(shortLabels ? .footnote : .subhead, weight: .semibold))
                        .foregroundStyle(on ? (quiet ? CheinColor.textPrimary : CheinColor.primaryText) : (compact ? CheinColor.textPrimary.opacity(0.8) : CheinColor.textSecondary))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: !sharesWidth, vertical: true)
                        .frame(maxWidth: sharesWidth ? .infinity : nil, minHeight: compact ? 36 : CheinHit.minimum)
                        .padding(.horizontal, compact && sharesWidth ? 0 : CheinRadius.s)
                        .background {
                            if on {
                                Capsule()
                                    .fill(quiet ? CheinColor.raised : CheinColor.primaryFill)
                                    .matchedGeometryEffect(id: "l14-choice", in: segment)
                            }
                        }
                        .frame(minWidth: compact ? CheinHit.minimum : nil, minHeight: compact ? CheinHit.minimum : nil)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L14Press())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, compact ? 3 : CheinRadius.xs)
        .padding(.vertical, compact ? -1 : CheinRadius.xs)
        .background(CheinColor.surface, in: Capsule())
        .animation(CheinMotion.push, value: selected)
        .cheinHaptic(.selection, trigger: taps)
    }

    @Namespace private var segment
}

extension View {
    @ViewBuilder
    func l14Capital(_ on: Bool) -> some View {
        #if os(iOS)
        self.textInputAutocapitalization(on ? .characters : .never)
        #else
        self
        #endif
    }

}

struct L14DialogLayer: View {
    @ObservedObject var session: L14Session

    var body: some View {
        if let dialog = session.dialog {
            CheinAlertHost(
                title(dialog),
                message: message(dialog),
                actions: [
                    CheinPopupAction(confirmTitle(dialog), role: isDanger(dialog) ? .destructive : .standard) {
                        session.dialog = nil
                        confirm(dialog)
                    }
                ],
                cancel: cancelTitle(dialog),
                onClose: { session.dialog = nil }
            )
        }
    }

    private func title(_ dialog: L14Dialog) -> String {
        switch dialog {
        case .withdrawInvoice: session.t(L14Copy.withdrawTitle)
        case .deleteTitle: session.t(L14Copy.deleteTitleAsk)
        }
    }

    private func message(_ dialog: L14Dialog) -> String? {
        switch dialog {
        case .withdrawInvoice: return session.t(L14Copy.withdrawMessage)
        case .deleteTitle:
            return session.t(L14Copy.deleteTitleKeepsRequests)
        }
    }

    private func confirmTitle(_ dialog: L14Dialog) -> String {
        switch dialog {
        case .withdrawInvoice: session.t(L14Copy.withdrawRequest)
        case .deleteTitle: session.t(L14Copy.delete)
        }
    }

    private func cancelTitle(_ dialog: L14Dialog) -> String {
        switch dialog {
        case .withdrawInvoice: session.t(L14Copy.dontWithdraw)
        default: session.t(L14Copy.cancel)
        }
    }

    private func isDanger(_ dialog: L14Dialog) -> Bool {
        true
    }

    private func confirm(_ dialog: L14Dialog) {
        switch dialog {
        case .withdrawInvoice(let id): session.withdrawInvoice(id)
        case .deleteTitle(let id): session.deleteTitle(id)
        }
    }
}
