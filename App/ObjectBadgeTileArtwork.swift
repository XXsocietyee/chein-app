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
    /// First character of the name when the live wall has neither a pin glyph nor an image.
    /// Nil keeps the metallic disc for a glyph that has no enamel canvas here.
    var monogram: ObjectBadgeMonogram? = nil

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

    /// Live wall (`bw-medal__mono`): no glyph and no image is the name's first character, not the metallic disc.
    private var showsMonogram: Bool {
        monogram != nil && url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        Group {
            if let monogram, showsMonogram {
                monogramDisc(monogram)
            } else {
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
            }
        }
        .accessibilityHidden(true)
    }

    /// badge-wall `.bw-medal__mono--0…5`: six glazes, a gold ring, and a faint line when locked.
    private func monogramDisc(_ face: ObjectBadgeMonogram) -> some View {
        let glaze = Self.glazes[abs(face.tone) % Self.glazes.count]
        return ZStack {
            Circle().fill(
                locked
                    ? AnyShapeStyle(Color.white.opacity(0.05))
                    : AnyShapeStyle(RadialGradient(colors: [glaze.0, glaze.1], center: UnitPoint(x: 0.32, y: 0.28), startRadius: 1, endRadius: 48))
            )
            Text(verbatim: face.text)
                .font(.system(.title, design: .serif).bold())
                .foregroundStyle(locked ? Color.white.opacity(0.36) : Self.enamelIvory)
                .minimumScaleFactor(0.5)
        }
        .padding(6)
        .overlay {
            Circle()
                .strokeBorder(locked ? Color.white.opacity(0.22) : Self.enamelGold, lineWidth: locked ? 1 : 3)
                .padding(6)
        }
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
                .accessibilityHidden(true)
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

    /// `.bw-medal__mono--0` indigo through `--5` brown, as radial glaze pairs.
    private static let glazes: [(Color, Color)] = [
        (Color(red: 52.0 / 255, green: 90.0 / 255, blue: 184.0 / 255), Color(red: 26.0 / 255, green: 47.0 / 255, blue: 102.0 / 255)),
        (Color(red: 30.0 / 255, green: 126.0 / 255, blue: 87.0 / 255), Color(red: 13.0 / 255, green: 66.0 / 255, blue: 44.0 / 255)),
        (Color(red: 155.0 / 255, green: 49.0 / 255, blue: 63.0 / 255), Color(red: 82.0 / 255, green: 20.0 / 255, blue: 30.0 / 255)),
        (Color(red: 158.0 / 255, green: 104.0 / 255, blue: 38.0 / 255), Color(red: 82.0 / 255, green: 51.0 / 255, blue: 13.0 / 255)),
        (Color(red: 34.0 / 255, green: 111.0 / 255, blue: 115.0 / 255), Color(red: 15.0 / 255, green: 59.0 / 255, blue: 62.0 / 255)),
        (Color(red: 90.0 / 255, green: 82.0 / 255, blue: 76.0 / 255), Color(red: 42.0 / 255, green: 37.0 / 255, blue: 34.0 / 255)),
    ]
    private static let enamelGold = Color(red: 214.0 / 255, green: 166.0 / 255, blue: 70.0 / 255)
    private static let enamelIvory = Color(red: 247.0 / 255, green: 242.0 / 255, blue: 230.0 / 255)
}

/// Live badge-wall `badgeInitial` / `monogramTone`. Empty when the wall would draw a glyph or an image instead.
struct ObjectBadgeMonogram: Equatable {
    var text: String
    var tone: Int

    static func face(for badge: ProfileBadgeSelection) -> ObjectBadgeMonogram? {
        guard badge.image.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        switch badge {
        case .identity(let value):
            guard ObjectBadgePinGlyph.glyph(code: value.badgeCode) == nil else { return nil }
            let seed = value.badgeCode.isEmpty ? value.badgeName : value.badgeCode
            return ObjectBadgeMonogram(text: initial(value.badgeName), tone: tone(seed: seed))
        case .medal(let value):
            if value.isAchievement, ObjectBadgePinGlyph.glyph(code: value.badgeCode) != nil { return nil }
            let seed = value.isAchievement
                ? (value.badgeCode.isEmpty ? value.medalName : value.badgeCode)
                : value.medalName
            return ObjectBadgeMonogram(text: initial(value.medalName), tone: tone(seed: seed))
        }
    }

    /// `badgeInitial`: strip a leading run of space and ·•-—《「【(（, else the empty-name character.
    private static func initial(_ name: String) -> String {
        let cleaned = name.replacingOccurrences(
            of: "^[\\s\\u{00B7}\\u{2022}\\-\\u{2014}\\u{300A}\\u{300C}\\u{3010}(\\u{FF08}]+",
            with: "",
            options: .regularExpression
        ).trimmingCharacters(in: .whitespacesAndNewlines)
        if let scalar = cleaned.unicodeScalars.first { return String(scalar) }
        return "\u{5FBD}"
    }

    /// `monogramTone`: uint32 `h = h * 31 + charCodeAt(i)`, then `h % 6`.
    private static func tone(seed: String) -> Int {
        var hash: UInt32 = 0
        for unit in seed.utf16 {
            hash = hash &* 31 &+ UInt32(unit)
        }
        return Int(hash % 6)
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
