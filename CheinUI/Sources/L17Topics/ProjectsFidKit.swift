import SwiftUI
import CheinDesign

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
                    L17ProjPill(title: title, kind: .secondary, wide: true)
                        .opacity(0.5)
                }
                .buttonStyle(L17PressStyle())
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

/// `.state-box`: icon in a raised circle, bold title, grey detail, one pill. Error retries are busy buttons.
struct L17ProjStateBox: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    var tone: Color = CheinColor.textSecondary
    var actionTitle: CheinCopy?
    var primary: Bool = true
    var busy: Bool = false
    var bordered: Bool = true
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: L17Metric.stack) {
            L17Icon(name: symbol, style: .title3, color: tone)
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                .background(CheinColor.surface, in: Circle())
            L17Text(title, style: .title3, weight: .bold, alignment: .center)
            if let detail {
                L17Text(detail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            }
            if let actionTitle, let action {
                if busy {
                    L17ProjBusyButton(action: action) { spinning in
                        L17ProjPill(title: actionTitle, kind: primary ? .primary : .secondary, busy: spinning)
                    }
                    .padding(.top, L17Metric.tight)
                } else {
                    Button(action: action) {
                        L17ProjPill(title: actionTitle, kind: primary ? .primary : .secondary)
                    }
                    .buttonStyle(L17PressStyle())
                    .padding(.top, L17Metric.tight)
                }
            }
        }
        .padding(.vertical, L17Metric.section)
        .padding(.horizontal, L17Metric.block)
        .frame(maxWidth: .infinity)
        .overlay {
            if bordered {
                CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.secondaryFill)
            }
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.vertical, L17Metric.block)
    }
}

extension L17ProjStateBox {
    /// `ui.error`: default detail and a busy 重试 that returns the page to normal.
    static func failure(
        _ title: CheinCopy,
        detail: CheinCopy = L17Copy("网络开小差了，请稍后重试", "Connection hiccup. Try again in a moment."),
        retry: CheinCopy = L17Copy("重试", "Retry"),
        primary: Bool = true,
        action: @escaping () -> Void
    ) -> L17ProjStateBox {
        L17ProjStateBox(
            symbol: "exclamationmark.triangle",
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

    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L17Metric.stack) {
            ForEach(0..<rows, id: \.self) { _ in
                HStack(spacing: L17Metric.stack) {
                    L17ProjBone(height: CheinSpace.rowHeight + L17Metric.tight)
                        .frame(width: CheinSpace.rowHeight * 2 - L17Metric.stack)
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17ProjBone(height: CheinRadius.m, fraction: 0.8)
                        L17ProjBone(height: L17Metric.stack, fraction: 0.55)
                    }
                }
            }
        }
        .padding(.horizontal, L17Metric.inset)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Copy("加载中", "Loading").text(lang)))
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

/// Underline tabs (`tt.tabs`): equal widths, hairline under the strip, the ink slides to the selection.
struct L17ProjTabStrip: View {
    let titles: [CheinCopy]
    @Binding var selection: Int

    @Namespace private var ink
    @State private var taps = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { index in
                Button(action: { pick(index) }) {
                    L17Text(
                        titles[index],
                        style: .subhead,
                        weight: .semibold,
                        color: selection == index ? CheinColor.textPrimary : CheinColor.textTertiary,
                        alignment: .center
                    )
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .overlay(alignment: .bottom) {
                        if selection == index {
                            Capsule()
                                .fill(CheinColor.textPrimary)
                                .frame(height: CheinRadius.xs / 4)
                                .padding(.horizontal, L17Metric.stack)
                                .matchedGeometryEffect(id: "l17-proj-ink", in: ink)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .accessibilityAddTraits(selection == index ? .isSelected : [])
            }
        }
        .background(alignment: .bottom) {
            Rectangle()
                .fill(CheinColor.secondaryFill)
                .frame(height: CheinRadius.xs / 8)
        }
        .cheinHaptic(.selection, trigger: taps)
    }

    private func pick(_ index: Int) {
        guard selection != index else { return }
        taps += 1
        withAnimation(reduceMotion ? nil : CheinMotion.push) { selection = index }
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
            CheinRadius.continuous(CheinRadius.card)
                .fill(CheinColor.destructive)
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

/// Chips that wrap from the leading edge (`flex-wrap`). `L17Ops` packs rows on the trailing edge instead.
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
