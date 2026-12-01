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
