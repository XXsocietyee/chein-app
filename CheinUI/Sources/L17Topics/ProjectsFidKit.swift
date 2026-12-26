import SwiftUI
import PhotosUI
import CheinAssets
import CheinDesign
import CheinRoute

// Shared fidelity helpers for my-projects, project-detail, info-guide and info-detail.
// Everything here is prefixed `L17Proj` so it cannot collide with the other topic-lane files.

/// The page link cannot carry the tapped project, so project-detail reads it once on appear.
enum L17ProjHandoff {
    nonisolated(unsafe) static var projectID: String?
    nonisolated(unsafe) static var status: String?
}

/// One action shown in a "···" menu, a long-press menu or a swipe tray.
struct L17ProjAction: Identifiable {
    let id: String
    var title: CheinCopy
    var symbol: String
    var destructive: Bool = false
    var run: () -> Void
}

/// Menu rows shared by the button menu and the long-press lift menu.
struct L17ProjMenuItems: View {
    let actions: [L17ProjAction]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ForEach(actions) { action in
            Button(role: action.destructive ? .destructive : nil, action: action.run) {
                Label(action.title.text(lang), systemImage: action.symbol)
            }
        }
    }
}

/// A "···" or "+" button whose menu grows out of the button (prototype zz-ix §6, native `Menu`).
struct L17ProjMenu: View {
    var title: CheinCopy?
    let actions: [L17ProjAction]
    var symbol: String = "ellipsis"
    var label: CheinCopy = L17Copy("更多", "More")
    var glass: Bool = false

    @Environment(\.cheinLang) private var lang

    var body: some View {
        Menu {
            if let title {
                Section(title.text(lang)) {
                    L17ProjMenuItems(actions: actions)
                }
            } else {
                L17ProjMenuItems(actions: actions)
            }
        } label: {
            L17Icon(name: symbol)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background {
                    if glass {
                        Circle().fill(.ultraThinMaterial)
                    }
                }
                .contentShape(Rectangle())
        }
        .menuOrder(.fixed)
        .accessibilityLabel(Text(label.text(lang)))
    }
}

/// Long-press lifts the item with a glass menu (owner 12-12, zz-ix §3). No menu when there is nothing to do.
struct L17ProjLift: ViewModifier {
    let actions: [L17ProjAction]

    @ViewBuilder
    func body(content: Content) -> some View {
        if actions.isEmpty {
            content
        } else {
            content.contextMenu {
                L17ProjMenuItems(actions: actions)
            }
        }
    }
}

/// Card press: the prototype's `.topic-template-mp-card:active{transform:scale(.98)}`.
struct L17ProjCardPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Round quick-action press: only the circle shrinks to .92 in the prototype.
struct L17ProjCirclePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// List items rise in with a short stagger (proto.js `stagger`, `.rise`). Reduce Motion skips it.
struct L17ProjRise: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : L17Metric.stack)
            .scaleEffect(shown ? 1 : 0.985)
            .onAppear {
                guard !shown else { return }
                if reduceMotion {
                    shown = true
                    return
                }
                withAnimation(CheinMotion.push.delay(0.04 * Double(min(index, 9)))) {
                    shown = true
                }
            }
    }
}

extension View {
    func l17ProjRise(_ index: Int) -> some View {
        modifier(L17ProjRise(index: index))
    }
}

/// Capsule button face. Primary = white pill, secondary = grey pill, outline = the template ops chip.
struct L17ProjPill: View {
    enum Kind {
        case primary
        case secondary
        case outline
        case danger
    }

    let title: CheinCopy
    var kind: Kind = .secondary
    var busy: Bool = false
    var wide: Bool = false

    var body: some View {
        HStack(spacing: L17Metric.tight) {
            L17Text(title, style: wide ? .body : .footnote, weight: .semibold, color: foreground, alignment: .center)
            if busy {
                ProgressView()
                    .controlSize(.small)
                    .tint(foreground)
            }
        }
        .padding(.horizontal, wide ? L17Metric.inset : L17Metric.stack)
        .frame(maxWidth: wide ? .infinity : nil, minHeight: wide ? CheinSpace.cta : CheinHit.minimum)
        .background(fill, in: Capsule())
        .overlay {
            if kind == .outline || kind == .danger {
                Capsule().strokeBorder(stroke)
            }
        }
        .opacity(busy ? 0.6 : 1)
        .contentShape(Capsule())
    }

    private var foreground: Color {
        switch kind {
        case .primary: return CheinColor.primaryText
        case .secondary: return CheinColor.textPrimary
        case .outline: return CheinColor.textSecondary
        case .danger: return CheinColor.destructive
        }
    }

    private var fill: Color {
        switch kind {
        case .primary: return CheinColor.primaryFill
        case .secondary: return CheinColor.secondaryFill
        case .outline, .danger: return Color.clear
        }
    }

    private var stroke: Color {
        kind == .danger ? CheinColor.destructive.opacity(0.35) : CheinColor.secondaryFill
    }
}

/// The prototype's `data-busy`: a spinner for 900 ms, then the result and a `success` haptic.
struct L17ProjBusyButton<Face: View>: View {
    var haptic: CheinHaptic = .success
    let action: () -> Void
    @ViewBuilder var face: (Bool) -> Face

    @State private var busy = false
    @State private var done = 0

    var body: some View {
        Button(action: start) {
            face(busy)
        }
        .buttonStyle(L17PressStyle())
        .disabled(busy)
        .cheinHaptic(haptic, trigger: done)
    }

    private func start() {
        guard !busy else { return }
        busy = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            busy = false
            done += 1
            action()
        }
    }
}

/// A form commit that stays dim until complete. An early tap says what is missing; a complete tap shows the busy spinner.
struct L17ProjCommit: View {
    let title: CheinCopy
    let isComplete: Bool
    let missing: CheinCopy
    let action: () -> Void

    @Environment(\.l17Session) private var session
    @State private var warnTick = 0

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.tight) {
            if isComplete {
                L17ProjBusyButton(action: action) { busy in
                    L17ProjPill(title: title, kind: .primary, busy: busy, wide: true)
                }
            } else {
                Button(action: warn) {
                    L17ProjPill(title: title, kind: .primary, wide: true)
                }
                .buttonStyle(L17PressStyle())
                .l17SwitchedOff(true)
                .cheinHaptic(.warning, trigger: warnTick)
                L17Text(L17Copy("还需填写：\(missing.zh)", "Still needed: \(missing.en)"), style: .footnote, color: CheinColor.textSecondary)
            }
        }
    }

    private func warn() {
        warnTick += 1
        guard let binding = session else { return }
        binding.wrappedValue.report(missing)
    }
}

/// `.state-box` → `R2.empty` (`.r2-cuv`, 12-20 state pairs): symbol, bold title, grey line, one tinted capsule.
/// Error retries are busy capsules. `bordered` is kept for call sites; the R2 look has no frame.
struct L17ProjStateBox: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    /// nil = the quiet default (`textTertiary`). Not decided by comparing colours: palette roles can be equal since U10.
    var tone: Color? = nil
    var actionTitle: CheinCopy?
    var primary: Bool = true
    var busy: Bool = false
    var bordered: Bool = true
    var action: (() -> Void)?

    var body: some View {
        L17Cuv(
            symbol: symbol,
            title: title,
            detail: detail,
            actionTitle: actionTitle,
            tone: tone ?? CheinColor.textTertiary,
            busy: busy,
            action: action
        )
    }
}

extension L17ProjStateBox {
    /// `ui.error`: default detail and a busy 重试 that returns the page to normal.
    static func failure(
        _ title: CheinCopy,
        detail: CheinCopy = L17Copy("检查网络后重试", "Check your connection and try again"),
        retry: CheinCopy = L17Copy("重试", "Try again"),
        primary: Bool = true,
        action: @escaping () -> Void
    ) -> L17ProjStateBox {
        L17ProjStateBox(
            symbol: "wifi.slash",
            title: title,
            detail: detail,
            actionTitle: retry,
            primary: primary,
            busy: true,
            action: action
        )
    }
}

/// One skeleton bar. It breathes instead of using a raw shimmer animation.
struct L17ProjBone: View {
    var height: CGFloat
    var fraction: CGFloat = 1
    var radius: CGFloat = CheinRadius.s

    @State private var dim = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            CheinRadius.continuous(radius)
                .fill(CheinColor.secondaryFill)
                .frame(width: geo.size.width * fraction)
        }
        .frame(height: height)
        .opacity(dim ? 0.5 : 1)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(CheinMotion.push.repeatForever(autoreverses: true)) { dim = true }
        }
        .accessibilityHidden(true)
    }
}

/// `ui.skeleton('list')`: thumbnail plus two lines, five rows.
struct L17ProjListBones: View {
    var rows: Int = 5

    var body: some View {
        L17R2Skeleton(kind: .list, rows: rows)
    }
}

struct L17ProjTimelineItem {
    var tone: Color
    var title: CheinCopy
    var detail: CheinCopy
}

/// Audit timeline: dot, title, grey detail, and a hairline joining the dots.
struct L17ProjTimeline: View {
    let items: [L17ProjTimelineItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                let last = index == items.count - 1
                HStack(alignment: .top, spacing: L17Metric.stack) {
                    Circle()
                        .fill(item.tone)
                        .frame(width: L17Metric.stack, height: L17Metric.stack)
                        .padding(.top, CheinRadius.xs / 2)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                        L17Text(item.title, style: .body, weight: .medium)
                        L17Text(item.detail, style: .caption, color: CheinColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, last ? 0 : L17Metric.inset)
                }
                .background(alignment: .topLeading) {
                    if !last {
                        Rectangle()
                            .fill(CheinColor.secondaryFill)
                            .frame(width: CheinRadius.xs / 4)
                            .padding(.top, L17Metric.stack + CheinRadius.xs / 2)
                            .padding(.leading, (L17Metric.stack - CheinRadius.xs / 4) / 2)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// `.banner` / `.banner.err` / `.banner.info`: tinted strip, coloured text, a grey pill action (no blue text buttons).
struct L17ProjBanner: View {
    let symbol: String
    let text: CheinCopy
    var tone: Color = CheinColor.warning
    var actionTitle: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: L17Metric.tight) {
            L17Icon(name: symbol, style: .footnote, color: tone)
            L17Text(text, style: .footnote, color: tone)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                Button(action: action) {
                    L17ProjPill(title: actionTitle, kind: .secondary)
                }
                .buttonStyle(L17PressStyle())
            }
        }
        .padding(.vertical, L17Metric.tight)
        .padding(.horizontal, L17Metric.stack)
        .background(tone.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
    }
}

struct L17ProjUndoItem: Equatable {
    let id: String
    let label: CheinCopy
    let token: Int
}

/// `P.undoToast`: label plus a white 撤销 pill, shown for `CheinUndo.window` seconds.
struct L17ProjUndoBar: View {
    let label: CheinCopy
    let undo: () -> Void

    var body: some View {
        HStack(spacing: L17Metric.stack) {
            L17Text(label, style: .subhead, weight: .medium)
            Button(action: undo) {
                L17ProjPill(title: L17Copy("撤销", "Undo"), kind: .primary)
            }
            .buttonStyle(L17PressStyle())
        }
        .padding(.leading, L17Metric.inset)
        .padding(.trailing, CheinRadius.xs / 2)
        .padding(.vertical, CheinRadius.xs / 2)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(CheinColor.secondaryFill))
        .accessibilityElement(children: .contain)
    }
}

/// Swipe a row left: a red tray reveals 删除; a long swipe (past 62 %) deletes straight away (zz-ix §2).
/// The caller removes the item and offers the 4 s undo.
struct L17ProjSwipe: ViewModifier {
    var enabled: Bool
    var title: CheinCopy
    /// A row inside a grouped card: the tray is square (the card clips the corners).
    var square: Bool = false
    var onDelete: () -> Void

    @State private var offset: CGFloat = 0
    @State private var base: CGFloat = 0
    @State private var width: CGFloat = 1
    @State private var axis = 0
    @State private var armed = false
    @State private var armTick = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang

    private var reveal: CGFloat { CheinSpace.rowHeight + CheinSpace.titleToContent }

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content
                .overlay {
                    if offset != 0 {
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture { settle(0) }
                    }
                }
                .offset(x: offset)
                .background { tray }
                .background {
                    GeometryReader { geo in
                        Color.clear
                            .onAppear { width = max(geo.size.width, 1) }
                            .onChange(of: geo.size.width) { _, next in width = max(next, 1) }
                    }
                }
                .simultaneousGesture(drag)
                .cheinHaptic(.selection, trigger: armTick)
                .accessibilityAction(named: Text(title.text(lang))) { onDelete() }
        } else {
            content
        }
    }

    private var tray: some View {
        ZStack(alignment: .trailing) {
            CheinRadius.continuous(square ? 0 : CheinRadius.card)
                .fill(CheinColor.swipeDelete)
            Button(action: commit) {
                VStack(spacing: L17Metric.tight) {
                    L17Icon(name: "trash", color: CheinColor.textPrimary)
                    L17Text(title, style: .caption, weight: .semibold, alignment: .center)
                }
                .frame(width: max(reveal, -offset))
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(L17PressStyle())
        }
        .opacity(offset < 0 ? 1 : 0)
        .accessibilityHidden(true)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: L17Metric.stack)
            .onChanged { value in
                let dx = value.translation.width
                let dy = value.translation.height
                if axis == 0 { axis = abs(dx) > abs(dy) * 1.4 ? 1 : 2 }
                guard axis == 1 else { return }
                var next = base + dx
                if next > 0 { next = next / 3 }
                offset = next
                let nowArmed = next < -width * 0.62
                if nowArmed != armed {
                    armed = nowArmed
                    armTick += 1
                }
            }
            .onEnded { value in
                let horizontal = axis == 1
                axis = 0
                guard horizontal else { return }
                let projected = base + value.predictedEndTranslation.width
                if offset < -width * 0.62 || projected < -width * 1.1 {
                    commit()
                    return
                }
                settle(offset < -CheinSpace.rowHeight ? -reveal : 0)
            }
    }

    private func settle(_ target: CGFloat) {
        base = target
        armed = false
        withAnimation(reduceMotion ? nil : CheinMotion.swipeBackCancel) { offset = target }
    }

    private func commit() {
        armed = false
        withAnimation(reduceMotion ? nil : CheinMotion.swipeBackFinish) { offset = -width * 1.2 }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(180))
            onDelete()
            offset = 0
            base = 0
        }
    }
}

/// Chips that wrap from the leading edge (`flex-wrap`): the template ops row and the detail chips.
struct L17ProjFlow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? L17Metric.poster
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: min(width, widest), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - r2 grouped rows (zzz-r2-1219f-a.js `R.list` / `R.sec` / `R.dot`) on the 16 pt margin

/// `.r2-list`: one 22 pt card of rows on the 16 pt page margin. Rows draw their own hairline (`L17ProjRowLine`).
struct L17ProjGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinColor.surface, in: CheinRadius.continuous(L17ProjRowMetric.groupRadius))
            .clipShape(CheinRadius.continuous(L17ProjRowMetric.groupRadius))
            .padding(.horizontal, L17Metric.inset)
    }
}

enum L17ProjRowMetric {
    /// `.r2-list` corner.
    static let groupRadius: CGFloat = 22
    /// `.r2-lead` (icon tile and picture thumb).
    static let lead: CGFloat = 44
    /// `.r2-row` padding / gap / height.
    static let rowPadding: CGFloat = 16
    static let gap: CGFloat = 14
    static let rowHeight: CGFloat = 68
    /// Hairline inset: row padding + lead + gap, so the line starts under the text.
    static var lineInset: CGFloat { rowPadding + lead + gap }
}

/// `.r2-row + .r2-row::before`: the 0.5 pt hairline from the text column to the trailing edge.
struct L17ProjRowLine: View {
    var inset: CGFloat = L17ProjRowMetric.lineInset

    var body: some View {
        Rectangle()
            .fill(CheinColor.separator)
            .frame(height: 0.5)
            .padding(.leading, inset)
            .accessibilityHidden(true)
    }
}

/// `.r2-lead.ic`: rounded square tile, ink at 12 % behind the glyph (or a tint).
struct L17ProjTile: View {
    let symbol: String
    var tint: Color = CheinColor.textPrimary

    var body: some View {
        Image(systemName: symbol)
            .font(.chein(.body, weight: .semibold))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .foregroundStyle(tint)
            .frame(width: L17ProjRowMetric.lead, height: L17ProjRowMetric.lead)
            .background(tint.opacity(0.12), in: CheinRadius.continuous(CheinRadius.s - 2))
            .accessibilityHidden(true)
    }
}

/// `.r2-lead.img`: the picture thumb (symbol when the picture is not bundled).
struct L17ProjThumb: View {
    let symbol: String
    var picture: String?

    var body: some View {
        Group {
            // A live row's server cover loads from its address; a bundled path (samples) draws as before.
            if let picture, picture.hasPrefix("https://"), let url = URL(string: picture) {
                CheinRemotePicture(url: url) { (_: CheinPictureState) in
                    L17Mark(symbol: symbol, tile: CheinColor.secondaryFill)
                }
                .accessibilityHidden(true)
            } else {
                L17Mark(symbol: symbol, picture: picture, tile: CheinColor.secondaryFill)
            }
        }
        .frame(width: L17ProjRowMetric.lead, height: L17ProjRowMetric.lead)
        .clipShape(CheinRadius.continuous(CheinRadius.s - 2))
    }
}

/// One `.r2-row`: lead, 17 semibold title, an optional 15 pt secondary line (text or a custom view), the trailing
/// accessory (chevron by default). The whole row is the button; pressed rows take the 6 % ink wash.
struct L17ProjRow<Lead: View, Sub: View, Accessory: View>: View {
    let title: CheinCopy
    var line: Bool = false
    var action: (() -> Void)?
    @ViewBuilder var lead: () -> Lead
    @ViewBuilder var sub: () -> Sub
    @ViewBuilder var accessory: () -> Accessory

    var body: some View {
        if let action {
            Button(action: action) { face }
                .buttonStyle(L17ProjRowPress())
        } else {
            face.accessibilityElement(children: .combine)
        }
    }

    private var face: some View {
        HStack(spacing: L17ProjRowMetric.gap) {
            lead()
            VStack(alignment: .leading, spacing: 3) {
                L17Text(title, style: .body, weight: .semibold)
                sub()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            accessory()
        }
        .padding(.vertical, 12)
        .padding(.horizontal, L17ProjRowMetric.rowPadding)
        .frame(maxWidth: .infinity, minHeight: L17ProjRowMetric.rowHeight, alignment: .leading)
        .overlay(alignment: .top) {
            if line { L17ProjRowLine() }
        }
        .contentShape(Rectangle())
    }
}

extension L17ProjRow where Sub == L17Text, Accessory == L17ProjChevron {
    /// Title + plain secondary line + chevron.
    init(title: CheinCopy, subtitle: CheinCopy, line: Bool = false, action: (() -> Void)?, @ViewBuilder lead: @escaping () -> Lead) {
        self.title = title
        self.line = line
        self.action = action
        self.lead = lead
        self.sub = { L17Text(subtitle, style: .subhead, color: CheinColor.textSecondary) }
        self.accessory = { L17ProjChevron() }
    }
}

/// `.r2-chev`: the ink3 chevron at the end of a tappable row.
struct L17ProjChevron: View {
    var body: some View {
        L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textTertiary)
    }
}

/// `.r2-row.tap:active`: 6 % ink wash, no scale.
struct L17ProjRowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? CheinColor.textPrimary.opacity(0.06) : Color.clear)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `R.sec`: 22 pt bold section title on the 16 pt margin, an optional accent text action (结算 / 定价 / 全部).
struct L17ProjSection: View {
    let title: CheinCopy
    var trailing: CheinCopy?
    var top: CGFloat = L17Metric.section
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: L17Metric.stack) {
            L17Text(title, style: .title2, weight: .bold)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: L17Metric.stack)
            if let trailing, let action {
                Button(action: action) {
                    L17Text(trailing, style: .subhead, weight: .medium, color: CheinColor.accent)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .padding(.vertical, -L17Metric.stack)
            }
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, top)
        .padding(.bottom, L17Metric.stack)
    }
}

/// `R.dot`: a 7 pt status dot before its 13 pt medium word (never colour alone); `live` adds the soft pending halo.
struct L17ProjStatusDot: View {
    let title: CheinCopy
    let tone: Color
    var live: Bool = false

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(tone)
                .frame(width: 7, height: 7)
                .background {
                    if live { Circle().fill(tone.opacity(0.28)).frame(width: 13, height: 13) }
                }
                .accessibilityHidden(true)
            L17Text(title, style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                .l17OneLine()
        }
    }
}

/// `R.list` error / empty row: a tinted tile, the message and (when it can act) 轻点重试 / its action line.
struct L17ProjNoticeRow: View {
    let symbol: String
    var tint: Color = CheinColor.textPrimary
    let title: CheinCopy
    var subtitle: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        L17ProjGroup {
            L17ProjRow(title: title, action: action) {
                L17ProjTile(symbol: symbol, tint: tint)
            } sub: {
                if let subtitle {
                    L17Text(subtitle, style: .subhead, color: CheinColor.textSecondary)
                }
            } accessory: {
                if action != nil { L17ProjChevron() }
            }
        }
    }
}

/// `.r2a-more`: the 36 pt round ··· (ink 8 %) that opens a row's actions as a system menu; 44 pt hit area.
struct L17ProjRowMenu: View {
    let title: CheinCopy
    let actions: [L17ProjAction]

    @Environment(\.cheinLang) private var lang

    var body: some View {
        Menu {
            Section(title.text(lang)) {
                L17ProjMenuItems(actions: actions)
            }
        } label: {
            L17Icon(name: "ellipsis", style: .subhead, color: CheinColor.textSecondary)
                .frame(width: 36, height: 36)
                .background(CheinColor.textPrimary.opacity(0.08), in: Circle())
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .menuOrder(.fixed)
        .accessibilityLabel(Text(L17Copy("更多", "More").text(lang)))
    }
}

/// `.r2a-ops .r2-btn.tinted`: 32 pt accent-tinted capsule, 13 pt semibold; 删除 is the red tint. 44 pt hit area.
struct L17ProjOpFace: View {
    let title: CheinCopy
    var destructive: Bool = false
    var busy: Bool = false

    private var tone: Color { destructive ? CheinColor.destructive : CheinColor.accent }

    var body: some View {
        HStack(spacing: 6) {
            L17Text(title, style: .footnote, weight: .semibold, color: tone)
                .l17OneLine()
            if busy {
                ProgressView()
                    .controlSize(.mini)
                    .tint(tone)
            }
        }
        .padding(.horizontal, CheinRadius.s)
        .frame(minHeight: 32)
        .background(tone.opacity(destructive ? 0.14 : 0.16), in: Capsule())
        .opacity(busy ? 0.6 : 1)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}

/// One line at the usual sizes; at the accessibility sizes the text wraps instead of being cut (UI-STANDARD D, ax3).
private struct L17OneLine: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        content.lineLimit(typeSize.isAccessibilitySize ? nil : 1)
    }
}

extension View {
    func l17OneLine() -> some View { modifier(L17OneLine()) }
}

// MARK: - live review record and appeal

/// A live project whose review record the server keeps (`L17ProjectReviewData.l17ReviewOffered`).
struct L17ProjReviewTarget: Identifiable, Equatable {
    let laneID: String
    let kind: String
    let serverID: Int
    /// The row's server state: rejected or offline.
    let state: String
    var id: String { laneID }
}

/// Where 审核记录 of a live row goes: the server's record (this file's sheet) when the app has it, else the page's own
/// review sheet. The page opens the sheet itself: a card asks through the page's dialog channel (`pick`).
@MainActor enum L17ProjReview {
    static let pick: String = "live-review-"

    static var data: L17ProjectReviewData? { L17Live.provider as? L17ProjectReviewData }

    /// The server state the review record is kept for: turned down or taken down (mini-program `projectTarget`).
    nonisolated static func serverState(_ status: String) -> String? {
        switch status {
        case "未通过": return "rejected"
        case "已下架": return "offline"
        default: return nil
        }
    }

    static func target(_ laneID: String) -> L17ProjReviewTarget? {
        guard let ref = L17LiveCache.projectRefs[laneID], let data else { return nil }
        let project: L17Project = L17Data.project(laneID)
        guard project.id == laneID, let state = serverState(project.status),
              data.l17ReviewOffered(kind: ref.kind, id: ref.id, state: state) else { return nil }
        return L17ProjReviewTarget(laneID: laneID, kind: ref.kind, serverID: ref.id, state: state)
    }

    static func open(_ laneID: String, session: Binding<L17Session>) {
        if target(laneID) != nil {
            session.wrappedValue.dialogPick = pick + laneID
            session.wrappedValue.dialogTick += 1
        } else {
            session.wrappedValue.show(.audit(laneID))
        }
    }

    /// The target a page's dialog pick asks for; nil for any other pick.
    static func picked(_ dialogID: String?) -> L17ProjReviewTarget? {
        guard let dialogID, dialogID.hasPrefix(pick) else { return nil }
        return target(String(dialogID.dropFirst(pick.count)))
    }
}

/// Words of the review sheet (mini-program `audit-timeline.js`). Server text is kept as written.
enum L17ProjReviewWords {
    static func title(_ row: L17LiveAuditRow) -> CheinCopy {
        let base: CheinCopy
        switch row.action {
        case "SUBMIT": base = L17Copy("提交审核", "Submitted for review")
        case "APPROVE": base = L17Copy("审核通过", "Approved")
        case "REJECT": base = L17Copy("审核未通过", "Not approved")
        case "REVERT": base = L17Copy("撤回审核", "Review withdrawn")
        case "CANCEL": base = L17Copy("审核已取消", "Review canceled")
        default: base = L17Copy("需修改", "Needs changes")
        }
        switch row.round {
        case "APPEAL": return L17Copy("申诉 · \(base.zh)", "Appeal · \(base.en)")
        case "REPORT": return L17Copy("举报复核 · \(base.zh)", "Report review · \(base.en)")
        default: return base
        }
    }

    static func tone(_ row: L17LiveAuditRow) -> Color {
        row.action == "REJECT" || row.action == nil ? CheinColor.destructive : CheinColor.textPrimary
    }

    /// nil for a state we have no words for: the line is left out.
    static func appealState(_ raw: String?) -> CheinCopy? {
        switch raw {
        case "SUBMITTED": return L17Copy("已提交", "Submitted")
        case "REVIEWING": return L17Copy("复核中", "In review")
        case "ACCEPTED": return L17Copy("申诉通过", "Accepted")
        case "REJECTED": return L17Copy("申诉未通过", "Not accepted")
        case "WITHDRAWN": return L17Copy("已撤回", "Withdrawn")
        default: return nil
        }
    }

    /// The line under the record. An appeal on its way without an answer always says so.
    static func note(_ audit: L17LiveAudit) -> CheinCopy? {
        if audit.pending, audit.note != .readFailed { return L17Copy("申诉结果待确认", "Appeal result not confirmed") }
        switch audit.note {
        case .none: return nil
        case .confirmed?: return L17Copy("申诉已提交", "Appeal submitted")
        case .unconfirmed?: return L17Copy("申诉结果待确认", "Appeal result not confirmed")
        case .readFailed?: return L17Copy("申诉结果没能读取", "Couldn't read the appeal result")
        case .storageFailed?: return L17Copy("申诉没能保存在本机", "Couldn't keep the appeal on this device")
        case .refused(let message)?:
            return L17Reason.words(message, else: L17Copy("申诉没能提交，请重试", "Couldn't submit the appeal. Please try again"))
        case .imageFailed(let message)?:
            return L17Reason.words(message, else: L17Copy("图片没能添加", "Couldn't add the picture"))
        }
    }

    static func isError(_ note: L17LiveAppealNote?) -> Bool {
        switch note {
        case .refused?, .storageFailed?, .imageFailed?, .readFailed?: return true
        default: return false
        }
    }
}

/// What 另存为模板 / 提交广场 say after the server answered (and, when unclear, after the read that followed).
enum L17ProjSaveWords {
    /// 另存为模板 after a lost answer: the person decides on a second save.
    static func again(_ project: L17Project, laneID: String) -> L17Dialog {
        L17Dialog(
            title: L17Copy("再次另存？", "Save again?"),
            message: L17Copy("「\(project.title.zh)」上次的结果待确认，再次另存可能出现两份模板。", "The last save of “\(project.title.en)” isn't confirmed. Saving again may create a second template."),
            confirmTitle: L17Copy("再次另存", "Save again"),
            cancelTitle: L17Copy("取消", "Cancel"),
            confirmID: "confirm-save-\(laneID)"
        )
    }

    static func copy(_ result: L17LiveSaveResult, done: CheinCopy) -> CheinCopy {
        let general: CheinCopy = L17Copy("操作失败，请重试", "Couldn't finish. Please try again")
        switch result {
        case .done: return done
        case .refused(let message): return L17Reason.words(message, else: general)
        case .failed: return general
        case .unconfirmed: return L17Copy("结果待确认", "Result not confirmed")
        case .unavailable: return L17Copy("这个操作暂不支持，请稍后再试", "This action isn't available yet. Try again later")
        }
    }
}

/// 审核记录 of a live project as the server keeps it, with its appeal: reason and pictures, then the receipt.
/// One request at a time; an answer for another account or an earlier step is dropped.
struct L17ProjReviewSheet: View {
    let target: L17ProjReviewTarget
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @State private var load: CheinLoad<L17LiveAudit> = .loading
    @State private var busy = false
    @State private var step = 0
    @State private var composing = false
    @State private var reason = ""
    @State private var picked: [PhotosPickerItem] = []
    @State private var confirmedTick = 0

    private static let reasonLimit: Int = 500

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: L17Metric.inset) {
                    content
                }
                .padding(L17Metric.inset)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle(L17Copy("审核记录", "Review history").text(lang))
            .l17InlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L17Copy("关闭", "Close").text(lang)) { dismiss() }
                }
            }
        }
        .task(id: target.id) { await run(.read) }
        .sheet(isPresented: $composing) { compose }
        .onChange(of: picked) { _, items in ingest(items) }
        .cheinHaptic(.success, trigger: confirmedTick)
    }

    @ViewBuilder
    private var content: some View {
        switch load {
        case .loading:
            L17ProjListBones(rows: 2)
        case .failed, .empty:
            L17ProjStateBox.failure(L17Copy("审核记录没能加载", "Couldn't load the review history")) {
                Task { await run(.read) }
            }
        case .loaded(let audit):
            record(audit)
            appeal(audit)
        }
    }

    @ViewBuilder
    private func record(_ audit: L17LiveAudit) -> some View {
        if audit.rows.isEmpty {
            L17Text(L17Copy("暂无记录", "No records"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, L17Metric.stack)
        } else {
            L17ProjTimeline(items: audit.rows.map { (row: L17LiveAuditRow) -> L17ProjTimelineItem in
                L17ProjTimelineItem(tone: L17ProjReviewWords.tone(row), title: L17ProjReviewWords.title(row),
                                    detail: CheinCopy(zh: row.detail, en: row.detail))
            })
        }
    }

    @ViewBuilder
    private func appeal(_ audit: L17LiveAudit) -> some View {
        if let state = L17ProjReviewWords.appealState(audit.appealState) {
            HStack {
                L17Text(L17Copy("申诉", "Appeal"), style: .subhead, color: CheinColor.textSecondary)
                Spacer(minLength: L17Metric.stack)
                L17Text(state, style: .subhead, weight: .semibold)
            }
            .accessibilityElement(children: .combine)
        }
        if let note = L17ProjReviewWords.note(audit) {
            L17Text(note, style: .footnote, color: L17ProjReviewWords.isError(audit.note) ? CheinColor.destructive : CheinColor.textSecondary)
        }
        if case .imageFailed? = audit.note {
            CheinButton(L17Copy("知道了", "OK").text(lang), kind: .secondary, enabled: !busy, haptic: .light) {
                Task { await run(.dismissImageProblem) }
            }
        }
        if audit.pending {
            CheinButton(L17Copy("读取申诉结果", "Check appeal result").text(lang), kind: .secondary, enabled: !busy, haptic: .light) {
                Task { await run(.receipt) }
            }
        }
        if audit.canAppeal || audit.canAddImages {
            pictures(audit)
        }
        if audit.canAppeal {
            CheinButton(L17Copy("申诉", "Appeal").text(lang), enabled: !busy) {
                reason = L17ProjReview.data?.l17AppealReason(kind: target.kind, id: target.serverID, state: target.state) ?? ""
                composing = true
            }
            L17Text(L17Copy("每条内容只能申诉一次", "Each item can be appealed only once"), style: .caption, color: CheinColor.textTertiary)
        }
    }

    @ViewBuilder
    private func pictures(_ audit: L17LiveAudit) -> some View {
        if audit.attachments > 0 {
            L17Text(L17Copy("已添加 \(audit.attachments) 张图片", "\(cheinCount(audit.attachments, "picture", "pictures")) added"),
                    style: .footnote, color: CheinColor.textSecondary)
            if audit.canAppeal {
                ForEach(0..<audit.attachments, id: \.self) { (index: Int) in
                    Button(action: { Task { await run(.removeImage(index)) } }) {
                        L17Text(L17Copy("移除第 \(index + 1) 张", "Remove picture \(index + 1)"), style: .subhead, color: CheinColor.destructive)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                    .disabled(busy)
                }
            }
        }
        if audit.uploading {
            L17Text(L17Copy("图片上传中", "Uploading pictures"), style: .footnote, color: CheinColor.textSecondary)
        } else if audit.canAddImages, audit.imageSlots > 0 {
            PhotosPicker(selection: $picked, maxSelectionCount: audit.imageSlots, matching: .images) {
                L17Text(L17Copy("添加申诉图片", "Add appeal pictures"), style: .subhead, weight: .semibold)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L17PressStyle())
            .disabled(busy)
        }
    }

    private var reasonReady: Bool {
        let trimmed: String = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && trimmed.count <= Self.reasonLimit
    }

    private var compose: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    TextField(L17Copy("申诉理由", "Appeal reason").text(lang), text: $reason, axis: .vertical)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(4...12)
                        .padding(L17Metric.stack)
                        .frame(minHeight: CheinSpace.fieldHeight * 2, alignment: .topLeading)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                        .onChange(of: reason) { _, new in
                            if new.count > Self.reasonLimit { reason = String(new.prefix(Self.reasonLimit)) }
                        }
                    L17Text(L17Copy("\(reason.count)/\(Self.reasonLimit)", "\(reason.count)/\(Self.reasonLimit)"), style: .caption, color: CheinColor.textTertiary)
                        .monospacedDigit()
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(L17Metric.inset)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(L17Copy("申诉", "Appeal").text(lang))
            .l17InlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L17Copy("取消", "Cancel").text(lang)) { composing = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L17Copy("提交", "Submit").text(lang)) {
                        let text: String = reason
                        composing = false
                        Task { await run(.submit(reason: text)) }
                    }
                    .disabled(!reasonReady || busy)
                }
            }
        }
        .presentationDetents([.large])
    }

    private func ingest(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        picked = []
        Task { @MainActor in
            var images: [Data] = []
            for item in items {
                if let raw: Data = try? await item.loadTransferable(type: Data.self) { images.append(raw) }
            }
            await run(.addImages(images))
        }
    }

    private static func shows(_ load: CheinLoad<L17LiveAudit>) -> Bool {
        if case .loaded = load { return true }
        return false
    }

    /// One step at a time. The answer is kept only while it belongs to this sheet's step and account.
    private func run(_ next: L17LiveAppealStep) async {
        guard !busy, let data = L17ProjReview.data else { return }
        busy = true
        step += 1
        let stamp: Int = step
        let account: String? = L17Live.provider?.l17AccountKey
        // A first read (or a retry after a failed one) shows the bones; a later read keeps the record on screen.
        if case .read = next, !Self.shows(load) { load = .loading }
        let result: CheinLoad<L17LiveAudit> = await data.l17Review(kind: target.kind, id: target.serverID, state: target.state, step: next)
        busy = false
        guard stamp == step, account == L17Live.provider?.l17AccountKey else { return }
        if case .loaded(let audit) = result, audit.note == .confirmed, case .loaded(let before) = load, before.note != .confirmed {
            confirmedTick += 1
        }
        load = result
    }
}
