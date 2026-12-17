import SwiftUI

// Kits lane (12-17) — large header that shrinks / fades into the nav bar as the list scrolls
// (iOS large-title behaviour, Apple Design Resources iOS 26 kit).
// - Driven only by the scroll position (a geometry probe in the scroll content), so it is fully reversible and never
//   moves the scroll view itself (no scroll-jacking, no snapping of the content offset).
// - The large title shrinks toward the leading edge and fades as it passes under the bar; the inline title and the
//   bar material fade in over the same range. Pulling down past the top grows the large title slightly (rubber band)
//   and it returns when released.
// - Reduce Motion: no scale — the two titles only crossfade.

private struct CheinLiquidHeaderOffsetKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

/// A scroll container with a large title that collapses into an inline bar title.
/// `trailing` is shown in the bar (e.g. a glass button). The content goes below the large title.
public struct CheinLiquidHeader<Trailing: View, Content: View>: View {
    private let title: String
    private let subtitle: String?
    private let collapseDistance: CGFloat
    private let trailing: Trailing
    private let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scrolled: CGFloat = 0
    private let space: String = "chein.liquidHeader.scroll"

    public init(
        title: String,
        subtitle: String? = nil,
        collapseDistance: CGFloat = 52,
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.collapseDistance = max(1, collapseDistance)
        self.trailing = trailing()
        self.content = content()
    }

    /// 0 = expanded (top), 1 = collapsed into the bar.
    private var progress: CGFloat {
        min(max(scrolled / collapseDistance, 0), 1)
    }

    /// > 0 while pulled down past the top.
    private var pull: CGFloat {
        max(-scrolled, 0)
    }

    private var largeScale: CGFloat {
        if reduceMotion {
            return 1
        }
        let shrink: CGFloat = 1 - 0.18 * progress
        let grow: CGFloat = 1 + min(pull / 600, 0.08)
        return shrink * grow
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                GeometryReader { geo in
                    Color.clear.preference(
                        key: CheinLiquidHeaderOffsetKey.self,
                        value: -geo.frame(in: .named(space)).minY
                    )
                }
                .frame(height: 0)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .opacity(1 - Double(progress))
                    }
                }
                .scaleEffect(largeScale, anchor: .bottomLeading)
                .opacity(1 - Double(progress) * 0.9)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinHit.minimum + 8)
                .padding(.bottom, CheinSpace.titleToContent)
                .accessibilityAddTraits(.isHeader)

                content
            }
        }
        .coordinateSpace(name: space)
        .onPreferenceChange(CheinLiquidHeaderOffsetKey.self) { value in
            scrolled = value
        }
        .overlay(alignment: .top) {
            bar
        }
    }

    private var bar: some View {
        ZStack {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .opacity(Double(progress))
                .offset(y: reduceMotion ? 0 : 6 * (1 - progress))
                .padding(.horizontal, CheinHit.minimum + 12)
                .accessibilityHidden(progress < 0.5)
            HStack {
                Spacer()
                trailing
            }
            .padding(.horizontal, 8)
        }
        .frame(height: CheinHit.minimum)
        .frame(maxWidth: .infinity)
        .background(alignment: .bottom) {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5)
                }
                .ignoresSafeArea(edges: .top)
                .opacity(Double(progress))
        }
    }
}

extension CheinLiquidHeader where Trailing == EmptyView {
    public init(
        title: String,
        subtitle: String? = nil,
        collapseDistance: CGFloat = 52,
        @ViewBuilder content: () -> Content
    ) {
        self.init(title: title, subtitle: subtitle, collapseDistance: collapseDistance, trailing: { EmptyView() }, content: content)
    }
}

// MARK: - Previews

private struct CheinLiquidHeaderDemo: View {
    let rows: Int

    var body: some View {
        CheinLiquidHeader(title: "Messages", subtitle: "3 unread") {
            Button(action: {}) {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .buttonStyle(CheinPressStyle(.pill, haptic: false))
            .foregroundStyle(CheinColor.textPrimary)
        } content: {
            LazyVStack(spacing: 0) {
                ForEach(0..<rows, id: \.self) { index in
                    Button(action: {}) {
                        HStack {
                            Text("Conversation \(index + 1)").font(.chein(.body))
                            Spacer()
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(height: CheinSpace.rowHeight)
                    }
                    .buttonStyle(.cheinRow)
                    .foregroundStyle(CheinColor.textPrimary)
                }
            }
        }
        .background(CheinColor.ground)
    }
}

#Preview("Liquid header · long list") {
    CheinLiquidHeaderDemo(rows: 40)
}

#Preview("Liquid header · short list") {
    CheinLiquidHeaderDemo(rows: 2)
}

#Preview("Liquid header · no trailing") {
    CheinLiquidHeader(title: "Passport") {
        Text("Content").font(.chein(.body)).foregroundStyle(CheinColor.textSecondary)
            .padding(.horizontal, CheinSpace.side)
    }
    .background(CheinColor.ground)
}
