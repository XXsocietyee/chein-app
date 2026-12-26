import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

struct L16HitButton<Label: View>: View {
    private let haptic: CheinHaptic
    private let action: () -> Void
    private let label: () -> Label
    @State private var taps = 0

    init(haptic: CheinHaptic = .selection, action: @escaping () -> Void, @ViewBuilder label: @escaping () -> Label) {
        self.haptic = haptic
        self.action = action
        self.label = label
    }

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }, label: label)
        .buttonStyle(L16Press())
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// The approved sheet: a plain `<h4>` title, closed by the grabber and 知道了 (no ✕, as the club sheets of #1070).
struct L16HeadedSheet<Content: View>: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, CheinSpace.side)
            L16SheetScroll(fits: true) {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    content()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .l16FitsContent(true)
    }
}

/// A row or tile settles in the way `member-in` does.
private struct L16Settle: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .opacity(on || reduceMotion ? 1 : 0)
            .offset(y: on || reduceMotion ? 0 : CheinRadius.xs)
            .scaleEffect(on || reduceMotion ? 1 : 0.98)
            .animation(reduceMotion ? nil : CheinMotion.push, value: on)
            .onAppear { on = true }
    }
}

extension View {
    func l16Settle() -> some View { modifier(L16Settle()) }
    /// Keeps the system swipe from popping this page while its own sheet or layer is up.
    func l16SwipeBack(enabled: Bool = true) -> some View { preference(key: L16SwipeLocked.self, value: !enabled) }
}

/// Native sheet (C, or D when `full`). Bumping `dismissSignal` closes it; any close calls `onDismiss`.
struct L16MotionSheet<Content: View>: View {
    var full: Bool = false
    var dismissSignal: Int = 0
    var isDirty: Bool = false
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content

    @EnvironmentObject private var covers: L16Covers
    @EnvironmentObject private var bus: L16Bus
    @State private var level: Int?

    var body: some View {
        CheinSheetHost(kind: full ? .tall : .medium, isDirty: .constant(isDirty), onClose: onDismiss) {
            L16MotionCloser(signal: dismissSignal) { content() }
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

private struct L16MotionCloser<Content: View>: View {
    let signal: Int
    @ViewBuilder var content: () -> Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        content()
            .onChange(of: signal) { _, next in
                if next > 0 { dismiss() }
            }
    }
}

/// `items` as native sheets, each presented from inside the one below.
struct L16MotionStack<Item: Identifiable, Content: View>: View {
    let items: [Item]
    var depth = 0
    let full: (Item) -> Bool
    let signal: (Item) -> Int
    var dirty: (Item) -> Bool = { _ in false }
    let onDismiss: () -> Void
    @ViewBuilder let content: (Item) -> Content

    var body: some View {
        if depth < items.count {
            let item = items[depth]
            L16MotionSheet(full: full(item), dismissSignal: signal(item), isDirty: dirty(item), onDismiss: onDismiss) {
                content(item)
                    .overlay {
                        L16MotionStack(items: items, depth: depth + 1, full: full, signal: signal, dirty: dirty, onDismiss: onDismiss, content: content)
                    }
            }
            .id(item.id)
        }
    }
}

/// Centered dialog. Opens and closes with `CheinMotion.pop`.

/// Share sheet rows from the prototype share surface.
struct L16ShareCover: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    /// QA-164: the public link 复制链接 writes to the pasteboard. Live pages pass it (nil hides 复制链接 there, as
    /// `CheinShareTargets` does without a share base); the prototype preview keeps its banner-only row.
    var link: String? = nil
    var live = false
    var onPick: () -> Void

    private let items: [(CheinCopy, String, CheinCopy)] = [
        (CheinCopy(zh: "微信好友", en: "WeChat friends"), "bubble.left", CheinCopy(zh: "已发送给微信好友", en: "Sent to a WeChat friend")),
        (CheinCopy(zh: "朋友圈", en: "Moments"), "sparkles", CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")),
        (CheinCopy(zh: "复制链接", en: "Copy link"), "link", CheinCopy(zh: "已复制链接", en: "Link copied")),
        (CheinCopy(zh: "生成海报", en: "Create poster"), "photo", CheinCopy(zh: "海报已生成，长按可保存", en: "Poster is ready. Touch and hold to save it.")),
        (CheinCopy(zh: "保存图片", en: "Save image"), "square.and.arrow.down", CheinCopy(zh: "已保存到相册", en: "Saved to Photos")),
    ]

    private var visibleItems: [(CheinCopy, String, CheinCopy)] {
        live && link == nil ? items.filter { $0.1 != "link" } : items
    }

    var body: some View {
        if live || !CheinData.samplesAllowed {
            // Live and Release: the system share sheet and a real copy of the invite link, not banner-only success.
            let text = CheinCopy(zh: "城瘾 · 邀请你一起探索城市", en: "Chein · Come explore the city with me").text(lang)
            CheinShareTargets(title: text, text: text, link: link) {
                onPick()
                bus.say(CheinShareTargets.copied, lang: lang)
            }
        } else {
            prototypeTargets
        }
    }

    private var prototypeTargets: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                ForEach(visibleItems.indices, id: \.self) { i in
                    let item = visibleItems[i]
                    Button {
                        if item.1 == "link", let link { CheinShareTargets.copy(link) }
                        onPick()
                        bus.say(item.2, lang: lang)
                    } label: {
                        VStack(spacing: CheinRadius.xs) {
                            Image(systemName: item.1)
                                .font(.chein(.title3))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                                .background(.ultraThinMaterial, in: Circle())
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
                }
            }
        }
    }
}

// MARK: - Report flow kit (prototype member-res, state-box, sk, chip, member-tl, member-tile, undo-toast)

/// `R.seal('讫', { z: 64, rot: -6 })`: the seal a finished report, appeal or complaint lands on (`✓` in English).
struct L16DoneSeal: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L16SealTile(glyph: lang == .en ? "✓" : "讫", size: L16StateMetric.tile, rotation: -6)
    }
}

fileprivate enum L16RepKind {
    case ok, bad, wait
}

/// Small spinning ring, the prototype `member-spin` / `.btn.busy::after`.
fileprivate struct L16RepRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let tint: Color
    let size: CGFloat

    init(tint: Color, size: CGFloat) {
        self.tint = tint
        self.size = size
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.8) / 0.8
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(tint, style: StrokeStyle(lineWidth: CheinRadius.xs / 3, lineCap: .round))
                .frame(width: size, height: size)
                .rotationEffect(.degrees(reduceMotion ? 0 : turn * 360))
        }
        .l16LoadingLabel()
    }
}

/// Full-width (or compact) pill. `busyFor` runs the prototype `data-busy` spinner first, then a success haptic, then the action.
/// `dim` keeps the pill tappable (an early tap says what is missing); `enabled: false` really disables it.
fileprivate struct L16RepPill: View {
    let title: String
    let kind: CheinButton.Kind
    let compact: Bool
    let dim: Bool
    let enabled: Bool
    let busyFor: Double?
    let haptic: CheinHaptic
    let action: () -> Void
    @State private var busy = false
    @State private var taps = 0
    @State private var done = 0

    init(_ title: String, kind: CheinButton.Kind = .primary, compact: Bool = false, dim: Bool = false, enabled: Bool = true, busyFor: Double? = nil, haptic: CheinHaptic = .medium, action: @escaping () -> Void) {
        self.title = title
        self.kind = kind
        self.compact = compact
        self.dim = dim
        self.enabled = enabled
        self.busyFor = busyFor
        self.haptic = haptic
        self.action = action
    }

    var body: some View {
        Button {
            guard !busy else { return }
            if let busyFor {
                withAnimation(CheinMotion.press) { busy = true }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: UInt64(busyFor * 1_000_000_000))
                    busy = false
                    done += 1
                    action()
                }
            } else {
                taps += 1
                action()
            }
        } label: {
            ZStack {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(busy ? 0 : 1)
                if busy {
                    L16RepRing(tint: kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary, size: CheinRadius.m + CheinRadius.xs / 4)
                }
            }
            .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, compact ? CheinSpace.titleToContent : CheinSpace.side)
            .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? CheinHit.minimum : CheinSpace.cta)
            .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(L16Press())
        .disabled(!enabled || busy)
        // The whole pill at 38 %, flattened first: without the group the dark text and the white fill fade apart and
        // the fill shows through the text (pictures 27, 下一步 hardly readable).
        .compositingGroup()
        .opacity(enabled && !dim ? 1 : 0.38)
        .animation(CheinMotion.glass, value: dim)
        .cheinHaptic(haptic, trigger: taps)
        .cheinHaptic(.success, trigger: done)
        .accessibilityLabel(Text(title))
    }
}

/// Prototype `res` (trust.js, `.r5-empty.r5-res`): a bare spinner (wait), a plain ink3 warning glyph (bad) or the 64 pt
/// seal 讫 (ok) that drops in, a 22 pt bold title, a grey line, then full-width pills.
fileprivate struct L16RepResult<Actions: View>: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let kind: L16RepKind
    let title: CheinCopy
    let detail: CheinCopy?
    let actions: () -> Actions
    @State private var popped = false
    @State private var landed = 0

    init(kind: L16RepKind, title: CheinCopy, detail: CheinCopy? = nil, @ViewBuilder actions: @escaping () -> Actions) {
        self.kind = kind
        self.title = title
        self.detail = detail
        self.actions = actions
    }

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            VStack(spacing: CheinRadius.s) {
                badge
                Text(title.text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let detail {
                    Text(detail.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            VStack(spacing: CheinRadius.xs) {
                actions()
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, CheinSpace.side)
        .cheinHaptic(kind == .ok ? .success : .error, trigger: landed)
        .onAppear {
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { popped = true }
            if kind != .wait { landed += 1 }
        }
    }

    private var badge: some View {
        ZStack {
            switch kind {
            case .wait:
                L16RepRing(tint: CheinColor.textSecondary, size: CheinSpace.titleToContent + CheinRadius.xs / 2)
            case .ok:
                L16DoneSeal()
            case .bad:
                Image(systemName: "exclamationmark.triangle")
                    .font(.chein(.largeTitle, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .scaleEffect(popped || reduceMotion ? 1 : 0.4)
        .opacity(popped || reduceMotion ? 1 : 0)
        .accessibilityHidden(kind != .wait)
    }
}

extension L16RepResult where Actions == EmptyView {
    init(kind: L16RepKind, title: CheinCopy, detail: CheinCopy? = nil) {
        self.init(kind: kind, title: title, detail: detail) { EmptyView() }
    }
}

/// Prototype `state-box` under the c7 / R5 skin (L16StateKit): icon tile on rings, bold title, grey detail, white pill.
fileprivate struct L16RepStateBox: View {
    @Environment(\.cheinLang) private var lang
    let symbol: String
    let title: CheinCopy
    let detail: CheinCopy?
    let actionTitle: CheinCopy?
    let busy: Bool
    let action: (() -> Void)?

    init(symbol: String, title: CheinCopy, detail: CheinCopy? = nil, actionTitle: CheinCopy? = nil, busy: Bool = false, action: (() -> Void)? = nil) {
        self.symbol = symbol
        self.title = title
        self.detail = detail
        self.actionTitle = actionTitle
        self.busy = busy
        self.action = action
    }

    var body: some View {
        L16StateLayout(symbol: symbol, title: title, detail: detail) {
            if let actionTitle, let action {
                L16StatePill(title: actionTitle.text(lang), busy: busy, action: action)
                    .l16StateActionGap()
            }
        }
    }
}

/// Prototype `.sk`: dim block with a travelling sheen.
fileprivate struct L16RepBlock: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let height: CGFloat
    let width: CGFloat?

    init(height: CGFloat, width: CGFloat? = nil) {
        self.height = height
        self.width = width
    }

    var body: some View {
        CheinRadius.continuous(CheinRadius.s)
            .fill(CheinColor.textPrimary.opacity(0.05))
            .overlay {
                if !reduceMotion {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                        let t = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.2) / 1.2
                        GeometryReader { geo in
                            LinearGradient(
                                colors: [Color.clear, CheinColor.textPrimary.opacity(0.06), Color.clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(width: geo.size.width * 0.5)
                            .offset(x: (CGFloat(t) * 1.5 - 0.5) * geo.size.width)
                        }
                    }
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
                }
            }
            .frame(width: width, height: height)
    }
}

/// `ui.skeleton('list')` and `ui.skeleton('cards')`; fades in after 0.3 s like `skIn`.
fileprivate struct L16RepSkeleton: View {
    let cards: Bool
    @State private var shown = false

    init(cards: Bool) {
        self.cards = cards
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            if cards {
                ForEach(0..<3, id: \.self) { _ in
                    L16RepBlock(height: CheinSpace.rowHeight * 3 - CheinRadius.xs / 2)
                }
            } else {
                ForEach(0..<5, id: \.self) { _ in
                    HStack(alignment: .center, spacing: CheinRadius.s) {
                        L16RepBlock(height: CheinSpace.rowHeight + CheinRadius.xs, width: CheinSpace.rowHeight * 2 - CheinRadius.s)
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L16RepBlock(height: CheinSpace.side)
                                .padding(.trailing, CheinSpace.titleToContent)
                            L16RepBlock(height: CheinRadius.s)
                                .padding(.trailing, CheinSpace.rowHeight + CheinSpace.titleToContent)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .opacity(shown ? 1 : 0)
        .onAppear {
            withAnimation(CheinMotion.glass.delay(0.3)) { shown = true }
        }
        .accessibilityElement(children: .ignore)
        .l16LoadingLabel()
    }
}

/// Prototype `.chip` with its green / orange / blue / plain tones.
fileprivate struct L16RepChip: View {
    let text: String
    let tone: L16Tone

    init(text: String, tone: L16Tone) {
        self.text = text
        self.tone = tone
    }

    var body: some View {
        let plain = tone == .secondary
        return Text(text)
            .font(.chein(.caption, weight: .medium))
            .foregroundStyle(plain ? CheinColor.textPrimary : tone.color)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, CheinRadius.xs + CheinRadius.xs / 8)
            .padding(.vertical, CheinRadius.xs / 2)
            .background(plain ? CheinColor.textPrimary.opacity(0.12) : tone.color.opacity(0.16), in: Capsule())
    }
}

/// Row press = background highlight (`.member-row:active`), not a scale.
fileprivate struct L16RepRowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(CheinColor.textPrimary.opacity(configuration.isPressed ? 0.05 : 0))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.member-opt:active`: a slightly stronger highlight for radio rows.
fileprivate struct L16RepOptPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(CheinColor.textPrimary.opacity(configuration.isPressed ? 0.08 : 0))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Round header buttons (`.ios-ok:active{transform:scale(.88)}`).
fileprivate struct L16RepCirclePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .animation(CheinMotion.pop, value: configuration.isPressed)
    }
}

fileprivate struct L16RepHairline: View {
    var body: some View {
        Rectangle()
            .fill(CheinColor.textPrimary.opacity(0.1))
            .frame(height: 0.5)
            .padding(.leading, CheinSpace.side)
            .accessibilityHidden(true)
    }
}

/// `.group` with the prototype 6 pt inner rhythm.
fileprivate struct L16RepGroup<Content: View>: View {
    let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        VStack(spacing: 0) { content() }
            .padding(.vertical, CheinRadius.xs * 3 / 4)
            .frame(maxWidth: .infinity)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }
}

/// Multi-line field. With a label it is the prototype `.field` (label inside, top-left); without, `member-ta`.
fileprivate struct L16RepTextArea: View {
    @Environment(\.cheinLang) private var lang
    let label: CheinCopy?
    let placeholder: String
    @Binding var text: String
    let limit: Int
    let minHeight: CGFloat
    let fill: Color
    let radius: CGFloat
    /// QA-256: false drops the required ` *` (a live report's note is optional).
    var required: Bool = true
    /// False keeps a text over `limit` as it is; the page then says so and does not send it.
    var cuts: Bool = true
    @FocusState private var focused: Bool
    /// The label's line above the text; it grows with the label.
    @ScaledMetric(relativeTo: .caption) private var labelRoom: CGFloat = CheinSpace.titleToContent

    init(label: CheinCopy? = nil, placeholder: String, text: Binding<String>, limit: Int, minHeight: CGFloat, fill: Color, radius: CGFloat, required: Bool = true, cuts: Bool = true) {
        self.required = required
        self.cuts = cuts
        self.label = label
        self.placeholder = placeholder
        self._text = text
        self.limit = limit
        self.minHeight = minHeight
        self.fill = fill
        self.radius = radius
    }

    var body: some View {
        let top: CGFloat = label == nil ? CheinRadius.xs : max(labelRoom, CheinSpace.titleToContent)
        let height: CGFloat = label == nil ? minHeight : minHeight + top - CheinSpace.titleToContent
        return ZStack(alignment: .topLeading) {
            if let label {
                (Text(label.text(lang)).foregroundStyle(CheinColor.textTertiary)
                    + Text(required ? " *" : "").foregroundStyle(CheinColor.destructive))
                    .font(.chein(.caption, weight: .medium))
                    .padding(.top, CheinRadius.s)
                    .padding(.leading, CheinSpace.side + CheinRadius.xs / 4)
                    .accessibilityHidden(true)
            }
            if text.isEmpty {
                Text(placeholder)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, top + CheinRadius.xs)
                    .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            TextEditor(text: $text)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .scrollContentBackground(.hidden)
                .focused($focused)
                .padding(.top, top)
                .padding(.bottom, CheinRadius.xs)
                .padding(.horizontal, CheinRadius.s)
                .frame(minHeight: height)
                .accessibilityLabel(Text(label?.text(lang) ?? placeholder))
        }
        .frame(maxWidth: .infinity, minHeight: height, alignment: .topLeading)
        .background(focused ? CheinColor.textPrimary.opacity(0.11) : fill, in: CheinRadius.continuous(radius))
        .animation(CheinMotion.glass, value: focused)
        .onChange(of: text) { _, newValue in
            if cuts, newValue.count > limit {
                text = String(newValue.prefix(limit))
            }
        }
    }
}

/// A picked screenshot tile (`member-tile`) with its ✕.
fileprivate struct L16RepShotTile: View {
    @Environment(\.cheinLang) private var lang
    let number: Int
    let remove: () -> Void

    init(number: Int, remove: @escaping () -> Void) {
        self.number = number
        self.remove = remove
    }

    var body: some View {
        // trust.js rpShot: every picked screenshot is `assets/fe-night.jpg`, object-fit: cover, 12 px corners.
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { CheinPicture("fe-night.jpg") }
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            .overlay(alignment: .topTrailing) {
                Button(action: remove) {
                    Image(systemName: "xmark")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                        .background(CheinColor.primaryText.opacity(0.6), in: Circle())
                        .padding(CheinRadius.xs / 2)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum, alignment: .topTrailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L16Press())
                .accessibilityLabel(Text(CheinCopy(zh: "删除截图", en: "Delete screenshot").text(lang)))
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(CheinCopy(zh: "截图 \(number)", en: "Screenshot \(number)").text(lang)))
    }
}

/// Prototype `undo-toast`: label + white 撤销 pill; closes itself after `CheinUndo.window`.
fileprivate struct L16RepUndoBar: View {
    @Environment(\.cheinLang) private var lang
    let text: CheinCopy
    let undo: () -> Void

    init(text: CheinCopy, undo: @escaping () -> Void) {
        self.text = text
        self.undo = undo
    }

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            Text(text.text(lang))
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: undo) {
                Text(CheinCopy(zh: "撤销", en: "Undo").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minHeight: CheinHit.minimum - CheinRadius.s)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L16Press())
        }
        .padding(.leading, CheinSpace.side + CheinRadius.xs / 2)
        .padding(.trailing, CheinRadius.xs)
        .background(CheinColor.surface.opacity(0.94), in: Capsule())
        .overlay { Capsule().stroke(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5) }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: Text(CheinCopy(zh: "撤销", en: "Undo").text(lang))) { undo() }
    }
}

/// Prototype tabs `cyt-fill`: equal columns, a 36 pt thumb that springs between tabs.
fileprivate struct L16RepTabs: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let titles: [CheinCopy]
    @Binding var index: Int
    @Namespace private var thumb
    @State private var taps = 0

    init(titles: [CheinCopy], index: Binding<Int>) {
        self.titles = titles
        self._index = index
    }

    var body: some View {
        // 12-20 parity: the `.r5a .seg` segmented control (L16PillTabs), same selection and haptic.
        L16PillTabs(titles: titles, index: $index)
    }
}

/// One step of 处理进度: its title, its time, and the platform's own public note (report-common/view.js `desc`).
struct L16RepNode: Equatable {
    let title: String
    let time: String
    var note = ""
}

/// Prototype `R.tl`: a seal for every step that is done, an outlined square with a dot for the one that runs.
fileprivate struct L16RepTimeline: View {
    @Environment(\.cheinLang) private var lang
    let nodes: [L16RepNode]
    /// The report has no conclusion yet: its last step is still running.
    let running: Bool

    init(nodes: [L16RepNode], running: Bool) {
        self.nodes = nodes
        self.running = running
    }

    private var tile: CGFloat { CheinSpace.side + CheinRadius.xs * 3 / 4 }

    @ViewBuilder
    private func mark(_ i: Int, current: Bool) -> some View {
        if current && running {
            RoundedRectangle(cornerRadius: CheinRadius.xs / 2, style: .continuous)
                .strokeBorder(CheinColor.accent, lineWidth: 1.5)
                .frame(width: tile, height: tile)
                .overlay {
                    RoundedRectangle(cornerRadius: CheinRadius.xs / 4, style: .continuous)
                        .fill(CheinColor.accent)
                        .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                }
                .accessibilityHidden(true)
        } else {
            L16SealTile(glyph: lang == .en ? "✓" : Self.glyph(i, title: nodes[i].title), size: tile)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(nodes.indices, id: \.self) { i in
                let current = i == nodes.count - 1
                HStack(alignment: .top, spacing: CheinRadius.s + CheinRadius.xs / 4) {
                    // `R.tl` seal nodes (受 / 理 / 查 / 结) joined by a vermilion rule.
                    VStack(spacing: CheinRadius.xs / 4) {
                        mark(i, current: current)
                            .padding(.top, CheinRadius.xs / 4)
                        if !current {
                            Rectangle()
                                .fill(CheinColor.textPrimary.opacity(0.6))
                                .frame(width: 1)
                                .frame(maxHeight: .infinity)
                        }
                    }
                    .frame(width: CheinSpace.titleToContent)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                        Text(nodes[i].title)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if !nodes[i].time.isEmpty {
                            Text(nodes[i].time)
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if !nodes[i].note.isEmpty {
                            Text(nodes[i].note)
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, current ? 0 : CheinSpace.side)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)))
            }
        }
        .padding(.vertical, CheinRadius.xs / 2)
        .animation(CheinMotion.push, value: nodes.count)
    }

    /// The node's seal glyph: submitted 受, accepted 理, investigating 查, appeal 申, any outcome 结.
    static func glyph(_ index: Int, title: String) -> String {
        if title.contains("申诉") || title.localizedCaseInsensitiveContains("appeal") { return "申" }
        if index == 0 { return "受" }
        if title.contains("受理") || title.localizedCaseInsensitiveContains("accepted") { return "理" }
        if title.contains("调查") || title.localizedCaseInsensitiveContains("investigat") { return "查" }
        return "结"
    }
}

/// Sheet with the prototype `ios-sh` header (clubs-a/00-shared.js upgrades every sheet `h4`):
/// a glass ✕ top-left that closes the top layer, the title, and an accent ✓ that runs the sheet's primary
/// action (hidden when the sheet has none). The whole header row drags the sheet like the grabber.
fileprivate struct L16RepSheet<Content: View>: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    let close: () -> Void
    let ok: (() -> Void)?
    let okHaptic: CheinHaptic
    /// A short step: as tall as its content (`l16FitsContent`).
    let fits: Bool
    let content: () -> Content
    @State private var okTaps = 0

    init(title: CheinCopy, close: @escaping () -> Void, ok: (() -> Void)? = nil, okHaptic: CheinHaptic = .medium, fits: Bool = false, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.close = close
        self.ok = ok
        self.okHaptic = okHaptic
        self.fits = fits
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                // UI-STANDARD §7: sheet Close leading, Done trailing.
                CheinRoundButton(systemName: "xmark", label: CheinCopy(zh: "关闭", en: "Close").text(lang), action: close)
                Text(title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                if let ok {
                    Button {
                        okTaps += 1
                        ok()
                    } label: {
                        Image(systemName: "checkmark")
                            .font(.chein(.subhead, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.accent, in: Circle())
                            .shadow(color: CheinColor.accent.opacity(0.35), radius: CheinRadius.xs - 1, x: 0, y: CheinRadius.xs / 2)
                            .contentShape(Circle())
                    }
                    .buttonStyle(L16RepCirclePress())
                    .cheinHaptic(okHaptic, trigger: okTaps)
                    .accessibilityLabel(Text(CheinCopy(zh: "完成", en: "Done").text(lang)))
                }
            }
            .padding(.top, CheinSpace.side)
            L16SheetScroll(fits: fits) {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    content()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .l16FitsContent(fits)
    }
}

fileprivate struct L16RepShotUndo: Equatable {
    let shot: Int
    let index: Int
    let nonce: Int
}

// MARK: - report (report-sheet flow)

struct L16MissingReportTarget: View {
    let canViewHistory: Bool
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus

    var body: some View {
        L16Page(title: CheinCopy(zh: "举报", en: "Report")) {
            L16RepResult(
                kind: .bad,
                title: CheinCopy(zh: "无法确认举报对象", en: "Report target unavailable"),
                detail: CheinCopy(zh: "举报未提交。请从要举报的内容或用户主页重新进入。",
                                  en: "No report was submitted. Open the content or profile you want to report and try again.")
            ) {
                L16RepPill(CheinCopy(zh: "返回", en: "Back").text(lang), haptic: .selection) { bus.pop() }
                if canViewHistory {
                    L16RepPill(CheinCopy(zh: "查看我的举报", en: "View my reports").text(lang), kind: .secondary, haptic: .selection) {
                        bus.push(CheinLink.to("report-list"), lang: lang)
                    }
                }
            }
        }
    }
}

/// report-sheet `_unknownPending`: the report of an account against a member whose answer never came. Opening the page
/// again returns to 提交结果未知 with the same words, so 再试一次 repeats that report.
@MainActor enum L16OpenReport {
    struct Draft: Equatable {
        let reason: String
        let note: String
    }

    private static var drafts: [String: Draft] = [:]

    private static func key(viewer: Int?, member: Int) -> String { "\(viewer ?? 0)-\(member)" }

    static func draft(viewer: Int?, member: Int) -> Draft? { drafts[key(viewer: viewer, member: member)] }

    static func keep(_ draft: Draft?, viewer: Int?, member: Int) { drafts[key(viewer: viewer, member: member)] = draft }
}

struct ReportPage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var bus: L16Bus
    let state: String
    let target: String?
    /// QA-256: the server member being reported (live profile). With it and a registered `CheinSafetyData`, 提交举报
    /// sends the real report; without it the page is the prototype preview.
    let memberID: Int?
    @State private var phase: String
    @State private var reason: String
    @State private var detail: String
    /// The live write's own failure line (server message, or 请先登录).
    @State private var liveFailure: CheinCopy?
    /// 受理编号 of the accepted live report.
    @State private var liveCase: String?
    /// The live report is on its way (see `.task(id: phase)`).
    @State private var sending = false
    @State private var shots: [Int] = []
    @State private var nextShot = 1
    @State private var fieldError = false
    @State private var warn = 0
    @State private var undo: L16RepShotUndo?
    @State private var undoNonce = 0
    @State private var removed = 0
    @State private var restored = 0
    @State private var picks = 0

    init(state: String, target: String?, memberID: Int? = nil) {
        self.state = state
        self.target = target
        self.memberID = memberID
        let open: L16OpenReport.Draft? = Self.openDraft(memberID)
        _phase = State(initialValue: open == nil ? state : "unknown")
        _reason = State(initialValue: open?.reason ?? "")
        _detail = State(initialValue: open?.note ?? "")
    }

    @MainActor private static func openDraft(_ memberID: Int?) -> L16OpenReport.Draft? {
        guard let memberID, memberID > 0, let safety = L16Live.safety else { return nil }
        return L16OpenReport.draft(viewer: safety.viewerID, member: memberID)
    }

    /// The live write, when this page reports a real member through the app's safety provider.
    private var liveTarget: (any CheinSafetyData, Int)? {
        guard let memberID, memberID > 0, let safety = L16Live.safety else { return nil }
        return (safety, memberID)
    }

    private var pageTitle: CheinCopy {
        switch target {
        case "帖文": CheinCopy(zh: "举报帖文", en: "Report post")
        case "用户": CheinCopy(zh: "举报用户", en: "Report user")
        case "活动", "activity": CheinCopy(zh: "举报活动", en: "Report event")
        case "俱乐部", "club": CheinCopy(zh: "举报俱乐部", en: "Report club")
        case "内容": CheinCopy(zh: "举报内容", en: "Report content")
        case let word? where !word.isEmpty: CheinCopy(zh: "举报\(word)", en: "Report \(word)")
        default: CheinCopy(zh: "举报", en: "Report")
        }
    }

    private var lead: CheinCopy {
        switch target {
        case "帖文": CheinCopy(zh: "你正在举报这个帖文，请选择原因", en: "You're reporting this post. Choose a reason.")
        case "用户": CheinCopy(zh: "你正在举报这个用户，请选择原因", en: "You're reporting this user. Choose a reason.")
        case "活动", "activity": CheinCopy(zh: "你正在举报这个活动，请选择原因", en: "You're reporting this event. Choose a reason.")
        case "俱乐部", "club": CheinCopy(zh: "你正在举报这个俱乐部，请选择原因", en: "You're reporting this club. Choose a reason.")
        default: CheinCopy(zh: "你正在举报这个内容，请选择原因", en: "You're reporting this content. Choose a reason.")
        }
    }

    /// 受理编号 under 举报已提交: the server's for a live report (no line without one), the approved page's in the preview.
    private var receipt: CheinCopy? {
        guard liveTarget != nil else { return CheinCopy(zh: "受理编号 RP20261211-0231", en: "Case RP20261211-0231") }
        return liveCase.map { CheinCopy(zh: "受理编号 \($0)", en: "Case \($0)") }
    }

    /// 查看我的举报 only where the page can be read.
    private var historyOpen: Bool {
        CheinSessionPage.path(for: CheinSafety.reportUnconfirmedPage) != nil && (L16Live.data?.reportHistoryOpen ?? true)
    }

    private var chosen: (CheinCopy, CheinCopy, CheinCopy?)? {
        choices.first { $0.0.zh == reason }
    }

    /// A live report offers the server's reasons; the preview the approved page's.
    private var choices: [(CheinCopy, CheinCopy, CheinCopy?)] {
        liveTarget != nil ? L16Library.serverReasons : L16Library.reportReasons
    }

    /// report-sheet `checkDescription`: the trimmed note is over the server's limit.
    private var noteTooLong: Bool {
        detail.trimmingCharacters(in: .whitespacesAndNewlines).utf16.count > CheinSafety.reportNoteLimit
    }

    private var formReady: Bool {
        if noteTooLong { return false }
        // QA-256: a live report's note is optional (the reason is the report); the preview keeps the 5-character rule.
        if liveTarget != nil { return true }
        return detail.trimmingCharacters(in: .whitespacesAndNewlines).count >= 5
    }

    private var showsBar: Bool {
        phase == "normal" || phase == "form"
    }

    var body: some View {
        L16Page(title: pageTitle, footer: {
            if showsBar { bar }
        }) {
            content
                .id(phase)
                .transition(.opacity)
        }
        // The description field: a scroll closes the keyboard.
        .scrollDismissesKeyboard(.interactively)
        .overlay(alignment: .bottom) {
            if let undo {
                L16RepUndoBar(text: CheinCopy(zh: "已删除截图", en: "Screenshot deleted")) { restore(undo) }
                    .padding(.bottom, CheinSpace.cta + CheinSpace.sectionTop + CheinSpace.side * 2)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .cheinHaptic(.warning, trigger: warn)
        .cheinHaptic(.medium, trigger: removed)
        .cheinHaptic(.light, trigger: restored)
        .cheinHaptic(.selection, trigger: picks)
        .task(id: phase) {
            if phase == "loading" {
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                guard !Task.isCancelled else { return }
                go("normal")
            } else if phase == "submitting" {
                if let live = liveTarget {
                    // Its own task, once: another tab must not cut the sending off, and coming back while it runs must
                    // not send a second report.
                    guard !sending else { return }
                    sending = true
                    Task { @MainActor in
                        await submitLive(live.0, member: live.1)
                        sending = false
                    }
                    return
                }
                try? await Task.sleep(nanoseconds: 1_100_000_000)
                guard !Task.isCancelled else { return }
                go("success")
            }
        }
    }

    /// QA-256: one report write (community-trust `MEMBER`) with the chosen reason and the optional note.
    private func submitLive(_ safety: any CheinSafetyData, member: Int) async {
        let note = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        let viewer = safety.viewerID
        let earlier = L16OpenReport.draft(viewer: viewer, member: member)
        let result = await safety.report(.member(id: member), reason: reason, note: note)
        let next = Self.phase(after: result, open: earlier != nil)
        liveFailure = nil
        switch result {
        case .done:
            liveCase = L16Live.data?.reportCase(memberID: member)
            L16OpenReport.keep(nil, viewer: viewer, member: member)
        case .unconfirmed:
            // Timeout or lost connection after sending: the report may have arrived. No second send on its own.
            L16OpenReport.keep(L16OpenReport.Draft(reason: reason, note: note), viewer: viewer, member: member)
        case .failed, .signedOut:
            if next == "failed", result != .signedOut { L16OpenReport.keep(nil, viewer: viewer, member: member) }
            let text = CheinSafety.failureText(result)
            liveFailure = CheinCopy(zh: text.zh, en: text.en)
        }
        go(next)
    }

    /// Where an answer leads. `open`: an earlier try of this report has no answer; a try that ends without a word of
    /// the server (no connection) then leaves it as unknown as before.
    static func phase(after result: CheinSafetyResult, open: Bool) -> String {
        switch result {
        case .done: return "success"
        case .unconfirmed: return "unknown"
        case .signedOut: return "failed"
        case .failed(let message): return open && message == nil ? "unknown" : "failed"
        }
    }

    private func go(_ next: String) {
        withAnimation(reduceMotion ? nil : CheinMotion.push) { phase = next }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case "loading":
            L16RepResult(kind: .wait, title: CheinCopy(zh: "正在读取举报原因", en: "Loading report reasons"))
        case "load-failed":
            L16RepResult(kind: .bad, title: CheinCopy(zh: "暂时无法举报", en: "Can't report right now"), detail: CheinCopy(zh: "举报原因加载失败，请检查网络", en: "Couldn't load report reasons. Check your connection.")) {
                L16RepPill(CheinCopy(zh: "重试", en: "Retry").text(lang), busyFor: 0.9) { go("normal") }
                L16RepPill(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary, haptic: .selection) { bus.pop() }
            }
        case "submitting":
            L16RepResult(kind: .wait, title: CheinCopy(zh: "正在提交举报", en: "Submitting report"), detail: CheinCopy(zh: "请勿离开本页", en: "Please don't leave this page"))
        case "success":
            // A live report shows the case number of the server's answer, or none; 知道了 returns to the profile.
            L16RepResult(kind: .ok, title: CheinCopy(zh: "举报已提交", en: "Report submitted"),
                         detail: receipt) {
                L16RepPill(CheinCopy(zh: "知道了", en: "Got it").text(lang), haptic: .light) { bus.pop() }
                if liveTarget == nil || historyOpen {
                    L16RepPill(CheinCopy(zh: "查看我的举报", en: "View my reports").text(lang), kind: .secondary, haptic: .selection) {
                        bus.push(CheinLink.to("report-list"), lang: lang)
                    }
                }
            }
        case "failed":
            L16RepResult(kind: .bad, title: CheinCopy(zh: "举报没有提交成功", en: "Report couldn't be submitted"), detail: liveFailure ?? CheinCopy(zh: "说明里包含无法识别的内容，请修改后再试", en: "The description contains unrecognizable content. Edit it and try again.")) {
                L16RepPill(CheinCopy(zh: "返回修改", en: "Back to edit").text(lang), haptic: .selection) { go("form") }
                L16RepPill(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary, haptic: .selection) { bus.pop() }
            }
        case "unknown":
            // Live: the same report again with the same key (UGCReportLedger), so the server stores it once.
            L16RepResult(kind: .bad, title: CheinCopy(zh: "提交结果未知", en: "Submission result unknown"), detail: CheinCopy(zh: "再试一次不会重复提交", en: "Retrying will not submit twice")) {
                L16RepPill(CheinCopy(zh: "再试一次", en: "Try again").text(lang)) { go("submitting") }
                L16RepPill(CheinCopy(zh: "稍后再说", en: "Maybe later").text(lang), kind: .secondary, haptic: .selection) { bus.pop() }
            }
        case "form":
            form
        case "normal":
            reasons
        default:
            EmptyView()
        }
    }

    /// `.group-title` 选择原因, then one `.group` of `.member-opt` rows (regular 17 pt, 13 pt line), helper under it.
    private var reasons: some View {
        VStack(alignment: .leading, spacing: 0) {
            // `.group-title`: 15 pt semibold at 32 pt, 12 pt over the card.
            // `L16Page` gives every large page its title gap now (pictures 27), so the label adds only the rest.
            Text(CheinCopy(zh: "选择原因", en: "Choose a reason").text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side * 2)
                .padding(.top, CheinRadius.xs / 2)
                .padding(.bottom, CheinRadius.s)
                .accessibilityAddTraits(.isHeader)
                .accessibilityHint(Text(lead.text(lang)))
            L16Arrive(index: 0) {
                L16ListCard {
                    ForEach(choices.indices, id: \.self) { i in
                        if i > 0 { L16Hairline() }
                        reasonRow(choices[i])
                    }
                }
            }
            .accessibilityElement(children: .contain)
            Text(CheinCopy(zh: "恶意举报会影响你的账号信誉", en: "Malicious reports affect your account reputation").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side * 2)
                .padding(.top, CheinSpace.side)
        }
    }

    private func reasonRow(_ item: (CheinCopy, CheinCopy, CheinCopy?)) -> some View {
        let on = reason == item.0.zh
        return Button {
            picks += 1
            withAnimation(CheinMotion.glass) { reason = item.0.zh }
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    Text(item.0.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if !item.1.zh.isEmpty {
                        Text(item.1.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "checkmark")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.accent)
                    .opacity(on ? 1 : 0)
                    .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, L16Metric.rowInset)
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: CheinSpace.rowHeight - CheinRadius.xs / 2)
            .contentShape(Rectangle())
        }
        // `.member-opt:active` is a background highlight, not a scale; every radio tap speaks `selection`.
        .buttonStyle(L16RepOptPress())
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }

    private var form: some View {
        let current = chosen ?? choices[2]
        let shown = formHint
        return VStack(alignment: .leading, spacing: 0) {
            reasonCell(current.0)
            // `.group-foot` under the cell: the reason's own note.
            if let note = current.2 {
                Text(note.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side * 2)
                    .padding(.top, CheinRadius.xs)
            }
            Color.clear.frame(height: CheinSpace.titleToContent + CheinRadius.s)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L16RepTextArea(
                    label: CheinCopy(zh: "具体说明", en: "Details"),
                    placeholder: CheinCopy(zh: "写一下具体发生了什么，便于平台核实", en: "Describe what happened so we can verify").text(lang),
                    text: $detail,
                    limit: CheinSafety.reportNoteLimit,
                    minHeight: CheinSpace.fieldHeight + CheinSpace.titleToContent,
                    fill: CheinColor.surface,
                    radius: CheinRadius.card,
                    required: liveTarget == nil,
                    cuts: false
                )
                .onChange(of: detail) { _, _ in
                    if fieldError { withAnimation(CheinMotion.glass) { fieldError = false } }
                }
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                    Text(shown.0)
                        .foregroundStyle(shown.1 ? CheinColor.destructive : CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: "\(detail.utf16.count)/\(CheinSafety.reportNoteLimit)")
                        .foregroundStyle(shown.1 ? CheinColor.destructive : CheinColor.textTertiary)
                        .monospacedDigit()
                }
                .font(.chein(.caption))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinRadius.xs * 3 / 4)
                .accessibilityElement(children: .combine)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                // QA-256: the live report write takes no attachments, so a live report shows no pretend screenshot tiles.
                if liveTarget == nil {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 3), spacing: CheinRadius.xs) {
                        ForEach(Array(shots.enumerated()), id: \.element) { pos, shot in
                            L16RepShotTile(number: pos + 1) { removeShot(shot) }
                                // `member-in`: rise 8 pt from 0.98 while fading in.
                                .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)).combined(with: .scale(scale: 0.98)))
                        }
                        addTile
                    }
                }
                Text(CheinCopy(zh: "被举报方看不到你的身份。", en: "The reported party can’t see your identity.").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    /// `ui.cell` 举报原因: the chosen reason trailing, a tap goes back to the reasons.
    private func reasonCell(_ reason: CheinCopy) -> some View {
        L16ListCard {
            Button {
                picks += 1
                go("normal")
            } label: {
                HStack(spacing: CheinRadius.s) {
                    // At the accessibility sizes title and value stack, so neither is squeezed.
                    (typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))
                        : AnyLayout(HStackLayout(spacing: CheinRadius.s))) {
                        Text(CheinCopy(zh: "举报原因", en: "Reason").text(lang))
                            .font(.chein(.body, weight: .medium))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(reason.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, L16Metric.rowInset)
                .padding(.vertical, CheinRadius.s)
                .frame(minHeight: CheinSpace.rowHeight + CheinRadius.s)
                .contentShape(Rectangle())
            }
            .buttonStyle(L16RepRowPress())
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text(CheinCopy(zh: "选择原因", en: "Choose a reason").text(lang)))
        }
    }

    private var addTile: some View {
        L16HitButton(haptic: .light) {
            if shots.count >= 3 {
                bus.say(CheinCopy(zh: "最多 3 张截图", en: "Up to 3 screenshots"), lang: lang)
            } else {
                withAnimation(reduceMotion ? nil : CheinMotion.pop) {
                    shots.append(nextShot)
                    nextShot += 1
                }
            }
        } label: {
            VStack(spacing: CheinRadius.xs / 2) {
                Image(systemName: "camera")
                    .font(.chein(.title3))
                    .accessibilityHidden(true)
                Text(CheinCopy(zh: "添加截图", en: "Add screenshot").text(lang))
                    .font(.chein(.caption))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(CheinColor.textSecondary)
            .padding(CheinRadius.xs / 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.s))
            .overlay {
                CheinRadius.continuous(CheinRadius.s)
                    .stroke(CheinColor.textPrimary.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [CheinRadius.xs / 2, CheinRadius.xs / 2]))
            }
            .contentShape(Rectangle())
        }
        .accessibilityHint(Text(CheinCopy(zh: "最多 3 张", en: "Up to 3").text(lang)))
    }

    private func removeShot(_ shot: Int) {
        guard let index = shots.firstIndex(of: shot) else { return }
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            _ = shots.remove(at: index)
        }
        removed += 1
        undoNonce += 1
        let nonce = undoNonce
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            undo = L16RepShotUndo(shot: shot, index: index, nonce: nonce)
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(CheinUndo.window * 1_000_000_000))
            if undo?.nonce == nonce {
                withAnimation(reduceMotion ? nil : CheinMotion.pop) { undo = nil }
            }
        }
    }

    private func restore(_ item: L16RepShotUndo) {
        restored += 1
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            if !shots.contains(item.shot) && shots.count < 3 {
                shots.insert(item.shot, at: min(item.index, shots.count))
            }
            undo = nil
        }
    }

    private var formHint: (String, Bool) {
        if noteTooLong {
            let limit = CheinSafety.reportNoteLimit
            return (CheinCopy(zh: "说明最多 \(limit) 字", en: "Up to \(limit) characters").text(lang), true)
        }
        if fieldError {
            return (CheinCopy(zh: "请至少写 5 个字说明", en: "Write at least 5 characters").text(lang), true)
        }
        if liveTarget != nil {
            return (CheinCopy(zh: "选填 · 描述清晰会更快处理", en: "Optional · A clear description gets handled faster").text(lang), false)
        }
        if formReady {
            return (CheinCopy(zh: "描述清晰会更快处理", en: "A clear description gets handled faster").text(lang), false)
        }
        return (CheinCopy(zh: "至少 5 个字", en: "At least 5 characters").text(lang), false)
    }

    @ViewBuilder
    private var bar: some View {
        Group {
            if phase == "form" {
                L16RepPill(CheinCopy(zh: "提交举报", en: "Submit report").text(lang), dim: !formReady) {
                    if formReady {
                        fieldError = false
                        go("submitting")
                    } else {
                        warn += 1
                        withAnimation(CheinMotion.glass) { fieldError = true }
                    }
                }
            } else {
                L16RepPill(CheinCopy(zh: "下一步", en: "Next").text(lang), enabled: !reason.isEmpty) { go("form") }
                    .accessibilityHint(reason.isEmpty ? Text(CheinCopy(zh: "请选择原因", en: "Choose a reason").text(lang)) : Text(""))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side + CheinRadius.xs / 4)
        .padding(.bottom, CheinSpace.sectionTop)
        .cheinBottomFade(overlapping: CheinSpace.side + CheinRadius.xs / 4, overlaysContent: true)
    }
}

// MARK: - report-list (report-mine)

/// `12/02` from a `2026-12-02 21:14` timestamp (the list shows the day; the detail shows the full time).
enum L16ReportDate {
    static func short(_ stamp: String) -> String {
        let parts = stamp.split(separator: " ").first.map { $0.split(separator: "-") } ?? []
        guard parts.count == 3 else { return stamp }
        return "\(parts[1])/\(parts[2])"
    }

    /// `report-list`: the date of a `yyyy-MM-dd …` stamp (as `MemberReportProgressTime.display` writes it), short:
    /// 12月12日 前出结论 / Due Dec 12. A stamp that cannot be read gives nil, so the part is left away.
    static func due(_ stamp: String) -> CheinCopy? {
        guard let (month, date) = parts(stamp) else { return nil }
        return CheinCopy(zh: "\(month)月\(date)日 前出结论", en: "Due \(names[month - 1]) \(date)")
    }

    private static let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    /// Month and day of a `yyyy-MM-dd …` stamp; nil when it cannot be read.
    private static func parts(_ stamp: String) -> (month: Int, date: Int)? {
        let day = stamp.split(whereSeparator: { $0 == " " || $0 == "T" }).first.map(String.init) ?? ""
        let words = day.split(separator: "-").map(String.init)
        guard words.count == 3, words[0].count == 4, words.allSatisfy({ !$0.isEmpty && $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) }),
              let month = Int(words[1]), let date = Int(words[2]), (1...12).contains(month), (1...31).contains(date) else { return nil }
        return (month: month, date: date)
    }

    /// 12月12日 / Dec 12.
    static func day(_ stamp: String) -> CheinCopy? {
        guard let (month, date) = parts(stamp) else { return nil }
        return CheinCopy(zh: "\(month)月\(date)日", en: "\(names[month - 1]) \(date)")
    }

    /// The clock of a `yyyy-MM-dd HH:mm…` stamp, 20:14 in both languages as on every page; nil without one.
    private static func clock(_ stamp: String) -> CheinCopy? {
        let words = stamp.split(whereSeparator: { $0 == " " || $0 == "T" }).map(String.init)
        guard words.count == 2 else { return nil }
        let parts = words[1].split(separator: ":").map(String.init)
        guard parts.count >= 2, let hour = Int(parts[0]), let minute = Int(parts[1].prefix(2)),
              (0...23).contains(hour), (0...59).contains(minute) else { return nil }
        let two = minute < 10 ? "0\(minute)" : "\(minute)"
        let shown = hour < 10 ? "0\(hour)" : "\(hour)"
        return CheinCopy(zh: "\(shown):\(two)", en: "\(shown):\(two)")
    }

    /// 12月9日 20:14 / Dec 9, 20:14; nil when the stamp cannot be read.
    static func moment(_ stamp: String) -> CheinCopy? {
        guard let day = Self.day(stamp) else { return nil }
        guard let clock = Self.clock(stamp) else { return day }
        return CheinCopy(zh: "\(day.zh) \(clock.zh)", en: "\(day.en), \(clock.en)")
    }

    /// The stamp as the report pages write it: unchanged in Chinese, Dec 2, 2026, 9:14 PM in English.
    static func full(_ stamp: String) -> CheinCopy {
        guard let day = Self.day(stamp) else { return CheinCopy(zh: stamp, en: stamp) }
        let date = "\(day.en), \(stamp.prefix(4))"
        return CheinCopy(zh: stamp, en: clock(stamp).map { "\(date), \($0.en)" } ?? date)
    }
}

struct ReportListPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var tab = 0
    @State private var more = false
    @State private var loadingMore = false
    /// Live reports (L16GrowthData); nil keeps the prototype sample. Shown 20 at a time, as the app list.
    @State private var liveReports: [L16Report]?
    @State private var liveShown = 20
    /// Why the read failed: the server's reason, else the page's own line.
    @State private var failure = L16Network.detail
    @State private var liveTick = 0

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    /// `refreshing`: pull to refresh, which keeps the shown content while reading and after a failed read.
    private func loadLive(refreshing: Bool = false) async {
        guard state == "normal", let data = L16Live.data else { return }
        guard data.isSignedIn else { phase = "signed-out"; return }
        if !refreshing { phase = "loading" }
        let result = await data.reports()
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let value):
            liveReports = value.map(L16LiveMap.report)
            liveShown = 20
            more = value.count <= 20
            phase = value.isEmpty ? "empty" : "normal"
        case .empty:
            liveReports = []
            phase = "empty"
        case .failed(let message):
            if refreshing, L16Network.keepsPage(message) {
                bus.say(L16Network.refreshFailed, lang: lang)
                return
            }
            failure = L16LiveMap.readFailure(message, own: L16Network.detail)
            phase = message == "signed-out" || message == "not-open" ? message : "error"
        case .loading:
            break
        }
    }

    var body: some View {
        L16Page(title: CheinCopy(zh: "我的举报", en: "My reports")) {
            Group {
                switch phase {
                case "signed-out":
                    L16RepStateBox(symbol: "person", title: CheinCopy(zh: "登录后查看", en: "Sign in to view"), detail: CheinCopy(zh: "登录后查看举报进度", en: "Sign in to view report progress"), actionTitle: CheinCopy(zh: "登录", en: "Sign in")) {
                        bus.push(CheinLink.to("login"), lang: lang)
                    }
                case "loading":
                    L16RepSkeleton(cards: false)
                case "not-open":
                    CheinUnavailable()
                case "error":
                    L16RepStateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "举报记录加载失败", en: "Couldn't load report history"), detail: failure, actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: true) {
                        if L16Live.data != nil, state == "normal" { liveTick += 1; return }
                        withAnimation(reduceMotion ? nil : CheinMotion.push) { phase = "normal" }
                    }
                case "empty":
                    L16RepStateBox(symbol: "exclamationmark.shield", title: CheinCopy(zh: "还没有举报记录", en: "No reports yet"), detail: CheinCopy(zh: "在帖文、用户或活动的「更多」里可以举报", en: "You can report from “More” on a post, user, or event"))
                case "normal":
                    VStack(alignment: .leading, spacing: CheinRadius.s + CheinRadius.xs / 4) {
                        L16RepTabs(titles: [
                            CheinCopy(zh: "全部", en: "All"),
                            CheinCopy(zh: "处理中", en: "In progress"),
                            CheinCopy(zh: "已有结论", en: "Decided"),
                        ], index: $tab)
                        list
                            .id(tab)
                            .transition(.opacity)
                    }
                default:
                    EmptyView()
                }
            }
            .id(phase)
            .transition(.opacity)
        }
        // Reports come from the server: pull to read them again (what is shown stays while reading).
        .refreshable { await loadLive(refreshing: true) }
        .task(id: liveTick) { await loadLive() }
    }

    private var rows: [L16Report] {
        let all: [L16Report]
        if let liveReports {
            // 加载更多 belongs to 全部 only: the other two tabs look through every report.
            all = tab == 0 ? Array(liveReports.prefix(liveShown)) : liveReports
        } else if L16Live.data != nil {
            all = []
        } else {
            all = L16Library.reports + (more ? L16Library.moreReports : [])
        }
        switch tab {
        case 1: return all.filter { !$0.decided }
        case 2: return all.filter { $0.decided }
        default: return all
        }
    }

    @ViewBuilder
    private var list: some View {
        let shown = rows
        if shown.isEmpty {
            L16RepStateBox(symbol: "tray", title: tab == 2
                ? CheinCopy(zh: "还没有已出结论的举报", en: "No reports with a decision yet")
                : CheinCopy(zh: "没有处理中的举报", en: "No reports in progress"))
        } else {
            VStack(spacing: 0) {
                L16Arrive(index: 0) {
                    L16ListCard {
                        ForEach(Array(shown.enumerated()), id: \.element.id) { index, report in
                            row(report, first: index == 0)
                                .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)))
                        }
                    }
                }
                if tab == 0 && !more {
                    loadMore
                } else {
                    Text(CheinCopy(zh: "已经到底了", en: "You've reached the end").text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, CheinSpace.side)
                }
            }
        }
    }

    /// `.r5-item`: 17 pt title, then `● 已处理 · 12/02 · 预计…` (status as a dot, inline), chevron.
    private func row(_ report: L16Report, first: Bool) -> some View {
        Button {
            bus.push(CheinLink.to("report-detail"), param: report.id, lang: lang)
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    Text(report.heading(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    L16DotStatus(
                        word: report.stage.text(lang),
                        tone: report.tone.color,
                        rest: [L16ReportDate.short(report.created), report.due?.text(lang) ?? ""] // the list's short form; the detail keeps eta
                    )
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, L16Metric.rowInset)
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: L16Metric.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16RepRowPress())
        .overlay(alignment: .top) {
            if !first { L16Hairline() }
        }
        .l16Settle()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private var loadMore: some View {
        L16HitButton {
            guard !loadingMore else { return }
            if let liveReports {
                withAnimation(reduceMotion ? nil : CheinMotion.push) {
                    liveShown += 20
                    more = liveShown >= liveReports.count
                }
                return
            }
            loadingMore = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 800_000_000)
                withAnimation(reduceMotion ? nil : CheinMotion.push) {
                    more = true
                    loadingMore = false
                }
            }
        } label: {
            HStack(spacing: CheinRadius.xs) {
                if loadingMore {
                    L16RepRing(tint: CheinColor.textSecondary, size: CheinRadius.m)
                }
                Text(loadingMore ? CheinCopy(zh: "正在加载…", en: "Loading…").text(lang) : CheinCopy(zh: "加载更多", en: "Load more").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .padding(.vertical, CheinRadius.xs)
            .contentShape(Rectangle())
        }
        .disabled(loadingMore)
    }
}

// MARK: - report-detail

private enum AppealSheet: Identifiable, Equatable {
    case form, confirm, busy, ok, fail, unknown
    var id: String {
        switch self {
        case .form: "form"
        case .confirm: "confirm"
        case .busy: "busy"
        case .ok: "ok"
        case .fail: "fail"
        case .unknown: "unknown"
        }
    }
}

struct ReportDetailPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var bus: L16Bus
    let state: String
    let reportID: String?
    @State private var phase: String
    @State private var covers: [AppealSheet] = []
    @State private var dismissSignal = 0
    /// The one layer a `dismissSignal` bump is meant for, so the layer uncovered next never inherits it.
    @State private var closeTarget: AppealSheet?
    @State private var clearAll = false
    @State private var afterClose: AppealSheet?
    @State private var finishAppeal = false
    @State private var draft = ""
    @State private var hint = ""
    @State private var warn = 0
    /// Live report (L16GrowthData); nil keeps the prototype sample.
    @State private var liveReport: L16Report?
    @State private var liveTimeline: [L16LiveReportEvent] = []
    @State private var liveTick = 0
    /// A live appeal is on its way; and one whose answer never came (only the same one may go out again).
    @State private var sending = false
    @State private var unconfirmed = false
    /// Why a live appeal was refused; without a reason the page's own line.
    private static let notSent = CheinCopy(zh: "申诉没有提交成功，请稍后再试", en: "The appeal wasn't submitted. Try again later")
    @State private var refusal = Self.notSent
    /// Why the read failed: the server's reason, else the page's own line.
    private static let notRead = CheinCopy(zh: "服务暂时不可用", en: "Service temporarily unavailable")
    @State private var failure = Self.notRead

    init(state: String, reportID: String?) {
        self.state = state
        self.reportID = reportID
        // Live (or Release): the frame waits for the report read; the prototype sample is never drawn first.
        _phase = State(initialValue: Self.readsLive ? "loading" : state)
    }

    /// The page shows only the read report: a live provider is registered, or samples are not allowed.
    private static var readsLive: Bool { L16Live.data != nil || !CheinData.samplesAllowed }

    private var report: L16Report {
        if let liveReport { return liveReport }
        if phase == "investigating" { return L16Library.reports[1] }
        return L16Library.report(id: reportID)
    }

    /// The state of a read report: a decision under appeal has its own words (trust.js `appealing`).
    static func phase(for report: L16LiveReport) -> String { report.stageKey == "APPEALED" ? "appealing" : "normal" }

    /// `refreshing`: pull to refresh, which keeps the shown content while reading and after a failed read. `quiet`: the
    /// read after an appeal, whose own answer is on the screen.
    private func loadLive(refreshing: Bool = false, quiet: Bool = false) async {
        guard Self.readsLive else { return }
        guard let data = L16Live.data else { phase = "error"; return }
        guard let reportID, !reportID.isEmpty else { phase = "missing-param"; return }
        guard data.isSignedIn else { phase = "no-permission"; return }
        if !refreshing { phase = "loading" }
        let result = await data.report(id: reportID)
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let value):
            liveReport = L16LiveMap.report(value)
            liveTimeline = value.timeline
            unconfirmed = value.appealUnconfirmed
            phase = Self.phase(for: value)
        case .empty:
            phase = "missing-param"
        case .failed(let message):
            if refreshing, L16Network.keepsPage(message) {
                if !quiet { bus.say(L16Network.refreshFailed, lang: lang) }
                return
            }
            failure = L16LiveMap.readFailure(message, own: Self.notRead)
            phase = message == "not-open" ? message : (message == "no-permission" || message == "signed-out" ? "no-permission" : "error")
        case .loading:
            break
        }
    }

    private var appealing: Bool { phase == "appealing" }
    private var missing: String { CheinCopy(zh: "请写下申诉理由", en: "Write your reason for the appeal").text(lang) }
    private var draftReady: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    /// report-common/view.js `APPEAL_MAX`, the server's own limit.
    private static let appealMax = 1000

    var body: some View {
        L16Page(title: CheinCopy(zh: "举报进度", en: "Report progress")) {
            Group {
                switch phase {
                case "loading":
                    L16RepSkeleton(cards: true)
                case "missing-param":
                    L16RepStateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
                case "no-permission":
                    L16RepStateBox(symbol: "lock", title: CheinCopy(zh: "暂时不能查看这条举报", en: "Can't view this report right now"), detail: CheinCopy(zh: "仅举报人可查看", en: "Visible only to the reporter"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
                case "not-open":
                    CheinUnavailable()
                case "error":
                    L16RepStateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "举报进度加载失败", en: "Couldn't load report progress"), detail: failure, actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: true) {
                        if Self.readsLive { liveTick += 1; return }
                        withAnimation(reduceMotion ? nil : CheinMotion.push) { phase = "normal" }
                    }
                case "normal", "appealing", "investigating", "no-timeline", "appeal-fail", "appeal-unknown":
                    detail
                default:
                    EmptyView()
                }
            }
            .id(phase == "appealing" ? "normal" : phase)
            .transition(.opacity)
        }
        // The status changes on the server while the player is away: pull to read it again.
        .refreshable { if phase == "normal" || phase == "appealing" { await loadLive(refreshing: true) } }
        .onAppear(perform: openEntrySheet)
        .l16SwipeBack(enabled: covers.isEmpty)
        .task(id: liveTick) { await loadLive() }
        .cheinHaptic(.warning, trigger: warn)
        .overlay {
            L16MotionStack(
                items: covers,
                full: { $0 == .form },
                signal: { $0 == closeTarget ? dismissSignal : 0 },
                dirty: { $0 == .form && !draft.isEmpty && covers.last == .form },
                onDismiss: { closedCover() }
            ) { item in
                appealCover(item)
            }
        }
    }

    @ViewBuilder
    private func appealCover(_ item: AppealSheet) -> some View {
        switch item {
        case .form:
            L16RepSheet(title: CheinCopy(zh: "提交申诉", en: "Submit appeal"), close: closeTop) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L16RepTextArea(
                        placeholder: CheinCopy(zh: "说明你对处理结论的异议和相关事实", en: "Explain your objection to the decision and the relevant facts").text(lang),
                        text: $draft,
                        limit: Self.appealMax,
                        minHeight: CheinSpace.rowHeight * 2 + CheinSpace.titleToContent + CheinRadius.xs / 4,
                        fill: CheinColor.textPrimary.opacity(0.07),
                        radius: CheinRadius.m
                    )
                    .onChange(of: draft) { _, _ in
                        if !hint.isEmpty && draftReady { withAnimation(CheinMotion.glass) { hint = "" } }
                    }
                    Text("\(draft.count)/\(Self.appealMax)")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .monospacedDigit()
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    if !hint.isEmpty {
                        Text(hint)
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.destructive)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinRadius.xs / 2)
                            .transition(.opacity)
                    }
                }
                L16RepPill(CheinCopy(zh: "下一步", en: "Next").text(lang), dim: !draftReady, action: nextAppeal)
                    .padding(.top, CheinRadius.xs / 2)
            }
        case .confirm:
            L16RepSheet(title: CheinCopy(zh: "确认提交申诉", en: "Confirm appeal submission"), close: closeTop, ok: submitAppeal, fits: true) {
                Text(CheinCopy(zh: "提交后不能修改", en: "Can't be changed after sending").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .top, spacing: 0) {
                    Rectangle()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinRadius.xs * 3 / 8)
                    Text(draft)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.vertical, CheinRadius.xs)
                }
                .fixedSize(horizontal: false, vertical: true)
                .background(CheinColor.textPrimary.opacity(0.04))
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 0, bottomTrailingRadius: CheinRadius.s, topTrailingRadius: CheinRadius.s, style: .continuous))
                L16RepPill(CheinCopy(zh: "确认提交", en: "Confirm submission").text(lang), action: submitAppeal)
                L16Link(title: CheinCopy(zh: "修改说明", en: "Edit note").text(lang), centered: true) {
                    if covers.last != .form { covers.append(.form) }
                }
            }
        case .busy:
            L16RepSheet(title: CheinCopy(zh: "提交申诉", en: "Submit appeal"), close: closeTop, fits: true) {
                L16RepResult(kind: .wait, title: CheinCopy(zh: "正在提交申诉…", en: "Submitting appeal…")) {
                    L16RepPill(CheinCopy(zh: "提交中", en: "Submitting").text(lang), enabled: false) {}
                }
            }
        case .ok:
            L16RepSheet(title: CheinCopy(zh: "申诉已受理", en: "Appeal accepted"), close: closeTop, ok: acknowledgeAppeal, okHaptic: .light, fits: true) {
                L16RepResult(kind: .ok, title: CheinCopy(zh: "申诉已受理", en: "Appeal accepted"), detail: Self.accepted(live: Self.readsLive)) {
                    L16RepPill(CheinCopy(zh: "知道了", en: "Got it").text(lang), haptic: .light, action: acknowledgeAppeal)
                }
            }
        case .fail:
            L16RepSheet(title: CheinCopy(zh: "申诉没有提交成功", en: "The appeal wasn't submitted"), close: closeTop, fits: true) {
                Text(refusal.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                L16RepPill(CheinCopy(zh: "知道了", en: "Got it").text(lang), haptic: .light, action: closeTop)
            }
        case .unknown:
            L16RepSheet(title: CheinCopy(zh: "还没确认申诉是否提交", en: "Not sure the appeal went through"), close: closeTop, fits: true) {
                Text(CheinCopy(zh: "再试一次不会重复提交", en: "Retrying will not submit twice").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                L16StackRow(spacing: CheinRadius.s) {
                    L16RepPill(CheinCopy(zh: "稍后再看", en: "Later").text(lang), kind: .secondary, haptic: .selection, action: closeTop)
                    L16RepPill(CheinCopy(zh: "再试一次", en: "Try again").text(lang), action: retryAppeal)
                }
            }
        }
    }

    private func openEntrySheet() {
        guard covers.isEmpty, !Self.readsLive else { return }
        if state == "appeal-fail" {
            covers = [.fail]
        } else if state == "appeal-unknown" {
            covers = [.unknown]
        }
    }

    private func closedCover() {
        // Live: closing 正在提交申诉 stops nothing and says nothing; `sendLive` shows the answer when it comes.
        if Self.readsLive, covers.last == .busy {
            finishAppeal = false
            clearAll = false
            afterClose = nil
            covers = []
            return
        }
        // Once the appeal has been sent (busy / accepted layer), any way out of the stack lands on 申诉中:
        // the prototype would otherwise uncover a spinner that never resolves.
        let sent = covers.contains(.busy) || covers.contains(.ok)
        if finishAppeal || (sent && !clearAll) {
            finishAppeal = false
            clearAll = true
            afterClose = nil
            withAnimation(reduceMotion ? nil : CheinMotion.push) { phase = "appealing" }
        }
        if clearAll {
            clearAll = false
            let next = afterClose
            afterClose = nil
            covers = next.map { [$0] } ?? []
        } else if !covers.isEmpty {
            covers.removeLast()
        }
    }

    /// ✕ / scrim / drag close only the top layer (proto `data-close`), with the sheet's own dismiss motion.
    private func closeTop() {
        closeTarget = covers.last
        dismissSignal += 1
    }

    /// The answer of an accepted appeal. The server sends no case number, so only the sample names one.
    static func accepted(live: Bool) -> CheinCopy {
        live ? CheinCopy(zh: "平台会重新调查", en: "The platform will investigate again")
            : CheinCopy(zh: "受理编号 AP-0931", en: "Case AP-0931")
    }

    /// One appeal at a time. The provider keeps its key, so 再试一次 after an unknown answer repeats the same appeal.
    private func sendLive(_ data: any L16GrowthData, id: String) {
        guard !sending else { return }
        sending = true
        Task { @MainActor in
            let result = await data.appealReport(id: id, reason: draft)
            sending = false
            switch result {
            case .done:
                unconfirmed = false
                draft = ""
                if covers.last == .busy {
                    covers.append(.ok)
                } else {
                    withAnimation(reduceMotion ? nil : CheinMotion.push) { phase = "appealing" }
                }
            case .pending:
                unconfirmed = true
                covers = [.unknown]
            case .rejected(let message):
                unconfirmed = false
                refusal = L16LiveMap.message(message, fallback: Self.notSent)
                covers = [.fail]
            case .signedOut:
                refusal = CheinCopy(zh: "请先登录", en: "Sign in first")
                covers = [.fail]
            case .unavailable:
                refusal = Self.notSent
                covers = [.fail]
            }
            // What the server holds now: the stage 申诉中, or a decision that still stands.
            await loadLive(refreshing: true, quiet: true)
            // The server accepted it: a read that still names the old stage does not offer the appeal again.
            if case .done = result, phase == "normal" { phase = "appealing" }
            // The answer was lost, but the server has the appeal: say so instead of offering it again.
            if case .pending = result, phase == "appealing", covers.last == .unknown {
                draft = ""
                covers = [.ok]
            }
        }
    }

    private func submitAppeal() {
        guard covers.last == .confirm, !sending else { return }
        if Self.readsLive {
            guard let data = L16Live.data, let reportID else { return }
            covers.append(.busy)
            sendLive(data, id: reportID)
            return
        }
        covers.append(.busy)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            guard covers.last == .busy else { return }
            if state == "appeal-fail" {
                covers = [.fail]
            } else if state == "appeal-unknown" {
                covers = [.unknown]
            } else {
                covers.append(.ok)
            }
        }
    }

    private func retryAppeal() {
        if Self.readsLive {
            guard !sending, phase != "appealing", let data = L16Live.data, let reportID else { return }
            covers = [.busy]
            sendLive(data, id: reportID)
            return
        }
        covers = [.busy]
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            guard covers.last == .busy else { return }
            covers.append(.ok)
        }
    }

    private func acknowledgeAppeal() {
        finishAppeal = true
        clearAll = true
        closeTop()
    }

    private func groupTitle(_ copy: CheinCopy) -> some View {
        Text(copy.text(lang))
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side * 2 + CheinRadius.xs / 2)
            .padding(.top, CheinSpace.sectionTop - CheinRadius.s)
            .accessibilityAddTraits(.isHeader)
    }

    /// `.r5-quote`: the reporter's own words as a raised bubble (18 pt corners, 6 pt at the bottom leading one).
    private func quote(_ words: String, by stamp: String) -> some View {
        let round: CGFloat = CheinRadius.codeBox
        return VStack(alignment: .leading, spacing: CheinRadius.xs * 3 / 4) {
            Text(words)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if !stamp.isEmpty {
                Text(stamp)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.bannerInset)
        .background(CheinColor.raised, in: UnevenRoundedRectangle(topLeadingRadius: round, bottomLeadingRadius: CheinRadius.xs * 3 / 4, bottomTrailingRadius: round, topTrailingRadius: round, style: .continuous))
        .padding(.horizontal, CheinSpace.side)
    }

    /// The line under the head: what the platform does now, and until when it decides.
    static func statusLine(_ report: L16Report, appealing: Bool) -> CheinCopy {
        if appealing { return CheinCopy(zh: "申诉已受理，平台会重新调查", en: "Appeal accepted; the platform will investigate again") }
        guard let eta = report.eta else { return report.hint }
        return CheinCopy(zh: "\(report.hint.zh) · \(eta.zh)", en: "\(report.hint.en) · \(eta.en)")
    }

    /// `.r5-card` (20 pt radius, 18 pt inset).
    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, L16Metric.rowInset)
        .padding(.vertical, CheinSpace.side + CheinRadius.xs / 4)
        .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: L16Metric.listRadius, style: .continuous))
        .padding(.horizontal, CheinSpace.side)
    }

    private var detail: some View {
        let stage = appealing ? CheinCopy(zh: "申诉中", en: "Appeal in progress") : report.stage
        let tone: L16Tone = appealing ? .warning : report.tone
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            L16Arrive(index: 0) {
                card {
                    // At the accessibility sizes the stage stands under the head.
                    (typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))
                        : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CheinRadius.s))) {
                        Text(report.heading(lang))
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityAddTraits(.isHeader)
                        L16DotStatus(word: stage.text(lang), tone: tone.color)
                            .id(stage.zh)
                            .transition(.opacity)
                    }
                    Text(Self.statusLine(report, appealing: appealing).text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            // `.group-foot` under the card: the privacy line, quiet.
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs * 3 / 4) {
                Image(systemName: "lock.fill")
                    .accessibilityHidden(true)
                Text(CheinCopy(zh: "被举报方看不到你的身份", en: "They can't see who reported").text(lang))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textTertiary)
            .padding(.horizontal, CheinSpace.side * 2)
            if let decision = report.decision {
                groupTitle(CheinCopy(zh: "处理结论", en: "Outcome"))
                L16Arrive(index: 1) {
                    card {
                        Text(decision.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if let desc = report.desc, !desc.zh.isEmpty {
                groupTitle(CheinCopy(zh: "你的说明", en: "Your note"))
                L16Arrive(index: 2) {
                    quote(desc.text(lang), by: L16ReportDate.full(report.created).text(lang))
                }
            }
            groupTitle(CheinCopy(zh: "处理进度", en: "Progress"))
            L16Arrive(index: 3) {
                card {
                    if phase == "no-timeline" {
                        Text(CheinCopy(zh: "暂时还没有进度记录", en: "No progress yet").text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        L16RepTimeline(nodes: nodes, running: !report.decided && !appealing)
                    }
                }
            }
            if report.appealable && !appealing {
                L16RepPill(CheinCopy(zh: "提交申诉", en: "Submit appeal").text(lang), kind: .secondary, haptic: .light) {
                    hint = ""
                    // One is on its way, or waits for its answer: never the form for a second one.
                    covers = [sending ? .busy : (unconfirmed ? .unknown : .form)]
                }
                .transition(.opacity)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs)
            }
            L16ListCard {
                Button {
                    bus.push(CheinLink.to("report-list"), lang: lang)
                } label: {
                    HStack(spacing: CheinRadius.s) {
                        Text(CheinCopy(zh: "我的全部举报", en: "All my reports").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.right")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, L16Metric.rowInset)
                    .padding(.vertical, CheinRadius.s)
                    .frame(minHeight: L16Metric.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L16RepRowPress())
            }
            .padding(.top, CheinSpace.side)
        }
        .animation(reduceMotion ? nil : CheinMotion.pop, value: appealing)
    }

    /// report-common/view.js `timelineNodes`: every event of the server with its note; one without a new stage is 进度更新.
    static func liveNodes(_ timeline: [L16LiveReportEvent], created: String, lang: CheinLang) -> [L16RepNode] {
        let first = timeline.first { $0.stageKey == "SUBMITTED" }
        var nodes = [L16RepNode(title: CheinCopy(zh: "举报已提交", en: "Report submitted").text(lang), time: L16ReportDate.full(created).text(lang), note: first?.note ?? "")]
        for event in timeline where event.stageKey != "SUBMITTED" {
            let title: CheinCopy
            switch event.stageKey {
            case nil: title = CheinCopy(zh: "进度更新", en: "Progress update")
            case "APPEALED": title = CheinCopy(zh: "已提交申诉", en: "Appeal submitted")
            case let key?: title = entered(L16LiveMap.stage(key).0)
            }
            nodes.append(L16RepNode(title: title.text(lang), time: event.time.map { L16ReportDate.full($0).text(lang) } ?? "", note: event.note ?? ""))
        }
        return nodes
    }

    static func entered(_ stage: CheinCopy) -> CheinCopy {
        CheinCopy(zh: "进入「\(stage.zh)」", en: "Moved to “\(stage.en)”")
    }

    private var nodes: [L16RepNode] {
        if liveReport != nil { return Self.liveNodes(liveTimeline, created: report.created, lang: lang) }
        var list: [(CheinCopy, String)] = [(CheinCopy(zh: "举报已提交", en: "Report submitted"), report.created)]
        if report.stage.zh == "已受理" || report.stage.zh == "调查中" || report.decided {
            list.append((Self.entered(CheinCopy(zh: "已受理", en: "Accepted")), acceptedStamp(report.created)))
        }
        if report.stage.zh == "调查中" || report.decided {
            list.append((Self.entered(CheinCopy(zh: "调查中", en: "Under investigation")), "2026-12-09 10:00"))
        }
        if report.decided {
            list.append((Self.entered(report.stage), "2026-12-05 18:20"))
        }
        if appealing {
            list.append((CheinCopy(zh: "已提交申诉", en: "Appeal submitted"), CheinCopy(zh: "刚刚", en: "Just now").text(lang)))
        }
        return list.map { L16RepNode(title: $0.0.text(lang), time: L16ReportDate.full($0.1).text(lang)) }
    }

    private func acceptedStamp(_ created: String) -> String {
        guard let range = created.range(of: #"\d{2}:\d{2}$"#, options: .regularExpression) else { return created }
        return created.replacingCharacters(in: range, with: "22:30")
    }

    private func nextAppeal() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            warn += 1
            withAnimation(CheinMotion.glass) { hint = missing }
            return
        }
        hint = ""
        draft = text
        afterClose = .confirm
        clearAll = true
        closeTop()
    }
}
