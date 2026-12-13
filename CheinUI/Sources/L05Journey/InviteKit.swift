import SwiftUI
import CheinDesign

/// Shared pieces for the invite pages (journey-landing, journey-seats, journey-promo).
/// Loop timings mirror the prototype keyframes in proto/pages/roam-journey/_base.js and proto.css.
enum L05InvBeat {
    /// `rjring` — the ring that breathes out of each avatar on the invite duo.
    static let ring: Double = 2.4
    /// `rjdots` — the three link dots between the two avatars, each 0.2 s after the previous one.
    static let dots: Double = 1.4
    static let dotStagger: Double = 0.2
    /// `sk` shimmer, and skeletons only appear after 0.3 s.
    static let shimmer: Double = 1.2
    static let skeletonDelay: UInt64 = 300_000_000

    /// `.§mtile` entrance: animation-delay i × 0.09 + 0.12 s.
    static func tileDelay(_ index: Int) -> Double { Double(index) * 0.09 + 0.12 }
    /// `.§rule.§rise` re-entrance: animation-delay i × 0.06 s.
    static func ruleDelay(_ index: Int) -> Double { Double(index) * 0.06 }

    /// Position inside a repeating loop, 0 ..< 1.
    static func phase(_ time: Double, period: Double) -> Double {
        let raw = time.truncatingRemainder(dividingBy: period)
        let wrapped = raw < 0 ? raw + period : raw
        return wrapped / period
    }

    /// `rjdots`: rises to its peak at 30 % of the loop, then settles back (eased per segment like CSS `ease`).
    static func dotLift(_ time: Double) -> Double {
        let p = phase(time, period: dots)
        let linear = p < 0.3 ? p / 0.3 : (1 - p) / 0.7
        return linear * linear * (3 - 2 * linear)
    }
}

enum L05InvSize {
    /// `.§av` 84 pt avatar.
    static let avatar: CGFloat = CheinSpace.rowHeight + CheinRadius.card
    /// `.§av::after` sits 7 pt outside the avatar.
    static let ring: CGFloat = avatar + CheinRadius.s + CheinRadius.xs / 4
    /// `.§link i` 7 pt dots, 10 pt apart.
    static let dot: CGFloat = CheinRadius.xs - 1
    static let dotGap: CGFloat = CheinRadius.xs + CheinRadius.xs / 4
    /// `.§seat` 62 pt column with a 56 pt circle.
    static let seatColumn: CGFloat = CheinSpace.rowHeight
    static let seatCircle: CGFloat = CheinSpace.fieldHeight - CheinRadius.xs / 4
}

/// `.§av::after` — a thin ring that grows from 0.9× to 1.25× and fades, forever (ease-out, 2.4 s).
struct L05InvRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: reduceMotion)) { context in
            let t = L05InvBeat.phase(context.date.timeIntervalSinceReferenceDate, period: L05InvBeat.ring)
            let eased = 1 - (1 - t) * (1 - t)
            Circle()
                .stroke(CheinColor.textPrimary.opacity(0.25), lineWidth: 2)
                .frame(width: L05InvSize.ring, height: L05InvSize.ring)
                .scaleEffect(0.9 + 0.35 * eased)
                .opacity(reduceMotion ? 0 : 1 - eased)
        }
        .frame(width: L05InvSize.avatar, height: L05InvSize.avatar)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// `.§link` — three dots that light up white and swell to 1.4× one after another.
struct L05InvLinkDots: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: reduceMotion)) { context in
            let now = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: L05InvSize.dotGap) {
                ForEach(0..<3, id: \.self) { index in
                    let lift = reduceMotion ? 0 : L05InvBeat.dotLift(now - Double(index) * L05InvBeat.dotStagger)
                    Circle()
                        .fill(CheinColor.textPrimary.opacity(0.3 + 0.7 * lift))
                        .frame(width: L05InvSize.dot, height: L05InvSize.dot)
                        .scaleEffect(1 + 0.4 * lift)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// `rjin` entrance — fades in from 16 pt below with the prototype spring.
struct L05InvRise: ViewModifier {
    var delay: Double
    var active: Bool = true
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .opacity(!active || on ? 1 : 0)
            .offset(y: !active || on ? 0 : CheinSpace.side)
            .onAppear {
                guard active else { return }
                withAnimation(CheinMotion.push.delay(delay)) { on = true }
            }
    }
}

/// `ui.skeleton('profile' | 'list')` with the gentle shimmer, shown only after 0.3 s.
struct L05InvSkeleton: View {
    enum Kind {
        case profile
        case list
    }

    var kind: Kind
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: reduceMotion || !shown)) { context in
            let p = L05InvBeat.phase(context.date.timeIntervalSinceReferenceDate, period: L05InvBeat.shimmer)
            let eased = p * p * (3 - 2 * p)
            Group {
                switch kind {
                case .profile:
                    profile(eased)
                case .list:
                    list(eased)
                }
            }
        }
        .opacity(shown ? 1 : 0)
        .accessibilityLabel(Text(CheinCopy(zh: "加载中", en: "Loading").text(lang)))
        .task {
            try? await Task.sleep(nanoseconds: L05InvBeat.skeletonDelay)
            withAnimation(CheinMotion.glass) { shown = true }
        }
    }

    @Environment(\.cheinLang) private var lang

    private func profile(_ p: Double) -> some View {
        VStack(spacing: CheinRadius.s) {
            HStack(spacing: CheinRadius.s) {
                L05InvBone(phase: p, circle: true)
                    .frame(width: CheinSpace.rowHeight + CheinRadius.s, height: CheinSpace.rowHeight + CheinRadius.s)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L05InvBone(phase: p, fraction: 0.6)
                        .frame(height: CheinRadius.card)
                    L05InvBone(phase: p, fraction: 0.4)
                        .frame(height: CheinSpace.side - CheinRadius.xs / 4)
                }
            }
            L05InvBone(phase: p)
                .frame(height: CheinSpace.cta)
            L05InvBone(phase: p)
                .frame(height: CheinSpace.rowHeight * 2 + CheinSpace.side)
        }
        .padding(CheinSpace.side)
    }

    private func list(_ p: Double) -> some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<5, id: \.self) { _ in
                HStack(spacing: CheinRadius.s) {
                    L05InvBone(phase: p)
                        .frame(width: CheinSpace.rowHeight * 2 - CheinRadius.s, height: CheinSpace.rowHeight + CheinRadius.xs)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L05InvBone(phase: p, fraction: 0.8)
                            .frame(height: CheinSpace.side)
                        L05InvBone(phase: p, fraction: 0.55)
                            .frame(height: CheinRadius.s)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.top, CheinSpace.side)
    }
}

/// One skeleton block: a faint fill with a highlight sweeping left to right.
private struct L05InvBone: View {
    var phase: Double
    var fraction: CGFloat = 1
    var circle: Bool = false

    var body: some View {
        GeometryReader { geo in
            let start = -2 + 3 * phase
            let fill = LinearGradient(
                stops: [
                    Gradient.Stop(color: CheinColor.textPrimary.opacity(0.05), location: 0.25),
                    Gradient.Stop(color: CheinColor.textPrimary.opacity(0.1), location: 0.37),
                    Gradient.Stop(color: CheinColor.textPrimary.opacity(0.05), location: 0.63)
                ],
                startPoint: UnitPoint(x: start, y: 0.5),
                endPoint: UnitPoint(x: start + 1, y: 0.5)
            )
            Group {
                if circle {
                    Circle().fill(fill)
                } else {
                    CheinRadius.continuous(CheinRadius.s).fill(fill)
                }
            }
            .frame(width: geo.size.width * fraction, height: geo.size.height)
        }
    }
}

/// `.cta` — sticky bottom bar that fades from clear into the page ground (40 %).
struct L05InvCTA<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: CheinRadius.xs) { content() }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side + CheinRadius.xs / 4)
            .padding(.bottom, CheinRadius.s)
            .frame(maxWidth: .infinity)
            .background {
                LinearGradient(
                    stops: [
                        Gradient.Stop(color: CheinColor.ground.opacity(0), location: 0),
                        Gradient.Stop(color: CheinColor.ground, location: 0.4)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
            }
    }
}

/// `.group-title` — 13 pt tertiary caption inset to the row text.
struct L05InvGroupTitle: View {
    let title: CheinCopy
    /// Space above the caption (`margin-top: 22px`, minus what the group above already leaves).
    var top: CGFloat = CheinRadius.xs

    var body: some View {
        L05Text(copy: title, style: .footnote, color: CheinColor.textTertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, CheinSpace.side * 2)
            .padding(.trailing, CheinSpace.side)
            .padding(.top, top)
            .padding(.bottom, CheinRadius.xs - 1)
    }
}
