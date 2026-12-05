import SwiftUI

/// Skeleton variants matching real page/card/metric/timeline geometry (`--cy-color-skeleton-base` / `--highlight`).
public enum CYSkeletonVariant: Sendable, Hashable {
    case row
    case card
    case feedCard
    case mapCard
    case merchantMetric
    case routeTimeline
    case formSection
    case detail
    case ticket
    /// k60-states r3 F12: a chat / message thread (incoming bubbles with an avatar, outgoing bubbles on the trailing side).
    case conversation
}

/// k60-states r3 (P42): loading is the page's own skeleton, never a spinner, logo or lone icon. Each variant draws
/// the layout it stands in for (rows with an avatar circle, a cover card, a metric grid, a timeline…) with system
/// `.redacted(reason: .placeholder)` text and semantic fill shapes, so it scales with Dynamic Type and follows dark
/// mode. One slow, low-contrast light sweeps across it (`cySkeletonShimmer`); under Reduce Motion it is static.
/// The page's loading words stay as the VoiceOver label.
public struct CYSkeleton: View {
    private let variant: CYSkeletonVariant
    private let label: Text

    /// `label` is the page's own loading words (default 加载中…); read by VoiceOver for the whole placeholder.
    public init(variant: CYSkeletonVariant = .row, label: LocalizedStringKey = "accountCollection.loading") {
        self.variant = variant
        self.label = Text(label)
    }

    /// k60-states r3: for pages whose loading words live in their own string table (e.g. `InvoiceLaunchUI`).
    public init(variant: CYSkeletonVariant = .row, labelText: Text) {
        self.variant = variant
        self.label = labelText
    }

    public var body: some View {
        CYSkeletonShapes(variant: variant)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, CYSpacing.sm)
            .redacted(reason: .placeholder)
            .cySkeletonShimmer()
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityAddTraits(.updatesFrequently)
    }
}

/// The placeholder geometry per variant. Text lines carry the real text styles so heights follow Dynamic Type.
struct CYSkeletonShapes: View {
    let variant: CYSkeletonVariant
    @ScaledMetric(relativeTo: .body) private var avatar: CGFloat = 40

    var body: some View {
        switch variant {
        case .row, .formSection:
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                ForEach(0..<3, id: \.self) { _ in rowLine }
            }
        case .card, .feedCard, .mapCard, .ticket:
            VStack(alignment: .leading, spacing: CYSpacing.lg) {
                ForEach(0..<2, id: \.self) { _ in cardBlock }
            }
        case .merchantMetric:
            LazyVGrid(columns: [GridItem(.flexible(), spacing: CYSpacing.md), GridItem(.flexible(), spacing: CYSpacing.md)], spacing: CYSpacing.md) {
                ForEach(0..<4, id: \.self) { _ in metricBlock }
            }
        case .routeTimeline:
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                ForEach(0..<4, id: \.self) { _ in timelineLine }
            }
        case .detail:
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                cover
                line(.title2, "Placeholder title text")
                line(.subheadline, "Placeholder detail line text here")
                line(.body, "Placeholder body text that fills the line")
                line(.body, "Placeholder body text")
            }
        case .conversation:
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                ForEach(0..<4, id: \.self) { index in bubbleLine(outgoing: index % 2 == 1) }
            }
        }
    }

    private func bubbleLine(outgoing: Bool) -> some View {
        HStack(alignment: .bottom, spacing: CYSpacing.sm) {
            if outgoing {
                Spacer(minLength: avatar)
            } else {
                Circle()
                    .fill(Color(uiColor: .tertiarySystemFill))
                    .frame(width: avatar, height: avatar)
            }
            line(.body, outgoing ? "Placeholder reply" : "Placeholder message text")
                .padding(.horizontal, CYSpacing.md)
                .padding(.vertical, CYSpacing.sm)
                .background(Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: CYRadius.bubble, style: .continuous))
            if !outgoing {
                Spacer(minLength: avatar)
            }
        }
    }

    private var rowLine: some View {
        HStack(alignment: .center, spacing: CYSpacing.md) {
            Circle()
                .fill(Color(uiColor: .tertiarySystemFill))
                .frame(width: avatar, height: avatar)
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                line(.headline, "Placeholder title")
                line(.subheadline, "Placeholder subtitle text")
            }
        }
    }

    private var cardBlock: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            cover
            line(.headline, "Placeholder card title")
            line(.footnote, "Placeholder meta line")
        }
    }

    private var metricBlock: some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            line(.title2, "0000")
            line(.footnote, "Placeholder")
        }
        .padding(CYSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
    }

    private var timelineLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: CYSpacing.md) {
            Circle()
                .fill(Color(uiColor: .tertiarySystemFill))
                .frame(width: CYSpacing.md, height: CYSpacing.md)
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                line(.subheadline, "Placeholder stop name")
                line(.caption, "Placeholder time")
            }
        }
    }

    private var cover: some View {
        RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous)
            .fill(Color(uiColor: .tertiarySystemFill))
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .frame(maxWidth: .infinity)
    }

    private func line(_ font: Font, _ placeholder: String) -> some View {
        Text(verbatim: placeholder)
            .font(font)
            .lineLimit(1)
    }
}

// MARK: - Shimmer

/// The one skeleton sweep: a soft band of light travels leading to trailing across the placeholder shapes, at the
/// shared `CYMotion.shimmer` speed, clipped to the shapes themselves. It moves by `offset` only (never layout), runs
/// only while the skeleton is on screen (stopped in `onDisappear`), and is not drawn under Reduce Motion.
private struct CYSkeletonShimmer: ViewModifier {
    @QuestifyReduceMotion private var reduceMotion

    func body(content: Content) -> some View {
        content.overlay {
            if !reduceMotion {
                CYSkeletonShimmerBand()
                    .mask { content }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}

private struct CYSkeletonShimmerBand: View {
    private static let restPhase: CGFloat = -0.5
    @State private var phase: CGFloat = CYSkeletonShimmerBand.restPhase
    @Environment(\.colorScheme) private var colorScheme

    /// Low contrast on purpose: the band only lifts the placeholder fill a little.
    private var highlight: Color { Color.white.opacity(colorScheme == .dark ? 0.10 : 0.45) }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            LinearGradient(colors: [.clear, highlight, .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: width * 0.5)
                .offset(x: phase * width)
        }
        .onAppear {
            withAnimation(CYMotion.shimmer) { phase = 1 }
        }
        .onDisappear {
            // Off screen (tab switched, page covered): drop the repeating animation instead of running it unseen.
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { phase = Self.restPhase }
        }
    }
}

extension View {
    /// The skeleton sweep for placeholder shapes. `CYSkeleton` and `CYLoadingStateView` apply it themselves; use it
    /// only on a hand-built placeholder that cannot be one of those. Reduce Motion: nothing moves.
    func cySkeletonShimmer() -> some View { modifier(CYSkeletonShimmer()) }
}

// MARK: - Single block

/// One placeholder for one arriving thing that is not a list or a page: a photo that is still downloading, a button
/// that is still being prepared. Same fill and sweep as `CYSkeleton`; `label` is what VoiceOver reads.
public struct CYSkeletonPlaceholder: View {
    public enum Kind: Sendable, Hashable {
        /// Fills the space it is given (the image's frame).
        case photo
        /// The height and shape of the one primary button.
        case button
    }
    private let kind: Kind
    private let label: Text

    public init(_ kind: Kind, label: Text) {
        self.kind = kind
        self.label = label
    }

    public var body: some View {
        block
            .cySkeletonShimmer()
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityAddTraits(.updatesFrequently)
    }

    @ViewBuilder private var block: some View {
        switch kind {
        case .photo:
            RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous)
                .fill(Color(uiColor: .tertiarySystemFill))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .button:
            Capsule()
                .fill(Color(uiColor: .tertiarySystemFill))
                .frame(maxWidth: .infinity)
                .frame(height: CYDS.Size.button)
        }
    }
}

#Preview("Skeleton") {
    VStack {
        CYSkeleton()
        CYSkeleton(variant: .card)
    }
    .padding(CYSpacing.lg)
}
