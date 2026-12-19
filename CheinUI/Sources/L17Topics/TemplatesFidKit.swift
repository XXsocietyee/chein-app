import SwiftUI
import CheinDesign

// Shared pieces for the four template pages (template-detail, topic-preview,
// topic-template-detail, template-shelf). Everything here is prefixed L17Tpl.

/// The page link cannot carry ids, so a tap that opens another template page leaves them here.
/// The next screen reads them once into its own @State.
enum L17TplHandoff {
    static var gameID: String?
    static var themeID: String?
    /// A scene name from template-detail's 分类与适用场景; the shelf opens on 玩法 with the matching tag.
    static var shelfTag: String?
    /// Picture (`assets/…`) the viewer sheet shows; proto `data-img`.
    static var viewerPicture: String?

    static func theme() -> L17Theme {
        theme(nil)
    }

    /// proto `findTopicAny(params.id)`: the pushed id first, then the handoff, else the default theme.
    static func theme(_ pushed: String?) -> L17Theme {
        for candidate in [pushed, themeID] {
            if let id = candidate, let live = L17LiveCache.themeDetails[id] { return live }
        }
        for candidate in [pushed, themeID] {
            if let id = candidate, L17Data.themes.contains(where: { $0.id == id }) {
                return L17Data.theme(id)
            }
        }
        return L17Data.previewTheme
    }
}

/// Sheet captions only carry a String, so both languages travel joined by a unit separator.
enum L17TplCaption {
    static let separator: Character = "\u{1F}"

    static func pack(_ copy: CheinCopy) -> String {
        "\(copy.zh)\(separator)\(copy.en)"
    }

    static func unpack(_ caption: String) -> CheinCopy {
        let parts = caption.split(separator: separator, maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        if parts.count == 2 { return L17Copy(parts[0], parts[1]) }
        return L17Copy(caption, caption)
    }
}

struct L17TplOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

/// Staggered entrance: fade in and rise one small step, after `delay`.
struct L17TplRise: ViewModifier {
    var delay: Double
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : CheinRadius.s)
            .onAppear {
                guard !reduceMotion else {
                    shown = true
                    return
                }
                withAnimation(CheinMotion.push.delay(delay)) { shown = true }
            }
    }
}

extension View {
    func l17TplRise(_ delay: Double) -> some View {
        modifier(L17TplRise(delay: delay))
    }
}

/// Plain back row with no title, as the prototype's `plainNav('')` on loading / error / broken-link states.
struct L17TplBareNav: View {
    var body: some View {
        HStack {
            L17BackButton()
            Spacer()
        }
        .padding(.horizontal, L17Metric.tight)
        .frame(minHeight: CheinHit.minimum)
    }
}

/// Loading placeholder for the detail pages: one tall cover block, then text lines. Pulses gently.
struct L17TplSkeleton: View {
    @State private var dim = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            bar(height: L17Metric.hero + CheinSpace.sectionTop - CheinRadius.xs, radius: CheinRadius.xs / 2)
            HStack { bar(height: L17Metric.inset - 2); Spacer(minLength: L17Metric.cover) }
            HStack { bar(height: L17Metric.inset - 2); Spacer(minLength: L17Metric.hero) }
            Color.clear.frame(height: L17Metric.stack)
            bar(height: L17Metric.inset - 2)
            bar(height: L17Metric.inset - 2)
            HStack { bar(height: L17Metric.inset - 2); Spacer(minLength: CheinSpace.rowHeight) }
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.vertical, L17Metric.tight)
        .opacity(dim ? 0.55 : 1)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(CheinMotion.push.repeatForever(autoreverses: true)) { dim = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Copy("加载中", "Loading").text(lang)))
    }

    private func bar(height: CGFloat, radius: CGFloat = CheinRadius.xs) -> some View {
        CheinColor.secondaryFill
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .clipShape(CheinRadius.continuous(radius))
    }
}

/// White (or grey) pill that shows a spinner for 0.9 s, then runs the action with a success haptic,
/// as the prototype's `data-busy` buttons do.
struct L17TplBusyButton: View {
    let title: CheinCopy
    var kind: CheinButton.Kind = .primary
    var height: CGFloat = CheinSpace.cta
    var preview = false
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var busy = false
    @State private var done = 0
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: start) {
            ZStack {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .lineLimit(preview && typeSize.isAccessibilitySize ? nil : 1)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.8)
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .tint(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                }
            }
            .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, preview ? L17Metric.tight : L17Metric.block)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(L17PressStyle())
        .allowsHitTesting(!busy)
        .cheinHaptic(.success, trigger: done)
        .accessibilityLabel(Text(title.text(lang)))
        .accessibilityValue(Text(busy ? L17Copy("处理中", "Working").text(lang) : ""))
    }

    private func start() {
        guard !busy else { return }
        withAnimation(CheinMotion.press) { busy = true }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            withAnimation(CheinMotion.press) { busy = false }
            done += 1
            action()
        }
    }
}

/// Tinted status capsule (已上架 / 未通过 / 已下架). Text sits next to the colour, never colour alone.
struct L17TplStatusPill: View {
    let title: CheinCopy
    let tone: Color

    var body: some View {
        L17Text(title, style: .caption, weight: .semibold, color: tone)
            .padding(.horizontal, L17Metric.tight)
            .padding(.vertical, L17Metric.tight / 2)
            .background(tone.opacity(0.16), in: Capsule())
    }
}

/// Hero chrome shared by template-detail and topic-template-detail:
/// - the cover, blurred, fills the top of the page and recedes (parallax, slight zoom, fade) as you scroll;
/// - the nav floats on top; past the head it turns to glass and shows a mini cover + title.
struct L17TplHeroScroll<Trailing: View, Content: View>: View {
    let symbol: String
    var picture: String? = nil
    let title: CheinCopy
    var gameplay = false
    @ViewBuilder var trailing: () -> Trailing
    @ViewBuilder var content: () -> Content

    @State private var offset: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang

    private var collapsed: Bool { offset > L17Metric.cover + CheinSpace.rowHeight }
    private var recede: CGFloat { min(1, max(0, offset) / L17Metric.hero) }

    var body: some View {
        ZStack(alignment: .top) {
            backdrop
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear.frame(height: CheinHit.minimum)
                    content()
                }
                .background(alignment: .top) {
                    GeometryReader { geo in
                        Color.clear.preference(key: L17TplOffsetKey.self, value: -geo.frame(in: .named("l17TplHero")).minY)
                    }
                }
            }
            .coordinateSpace(name: "l17TplHero")
            .onPreferenceChange(L17TplOffsetKey.self) { value in
                offset = value
            }
            nav
        }
    }

    private var backdrop: some View {
        let height: CGFloat = gameplay ? 520 : L17Metric.poster
        return ZStack {
            L17Mark(symbol: symbol, picture: picture)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .scaleEffect(x: 1.24, y: gameplay ? 1.30 : 1.24)
                .blur(radius: gameplay ? 36 : CheinSpace.sectionTop + CheinRadius.xs / 2)
                .saturation(1.35)
            if gameplay {
                LinearGradient(stops: [
                    .init(color: Color(white: 136 / 255).opacity(0.2), location: 0.46),
                    .init(color: Color.black.opacity(0.58), location: 0.62),
                    .init(color: Color.black, location: 0.82)
                ], startPoint: .top, endPoint: .bottom)
            } else {
                LinearGradient(
                    colors: [CheinColor.secondaryFill, CheinColor.secondaryFill.opacity(0.6), CheinColor.ground.opacity(0.58), CheinColor.ground],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
        .frame(height: height)
        .clipped()
        .scaleEffect(reduceMotion ? 1 : 1 + recede * 0.06 + max(0, -offset) / L17Metric.poster)
        .offset(y: reduceMotion ? 0 : -max(0, offset) * 0.65)
        .opacity(reduceMotion ? 1 : Double(1 - recede * 0.85))
        .frame(maxWidth: .infinity, alignment: .top)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var nav: some View {
        HStack(spacing: L17Metric.tight) {
            L17BackButton()
            HStack(spacing: L17Metric.tight) {
                L17Mark(symbol: symbol, picture: picture)
                    .frame(width: CheinSpace.titleToContent + 2, height: CheinSpace.titleToContent + 2)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
                L17Text(title, style: .subhead, weight: .semibold)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .opacity(collapsed ? 1 : 0)
            .offset(y: collapsed || reduceMotion ? 0 : L17Metric.tight - 2)
            .accessibilityHidden(!collapsed)
            trailing()
                .background {
                    if gameplay { Circle().fill(CheinColor.ground.opacity(0.25)) }
                }
        }
        .padding(.leading, L17Metric.tight)
        .padding(.trailing, gameplay ? L17Metric.inset : L17Metric.tight)
        .frame(minHeight: CheinHit.minimum)
        .background {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(alignment: .bottom) {
                    CheinColor.secondaryFill.frame(height: 0.5)
                }
                .opacity(collapsed ? 1 : 0)
                .ignoresSafeArea(edges: .top)
        }
        .animation(reduceMotion ? nil : CheinMotion.push, value: collapsed)
    }
}

/// Long-press lift menu for shelf cards (the app-wide default card menu: share, save, copy link, preview).
struct L17TplCardMenu: ViewModifier {
    @Binding var session: L17Session
    let title: CheinCopy
    let open: () -> Void
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        content
            .contextMenu {
                Button(action: { present(.share(shareLine)) }) {
                    Label(L17Copy("分享", "Share").text(lang), systemImage: "square.and.arrow.up")
                }
                Button(action: { session.report(L17Copy("已收藏，可在 我的 → 收藏 查看", "Saved. Find it in Me → Saved")) }) {
                    Label(L17Copy("收藏", "Save").text(lang), systemImage: "star")
                }
                if let link = CheinShareLink.link() {
                    Button(action: { copy(link) }) {
                        Label(L17Copy("复制链接", "Copy link").text(lang), systemImage: "link")
                    }
                }
                Button(action: open) {
                    Label(L17Copy("预览", "Preview").text(lang), systemImage: "eye")
                }
                Button(action: { session.report(L17Copy("将减少类似内容", "You'll see less like this")) }) {
                    Label(L17Copy("不感兴趣", "Not interested").text(lang), systemImage: "xmark")
                }
            }
    }

    private var shareLine: String {
        let brand = lang == .en ? "Chein" : "城瘾"
        return "\(brand) · \(title.text(lang))"
    }

    @MainActor
    private func present(_ item: L17Presented) {
        session.present(item)
    }

    @MainActor
    private func copy(_ link: String) {
        CheinShareTargets.copy(link)
        session.report(CheinShareTargets.copied)
    }
}

extension View {
    func l17TplCardMenu(_ session: Binding<L17Session>, title: CheinCopy, open: @escaping () -> Void) -> some View {
        modifier(L17TplCardMenu(session: session, title: title, open: open))
    }
}

/// template.js THEMES and FEATURED_TOPICS. CSS HSL(35%, 34%) converted to SwiftUI HSB.
enum L17TplTint {
    static let hues: [String: Double] = [
        "st-anomaly-coordinate": 216, "st-flavor-tour": 31, "st-apocalypse-broadcast": 264,
        "st-old-movie": 211, "st-time-pollution": 36, "st-treasure-hunter": 19, "st-heat-escape": 209
    ]

    static func of(_ theme: L17Theme) -> Color {
        guard let hue = hues[theme.id] else { return .clear }
        return Color(hue: hue / 360, saturation: 0.238 / 0.459, brightness: 0.459, opacity: 0.85)
    }
}
