import CheinDesign
import SwiftUI

/// Prototype press feedback for tappable rows and cards (proto.css `:active` → scale .97 + brightness 1.12).
/// `OfficePressStyle` only scales, so the check-in and customer-detail cards use this one.
struct L09CheckinPressStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1)
            .brightness(configuration.isPressed ? 0.06 : 0)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

enum L09CheckinSkeletonKind {
    case cards
    case profile
}

/// Prototype `ui.skeleton('cards' | 'profile')` + the `clubs-b-hint` status line, with the shimmering `.sk` blocks.
struct L09CheckinSkeleton: View {
    let label: CheinCopy
    var kind: L09CheckinSkeletonKind = .cards
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            switch kind {
            case .cards:
                ForEach(0..<3, id: \.self) { _ in
                    block(height: CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.fieldHeight - CheinRadius.xs)
                }
            case .profile:
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    L09CheckinShimmer {
                        Circle().fill(CheinColor.surface)
                    }
                    .frame(width: CheinSpace.fieldHeight + CheinSpace.side, height: CheinSpace.fieldHeight + CheinSpace.side)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        GeometryReader { geo in
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                block(height: CheinSpace.titleToContent - CheinRadius.xs / 4)
                                    .frame(width: geo.size.width * 0.6)
                                block(height: CheinSpace.side - CheinRadius.xs / 4)
                                    .frame(width: geo.size.width * 0.4)
                            }
                        }
                        .frame(height: CheinSpace.titleToContent + CheinSpace.side + CheinRadius.xs)
                    }
                    .frame(maxWidth: .infinity)
                }
                block(height: CheinSpace.cta)
                block(height: CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.side)
            }
            OfficeText(copy: label, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinRadius.xs)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label.text(lang)))
        .accessibilityAddTraits(.updatesFrequently)
    }

    private func block(height: CGFloat) -> some View {
        return L09CheckinShimmer {
            CheinRadius.continuous(CheinRadius.s).fill(CheinColor.surface)
        }
        .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
    }
}

/// The `.sk` shimmer: a soft highlight that sweeps across the block (1.4 s loop in the prototype).
/// Reduce Motion keeps the block static.
struct L09CheckinShimmer<Block: View>: View {
    @ViewBuilder var shape: () -> Block
    @State private var sweep = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        shape()
            .overlay {
                GeometryReader { geo in
                    LinearGradient(
                        colors: [CheinColor.textPrimary.opacity(0), CheinColor.textPrimary.opacity(0.05), CheinColor.textPrimary.opacity(0)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geo.size.width * 0.6)
                    .offset(x: sweep ? geo.size.width : -geo.size.width * 0.6)
                }
                .mask { shape() }
                .allowsHitTesting(false)
                .opacity(reduceMotion ? 0 : 1)
            }
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.push.speed(0.3).repeatForever(autoreverses: false)) {
                    sweep = true
                }
            }
    }
}

/// Prototype `P.undoToast`: label + 撤销 for 4 s (CheinUndo.window). Destructive taps on these pages use it.
struct L09CheckinUndoBar: View {
    let label: CheinCopy
    let onUndo: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            OfficeText(copy: label, style: .footnote, weight: .semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                taps += 1
                onUndo()
            } label: {
                Text(CheinCopy(zh: "撤销", en: "Undo").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(L09CheckinPressStyle(pressedScale: 0.94))
            .cheinHaptic(.light, trigger: taps)
        }
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, CheinRadius.xs)
        .padding(.vertical, CheinRadius.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.sectionTop)
        .accessibilityElement(children: .contain)
    }
}
