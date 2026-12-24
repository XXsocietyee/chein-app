import SwiftUI
import CheinDesign
import CheinRoute

enum L05Feel {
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

struct L05Bridge {
    var open: (String) -> Void
    var back: () -> Void
    var swap: (String) -> Void
    var cityID: String
    var badgeIndex: Int
    var chooseCity: (String) -> Void
    var chooseBadge: (Int) -> Void
    var notice: (CheinCopy) -> Void
    var isRoot: Bool
    /// A frame this lane pushed onto the navigation stack: the system back pops it, so the lane's own back is not drawn.
    var pushed = false
    var canGoBack: Bool { !isRoot || CheinRoute.hasExit }

    /// QA-416: the bar already shows the system back when this lane pushed the frame (`pushed`) or another lane pushed
    /// the lane (`cheinPushedPage`, set by a hosted lane root); the lane's own back is then not drawn.
    static func hasSystemBack(pushed: Bool, cheinPushedPage: Bool) -> Bool { pushed || cheinPushedPage }

    /// The lane's own back in the bar: only where it can go back and no system back shows beside it.
    static func drawsOwnBack(canGoBack: Bool, systemBack: Bool) -> Bool { canGoBack && !systemBack }

    static let inactive = L05Bridge(
        open: { _ in },
        back: {},
        swap: { _ in },
        cityID: "sh",
        badgeIndex: 0,
        chooseCity: { _ in },
        chooseBadge: { _ in },
        notice: { _ in },
        isRoot: true
    )
}

private struct L05BridgeKey: EnvironmentKey {
    static let defaultValue = L05Bridge.inactive
}

extension EnvironmentValues {
    var l05: L05Bridge {
        get { self[L05BridgeKey.self] }
        set { self[L05BridgeKey.self] = newValue }
    }
}

struct L05PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L05HitButton<Label: View>: View {
    var haptic: CheinHaptic = .selection
    var action: () -> Void
    @ViewBuilder var label: () -> Label
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }, label: label)
        .buttonStyle(L05PressStyle())
        .cheinHaptic(haptic, trigger: taps)
    }
}

struct L05Text: View {
    let copy: CheinCopy
    var style: CheinTextStyle = .body
    var weight: Font.Weight? = nil
    var color: Color = CheinColor.textPrimary
    var align: TextAlignment = .leading
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .multilineTextAlignment(align)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct L05Back: View {
    /// Kept for the callers; the back draws the same over a picture (the bar glass is its one disc).
    var overImage: Bool = false
    var action: () -> Void
    @Environment(\.l05) private var l05
    @Environment(\.cheinPushedPage) private var cheinPushedPage

    var body: some View {
        // Pictures 27 (journey-report): the bar's own glass is the button's only disc, also over the map; a material
        // circle behind it drew a second ring. Where the system back shows, nothing is drawn here.
        if !L05Bridge.hasSystemBack(pushed: l05.pushed, cheinPushedPage: cheinPushedPage) {
            CheinBackButton(action: action)
        }
    }
}

/// A trailing system-bar button (`nav.right` in the prototype: 分享, 邀请同行 +).
struct L05BarAction {
    let symbol: String
    let label: CheinCopy
    let action: () -> Void
}

struct L05Screen<Content: View>: View {
    var title: CheinCopy
    var showsLargeTitle: Bool = true
    var overImage: Bool = false
    var hidesNav: Bool = false
    var trailing: L05BarAction? = nil
    @ViewBuilder var content: () -> Content
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPushedPage) private var cheinPushedPage

    private var showsTitle: Bool { !hidesNav && (showsLargeTitle || !overImage) }
    /// No toolbar item at all where the system back shows: an empty item can still draw a glass plate.
    private var drawsBack: Bool {
        !hidesNav && L05Bridge.drawsOwnBack(
            canGoBack: l05.canGoBack,
            systemBack: L05Bridge.hasSystemBack(pushed: l05.pushed, cheinPushedPage: cheinPushedPage)
        )
    }

    var body: some View {
        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(CheinAmbientGround().ignoresSafeArea())
            .navigationTitle(showsTitle ? title.text(lang) : "")
            .l05TitleMode(large: showsLargeTitle)
            .toolbar {
                if drawsBack {
                    ToolbarItem(placement: .l05Lead) {
                        L05Back(overImage: overImage) { l05.back() }
                    }
                }
                if !hidesNav, let trailing {
                    ToolbarItem(placement: .primaryAction) {
                        L05HitButton(haptic: .light, action: trailing.action) {
                            Image(systemName: trailing.symbol)
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel(Text(trailing.label.text(lang)))
                    }
                }
            }
    }
}

extension View {
    /// Pictures 27: about 26 pt from the large title to the first block, as round 1 gave the L16 pages. The system bar
    /// ends about 10 pt above the scroll content; the page's scroll views get the other 16 pt as a top content margin.
    /// Put it right after `L05Screen { … }` and before the page's overlays, so sheets keep their own margins.
    func l05TitleGap() -> some View {
        contentMargins(.top, CheinSpace.cardGap, for: .scrollContent)
    }

    func l05TitleMode(large: Bool) -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(large ? .large : .inline)
        #else
        self
        #endif
    }
}

extension ToolbarItemPlacement {
    static var l05Lead: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .navigation
        #endif
    }
}

struct L05Section: View {
    let title: CheinCopy

    var body: some View {
        L05Text(copy: title, style: .title3, weight: .bold)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.xs)
    }
}

struct L05Group<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.cardGap)
    }
}

struct L05Cell: View {
    let title: CheinCopy
    var subtitle: CheinCopy? = nil
    var value: CheinCopy? = nil
    var strong: Bool = false
    var chevron: Bool = false
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At the accessibility sizes the value goes under the title instead of squeezing beside it.
        let stacked = typeSize.isAccessibilitySize
        let pair = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(alignment: .center, spacing: CheinRadius.s))
        let row = HStack(alignment: .center, spacing: CheinRadius.s) {
            pair {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L05Text(copy: title, style: .body, weight: .medium)
                    if let subtitle {
                        L05Text(copy: subtitle, style: .subhead, color: CheinColor.textTertiary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let value {
                    L05Text(
                        copy: value,
                        style: .subhead,
                        weight: strong ? .semibold : .regular,
                        color: strong ? CheinColor.textPrimary : CheinColor.textTertiary,
                        align: stacked ? .leading : .trailing
                    )
                    .frame(maxWidth: .infinity, alignment: stacked ? .leading : .trailing)
                }
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .contentShape(Rectangle())

        if let action {
            L05HitButton(action: action) { row }
        } else {
            row
        }
    }
}

struct L05CenteredTitle: View {
    let copy: CheinCopy

    var body: some View {
        L05Text(copy: copy, style: .title2, weight: .bold, align: .center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.s)
    }
}

struct L05Pill: View {
    let copy: CheinCopy
    var emphasis: Bool = false

    var body: some View {
        L05Text(
            copy: copy,
            style: .footnote,
            weight: .semibold,
            color: emphasis ? CheinColor.warning : CheinColor.textPrimary,
            align: .center
        )
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.xs)
        .background(
            emphasis ? CheinColor.warning.opacity(0.18) : CheinColor.secondaryFill,
            in: Capsule()
        )
    }
}

struct L05Symbol: View {
    let name: String
    var tone: Color = CheinColor.textPrimary
    var filled: Bool = true

    var body: some View {
        Image(systemName: name)
            .font(.chein(.title3, weight: .semibold))
            .foregroundStyle(tone)
            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            .background {
                if filled {
                    Circle().fill(CheinColor.surface)
                }
            }
    }
}

struct L05Status: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy? = nil
    var actionTitle: CheinCopy? = nil
    var action: (() -> Void)? = nil
    var boxed: Bool = false
    var busy: Bool = false
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    /// The 12-20 references: RJ.error with a detail line has no glyph; every other state shows the halo tile.
    private var showsIcon: Bool { !(symbol == "exclamationmark.triangle" && detail != nil) }

    var body: some View {
        VStack(spacing: 0) {
            if showsIcon {
                L05HaloTile(symbol: symbol)
                    .padding(.bottom, CheinRadius.card - 2)
            }
            L05Text(copy: title, style: .title3, weight: .bold, align: .center)
            if let detail {
                L05Text(copy: detail, style: .subhead, color: CheinColor.textSecondary, align: .center)
                    .frame(maxWidth: 260)
                    .padding(.top, CheinRadius.xs)
            }
            if let actionTitle, let action {
                Group {
                    if busy {
                        L05BusyButton(title: actionTitle, compact: true, action: action)
                    } else {
                        Button {
                            taps += 1
                            action()
                        } label: {
                            L05Text(copy: actionTitle, style: .body, weight: .semibold, color: CheinColor.primaryText, align: .center)
                                .padding(.horizontal, CheinSpace.cta / 2)
                                .frame(minHeight: CheinSpace.hit)
                                .background(CheinColor.primaryFill, in: Capsule())
                                .contentShape(Capsule())
                        }
                        .buttonStyle(L05PressStyle())
                        .cheinHaptic(.medium, trigger: taps)
                    }
                }
                .fixedSize()
                .padding(.top, CheinRadius.card + 2)
            }
        }
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs)
        .frame(maxWidth: .infinity)
        // No card: the references draw the box straight on the ground; RJ.error (no glyph) sits lower.
        .padding(.top, boxed ? CheinSpace.sectionTop + CheinSpace.side + (showsIcon ? 0 : CheinSpace.rowHeight * 1.3) : 0)
        .frame(minHeight: boxed ? 0 : CheinSpace.rowHeight * 8)
    }
}

/// The proto.js state icon: a 64 pt raised tile with a hairline edge and a drop shadow, inside two faint rings.
struct L05HaloTile: View {
    let symbol: String
    private static let tile: CGFloat = 64
    private static let inner: CGFloat = 104
    private static let outer: CGFloat = 148

    var body: some View {
        Image(systemName: symbol)
            .symbolVariant(.fill)
            .font(.chein(.title3, weight: .semibold))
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

struct L05GroupLabel: View {
    let title: CheinCopy

    var body: some View {
        L05Text(copy: title, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.s)
    }
}

struct L05BlockTitle: View {
    let title: CheinCopy
    var top: CGFloat = CheinSpace.titleToContent

    var body: some View {
        L05Text(copy: title, style: .body, weight: .bold)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, top)
            .padding(.bottom, CheinRadius.s)
    }
}

struct L05FillTabs: View {
    let titles: [CheinCopy]
    @Binding var index: Int
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(titles.enumerated()), id: \.offset) { item, title in
                Button {
                    index = item
                    taps += 1
                } label: {
                    L05Text(
                        copy: title,
                        style: .subhead,
                        weight: index == item ? .bold : .semibold,
                        color: index == item ? CheinColor.textPrimary : CheinColor.textTertiary,
                        align: .center
                    )
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                    .overlay(alignment: .bottom) {
                        if index == item {
                            Capsule()
                                .fill(CheinColor.textPrimary)
                                .frame(width: CheinSpace.hit - CheinRadius.xs, height: 3)
                        }
                    }
                }
                .buttonStyle(L05PressStyle())
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CheinColor.textTertiary.opacity(0.45))
                .frame(height: 0.5)
        }
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L05BusyButton: View {
    let title: CheinCopy
    var kind: CheinButton.Kind = .primary
    var compact = false
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var spinning = false
    @State private var taps = 0
    @State private var done = 0

    var body: some View {
        Button {
            guard !spinning else { return }
            taps += 1
            spinning = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 900_000_000)
                spinning = false
                done += 1
                action()
            }
        } label: {
            HStack(spacing: CheinRadius.xs) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if spinning {
                    ProgressView()
                        .controlSize(.small)
                        .tint(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                }
            }
            .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? CheinSpace.hit : CheinSpace.cta)
            .padding(.horizontal, compact ? CheinSpace.cta / 2 : CheinSpace.side)
            .background(
                kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill,
                in: Capsule()
            )
        }
        .buttonStyle(L05PressStyle())
        .disabled(spinning)
        .cheinHaptic(.medium, trigger: taps)
        .cheinHaptic(.success, trigger: done)
    }
}

struct L05Skeleton: View {
    var rows: Int = 4

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            HStack(spacing: CheinSpace.cardGap) {
                Circle().fill(CheinColor.surface).frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                        .fill(CheinColor.surface)
                        .frame(height: CheinSpace.side)
                    RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                        .fill(CheinColor.surface)
                        .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.side)
                }
                Spacer()
            }
            ForEach(0..<rows, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.rowHeight)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.titleToContent)
    }
}

struct L05CTA<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: CheinRadius.xs) { content() }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity)
            .background(CheinColor.ground)
    }
}

struct L05LinkButton: View {
    let title: CheinCopy
    var danger: Bool = false
    var action: () -> Void

    var body: some View {
        L05HitButton(action: action) {
            L05Text(
                copy: title,
                style: .body,
                weight: .semibold,
                color: danger ? CheinColor.destructive : CheinColor.textSecondary,
                align: .center
            )
            .padding(.horizontal, CheinRadius.xs)
            .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
            .contentShape(Rectangle())
        }
    }
}

struct L05DestructiveButton: View {
    let title: String
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.primaryFill, in: Capsule())
        }
        .buttonStyle(L05PressStyle())
        .cheinHaptic(.light, trigger: taps)
    }
}

struct L05Ask: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let message: CheinCopy?
    let confirm: CheinCopy
    let destructive: Bool
    let go: () -> Void
}


struct L05ShareAction: Identifiable {
    let id: String
    let label: CheinCopy
    let outcome: CheinCopy
    let symbol: String
}

enum L05Share {
    static let actions: [L05ShareAction] = [
        L05ShareAction(id: "wechat", label: CheinCopy(zh: "微信好友", en: "WeChat friends"), outcome: CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend"), symbol: "bubble.left"),
        L05ShareAction(id: "moments", label: CheinCopy(zh: "朋友圈", en: "Moments"), outcome: CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments"), symbol: "sparkles"),
        L05ShareAction(id: "link", label: CheinCopy(zh: "复制链接", en: "Copy link"), outcome: CheinCopy(zh: "已复制链接", en: "Link copied"), symbol: "link"),
        L05ShareAction(id: "poster", label: CheinCopy(zh: "生成海报", en: "Create poster"), outcome: CheinCopy(zh: "海报已生成，长按可保存", en: "Poster is ready. Press and hold to save"), symbol: "photo"),
        L05ShareAction(id: "save", label: CheinCopy(zh: "保存图片", en: "Save image"), outcome: CheinCopy(zh: "已保存到相册", en: "Saved to Photos"), symbol: "arrow.down")
    ]
}

struct L05ShareSheet: View {
    /// What the system share carries in Release and live sessions; the prototype targets below stay in previews.
    var name: CheinCopy = CheinCopy(zh: "城瘾", en: "Chein")
    var link: String? = CheinShareLink.link()
    var onOutcome: (CheinCopy) -> Void
    @Environment(\.l05DismissSheet) private var dismissSheet
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if !CheinData.samplesAllowed {
                // Release and live sessions: the system share sheet and a real copy, never a toast-only success.
                CheinShareTargets(title: name.text(lang), text: name.text(lang), link: link) {
                    dismissSheet()
                    onOutcome(CheinShareTargets.copied)
                }
                .padding(.horizontal, CheinSpace.side)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                        ForEach(L05Share.actions) { item in
                            L05HitButton {
                                dismissSheet()
                                onOutcome(item.outcome)
                            } label: {
                                VStack(spacing: CheinRadius.xs) {
                                    Image(systemName: item.symbol)
                                        .font(.chein(.title3, weight: .semibold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                                    L05Text(copy: item.label, style: .caption, color: CheinColor.textSecondary, align: .center)
                                        .frame(width: CheinSpace.rowHeight + CheinSpace.side)
                                }
                                .frame(minHeight: CheinSpace.hit)
                            }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
        }
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinSpace.sectionTop)
        .frame(maxWidth: .infinity, alignment: .top)
        // The kit body: the medium sheet is as tall as the share row, not half the screen.
        .cheinSheetBody()
    }
}

struct L05Cover: Identifiable, Equatable {
    let token = UUID()
    var kind: String
    var full: Bool
    var title: CheinCopy?
    var id: UUID { token }
}

private struct L05DismissSheetKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var l05DismissSheet: () -> Void {
        get { self[L05DismissSheetKey.self] }
        set { self[L05DismissSheetKey.self] = newValue }
    }
}

/// The native sheet stack: each cover presents the next one from inside itself.
struct L05SheetStack<Content: View>: View {
    @Binding var covers: [L05Cover]
    @ViewBuilder var content: (L05Cover) -> Content

    var body: some View {
        L05StackLevel(covers: $covers, index: 0, content: content)
    }
}

private struct L05StackLevel<Content: View>: View {
    @Binding var covers: [L05Cover]
    let index: Int
    let content: (L05Cover) -> Content

    var body: some View {
        if covers.indices.contains(index) {
            let cover = covers[index]
            L05DragSheet(
                full: cover.full,
                title: cover.title,
                controls: cover.kind == "memory" ? .close : .none,
                onDismiss: { covers.removeAll { $0.id == cover.id } }
            ) {
                content(cover)
                    .overlay { L05StackLevel(covers: $covers, index: index + 1, content: content) }
            }
            .id(cover.id)
        }
    }
}

enum L05SheetControls {
    case none, close, closeAndDone
}

private struct L05SheetNavKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The sheet content sits inside the `NavigationStack` of `L05DragSheet` / `L05SheetNav`: titles and Close / Done
    /// go into the system bar instead of the content.
    var l05SheetInNav: Bool {
        get { self[L05SheetNavKey.self] }
        set { self[L05SheetNavKey.self] = newValue }
    }
}

/// The system sheet bar: Close (×) at `.cancellationAction`, optional Done (✓) at `.confirmationAction`.
struct L05SheetToolbar: ToolbarContent {
    var showsDone = false
    var onDone: (() -> Void)? = nil
    var dismiss: () -> Void
    var lang: CheinLang

    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(role: .cancel, action: dismiss) {
                Image(systemName: "xmark")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
        }
        if showsDone || onDone != nil {
            ToolbarItem(placement: .confirmationAction) {
                Button(action: onDone ?? dismiss) {
                    Image(systemName: "checkmark")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(l05ConfirmInk)
                }
                .accessibilityLabel(Text(CheinCopy(zh: "完成", en: "Done").text(lang)))
            }
        }
    }
}

/// Wraps sheet content in the system navigation bar (its own stack, since a sheet is a new presentation): inline title, Close at `.cancellationAction` (and Done).
/// Content that draws an `L05SheetHeader` inside it moves that header into this bar.
struct L05SheetNav<Content: View>: View {
    var title: CheinCopy?
    var showsDone = false
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang

    var body: some View {
        // A system sheet is a new presentation: it owns its stack (CheinNavigationRoot after cheinOwnsNavigation).
        CheinNavigationRoot {
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .navigationTitle(title?.text(lang) ?? "")
                .l05TitleMode(large: false)
                .toolbar { L05SheetToolbar(showsDone: showsDone, dismiss: onDismiss, lang: lang) }
        }
        .cheinOwnsNavigation()
        .environment(\.l05SheetInNav, true)
        .environment(\.l05DismissSheet, onDismiss)
    }
}

/// Sheet title row. Inside `L05SheetNav` / `L05DragSheet` it becomes the system bar title with Close (and Done) in
/// the bar. Outside a navigation stack (legacy album sheets) it draws the bold title and the Done check only; the
/// system sheet keeps its grabber and swipe-down dismiss. Wrap such sheets in `L05SheetNav` to get the bar Close.
struct L05SheetHeader: View {
    let title: CheinCopy
    var showsDone = false
    var onDone: (() -> Void)? = nil
    @Environment(\.l05DismissSheet) private var dismiss
    @Environment(\.l05SheetInNav) private var inNav
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if inNav {
            Color.clear
                .frame(height: 0)
                .accessibilityHidden(true)
                .navigationTitle(title.text(lang))
                .toolbar {
                    if showsDone || onDone != nil {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(action: onDone ?? dismiss) {
                                Image(systemName: "checkmark")
                                    .font(.chein(.body, weight: .semibold))
                                    .foregroundStyle(l05ConfirmInk)
                            }
                            .accessibilityLabel(Text(CheinCopy(zh: "完成", en: "Done").text(lang)))
                        }
                    }
                }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                L05Text(copy: title, style: .title3, weight: .bold)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.hit, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                if showsDone || onDone != nil {
                    CheinRoundButton(systemName: "checkmark", label: CheinCopy(zh: "完成", en: "Done").text(lang), action: onDone ?? dismiss)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .padding(.bottom, CheinRadius.s)
        }
    }
}

/// A lane sheet. With a title: system navigation bar (inline title, Close at `.cancellationAction`, Done at
/// `.confirmationAction` for `.closeAndDone`). Without one (photo viewer): the bare content.
struct L05DragSheet<Content: View>: View {
    var full: Bool
    var title: CheinCopy?
    var controls: L05SheetControls = .none
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        CheinSheetHost(kind: full ? .tall : .medium, onClose: onDismiss) {
            if let title {
                L05SheetNav(title: title, showsDone: controls == .closeAndDone, onDismiss: onDismiss) {
                    content()
                }
            } else {
                content()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .environment(\.l05SheetInNav, false)
                    .environment(\.l05DismissSheet, onDismiss)
            }
        }
    }
}

/// Tapping a text field's padded card focuses the field. A pointer convenience only: VoiceOver focuses the
/// `TextField` itself, so the pad stays out of the accessibility tree. Put it in the field card's `.background`.
struct L05FocusPad: View {
    var focus: () -> Void

    var body: some View {
        Button(action: focus) {
            Color.clear.contentShape(Rectangle())
        }
        .buttonStyle(L05PlainPress())
        .accessibilityHidden(true)
    }
}

struct L05PlainPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}

struct L05SheetClose: View {
    var title: CheinCopy
    @Environment(\.l05DismissSheet) private var dismissSheet
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinButton(title.text(lang), kind: .secondary) { dismissSheet() }
    }
}

struct L05ToastOverlay: ViewModifier {
    @Binding var message: CheinCopy?
    @Environment(\.cheinLang) private var lang
    @State private var tick = 0

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let message {
                    Button {
                        self.message = nil
                    } label: {
                        Text(message.text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                            .background(.ultraThinMaterial, in: Capsule())
                    }
                    .buttonStyle(L05PressStyle())
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.sectionTop)
                    .cheinHaptic(.success, trigger: tick)
                    .onAppear { tick += 1 }
                }
            }
            .animation(CheinMotion.glass, value: message?.zh)
    }
}

extension View {
    func l05Toast(_ message: Binding<CheinCopy?>) -> some View {
        modifier(L05ToastOverlay(message: message))
    }

    func l05Detent(full: Bool) -> some View {
        cheinPresentation(full ? .tall : .medium)
    }

    func l05AskOverlay(_ ask: Binding<L05Ask?>) -> some View {
        l05PopAsk(ask)
    }
}

/// Proto `.banner` / `.§msg`. Destructive is `.err`; pass `CheinColor.warning` for the plain banner.
struct L05NoteBanner: View {
    let copy: CheinCopy
    var tone: Color = CheinColor.destructive

    var body: some View {
        L05Text(copy: copy, style: .footnote, color: tone)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinRadius.s + 2)
            .padding(.vertical, CheinRadius.s)
            .background(tone.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
    }
}

enum L05Tone {
    static func color(_ index: Int) -> Color {
        switch index % 4 {
        case 0: CheinColor.textSecondary
        case 1: CheinColor.success
        case 2: CheinColor.accent
        default: CheinColor.warning
        }
    }
}

enum L05Format {
    static func hours(_ minutes: Int, _ lang: CheinLang) -> String {
        let hours = minutes / 60
        let remain = minutes % 60
        if lang == .en {
            return [hours > 0 ? "\(hours) h" : nil, remain > 0 ? "\(remain) min" : nil]
                .compactMap { $0 }
                .joined(separator: " ")
        }
        return [hours > 0 ? "\(hours) 小时" : nil, remain > 0 ? "\(remain) 分" : nil]
            .compactMap { $0 }
            .joined(separator: " ")
    }

    static func routeLine(_ route: L05Route, _ lang: CheinLang) -> String {
        let trees = route.stops.count
        if lang == .en {
            let treeWord = trees == 1 ? "tree" : "trees"
            var line = "Walk \(route.kilometers) km · about \(hours(route.minutes, lang)) · \(trees) \(treeWord)"
            if !route.paid.isEmpty {
                let paidWord = route.paid.count == 1 ? "stop" : "stops"
                line += " · \(route.paid.count) paid \(paidWord)"
            }
            return line
        }
        var line = "走路 \(route.kilometers) 公里 · 约 \(hours(route.minutes, lang)) · \(trees) 棵树"
        if !route.paid.isEmpty {
            line += " · 含 \(route.paid.count) 处收费"
        }
        return line
    }

    static func prefix(_ copy: CheinCopy, _ lang: CheinLang, count: Int = 20) -> String {
        String(copy.text(lang).prefix(count))
    }
}

enum L05Outside {
    static func title(_ id: String) -> CheinCopy {
        switch id {
        case "login": CheinCopy(zh: "登录", en: "Log in")
        case "home": CheinCopy(zh: "首页", en: "Home")
        case "friend-profile": CheinCopy(zh: "主页", en: "Profile")
        case "play-session": CheinCopy(zh: "游玩", en: "Play")
        case "withdraw-history": CheinCopy(zh: "提现记录", en: "Withdrawal history")
        case "market": CheinCopy(zh: "通行证", en: "Pass")
        case "template-detail": CheinCopy(zh: "玩法", en: "Games")
        case "xmas-hunt": CheinCopy(zh: "圣诞寻树", en: "Christmas Tree Hunt")
        case "roam-start": CheinCopy(zh: "开始漫游", en: "Start roaming")
        case "poi-detail": CheinCopy(zh: "据点详情", en: "Stronghold details")
        default: CheinCopy(zh: id, en: id)
        }
    }
}

extension L05Status {
    /// Trailing-closure form used by the journey pages: `L05Status(symbol:title:actionTitle:busy:) { … }`.
    init(symbol: String, title: CheinCopy, detail: CheinCopy? = nil, actionTitle: CheinCopy? = nil, boxed: Bool = false, busy: Bool = false, _ action: @escaping () -> Void) {
        self.symbol = symbol
        self.title = title
        self.detail = detail
        self.actionTitle = actionTitle
        self.action = action
        self.boxed = boxed
        self.busy = busy
    }
}

/// iOS 26 draws a `.confirmationAction` toolbar button filled with the inherited tint, which is white on the player
/// side (`cheinAccentTint`), so its label takes `primaryText` there and stays `textPrimary` below iOS 26.
private var l05ConfirmInk: Color {
    if #available(iOS 26.0, macOS 26.0, *) { return CheinColor.primaryText }
    return CheinColor.textPrimary
}
