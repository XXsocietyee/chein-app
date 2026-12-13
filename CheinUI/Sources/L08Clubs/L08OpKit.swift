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
                .foregroundStyle(CheinColor.textPrimary)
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
        case .plain: return CheinColor.textPrimary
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
                    ProgressView().tint(CheinColor.textPrimary)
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
    var haptic: CheinHaptic = .medium
    let action: () -> Void
    @State private var taps = 0
    @State private var blocked = 0

    private var ink: Color { kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary }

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
            .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .opacity(ready ? 1 : 0.38)
            .contentShape(Capsule())
        }
        .buttonStyle(L08OpPressStyle(scale: 0.97))
        .cheinHaptic(haptic, trigger: taps)
        .cheinHaptic(.warning, trigger: blocked)
    }
}

/// `.state-box` with a busy primary (P.ui.error: 重新加载 spins 900 ms before the page comes back).
struct L08OpStateBox: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    var primary: CheinCopy?
    var busy: Bool = false
    var action: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.surface, in: Circle())
            L08Text(copy: title, style: .title2, weight: .bold)
            if let detail {
                L08Text(copy: detail, style: .body, color: CheinColor.textSecondary)
            }
            if let primary, let action {
                L08OpPill(title: primary, kind: .primary, busy: busy, action: action)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .l08OpRise()
    }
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
            .fill(CheinColor.surface)
    }
}

/// Deterministic 21×21 pseudo-QR (A.qr in 00-shared.js) so the code visibly changes on refresh.
struct L08OpQR: View {
    let seed: String

    var body: some View {
        let cells = L08OpQR.cells(seed)
        return Canvas { context, size in
            let unit = min(size.width, size.height) / 23
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(CheinColor.primaryFill))
            for (index, on) in cells.enumerated() where on {
                let x = CGFloat(index % 21 + 1) * unit
                let y = CGFloat(index / 21 + 1) * unit
                context.fill(Path(CGRect(x: x, y: y, width: unit + 0.5, height: unit + 0.5)), with: .color(CheinColor.primaryText))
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
                .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinRadius.s + 2)
                .frame(minHeight: CheinHit.minimum - CheinRadius.xs)
                .background(on ? CheinColor.primaryFill : CheinColor.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(on ? Color.clear : CheinColor.textTertiary, lineWidth: 0.5))
                .opacity(disabled ? 0.35 : 1)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L08OpPressStyle())
        .cheinHaptic(disabled ? .warning : .selection, trigger: taps)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
