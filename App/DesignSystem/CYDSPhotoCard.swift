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
