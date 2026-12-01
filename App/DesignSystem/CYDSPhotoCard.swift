import SwiftUI

// G11 design system v2 (DESIGN-SYSTEM.md §6.6, reference docs/design-ref/refs-1201/cardgrad.jpg).

/// Photo card: a photo with its text on a progressive blur that grows toward the bottom of the photo, not on a
/// plain black gradient. 16 pt radius. The caption is white on the blurred photo in both schemes.
///
///     CYPhotoCard(aspectRatio: 3 / 4) {
///         CYAsyncImage(url: cover) { $0.image?.resizable().scaledToFill() }
///     } caption: {
///         Text(route.name).cyText(.cardTitle)
///         Text(route.summary).cyText(.meta)
///     }
struct CYPhotoCard<Photo: View, Caption: View>: View {
    private let aspectRatio: CGFloat
    private let photo: Photo
    private let caption: Caption

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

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
            .overlay(alignment: .bottom) { blurBand }
            .overlay(alignment: .bottomLeading) { captionStack }
            .clipShape(shape)
            .contentShape(shape)
    }

    /// The lower part of the photo, blurred more and more toward the bottom: a material whose opacity ramps
    /// from 0 to 1, with a light darkening so white text keeps its contrast on a bright photo.
    private var blurBand: some View {
        GeometryReader { proxy in
            let height = proxy.size.height
            ZStack {
                if reduceTransparency {
                    Rectangle().fill(Color.black.opacity(0.7))
                } else {
                    Rectangle().fill(.ultraThinMaterial)
                    Rectangle().fill(.thinMaterial).mask(ramp(from: 0.45))
                    Rectangle().fill(Color.black.opacity(0.28))
                }
            }
            .mask(ramp(from: 0))
            .frame(height: height * 0.6)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .environment(\.colorScheme, .dark)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func ramp(from start: CGFloat) -> LinearGradient {
        LinearGradient(
            stops: [
                .init(color: .clear, location: start),
                .init(color: .black, location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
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
