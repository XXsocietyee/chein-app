import SwiftUI
import CheinDesign

// G1C parity pass (UI-STANDARD-1220): small pieces shared by home-feed and merchant-intro that the A1 kit
// (CheinSealKit / CheinPaper) does not carry. Look from proto/integrated-1218 core/a1-skin-1219f.js.

/// `.a1-cuv` / `A1.error`: centred ink3 symbol, 20 pt bold title, 15 pt detail, one small capsule.
/// `palette` picks the side (player dark by default, merchant light on 成为商家).
struct G1CUnavailable: View {
    let symbol: String
    let title: String
    var detail: String? = nil
    var actionTitle: String? = nil
    var primary = true
    var busy = false
    var palette: CheinPalette = .player
    var action: (() -> Void)? = nil
    @State private var taps = 0

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.chein(.largeTitle))
                .foregroundStyle(palette.textTertiary)
                .padding(.bottom, 6)
                .accessibilityHidden(true)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.chein(.subhead))
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                Button {
                    guard !busy else { return }
                    taps += 1
                    action()
                } label: {
                    ZStack {
                        Text(actionTitle)
                            .font(.chein(.subhead, weight: .semibold))
                            .opacity(busy ? 0 : 1)
                        if busy {
                            ProgressView()
                                .controlSize(.small)
                                .tint(primary ? palette.primaryText : palette.textPrimary)
                        }
                    }
                    .foregroundStyle(primary ? palette.primaryText : palette.textPrimary)
                    .padding(.horizontal, 20)
                    .frame(minHeight: 40)
                    .background(primary ? palette.primaryFill : palette.secondaryButton, in: Capsule())
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Capsule())
                }
                .buttonStyle(CheinSealPressStyle())
                .cheinHaptic(.light, trigger: taps)
                .padding(.top, 8)
            }
        }
        .padding(.vertical, 56)
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }
}

/// `A1.skel`: warm placeholder blocks while a section loads (no shimmer under Reduce Motion).
struct G1CSkeletonBlock: View {
    var height: CGFloat
    var radius: CGFloat = CheinSealMetric.group
    var width: CGFloat? = nil
    var palette: CheinPalette = .player
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var dim = false

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(palette.surface)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .opacity(dim ? 0.55 : 1)
            .onAppear {
                guard !still else { return }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { dim = true }
            }
            .accessibilityHidden(true)
    }
}
