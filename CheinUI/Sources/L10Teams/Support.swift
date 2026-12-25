import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// Token gaps, nearest CheinDesign stand-in:
// - Invite code has no mono face: `.monospaced()` on `Font.chein`.
// - Captain badge is purple in the prototype: `CheinColor.accent`.
// - Hero, QR and stop photos have no size token: sums of `CheinSpace` / `CheinRadius`.
// - Dashed seat ring, tinted badge fills and blur radius are not tokens.
// - Page ground is a `surface → ground` gradient; CheinDesign has no blur radius.
// - Prototype photos are not in this package: initials and gradients stand in.

final class L10Session: ObservableObject {
    @Published var toast: String?
    @Published var undoLabel: String?
    @Published var haptic: CheinHaptic = .light
    @Published var hapticTick = 0
    var undo: (() -> Void)?
    var landing: [String: String] = [:]
    private var token = 0

    func say(_ text: String, undoLabel: String? = nil, undo: (() -> Void)? = nil) {
        toast = text
        self.undo = undo
        self.undoLabel = undoLabel
        token += 1
        let current = token
        let seconds = undo == nil ? 1.6 : CheinUndo.window
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard self.token == current else { return }
            self.toast = nil
            self.undo = nil
            self.undoLabel = nil
        }
    }

    func performUndo() {
        let restore = undo
        token += 1
        toast = nil
        undo = nil
        undoLabel = nil
        restore?()
        feel(.light)
    }

    func feel(_ name: CheinHaptic) {
        haptic = name
        hapticTick += 1
    }

    func say(_ copy: CheinCopy, _ lang: CheinLang) {
        say(copy.text(lang))
    }
}

struct L10Router {
    var openPage: (String, String) -> Void
    var back: () -> Void
    /// Push with the prototype's `data-params` (forwarded to `CheinRoutedPage` for other lanes).
    var openWithParams: ((String, String, [String: String]) -> Void)? = nil

    func to(_ pageID: String, state: String = "normal") {
        openPage(CheinLink.to(pageID), state)
    }

    func to(_ pageID: String, state: String = "normal", params: [String: String]) {
        if let openWithParams {
            openWithParams(CheinLink.to(pageID), state, params)
        } else {
            openPage(CheinLink.to(pageID), state)
        }
    }
}

private struct L10RouterKey: EnvironmentKey {
    static let defaultValue = L10Router(openPage: { _, _ in }, back: {})
}

private struct L10CloseKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

/// Finger-release springs and rubber-band tracking for this lane. Button motion stays on `CheinMotion`.
enum L10Feel {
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

    static func release(_ fallback: Animation, response: Double, dampingFraction: Double, velocity: CGFloat) -> Animation {
        velocity == 0 ? fallback : spring(response: response, dampingFraction: dampingFraction, velocity: velocity)
    }
}

extension EnvironmentValues {
    var l10Router: L10Router {
        get { self[L10RouterKey.self] }
        set { self[L10RouterKey.self] = newValue }
    }

    var l10Close: () -> Void {
        get { self[L10CloseKey.self] }
        set { self[L10CloseKey.self] = newValue }
    }
}

enum L10SheetKind {
    case sheet
    case cover
}

/// C/D native sheet. `above` is the next layer, presented from inside this sheet.
struct L10SheetChrome<Content: View, Above: View>: View {
    var kind: L10SheetKind = .sheet
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content
    @ViewBuilder var above: () -> Above

    var body: some View {
        CheinSheetHost(kind: kind == .cover ? .tall : .medium, onClose: onDismiss) {
            L10SheetCloser { content() }
                .overlay { above() }
        }
    }
}

extension L10SheetChrome where Above == EmptyView {
    init(kind: L10SheetKind = .sheet, onDismiss: @escaping () -> Void, @ViewBuilder content: @escaping () -> Content) {
        self.init(kind: kind, onDismiss: onDismiss, content: content, above: { EmptyView() })
    }
}

private struct L10SheetCloser<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        content().environment(\.l10Close, { dismiss() })
    }
}

/// A pile of native sheets, each presented from the one below; `above` sits on the top one.
struct L10SheetStack<Item: Identifiable, Content: View, Above: View>: View {
    let items: [Item]
    var depth = 0
    let kind: (Item) -> L10SheetKind
    let onDismiss: (Item) -> Void
    @ViewBuilder let content: (Item) -> Content
    @ViewBuilder let above: () -> Above

    var body: some View {
        if depth < items.count {
            let item = items[depth]
            L10SheetChrome(kind: kind(item), onDismiss: { onDismiss(item) }) {
                content(item)
            } above: {
                L10SheetStack(items: items, depth: depth + 1, kind: kind, onDismiss: onDismiss, content: content, above: above)
            }
        } else {
            above()
        }
    }
}

extension View {
    func l10Settle(index: Int = 0) -> some View {
        modifier(L10Settle(index: index))
    }

    func l10GlassIn() -> some View {
        modifier(L10GlassIn())
    }
}

private struct L10Settle: ViewModifier {
    var index: Int
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown ? 1 : 0.98)
            .offset(y: shown ? 0 : -CheinRadius.xs)
            .onAppear {
                Task { @MainActor in
                    if index > 0 {
                        try? await Task.sleep(nanoseconds: UInt64(index) * 60_000_000)
                    }
                    withAnimation(CheinMotion.push) { shown = true }
                }
            }
    }
}

private struct L10GlassIn: ViewModifier {
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown ? 1 : 0.96)
            .onAppear { withAnimation(CheinMotion.glass) { shown = true } }
    }
}

struct L10SheetButton<Label: View>: View {
    var action: () -> Void
    @ViewBuilder var label: () -> Label
    @Environment(\.l10Close) private var l10Close

    var body: some View {
        Button {
            action()
            l10Close()
        } label: {
            label()
        }
        .buttonStyle(L10Press())
    }
}

struct L10CloseOnRun: View {
    var title: String
    var kind: CheinButton.Kind = .primary
    var run: () -> Void
    @Environment(\.l10Close) private var l10Close

    var body: some View {
        CheinButton(title, kind: kind) {
            run()
            l10Close()
        }
    }
}

struct L10Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L10Text: View {
    @Environment(\.cheinLang) private var lang
    let copy: CheinCopy
    var style: CheinTextStyle = .body
    var weight: Font.Weight?
    var color: Color = CheinPaper.ink
    var alignment: TextAlignment = .leading

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .multilineTextAlignment(alignment)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct L10Badge: View {
    enum Tone { case neutral, ok, warn, danger, lead }

    let text: String
    var tone: Tone = .neutral

    var body: some View {
        Text(text)
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(color)
            .lineLimit(1)
            // Prototype .clubs-b-badge: 600 12px, padding 3px 9px, tone-tinted capsule.
            .padding(.horizontal, compact ? 6 : 9)
            .padding(.vertical, compact ? 1 : 3)
            .background(fill, in: Capsule())
            .fixedSize()
    }

    /// Smaller padding for the badge pinned under an avatar (prototype `padding:1px 6px`).
    var compact: Bool = false

    private var fill: Color {
        switch tone {
        case .neutral: CheinPaper.ink.opacity(0.1)
        case .ok: CheinColor.success.opacity(0.16)
        case .warn: CheinColor.warning.opacity(0.16)
        case .danger: CheinColor.destructive.opacity(0.16)
        // `.clubs-b-badge.lead` reads --r3-accent: the palette accent (no separate lead shade).
        case .lead: CheinColor.accent.opacity(0.16)
        }
    }

    private var color: Color {
        switch tone {
        case .neutral: CheinPaper.ink2
        case .ok: CheinColor.success
        case .warn: CheinColor.warning
        case .danger: CheinColor.destructive
        case .lead: CheinColor.accent
        }
    }
}

struct L10Avatar: View {
    let name: String
    var diameter: CGFloat = CheinSpace.cta
    /// Prototype picture path relative to `assets/` (e.g. `clubs-b/memoji-1.webp`); initial-letter disc when nil.
    var picture: String? = nil

    var body: some View {
        if let picture, picture.contains("://") {
            // A live member's picture from the server: the letter stands in while it loads, when it fails and for an
            // address a live row may not load.
            CheinRemotePicture(url: Self.remote(picture)) { (_: CheinPictureState) in
                L10Avatar(name: name, diameter: diameter)
            }
            .frame(width: diameter, height: diameter)
            .clipShape(Circle())
            .accessibilityHidden(true)
        } else if let picture {
            CheinPicture(picture)
                .frame(width: diameter, height: diameter)
                .background(CheinColor.secondaryFill)
                .clipShape(Circle())
                .accessibilityHidden(true)
        } else {
            Text(String(name.prefix(1)))
                .font(.chein(.body, weight: .semibold))
                .minimumScaleFactor(0.5)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(CheinPaper.ink)
                .frame(width: diameter, height: diameter)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
        }
    }
}

extension L10Avatar {
    /// A picture address a live row carries (https; DEBUG also a bundled file), else nil: a bundled path.
    static func remote(_ picture: String) -> URL? {
        guard picture.contains("://") else { return nil }
        return L10LiveURL.accepted(picture)
    }
}

/// The clubs-b fixture avatars (`B.AV` in proto/pages/clubs-b/00-shared.js), in prototype order.
enum L10Faces {
    static let all: [String] = [
        "clubs-b/memoji-1.webp",
        "clubs-b/memoji-2.webp",
        "clubs-b/memoji-3.webp",
        "avatar.jpg",
        "clubs-b/d_profile.webp"
    ]
    static let me = "avatar.jpg"
}

struct L10SectionTitle: View {
    let title: CheinCopy
    var trailing: CheinCopy?
    var trailingAction: (() -> Void)?
    /// Prototype `.group-title`: a small tertiary label, inset further than a section heading.
    var compact = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
            L10Text(
                copy: title,
                style: compact ? .subhead : .title3,
                weight: compact ? .semibold : .bold,
                color: compact ? CheinPaper.ink2 : CheinPaper.ink
            )
            Spacer(minLength: CheinRadius.xs)
            if let trailing {
                Button(action: { trailingAction?() }) {
                    L10Text(copy: trailing, style: .footnote, color: CheinPaper.ink2)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L10Press())
                .disabled(trailingAction == nil)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
        .padding(.bottom, compact ? CheinRadius.s : 0)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityAddTraits(trailingAction == nil ? [] : .isButton)
    }
}

struct L10Wrap: Layout {
    var spacing: CGFloat = CheinRadius.xs

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let width = bounded(proposal.width, subviews: subviews)
        var x: CGFloat = 0
        var y: CGFloat = 0
        var row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += row + spacing
                row = 0
            }
            row = max(row, size.height)
            x += size.width + spacing
        }
        return CGSize(width: width, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        let limit = bounded(bounds.width, subviews: subviews)
        var x = bounds.minX
        var y = bounds.minY
        var row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.minX + limit {
                x = bounds.minX
                y += row + spacing
                row = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
            row = max(row, size.height)
            x += size.width + spacing
        }
    }

    private func bounded(_ raw: CGFloat?, subviews: Subviews) -> CGFloat {
        if let raw, raw.isFinite, raw > 0 { return raw }
        return subviews.reduce(CGFloat(0)) { partial, view in
            partial + view.sizeThatFits(.unspecified).width + spacing
        }
    }
}

struct L10Card<Content: View>: View {
    var raised = false
    var radius = CheinRadius.card
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(raised ? CheinColor.secondaryFill : CheinPaper.card, in: CheinRadius.continuous(radius))
            .padding(.horizontal, CheinSpace.side)
    }
}

struct L10Foot: View {
    let copy: CheinCopy
    var tone: L10Badge.Tone = .neutral
    var align: TextAlignment = .leading
    /// `.group-foot` sits further in than a hint.
    var wide = false

    var body: some View {
        L10Text(copy: copy, style: .footnote, color: color, alignment: align)
            .padding(.horizontal, wide ? CheinSpace.side * 2 : CheinSpace.side)
            .padding(.top, CheinRadius.xs)
            .frame(maxWidth: .infinity, alignment: align == .center ? .center : .leading)
    }

    private var color: Color {
        switch tone {
        case .warn: CheinColor.warning
        case .danger: CheinColor.destructive
        case .ok: CheinColor.success
        default: CheinPaper.ink3
        }
    }
}

struct L10InlineError: View {
    let title: CheinCopy
    var detail: CheinCopy?
    var action: CheinCopy?
    var onAction: () -> Void = {}

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L10Text(copy: title, style: .body, weight: .semibold, color: CheinColor.destructive)
                if let detail {
                    L10Text(copy: detail, style: .footnote, color: CheinPaper.ink2)
                }
            }
            Spacer(minLength: CheinRadius.xs)
            if let action {
                Button {
                    taps += 1
                    onAction()
                } label: {
                    Text(action.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L10Press())
                .cheinHaptic(.light, trigger: taps)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }
}

/// The prototype stateBox (c7-kit-1219e `.state-box`): no card, an icon tile with two ring halos, a bold title,
/// an optional detail and one auto-width capsule action. Every empty / error / signed-out / no-permission state
/// of the lane renders through it, so they all share one look.
struct L10Status: View {
    let title: CheinCopy
    var detail: CheinCopy?
    var systemImage: String = "tray.fill"
    var primary: CheinCopy?
    var primaryKind: CheinButton.Kind = .primary
    /// Kept for the lane's few two-action outcomes (e.g. 队伍已创建); a state box itself carries one action.
    var secondary: CheinCopy?
    var busy = false
    var onPrimary: () -> Void = {}
    var onSecondary: () -> Void = {}

    var body: some View {
        VStack(spacing: CheinRadius.xs) {
            L10StateTile(systemImage: systemImage)
                .padding(.bottom, 10)
            L10Text(copy: title, style: .title3, weight: .bold, alignment: .center)
                .accessibilityAddTraits(.isHeader)
            if let detail, !detail.zh.trimmingCharacters(in: .whitespaces).isEmpty {
                L10Text(copy: detail, style: .subhead, color: CheinPaper.ink2, alignment: .center)
                    .frame(maxWidth: L10StateMetrics.detailWidth)
            }
            if let primary {
                L10StateButton(title: primary, kind: primaryKind, busy: busy, action: onPrimary)
                    .padding(.top, 14)
            }
            if let secondary {
                L10StateButton(title: secondary, kind: .secondary, action: onSecondary)
            }
        }
        .padding(.vertical, L10StateMetrics.inset)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, L10StateMetrics.inset)
    }
}

enum L10StateMetrics {
    /// `.state-box` margin-top and vertical padding.
    static let inset: CGFloat = 28
    static let tile: CGFloat = 64
    static let innerRing: CGFloat = 104
    static let outerRing: CGFloat = 148
    /// ~28 CJK characters at 15 pt.
    static let detailWidth: CGFloat = 300
}

/// 64 pt tile (radius 20, 160° neutral gradient, 0.5 pt inner hairline, soft drop shadow) inside two ring halos.
struct L10StateTile: View {
    let systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.chein(.title2, weight: .semibold))
            .foregroundStyle(CheinPaper.ink)
            .frame(width: L10StateMetrics.tile, height: L10StateMetrics.tile)
            .background {
                CheinRadius.continuous(20)
                    .fill(LinearGradient(
                        colors: [Color(white: 0.173), Color(white: 0.110)],
                        startPoint: UnitPoint(x: 0.33, y: 0.03),
                        endPoint: UnitPoint(x: 0.67, y: 0.97)
                    ))
                    .shadow(color: Color.black.opacity(0.4), radius: 12, x: 0, y: 8)
            }
            .overlay {
                CheinRadius.continuous(20)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5)
            }
            .background {
                Circle()
                    .stroke(Color.white.opacity(0.07), lineWidth: 1)
                    .frame(width: L10StateMetrics.innerRing, height: L10StateMetrics.innerRing)
            }
            .background {
                Circle()
                    .stroke(Color.white.opacity(0.035), lineWidth: 1)
                    .frame(width: L10StateMetrics.outerRing, height: L10StateMetrics.outerRing)
            }
            .accessibilityHidden(true)
    }
}

/// The state box's one action: a hug-content capsule (cream primary, or the quiet fill), 44 pt high, 22 pt sides.
struct L10StateButton: View {
    let title: CheinCopy
    var kind: CheinButton.Kind = .primary
    var busy = false
    var height: CGFloat = CheinHit.minimum
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.xs) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if busy {
                    ProgressView()
                        .tint(foreground)
                }
            }
            .foregroundStyle(foreground)
            .padding(.horizontal, 22)
            .frame(minHeight: height)
            .background(kind == .primary ? CheinPaper.primary : CheinColor.secondaryFill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(L10Press())
        .disabled(busy)
        .cheinHaptic(.light, trigger: taps)
    }

    private var foreground: Color {
        kind == .primary ? CheinPaper.onPrimary : CheinPaper.ink
    }
}

/// Prototype `ui.skeleton(kind)`: still blocks in the page's own shape (no shimmer, so Reduce Motion needs nothing).
struct L10Skeleton: View {
    var rows = 5
    /// `skeleton('detail')`: a full-bleed 260 pt block, then title, subtitle and two 120 pt cards.
    var detail = false

    var body: some View {
        Group {
            if detail {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    Rectangle()
                        .fill(CheinPaper.card)
                        .frame(height: 260)
                    VStack(alignment: .leading, spacing: CheinRadius.s) {
                        block(height: 28, fraction: 0.7)
                        block(height: 16, fraction: 0.5)
                        block(height: 120, fraction: 1)
                        block(height: 120, fraction: 1)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            } else {
                // `skeleton('list')`: a 112 × 70 thumb, then an 80 % and a 55 % line.
                VStack(spacing: CheinRadius.s) {
                    ForEach(0..<rows, id: \.self) { _ in
                        HStack(spacing: CheinRadius.s) {
                            CheinRadius.continuous(CheinRadius.s)
                                .fill(CheinPaper.card)
                                .frame(width: 112, height: 70)
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                block(height: 16, fraction: 0.8)
                                block(height: 12, fraction: 0.55)
                            }
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }

    private func block(height: CGFloat, fraction: CGFloat) -> some View {
        L10FractionWidth(fraction: fraction) {
            CheinRadius.continuous(CheinRadius.s)
                .fill(CheinPaper.card)
                .frame(height: height)
        }
    }
}

/// Lays its content out at `fraction` of the offered width, leading-aligned (a skeleton line's length).
struct L10FractionWidth: Layout {
    var fraction: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        let child = ProposedViewSize(width: width * fraction, height: proposal.height)
        let height = subviews.map { $0.sizeThatFits(child).height }.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let child = ProposedViewSize(width: bounds.width * fraction, height: bounds.height)
        for subview in subviews {
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: child)
        }
    }
}

struct L10Segment: View {
    let titles: [CheinCopy]
    @Binding var index: Int
    var teamStyle = false
    @Environment(\.cheinLang) private var lang
    @Namespace private var thumb

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { item in
                Button {
                    withAnimation(CheinMotion.glass) { index = item }
                } label: {
                    Text(titles[item].text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(teamStyle ? (index == item ? CheinPaper.ink : CheinPaper.ink3) : (index == item ? CheinPaper.onPrimary : CheinPaper.ink))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: teamStyle ? 36 : CheinHit.minimum)
                        .padding(.horizontal, teamStyle ? 4 : CheinRadius.xs)
                        .background {
                            if index == item {
                                // Prototype `.seg .thumb` / `.mt-seg .on`: one thumb slides between segments.
                                if teamStyle {
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(CheinPaper.raised)
                                        .matchedGeometryEffect(id: "thumb", in: thumb)
                                } else {
                                    Capsule()
                                        .fill(CheinPaper.primary)
                                        .matchedGeometryEffect(id: "thumb", in: thumb)
                                }
                            }
                        }
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L10Press())
                .accessibilityAddTraits(index == item ? .isSelected : [])
            }
        }
        .padding(.horizontal, teamStyle ? 3 : CheinRadius.xs)
        .padding(.vertical, teamStyle ? 0 : CheinRadius.xs)
        .background {
            // `.mt-seg`: 42 pt track (radius 14), 36 pt thumb with a 3 pt inset, inside the 44 pt hit area.
            if teamStyle {
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(CheinPaper.card)
                    .padding(.vertical, 1)
            } else {
                Capsule().fill(CheinColor.secondaryFill)
            }
        }
        .padding(.horizontal, teamStyle ? 20 : CheinSpace.side)
        .animation(CheinMotion.glass, value: index)
        .cheinHaptic(.selection, trigger: index)
    }
}

struct L10FormButton: View {
    let title: CheinCopy
    let isComplete: Bool
    let missing: CheinCopy
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var note: String?
    @State private var taps = 0

    var body: some View {
        VStack(spacing: CheinRadius.xs) {
            Button {
                taps += 1
                if isComplete {
                    note = nil
                    action()
                } else {
                    note = missing.text(lang)
                }
            } label: {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.onPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinPaper.primary, in: Capsule())
                    .opacity(isComplete ? 1 : 0.35)
            }
            .buttonStyle(L10Press())
            .cheinHaptic(.light, trigger: taps)
            if let note {
                Text(note)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct L10DangerButton: View {
    let title: String
    var busy = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            ZStack {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.destructive)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .tint(CheinColor.destructive)
                }
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.destructive.opacity(0.16), in: Capsule())
        }
        .buttonStyle(L10Press())
        .allowsHitTesting(!busy)
        .cheinHaptic(.light, trigger: taps)
    }
}

struct L10MiniButton: View {
    enum Kind { case plain, primary, danger }

    let title: String
    var kind: Kind = .plain
    var enabled = true
    var teamMini = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(foreground)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, teamMini ? 13 : CheinSpace.side)
                .frame(minHeight: teamMini ? 32 : CheinHit.minimum)
                .background(background, in: Capsule())
                .frame(minWidth: teamMini ? CheinHit.minimum : nil, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L10Press())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .cheinHaptic(.light, trigger: taps)
    }

    private var foreground: Color {
        switch kind {
        case .primary: CheinPaper.onPrimary
        case .danger: CheinColor.destructive
        case .plain: CheinPaper.ink
        }
    }

    private var background: Color {
        kind == .primary ? CheinPaper.primary : CheinColor.secondaryFill
    }
}

struct L10ShareButton: View {
    @Binding var shown: Bool
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            if let action {
                action()
            } else {
                shown = true
            }
        } label: {
            Image(systemName: "square.and.arrow.up")
                .font(.chein(.body, weight: .semibold))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L10Press())
        .foregroundStyle(CheinPaper.ink)
        .accessibilityLabel(Text(L10Word.share.text(lang)))
        .cheinHaptic(.light, trigger: taps)
    }
}

struct L10Scaffold<Content: View>: View {
    var title: CheinCopy?
    var share = false
    var bleeds = false
    var chrome = true
    /// Large page title stays in the body; the centred nav title appears after the page scrolls.
    var collapsesTitle = false
    /// Team 分享 opens the invite sheet from the prototype, not the generic share row.
    var onShare: (() -> Void)? = nil
    var teamPage = false
    var teamFooter: AnyView? = nil
    /// Trailing toolbar circles drawn instead of the share button (team detail: ＋ invite and ⋯).
    var trailing: AnyView? = nil
    @State private var teamHeight: CGFloat?
    @ViewBuilder var content: () -> Content

    @Environment(\.l10Router) private var router
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPushedPage) private var pushed
    @State private var showShare = false
    @State private var scrolled = false

    var body: some View {
        ZStack(alignment: .top) {
            if teamPage {
                CheinPaper.ground.ignoresSafeArea()
            } else {
                CheinPaper.ground.ignoresSafeArea()
                LinearGradient(
                    colors: [CheinPaper.card, CheinPaper.ground],
                    startPoint: .top,
                    endPoint: .center
                )
                .ignoresSafeArea()
            }

            if bleeds {
                ScrollView { content() }
                    .ignoresSafeArea(edges: .top)
            } else {
                VStack(spacing: 0) {
                    // A pushed page has the system bar (title, trailing, system back): no bar of its own.
                    if chrome && !pushed { bar.padding(.top, teamPage ? -6 : 0) }
                    ScrollView {
                        if collapsesTitle {
                            GeometryReader { proxy in
                                Color.clear.preference(
                                    key: L10ScrollY.self,
                                    value: proxy.frame(in: .named("l10scroll")).minY
                                )
                            }
                            .frame(height: 0)
                        }
                        if teamFooter != nil {
                            // .clubs-b-cta follows a short form and stays visible for long forms.
                            content()
                                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { teamHeight = $0 + (collapsesTitle ? CheinRadius.xs : 0) }
                        } else {
                            content()
                        }
                    }
                    .frame(maxHeight: teamFooter == nil ? nil : teamHeight)
                    .padding(.top, teamPage && !chrome ? -6 : 0)
                    .coordinateSpace(name: "l10scroll")
                    .onPreferenceChange(L10ScrollY.self) { y in
                        guard collapsesTitle else { return }
                        let next = y < -CheinRadius.s
                        if next != scrolled {
                            withAnimation(CheinMotion.push) { scrolled = next }
                        }
                    }
                    teamFooter
                }
            }
            if bleeds && chrome && !pushed {
                VStack(spacing: 0) {
                    bar
                    Spacer(minLength: 0)
                }
            }
        }
        // UI-STANDARD §4.1: pushed (`cheinPushedPage`) = the system navigation bar, its back and its edge swipe, and no
        // back drawn here; the first page of its stack (or one opened from a tab) keeps `CheinBackButton` in `bar`.
        // Never two backs, never none.
        .modifier(L10SystemBar(pushed: pushed, title: chrome && !bleeds ? title : nil, collapsesTitle: collapsesTitle,
                               scrolled: scrolled, trailing: pushed && chrome ? barTrailing : nil, extraTrailing: pushed ? trailingWithoutChrome : nil))
        .overlay {
            if showShare {
                L10SheetChrome(onDismiss: { showShare = false }) {
                    L10ShareSheet()
                }
            }
        }
    }

    private var bar: some View {
        HStack(spacing: CheinRadius.xs) {
            // Bare chevron on plain ground; glass disc only when the bar floats over hero imagery.
            CheinBackButton { router.back() }
                .background {
                    if bleeds { Circle().fill(.ultraThinMaterial) }
                }
            Spacer(minLength: CheinRadius.xs)
            if let title, !bleeds {
                L10Text(copy: title, style: .body, weight: .semibold, alignment: .center)
                    .opacity(!collapsesTitle || scrolled ? 1 : 0)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityHidden(collapsesTitle && !scrolled)
            }
            Spacer(minLength: CheinRadius.xs)
            if let trailing {
                trailing
            } else if share {
                L10ShareButton(shown: $showShare, action: onShare)
                    .background {
                        if bleeds || teamPage { Circle().fill(.ultraThinMaterial) }
                    }
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
        .padding(.horizontal, CheinRadius.xs)
    }

    /// The trailing items of `bar` for the system bar of a pushed page; nil when the page has none.
    private var barTrailing: AnyView? {
        if let trailing { return trailing }
        if share { return AnyView(L10ShareButton(shown: $showShare, action: onShare)) }
        return nil
    }

    /// A page that draws its own top row (`chrome: false`, 我的队伍) hands its trailing buttons over for the system bar.
    private var trailingWithoutChrome: AnyView? { chrome ? nil : trailing }
}

/// The system navigation bar of an L10 page. Pushed: shown, with the page's title (centred; a collapsing title appears
/// once the page scrolls) and trailing items; the system back and swipe are UIKit's. Not pushed: hidden, the page draws
/// its own bar with `CheinBackButton`.
private struct L10SystemBar: ViewModifier {
    let pushed: Bool
    let title: CheinCopy?
    let collapsesTitle: Bool
    let scrolled: Bool
    let trailing: AnyView?
    let extraTrailing: AnyView?
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        #if os(iOS)
        if pushed {
            content
                .toolbar {
                    if let title {
                        ToolbarItem(placement: .principal) {
                            Text(title.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                                .lineLimit(1)
                                .opacity(!collapsesTitle || scrolled ? 1 : 0)
                                .accessibilityAddTraits(.isHeader)
                                .accessibilityHidden(collapsesTitle && !scrolled)
                        }
                    }
                    if let item = trailing ?? extraTrailing {
                        ToolbarItem(placement: .topBarTrailing) { item }
                            .l10OwnGlass()
                    }
                }
                .navigationBarTitleDisplayMode(.inline)
                .cheinContentOwnsSystemBar()
        } else {
            content
                .toolbar(.hidden, for: .navigationBar)
                .cheinSystemSwipeBack(nil)
        }
        #else
        content
        #endif
    }
}

private extension ToolbarContent {
    /// The trailing buttons draw their own circles and capsules; iOS 26 would add a shared glass capsule behind them.
    @ToolbarContentBuilder
    func l10OwnGlass() -> some ToolbarContent {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}

struct L10SheetTitle: View {
    let title: CheinCopy
    @Environment(\.cheinLang) private var lang
    @Environment(\.l10Close) private var l10Close

    var body: some View {
        // Sheet header (kit D): Close in the leading (cancellation) position, the title centred between equal sides.
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            CheinRoundButton(systemName: "xmark", label: CheinCopy(zh: "关闭", en: "Close").text(lang)) { l10Close() }
            L10Text(copy: title, style: .body, weight: .semibold, alignment: .center)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            Color.clear
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, CheinRadius.xs)
        .padding(.top, CheinRadius.s)
    }
}

struct L10ShareTarget: Identifiable {
    let id: String
    let system: String
    let title: CheinCopy
    let outcome: CheinCopy
    let haptic: CheinHaptic
}

enum L10Share {
    static let targets: [L10ShareTarget] = [
        L10ShareTarget(id: "wechat", system: "bubble.left", title: L10Word.wechat, outcome: L10Word.sentWechat, haptic: .success),
        L10ShareTarget(id: "moments", system: "sparkles", title: L10Word.moments, outcome: L10Word.sharedMoments, haptic: .success),
        L10ShareTarget(id: "link", system: "link", title: L10Word.copyLink, outcome: L10Word.linkCopied, haptic: .success),
        L10ShareTarget(id: "poster", system: "camera", title: L10Word.poster, outcome: L10Word.posterReady, haptic: .medium),
        L10ShareTarget(id: "save", system: "square.and.arrow.down", title: L10Word.saveImage, outcome: L10Word.savedPhotos, haptic: .success)
    ]
}

struct L10ShareSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l10Close) private var l10Close
    @EnvironmentObject private var session: L10Session

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L10SheetTitle(title: L10Word.share)
            if !CheinData.samplesAllowed {
                // Release and live sessions: the system share sheet and a real copy; the toast-only targets stay in previews.
                L10LiveShareTargets()
                    .padding(.horizontal, CheinSpace.side)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        ForEach(L10Share.targets) { target in
                            Button {
                                session.feel(target.haptic)
                                session.say(target.outcome, lang)
                                dismiss()
                                l10Close()
                            } label: {
                                VStack(spacing: CheinRadius.xs) {
                                    Image(systemName: target.system)
                                        .font(.chein(.title3, weight: .semibold))
                                        .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                                    L10Text(copy: target.title, style: .caption, color: CheinPaper.ink2, alignment: .center)
                                        .frame(width: CheinSpace.rowHeight)
                                }
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(L10Press())
                            .accessibilityLabel(Text(target.title.text(lang)))
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinPaper.ground)
    }
}

/// The share every L10 sheet uses in Release and live sessions: the system share sheet with the app's own name and
/// link, and copy link only while there is a link; the copied message comes after the pasteboard was written.
struct L10LiveShareTargets: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l10Close) private var l10Close
    @EnvironmentObject private var session: L10Session

    var body: some View {
        let name = CheinCopy(zh: "城瘾", en: "Chein").text(lang)
        CheinShareTargets(title: name, text: name, link: CheinShareLink.link()) {
            session.feel(.success)
            session.say(CheinShareTargets.copied, lang)
            dismiss()
            l10Close()
        }
    }
}

struct L10InviteSheet: View {
    let code: String
    var onCopy: () -> Void
    var onLeave: () -> Void = {}
    @Binding var showsPoster: Bool

    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l10Close) private var l10Close
    @EnvironmentObject private var session: L10Session

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L10SheetTitle(title: L10Word.invite)
            VStack(alignment: .leading, spacing: 0) {
                // Prototype teamInvite: 120 pt `assets/fe-night.jpg` center/cover.
                CheinPicture("fe-night.jpg")
                    .frame(maxWidth: .infinity)
                    .frame(height: CheinSpace.rowHeight + CheinSpace.cta)
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    L10Text(copy: L10Word.comeTeam, style: .body, weight: .semibold)
                    L10Text(copy: L10Word.inviteWhen, style: .footnote, color: CheinPaper.ink2)
                    HStack(spacing: CheinRadius.s) {
                        L10Text(copy: L10Word.joinCodeLabel, style: .footnote, color: CheinPaper.ink2)
                        Text(code)
                            .font(.chein(.body, weight: .bold))
                            .monospaced()
                            .foregroundStyle(CheinPaper.ink)
                        Spacer(minLength: CheinRadius.xs)
                        // An empty code (Release and live sessions have no code here yet) would copy nothing.
                        if !code.isEmpty {
                            L10CopyChip(title: L10Word.copy, done: L10Word.copied) {
                                L10Pasteboard.copy(code)
                                onCopy()
                                session.say(L10Word.codeCopied, lang)
                            }
                        }
                    }
                }
                .padding(CheinSpace.side)
            }
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)

            if CheinData.samplesAllowed {
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    inviteAction("bubble.left", L10Word.wechat, L10Word.openingWechat, .light)
                    inviteAction("link", L10Word.copyLink, L10Word.linkCopied, .success)
                    inviteAction("camera", L10Word.poster, L10Word.posterReady, .medium)
                }
                .padding(.horizontal, CheinSpace.side)
            } else {
                // Release and live sessions: WeChat is not opened and the code is not a link, so the real share instead.
                L10LiveShareTargets()
                    .padding(.horizontal, CheinSpace.side)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinPaper.ground)
    }

    private func inviteAction(_ system: String, _ title: CheinCopy, _ outcome: CheinCopy, _ haptic: CheinHaptic) -> some View {
        Button {
            if title.zh == L10Word.poster.zh {
                session.feel(.light)
                showsPoster = true
                return
            }
            if title.zh == L10Word.copyLink.zh {
                L10Pasteboard.copy(code)
            }
            session.feel(haptic)
            session.say(outcome, lang)
            dismiss()
            l10Close()
        } label: {
            VStack(spacing: CheinRadius.xs) {
                Image(systemName: system)
                    .font(.chein(.title3, weight: .semibold))
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                L10Text(copy: title, style: .caption, color: CheinPaper.ink2, alignment: .center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L10Press())
    }
}

struct L10IconPrimaryButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: systemImage)
                    .font(.chein(.body, weight: .semibold))
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(CheinPaper.onPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinPaper.primary, in: Capsule())
        }
        .buttonStyle(L10Press())
        .cheinHaptic(.light, trigger: taps)
    }
}

struct L10CopyChip: View {
    let title: CheinCopy
    let done: CheinCopy
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var copied = false
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            copied = true
            action()
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_800_000_000)
                copied = false
            }
        } label: {
            HStack(spacing: CheinRadius.xs) {
                if copied {
                    Image(systemName: "checkmark")
                        .font(.chein(.caption, weight: .bold))
                }
                Text((copied ? done : title).text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(copied ? CheinColor.success : CheinPaper.ink)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L10Press())
        .cheinHaptic(.light, trigger: taps)
    }
}

struct L10DangerSheet: View {
    let title: CheinCopy
    var message: CheinCopy?
    var rows: [(String, CheinCopy)] = []
    let confirm: CheinCopy
    var alternate: CheinCopy?
    var alternateHint: CheinCopy?
    let onConfirm: () -> Void
    var onAlternate: (() -> Void)?
    /// Prototype `data-busy`: the confirm button spins ~0.9 s before the action runs.
    var busyFirst = false

    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l10Close) private var l10Close
    @State private var busy = false
    @State private var doneTick = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L10SheetTitle(title: title)
                if let message {
                    L10Text(copy: message, style: .subhead, color: CheinPaper.ink2, alignment: .center)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, CheinSpace.side)
                }
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        HStack(alignment: .top, spacing: CheinRadius.s) {
                            Image(systemName: row.0)
                                .font(.chein(.body))
                                .foregroundStyle(row.0 == "exclamationmark.triangle" ? CheinColor.destructive : CheinPaper.ink3)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            L10Text(copy: row.1, style: .subhead, color: CheinPaper.ink2)
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                VStack(spacing: CheinRadius.s) {
                    L10DangerButton(title: confirm.text(lang), busy: busy, action: {
                        guard busyFirst else {
                            onConfirm()
                            l10Close()
                            return
                        }
                        busy = true
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 900_000_000)
                            busy = false
                            doneTick += 1
                            onConfirm()
                            l10Close()
                        }
                    })
                    if let alternate, let onAlternate {
                        CheinButton(alternate.text(lang), kind: .secondary, action: onAlternate)
                        if let alternateHint {
                            L10Text(copy: alternateHint, style: .caption, color: CheinPaper.ink3, alignment: .center)
                        }
                    }
                    Button {
                        dismiss()
                        l10Close()
                    } label: {
                        L10Text(copy: L10Word.cancel, style: .body, color: CheinPaper.ink2, alignment: .center)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L10Press())
                }
                .padding(CheinSpace.side)
                .disabled(busy)
            }
        }
        .background(CheinPaper.ground)
        .cheinHaptic(.success, trigger: doneTick)
    }
}

struct L10Dialog: View {
    let title: CheinCopy
    var message: CheinCopy?
    let confirm: CheinCopy
    var cancel: CheinCopy = L10Word.cancel
    var danger = false
    let onConfirm: () -> Void
    let onCancel: () -> Void

    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinAlertHost(
            title.text(lang),
            message: message?.text(lang),
            actions: [CheinPopupAction(confirm.text(lang), role: danger ? .destructive : .standard, action: onConfirm)],
            cancel: cancel.text(lang),
            onClose: onCancel
        )
    }
}

struct L10ToastBar: View {
    let text: String
    var undo: String?
    var onUndo: () -> Void = {}

    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            Text(text)
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinRadius.xs)
            if let undo {
                Button(action: onUndo) {
                    Text(undo)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinPaper.onPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinPaper.primary, in: Capsule())
                }
                .buttonStyle(L10Press())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityElement(children: .combine)
    }
}

/// Prototype .clubs-b-row
enum L10TeamRow {
    static let minimumHeight: CGFloat = 64
    static let labelSpacing: CGFloat = 2
    static let verticalPadding: CGFloat = 11
}

struct L10ToggleRow: View {
    let title: CheinCopy
    var subtitle: CheinCopy?
    @Binding var isOn: Bool
    var locked = false
    var teamStyle = false
    var onChange: (Bool) -> Void = { _ in }

    var body: some View {
        Toggle(isOn: Binding(
            get: { isOn },
            set: { value in
                guard !locked else { return }
                isOn = value
                onChange(value)
            }
        )) {
            VStack(alignment: .leading, spacing: teamStyle ? L10TeamRow.labelSpacing : CheinRadius.xs) {
                L10Text(copy: title, style: teamStyle ? .subhead : .body, weight: teamStyle ? .medium : .semibold)
                if let subtitle {
                    L10Text(copy: subtitle, style: .footnote, color: CheinPaper.ink2)
                }
            }
            .padding(.vertical, teamStyle ? L10TeamRow.verticalPadding : 0)
        }
        .toggleStyle(.switch)
        .tint(CheinPaper.switchOn)
        .disabled(locked)
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: teamStyle ? L10TeamRow.minimumHeight : CheinSpace.rowHeight)
    }
}

private struct L10ScrollY: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

enum L10Pasteboard {
    static func copy(_ text: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }
}

struct L10PosterSheet: View {
    var onLeave: () -> Void = {}
    @Binding var showsShare: Bool

    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l10Close) private var l10Close
    @Environment(\.l10Router) private var router
    @EnvironmentObject private var session: L10Session
    @State private var style = 0
    @State private var saving = false
    @State private var risen = false

    /// The code, QR, invite offer and share targets are the sample team's; a live poster carries none of them.
    private var samples: Bool { CheinData.samplesAllowed }

    private var styles: [CheinCopy] {
        [
            CheinCopy(zh: "纸本", en: "On paper"),
            CheinCopy(zh: "夜色", en: "Dusk"),
            CheinCopy(zh: "印章", en: "Stamps")
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L10SheetTitle(title: CheinCopy(zh: "分享海报", en: "Share poster"))
                poster
                    .padding(.horizontal, CheinSpace.side)
                HStack(spacing: CheinRadius.s) {
                    ForEach(styles.indices, id: \.self) { index in
                        CheinChip(styles[index].text(lang), isOn: style == index) {
                            style = index
                            session.feel(index == 2 ? .heavy : .selection)
                        }
                        .accessibilityAddTraits(style == index ? .isSelected : [])
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                HStack(alignment: .top, spacing: CheinRadius.s) {
                    posterAct("square.and.arrow.down", CheinCopy(zh: "保存到相册", en: "Save to Photos"), saving) {
                        guard !saving else { return }
                        saving = true
                        Task { @MainActor in
                            let saved = await CheinPhotoSave.save(poster.environment(\.cheinLang, lang).frame(width: L10Layout.hero + CheinSpace.cta))
                            saving = false
                            if saved { session.feel(.success) }
                            session.say(saved ? CheinPhotoSave.saved : CheinPhotoSave.denied, lang)
                        }
                    }
                    if samples {
                        posterAct("square.and.arrow.up", CheinShareTargets.shareTo, false) {
                            showsShare = true
                        }
                    } else {
                        ShareLink(item: L10Word.comeTeam.text(lang)) {
                            posterLabel("square.and.arrow.up", CheinShareTargets.shareTo, false)
                        }
                        .buttonStyle(L10Press())
                    }
                    posterAct("pencil", CheinCopy(zh: "发到帖文", en: "Post to Posts"), false) {
                        dismiss()
                        l10Close()
                        onLeave()
                        router.to(CheinLink.to("post-compose"))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(CheinPaper.ground)
        .onAppear { session.feel(.heavy) }
    }

    private var poster: some View {
        let night = style == 1
        let ink = night ? CheinPaper.ink : CheinPaper.onPrimary
        let paper = night ? CheinPaper.ground : CheinPaper.primary
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack {
                L10Text(copy: CheinCopy(zh: "主题", en: "Themes"), style: .caption, weight: .semibold, color: night ? CheinPaper.onPrimary : CheinPaper.primary)
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.vertical, CheinRadius.xs)
                    .background(night ? CheinPaper.ink : CheinPaper.onPrimary, in: Capsule())
                Spacer(minLength: CheinRadius.xs)
                L10Text(copy: CheinCopy(zh: "城瘾 · CITY SEAL", en: "Chein · CITY SEAL"), style: .caption, color: ink.opacity(0.7))
            }
            L10Text(copy: L10Word.comeTeam, style: .title2, weight: .bold, color: ink)
            if samples {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    Image(systemName: "qrcode")
                        .font(.chein(.largeTitle))
                        .foregroundStyle(ink)
                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                        .accessibilityLabel(Text(CheinCopy(zh: "二维码 \(L10Word.teamCode)", en: "QR code \(L10Word.teamCode)").text(lang)))
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        Text(L10Word.teamCode)
                            .font(.chein(.body, weight: .bold))
                            .monospaced()
                            .foregroundStyle(ink)
                            .fixedSize(horizontal: false, vertical: true)
                        L10Text(
                            copy: CheinCopy(zh: "扫码查看主题，一起走一趟", en: "Scan to see the theme and walk it together"),
                            style: .caption,
                            color: ink.opacity(0.7)
                        )
                        L10Text(
                            copy: CheinCopy(zh: "探索者 邀请你 · 新人首单立减 10 元", en: "Explorer Invited by you · ¥10 off a new user's first order"),
                            style: .caption,
                            color: ink.opacity(0.6)
                        )
                    }
                    Text("印")
                        .font(.chein(.title3, weight: .heavy))
                        .foregroundStyle(ink)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .overlay(CheinRadius.continuous(CheinRadius.s).strokeBorder(ink))
                        .rotationEffect(.degrees(-12))
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(CheinSpace.side)
        .background(paper, in: CheinRadius.continuous(CheinRadius.card))
        .scaleEffect(risen ? 1 : 0.94)
        .offset(y: risen ? 0 : CheinSpace.side)
        .onAppear { withAnimation(CheinMotion.push) { risen = true } }
        .overlay {
            if style == 2 {
                CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinPaper.onPrimary)
                    .padding(CheinRadius.s)
            }
        }
    }

    private func posterAct(_ system: String, _ title: CheinCopy, _ busy: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            posterLabel(system, title, busy)
        }
        .buttonStyle(L10Press())
    }

    private func posterLabel(_ system: String, _ title: CheinCopy, _ busy: Bool) -> some View {
        VStack(spacing: CheinRadius.xs) {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
            L10Text(copy: title, style: .caption, alignment: .center)
        }
        .foregroundStyle(CheinPaper.ink)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
        .opacity(busy ? 0.5 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title.text(lang)))
    }

}

struct L10PosterShareSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.l10Close) private var l10Close
    @EnvironmentObject private var session: L10Session

    private var rows: [(CheinCopy, CheinCopy, CheinHaptic)] {
        [
            (L10Word.wechat, CheinCopy(zh: "已打开微信好友", en: "Opened WeChat friends"), .light),
            (L10Word.moments, CheinCopy(zh: "已打开朋友圈", en: "Opened Moments"), .light),
            (CheinCopy(zh: "小红书", en: "Xiaohongshu"), CheinCopy(zh: "已打开小红书", en: "Opened Xiaohongshu"), .light),
            (L10Word.copyLink, L10Word.linkCopied, .success)
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L10SheetTitle(title: CheinCopy(zh: "分享到", en: "Share to"))
            if !CheinData.samplesAllowed {
                // Release and live sessions: nothing below opens an app or copies a link, so the real share instead.
                L10LiveShareTargets()
                    .padding(.horizontal, CheinSpace.side)
            } else {
                ForEach(rows.indices, id: \.self) { index in
                    Button {
                        if rows[index].0.zh == L10Word.copyLink.zh {
                            L10Pasteboard.copy(L10Word.teamCode)
                        }
                        session.feel(rows[index].2)
                        session.say(rows[index].1, lang)
                        l10Close()
                    } label: {
                        L10Text(copy: rows[index].0, style: .body)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L10Press())
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinPaper.ground)
    }
}

enum L10Layout {
    static var hero: CGFloat {
        CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.fieldHeight + CheinSpace.cta
    }

    static var poster: CGFloat { CheinSpace.rowHeight + CheinSpace.cta }

    static var mark: CGFloat {
        CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.fieldHeight
    }

    static var playArt: CGFloat {
        CheinSpace.rowHeight + CheinSpace.fieldHeight + CheinSpace.cta
    }
}

enum L10Word {
    static let share = CheinCopy(zh: "分享", en: "Share")
    static let wechat = CheinCopy(zh: "微信好友", en: "WeChat friends")
    static let moments = CheinCopy(zh: "朋友圈", en: "Moments")
    static let copyLink = CheinCopy(zh: "复制链接", en: "Copy link")
    static let poster = CheinCopy(zh: "生成海报", en: "Create poster")
    static let saveImage = CheinCopy(zh: "保存图片", en: "Save image")
    static let sentWechat = CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend")
    static let sharedMoments = CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")
    static let linkCopied = CheinCopy(zh: "已复制链接", en: "Link copied")
    static let posterReady = CheinCopy(zh: "海报已生成，长按可保存", en: "Poster ready. Long-press to save")
    static let savedPhotos = CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
    static let openingWechat = CheinCopy(zh: "正在打开微信…", en: "Opening WeChat…")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let back = CheinCopy(zh: "返回", en: "Back")
    static let backPrevious = CheinCopy(zh: "返回上一页", en: "Back to previous page")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let reload = CheinCopy(zh: "重新加载", en: "Reload")
    static let copy = CheinCopy(zh: "复制", en: "Copy")
    static let copied = CheinCopy(zh: "已复制", en: "Copied")
    static let login = CheinCopy(zh: "登录", en: "Sign in")
    static let ok = CheinCopy(zh: "确定", en: "OK")
    static let invite = CheinCopy(zh: "邀请队友", en: "Invite teammates")
    static let comeTeam = CheinCopy(zh: "来和我一起组队出发", en: "Come team up with me")
    static let inviteWhen = CheinCopy(zh: "外滩夜行 · 霓虹拾光 · 12月13日 19:30", en: "Bund Night Walk · Neon Glow · Dec 13 19:30")
    static let joinCodeLabel = CheinCopy(zh: "加入码", en: "Join code")
    static let codeCopied = CheinCopy(zh: "邀请码已复制", en: "Invite code copied")
    static let teamCode = "TEAM-7K3Q-9M"
    static let topicName = CheinCopy(zh: "外滩夜行 · 霓虹拾光", en: "Bund Night Walk · Neon Glow")
    static let undo = CheinCopy(zh: "撤销", en: "Undo")
    static let deleted = CheinCopy(zh: "已删除", en: "Deleted")
    static let confirmDelete = CheinCopy(zh: "删除这条内容？", en: "Delete this?")
    static let confirmDeleteBody = CheinCopy(zh: "删除后其他人将看不到它。", en: "Other people won't see it after it's deleted.")
    static let delete = CheinCopy(zh: "删除", en: "Delete")
}
