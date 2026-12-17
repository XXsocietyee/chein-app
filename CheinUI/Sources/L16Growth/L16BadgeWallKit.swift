import SwiftUI
import CheinDesign

// Shared pieces for the badge wall (badges), the 3D badge (badge-3d) and the collection book (collection-book).
// Prototype: proto/pages/member/00-base.js (.member-medal, .member-ring, .member-3d), growth.js, zz-opt.js (.cb-*),
// proto/proto.css (.sk shimmer, .state-box, .cyt-fill tabs).

/// Press feedback that scales the whole tile with the spring, as `.member-medal:active .m { scale(.94) }` and
/// `.cb-card:active { scale(.95) }` do.
struct L16BadgeWallPress: ButtonStyle {
    var scale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(CheinMotion.pop, value: configuration.isPressed)
    }
}

/// `.sk`: a skeleton block with the 1.4 s shimmer sweep. Reduce Motion keeps it still.
struct L16BadgeWallShimmer: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var height: CGFloat
    var width: CGFloat?
    var corner: CGFloat = CheinRadius.s

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            let t = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.4) / 1.4
            GeometryReader { geo in
                let w = max(geo.size.width, 1)
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.surface, location: 0.25),
                        .init(color: CheinColor.secondaryFill, location: 0.37),
                        .init(color: CheinColor.surface, location: 0.63),
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: w * 4, height: geo.size.height)
                .offset(x: -w * 3 * CGFloat(1 - t))
            }
        }
        .background(CheinColor.surface)
        .frame(width: width, height: height)
        .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
        .clipShape(CheinRadius.continuous(corner))
        .accessibilityHidden(true)
    }
}

/// `ui.skeleton('list')`: five rows of a 112 × 70 thumbnail and two text lines, all shimmering.
struct L16BadgeWallListSkeleton: View {
    var body: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<5, id: \.self) { _ in
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    L16BadgeWallShimmer(height: CheinSpace.rowHeight + CheinRadius.xs, width: CheinSpace.rowHeight * 2 - CheinRadius.s)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L16BadgeWallShimmer(height: CheinSpace.side)
                            .padding(.trailing, CheinSpace.titleToContent)
                        L16BadgeWallShimmer(height: CheinRadius.s)
                            .padding(.trailing, CheinSpace.rowHeight + CheinSpace.titleToContent)
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement()
        .accessibilityLabel(Text("Loading"))
    }
}

/// `.state-box`: a bordered card with an icon in a raised circle, a title, an optional detail and an optional
/// white pill. `busy` swaps the pill label for a spinner (`data-busy`) and blocks repeat taps.
struct L16BadgeWallStateBox: View {
    @Environment(\.cheinLang) private var lang
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var busy = false
    var action: (() -> Void)?
    @State private var taps = 0

    var body: some View {
        VStack(spacing: CheinRadius.xs) {
            Image(systemName: symbol)
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                .background(CheinColor.surface, in: Circle())
                .accessibilityHidden(true)
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail, !detail.text(lang).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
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
                        Text(actionTitle.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .opacity(busy ? 0 : 1)
                        if busy {
                            ProgressView()
                                .tint(CheinColor.primaryText)
                        }
                    }
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinSpace.titleToContent)
                    .frame(minHeight: CheinSpace.hit)
                    .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L16Press())
                .padding(.top, CheinRadius.xs)
                .cheinHaptic(.medium, trigger: taps)
                .accessibilityLabel(Text(busy ? CheinCopy(zh: "正在加载", en: "Loading").text(lang) : actionTitle.text(lang)))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinSpace.sectionTop + CheinRadius.xs / 2)
        .padding(.horizontal, CheinSpace.side)
        .overlay {
            CheinRadius.continuous(CheinRadius.card)
                .strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5)
        }
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.vertical, CheinSpace.side)
        .animation(CheinMotion.pop, value: busy)
    }
}

/// `.cyt-fill` tabs: equal-width labels over a hairline; a 36 pt bar slides under the selected tab with an
/// overshooting spring.
struct L16BadgeWallTabs: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let titles: [CheinCopy]
    @Binding var index: Int
    @Namespace private var thumb
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { i in
                Button {
                    guard index != i else { return }
                    taps += 1
                    withAnimation(reduceMotion ? nil : CheinMotion.pop) { index = i }
                } label: {
                    Text(titles[i].text(lang))
                        .font(.chein(.subhead, weight: index == i ? .bold : .semibold))
                        .foregroundStyle(index == i ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                        .overlay(alignment: .bottom) {
                            if index == i {
                                Capsule()
                                    .fill(CheinColor.textPrimary)
                                    .frame(width: CheinSpace.side * 2 + CheinRadius.xs / 2, height: CheinRadius.xs * 0.375)
                                    .matchedGeometryEffect(id: "l16-badge-wall-thumb", in: thumb)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(L16BadgeWallPress())
                .accessibilityAddTraits(index == i ? .isSelected : AccessibilityTraits())
            }
        }
        .background(alignment: .bottom) {
            Rectangle()
                .fill(CheinColor.secondaryFill)
                .frame(height: 1)
        }
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// `.member-ring`: 96 pt progress ring that draws itself in once it appears.
struct L16BadgeWallRing: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let lit: Int
    let total: Int
    @State private var shown = false

    private var fraction: Double { total == 0 ? 0 : Double(lit) / Double(total) }
    private var side: CGFloat { CheinSpace.cta + CheinSpace.hit }
    private var line: CGFloat { CheinRadius.xs * 0.625 }

    var body: some View {
        ZStack {
            Circle()
                .stroke(CheinColor.secondaryFill, lineWidth: line)
            Circle()
                .trim(from: 0, to: shown || reduceMotion ? fraction : 0)
                .stroke(CheinColor.warning, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: CheinRadius.xs / 2) {
                Text("\(lit)")
                    .font(.chein(.title1, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                Text(lang == .en ? "of \(total)" : "共 \(total)")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .frame(width: side, height: side)
        .padding(.top, CheinRadius.xs)
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement()
        .accessibilityLabel(Text(lang == .en ? "\(lit) of \(total) badges lit" : "已点亮 \(lit) 枚，共 \(total) 枚"))
        .onAppear {
            guard !shown else { return }
            withAnimation(reduceMotion ? nil : CheinMotion.push.speed(0.4).delay(0.1)) { shown = true }
        }
    }
}

/// `.member-medal .m`: rounded tile with a soft gradient, a top highlight and a drop shadow; a bevelled colour disc
/// carries the glyph. Locked medals are flat and show a lock (on the wall) or the dimmed glyph (in the sheet).
struct L16BadgeWallMedal: View {
    let badge: L16Badge
    var side: CGFloat = CheinSpace.rowHeight + CheinSpace.sectionTop
    var corner: CGFloat = CheinRadius.l
    var glyphStyle: CheinTextStyle = .title2
    var lockGlyph = true

    var body: some View {
        let disc = side * 0.65
        return ZStack {
            tile
            ZStack {
                Circle()
                    .fill(badge.locked ? CheinColor.secondaryFill : badge.tone.color)
                if !badge.locked {
                    Circle()
                        .fill(LinearGradient(colors: [Color.clear, CheinColor.ground.opacity(0.25)], startPoint: .center, endPoint: .bottom))
                }
                if badge.locked && lockGlyph {
                    Image(systemName: "lock")
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textTertiary)
                } else {
                    Text(badge.glyph)
                        .font(.chein(glyphStyle, weight: .heavy))
                        .foregroundStyle(badge.locked ? CheinColor.textTertiary : CheinColor.primaryText)
                }
            }
            .frame(width: disc, height: disc)
            .background {
                if !badge.locked {
                    Circle()
                        .fill(CheinColor.textPrimary.opacity(0.25))
                        .padding(-CheinRadius.xs * 0.375)
                }
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var tile: some View {
        if badge.locked {
            CheinRadius.continuous(corner)
                .fill(CheinColor.secondaryFill.opacity(0.4))
        } else {
            CheinRadius.continuous(corner)
                .fill(CheinColor.surface)
                .overlay {
                    CheinRadius.continuous(corner)
                        .fill(LinearGradient(colors: [CheinColor.accent.opacity(0.16), CheinColor.ground.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing))
                }
                .overlay {
                    CheinRadius.continuous(corner)
                        .strokeBorder(LinearGradient(colors: [CheinColor.textPrimary.opacity(0.12), Color.clear], startPoint: .top, endPoint: .center), lineWidth: 1)
                }
                .shadow(color: CheinColor.ground.opacity(0.4), radius: CheinRadius.s, y: CheinRadius.xs)
        }
    }
}
