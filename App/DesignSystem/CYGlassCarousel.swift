import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// Glass carousel kit: a centred portrait card, refractive glass slivers for the neighbours, a colour-matched backdrop and a
// scrub handle. Presentation only; the caller owns data, navigation and network. Spec: docs/release/motion-spec-carousel.md.
// Every moving piece is gated on Reduce Motion, every blur/material on Reduce Transparency.

// MARK: - Model

/// One carousel card. `id` must be unique and stable; `seed` drives the generated art and the backdrop hue.
struct CYCarouselSlide: Identifiable, Hashable {
    enum Kind: Hashable { case event, ticket }
    let id: String
    var seed: String
    var title: String
    var date: String?
    var place: String?
    var badge: String?
    var imageURL: URL?
    var kind: Kind = .event
    var dimmed = false
    /// MP default cover when the slide has no https cover (round 4 image parity); nil keeps the generated art.
    var fallback: CYCarouselFallback? = nil
}

/// Shipped MP default covers a carousel slide can fall back to (Hashable stand-in for `Image`).
enum CYCarouselFallback: Hashable {
    /// `/images/index-figma/reco-hero.jpg` (MP index.wxml:105, 编辑精选).
    case recoHero
    /// `/images/route_city_cover.png` (MP index.wxml:151/188, 附近活动 / 即将上线).
    case routeCityCover
    /// `/images/home-route-city-placeholder.jpg` (MP index.wxml:216/253, the stream cards).
    case homeRouteCityPlaceholder
    var image: Image {
        switch self {
        case .recoHero: return MPAsset.BannerCover.recoHero
        case .routeCityCover: return MPAsset.BannerCover.routeCityCover
        case .homeRouteCityPlaceholder: return MPAsset.BannerCover.homeRouteCityPlaceholder
        }
    }
}

// MARK: - State machine

/// Interaction state, local to the carousel. Load phases (loading/empty/failed) are not carousel states: `CYCarouselRail`
/// renders them through `CYPhaseView`.
enum CYCarouselState: Equatable {
    case idle(selected: String)
    case dragging(from: String)
    case settling(to: String)
}

enum CYCarouselEvent: Equatable {
    case dragBegan
    case dragEnded(predicted: String)
    case settled(String)
    case tappedSliver(String)
    /// The list was replaced; `ids` is the new order.
    case itemsChanged(ids: [String])
}

extension CYCarouselState {
    var selected: String {
        switch self { case .idle(let s): return s; case .dragging(let f): return f; case .settling(let t): return t }
    }
    var isIdle: Bool { if case .idle = self { return true } else { return false } }

    /// Pure transition function; anything not listed is ignored.
    func reduce(_ event: CYCarouselEvent) -> CYCarouselState {
        switch (self, event) {
        case (.idle(let s), .dragBegan): return .dragging(from: s)
        case (.dragging(let f), .dragEnded(let p)): return p == f ? .idle(selected: f) : .settling(to: p)
        case (.settling, .settled(let t)), (.idle, .settled(let t)), (.dragging, .settled(let t)): return .idle(selected: t)
        case (.idle, .tappedSliver(let n)): return .settling(to: n)
        case (_, .itemsChanged(let ids)): return .idle(selected: ids.contains(selected) ? selected : (ids.first ?? ""))
        default: return self
        }
    }
}

// MARK: - Layout

/// Geometry shared by the rail, the cards and the skeleton so nothing jumps when content arrives.
struct CYCarouselMetrics: Equatable {
    var width: CGFloat
    var peek: CGFloat { width <= 375 ? 24 : 28 }
    var gutter: CGFloat { CYSpacing.lg }
    var cardWidth: CGFloat { max(160, min(width - 2 * (peek + gutter), width * 0.74, 320)) }
    var cardHeight: CGFloat { cardWidth * 4 / 3 }
    var margin: CGFloat { max(0, (width - cardWidth) / 2) }
    static let handleRow: CGFloat = 24
    var railHeight: CGFloat { cardHeight + CYSpacing.xl + Self.handleRow + CYSpacing.md }
    /// Before the first measurement the rail assumes an iPhone 17 width.
    static let fallbackWidth: CGFloat = 402
}

// MARK: - Carousel

struct CYGlassCarousel: View {
    let slides: [CYCarouselSlide]
    let railLabel: LocalizedStringKey
    let metrics: CYCarouselMetrics
    let onOpen: (String) -> Void

    @State private var selectedID: String?
    @State private var state: CYCarouselState = .idle(selected: "")
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.locale) private var locale

    /// The backdrop follows the interaction state: it holds during a drag and switches when the swipe lands.
    private var backdropID: String { state.selected }

    var body: some View {
        ZStack(alignment: .top) {
            CYCarouselBackdrop(seed: slides.first { $0.id == backdropID }?.seed, reduceTransparency: reduceTransparency, reduceMotion: reduceMotion)
            VStack(spacing: CYSpacing.xl) {
                scroller
                if slides.count > 1 {
                    CYScrubHandle(ids: slides.map(\.id), selectedID: $selectedID, locale: locale)
                        .frame(height: CYCarouselMetrics.handleRow)
                }
            }
            .padding(.top, CYSpacing.md)
        }
        .frame(height: metrics.railHeight)
        .cyHaptic(.selection, trigger: selectedID, where: CYHapticTransition.bothSet)
        .onAppear { if selectedID == nil { selectedID = slides.first?.id; state = .idle(selected: slides.first?.id ?? "") } }
        .onChange(of: slides.map(\.id)) { _, ids in
            state = state.reduce(.itemsChanged(ids: ids))
            if selectedID == nil || !ids.contains(selectedID ?? "") { selectedID = ids.first }
        }
        .onChange(of: selectedID) { _, new in
            guard let new else { return }
            state = state.reduce(.settled(new))
            announce(new)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(railLabel))
    }

    private var scroller: some View {
        CYGlassGroup {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: metrics.gutter) {
                    ForEach(slides) { slide in
                        slideView(slide)
                            .id(slide.id)
                    }
                }
                .scrollTargetLayout()
            }
        }
        .contentMargins(.horizontal, metrics.margin, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned(limitBehavior: .always))
        .scrollPosition(id: $selectedID)
        .scrollClipDisabled()
        .simultaneousGesture(
            DragGesture(minimumDistance: 6)
                .onChanged { _ in if state.isIdle { state = state.reduce(.dragBegan) } }
                .onEnded { _ in state = state.reduce(.dragEnded(predicted: selectedID ?? state.selected)) }
        )
    }

    private func slideView(_ slide: CYCarouselSlide) -> some View {
        let position = (slides.firstIndex(of: slide) ?? 0) + 1
        let reduced = reduceMotion
        return Button {
            if slide.id == (selectedID ?? state.selected) {
                onOpen(slide.id)
            } else {
                state = state.reduce(.tappedSliver(slide.id))
                withAnimation(reduceMotion ? nil : CYMotion.smooth) { selectedID = slide.id }
            }
        } label: {
            CYCarouselCard(slide: slide, size: CGSize(width: metrics.cardWidth, height: metrics.cardHeight))
                // Glass only over neighbours: the focused card keeps its caption crisp (also when scroll phases are not evaluated, e.g. fixtures).
                .overlay { if slide.id != (selectedID ?? state.selected) { CYGlassSliver() } }
                .scrollTransition(.interactive, axis: .horizontal) { view, phase in
                    view.scaleEffect(reduced ? 1 : 1 - abs(phase.value) * 0.08)
                }
        }
        .buttonStyle(QuestifyCardButtonStyle())
        .accessibilityLabel(Text(verbatim: spokenLabel(slide, position: position)))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("carousel.card.\(slide.id)")
    }

    private func spokenLabel(_ slide: CYCarouselSlide, position: Int) -> String {
        let n = slides.count
        let parts = [slide.title, slide.date, slide.place, appLocalized("carousel.position \(position) \(n)", locale: locale)]
        return parts.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    private func announce(_ id: String) {
        #if canImport(UIKit)
        guard let i = slides.firstIndex(where: { $0.id == id }) else { return }
        UIAccessibility.post(notification: .pageScrolled, argument: appLocalized("carousel.position \(i + 1) \(slides.count)", locale: locale))
        #endif
    }
}

// MARK: - Card

/// Portrait card: art (parallax), optional badge, bottom caption over a scrim. Ticket cards cut the stub notches and draw the perforation.
struct CYCarouselCard: View {
    let slide: CYCarouselSlide
    let size: CGSize
    @Environment(\.colorSchemeContrast) private var contrast

    private var notchY: CGFloat { size.height * 0.72 }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            CYCarouselArt(seed: slide.seed, imageURL: slide.imageURL, fallback: slide.fallback)
            LinearGradient(stops: [.init(color: .clear, location: 0.55),
                                   .init(color: .black.opacity(contrast == .increased ? 0.92 : 0.78), location: 1)],
                           startPoint: .top, endPoint: .bottom)
            CYCarouselCaption(title: slide.title, date: slide.date, place: slide.place, contrast: contrast)
            if slide.kind == .ticket {
                Path { p in
                    p.move(to: CGPoint(x: 22, y: notchY)); p.addLine(to: CGPoint(x: size.width - 22, y: notchY))
                }
                .stroke(CYDS.Tone.onMedia.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
                .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .topLeading) {
            if let badge = slide.badge, !badge.isEmpty {
                Text(verbatim: badge)
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.onMedia)
                    .padding(.horizontal, CYSpacing.sm + 2).padding(.vertical, CYSpacing.xs)
                    .background(.black.opacity(0.45), in: Capsule())
                    .padding(CYSpacing.md)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(cardShape, style: FillStyle(eoFill: true))
        .overlay { cardShape.stroke(.white.opacity(0.14), lineWidth: 1) }
        .opacity(slide.dimmed ? 0.62 : 1)
        .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
    }

    private var cardShape: AnyShape {
        slide.kind == .ticket
            ? AnyShape(TicketStubShape(notchY: notchY, radius: CYRadius.xl))
            : AnyShape(RoundedRectangle(cornerRadius: CYRadius.xl, style: .continuous))
    }
}

/// Art with parallax: moves slower than the card, clipped by the card. A https cover wins over generated art.
struct CYCarouselArt: View {
    let seed: String
    var imageURL: URL?
    var fallback: CYCarouselFallback? = nil
    @QuestifyReduceMotion private var reduceMotion
    var body: some View {
        let reduced = reduceMotion
        art
            .scaleEffect(1.12)   // headroom so the parallax offset never exposes an edge
            .scrollTransition(.interactive, axis: .horizontal) { view, phase in
                view.offset(x: reduced ? 0 : phase.value * 32)
            }
    }
    @ViewBuilder private var art: some View {
        if let imageURL, imageURL.scheme?.lowercased() == "https" {
            CYAsyncImage(url: imageURL) { phase in
                if let image = phase.image { image.resizable().scaledToFill() } else { placeholder }
            }
        } else if let fallback {
            fallback.image.resizable().scaledToFill().accessibilityHidden(true)
        } else {
            CYCoverArt(seed: seed, showsDebugLabel: false).drawingGroup()
        }
    }
    @ViewBuilder private var placeholder: some View {
        if let fallback {
            fallback.image.resizable().scaledToFill().accessibilityHidden(true)
        } else {
            CYCoverArt(seed: seed, showsDebugLabel: false)
        }
    }
}

/// Title, date, place. Slides opposite to the card and fades out by |phase| 0.55.
struct CYCarouselCaption: View {
    let title: String
    var date: String?
    var place: String?
    var contrast: ColorSchemeContrast = .standard
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let reduced = reduceMotion
        let ax = typeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: CYSpacing.xxs) {
            Text(verbatim: title).cyText(.sectionTitle).lineLimit(ax ? 4 : 2).fixedSize(horizontal: false, vertical: ax)
            if let date, !date.isEmpty { Text(verbatim: date).cyText(.meta).monospacedDigit() }
            if let place, !place.isEmpty {
                Text(verbatim: place).cyText(.meta).opacity(contrast == .increased ? 1 : 0.85)
                    .lineLimit(ax ? 2 : 1)
                    .fixedSize(horizontal: false, vertical: ax)
            }
        }
        .foregroundStyle(CYDS.Tone.onMedia)
        .padding(CYSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .scrollTransition(.interactive, axis: .horizontal) { view, phase in
            view.offset(x: reduced ? 0 : -phase.value * 18)
                .opacity(reduced ? 1 : max(0, 1 - abs(phase.value) / 0.55))
        }
    }
}

// MARK: - Glass

/// Refractive sliver over a neighbour card: hidden at rest, fades in with |phase|. Glass on iOS 26, material before; solid under
/// Reduce Transparency. Never hit-tested (the card's button handles the tap) and hidden from VoiceOver.
struct CYGlassSliver: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @QuestifyReduceMotion private var reduceMotion
    /// Native r2: no glass sliver. Draws nothing.
    var body: some View {
        EmptyView()
    }
    @ViewBuilder private var sliverFill: some View {
        let shape = RoundedRectangle(cornerRadius: CYRadius.xl, style: .continuous)
        if reduceTransparency {
            shape.fill(Color.black.opacity(0.55))
        } else if #available(iOS 26.0, *) {
            Color.clear.glassEffect(.regular.tint(.white.opacity(0.06)), in: shape)
        } else {
            shape.fill(.ultraThinMaterial)
                .overlay(shape.fill(LinearGradient(colors: [.white.opacity(0.18), .clear], startPoint: .leading, endPoint: .trailing)))
                .overlay(shape.strokeBorder(.white.opacity(0.14), lineWidth: 1))
        }
    }
}

/// One `GlassEffectContainer` for the rail on iOS 26 so adjacent slivers blend while paging; passthrough before.
struct CYGlassGroup<Content: View>: View {
    @ViewBuilder let content: Content
    /// Native r2: no glass container; passthrough.
    var body: some View {
        content
    }
}

// MARK: - Backdrop

/// Gradient from the active card's seed hue, blurred once and flattened. Crossfades on settle (never per scroll frame).
struct CYCarouselBackdrop: View {
    var seed: String?
    var reduceTransparency = false
    var reduceMotion = false

    private var hue: Double? { seed.map { Double(CYCoverArt.stableHash($0) % 360) / 360 } }

    /// Native r2: no tinted, blurred gradient backdrop. Clear.
    var body: some View {
        Color.clear
            .accessibilityHidden(true)
    }

    @ViewBuilder private var layer: some View {
        if reduceTransparency {
            CYColor.bgElevated.overlay(tint(saturation: 0.5, brightness: 0.4).opacity(0.12))
        } else {
            ZStack {
                LinearGradient(colors: [tint(saturation: 0.55, brightness: 0.30), tint(saturation: 0.6, brightness: 0.12, shift: 0.14)],
                               startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [tint(saturation: 0.6, brightness: 0.7).opacity(0.35), .clear],
                               center: UnitPoint(x: 0.5, y: 0.35), startRadius: 0, endRadius: 320)
            }
            .blur(radius: 40)
            .drawingGroup()
        }
    }

    private func tint(saturation: Double, brightness: Double, shift: Double = 0) -> Color {
        guard let hue else { return CYColor.bgRaised }   // neutral while loading, empty or failed
        return Color(hue: (hue + shift).truncatingRemainder(dividingBy: 1), saturation: saturation, brightness: brightness)
    }
}

// MARK: - Scrub handle

/// 24 pt thumb on a thin track under the card. Drag maps the position to the nearest slide; VoiceOver adjusts it in steps.
struct CYScrubHandle: View {
    let ids: [String]
    @Binding var selectedID: String?
    let locale: Locale
    @Environment(\.colorSchemeContrast) private var contrast
    @QuestifyReduceMotion private var reduceMotion

    private var index: Int { ids.firstIndex { $0 == selectedID } ?? 0 }

    var body: some View {
        GeometryReader { geo in
            let track = geo.size.width * 0.6
            let progress = ids.count > 1 ? CGFloat(index) / CGFloat(ids.count - 1) : 0
            ZStack(alignment: .leading) {
                Capsule().fill(CYDS.Tone.text.opacity(contrast == .increased ? 0.5 : 0.25)).frame(width: track, height: 2)
                Circle().fill(CYDS.Tone.text.opacity(0.9)).frame(width: 24, height: 24)
                    .offset(x: progress * track - 12)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                let originX = (geo.size.width - track) / 2
                let fraction = min(max((value.location.x - originX) / max(track, 1), 0), 1)
                let target = ids[Int((fraction * CGFloat(ids.count - 1)).rounded())]
                if target != selectedID { withAnimation(reduceMotion ? nil : CYMotion.smooth) { selectedID = target } }
            })
        }
        .frame(minHeight: 44)
        .accessibilityElement()
        .accessibilityLabel(Text("carousel.scrub"))
        .accessibilityValue(Text(verbatim: appLocalized("carousel.position \(index + 1) \(ids.count)", locale: locale)))
        .accessibilityAdjustableAction { direction in
            let step = direction == .increment ? 1 : -1
            let next = min(max(index + step, 0), ids.count - 1)
            selectedID = ids[next]
        }
        .accessibilityIdentifier("carousel.scrub")
    }
}

// MARK: - Rail (load phases + layout)

/// Rail wrapper: measures its width, keeps one frame for skeleton / empty / failed / content so nothing jumps, and falls back
/// to the vertical list at accessibility Dynamic Type sizes.
struct CYCarouselRail<Fallback: View>: View {
    let phase: CYPhase<[CYCarouselSlide], Error>
    let railLabel: LocalizedStringKey
    var emptyMessage: LocalizedStringKey = "carousel.empty"
    let onOpen: (String) -> Void
    @ViewBuilder var accessibilityFallback: () -> Fallback

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var width: CGFloat = 0

    private var metrics: CYCarouselMetrics { CYCarouselMetrics(width: width > 0 ? width : CYCarouselMetrics.fallbackWidth) }

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            accessibilityFallback()
        } else {
            Group {
                if phase.isLoading {
                    CYCarouselSkeleton(metrics: metrics)
                } else {
                    CYPhaseView(phase: phase, skeletonRows: 1, loadingLabel: "carousel.loading", emptyMessage: emptyMessage,
                                failureMessage: "carousel.error") { slides in
                        CYGlassCarousel(slides: slides, railLabel: railLabel, metrics: metrics, onOpen: onOpen)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: metrics.railHeight)
            .background(GeometryReader { proxy in
                Color.clear
                    .onAppear { width = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, new in width = new }
            })
        }
    }
}

/// Loading silhouette: one card at the real card size on the neutral backdrop, so content arrives without a layout jump.
struct CYCarouselSkeleton: View {
    let metrics: CYCarouselMetrics
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var body: some View {
        ZStack(alignment: .top) {
            CYCarouselBackdrop(seed: nil, reduceTransparency: reduceTransparency, reduceMotion: true)
            RoundedRectangle(cornerRadius: CYRadius.xl, style: .continuous)
                .fill(CYColor.bgRaised)
                .overlay { CYSkeleton().padding(CYSpacing.lg).frame(maxHeight: .infinity, alignment: .bottom) }
                .frame(width: metrics.cardWidth, height: metrics.cardHeight)
                .padding(.top, CYSpacing.md)
        }
        .frame(height: metrics.railHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("carousel.loading"))
    }
}

// MARK: - Peek carousel (ticket wallet, cloud-1205 wallet-springs)

// Owner-approved reference: chengyin `design/prototypes/motion-components/index.html` §1 票夹 (branch
// design/motion-components-prototype). One card centred; the previous and next cards always partly visible at the
// screen edges, scaled, turned towards the centre and dimmed; a mirrored glass strip at each edge. The drag follows
// the finger 1:1 and the release runs on the soft spring from the finger's velocity; a new touch catches the row.
// Geometry is in prototype units: the stage is 750 wide and the card 577 wide, so the numbers below are the
// prototype's own.

/// Switches and constants of the peek carousel. Not generic, so the constants can be stored.
enum CYPeekCarouselStyle {
    /// The mirrored glass strip at each screen edge (owner approved 2026-12-05). One switch.
    static let mirroredEdges = true
    /// Stage width in prototype units; every length below is in these units.
    static let stageUnits: Double = 750
    static let cardUnits: Double = 577
    /// Travel per step at the centre (`geom()` slope at d = 0), so the centre card follows the finger 1:1.
    static let stepUnits: Double = 560
    /// Edge strip width.
    static let stripUnits: Double = 28
    /// The strip covers the card from 60.5 to 804.5 of its 865 height.
    static let stripTop: Double = 60.5 / 865
    static let stripHeight: Double = 744 / 865
    /// Perspective of the turn, relative to the card's larger side (prototype: 1500 units of eye distance over an
    /// 865-unit card).
    static let perspective: CGFloat = 0.58
    /// +1 turns a right-hand card towards the centre in SwiftUI's y-down space. If a device shows the neighbours
    /// facing outwards, flip this sign; nothing else changes.
    static let turnSign: Double = 1
    /// A single ticket stretches at this fraction of the drag and springs back.
    static let singleStretch: Double = 0.25
}

/// Which side a peeking card is on.
enum CYPeekSide: Equatable { case previous, next }

/// Pure maths of the peek carousel, shared with the unit tests.
enum CYPeekCarouselMath {
    struct Geometry: Equatable {
        /// Horizontal offset of the card centre, in prototype units.
        var offset: Double
        var scale: Double
        /// Degrees about the vertical axis; positive for a card on the right.
        var turn: Double
        /// 0 at the centre, 0.45 one step away.
        var dim: Double
        /// Scale and turn about the edge that faces the centre.
        var anchorsTrailing: Bool
    }

    /// `geom(d)`: continuous in the distance `d` (in steps) from the centre. The inner-edge anchor keeps the 24-unit
    /// gap to the centre card exact; about 8 % of the stage width of each neighbour shows.
    static func geometry(distance d: Double) -> Geometry {
        let a = abs(d)
        let c = min(a, 1)
        let offset = a <= 1 ? 560 * d + 41 * d * a : 601 * d
        return Geometry(offset: offset, scale: 1 - 0.14 * c, turn: (d < 0 ? -18 : 18) * c, dim: 0.45 * c, anchorsTrailing: d < 0)
    }

    /// Rubber band past either end when the row does not wrap: asymptote one step.
    static func rubber(_ x: Double) -> Double { 1 - 1 / (x * 0.55 + 1) }

    /// Row wraps from three tickets up; two tickets peek on one side only.
    static func wraps(count: Int) -> Bool { count >= 3 }

    /// At most three live cards: the rounded position and its neighbours.
    static func liveKeys(position p: Double, count n: Int) -> [Int] {
        guard n > 1 else { return n == 1 ? [0] : [] }
        let base = Int(p.rounded())
        return (base - 1...base + 1).filter { wraps(count: n) || ($0 >= 0 && $0 < n) }
    }

    /// The item index a key shows.
    static func index(key: Int, count n: Int) -> Int {
        guard n > 0 else { return 0 }
        return ((key % n) + n) % n
    }

    /// Position while the finger is down. `translation` and `step` in points.
    static func dragPosition(start p0: Double, translation dx: Double, step: Double, count n: Int) -> Double {
        guard step > 0 else { return p0 }
        if n <= 1 { return p0 - CYPeekCarouselStyle.singleStretch * dx / step }
        var raw = p0 - dx / step
        if !wraps(count: n) {
            let last = Double(n - 1)
            if raw < 0 { raw = -rubber(-raw) } else if raw > last { raw = last + rubber(raw - last) }
        }
        return raw
    }

    /// Where a release lands: one step on 80 pt of travel, or on 8 pt with a flick faster than 500 pt/s; otherwise
    /// back to the nearest card. `base` is the rounded position when the finger came down.
    static func releaseTarget(base: Int, translation dx: Double, velocity: Double, position: Double, count n: Int) -> Int {
        guard n > 1 else { return 0 }
        var target: Int
        if abs(dx) > 80 || (abs(dx) > 8 && abs(velocity) > 500) {
            target = base + (dx < 0 ? 1 : -1)
        } else {
            target = Int(position.rounded())
        }
        if !wraps(count: n) { target = min(max(target, 0), n - 1) }
        return target
    }

    /// The key nearest `position` that shows item `index` (wrapping rows take the short way round).
    static func key(showing index: Int, near position: Double, count n: Int) -> Int {
        guard n > 0 else { return 0 }
        guard wraps(count: n) else { return min(max(index, 0), n - 1) }
        let base = Int(position.rounded())
        var delta = index - Self.index(key: base, count: n)
        if delta > n / 2 { delta -= n } else if delta < -(n / 2) { delta += n }
        return base + delta
    }
}

private struct CYPeekCardHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// Whether a card is the live, tappable one or its reflection in an edge strip.
enum CYPeekCardRole: Equatable { case live, reflection }

/// The ticket wallet's peek carousel. Presentation only: the caller owns the items, the selected index and what
/// opening the centre card does. Every action is a tap as well as a swipe (the peeking cards are buttons), the
/// centre card is VoiceOver's adjustable element, and Reduce Motion keeps the layout and cross-fades on a change.
struct CYPeekCarousel<Item, Card: View>: View {
    let items: [Item]
    /// Index of the centred item.
    @Binding var selection: Int
    /// What VoiceOver calls the peeking card: next ticket / previous ticket and its title.
    let peekLabel: (Item, CYPeekSide) -> Text
    /// Accessibility identifier of the centre card's button; peeking cards get the same with `.peek`.
    let identifier: (Item) -> String
    /// Surface under each card (the card is drawn on it so cards of different heights share one height).
    var surface: Color = CYDS.Tone.card
    var cornerRadius: CGFloat = CYDS.Radius.card
    /// What VoiceOver reads as the centre card's value: "2 of 5" by default; the wallet says "Ticket 2 of 5".
    var positionLabel: (Int, Int) -> Text = { position, count in Text("carousel.position \(position) \(count)") }
    let onOpen: (Item) -> Void
    @ViewBuilder let card: (Item, CYPeekCardRole) -> Card

    private struct Touch {
        var start: Double
        var base: Int
        var caught: Bool
        var resume: Double
        var dragging = false
        var scrolling = false
    }

    /// Rest position (in steps, unbounded when the row wraps). While `run` is live it is the run's target.
    @State private var position: Double = 0
    @State private var run: CYSpringRun?
    @State private var runID = 0
    @State private var touch: Touch?
    @State private var suppressTap = false
    @State private var fadeID = 0
    @State private var hapticTick = 0
    @State private var width: CGFloat = 0
    @State private var cardHeight: CGFloat = 0
    @State private var didAppear = false
    @GestureState private var isTouching = false
    @QuestifyReduceMotion private var reduceMotion

    private var count: Int { items.count }
    private var unit: Double { Double(width) / CYPeekCarouselStyle.stageUnits }
    private var step: Double { CYPeekCarouselStyle.stepUnits * unit }
    private var cardWidth: CGFloat { CGFloat(CYPeekCarouselStyle.cardUnits * unit) }
    private static var settleEpsilon: Double { 0.0005 }

    var body: some View {
        VStack(spacing: CYDS.Space.x3) {
            ZStack {
                TimelineView(.animation(minimumInterval: nil, paused: run == nil)) { context in
                    stage(at: renderPosition(at: context.date))
                }
                .id(fadeID)
                .transition(.opacity)
            }
            .frame(maxWidth: .infinity)
            .background(GeometryReader { proxy in
                Color.clear
                    .onAppear { width = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, new in width = new }
            })
            .contentShape(Rectangle())
            .simultaneousGesture(drag)
            if count > 1 {
                Text(verbatim: "\(selection + 1) / \(count)")
                    .cyText(.meta)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityHidden(true)
            }
        }
        .onPreferenceChange(CYPeekCardHeightKey.self) { cardHeight = $0 }
        .cyHaptic(.impactLight, trigger: hapticTick)
        .task(id: runID) { await finishRunWhenSettled() }
        .onAppear {
            guard !didAppear else { return }
            didAppear = true
            position = Double(min(max(selection, 0), max(count - 1, 0)))
        }
        .onChange(of: selection) { _, new in follow(selection: new) }
        .onChange(of: count) { _, _ in
            run = nil
            let clamped = min(max(selection, 0), max(count - 1, 0))
            position = Double(clamped)
            if clamped != selection { selection = clamped }
        }
        .onChange(of: isTouching) { _, touching in
            // The scroll view took the touch (or the system cancelled it): finish the move that was in flight.
            guard !touching, let pending = touch else { return }
            touch = nil
            if pending.dragging || pending.caught { settle(to: Double(clampedKey(Int(position.rounded()))), velocity: 0) }
        }
    }

    // MARK: Stage

    private func renderPosition(at date: Date) -> Double {
        guard let run else { return position }
        return run.value(at: date)
    }

    @ViewBuilder private func stage(at p: Double) -> some View {
        // Nothing until the stage width is known: a card measured at zero width would report a huge height.
        let keys = width > 0 ? CYPeekCarouselMath.liveKeys(position: p, count: count) : []
        ZStack(alignment: .top) {
            ForEach(keys, id: \.self) { key in
                liveCard(key: key, position: p)
            }
        }
        .frame(maxWidth: .infinity, minHeight: cardHeight, alignment: .top)
        .overlay {
            if CYPeekCarouselStyle.mirroredEdges && count > 1 && width > 0 && cardHeight > 0 {
                edgeStrip(.previous, keys: keys, position: p)
                edgeStrip(.next, keys: keys, position: p)
            }
        }
    }

    private func liveCard(key: Int, position p: Double) -> some View {
        let item = items[CYPeekCarouselMath.index(key: key, count: count)]
        let d = Double(key) - p
        let centreKey = Int(position.rounded())
        let isCentre = key == centreKey
        return Button {
            tap(key: key)
        } label: {
            cardBody(item, role: .live, distance: d)
        }
        // No press dip: the card is also the drag surface (prototype). `CYPressButtonStyle` draws nothing itself.
        .buttonStyle(CYPressButtonStyle())
        .modifier(CYPeekTransform(distance: d, unit: unit, single: count == 1))
        .modifier(CYPeekCardAccessibility(
            isCentre: isCentre,
            peekLabel: isCentre ? nil : peekLabel(item, key < centreKey ? .previous : .next),
            value: positionLabel(CYPeekCarouselMath.index(key: centreKey, count: count) + 1, count),
            adjustable: count > 1,
            identifier: isCentre ? identifier(item) : identifier(item) + ".peek",
            adjust: { forward in go(to: Int(position.rounded()) + (forward ? 1 : -1)) }
        ))
    }

    /// The card on its surface, dimmed by its distance. The live card reports its height for the shared stage.
    private func cardBody(_ item: Item, role: CYPeekCardRole, distance d: Double) -> some View {
        let dim = CYPeekCarouselMath.geometry(distance: d).dim
        return card(item, role)
            .background(GeometryReader { proxy in
                Color.clear.preference(key: CYPeekCardHeightKey.self, value: role == .live ? proxy.size.height : 0)
            })
            .frame(width: cardWidth)
            .frame(minHeight: cardHeight, alignment: .top)
            .background(surface, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .colorMultiply(Color(white: 1 - dim))
    }

    // MARK: Mirrored glass strip

    /// The peeking card flipped about the strip's inner edge, under a light inner line and a soft dark outer line;
    /// it brightens a little while a card passes through.
    @ViewBuilder private func edgeStrip(_ side: CYPeekSide, keys: [Int], position p: Double) -> some View {
        let sideKeys = keys.filter { side == .next ? Double($0) - p > 0.05 : Double($0) - p < -0.05 }
        let visible = keys.contains { key in
            let d = Double(key) - p
            return side == .next ? (d > 0.3 && d < 1.7) : (d < -0.3 && d > -1.7)
        }
        let stripWidth = CGFloat(CYPeekCarouselStyle.stripUnits * unit)
        let top = cardHeight * CGFloat(CYPeekCarouselStyle.stripTop)
        let height = cardHeight * CGFloat(CYPeekCarouselStyle.stripHeight)
        let x: CGFloat = side == .next ? width - stripWidth : 0
        let axis: CGFloat = side == .next ? width - stripWidth : stripWidth
        let highlight = 0.2 * sin(Double.pi * abs(p - p.rounded()))
        ZStack(alignment: .top) {
            ForEach(sideKeys, id: \.self) { key in
                cardBody(items[CYPeekCarouselMath.index(key: key, count: count)], role: .reflection, distance: Double(key) - p)
                    .modifier(CYPeekTransform(distance: Double(key) - p, unit: unit, single: false))
            }
        }
        .frame(width: width, height: cardHeight, alignment: .top)
        .scaleEffect(x: -1, y: 1, anchor: UnitPoint(x: width > 0 ? axis / width : 0.5, y: 0.5))
        .mask(alignment: .topLeading) {
            Rectangle().frame(width: stripWidth, height: height).offset(x: x, y: top)
        }
        .overlay(alignment: .topLeading) {
            CYPeekStripChrome(side: side, highlight: highlight)
                .frame(width: stripWidth, height: height)
                .offset(x: x, y: top)
        }
        .opacity(visible ? 1 : 0)
        .animation(CYMotion.fade, value: visible)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Gesture

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isTouching) { _, state, _ in state = true }
            .onChanged { value in changed(value) }
            .onEnded { value in ended(value) }
    }

    private func changed(_ value: DragGesture.Value) {
        if touch == nil { begin() }
        guard var current = touch else { return }
        let dx = Double(value.translation.width)
        let dy = Double(value.translation.height)
        if !current.dragging && !current.scrolling {
            if abs(dx) > 6 && abs(dx) > abs(dy) {
                current.dragging = true
                suppressTap = true
            } else if abs(dx) > 8 || abs(dy) > 8 {
                current.scrolling = true
                suppressTap = true
            }
        }
        touch = current
        // Reduce Motion: no travel under the finger; the release cross-fades.
        guard current.dragging, !reduceMotion else { return }
        let next = CYPeekCarouselMath.dragPosition(start: current.start, translation: dx, step: step, count: count)
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { position = next }
    }

    private func begin() {
        suppressTap = false
        let now = Date()
        var caught = false
        var resume = position
        if let live = run, !live.isSettled(at: now, epsilon: Self.settleEpsilon) {
            // Catch the row where it is.
            resume = live.to
            position = live.value(at: now)
            run = nil
            caught = true
            suppressTap = true
        }
        touch = Touch(start: position, base: Int(position.rounded()), caught: caught, resume: resume)
    }

    private func ended(_ value: DragGesture.Value) {
        guard let finished = touch else { return }
        touch = nil
        let dx = Double(value.translation.width)
        if finished.dragging {
            let target = CYPeekCarouselMath.releaseTarget(base: finished.base, translation: dx,
                                                          velocity: Double(value.velocity.width),
                                                          position: position, count: count)
            let stretch = count == 1 ? CYPeekCarouselStyle.singleStretch : 1
            settle(to: Double(target), velocity: step > 0 ? -Double(value.velocity.width) / step * stretch : 0)
        } else if finished.caught {
            // A tap that caught the row mid-flight brings the touched card to the centre, otherwise resumes.
            let target = tappedKey(atX: Double(value.location.x), base: Int(position.rounded())) ?? Int(finished.resume.rounded())
            settle(to: Double(clampedKey(target)), velocity: 0)
        }
    }

    private func tappedKey(atX x: Double, base: Int) -> Int? {
        guard width > 0 else { return nil }
        let half = Double(cardWidth) / 2
        let centre = Double(width) / 2
        if abs(x - centre) <= half { return base }
        return x < centre ? base - 1 : base + 1
    }

    // MARK: Moves

    private func clampedKey(_ key: Int) -> Int {
        guard count > 0 else { return 0 }
        if count == 1 { return 0 }
        return CYPeekCarouselMath.wraps(count: count) ? key : min(max(key, 0), count - 1)
    }

    private func tap(key: Int) {
        guard !suppressTap, count > 0 else { return }
        let centreKey = Int(position.rounded())
        if key == centreKey && run == nil {
            onOpen(items[CYPeekCarouselMath.index(key: key, count: count)])
        } else if key != centreKey {
            go(to: key)
        }
    }

    /// A tap on a peeking card, or VoiceOver's increment / decrement.
    private func go(to key: Int) {
        let target = clampedKey(key)
        guard Double(target) != position || run != nil else { return }
        settle(to: Double(target), velocity: nil)
    }

    /// Release on the soft spring from `velocity` (steps per second); nil keeps the velocity already in flight.
    private func settle(to target: Double, velocity: Double?) {
        let now = Date()
        let index = CYPeekCarouselMath.index(key: Int(target.rounded()), count: count)
        if reduceMotion {
            run = nil
            if target != position.rounded() || index != selection {
                withAnimation(CYMotion.Token.exit.reduced) {
                    position = target
                    fadeID += 1
                }
            } else {
                position = target
            }
        } else {
            let start = run.map { $0.retargeted(to: target, strength: .soft, at: now) }
                ?? CYSpringRun(from: position, velocity: velocity ?? 0, to: target, start: now, strength: .soft)
            var next = start
            if let velocity { next.velocity = velocity }
            next.start = now
            run = next
            runID += 1
            position = target
        }
        if index != selection {
            selection = index
            hapticTick += 1
        }
    }

    /// The selection changed from outside (focus on a ticket, a reload): jump there without travel.
    private func follow(selection new: Int) {
        guard count > 0, CYPeekCarouselMath.index(key: Int(position.rounded()), count: count) != new else { return }
        run = nil
        position = Double(CYPeekCarouselMath.key(showing: new, near: position, count: count))
    }

    private func finishRunWhenSettled() async {
        guard let live = run else { return }
        let remaining = live.settleTime(epsilon: Self.settleEpsilon) - Date().timeIntervalSince(live.start)
        if remaining > 0 {
            try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
        }
        guard !Task.isCancelled, run == live else { return }
        run = nil
    }
}

/// `geom()` applied: turn and scale about the edge facing the centre, then the offset; stacking by distance.
private struct CYPeekTransform: ViewModifier {
    let distance: Double
    let unit: Double
    let single: Bool

    func body(content: Content) -> some View {
        let g = CYPeekCarouselMath.geometry(distance: distance)
        let anchor: UnitPoint = g.anchorsTrailing ? .trailing : .leading
        let turn = g.turn * (single ? 0.5 : 1) * CYPeekCarouselStyle.turnSign
        return content
            .rotation3DEffect(.degrees(turn), axis: (x: 0, y: 1, z: 0), anchor: anchor,
                              perspective: CYPeekCarouselStyle.perspective)
            .scaleEffect(g.scale, anchor: anchor)
            .offset(x: CGFloat(g.offset * unit))
            .zIndex(10 - (abs(distance) * 2).rounded())
    }
}

/// The centre card is VoiceOver's adjustable element (increment / decrement change the ticket, activate opens it);
/// a peeking card is a button named next ticket / previous ticket and its title.
private struct CYPeekCardAccessibility: ViewModifier {
    let isCentre: Bool
    let peekLabel: Text?
    let value: Text
    let adjustable: Bool
    let identifier: String
    let adjust: (Bool) -> Void

    func body(content: Content) -> some View {
        if isCentre && adjustable {
            content
                .accessibilityValue(value)
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: adjust(true)
                    case .decrement: adjust(false)
                    @unknown default: break
                    }
                }
                .accessibilityIdentifier(identifier)
        } else if isCentre {
            content
                .accessibilityIdentifier(identifier)
        } else {
            content
                .accessibilityLabel(peekLabel ?? Text(verbatim: ""))
                .accessibilityIdentifier(identifier)
        }
    }
}

/// Glass over the mirrored sliver: a faint vertical sheen, the pass-through highlight, a light inner line and a soft
/// dark outer line.
private struct CYPeekStripChrome: View {
    let side: CYPeekSide
    let highlight: Double

    var body: some View {
        ZStack {
            LinearGradient(stops: [.init(color: .white.opacity(0.06), location: 0),
                                   .init(color: .white.opacity(0), location: 0.4),
                                   .init(color: .white.opacity(0.04), location: 1)],
                           startPoint: .top, endPoint: .bottom)
            Color.white.opacity(highlight)
            HStack(spacing: 0) {
                if side == .next {
                    innerLine
                    Spacer(minLength: 0)
                    outerShade(startPoint: .leading, endPoint: .trailing)
                } else {
                    outerShade(startPoint: .trailing, endPoint: .leading)
                    Spacer(minLength: 0)
                    innerLine
                }
            }
        }
    }

    private var innerLine: some View {
        Rectangle().fill(Color.white.opacity(0.55)).frame(width: 1)
    }

    private func outerShade(startPoint: UnitPoint, endPoint: UnitPoint) -> some View {
        LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: startPoint, endPoint: endPoint)
            .frame(width: 5)
    }
}
