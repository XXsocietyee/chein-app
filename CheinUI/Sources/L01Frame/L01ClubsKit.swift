import CheinDesign
import CheinRoute
import SwiftUI

/// Prototype values for the 俱乐部 / 帖文 roots that CheinMotion and CheinSpace do not tokenise.
enum L01ClubsTime {
    /// Pull distance that arms a refresh, `proto/pages/core/zz-flow.js` (PULL = 64).
    static let pullArm: CGFloat = 64
    /// Indicator travel cap, zz-flow.js (min(d, 110)).
    static let pullCap: CGFloat = 110
    /// Seal ring spins this long before the page springs back, zz-flow.js.
    static let pullSpin: TimeInterval = 0.7
    /// `.sk` shimmer period, proto.css.
    static let shimmer: TimeInterval = 1.4
    /// The `refreshing` state settles to `normal` after this, threads.js.
    static let refreshSettle: TimeInterval = 1.2
}

struct L01ClubsPullKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// Root scroll view for 俱乐部 and 帖文: reports scroll to the dock (like `L01Scroll`) and adds the prototype's
/// pull-to-refresh. Pull down at the top: the seal ring inks in with the pull, arms at 64 pt with a light haptic and
/// spins on release until the read has come back (decision 4, 12-24). Only then: 已刷新 with a success haptic, or the
/// page's `failure` text when the read did not come back.
struct L01ClubsPullScroll<Content: View>: View {
    /// Reads the page again; true when the read came back (loaded or empty).
    var onRefresh: () async -> Bool = { true }
    /// The page's own failure text, shown when `onRefresh` answers false.
    var failure = CheinCopy(zh: "加载失败", en: "Couldn't load")
    @ViewBuilder var content: () -> Content
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var base: CGFloat?
    @State private var pull: CGFloat = 0
    @State private var armed = false
    @State private var spinning = false
    @State private var armTicks = 0
    @State private var doneTicks = 0

    var body: some View {
        ScrollView {
            content()
                .background(alignment: .top) {
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: L01ClubsPullKey.self,
                            value: geo.frame(in: .named("l01clubspull")).minY
                        )
                    }
                }
                .overlay(alignment: .top) { spokenRefresh }
                .padding(.bottom, CheinSpace.rowHeight * 2)
        }
        .coordinateSpace(name: "l01clubspull")
        .onPreferenceChange(L01ClubsPullKey.self) { y in
            if #available(iOS 18, macOS 15, *) {
                if session.rootID != "post-feed" { session.updateScroll(y) }
            } else {
                session.updateScroll(y)
            }
            track(y)
        }
        .modifier(L01FeedOffset(session: session))
        .overlay(alignment: .top) { indicator }
        .cheinHaptic(.light, trigger: armTicks)
        .cheinHaptic(.success, trigger: doneTicks)
    }

    /// VoiceOver, Switch Control and Voice Control cannot pull: the first element of the page refreshes instead. It draws
    /// nothing and takes no touches.
    private var spokenRefresh: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: CheinRadius.xs)
            .accessibilityElement()
            .accessibilityLabel(Text(L01ClubsPullCopy.refresh.text(lang)))
            .accessibilityValue(Text(spinning ? L01ClubsPullCopy.refreshing.text(lang) : ""))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { fire() }
    }

    private func track(_ y: CGFloat) {
        let rest: CGFloat
        if let base {
            rest = base
        } else {
            base = y
            rest = y
        }
        let distance = max(0, y - rest)
        pull = distance
        guard !spinning else { return }
        if distance >= L01ClubsTime.pullArm {
            if !armed {
                armed = true
                armTicks += 1
            }
        } else if armed && distance < L01ClubsTime.pullArm * 0.5 {
            armed = false
            fire()
        }
    }

    private func fire() {
        guard !spinning else { return }
        spinning = true
        let started = Date()
        Task { @MainActor in
            let cameBack = await onRefresh()
            // The ring turns at least one prototype spin, then for as long as the read takes.
            let left = L01ClubsTime.pullSpin - Date().timeIntervalSince(started)
            if left > 0 { try? await Task.sleep(nanoseconds: UInt64(left * 1_000_000_000)) }
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { spinning = false }
            if cameBack {
                session.toast(CheinCopy(zh: "已刷新", en: "Up to date"))
                doneTicks += 1
            } else {
                session.toast(failure)
            }
        }
    }

    @ViewBuilder
    private var indicator: some View {
        let progress = spinning ? 1 : min(1, pull / L01ClubsTime.pullArm)
        let travel = spinning ? L01ClubsTime.pullArm : min(pull, L01ClubsTime.pullCap)
        if spinning || pull > 0 {
            L01ClubsSeal(progress: progress, spinning: spinning && !reduceMotion)
                .scaleEffect(0.6 + 0.4 * progress)
                .opacity(spinning ? 1 : Double(min(1, pull / (CheinSpace.hit * 0.55))))
                .offset(y: travel * 0.6)
                .allowsHitTesting(false)
                .accessibilityLabel(Text((spinning ? L01ClubsPullCopy.refreshing : L01ClubsPullCopy.pull).text(lang)))
        }
    }
}

/// Native behaviour 7: a pull to refresh whose read fails keeps the page that is shown (the pull says 加载失败 once).
/// A refusal (signed out) and a page that had nothing loaded take the new answer.
enum L01PullKeep {
    /// What a pull says when its read really failed (the line of the club, team, project and publishing pages).
    static let refreshFailed = CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")

    static func isFailed<Value>(_ load: CheinLoad<Value>?) -> Bool {
        if case .failed? = load { return true }
        return false
    }

    static func keepsShown<Value>(_ shown: CheinLoad<Value>?, after result: CheinLoad<Value>) -> Bool {
        guard case .failed(let message) = result, message != L01LiveFail.signedOut else { return false }
        switch shown {
        case .loaded?, .empty?: return true
        case .loading?, .failed?, nil: return false
        }
    }
}

/// What VoiceOver says for the pull ring, in both languages.
enum L01ClubsPullCopy {
    static let refresh = CheinCopy(zh: "刷新", en: "Refresh")
    static let refreshing = CheinCopy(zh: "正在刷新", en: "Refreshing")
    static let pull = CheinCopy(zh: "下拉刷新", en: "Pull to refresh")
}

/// The 印 seal ring that inks in as the page is pulled.
struct L01ClubsSeal: View {
    let progress: CGFloat
    let spinning: Bool

    var body: some View {
        let ring = CheinRadius.l + CheinRadius.xs * 0.75
        let size = CheinSpace.hit * 0.78
        TimelineView(.animation(paused: !spinning)) { context in
            let angle = spinning
                ? context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: L01ClubsTime.pullSpin) / L01ClubsTime.pullSpin * 360
                : 0
            ZStack {
                Circle()
                    .stroke(CheinColor.secondaryFill, lineWidth: CheinRadius.xs * 0.3)
                Circle()
                    .trim(from: 0, to: spinning ? 0.72 : progress)
                    .stroke(CheinColor.textPrimary, style: StrokeStyle(lineWidth: CheinRadius.xs * 0.3, lineCap: .round))
                    .rotationEffect(.degrees(-90 + angle))
                Text("印")
                    .font(.chein(.footnote, weight: .heavy))
                    .cheinBarText()
                    .foregroundStyle(CheinColor.textPrimary)
                    .opacity(Double(progress))
            }
            .frame(width: ring, height: ring)
            .frame(width: size, height: size)
        }
    }
}

/// `.sk` shimmer from proto.css: a soft band sweeping across every 1.4 s. Still under Reduce Motion.
struct L01ClubsShimmer: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.overlay {
                TimelineView(.animation) { context in
                    GeometryReader { geo in
                        let t = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: L01ClubsTime.shimmer) / L01ClubsTime.shimmer
                        let band = geo.size.width * 0.6
                        LinearGradient(
                            colors: [Color.clear, CheinColor.textPrimary.opacity(0.07), Color.clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: band)
                        .offset(x: -band + (geo.size.width + band) * CGFloat(t))
                    }
                }
                .mask(content)
                .allowsHitTesting(false)
            }
        }
    }
}

extension View {
    func l01ClubsShimmer() -> some View { modifier(L01ClubsShimmer()) }
}

/// `ui.skeleton('cards')` and `ui.skeleton('list')` from proto.js.
struct L01ClubsSkeleton: View {
    /// `cards` / `list` are proto.js `ui.skeleton`; the rest are the page skeletons the 12-20 state references show.
    enum Kind { case cards, list, clubCards, home, template, impactMonth, impactMemory }
    let kind: Kind
    @Environment(\.cheinLang) private var lang

    private func block(_ height: CGFloat, width: CGFloat? = nil, radius: CGFloat = CheinRadius.card) -> some View {
        CheinRadius.continuous(radius)
            .fill(CheinColor.surface)
            .frame(width: width, height: height)
            .l01ClubsShimmer()
    }

    /// Two 227 pt cards side by side, the second running off the trailing edge (a horizontal shelf).
    private func columns(height: CGFloat) -> some View {
        HStack(spacing: CheinSpace.side - 1) {
            block(height, width: CheinSpace.rowHeight * 3.66)
            block(height, width: CheinSpace.rowHeight * 3.66)
        }
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .frame(height: height)
        .clipped()
    }

    private var listRows: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<5, id: \.self) { _ in
                HStack(alignment: .top, spacing: CheinRadius.s) {
                    block(CheinSpace.rowHeight + 8, width: CheinSpace.rowHeight * 1.8, radius: CheinRadius.s)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        block(CheinSpace.side, radius: CheinRadius.s).padding(.trailing, CheinSpace.side * 3)
                        block(CheinRadius.s, radius: CheinRadius.s).padding(.trailing, CheinSpace.rowHeight * 1.6)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, CheinRadius.s + 2)
                }
            }
        }
    }

    var body: some View {
        Group {
            switch kind {
            case .clubCards:
                VStack(spacing: CheinSpace.side) {
                    ForEach(0..<3, id: \.self) { _ in block(CheinSpace.rowHeight * 3.55) }
                }
                .padding(.horizontal, CheinSpace.side)
            case .home:
                VStack(spacing: CheinSpace.side) {
                    block(CheinSpace.rowHeight * 4.8)
                    block(CheinSpace.rowHeight - 9, radius: CheinSpace.rowHeight / 2)
                    columns(height: CheinSpace.rowHeight * 4.7)
                        .padding(.top, CheinSpace.side + CheinRadius.xs)
                }
                .padding(.horizontal, CheinSpace.side)
            case .template:
                VStack(spacing: CheinRadius.s) {
                    columns(height: CheinSpace.rowHeight * 4.85)
                    VStack(spacing: 0) {
                        ForEach(0..<3, id: \.self) { i in
                            HStack(spacing: CheinRadius.s) {
                                block(CheinSpace.rowHeight - 6, width: CheinSpace.rowHeight - 6, radius: CheinRadius.s)
                                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                    block(CheinRadius.s + 2, width: CheinSpace.rowHeight * 2.6, radius: CheinRadius.xs)
                                    block(CheinRadius.s, width: CheinSpace.rowHeight * 1.7, radius: CheinRadius.xs)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, CheinRadius.s + 2)
                            .overlay(alignment: .bottom) {
                                if i < 2 { Rectangle().fill(CheinColor.secondaryFill.opacity(0.45)).frame(height: 0.5).padding(.leading, CheinSpace.rowHeight + 6) }
                            }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.surface.opacity(0.6), in: CheinRadius.continuous(CheinRadius.card))
                }
                .padding(.horizontal, CheinSpace.side)
            case .impactMonth:
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    block(CheinSpace.rowHeight * 1.95, width: CheinSpace.rowHeight * 4.15)
                    block(CheinSpace.rowHeight * 2.2)
                    listRows
                }
                .padding(.horizontal, CheinSpace.side)
            case .impactMemory:
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    block(CheinSpace.rowHeight * 6.1)
                    block(CheinSpace.rowHeight * 0.58, radius: CheinRadius.s)
                    listRows
                }
                .padding(.horizontal, CheinSpace.side)
            case .cards:
                VStack(spacing: CheinRadius.s) {
                    ForEach(0..<3, id: \.self) { _ in
                        CheinRadius.continuous(CheinRadius.s)
                            .fill(CheinColor.surface)
                            .frame(height: CheinSpace.rowHeight * 3 - CheinRadius.xs)
                            .l01ClubsShimmer()
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            case .list:
                VStack(spacing: CheinRadius.s) {
                    ForEach(0..<5, id: \.self) { _ in
                        HStack(alignment: .top, spacing: CheinRadius.s) {
                            CheinRadius.continuous(CheinRadius.s)
                                .fill(CheinColor.surface)
                                .frame(width: CheinSpace.rowHeight * 1.8, height: CheinSpace.rowHeight + CheinRadius.xs)
                                .l01ClubsShimmer()
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                CheinRadius.continuous(CheinRadius.s)
                                    .fill(CheinColor.surface)
                                    .frame(height: CheinSpace.side)
                                    .padding(.trailing, CheinSpace.side * 2)
                                    .l01ClubsShimmer()
                                CheinRadius.continuous(CheinRadius.s)
                                    .fill(CheinColor.surface)
                                    .frame(height: CheinRadius.s)
                                    .padding(.trailing, CheinSpace.rowHeight * 1.4)
                                    .l01ClubsShimmer()
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, CheinRadius.xs / 2)
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                }
            }
        }
        .padding(.top, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }
}

/// Decision 10 (12-24): the one empty / error state of the five tabs (首页, 漫游, 俱乐部, 帖文, 我的): the kit's
/// `A1.cuv` (`CheinPaperUnavailable`), as the HTML draws every state with `A1.cuv` / `A1.error`. One title, at most one
/// line, one action.
struct L01TabState: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy? = nil
    var actionTitle: CheinCopy? = nil
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    /// The kit's `A1.cuv` layout, with the one state glyph size of the frame (`L01StateGlyph`): the kit's 34 pt
    /// symbol drew `person.2` about 1.5 times as wide as the HTML's 32 pt glyph (clubs@empty against clubs@signed-out).
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(L01StateGlyph.font)
                .foregroundStyle(CheinPaper.ink3)
                .padding(.bottom, 6)
                .accessibilityHidden(true)
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
            if let detail {
                Text(detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
            }
            if let actionTitle, let action {
                Button(actionTitle.text(lang), action: action)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.onPrimary)
                    .padding(.horizontal, 20)
                    .frame(minHeight: 44)
                    .background(CheinPaper.primary, in: Capsule())
                    .buttonStyle(.plain)
                    .padding(.top, 12)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 56)
        .padding(.horizontal, 32)
    }
}

/// The one size of the state glyph on the five tabs (`L01TabState`, `L01ClubsStateBox`, `L01SignedOut`'s halo tile):
/// 22 pt semibold, so `person.2.fill` stands about 32 pt wide as in the HTML.
enum L01StateGlyph {
    static let font = Font.chein(.title2, weight: .semibold)
}

/// `stateBox` as the 12-20 state references draw it: no card. `halo` is the proto.js `ui.*` box (64 pt raised
/// tile inside two faint rings, bold 20 pt title, grey detail, white pill); without it the box is the page's
/// own quiet variant (a plain grey glyph over the title, cream pill) that home / clubs / template / me use.
struct L01ClubsStateBox: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy? = nil
    var actionTitle: CheinCopy? = nil
    var halo = false
    /// Reference home@error: a larger, regular-weight glyph (about 36 pt) over the title. Other callers keep title2.
    var largeGlyph = false
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        VStack(spacing: 0) {
            if halo {
                L01HaloTile(symbol: symbol)
                    .padding(.bottom, CheinRadius.card - 2)
            } else {
                Image(systemName: symbol)
                    .font(largeGlyph ? Font.chein(.largeTitle, weight: .regular) : L01StateGlyph.font)
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(minHeight: CheinSpace.fieldHeight - 8)
                    .padding(.bottom, CheinRadius.xs + CheinRadius.xs / 2)
                    .accessibilityHidden(true)
            }
            L01Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
            if let detail {
                L01Text(detail)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: CheinSpace.rowHeight * 4.4)
                    .padding(.top, CheinRadius.xs)
            }
            if let actionTitle, let action {
                Button {
                    taps += 1
                    action()
                } label: {
                    Text(actionTitle.text(lang))
                        .font(.chein(halo ? .body : .subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                        .frame(minHeight: halo ? CheinHit.minimum : CheinHit.minimum - 4)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(L01PressStyle())
                .padding(.top, CheinRadius.card + 2)
                .cheinHaptic(.medium, trigger: taps)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, halo ? CheinSpace.sectionTop : CheinSpace.sectionTop + CheinRadius.l)
        .padding(.bottom, CheinSpace.sectionTop)
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }
}

/// The proto.js state icon: a 64 pt raised tile with a hairline edge and a drop shadow, inside two faint rings.
struct L01HaloTile: View {
    let symbol: String
    private static let tile: CGFloat = 64
    private static let inner: CGFloat = 104
    private static let outer: CGFloat = 148

    var body: some View {
        Image(systemName: symbol)
            .symbolVariant(.fill)
            .font(L01StateGlyph.font)
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: Self.tile, height: Self.tile)
            .background(
                LinearGradient(colors: [CheinColor.raised, CheinColor.sheet], startPoint: .top, endPoint: .bottom),
                in: CheinRadius.continuous(CheinRadius.card)
            )
            .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5))
            .shadow(color: Color.black.opacity(0.4), radius: 12, y: 8)
            .background {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.07), lineWidth: 1)
                        .frame(width: Self.inner, height: Self.inner)
                    Circle().stroke(Color.white.opacity(0.035), lineWidth: 1)
                        .frame(width: Self.outer, height: Self.outer)
                }
                .allowsHitTesting(false)
            }
            .accessibilityHidden(true)
    }
}

/// `ui.signedOut` with the page's own detail line.
struct L01ClubsSignedOut: View {
    var title: CheinCopy = CheinCopy(zh: "登录后查看", en: "Sign in to view")
    var detail: CheinCopy? = nil
    var symbol = "person.fill"
    var halo = false
    @EnvironmentObject private var session: L01Session

    var body: some View {
        L01ClubsStateBox(
            symbol: symbol,
            title: title,
            detail: detail,
            actionTitle: CheinCopy(zh: "登录", en: "Sign in"),
            halo: halo
        ) { session.open("login") }
    }
}

/// Hairline separator (`border-bottom: .5px rgba(255,255,255,.09)`).
struct L01ClubsHairline: View {
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Rectangle()
            .fill(CheinColor.secondaryFill.opacity(0.45))
            .frame(height: 1 / max(displayScale, 1))
            .accessibilityHidden(true)
    }
}

private struct L01FeedOffset: ViewModifier {
    let session: L01Session

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 18, macOS 15, *), session.rootID == "post-feed" {
            content.onScrollGeometryChange(for: CGFloat.self) { geo in
                -(geo.contentOffset.y + geo.contentInsets.top)
            } action: { _, offset in
                session.updateScroll(offset)
            }
        } else {
            content
        }
    }
}
