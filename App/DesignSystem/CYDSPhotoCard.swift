import SwiftUI

// G11 design system v2 (DESIGN-SYSTEM.md §6.6 and §7; reference docs/design-ref/refs-1201/cardgrad.jpg).
// EVERY photo card puts its text on a true 6-layer exponential progressive blur: the photo transitions
// optically from SHARP → CRISP → SOFT → SOFTER → BLURRY → BLURRED toward the bottom behind the caption.

/// Stepped 6-layer exponential progressive blur overlay for card bottoms (`progressi.ve` reference).
/// Renders 6 stacked blur layers (`0.6 → 1.6 → 3.2 → 6.0 → 10.5 → 17.0 pt`) across `start...1.0`
/// (default `0.46...1.0`), each masked to its own overlapping vertical stop band via `LinearGradient`,
/// plus a bottom-weighted dark legibility scrim (`CYDS.Tone.bg.opacity(0.0 → 0.58)`).
///
/// - Reduce Transparency: renders only the strengthened legibility scrim (no blur).
/// - Reduce Motion: uses a lightweight 3-layer static subset for lower compositing cost.
struct CYProgressiveCardBlur<Content: View>: View {
    private struct BlurBand: Identifiable {
        let id: Int
        let radius: CGFloat
        let beginFraction: CGFloat
        let endFraction: CGFloat
    }

    /// 6 exponentially stepped blur radii (0.6 → 1.6 → 3.2 → 6.0 → 10.5 → 17.0 pt) with overlapping vertical bands
    /// spanning 0.0...1.0 of the blur region (SHARP → CRISP → SOFT → SOFTER → BLURRY → BLURRED).
    private static var progressiveBands: [BlurBand] {
        [
            BlurBand(id: 0, radius: 0.6, beginFraction: 0.00, endFraction: 0.25),
            BlurBand(id: 1, radius: 1.6, beginFraction: 0.16, endFraction: 0.42),
            BlurBand(id: 2, radius: 3.2, beginFraction: 0.32, endFraction: 0.58),
            BlurBand(id: 3, radius: 6.0, beginFraction: 0.48, endFraction: 0.74),
            BlurBand(id: 4, radius: 10.5, beginFraction: 0.64, endFraction: 0.89),
            BlurBand(id: 5, radius: 17.0, beginFraction: 0.78, endFraction: 1.00)
        ]
    }

    /// Lightweight 3-layer static fallback when Reduce Motion is enabled.
    private static var reducedMotionBands: [BlurBand] {
        [
            BlurBand(id: 1, radius: 1.6, beginFraction: 0.00, endFraction: 0.45),
            BlurBand(id: 3, radius: 6.0, beginFraction: 0.34, endFraction: 0.74),
            BlurBand(id: 5, radius: 17.0, beginFraction: 0.65, endFraction: 1.00)
        ]
    }

    private let content: Content
    /// Where the progressive blur starts, as a fraction of the card height from the top (default `0.46`).
    private let start: CGFloat
    /// Maximum opacity of the bottom-weighted legibility scrim (default `0.58`).
    private let scrimOpacity: Double
    /// `true` when the caption on the blur is `CYDS.Tone.onMedia` (white): the scrim is black in both appearances.
    /// `false` (default): the scrim is the page colour (`CYDS.Tone.bg`) for `CYDS.Tone.text` captions. Same in dark.
    private let darkScrim: Bool

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    init(
        start: CGFloat = 0.46,
        scrimOpacity: Double = CYMP.Gradient.compCoverScrim.stops.first?.color.a ?? 0.82,
        darkScrim: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.start = start
        self.scrimOpacity = scrimOpacity
        self.darkScrim = darkScrim
        self.content = content()
    }

    private var clampedStart: CGFloat {
        min(max(start, 0.0), 0.90)
    }

    private var activeBands: [BlurBand] {
        reduceMotion ? Self.reducedMotionBands : Self.progressiveBands
    }

    /// Mini-program parity (owner 12-11): the MP photo card keeps the photo sharp and lays its caption on the
    /// `--cy-comp-cover-scrim` gradient alone, so the blur bands are no longer drawn.
    var body: some View {
        legibilityScrim
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var blurStack: some View {
        ZStack {
            ForEach(activeBands) { band in
                blurLayer(band)
            }
        }
        .compositingGroup()
    }

    private func blurLayer(_ band: BlurBand) -> some View {
        let origin = clampedStart
        let span = 1.0 - origin
        let begin = origin + span * band.beginFraction
        let end = min(origin + span * band.endFraction, 1.0)
        return content
            .blur(radius: band.radius)
            .mask(bandMask(from: begin, to: end))
    }

    private func bandMask(from begin: CGFloat, to end: CGFloat) -> LinearGradient {
        let mid = begin + (end - begin) * 0.52
        return LinearGradient(
            stops: [
                .init(color: .clear, location: begin),
                .init(color: Color.black.opacity(0.55), location: mid),
                .init(color: .black, location: end)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var legibilityScrim: some View {
        let origin = clampedStart
        let span = 1.0 - origin
        let strong = reduceTransparency || contrast == .increased
        let peak = strong ? max(scrimOpacity, 0.85) : scrimOpacity
        let tint = darkScrim ? Color.black : CYDS.Tone.bg
        if darkScrim {
            // `--cy-comp-cover-scrim`: linear-gradient(to top, rgba(0,0,0,.82), rgba(0,0,0,.28) 55%, transparent).
            return LinearGradient(
                stops: [
                    .init(color: tint.opacity(0.0), location: 0),
                    .init(color: tint.opacity(peak * 0.28 / 0.82), location: 0.45),
                    .init(color: tint.opacity(peak), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        return LinearGradient(
            stops: [
                .init(color: tint.opacity(0.0), location: origin),
                .init(color: tint.opacity(peak * 0.28), location: origin + span * 0.42),
                .init(color: tint.opacity(peak * 0.68), location: origin + span * 0.76),
                .init(color: tint.opacity(peak), location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

/// Legacy compatibility wrapper around `CYProgressiveCardBlur` so existing `CYProgressiveBlur(start:) { ... }`
/// call sites automatically inherit the 6-layer exponential progressive blur.
struct CYProgressiveBlur<Photo: View>: View {
    private let photo: Photo
    /// Where the blur starts, as a fraction of the height from the top.
    private let start: CGFloat
    /// See `CYProgressiveCardBlur.darkScrim`: pass `true` under `CYDS.Tone.onMedia` captions.
    private let darkScrim: Bool

    init(start: CGFloat = 0.46, darkScrim: Bool = false, @ViewBuilder photo: () -> Photo) {
        self.start = start
        self.darkScrim = darkScrim
        self.photo = photo()
    }

    var body: some View {
        CYProgressiveCardBlur(start: start, darkScrim: darkScrim) {
            photo
        }
    }
}

/// Photo card: a photo with its caption on the progressive blur. 16 pt radius. The caption is white on the
/// blurred photo in both schemes.
///
///     CYPhotoCard(aspectRatio: 3 / 4) {
///         coverImage.resizable().scaledToFill()
///     } caption: {
///         Text(route.name).cyText(.cardTitle)
///         Text(route.summary).cyText(.meta)
///     }
struct CYPhotoCard<Photo: View, Caption: View>: View {
    private let aspectRatio: CGFloat
    private let photo: Photo
    private let caption: Caption

    /// `aspectRatio` is width / height of the card.
    init(
        aspectRatio: CGFloat = 3 / 4,
        @ViewBuilder photo: () -> Photo,
        @ViewBuilder caption: () -> Caption
    ) {
        self.aspectRatio = aspectRatio
        self.photo = photo()
        self.caption = caption()
    }

    var body: some View {
        // MP `.photo-card`: `--cy-radius-2xl` 44 rpx.
        let shape = RoundedRectangle(cornerRadius: CYMP.Length.radius2xl, style: .continuous)
        return Color.clear
            .aspectRatio(aspectRatio, contentMode: .fit)
            .overlay { photo }
            .overlay { CYProgressiveCardBlur(darkScrim: true) { photo } }
            .overlay(alignment: .bottomLeading) { captionStack }
            .clipShape(shape)
            .contentShape(shape)
    }

    private var captionStack: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            caption
        }
        .foregroundStyle(CYDS.Tone.onMedia)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
    }
}

/// Edge-to-edge full-bleed top hero (0 pt horizontal margin, bleeding behind the top safe area / transparent nav bar)
/// with progressive blur and a seamless gradient fade into `CYDS.Tone.bg` (`#000000` in player dark mode).
///
/// Use inside a `ScrollView { VStack(spacing: 0) { CYFullBleedHero(...); sections } }` so hero artwork never gets
/// trapped inside `List(.insetGrouped)` horizontal card margins.
struct CYFullBleedHero<Photo: View, TopOverlay: View, Caption: View>: View {
    private let height: CGFloat
    private let blurStart: CGFloat
    private let photo: Photo
    private let topOverlay: TopOverlay
    private let caption: Caption

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    init(
        height: CGFloat = 400,
        blurStart: CGFloat = 0.42,
        @ViewBuilder photo: () -> Photo,
        @ViewBuilder topOverlay: () -> TopOverlay,
        @ViewBuilder caption: () -> Caption
    ) {
        self.height = height
        self.blurStart = blurStart
        self.photo = photo()
        self.topOverlay = topOverlay()
        self.caption = caption()
    }

    init(
        height: CGFloat = 400,
        blurStart: CGFloat = 0.42,
        @ViewBuilder photo: () -> Photo,
        @ViewBuilder caption: () -> Caption
    ) where TopOverlay == EmptyView {
        self.height = height
        self.blurStart = blurStart
        self.photo = photo()
        self.topOverlay = EmptyView()
        self.caption = caption()
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .overlay { photo }
                .clipped()
                .overlay { CYProgressiveCardBlur(start: blurStart) { photo } }
                .overlay { bottomMelt }
                .overlay(alignment: .top) { topScrim }
                .overlay(alignment: .top) { topOverlay }
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                caption
            }
            // The caption sits on `bottomMelt`, which fades into the page canvas: page text, not white (light-mode 12-10).
            .foregroundStyle(CYDS.Tone.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.bottom, CYDS.Space.x5)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipped()
    }

    /// Soft top scrim so the status bar and floating glass nav controls stay legible on bright photos.
    private var topScrim: some View {
        LinearGradient(
            stops: [
                // Page-coloured, so the status bar (black in light, white in dark) and the header on it stay legible.
                .init(color: CYDS.Tone.bg.opacity(reduceTransparency ? 0.55 : 0.38), location: 0),
                .init(color: .clear, location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: 112)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Seamless fade into the page canvas so the hero has no hard bottom edge.
    private var bottomMelt: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: max(blurStart, 0.45)),
                .init(color: CYDS.Tone.bg.opacity(0.72), location: 0.84),
                .init(color: CYDS.Tone.bg, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A Revolut-style dark grouped card for `ScrollView`-based pages below a `CYFullBleedHero`.
struct CYGroupedSectionCard<Content: View>: View {
    private let title: LocalizedStringKey?
    private let content: Content

    init(_ title: LocalizedStringKey? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            if let title {
                Text(title)
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(.horizontal, CYDS.Space.x1)
            }
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x4)
            // Liquid Dark (12-10): grouped cards take the Liquid card radius (`CYLiquid.cardRadius`).
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Liquid.cardRadius, style: .continuous))
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }
}

// MARK: - Design System v2: 3D Flip Card (C3), Expandable Photo Node Card (C4) & Ambient Glow

/// Semantic metallic palette for Any Distance / Moonly collectible medals, stamps, and trophy glows.
enum CYCollectiblePalette {
    static let gold = Color(red: 0.96, green: 0.74, blue: 0.30)
    static let champagneLight = Color(red: 1.00, green: 0.93, blue: 0.72)
    static let champagneDeep = Color(red: 0.74, green: 0.50, blue: 0.16)
    static let bronzeSurface = Color(red: 0.17, green: 0.13, blue: 0.08)
    static let obsidianSurface = Color(red: 0.07, green: 0.06, blue: 0.05)
    static let indigo = Color(red: 0.54, green: 0.54, blue: 0.96)
    static let teal = Color(red: 0.24, green: 0.82, blue: 0.76)
    static let coral = Color(red: 0.96, green: 0.50, blue: 0.44)
    static let sky = Color(red: 0.42, green: 0.76, blue: 0.96)
    static let amber = Color(red: 0.90, green: 0.62, blue: 0.34)
    static let all: [Color] = [gold, sky, indigo, teal, coral, amber]
    static func accent(at index: Int) -> Color { all[abs(index) % all.count] }

    /// Badge-wall monogram medal (`.bw-medal__mono--0` indigo through `--5` brown): radial glaze pairs, light to deep.
    static let enamelGlazes: [(Color, Color)] = [
        (Color(red: 52.0 / 255, green: 90.0 / 255, blue: 184.0 / 255), Color(red: 26.0 / 255, green: 47.0 / 255, blue: 102.0 / 255)),
        (Color(red: 30.0 / 255, green: 126.0 / 255, blue: 87.0 / 255), Color(red: 13.0 / 255, green: 66.0 / 255, blue: 44.0 / 255)),
        (Color(red: 155.0 / 255, green: 49.0 / 255, blue: 63.0 / 255), Color(red: 82.0 / 255, green: 20.0 / 255, blue: 30.0 / 255)),
        (Color(red: 158.0 / 255, green: 104.0 / 255, blue: 38.0 / 255), Color(red: 82.0 / 255, green: 51.0 / 255, blue: 13.0 / 255)),
        (Color(red: 34.0 / 255, green: 111.0 / 255, blue: 115.0 / 255), Color(red: 15.0 / 255, green: 59.0 / 255, blue: 62.0 / 255)),
        (Color(red: 90.0 / 255, green: 82.0 / 255, blue: 76.0 / 255), Color(red: 42.0 / 255, green: 37.0 / 255, blue: 34.0 / 255)),
    ]
    /// The monogram medal's gold ring and ivory initial.
    static let enamelGold = Color(red: 214.0 / 255, green: 166.0 / 255, blue: 70.0 / 255)
    static let enamelIvory = Color(red: 247.0 / 255, green: 242.0 / 255, blue: 230.0 / 255)

    static var champagneMetallic: LinearGradient {
        LinearGradient(
            colors: [champagneLight, gold, amber, champagneDeep, gold],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var champagneRim: AngularGradient {
        AngularGradient(
            colors: [gold, champagneLight, amber, champagneDeep, gold, champagneLight, gold],
            center: .center
        )
    }
}

/// Subtle Any Distance / Moonly ambient radial glow behind trophies, medals, or focal cards.
struct CYAmbientGlow: View {
    let color: Color
    var radius: CGFloat = 140
    var opacity: Double = 0.28

    var body: some View {
        RadialGradient(
            colors: [color.opacity(opacity), color.opacity(opacity * 0.35), .clear],
            center: .center,
            startRadius: 4,
            endRadius: radius
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Gleaming champagne-gold metallic collectible seal for completion / settle ceremonies.
struct CYCollectibleSeal: View {
    var size: CGFloat = 152

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [CYCollectiblePalette.bronzeSurface, CYCollectiblePalette.obsidianSurface],
                        center: .topLeading,
                        startRadius: size * 0.08,
                        endRadius: size * 0.62
                    )
                )
                .overlay {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [CYCollectiblePalette.champagneLight.opacity(0.22), .clear, CYCollectiblePalette.gold.opacity(0.10)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay {
                    Circle()
                        .strokeBorder(CYCollectiblePalette.champagneRim, lineWidth: 2.5)
                }
                .overlay {
                    Circle()
                        .inset(by: 7)
                        .strokeBorder(CYCollectiblePalette.gold.opacity(0.32), lineWidth: 1)
                }

            Image(systemName: "checkmark.seal.fill")
                .resizable()
                .scaledToFit()
                .frame(width: size * 0.56, height: size * 0.56)
                .foregroundStyle(CYCollectiblePalette.champagneMetallic)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// C3 — Interactive 3D tap-to-flip story / character card (`rotation3DEffect` + spring + haptic).
/// Front shows visual cover + title; tapping flips smoothly in 3D space to reveal the story hook / back detail.
struct CY3DFlipCard<Front: View, Back: View>: View {
    private let width: CGFloat
    private let height: CGFloat
    private let front: Front
    private let back: Back
    @State private var isFlipped = false
    @State private var flipTick = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        width: CGFloat = 220,
        height: CGFloat = 280,
        @ViewBuilder front: () -> Front,
        @ViewBuilder back: () -> Back
    ) {
        self.width = width
        self.height = height
        self.front = front()
        self.back = back()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        Button {
            flipTick += 1
            withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : CYMotion.snappy) {
                isFlipped.toggle()
            }
        } label: {
            ZStack {
                front
                    .frame(width: width, height: height)
                    .clipShape(shape)
                    .opacity(isFlipped ? 0 : 1)
                    .rotation3DEffect(
                        .degrees(reduceMotion ? 0 : (isFlipped ? 180 : 0)),
                        axis: (x: 0, y: 1, z: 0),
                        perspective: 0.55
                    )

                back
                    .frame(width: width, height: height)
                    .clipShape(shape)
                    .opacity(isFlipped ? 1 : 0)
                    .rotation3DEffect(
                        .degrees(reduceMotion ? 0 : (isFlipped ? 0 : -180)),
                        axis: (x: 0, y: 1, z: 0),
                        perspective: 0.55
                    )
            }
            .overlay(shape.strokeBorder(CYDS.Tone.text.opacity(0.12), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .light), trigger: flipTick)
    }
}

/// C4 — Photo-led route / chapter node card that starts clean and expands smoothly on tap (spring + haptic).
struct CYExpandableNodeCard<Thumbnail: View, ExpandedContent: View>: View {
    let index: Int
    let title: String
    let subtitle: String?
    let badge: String?
    let thumbnail: Thumbnail
    let expandedContent: ExpandedContent
    @State private var isExpanded: Bool
    @State private var toggleTick = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        index: Int,
        title: String,
        subtitle: String? = nil,
        badge: String? = nil,
        initiallyExpanded: Bool = false,
        @ViewBuilder thumbnail: () -> Thumbnail,
        @ViewBuilder expandedContent: () -> ExpandedContent
    ) {
        self.index = index
        self.title = title
        self.subtitle = subtitle
        self.badge = badge
        self._isExpanded = State(initialValue: initiallyExpanded)
        self.thumbnail = thumbnail()
        self.expandedContent = expandedContent()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            Button {
                toggleTick += 1
                withAnimation(reduceMotion ? nil : CYMotion.smooth) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: CYDS.Space.x3) {
                    ZStack(alignment: .topLeading) {
                        Color.clear
                            .frame(width: 72, height: 72)
                            .overlay { thumbnail }
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        Text(verbatim: "\(index)")
                            .cyText(.micro, weight: .bold)
                            .monospacedDigit()
                            .foregroundStyle(CYDS.Tone.onMedia)
                            .frame(width: 22, height: 22)
                            .background(Color.black.opacity(0.72), in: Circle())
                            .padding(4)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        if let badge, !badge.isEmpty {
                            Text(verbatim: badge)
                                .cyText(.micro, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text3)
                        }
                        Text(verbatim: title)
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text)
                            .lineLimit(2)
                        if let subtitle, !subtitle.isEmpty {
                            Text(verbatim: subtitle)
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text3)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .padding(CYDS.Space.x3)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    Divider().overlay(CYDS.Tone.hairline)
                    expandedContent
                }
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.bottom, CYDS.Space.x3)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(CYDS.Tone.card, in: shape)
        .overlay(shape.strokeBorder(CYDS.Tone.text.opacity(0.06), lineWidth: 0.5))
        .sensoryFeedback(.selection, trigger: toggleTick)
    }
}

// MARK: - Interactive 3D Badge / Stamp Detail Modal (@CollectUI Photo Stamp)

/// Physical postage-stamp silhouette with evenly spaced semi-circular perforation notches along all 4 sides.
struct CYPostageStampShape: Shape {
    var notchRadius: CGFloat = 5.5
    var notchSpacing: CGFloat = 17

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let r = min(notchRadius, min(rect.width, rect.height) * 0.1)
        let cornerMargin = r * 1.4

        func centers(from start: CGFloat, to end: CGFloat) -> [CGFloat] {
            let span = (end - start) - 2 * cornerMargin
            guard span > r * 2 else { return [] }
            let count = max(1, Int(floor(span / max(notchSpacing, r * 2.4))))
            let step = span / CGFloat(count)
            return (0..<count).map { start + cornerMargin + step * (CGFloat($0) + 0.5) }
        }

        path.move(to: CGPoint(x: rect.minX, y: rect.minY))

        // Top edge (left -> right): notches dip inward
        for cx in centers(from: rect.minX, to: rect.maxX) {
            path.addLine(to: CGPoint(x: cx - r, y: rect.minY))
            path.addArc(
                center: CGPoint(x: cx, y: rect.minY),
                radius: r,
                startAngle: .degrees(180),
                endAngle: .degrees(0),
                clockwise: true
            )
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))

        // Right edge (top -> bottom): notches dip inward
        for cy in centers(from: rect.minY, to: rect.maxY) {
            path.addLine(to: CGPoint(x: rect.maxX, y: cy - r))
            path.addArc(
                center: CGPoint(x: rect.maxX, y: cy),
                radius: r,
                startAngle: .degrees(270),
                endAngle: .degrees(90),
                clockwise: true
            )
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))

        // Bottom edge (right -> left): notches dip inward
        for cx in centers(from: rect.minX, to: rect.maxX).reversed() {
            path.addLine(to: CGPoint(x: cx + r, y: rect.maxY))
            path.addArc(
                center: CGPoint(x: cx, y: rect.maxY),
                radius: r,
                startAngle: .degrees(0),
                endAngle: .degrees(180),
                clockwise: true
            )
        }
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))

        // Left edge (bottom -> top): notches dip inward
        for cy in centers(from: rect.minY, to: rect.maxY).reversed() {
            path.addLine(to: CGPoint(x: rect.minX, y: cy + r))
            path.addArc(
                center: CGPoint(x: rect.minX, y: cy),
                radius: r,
                startAngle: .degrees(90),
                endAngle: .degrees(270),
                clockwise: true
            )
        }

        path.closeSubpath()
        return path
    }
}

/// Wavy parallel postal cancellation lines rendered at the top-right corner of the stamped postmark.
private struct CYPostmarkWavesShape: Shape {
    var lineCount: Int = 4
    var amplitude: CGFloat = 2.6
    var cycles: CGFloat = 3.0

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard lineCount > 0, rect.width > 0, rect.height > 0 else { return path }
        let usableHeight = max(rect.height - amplitude * 2, 1)
        let rowStep = lineCount > 1 ? usableHeight / CGFloat(lineCount - 1) : 0
        let sampleCount = 36

        for row in 0..<lineCount {
            let baseY = rect.minY + amplitude + CGFloat(row) * rowStep
            for step in 0...sampleCount {
                let progress = CGFloat(step) / CGFloat(sampleCount)
                let x = rect.minX + progress * rect.width
                let angle = progress * cycles * .pi * 2
                let y = baseY + sin(angle) * amplitude
                let point = CGPoint(x: x, y: y)
                if step == 0 {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
        }
        return path
    }
}

/// Parsed postmark date components (`MAY` / `18` / `2026`) extracted from `CYBadgeStampItem.unlockedDate`.
private struct CYPostmarkDateParts: Equatable {
    let month: String
    let day: String
    let year: String

    private static let monthLabels = [
        "JAN", "FEB", "MAR", "APR", "MAY", "JUN",
        "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"
    ]

    static func parse(_ raw: String?) -> CYPostmarkDateParts {
        if let raw, !raw.isEmpty {
            let numbers = raw.split { !$0.isNumber }.compactMap { Int($0) }
            if numbers.count >= 3 {
                let first = numbers[0]
                let second = numbers[1]
                let third = numbers[2]
                if first >= 1900 && (1...12).contains(second) && (1...31).contains(third) {
                    return CYPostmarkDateParts(
                        month: monthLabels[second - 1],
                        day: String(format: "%02d", third),
                        year: "\(first)"
                    )
                }
            }
        }
        let now = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        let monthIndex = max(1, min(12, now.month ?? 5)) - 1
        let dayValue = max(1, min(31, now.day ?? 18))
        let yearValue = now.year ?? 2026
        return CYPostmarkDateParts(
            month: monthLabels[monthIndex],
            day: String(format: "%02d", dayValue),
            year: "\(yearValue)"
        )
    }
}

/// Model for `CYBadgeStampModal` representing an unlocked or locked collectible stamp / badge.
struct CYBadgeStampItem: Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String?
    let story: String
    let isUnlocked: Bool
    let unlockedDate: String?
    let symbolName: String
    let imageURL: URL?
    let accentIndex: Int
    /// 0.0...1.0 progress shown when locked; nil hides the bar.
    let progress: Double?
    let progressLabel: String?

    init(
        id: String,
        title: String,
        subtitle: String? = nil,
        story: String = "",
        isUnlocked: Bool,
        unlockedDate: String? = nil,
        symbolName: String = "seal.fill",
        imageURL: URL? = nil,
        accentIndex: Int = 0,
        progress: Double? = nil,
        progressLabel: String? = nil
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.story = story
        self.isUnlocked = isUnlocked
        self.unlockedDate = unlockedDate
        self.symbolName = symbolName
        self.imageURL = imageURL
        self.accentIndex = accentIndex
        self.progress = progress
        self.progressLabel = progressLabel
    }
}

/// Tactile dark 3D perforated photo-stamp detail sheet (`@CollectUI` Photo Stamp):
/// - Real scalloped postage-stamp edge (`CYPostageStampShape`)
/// - Tap-to-stamp spring recoil + heavy impact haptic toggling the postal cancellation overlay
///   (wavy top-right lines, centered day flanked by month/year, rotating bottom-left postmark seal)
/// - Dual-axis finger-drag 3D tilt (`rotation3DEffect`) + live moving specular highlight sheen + spring snap-back
/// - Floating OLED dark glass `添加笔记...` input pill at the bottom; NO `✕` close button
struct CYBadgeStampModal: View {
    let item: CYBadgeStampItem
    var doneTitle: String = cyDSDefaultCopy("action.done", "Done")
    var detailTitle: String? = nil
    var onOpenDetail: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGSize = .zero
    @State private var isDragging = false
    @State private var tiltPulse = 0
    @State private var isStamped: Bool
    @State private var stampPressScale: CGFloat = 1.0
    @State private var stampPressTick = 0
    @State private var sealRotation: Double = 0
    @State private var noteText = ""
    @State private var noteSavedTick = 0
    @FocusState private var isNoteFocused: Bool

    init(
        item: CYBadgeStampItem,
        doneTitle: String = cyDSDefaultCopy("action.done", "Done"),
        detailTitle: String? = nil,
        onOpenDetail: (() -> Void)? = nil
    ) {
        self.item = item
        self.doneTitle = doneTitle
        self.detailTitle = detailTitle
        self.onOpenDetail = onOpenDetail
        self._isStamped = State(initialValue: item.isUnlocked)
    }

    private var accent: Color {
        CYCollectiblePalette.accent(at: item.accentIndex)
    }

    private var dateParts: CYPostmarkDateParts {
        CYPostmarkDateParts.parse(item.unlockedDate)
    }

    private var tiltX: Double {
        guard !reduceMotion else { return 0 }
        return min(max(Double(-dragOffset.height / 7), -22), 22)
    }

    private var tiltY: Double {
        guard !reduceMotion else { return 0 }
        return min(max(Double(dragOffset.width / 7), -22), 22)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x5) {
                stampStage
                    .padding(.top, CYDS.Space.x3)

                VStack(spacing: CYDS.Space.x2) {
                    Text(verbatim: item.title)
                        .cyText(.pageTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)

                    statusPillRow
                }

                if item.isUnlocked, let date = item.unlockedDate, !date.isEmpty {
                    HStack(spacing: CYDS.Space.x2) {
                        Image(systemName: "calendar")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text3)
                            .accessibilityHidden(true)
                        Text(verbatim: date)
                            .cyText(.meta)
                            .monospacedDigit()
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }

                if !item.story.isEmpty {
                    Text(verbatim: item.story)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CYDS.Space.x2)
                }

                if !item.isUnlocked, let progress = item.progress {
                    lockedProgressBar(progress)
                }

                if let onOpenDetail {
                    Button {
                        onOpenDetail()
                    } label: {
                        (detailTitle.map { Text(verbatim: $0) } ?? Text("cy.ds.badgeStamp.viewDetails"))
                            .cyText(.label)
                            .foregroundStyle(CYDS.Tone.link)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, CYDS.Space.x1)
                    .accessibilityIdentifier("objects.badge.detail.full")
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CYDS.Space.x5)
            .padding(.bottom, CYDS.Size.button + CYDS.Space.x8)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CYDS.Tone.card.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            noteInputBar
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CYDS.Tone.card)
        .cyPlainPlayer()
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: tiltPulse)
        .sensoryFeedback(.impact(weight: .heavy), trigger: stampPressTick)
        .sensoryFeedback(.success, trigger: noteSavedTick)
    }

    // MARK: - Perforated Postage-Stamp Stage

    private var stampStage: some View {
        ZStack {
            if item.isUnlocked {
                CYAmbientGlow(color: accent, radius: 150, opacity: 0.30)
                    .frame(width: 280, height: 320)
            }

            postageStampCard
                .frame(width: 236, height: 286)
                .rotation3DEffect(.degrees(tiltX), axis: (x: 1, y: 0, z: 0), perspective: 0.55)
                .rotation3DEffect(.degrees(tiltY), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                .scaleEffect((isDragging && !reduceMotion) ? 1.02 : stampPressScale)
                .contentShape(CYPostageStampShape())
                .onTapGesture {
                    triggerStampPress()
                }
                .gesture(tiltDragGesture, including: reduceMotion ? .none : .all)
                .accessibilityAddTraits(.isButton)
        }
        .frame(height: 304)
    }

    private var postageStampCard: some View {
        let stampShape = CYPostageStampShape(notchRadius: 5.5, notchSpacing: 17)
        let innerShape = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)

        return ZStack {
            stampShape
                .fill(stampPaperFill)

            ZStack {
                stampInnerFill
                stampArtwork
                if item.isUnlocked && !reduceMotion {
                    specularSheen
                }
                if isStamped {
                    postmarkOverlay
                        .transition(
                            .asymmetric(
                                insertion: .scale(scale: reduceMotion ? 1.0 : 1.22).combined(with: .opacity),
                                removal: .scale(scale: reduceMotion ? 1.0 : 0.92).combined(with: .opacity)
                            )
                        )
                }
            }
            .clipShape(innerShape)
            .overlay(innerShape.strokeBorder(CYDS.Tone.hairline.opacity(0.55), lineWidth: CYDS.Size.hairline))
            .padding(CYDS.Space.x3)
        }
        .clipShape(stampShape)
        .overlay(stampShape.stroke(stampRimStroke, lineWidth: item.isUnlocked ? 1.2 : 0.8))
    }

    private var stampPaperFill: LinearGradient {
        LinearGradient(
            colors: item.isUnlocked
                ? [CYDS.Tone.raised, CYDS.Tone.bg]
                : [CYDS.Tone.raised.opacity(0.8), CYDS.Tone.bg],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var stampInnerFill: LinearGradient {
        LinearGradient(
            colors: item.isUnlocked
                ? [accent.opacity(0.32), CYCollectiblePalette.obsidianSurface, accent.opacity(0.18)]
                : [CYDS.Tone.raised, CYDS.Tone.bg],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var stampRimStroke: LinearGradient {
        LinearGradient(
            colors: item.isUnlocked
                ? [Color.white.opacity(0.34), accent.opacity(0.42), Color.white.opacity(0.14)]
                : [CYDS.Tone.hairline, CYDS.Tone.hairline.opacity(0.5)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    @ViewBuilder
    private var stampArtwork: some View {
        if let url = item.imageURL {
            CYAsyncImage(url: url) { phase in
                if let image = phase.image {
                    image
                        .resizable()
                        .scaledToFill()
                        .cyLockedArt(!item.isUnlocked)
                } else {
                    stampSymbol
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .overlay {
                LinearGradient(
                    stops: [
                        .init(color: Color.black.opacity(0.18), location: 0),
                        .init(color: .clear, location: 0.4),
                        .init(color: Color.black.opacity(0.36), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        } else {
            stampSymbol
        }
    }

    private var stampSymbol: some View {
        Image(systemName: item.isUnlocked ? item.symbolName : "lock.fill")
            .resizable()
            .scaledToFit()
            .frame(width: 74, height: 74)
            .foregroundStyle(
                LinearGradient(
                    colors: item.isUnlocked
                        ? [CYDS.Tone.onMedia, accent]
                        : [CYDS.Tone.text3, CYDS.Tone.text3.opacity(0.55)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .accessibilityHidden(true)
    }

    // MARK: - Postal Cancellation Overlay

    private var postmarkOverlay: some View {
        ZStack {
            // Top-right wavy cancellation lines
            CYPostmarkWavesShape(lineCount: 4, amplitude: 2.5, cycles: 3.0)
                .stroke(
                    CYDS.Tone.text.opacity(0.76),
                    style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round)
                )
                .frame(width: 96, height: 30)
                .rotationEffect(.degrees(-8))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(.top, CYDS.Space.x4)
                .padding(.trailing, CYDS.Space.x2)

            // Centered date stamp: month | large day | year
            postmarkDateBadge
                .rotationEffect(.degrees(-6))

            // Bottom-left rotating circular postmark seal
            postmarkSealRing
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .padding(.leading, CYDS.Space.x3)
                .padding(.bottom, CYDS.Space.x3)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var postmarkDateBadge: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x2) {
            postmarkSideTag(dateParts.month)

            Text(verbatim: dateParts.day)
                .cyText(.data2XL, weight: .bold)
                .monospacedDigit()
                .foregroundStyle(CYDS.Tone.text.opacity(0.94))

            postmarkSideTag(dateParts.year)
        }
        .padding(.horizontal, CYDS.Space.x3)
        .padding(.vertical, CYDS.Space.x1)
    }

    private func postmarkSideTag(_ value: String) -> some View {
        VStack(spacing: 3) {
            Rectangle()
                .fill(CYDS.Tone.text.opacity(0.62))
                .frame(width: 34, height: 1)
            Text(verbatim: value)
                .cyText(.caption, weight: .bold)
                .monospacedDigit()
                .foregroundStyle(CYDS.Tone.text.opacity(0.88))
            Rectangle()
                .fill(CYDS.Tone.text.opacity(0.62))
                .frame(width: 34, height: 1)
        }
    }

    private var postmarkSealRing: some View {
        ZStack {
            Circle()
                .strokeBorder(CYDS.Tone.text.opacity(0.74), lineWidth: 1.4)
            Circle()
                .inset(by: 5)
                .strokeBorder(
                    CYDS.Tone.text.opacity(0.58),
                    style: StrokeStyle(lineWidth: 1, dash: [3, 3])
                )
            VStack(spacing: 1) {
                Text(verbatim: "CHENGYIN")
                    .cyText(.micro, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text.opacity(0.82))
                Image(systemName: "star.fill")
                    .cyText(.micro)
                    .foregroundStyle(CYDS.Tone.text.opacity(0.72))
                Text(verbatim: "POST")
                    .cyText(.micro, weight: .bold)
                    .foregroundStyle(CYDS.Tone.text.opacity(0.76))
            }
            .scaleEffect(0.76)
        }
        .frame(width: 68, height: 68)
        .rotationEffect(.degrees(reduceMotion ? -14 : (sealRotation - 14)))
    }

    /// Live moving specular highlight sheen tracking finger tilt across the stamp surface.
    private var specularSheen: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0.22),
                .init(color: Color.white.opacity(0.32), location: 0.48),
                .init(color: CYCollectiblePalette.champagneLight.opacity(0.20), location: 0.56),
                .init(color: .clear, location: 0.78)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .frame(width: 320, height: 340)
        .offset(x: reduceMotion ? 0 : dragOffset.width * 0.75, y: reduceMotion ? 0 : dragOffset.height * 0.75)
        .blendMode(.plusLighter)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Floating OLED Dark Glass Note Input Bar

    private var noteInputBar: some View {
        HStack(spacing: CYDS.Space.x2) {
            Image(systemName: "pencil.line")
                .cyText(.label, weight: .medium)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityHidden(true)

            TextField(
                "",
                text: $noteText,
                prompt: Text("cy.ds.badgeStamp.notePlaceholder").foregroundStyle(CYDS.Tone.text3)
            )
            .cyText(.bodyCompact)
            .foregroundStyle(CYDS.Tone.text)
            .focused($isNoteFocused)
            .submitLabel(.done)
            .onSubmit {
                commitNote()
            }

            if !noteText.isEmpty || isNoteFocused {
                Button {
                    commitNote()
                } label: {
                    Image(systemName: "checkmark")
                        .cyText(.caption, weight: .bold)
                        .foregroundStyle(CYDS.Tone.onAccent)
                        .frame(width: 30, height: 30)
                        .background(CYDS.Tone.accent, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: doneTitle))
            }
        }
        .padding(.horizontal, CYDS.Space.x4)
        .frame(height: CYDS.Size.button)
        .cyGlass(in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(CYDS.Tone.hairline.opacity(0.55), lineWidth: CYDS.Size.hairline)
        )
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.bottom, CYDS.Space.x3)
    }

    private func commitNote() {
        isNoteFocused = false
        if !noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            noteSavedTick += 1
        }
    }

    // MARK: - Metadata & Progress

    private var statusPillRow: some View {
        HStack(spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x1) {
                Image(systemName: item.isUnlocked ? "checkmark.seal.fill" : "lock.fill")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(item.isUnlocked ? CYDS.Tone.success : CYDS.Tone.text3)
                    .accessibilityHidden(true)
                (item.isUnlocked ? Text("cy.ds.badgeStamp.unlocked") : Text("cy.ds.badgeStamp.locked"))
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(item.isUnlocked ? CYDS.Tone.text : CYDS.Tone.text2)
            }
            .padding(.horizontal, CYDS.Space.x3)
            .padding(.vertical, CYDS.Space.x1)
            .background(CYDS.Tone.raised, in: Capsule())

            if let subtitle = item.subtitle, !subtitle.isEmpty {
                Text(verbatim: subtitle)
                    .cyText(.caption, weight: .medium)
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(.horizontal, CYDS.Space.x3)
                    .padding(.vertical, CYDS.Space.x1)
                    .background(CYDS.Tone.raised, in: Capsule())
            }
        }
    }

    private func lockedProgressBar(_ rawProgress: Double) -> some View {
        let clamped = min(max(rawProgress, 0), 1)
        return VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack {
                (item.progressLabel.map { Text(verbatim: $0) } ?? Text("cy.ds.badgeStamp.progress"))
                    .cyText(.caption, weight: .medium)
                    .foregroundStyle(CYDS.Tone.text2)
                Spacer(minLength: 0)
                Text(verbatim: "\(Int((clamped * 100).rounded()))%")
                    .cyText(.caption, weight: .semibold)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(CYDS.Tone.raised)
                    Capsule()
                        .fill(accent)
                        .frame(width: max(6, proxy.size.width * clamped))
                }
            }
            .frame(height: 6)
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.bg, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    // MARK: - Gestures & Stamp Press Choreography

    private func triggerStampPress() {
        stampPressTick += 1
        if reduceMotion {
            withAnimation(CYMotion.fade) {
                isStamped.toggle()
            }
            return
        }
        withAnimation(CYMotion.press) {
            stampPressScale = 0.94
        }
        withAnimation(isStamped ? CYMotion.snappy : CYMotion.celebrate) {
            isStamped.toggle()
            sealRotation += 180
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(110))
            withAnimation(CYMotion.celebrate) {
                stampPressScale = 1.0
            }
        }
    }

    private var tiltDragGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard !reduceMotion else { return }
                if !isDragging {
                    isDragging = true
                    tiltPulse += 1
                }
                dragOffset = value.translation
            }
            .onEnded { _ in
                guard !reduceMotion else { return }
                tiltPulse += 1
                withAnimation(reduceMotion ? nil : CYMotion.snappy) {
                    isDragging = false
                    dragOffset = .zero
                }
            }
    }
}
