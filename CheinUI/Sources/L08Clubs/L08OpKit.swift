import SwiftUI
import CheinDesign
import CheinAssets

// Helpers for the club owner tools (角色与权限 / 团核销码 / 群发通知 / 转让主理人 / AI 策划).
// Prototype: proto/pages/clubs-a/ops.js, zz-club3.js, zz-fix.js and the .clubs-a-* lane CSS in 00-shared.js.

/// `.clubs-a-rise`: fade in while lifting 14 pt on a spring, staggered by index (70 ms per step).
struct L08OpRise: ViewModifier {
    let index: Int
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : CheinRadius.s + 2)
            .onAppear {
                withAnimation(CheinMotion.push.delay(Double(index) * 0.07)) { shown = true }
            }
    }
}

extension View {
    func l08OpRise(_ index: Int = 0) -> some View { modifier(L08OpRise(index: index)) }
}

extension AnyTransition {
    /// `.clubs-a-insert` on the way in, `.clubs-a-leaving` on the way out.
    static var l08OpRow: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .offset(y: CheinRadius.s + 2)),
            removal: .opacity.combined(with: .offset(x: -(CheinSpace.titleToContent + CheinSpace.side)))
        )
    }
}

struct L08OpPressStyle: ButtonStyle {
    var scale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Monochrome initial avatar (no photos or emoji in the Swift lane).
struct L08OpAvatar: View {
    @Environment(\.cheinLang) private var lang
    let name: CheinCopy
    var size: CGFloat = CheinSpace.titleToContent + CheinRadius.xs
    /// Prototype avatar; when empty, the member fixture's own avatar (`A.members[].avatar`) is used.
    var path: String = ""

    private var resolved: String {
        if !path.isEmpty { return path }
        return L08Data.people.first { $0.name.zh == name.zh }?.avatar ?? ""
    }

    var body: some View {
        if resolved.isEmpty {
            Text(String(name.text(lang).prefix(1)))
                .font(.chein(size < CheinHit.minimum ? .footnote : .body, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .frame(width: size, height: size)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
        } else {
            L08Face(path: resolved, side: size)
        }
    }
}

enum L08OpTone {
    case plain
    case warn
    case red
}

/// `.clubs-a-mini`: a small grey capsule (never blue text) inside a 44 pt hit area.
struct L08OpMini: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var tone: L08OpTone = .plain
    var haptic: CheinHaptic = .selection
    var busy: Bool = false
    let action: () -> Void
    @State private var taps = 0

    private var ink: Color {
        switch tone {
        case .plain: return CheinPaper.ink
        case .warn: return CheinColor.warning
        case .red: return CheinColor.destructive
        }
    }

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            ZStack {
                Text(title.text(lang))
                    .font(.chein(.footnote, weight: .medium))
                    .foregroundStyle(ink)
                    .fixedSize()
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView().tint(CheinPaper.ink)
                }
            }
            .padding(.horizontal, CheinRadius.s)
            .frame(minHeight: CheinHit.minimum - CheinRadius.s)
            .background(CheinColor.secondaryFill, in: Capsule())
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08OpPressStyle())
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// White (primary) or grey (secondary) pill with an optional leading symbol and a busy spinner.
struct L08OpPill: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var symbol: String?
    var kind: CheinButton.Kind = .secondary
    var compact: Bool = false
    var ready: Bool = true
    var busy: Bool = false
    var haptic: CheinHaptic = .light
    /// `.btn.secondary` on the dark operator pages: the grey fill carries a 0.5 pt hairline.
    var outlined: Bool = false
    let action: () -> Void
    @State private var taps = 0
    @State private var blocked = 0

    private var ink: Color { kind == .primary ? CheinPaper.onPrimary : CheinPaper.ink }

    var body: some View {
        Button {
            guard !busy else { return }
            if ready { taps += 1 } else { blocked += 1 }
            action()
        } label: {
            ZStack {
                HStack(spacing: CheinRadius.xs) {
                    if let symbol {
                        Image(systemName: symbol).font(.chein(.subhead, weight: .semibold))
                    }
                    Text(title.text(lang))
                        .font(.chein(compact ? .subhead : .body, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.center)
                }
                .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView().tint(ink)
                }
            }
            .foregroundStyle(ink)
            .padding(.horizontal, compact ? CheinSpace.side : CheinSpace.side + CheinRadius.xs)
            .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? CheinHit.minimum : CheinSpace.cta)
            .background(kind == .primary ? CheinPaper.primary : CheinColor.secondaryFill, in: Capsule())
            .overlay(Capsule().strokeBorder(outlined && kind != .primary ? CheinPaper.ink3 : Color.clear, lineWidth: 0.5))
            .opacity(ready ? 1 : 0.38)
            .contentShape(Capsule())
        }
        .buttonStyle(L08OpPressStyle(scale: 0.97))
        .cheinHaptic(haptic, trigger: taps)
        .cheinHaptic(.light, trigger: blocked)
    }
}

/// `.state-box` (c7-kit "Empty State"): no card — a 64 pt rounded icon tile on two soft rings, 20 pt bold title,
/// 15 pt grey detail and an auto-width 44 pt pill. P.ui.error's 重新加载 spins 900 ms before the page comes back.
struct L08OpStateBox: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    var primary: CheinCopy?
    /// `btn secondary` instead of `btn primary` (e.g. 入会申请 empty 返回).
    var secondaryStyle: Bool = false
    /// zz-club3 club-transfer `done` draws the bare check icon without the `.ico` tile.
    var bare: Bool = false
    var busy: Bool = false
    var action: (() -> Void)?

    private var tile: CGFloat { CheinHit.minimum + CheinSpace.side + 4 }

    var body: some View {
        VStack(alignment: .center, spacing: CheinRadius.xs) {
            icon
            L08Text(copy: title, style: .title3, weight: .bold)
                .multilineTextAlignment(.center)
            if let detail {
                L08Text(copy: detail, style: .subhead, color: CheinPaper.ink3)
                    .multilineTextAlignment(.center)
            }
            if let primary, let action {
                L08OpPill(title: primary, kind: secondaryStyle ? .secondary : .primary, compact: true, busy: busy, haptic: .light, outlined: secondaryStyle, action: action)
                    .padding(.top, CheinRadius.s + 2 - CheinRadius.xs)
            }
        }
        .padding(.vertical, CheinRadius.l)
        .padding(.horizontal, CheinSpace.side + 4)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.l)
        .accessibilityElement(children: .contain)
        .l08OpRise()
    }

    @ViewBuilder private var icon: some View {
        if bare {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .accessibilityHidden(true)
        } else {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(width: tile, height: tile)
                .background(
                    LinearGradient(colors: [CheinPaper.raised, CheinPaper.card], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: CheinRadius.continuous(CheinRadius.card)
                )
                .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinPaper.ink.opacity(0.14), lineWidth: 0.5))
                // `.ico::before` / `::after`: rings 20 and 42 pt outside the tile; drawn behind, outside layout.
                .background {
                    ZStack {
                        Circle()
                            .stroke(CheinPaper.ink.opacity(0.07), lineWidth: 1)
                            .frame(width: tile + 40, height: tile + 40)
                        Circle()
                            .stroke(CheinPaper.ink.opacity(0.035), lineWidth: 1)
                            .frame(width: tile + 84, height: tile + 84)
                    }
                    .allowsHitTesting(false)
                }
                .padding(.bottom, CheinRadius.xs + 2)
                .padding(.top, CheinRadius.l - 4)
                .accessibilityHidden(true)
        }
    }
}

/// `A.inlineErr`: a red-tinted alert row (warn icon, bold title, detail) with an optional retry capsule.
struct L08OpInlineErr: View {
    let title: CheinCopy
    var detail: CheinCopy?
    var action: CheinCopy?
    var busy: Bool = false
    var onAction: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: CheinRadius.xs + 2) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                L08Text(copy: title, style: .footnote, weight: .bold, color: CheinColor.destructive)
                if let detail {
                    L08Text(copy: detail, style: .footnote, color: CheinColor.destructive.opacity(0.85))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let action, let onAction {
                L08OpMini(title: action, tone: .red, busy: busy, action: onAction)
                    .padding(.vertical, -CheinRadius.s)
            }
        }
        .padding(.horizontal, CheinRadius.s + 2)
        .padding(.vertical, CheinRadius.s)
        .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .l08OpRise()
    }
}

/// `.btn.danger`: a red-tinted full-width pill with red ink (not a solid red slab). Press is a light impact.
struct L08OpDangerPill: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.destructive.opacity(0.16), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(L08OpPressStyle(scale: 0.97))
        .cheinHaptic(.light, trigger: taps)
    }
}

/// `.cta` / `.clubs-a-bottom`: a sticky bottom bar fading from transparent into the ground at 40 %.
struct L08OpBottomBar<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: CheinRadius.xs) {
            content()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.l - CheinRadius.xs - 2)
        .padding(.bottom, CheinRadius.xs)
        .background(
            LinearGradient(
                stops: [
                    Gradient.Stop(color: CheinPaper.ground.opacity(0), location: 0),
                    Gradient.Stop(color: CheinPaper.ground, location: 0.4)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }
}

/// The prototype's push params for the owner tools. A caller sets these right before `session.open(...)`;
/// the page reads them once when it is created and clears them on appear.
enum L08OpLaunch {
    /// club-roles `params.member` (club-members › 权限): the zh name preselected under 选择成员.
    static var member: String = ""
    /// club-notify `params.activityId` (场次工具 › 通知本场成员): session notice mode.
    static var activity: Bool = false
    /// club-group-code `params.name` (活动 card › 出示团码): the session the code is for.
    static var codeName: CheinCopy?
    /// Live mode: a numeric `params.activityId` (session scope) for club-roles / club-notify; nil = club-wide.
    static var activityID: String?
}

/// `ui.skeleton('list')`: five rows of a thumbnail block plus two text bars, pulsing.
struct L08OpSkeleton: View {
    var rows: Int = 5
    @State private var dim = false

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<rows, id: \.self) { _ in
                HStack(spacing: CheinRadius.s) {
                    bar.frame(width: CheinSpace.rowHeight * 1.8, height: CheinSpace.rowHeight + CheinRadius.xs)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        bar.frame(height: CheinSpace.side)
                            .padding(.trailing, CheinSpace.side + CheinRadius.xs)
                        bar.frame(height: CheinRadius.s)
                            .padding(.trailing, CheinSpace.rowHeight + CheinSpace.side)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .opacity(dim ? 0.45 : 1)
        .onAppear {
            withAnimation(CheinMotion.sheet.speed(0.25).repeatForever(autoreverses: true)) { dim = true }
        }
        .accessibilityLabel(Text("Loading"))
    }

    private var bar: some View {
        RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
            .fill(CheinPaper.card)
    }
}

/// Deterministic 21×21 pseudo-QR (A.qr in 00-shared.js) so the code visibly changes on refresh.
struct L08OpQR: View {
    let seed: String

    var body: some View {
        let cells = L08OpQR.cells(seed)
        return Canvas { context, size in
            let unit = min(size.width, size.height) / 23
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(CheinPaper.primary))
            for (index, on) in cells.enumerated() where on {
                let x = CGFloat(index % 21 + 1) * unit
                let y = CGFloat(index / 21 + 1) * unit
                context.fill(Path(CGRect(x: x, y: y, width: unit + 0.5, height: unit + 0.5)), with: .color(CheinPaper.onPrimary))
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    static func cells(_ seed: String) -> [Bool] {
        var state: UInt32 = 0
        for scalar in seed.unicodeScalars {
            state = state &* 31 &+ scalar.value
        }
        var out: [Bool] = []
        out.reserveCapacity(441)
        for y in 0..<21 {
            for x in 0..<21 {
                let finder = (x < 7 && y < 7) || (x > 13 && y < 7) || (x < 7 && y > 13)
                if finder {
                    let fx = x > 13 ? x - 14 : x
                    let fy = y > 13 ? y - 14 : y
                    out.append(fx == 0 || fx == 6 || fy == 0 || fy == 6 || (fx > 1 && fx < 5 && fy > 1 && fy < 5))
                } else {
                    state = state &* 1103515245 &+ 12345
                    out.append(Double(state) / 4294967296 > 0.52)
                }
            }
        }
        return out
    }
}

/// `.clubs-a-aud` chip: outlined when off, white when on, 35 % when only available in session notices.
struct L08OpChip: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    let on: Bool
    var disabled: Bool = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .medium))
                .foregroundStyle(on ? CheinPaper.onPrimary : CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinRadius.s + 2)
                .frame(minHeight: CheinHit.minimum - CheinRadius.xs)
                .background(on ? CheinPaper.primary : CheinPaper.card, in: Capsule())
                .overlay(Capsule().strokeBorder(on ? Color.clear : CheinPaper.ink3, lineWidth: 0.5))
                .opacity(disabled ? 0.35 : 1)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L08OpPressStyle())
        .cheinHaptic(disabled ? .light : .selection, trigger: taps)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// `.group-title` on the owner tools: 15 pt semibold grey, inset to the row content (32 pt from the screen edge).
struct L08OpGroupTitle: View {
    let copy: CheinCopy
    var top: CGFloat = 0

    var body: some View {
        L08Text(copy: copy, style: .subhead, weight: .semibold, color: CheinPaper.ink2)
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.top, top)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Copy shared by the owner tools.
enum L08OpCopy {
    /// 12-19 round 3: no-permission / expired states lead back to the club (`data-push="club-detail"`).
    static let toClub = CheinCopy(zh: "回到俱乐部", en: "Back to the club")
}

/// `input[type=radio]` with `accent-color: var(--r3-accent)`: an accent ring with a centre dot when on,
/// a filled grey disc with a hairline when off. Purely visual — the row Button carries the selection.
struct L08OpRadio: View {
    let on: Bool
    var side: CGFloat = CheinRadius.l - CheinRadius.xs + 2

    var body: some View {
        ZStack {
            Circle()
                .fill(on ? Color.clear : CheinColor.secondaryFill)
            Circle()
                .strokeBorder(on ? CheinPaper.accent : CheinPaper.ink3.opacity(0.6), lineWidth: on ? 2 : 0.5)
            Circle()
                .fill(CheinPaper.accent)
                .frame(width: side * 0.55, height: side * 0.55)
                .scaleEffect(on ? 1 : 0.2)
                .opacity(on ? 1 : 0)
        }
        .frame(width: side, height: side)
        .animation(CheinMotion.press, value: on)
        .accessibilityHidden(true)
    }
}
