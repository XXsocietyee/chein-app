import ImageIO
import SwiftUI
import UIKit

/// BWALL-2 (MP badge-wall wxml:48-58 `<image src="{{item.image}}">`): the server badge art, read only through the
/// bounded `ObjectCardImageLoading` (exact origins, size and redirect limits; no `AsyncImage` bypass).
/// Any Distance + Moonly collectible polish: tactile metallic gradient ring, embossed inner sheen,
/// distinct per-badge accent hue, and subtle ambient glow for unlocked discs.
@MainActor struct ObjectBadgeTileArtwork: View {
    let url: String
    let locked: Bool
    var accentIndex: Int = 0

    private static let palette: [(color: Color, symbol: String)] = [
        (CYCollectiblePalette.gold, "rosette"),
        (CYCollectiblePalette.indigo, "sparkles"),
        (CYCollectiblePalette.teal, "compass.drawing"),
        (CYCollectiblePalette.coral, "flame.fill"),
        (CYCollectiblePalette.sky, "star.fill"),
        (CYCollectiblePalette.amber, "crown.fill"),
    ]

    private var spec: (color: Color, symbol: String) {
        Self.palette[abs(accentIndex) % Self.palette.count]
    }

    var body: some View {
        ZStack {
            if !locked {
                CYAmbientGlow(color: spec.color, radius: 54, opacity: 0.28)
            }
            BoundedMediaThumbnail(url: url) {
                tactileFallbackDisc
            }
            .clipShape(Circle())
            .overlay(
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: locked
                                ? [CYDS.Tone.hairline, CYDS.Tone.raised]
                                : [spec.color.opacity(0.95), Color.white.opacity(0.60), spec.color.opacity(0.35)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: locked ? 1 : 2
                    )
            )
            .overlay(
                Circle()
                    .inset(by: 3)
                    .strokeBorder(CYDS.Tone.hairline, lineWidth: 0.5)
            )
        }
        .cyLockedArt(locked)
        .accessibilityHidden(true)
    }

    private var tactileFallbackDisc: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: locked
                            ? [CYDS.Tone.raised, CYDS.Tone.card]
                            : [spec.color.opacity(0.34), CYDS.Tone.card, spec.color.opacity(0.16)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            if !locked {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.white.opacity(0.22), .clear],
                            center: .topLeading,
                            startRadius: 2,
                            endRadius: 48
                        )
                    )
            }
            Image(systemName: spec.symbol)
                .font(.title2.weight(.semibold))
                .foregroundStyle(
                    LinearGradient(
                        colors: locked
                            ? [CYDS.Tone.text3, CYDS.Tone.text3.opacity(0.6)]
                            : [Color.white, spec.color],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
    }
}

/// Small decorative image read through the environment `objectCardMedia` loader only. Until the bytes arrive, or when the
/// loader is absent, the URL is not https, the policy refuses it or decoding fails, the placeholder stays.
@MainActor struct BoundedMediaThumbnail<Placeholder: View>: View {
    let url: String
    @ViewBuilder var placeholder: () -> Placeholder
    @Environment(\.objectCardMedia) private var media
    @State private var image: UIImage?
    @State private var loadedURL: String?

    var body: some View {
        Group {
            if let image, loadedURL == url { Image(uiImage: image).resizable().scaledToFit().accessibilityHidden(true) }
            else { placeholder() }
        }
        .task(id: url) { await load() }
    }

    private func load() async {
        let requested = url
        image = nil; loadedURL = nil
        guard let media, !requested.isEmpty, URL(string: requested)?.scheme == "https" else { return }
        do {
            let data = try await media.image(url: requested)
            try Task.checkCancellation()
            guard data.count <= ObjectCardMediaPolicy.maximumBytes,
                  let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                  let width = properties[kCGImagePropertyPixelWidth] as? NSNumber,
                  let height = properties[kCGImagePropertyPixelHeight] as? NSNumber,
                  width.doubleValue * height.doubleValue <= 16_000_000,
                  let decoded = UIImage(data: data), requested == url else { return }
            image = decoded; loadedURL = requested
        } catch {
            // Cancelled, refused by the media policy or failed: keep the placeholder.
        }
    }
}
