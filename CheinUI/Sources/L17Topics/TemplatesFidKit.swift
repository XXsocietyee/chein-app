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

/// `R2.skeleton`: `detail` is the 5:4 stamp block, the kicker / title lines, the three stat columns and body lines;
/// `list` is five thumbnail rows. Card fill on the paper ground; pulses gently (still under Reduce Motion).
struct L17TplSkeleton: View {
    var list = false
    @State private var dim = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            if list { listRows } else { detail }
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, CheinRadius.xs)
        .opacity(dim ? 0.55 : 1)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(CheinMotion.push.repeatForever(autoreverses: true)) { dim = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Copy("加载中", "Loading").text(lang)))
    }

    @ViewBuilder
    private var detail: some View {
        CheinPaper.card
            .aspectRatio(5 / 4, contentMode: .fit)
            .padding(.horizontal, 6)
            .padding(.bottom, CheinRadius.s)
        HStack { bar(height: 13); Spacer(minLength: L17Metric.hero) }
        HStack { bar(height: 28); Spacer(minLength: L17Metric.cover) }
        HStack(spacing: CheinRadius.s) {
            ForEach(0..<3, id: \.self) { _ in bar(height: 44) }
        }
        .padding(.top, CheinRadius.s)
        bar(height: 44)
            .padding(.top, CheinRadius.s)
        bar(height: 14)
        HStack { bar(height: 14); Spacer(minLength: CheinSpace.rowHeight) }
    }

    @ViewBuilder
    private var listRows: some View {
        ForEach(0..<5, id: \.self) { _ in
            HStack(spacing: 14) {
                bar(height: 64, radius: CheinRadius.xs)
                    .frame(width: 64)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    HStack { bar(height: 15); Spacer(minLength: CheinSpace.rowHeight) }
                    HStack { bar(height: 12); Spacer(minLength: L17Metric.hero / 2) }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func bar(height: CGFloat, radius: CGFloat = 6) -> some View {
        CheinPaper.card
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

// MARK: - Direction A 朱印 kit for the template pages (proto zzz-r2-1219f-a.js: R2.hero / stats / seg / sec / list / kv / cta)

enum L17TplSpace {
    static let scroll = "l17TplPage"
}

/// Page frame of the template pages: the system navigation bar (the lane back leading when the page is not pushed,
/// trailing items as system toolbar buttons), an inline title that arrives once the serif hero title has scrolled
/// under the bar (or the system large title), system scrolling on the paper ground, and the bottom dock pinned to
/// the safe area. `content` gets the scroll proxy for in-page jumps.
struct L17TplPage<Trailing: View, Content: View, Dock: View>: View {
    private let title: CheinCopy
    private let largeTitle: Bool
    private let hasTrailing: Bool
    private let hasDock: Bool
    private let titleAfter: CGFloat
    private let trailing: Trailing
    private let content: (ScrollViewProxy) -> Content
    private let dock: Dock

    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPushedPage) private var pushed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var solid = false
    @State private var edge = false

    init(
        title: CheinCopy,
        largeTitle: Bool = false,
        hasTrailing: Bool = true,
        hasDock: Bool = true,
        titleAfter: CGFloat = 330,
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder content: @escaping (ScrollViewProxy) -> Content,
        @ViewBuilder dock: () -> Dock
    ) {
        self.title = title
        self.largeTitle = largeTitle
        self.hasTrailing = hasTrailing
        self.hasDock = hasDock
        self.titleAfter = titleAfter
        self.trailing = trailing()
        self.content = content
        self.dock = dock()
    }

    var body: some View {
        docked(scroll)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle(title.text(lang))
            .modifier(L17TplTitleMode(large: largeTitle))
            .toolbar { toolbarItems }
            .l17NavEdge(edge)
            .l17HidesTabBar()
    }

    private var scroll: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) { content(proxy) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(alignment: .top) {
                        GeometryReader { geo in
                            Color.clear.preference(key: L17TplOffsetKey.self, value: -geo.frame(in: .named(L17TplSpace.scroll)).minY)
                        }
                    }
            }
            .coordinateSpace(.named(L17TplSpace.scroll))
            .onPreferenceChange(L17TplOffsetKey.self) { y in
                let nextSolid = y > titleAfter
                if nextSolid != solid { solid = nextSolid }
                let nextEdge = y > CheinSpace.rowHeight
                if nextEdge != edge { edge = nextEdge }
            }
        }
    }

    @ViewBuilder
    private func docked<V: View>(_ view: V) -> some View {
        if hasDock {
            view.l17BottomBar { dock }
        } else {
            view
        }
    }

    /// Items that would be empty are left out, so iOS 26 draws no empty glass circle.
    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        if !pushed {
            ToolbarItem(placement: .l17Lead) { L17BackButton() }
        }
        if !largeTitle {
            ToolbarItem(placement: .principal) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .opacity(solid ? 1 : 0)
                    .animation(reduceMotion ? nil : CheinMotion.glass, value: solid)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityHidden(!solid)
            }
        }
        if hasTrailing {
            ToolbarItemGroup(placement: .l17Trail) { trailing }
        }
    }
}

extension View {
    /// The lifted chapter card covers the page, so the navigation bar steps aside while it is up.
    @ViewBuilder
    func l17TplHidesNavBar(_ hidden: Bool) -> some View {
        #if os(iOS)
        toolbar(hidden ? .hidden : .automatic, for: .navigationBar)
        #else
        self
        #endif
    }
}

extension L17TplPage where Trailing == EmptyView, Dock == EmptyView {
    /// A bare page (loading / error / broken link): back only, no dock.
    init(title: CheinCopy, @ViewBuilder content: @escaping (ScrollViewProxy) -> Content) {
        self.init(title: title, hasTrailing: false, hasDock: false, trailing: { EmptyView() }, content: content, dock: { EmptyView() })
    }
}

private struct L17TplTitleMode: ViewModifier {
    let large: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if large {
            content.l17LargeTitle()
        } else {
            content.l17InlineTitle()
        }
    }
}

/// `R2.hero`: the perforated stamp cover (5:4) with the 54 pt vermilion seal over its lower-right corner, the kicker,
/// the serif title, an optional subtitle and a meta line. A tap on the stamp opens the cover viewer.
struct L17TplStampHero<Meta: View>: View {
    private let symbol: String
    private let picture: String?
    private let seal: String
    private let kicker: CheinCopy
    private let title: CheinCopy
    private let subtitle: CheinCopy?
    private let onCover: (() -> Void)?
    private let meta: Meta

    @Environment(\.cheinLang) private var lang

    init(
        symbol: String,
        picture: String?,
        seal: String,
        kicker: CheinCopy,
        title: CheinCopy,
        subtitle: CheinCopy? = nil,
        onCover: (() -> Void)? = nil,
        @ViewBuilder meta: () -> Meta
    ) {
        self.symbol = symbol
        self.picture = picture
        self.seal = seal
        self.kicker = kicker
        self.title = title
        self.subtitle = subtitle
        self.onCover = onCover
        self.meta = meta()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            cover
                .overlay(alignment: .bottomTrailing) {
                    CheinPaperSeal(seal, size: 54, angle: -7)
                        .shadow(color: .black.opacity(0.35), radius: 8, y: 6)
                        .offset(x: 6, y: 18)
                        .allowsHitTesting(false)
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 22)
            if !kicker.text(lang).isEmpty {
                Text(kicker.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .tracking(0.2)
                    .foregroundStyle(CheinPaper.ink2)
                    .padding(.bottom, 6)
            }
            Text(title.text(lang))
                .font(.cheinSerif(32, relativeTo: .largeTitle))
                .tracking(0.5)
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let subtitle, !subtitle.text(lang).isEmpty {
                Text(subtitle.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }
            meta
        }
        .padding(.horizontal, L17Metric.inset)
    }

    @ViewBuilder
    private var cover: some View {
        let stamp = CheinPaperStamp {
            Color.clear
                .aspectRatio(5 / 4, contentMode: .fit)
                .overlay { L17TdArt(symbol: symbol, picture: picture) }
        }
        if let onCover {
            Button(action: onCover) { stamp }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17Copy("查看封面 \(title.zh)", "View cover of \(title.en)").text(lang)))
        } else {
            stamp
        }
    }
}

extension L17TplStampHero where Meta == EmptyView {
    init(symbol: String, picture: String?, seal: String, kicker: CheinCopy, title: CheinCopy, subtitle: CheinCopy? = nil, onCover: (() -> Void)? = nil) {
        self.init(symbol: symbol, picture: picture, seal: seal, kicker: kicker, title: title, subtitle: subtitle, onCover: onCover) { EmptyView() }
    }
}

/// The seal glyph of a title: its first character.
enum L17TplSeal {
    static func glyph(_ title: CheinCopy) -> String {
        String(title.zh.trimmingCharacters(in: .whitespaces).prefix(1))
    }
}

/// `.r2a-stars`: five small stars, the lit ones ink2, the rest at 28 %.
struct L17TplStars: View {
    let rating: Double

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<5, id: \.self) { index in
                Image(systemName: "star.fill")
                    .font(.chein(.caption))
                    .opacity(index < Int(rating.rounded()) ? 1 : 0.28)
            }
        }
        .foregroundStyle(CheinPaper.ink2)
        .accessibilityHidden(true)
    }
}

struct L17TplStat {
    let value: String
    var unit: CheinCopy?
    let label: CheinCopy
}

/// `R2.stats`: three equal columns (bold value, semibold unit, footnote label). Fewer stats keep the column width;
/// accessibility sizes stack them.
struct L17TplStats: View {
    let items: [L17TplStat]

    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CheinRadius.s))
        layout {
            ForEach(0..<(typeSize.isAccessibilitySize ? items.count : max(items.count, 3)), id: \.self) { index in
                if index < items.count {
                    column(items[index])
                } else {
                    Color.clear
                        .frame(maxWidth: .infinity, maxHeight: 1)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, L17Metric.inset)
    }

    private func column(_ item: L17TplStat) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(item.value)
                    .font(.chein(.title1, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink)
                if let unit = item.unit, !unit.text(lang).isEmpty {
                    Text(unit.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink2)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            Text(item.label.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// `.seg.cyt-fill` inside `.r2a-segw`: equal columns on the card fill; the selected label is ink over a 36 × 3 pt ink
/// bar, the others ink2. One selection, selection haptic, selected trait for VoiceOver.
struct L17TplSegment: View {
    let titles: [CheinCopy]
    @Binding var selection: Int

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { index in
                let on = selection == index
                Button(action: {
                    guard selection != index else { return }
                    taps += 1
                    withAnimation(reduceMotion ? nil : CheinMotion.push) { selection = index }
                }) {
                    VStack(spacing: 6) {
                        Text(titles[index].text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(on ? CheinPaper.ink : CheinPaper.ink2)
                            .lineLimit(1)
                        Capsule()
                            .fill(on ? CheinPaper.ink : Color.clear)
                            .frame(width: 36, height: 3)
                    }
                    .padding(.top, 12)
                    .padding(.bottom, 4)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .accessibilityAddTraits(on ? [.isSelected, .isHeader] : [])
            }
        }
        .background(CheinPaper.card)
        .padding(.horizontal, L17Metric.inset)
        .cheinHaptic(.selection, trigger: taps)
        .accessibilityElement(children: .contain)
    }
}

/// `.r2-sec`: title2 bold section title, an optional trailing value, 30 pt above, 12 below.
struct L17TplSection<Trailing: View>: View {
    private let title: CheinCopy
    private let top: CGFloat
    private let trailing: Trailing

    @Environment(\.cheinLang) private var lang

    init(_ title: CheinCopy, top: CGFloat = 30, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.top = top
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            trailing
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(CheinPaper.ink2)
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, top)
        .padding(.bottom, 12)
    }
}

extension L17TplSection where Trailing == EmptyView {
    init(_ title: CheinCopy, top: CGFloat = 30) {
        self.init(title, top: top) { EmptyView() }
    }
}

/// `.r2-list`: the card fill with the list corner; rows draw their own hairline.
struct L17TplList<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
            .padding(.horizontal, L17Metric.inset)
    }
}

/// `R2.kv`: key ink2 leading, value ink trailing, hairlines between rows.
struct L17TplKV: View {
    let rows: [(CheinCopy, CheinCopy)]

    @Environment(\.cheinLang) private var lang

    var body: some View {
        L17TplList {
            ForEach(rows.indices, id: \.self) { index in
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    Text(rows[index].0.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinPaper.ink2)
                    Spacer(minLength: 12)
                    Text(rows[index].1.text(lang))
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(CheinPaper.ink)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta, alignment: .leading)
                .overlay(alignment: .top) {
                    if index > 0 { CheinPaperHairline() }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// `c7.timeline({ numbers: true })` in a card: a numbered circle per row joined by a hairline, title and one line of
/// detail. With `onTap` each row is a button with a chevron.
struct L17TplTimeline: View {
    struct Item {
        let title: CheinCopy
        let detail: CheinCopy
    }

    let items: [Item]
    var onTap: ((Int) -> Void)?

    @Environment(\.cheinLang) private var lang

    var body: some View {
        L17TplList {
            ForEach(items.indices, id: \.self) { index in
                if let onTap {
                    Button(action: { onTap(index) }) { row(index) }
                        .buttonStyle(CheinPaperRowPress())
                        .accessibilityHint(Text(L17Copy("展开章节卡", "Opens the chapter card").text(lang)))
                } else {
                    row(index)
                }
            }
        }
    }

    private func row(_ index: Int) -> some View {
        let item = items[index]
        return HStack(alignment: .top, spacing: 14) {
            Text("\(index + 1)")
                .font(.chein(.footnote, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink2)
                .frame(minWidth: 32, minHeight: 32)
                .background(CheinPaper.raised, in: Circle())
                .overlay(Circle().strokeBorder(CheinPaper.line, lineWidth: 0.5))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title.text(lang))
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinPaper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if !item.detail.text(lang).isEmpty {
                    Text(item.detail.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 5)
            if onTap != nil {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .padding(.top, 9)
                    .accessibilityHidden(true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topLeading) {
            VStack(spacing: 0) {
                Rectangle().fill(index > 0 ? CheinPaper.line : Color.clear).frame(width: 1, height: 16)
                Color.clear.frame(width: 1, height: 32)
                Rectangle().fill(index < items.count - 1 ? CheinPaper.line : Color.clear).frame(width: 1).frame(maxHeight: .infinity)
            }
            .padding(.leading, 16 + 15.5)
            .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// `R2.cta`: the leading glass control and the primary capsule, pinned under the content by `L17TplPage`.
struct L17TplDock<Lead: View>: View {
    private let title: CheinCopy
    private let action: () -> Void
    private let lead: Lead

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    init(_ title: CheinCopy, action: @escaping () -> Void, @ViewBuilder lead: () -> Lead) {
        self.title = title
        self.action = action
        self.lead = lead()
    }

    var body: some View {
        HStack(spacing: 10) {
            lead
            Button(action: {
                taps += 1
                action()
            }) {
                Text(title.text(lang))
            }
            .buttonStyle(CheinDockButtonStyle(.primary))
            .cheinHaptic(.medium, trigger: taps)
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }
}

/// The dock's glass share circle.
struct L17TplDockShare: View {
    let label: CheinCopy
    let action: () -> Void

    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: action) {
            Image(systemName: "square.and.arrow.up")
                .font(.chein(.body, weight: .semibold))
        }
        .buttonStyle(CheinDockButtonStyle(.glass))
        .accessibilityLabel(Text(label.text(lang)))
    }
}

/// `.r2-btn.glass` with a word (topic-preview 详情): a translucent capsule, 52 pt tall, 20 pt sides.
struct L17TplGlassCapsuleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.chein(.body, weight: .semibold))
            .lineLimit(1)
            .foregroundStyle(CheinPaper.ink)
            .padding(.horizontal, 20)
            .frame(minHeight: CheinSpace.cta)
            .background(Capsule().fill(.ultraThinMaterial).overlay(Capsule().fill(CheinPaper.ink.opacity(0.10))))
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `R2.error` / `R2.empty`: a symbol on a card-fill circle, title, optional line, one capsule action.
struct L17TplStateBlock: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    let actionTitle: CheinCopy
    let action: () -> Void

    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinPaper.ink2)
                .frame(minWidth: 64, minHeight: 64)
                .background(CheinPaper.card, in: Circle())
                .accessibilityHidden(true)
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail {
                Text(detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(action: action) {
                Text(actionTitle.text(lang))
            }
            .buttonStyle(CheinDockButtonStyle(.primary))
            .fixedSize()
            .padding(.top, CheinRadius.xs)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.titleToContent + CheinRadius.xs)
        .padding(.top, CheinSpace.rowHeight * 2)
        .padding(.bottom, CheinSpace.titleToContent)
    }
}

/// `.r2a-status`: a dot + word, and a trailing accent link.
struct L17TplStatusLine: View {
    let tint: Color
    let word: CheinCopy
    var link: CheinCopy?
    var action: (() -> Void)?

    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(tint).frame(width: 8, height: 8).accessibilityHidden(true)
            Text(word.text(lang)).foregroundStyle(CheinPaper.ink2)
            Spacer(minLength: 0)
            if let link, let action {
                Button(action: action) {
                    Text(link.text(lang))
                        .foregroundStyle(CheinColor.accent)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
            }
        }
        .font(.chein(.subhead, weight: .medium))
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, 18)
    }
}
