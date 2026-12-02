import SwiftUI

// G11 design system v2 (DESIGN-SYSTEM.md §6.6 and §7; reference docs/design-ref/refs-1201/cardgrad.jpg).
// EVERY photo card puts its text on a progressive blur: the photo gets blurrier and darker toward the bottom.
// It is layered blurs with gradient masks (SwiftUI has no variable blur), implemented here once.

/// The progressive blur of a photo: three blurred copies of the photo, each masked to start lower and blur
/// more, plus a soft darkening so white text keeps its contrast. Lay it over the photo at the same size.
/// Reduce Transparency: a plain dark ramp, no blur.
struct CYProgressiveBlur<Photo: View>: View {
    private let photo: Photo
    /// Where the blur starts, as a fraction of the height from the top.
    private let start: CGFloat

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    init(start: CGFloat = 0.45, @ViewBuilder photo: () -> Photo) {
        self.start = start
        self.photo = photo()
    }

    var body: some View {
        ZStack {
            if !reduceTransparency {
                layer(radius: 3, from: start)
                layer(radius: 9, from: start + 0.15)
                layer(radius: 22, from: start + 0.3)
            }
            darken
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func layer(radius: CGFloat, from begin: CGFloat) -> some View {
        photo
            .blur(radius: radius)
            .mask(ramp(from: begin, to: min(begin + 0.25, 1)))
    }

    private var darken: some View {
        let strong = reduceTransparency || contrast == .increased
        let end = Color.black.opacity(strong ? 0.85 : 0.5)
        return LinearGradient(
            stops: [
                .init(color: .clear, location: start),
                .init(color: end, location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private func ramp(from begin: CGFloat, to end: CGFloat) -> LinearGradient {
        LinearGradient(
            stops: [
                .init(color: .clear, location: begin),
                .init(color: .black, location: end)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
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
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        return Color.clear
            .aspectRatio(aspectRatio, contentMode: .fit)
            .overlay { photo }
            .overlay { CYProgressiveBlur { photo } }
            .overlay(alignment: .bottomLeading) { captionStack }
            .clipShape(shape)
            .contentShape(shape)
    }

    private var captionStack: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            caption
        }
        .foregroundStyle(Color.white)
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
                .overlay { CYProgressiveBlur(start: blurStart) { photo } }
                .overlay { bottomMelt }
                .overlay(alignment: .top) { topScrim }
                .overlay(alignment: .top) { topOverlay }
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                caption
            }
            .foregroundStyle(Color.white)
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
                .init(color: Color.black.opacity(reduceTransparency ? 0.55 : 0.38), location: 0),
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
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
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
            .overlay(shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5))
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
                            .foregroundStyle(Color.white)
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
        .overlay(shape.strokeBorder(Color.white.opacity(0.06), lineWidth: 0.5))
        .sensoryFeedback(.selection, trigger: toggleTick)
    }
}

// MARK: - Interactive 3D Badge / Stamp Detail Modal (@CollectUI Photo Stamp)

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

/// Tactile dark 3D badge / stamp detail sheet (`@CollectUI` Photo Stamp):
/// - NO `✕` close button: native drag-to-dismiss + bottom 52 pt solid white `完成` pill
/// - 160×160 sculpted metallic medallion with radial ambient glow (`CYCollectiblePalette`)
/// - Dual-axis finger-drag 3D tilt (`rotation3DEffect`) + live moving specular highlight sheen + spring snap-back (`CYMotion.snappy`)
/// - Soft tactile haptic pulse via `.sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: tiltPulse)`
struct CYBadgeStampModal: View {
    let item: CYBadgeStampItem
    var doneTitle: String = "完成"
    var detailTitle: String? = nil
    var onOpenDetail: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGSize = .zero
    @State private var isDragging = false
    @State private var tiltPulse = 0

    private var accent: Color {
        CYCollectiblePalette.accent(at: item.accentIndex)
    }

    private var tiltX: Double {
        guard !reduceMotion else { return 0 }
        return min(max(Double(-dragOffset.height / 7), -24), 24)
    }

    private var tiltY: Double {
        guard !reduceMotion else { return 0 }
        return min(max(Double(dragOffset.width / 7), -24), 24)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x5) {
                medallionStage
                    .padding(.top, CYDS.Space.x4)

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
                        Text(verbatim: detailTitle ?? "查看完整详情")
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
        .background(CYDS.Tone.card.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                Divider()
                    .overlay(CYDS.Tone.hairline)
                Button {
                    dismiss()
                } label: {
                    Text(verbatim: doneTitle)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary, fullWidth: true))
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x2)
                .padding(.bottom, CYDS.Space.x4)
            }
            .background(CYDS.Tone.bg)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CYDS.Tone.card)
        .cyPlainPlayer()
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: tiltPulse)
    }

    private var medallionStage: some View {
        ZStack {
            if item.isUnlocked {
                CYAmbientGlow(color: accent, radius: 118, opacity: 0.34)
                    .frame(width: 224, height: 224)
            }
            medallionDisc
                .frame(width: 160, height: 160)
                .rotation3DEffect(.degrees(tiltX), axis: (x: 1, y: 0, z: 0), perspective: 0.55)
                .rotation3DEffect(.degrees(tiltY), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                .scaleEffect((isDragging && !reduceMotion) ? 1.03 : 1.0)
                .gesture(tiltDragGesture, including: reduceMotion ? .none : .all)
        }
        .frame(height: 196)
    }

    private var medallionDisc: some View {
        ZStack {
            Circle()
                .fill(discFill)

            medallionArtwork

            if item.isUnlocked && !reduceMotion {
                specularSheen
            }

            Circle()
                .strokeBorder(outerRim, lineWidth: item.isUnlocked ? 3 : 1.5)

            Circle()
                .inset(by: 8)
                .strokeBorder(
                    item.isUnlocked ? accent.opacity(0.36) : CYDS.Tone.hairline.opacity(0.6),
                    style: item.isUnlocked
                        ? StrokeStyle(lineWidth: 1)
                        : StrokeStyle(lineWidth: 1, dash: [4, 4])
                )
        }
        .clipShape(Circle())
    }

    private var discFill: LinearGradient {
        LinearGradient(
            colors: item.isUnlocked
                ? [accent.opacity(0.34), CYCollectiblePalette.obsidianSurface, accent.opacity(0.16)]
                : [CYDS.Tone.raised, CYDS.Tone.bg],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var outerRim: AngularGradient {
        AngularGradient(
            colors: item.isUnlocked
                ? [accent, Color.white.opacity(0.85), accent.opacity(0.55), CYCollectiblePalette.champagneDeep, accent]
                : [CYDS.Tone.hairline, CYDS.Tone.raised, CYDS.Tone.hairline],
            center: .center
        )
    }

    @ViewBuilder
    private var medallionArtwork: some View {
        if let url = item.imageURL {
            CYAsyncImage(url: url) { phase in
                if let image = phase.image {
                    image
                        .resizable()
                        .scaledToFill()
                        .cyLockedArt(!item.isUnlocked)
                } else {
                    medallionSymbol
                }
            }
            .frame(width: 124, height: 124)
            .clipShape(Circle())
        } else {
            medallionSymbol
        }
    }

    private var medallionSymbol: some View {
        Image(systemName: item.isUnlocked ? item.symbolName : "lock.fill")
            .resizable()
            .scaledToFit()
            .frame(width: 66, height: 66)
            .foregroundStyle(
                LinearGradient(
                    colors: item.isUnlocked
                        ? [Color.white, accent]
                        : [CYDS.Tone.text3, CYDS.Tone.text3.opacity(0.55)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .accessibilityHidden(true)
    }

    /// Live moving specular highlight sheen tracking finger tilt across the metallic surface.
    private var specularSheen: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0.22),
                .init(color: Color.white.opacity(0.38), location: 0.48),
                .init(color: CYCollectiblePalette.champagneLight.opacity(0.24), location: 0.56),
                .init(color: .clear, location: 0.78)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .frame(width: 240, height: 240)
        .offset(x: reduceMotion ? 0 : dragOffset.width * 0.75, y: reduceMotion ? 0 : dragOffset.height * 0.75)
        .blendMode(.plusLighter)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var statusPillRow: some View {
        HStack(spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x1) {
                Image(systemName: item.isUnlocked ? "checkmark.seal.fill" : "lock.fill")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(item.isUnlocked ? CYDS.Tone.success : CYDS.Tone.text3)
                    .accessibilityHidden(true)
                Text(verbatim: item.isUnlocked ? "已点亮" : "未解锁")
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
                Text(verbatim: item.progressLabel ?? "解锁进度")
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
