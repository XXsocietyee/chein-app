import SwiftUI
import CheinDesign
#if os(iOS)
import UIKit
#endif

/// Building blocks for the theme editor (publish-topic / project-edit), ported from
/// proto/pages/topic-template/publish-topic.js, dnd.js, native.js and proto.js.
/// Every colour, spacing, radius, motion and haptic comes from CheinDesign.

// MARK: - Haptics

/// Counts per haptic name, so one state value can drive every `cheinHaptic` trigger on the screen.
struct L18TopicEdBuzz: Equatable {
    private var counts: [CheinHaptic: Int] = [:]

    mutating func play(_ haptic: CheinHaptic) {
        counts[haptic, default: 0] += 1
    }

    func count(_ haptic: CheinHaptic) -> Int {
        counts[haptic] ?? 0
    }
}

extension View {
    func l18TopicBuzz(_ buzz: L18TopicEdBuzz) -> some View {
        self
            .cheinHaptic(.selection, trigger: buzz.count(.selection))
            .cheinHaptic(.light, trigger: buzz.count(.light))
            .cheinHaptic(.medium, trigger: buzz.count(.medium))
            .cheinHaptic(.rigid, trigger: buzz.count(.rigid))
            .cheinHaptic(.heavy, trigger: buzz.count(.heavy))
            .cheinHaptic(.success, trigger: buzz.count(.success))
            .cheinHaptic(.warning, trigger: buzz.count(.warning))
            .cheinHaptic(.error, trigger: buzz.count(.error))
    }

    /// proto.js `stagger`: the first ten cards rise in, 40 ms apart.
    func l18TopicRise(_ order: Int) -> some View {
        modifier(L18TopicEdRise(order: order))
    }
}

// MARK: - Motion

/// `.rise` from proto.css: opacity 0, 14 pt lower, scale 0.985 → rest, on a spring, staggered 40 ms.
struct L18TopicEdRise: ViewModifier {
    var order: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : CheinSpace.side)
            .scaleEffect(shown ? 1 : 0.985)
            .onAppear {
                guard !shown else { return }
                if reduceMotion || order > 9 {
                    shown = true
                } else {
                    withAnimation(CheinMotion.push.delay(0.04 * Double(order))) { shown = true }
                }
            }
    }
}

extension AnyTransition {
    /// `.topic-template-insert` (in: up 10 pt, scale 0.97) and `.topic-template-out` (out: left 24 pt, fade).
    static var l18TopicInsert: AnyTransition {
        .asymmetric(
            insertion: AnyTransition.opacity
                .combined(with: .offset(y: CheinRadius.s))
                .combined(with: .scale(scale: 0.97)),
            removal: AnyTransition.opacity.combined(with: .offset(x: -CheinSpace.titleToContent))
        )
    }

    /// Toasts and the undo pill rise from the bottom edge.
    static var l18TopicFloat: AnyTransition {
        AnyTransition.opacity.combined(with: .offset(y: CheinSpace.cta))
    }
}

// A button's built-in press competes with the enclosing stop's long press.
struct L18NodeTap: PrimitiveButtonStyle {
    #if os(iOS)
    @Environment(\.nodeHold) private var onHold
    #endif

    func makeBody(configuration: Configuration) -> some View {
        Group {
            #if os(iOS)
            if onHold != nil {
                configuration.label.overlay { L18NodeTouch(onTap: configuration.trigger) }
            } else {
                configuration.label.onTapGesture { configuration.trigger() }
            }
            #else
            configuration.label.onTapGesture { configuration.trigger() }
            #endif
        }
        .accessibilityRepresentation {
            Button { configuration.trigger() } label: { configuration.label }
                .buttonStyle(.plain)
        }
    }
}

/// Touch-down feedback used by cards and rows (`:active{transform:scale(.98)}`).
struct L18TopicEdPress: ButtonStyle {
    var scale: CGFloat = 0.98
    var dim = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(dim && configuration.isPressed ? 0.85 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Grouped-row highlight (`.topic-template-fabu-row:active{background:rgba(255,255,255,.05)}`).
struct L18TopicEdRowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? CheinColor.secondaryFill : Color.clear)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

// MARK: - Buttons

/// `.btn primary / secondary / danger` pills. Primary is white. A busy pill shows a spinner and ignores taps.
struct L18TopicEdPill: View {
    enum Kind { case primary, secondary, danger }

    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var icon: String? = nil
    var trailingIcon: String? = nil
    var kind: Kind = .secondary
    var small = false
    var grow = false
    var busy = false
    var dim = false
    var haptic: CheinHaptic? = nil
    var action: () -> Void
    @State private var taps = 0

    private var ink: Color {
        switch kind {
        case .primary: CheinColor.primaryText
        case .secondary, .danger: CheinColor.textPrimary
        }
    }

    private var fill: Color {
        switch kind {
        case .primary: CheinColor.primaryFill
        case .secondary: CheinColor.secondaryFill
        case .danger: CheinColor.destructive
        }
    }

    private var feel: CheinHaptic {
        if let haptic { return haptic }
        switch kind {
        case .primary: return .medium
        case .secondary: return .selection
        case .danger: return .warning
        }
    }

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.xs / 2) {
                if let icon {
                    Image(systemName: icon).font(.chein(small ? .footnote : .subhead, weight: .semibold))
                }
                Text(title.text(lang))
                    .font(.chein(small ? .footnote : .body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let trailingIcon {
                    Image(systemName: trailingIcon).font(.chein(.caption, weight: .bold))
                }
            }
            .opacity(busy ? 0 : 1)
            .overlay {
                if busy {
                    ProgressView().tint(ink)
                }
            }
            .foregroundStyle(ink)
            .padding(.horizontal, small ? CheinSpace.side : CheinSpace.titleToContent)
            .frame(maxWidth: grow ? .infinity : nil, minHeight: small ? CheinHit.minimum : CheinSpace.cta)
            .background(fill, in: Capsule())
            .opacity(dim ? 0.55 : 1)
            .contentShape(Capsule())
        }
        .buttonStyle(L18TopicEdPress(scale: 0.96, dim: true))
        .cheinHaptic(feel, trigger: taps)
        .accessibilityAddTraits(busy ? .updatesFrequently : [])
    }
}

/// `.topic-template-fabu-ib`: a 30 pt round icon button with a 44 pt hit area, pressing to 0.88.
struct L18TopicEdIcon: View {
    @Environment(\.cheinLang) private var lang
    var system: String
    var label: CheinCopy
    var tint: Color = CheinColor.textSecondary
    var disabled = false
    var nodeControl = false
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        let icon = Button {
            taps += 1
            action()
        } label: {
            Image(systemName: system)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: CheinSpace.titleToContent + CheinRadius.xs - 2, height: CheinSpace.titleToContent + CheinRadius.xs - 2)
                .background(CheinColor.secondaryFill, in: Circle())
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        Group {
            if nodeControl {
                icon.buttonStyle(L18NodeTap())
            } else {
                icon.buttonStyle(L18TopicEdPress(scale: 0.88))
            }
        }
        .disabled(disabled)
        .opacity(disabled ? 0.3 : 1)
        .accessibilityLabel(label.text(lang))
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// Glass ✕ / ✓ of the iOS 26 sheet header (`.tt-gx` / `.tt-gc`). The ✓ stays dim until the form is complete.
struct L18TopicEdGlass: View {
    @Environment(\.cheinLang) private var lang
    var confirm: Bool
    var system: String? = nil
    var label: CheinCopy
    var ready = true
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: system ?? (confirm ? "checkmark" : "xmark"))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(confirm ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background {
                    if confirm {
                        Circle().fill(CheinColor.primaryFill)
                    } else {
                        Circle().fill(.ultraThinMaterial)
                    }
                }
                .overlay(Circle().strokeBorder(CheinColor.textTertiary, lineWidth: 0.5))
                .opacity(ready ? 1 : 0.35)
        }
        .buttonStyle(L18TopicEdPress(scale: 0.88))
        .accessibilityLabel(label.text(lang))
        .cheinHaptic(confirm ? (ready ? .success : .warning) : .light, trigger: taps)
    }
}

// MARK: - Labels

struct L18TopicEdTag: View {
    enum Tone { case plain, ok, bad, warn }
    var copy: CheinCopy
    var icon: String? = nil
    var tone: Tone = .plain

    private var ink: Color {
        switch tone {
        case .plain: CheinColor.textSecondary
        case .ok: CheinColor.success
        case .bad: CheinColor.destructive
        case .warn: CheinColor.warning
        }
    }

    var body: some View {
        HStack(spacing: 3) {
            if let icon {
                Image(systemName: icon).font(.chein(.caption, weight: .bold))
            }
            L18Label(copy: copy, style: .caption, weight: .semibold, color: ink)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, CheinRadius.xs)
        .padding(.vertical, 3)
        .background(tone == .plain ? CheinColor.secondaryFill : ink.opacity(0.14), in: CheinRadius.continuous(CheinRadius.xs))
    }
}

/// Grouped-row icon square (`.ri`: 29 pt, 8 pt radius, grey).
struct L18TopicEdRowIcon: View {
    var system: String

    var body: some View {
        Image(systemName: system)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: CheinSpace.titleToContent + 5, height: CheinSpace.titleToContent + 5)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
            .accessibilityHidden(true)
    }
}

/// Hairline between grouped rows, inset past the row icon.
struct L18TopicEdSeparator: View {
    var inset: CGFloat = CheinSpace.side + CheinSpace.titleToContent + 5 + CheinRadius.s

    var body: some View {
        Rectangle()
            .fill(CheinColor.secondaryFill)
            .frame(height: 0.5)
            .padding(.leading, inset)
            .accessibilityHidden(true)
    }
}

// MARK: - States

/// `P.ui.stateBox`: centred icon circle, bold title, grey detail, one pill.
struct L18TopicEdStateBox: View {
    var icon: String
    var title: CheinCopy
    var detail: CheinCopy?
    var button: CheinCopy? = nil
    var busy = false
    var action: () -> Void = {}

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            Image(systemName: icon)
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.fieldHeight - 2, height: CheinSpace.fieldHeight - 2)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
            L18Label(copy: title, style: .title3, weight: .bold, align: .center)
            if let detail {
                L18Label(copy: detail, style: .subhead, color: CheinColor.textSecondary, align: .center)
            }
            if let button {
                L18TopicEdPill(title: button, kind: .primary, grow: true, busy: busy, action: action)
                    .padding(.top, CheinRadius.xs)
            }
        }
        .padding(.vertical, CheinSpace.sectionTop + CheinRadius.xs)
        .padding(.horizontal, CheinSpace.side + 4)
        .frame(maxWidth: .infinity)
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.top, CheinSpace.sectionTop + CheinRadius.s)
        .l18TopicRise(0)
    }
}

/// `.topic-template-fabu-result`: tinted icon circle, title, message, optional red "why" box, actions.
enum L18TopicEdTone { case ok, wait, bad }

/// The box under a result card's message: red only for an error, otherwise a neutral grey box.
enum L18TopicEdWhyLook: Equatable {
    case alarm
    case neutral

    static func of(_ tone: L18TopicEdTone) -> L18TopicEdWhyLook {
        tone == .bad ? .alarm : .neutral
    }

    var ink: Color {
        switch self {
        case .alarm: CheinColor.destructive
        case .neutral: CheinColor.textSecondary
        }
    }

    var fill: Color {
        switch self {
        case .alarm: CheinColor.destructive.opacity(0.12)
        case .neutral: CheinColor.secondaryFill
        }
    }
}

struct L18TopicEdResult<Actions: View>: View {
    var tone: L18TopicEdTone
    var title: CheinCopy
    var message: CheinCopy
    var why: CheinCopy? = nil
    @ViewBuilder var actions: () -> Actions

    private var ink: Color {
        switch tone {
        case .ok: CheinColor.success
        case .wait: CheinColor.warning
        case .bad: CheinColor.destructive
        }
    }

    private var icon: String {
        switch tone {
        case .ok: "checkmark"
        case .wait: "clock"
        case .bad: "exclamationmark.triangle.fill"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            Image(systemName: icon)
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(ink)
                .frame(width: CheinHit.minimum - 4, height: CheinHit.minimum - 4)
                .background(ink.opacity(0.16), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                L18Label(copy: title, style: .body, weight: .bold)
                L18Label(copy: message, style: .footnote, color: CheinColor.textSecondary)
                if let why {
                    let look: L18TopicEdWhyLook = L18TopicEdWhyLook.of(tone)
                    L18Label(copy: why, style: .footnote, color: look.ink)
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.vertical, CheinRadius.xs + 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(look.fill, in: CheinRadius.continuous(CheinRadius.s))
                        .padding(.top, 4)
                }
                L18Flow(spacing: CheinRadius.xs) {
                    actions()
                }
                .padding(.top, CheinRadius.s - 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(CheinSpace.side + 2)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
    }
}

/// `.banner` / `.banner.info`: an icon, one line of text, and an optional small pill.
struct L18TopicEdBanner<Trailing: View>: View {
    var icon: String
    var copy: CheinCopy
    var tint: Color = CheinColor.textPrimary
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap - 6) {
            Image(systemName: icon)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            L18Label(copy: copy, style: .footnote, weight: .medium)
                .frame(maxWidth: .infinity, alignment: .leading)
            trailing()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .background(tint.opacity(0.12), in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }
}

/// Loading skeleton shaped like the editor (title, details entry, two mode cards, cast row, two chapters).
struct L18TopicEdSkeleton: View {
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            bar(height: CheinHit.minimum - 4).frame(maxWidth: 220)
            bar(height: 72)
            HStack(spacing: CheinRadius.s) {
                bar(height: 141)
                bar(height: 141)
            }
            bar(height: CheinSpace.fieldHeight + 2)
            bar(height: CheinSpace.titleToContent).frame(maxWidth: 110).padding(.top, CheinRadius.xs + 2)
            bar(height: 180)
            bar(height: 180)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 6)
        .opacity(pulse ? 0.55 : 1)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(CheinMotion.glass.speed(0.25).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }

    private func bar(height: CGFloat) -> some View {
        CheinRadius.continuous(CheinRadius.s)
            .fill(CheinColor.surface)
            .frame(maxWidth: .infinity)
            .frame(height: height)
    }
}

// MARK: - Overlays

/// System alert (A) for proto.js `openDialog`.
struct L18TopicEdDialog: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var message: CheinCopy
    var confirm: CheinCopy
    var cancel: CheinCopy?
    var danger: Bool
    var onConfirm: () -> Void
    var onCancel: () -> Void

    var body: some View {
        CheinAlertHost(
            title.text(lang),
            message: message.text(lang),
            actions: [CheinPopupAction(confirm.text(lang), role: danger ? .destructive : .standard, action: onConfirm)],
            cancel: cancel?.text(lang),
            showsCancel: cancel != nil,
            onClose: onCancel
        )
    }
}

/// System action sheet (B) for proto.js `openActionSheet`.
struct L18TopicEdActionSheet: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy?
    var message: CheinCopy? = nil
    var items: [L18MenuItem]
    var onPick: (L18MenuItem) -> Void
    var onCancel: () -> Void

    var body: some View {
        CheinActionsHost(
            title?.text(lang),
            message: message?.text(lang),
            actions: items.map { item in
                CheinPopupAction(item.title.text(lang), role: item.destructive ? .destructive : .standard) { onPick(item) }
            },
            cancel: L18Copy.cancel.text(lang),
            onClose: onCancel
        )
    }
}

/// The floating "已删除 · 撤销" pill (dnd.js `showUndo`).
struct L18TopicEdUndoPill: View {
    var label: CheinCopy
    var onUndo: () -> Void

    var body: some View {
        HStack(spacing: CheinSpace.cardGap - 2) {
            L18Label(copy: label, style: .footnote, weight: .semibold)
            L18TopicEdPill(title: CheinCopy(zh: "撤销", en: "Undo"), kind: .secondary, small: true, haptic: .light, action: onUndo)
        }
        .padding(.leading, CheinSpace.side + 2)
        .padding(.trailing, CheinRadius.s)
        .padding(.vertical, CheinRadius.xs / 2)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(CheinColor.textTertiary, lineWidth: 0.5))
        .accessibilityElement(children: .contain)
    }
}

/// The drop target that slides up while something is lifted (dnd.js `.tt5-trash`).
struct L18TopicEdTrash: View {
    @Environment(\.cheinLang) private var lang
    var hot: Bool

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: "trash")
                .font(.chein(.title2, weight: .semibold))
                .scaleEffect(hot ? 1.25 : 1)
                .rotationEffect(.degrees(hot ? -8 : 0))
            L18Label(copy: CheinCopy(zh: "拖到这里删除", en: "Drag here to delete"), style: .caption, weight: .semibold, color: hot ? CheinColor.textPrimary : CheinColor.textSecondary)
        }
        .foregroundStyle(hot ? CheinColor.textPrimary : CheinColor.textSecondary)
        .frame(maxWidth: .infinity)
        .frame(height: L18TopicEdDnD.trayHeight)
        .background {
            if hot {
                CheinRadius.continuous(CheinRadius.l).fill(CheinColor.destructive.opacity(0.85))
            } else {
                CheinRadius.continuous(CheinRadius.l).fill(.ultraThinMaterial)
            }
        }
        .overlay(CheinRadius.continuous(CheinRadius.l).strokeBorder(CheinColor.textTertiary, lineWidth: 0.5))
        .animation(CheinMotion.pop, value: hot)
        .accessibilityHidden(true)
    }
}

// MARK: - Long-press drag to reorder / delete (dnd.js)

enum L18TopicEdDnD {
    /// `.tt5-trash{height:86px}`
    static let trayHeight: CGFloat = CheinSpace.rowHeight + CheinSpace.titleToContent
    /// `.tt5-trash{bottom:14px}`
    static let trayInset: CGFloat = CheinRadius.s
    /// `HOLD = 350`
    static let hold: Double = 0.35
    static let movementLimit: CGFloat = 8

    static func exceededTapSlop(dx: CGFloat, dy: CGFloat) -> Bool {
        max(abs(dx), abs(dy)) > movementLimit
    }
}

/// Slot frames live in a reference box so measuring them never re-renders the screen.
final class L18TopicEdFrames: @unchecked Sendable {
    var slots: [String: CGRect] = [:]
    var root: CGRect = .zero

    func key(_ group: String, _ index: Int) -> String {
        group + "#" + String(index)
    }
}

/// The item currently lifted: where it started, where it would land, and whether it is over the tray.
struct L18TopicEdDrag: Equatable {
    var group: String
    var id: String
    var from: Int
    var to: Int
    var mids: [CGFloat]
    var step: CGFloat
    var dx: CGFloat = 0
    var dy: CGFloat = 0
    var over = false
}

#if os(iOS)
private extension EnvironmentValues {
    @Entry var nodeHold: ((UIGestureRecognizer.State, CGPoint) -> Void)? = nil
}

// Both recognizers live on the same surface. Moving before the hold lets the scroll view win.
private struct L18NodeTouch: UIViewRepresentable {
    @Environment(\.nodeHold) private var onHold
    var onTap: (() -> Void)?

    private final class Tap: UITapGestureRecognizer {
        private var start = CGPoint.zero

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            start = touches.first?.location(in: nil) ?? .zero
            super.touchesBegan(touches, with: event)
        }

        private func withinTapRange(_ touches: Set<UITouch>) -> Bool {
            guard let point = touches.first?.location(in: nil) else { return false }
            return !L18TopicEdDnD.exceededTapSlop(dx: point.x - start.x, dy: point.y - start.y)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            guard withinTapRange(touches) else { state = .failed; return }
            super.touchesMoved(touches, with: event)
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            guard withinTapRange(touches) else { state = .failed; return }
            super.touchesEnded(touches, with: event)
        }
    }

    final class Surface: UIView {
        var onTap: (() -> Void)?
        var onHold: ((UIGestureRecognizer.State, CGPoint) -> Void)?

        @objc func tapped() { onTap?() }
        @objc func held(_ gesture: UILongPressGestureRecognizer) {
            onHold?(gesture.state, gesture.location(in: nil))
        }
    }

    func makeUIView(context: Context) -> Surface {
        let view = Surface()
        let hold = UILongPressGestureRecognizer(target: view, action: #selector(Surface.held(_:)))
        hold.minimumPressDuration = L18TopicEdDnD.hold
        hold.allowableMovement = L18TopicEdDnD.movementLimit
        view.addGestureRecognizer(hold)
        if onTap != nil {
            let tap = Tap(target: view, action: #selector(Surface.tapped))
            tap.require(toFail: hold)
            view.addGestureRecognizer(tap)
        }
        return view
    }

    func updateUIView(_ view: Surface, context: Context) {
        view.onTap = onTap
        view.onHold = onHold
    }
}
#endif

/// One position in a reorderable list. Text slots (`grab: false`) do not lift but still make room.
struct L18TopicEdSlot: ViewModifier {
    var group: String
    var index: Int
    var count: Int
    var id: String
    var grab: Bool
    /// An outer slot (a chapter card) waits a beat so an inner slot (a stop row) under the finger wins.
    var yields: Bool = false
    @Binding var drag: L18TopicEdDrag?
    var frames: L18TopicEdFrames
    var onDrop: (_ from: Int, _ to: Int, _ delete: Bool) -> Void
    @Environment(\.cheinLang) private var lang
    @State private var pressPoint: CGPoint = .zero
    @GestureState private var holding = false
    @State private var pending = false
    // The gesture may reset before onEnded. Keep the winning slot's geometry independent of the preview.
    @State private var origin: L18TopicEdDrag?

    private var lifted: Bool {
        drag?.group == group && drag?.id == id
    }

    private var shift: CGFloat {
        guard let drag, drag.group == group, drag.id != id else { return 0 }
        if drag.from < drag.to, index > drag.from, index <= drag.to { return -drag.step }
        if drag.from > drag.to, index < drag.from, index >= drag.to { return drag.step }
        return 0
    }

    func body(content: Content) -> some View {
        let slot = content
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear { frames.slots[frames.key(group, index)] = geo.frame(in: .global) }
                        .onChange(of: geo.frame(in: .global)) { _, frame in
                            frames.slots[frames.key(group, index)] = frame
                        }
                }
            )
            .scaleEffect(lifted ? 1.03 : 1)
            .shadow(color: CheinColor.ground.opacity(lifted ? 0.55 : 0), radius: lifted ? 22 : 0, x: 0, y: lifted ? 18 : 0)
            .offset(x: lifted ? (drag?.dx ?? 0) * 0.15 : 0, y: lifted ? (drag?.dy ?? 0) : shift)
            .zIndex(lifted ? 2 : 0)
            .animation(lifted ? nil : CheinMotion.pop, value: shift)
            .animation(CheinMotion.pop, value: lifted)

        let standard = slot.simultaneousGesture(gesture, including: grab ? .all : .subviews)
        Group {
            #if os(iOS)
            if grab, group.hasPrefix("node:") || yields {
                slot.background { L18NodeTouch() }
                    .environment(\.nodeHold, handleNodeHold)
            } else {
                standard
            }
            #else
            standard
            #endif
        }
        .onChange(of: holding) { _, now in
            if !now, lifted { withAnimation(CheinMotion.pop) { drag = nil } }
        }
        .accessibilityActions {
            if grab {
                if index > 0 {
                    Button(CheinCopy(zh: "上移", en: "Move up").text(lang)) { onDrop(index, index - 1, false) }
                }
                if index < count - 1 {
                    Button(CheinCopy(zh: "下移", en: "Move down").text(lang)) { onDrop(index, index + 1, false) }
                }
                Button(CheinCopy(zh: "删除", en: "Delete").text(lang)) { onDrop(index, index, true) }
            }
        }
    }

    #if os(iOS)
    private func handleNodeHold(_ state: UIGestureRecognizer.State, point: CGPoint) {
        switch state {
        case .began:
            guard grab, drag == nil else { return }
            pressPoint = point
            lift()
        case .changed, .ended:
            guard lifted else { return }
            let offset = CGSize(width: point.x - pressPoint.x, height: point.y - pressPoint.y)
            update(offset, y: point.y, ending: state == .ended)
        case .failed, .cancelled:
            origin = nil
            if lifted { withAnimation(CheinMotion.pop) { drag = nil } }
        default:
            break
        }
    }
    #endif

    private var gesture: some Gesture {
        LongPressGesture(minimumDuration: L18TopicEdDnD.hold, maximumDistance: L18TopicEdDnD.movementLimit)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .updating($holding) { value, state, _ in
                if case .second(true, _) = value { state = true }
            }
            .onChanged { value in
                if !lifted { origin = nil }
                guard case .second(true, let move) = value else { return }
                if !lifted {
                    guard drag == nil else { return }
                    if yields {
                        guard !pending else { return }
                        pending = true
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 40_000_000)
                            pending = false
                            if drag == nil, holding { lift() }
                        }
                        return
                    }
                    lift()
                }
                if let move { update(move.translation, y: move.location.y, ending: false) }
            }
            .onEnded { value in
                guard case .second(true, let move?) = value else { return }
                update(move.translation, y: move.location.y, ending: true)
            }
    }

    private func lift() {
        guard count > 0, index < count else { return }
        let rects = (0..<count).map { frames.slots[frames.key(group, $0)] ?? .zero }
        guard !group.hasPrefix("node:") || rects.allSatisfy({ !$0.isEmpty }) else { return }
        let gap: CGFloat = count > 1 ? max(0, rects[1].minY - rects[0].maxY) : CheinRadius.xs
        let start = L18TopicEdDrag(
            group: group,
            id: id,
            from: index,
            to: index,
            mids: rects.map(\.midY),
            step: rects[index].height + gap
        )
        origin = start
        drag = start
    }

    private func update(_ translation: CGSize, y: CGFloat, ending: Bool) {
        guard var current = origin, current.group == group, current.id == id,
              current.from == index, drag == nil || lifted else {
            if ending {
                origin = nil
                if lifted { drag = nil }
            }
            return
        }
        current.dx = translation.width
        current.dy = translation.height
        let trayTop = frames.root.maxY - L18TopicEdDnD.trayInset - L18TopicEdDnD.trayHeight
        current.over = frames.root.height > 0 && current.dy > CheinRadius.xs && y > trayTop - 10
        let mid = (current.mids.indices.contains(current.from) ? current.mids[current.from] : 0) + current.dy
        var target = current.from
        for (slot, centre) in current.mids.enumerated() {
            if slot < current.from && mid < centre { target = min(target, slot) }
            if slot > current.from && mid > centre { target = max(target, slot) }
        }
        current.to = current.over ? current.from : target
        guard ending else {
            drag = current
            return
        }
        origin = nil
        withAnimation(CheinMotion.pop) {
            drag = nil
            if current.over || current.from != current.to {
                onDrop(current.from, current.to, current.over)
            }
        }
    }
}

extension View {
    func l18TopicSlot(
        _ group: String,
        index: Int,
        count: Int,
        id: String,
        grab: Bool = true,
        yields: Bool = false,
        drag: Binding<L18TopicEdDrag?>,
        frames: L18TopicEdFrames,
        onDrop: @escaping (_ from: Int, _ to: Int, _ delete: Bool) -> Void
    ) -> some View {
        modifier(L18TopicEdSlot(group: group, index: index, count: count, id: id, grab: grab, yields: yields, drag: drag, frames: frames, onDrop: onDrop))
    }
}

/// Audio block waveform (28 bars, `6 + (i * 37) % 19` pt). Bars breathe while the clip previews.
struct L18TopicEdWave: View {
    var playing: Bool
    @State private var phase = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(0..<28, id: \.self) { index in
                Capsule()
                    .fill(playing ? CheinColor.textPrimary : CheinColor.textTertiary)
                    .frame(maxWidth: 4)
                    .frame(height: CGFloat(6 + (index * 37) % 19) * (playing && phase && index % 2 == 0 ? 0.6 : 1))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: 26)
        .clipped()
        .accessibilityHidden(true)
        .onChange(of: playing) { _, now in
            guard !reduceMotion else { return }
            if now {
                withAnimation(CheinMotion.pop.speed(0.5).repeatForever(autoreverses: true)) { phase = true }
            } else {
                withAnimation(CheinMotion.glass) { phase = false }
            }
        }
    }
}

// MARK: - 主题信息 (forms-1219g kit)

/// forms-1219g `W('publish-topic')`: 主题信息 — name, one-line intro, city, duration, price — on the form kit
/// (f-empty · f-focused · f-filled · f-error · f-loading). Each field checks itself after its first blur; 下一步 stays
/// disabled until the form is valid, then spins while the basics move into the editor's 故事流 step.
struct TopicBasicsForm: View {
    struct Values: Equatable {
        var name = ""
        var intro = ""
        var city: String?
        var hours = ""
        var minutes = ""
        var price = ""
    }

    var state: String
    var savingDraft: Bool
    var onNext: (Values) async -> Void
    var onDraft: (Values) -> Void
    @Environment(\.cheinLang) private var lang
    @State private var values: Values
    @State private var loading: Bool
    @State private var nextTick = 0
    @State private var cityPicking = false
    @State private var helpOpen = false
    @State private var priceTouched: Bool
    @FocusState private var nameFocused: Bool
    @FocusState private var priceFocused: Bool

    static let cities: [(CheinCopy, String)] = [
        (CheinCopy(zh: "上海", en: "Shanghai"), "沪"), (CheinCopy(zh: "北京", en: "Beijing"), "京"),
        (CheinCopy(zh: "杭州", en: "Hangzhou"), "浙"), (CheinCopy(zh: "苏州", en: "Suzhou"), "苏"),
        (CheinCopy(zh: "成都", en: "Chengdu"), "川"), (CheinCopy(zh: "广州", en: "Guangzhou"), "粤"),
        (CheinCopy(zh: "深圳", en: "Shenzhen"), "粤"), (CheinCopy(zh: "南京", en: "Nanjing"), "苏"),
        (CheinCopy(zh: "武汉", en: "Wuhan"), "鄂"), (CheinCopy(zh: "西安", en: "Xi’an"), "陕"),
        (CheinCopy(zh: "重庆", en: "Chongqing"), "渝"), (CheinCopy(zh: "厦门", en: "Xiamen"), "闽")
    ]

    static let nameRule = CheinFieldRule(minLength: 2, maxLength: 30)
    static let introRule = CheinFieldRule(maxLength: 120)
    static let digitsRule = CheinFieldRule(required: false, pattern: .digits)

    /// The prototype's per-state values (`st.v(filled, focused)`); f-error types a three-decimal price.
    static func seed(_ state: String) -> Values {
        switch state {
        case "f-focused":
            return Values(name: "外滩夜行")
        case "f-filled", "f-error", "f-loading":
            return Values(name: "外滩夜行 · 霓虹拾光", intro: "从外滩源走到苏河湾，8 站夜行解谜", city: "上海", hours: "2", minutes: "30", price: state == "f-error" ? "12.345" : "68")
        default:
            return Values()
        }
    }

    /// 票价: required, digits with at most two decimals (`re: 'amount'`).
    static func priceError(_ raw: String) -> CheinCopy? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { return CheinCopy(zh: "必填", en: "Required") }
        if value.range(of: "^\\d+(\\.\\d{1,2})?$", options: .regularExpression) != nil { return nil }
        if value.range(of: "^\\d+\\.\\d{3,}$", options: .regularExpression) != nil {
            return CheinCopy(zh: "最多两位小数", en: "Up to two decimal places")
        }
        return CheinCopy(zh: "金额格式不对", en: "Check the amount")
    }

    init(state: String, savingDraft: Bool, onNext: @escaping (Values) async -> Void, onDraft: @escaping (Values) -> Void) {
        self.state = state
        self.savingDraft = savingDraft
        self.onNext = onNext
        self.onDraft = onDraft
        _values = State(initialValue: Self.seed(state))
        _loading = State(initialValue: state == "f-loading")
        _priceTouched = State(initialValue: state == "f-error")
    }

    private var valid: Bool {
        Self.nameRule.isValid(values.name) && Self.introRule.isValid(values.intro) && values.city != nil
            && Self.digitsRule.isValid(values.hours) && Self.digitsRule.isValid(values.minutes) && Self.priceError(values.price) == nil
    }

    private var shownPriceError: String? {
        priceTouched ? Self.priceError(values.price)?.text(lang) : nil
    }

    private var cityLabel: String? {
        guard let city = values.city else { return nil }
        return Self.cities.first { $0.0.zh == city }?.0.text(lang) ?? city
    }

    var body: some View {
        CheinFormPage(CheinCopy(zh: "主题信息", en: "Theme details").text(lang), subtitle: CheinCopy(zh: "玩家在主题页看到的内容", en: "What players see on the theme page").text(lang)) {
            CheinTextField(CheinCopy(zh: "主题名称", en: "Theme name").text(lang), text: $values.name, limit: 30, rule: Self.nameRule, focus: $nameFocused)
            CheinTextField(CheinCopy(zh: "一句话介绍", en: "One-line intro").text(lang), text: $values.intro, limit: 120, rule: Self.introRule, multiline: true, submitLabel: .return)
            CheinPickerField(CheinCopy(zh: "城市", en: "City").text(lang), value: cityLabel) { cityPicking = true }
            CheinFormGroupTitle(CheinCopy(zh: "时长", en: "Duration").text(lang))
            CheinSplitFields {
                CheinTextField(CheinCopy(zh: "小时", en: "Hours").text(lang), text: $values.hours, rule: Self.digitsRule, keyboard: .number, compact: true)
                CheinTextField(CheinCopy(zh: "分钟", en: "Minutes").text(lang), text: $values.minutes, rule: Self.digitsRule, keyboard: .number, compact: true)
            }
            CheinTextField(
                CheinCopy(zh: "票价", en: "Price").text(lang),
                text: $values.price,
                helper: CheinCopy(zh: "填 0 为免费", en: "Enter 0 for free").text(lang),
                error: shownPriceError,
                prefix: "¥",
                keyboard: .decimal,
                submitLabel: .done,
                focus: $priceFocused
            )
        } dock: {
            CheinCapsuleButton(CheinCopy(zh: "下一步", en: "Next").text(lang), isLoading: loading) { next() }
                .disabled(!valid)
            // The reference keeps 存草稿 at full strength while 下一步 spins; it waits for the hand-off.
            CheinCapsuleButton(CheinCopy(zh: "存草稿", en: "Save draft").text(lang), kind: .secondary, isLoading: savingDraft, haptic: .light) {
                if !loading { onDraft(values) }
            }
        }
        .toolbar {
            ToolbarItem(placement: .l18Trail) {
                L18IconButton(system: "questionmark.circle", label: CheinCopy(zh: "帮助", en: "Help")) { helpOpen = true }
            }
        }
        .sheet(isPresented: $cityPicking) {
            CheinSearchSheet(
                title: CheinCopy(zh: "选择城市", en: "Choose a city").text(lang),
                options: Self.cities.map { CheinPickerOption(id: $0.0.zh, title: $0.0.text(lang), code: $0.1) },
                selectedID: values.city
            ) { option in
                values.city = option.id
            }
        }
        .cheinInfoSheet(
            isPresented: $helpOpen,
            title: CheinCopy(zh: "发布须知", en: "Before you publish").text(lang),
            message: CheinCopy(zh: "主题提交后 24 小时内审核；票价为 0 时玩家可以直接报名。", en: "Themes are reviewed within 24 hours of submission. With a price of 0, players can sign up directly.").text(lang),
            button: CheinCopy(zh: "知道了", en: "Got it").text(lang)
        )
        .onChange(of: priceFocused) { _, now in
            if !now, !values.price.isEmpty { priceTouched = true }
        }
        .onAppear {
            guard state == "f-focused" else { return }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 350_000_000)
                nameFocused = true
            }
        }
        .task(id: nextTick) {
            // The seeded f-loading only shows the spinner; a tap on 下一步 runs the hand-off.
            guard nextTick > 0, loading else { return }
            await onNext(values)
            loading = false
        }
    }

    private func next() {
        priceTouched = true
        guard valid, !loading else { return }
        nameFocused = false
        priceFocused = false
        loading = true
        nextTick += 1
    }
}
