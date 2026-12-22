import CheinAssets
import CheinDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// One round face (`.av`): the server's picture when it sent one, else the first letter on one of the four greys.
struct L19CityFace: View {
    let name: String
    let avatar: URL?
    var key: String = ""
    var size: CGFloat = 66
    var isMe = false

    private var fill: (Color, Color) {
        let faces = L19CityChannelPalette.faces
        let sum = key.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return faces[sum % faces.count]
    }

    var body: some View {
        ZStack {
            if isMe {
                Circle().fill(Color.white)
            } else {
                Circle().fill(LinearGradient(colors: [fill.0, fill.1], startPoint: .topLeading, endPoint: .bottomTrailing))
            }
            Text(verbatim: String(name.prefix(1)))
                .font(size >= 60 ? .title2.weight(.semibold) : .body.weight(.semibold))
                .foregroundStyle(isMe ? Color.black : Color.white)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            if let avatar, !isMe {
                AsyncImage(url: avatar) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() }
                }
                .clipShape(Circle())
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// An open seat: a dashed ring with +.
struct L19CityOpenSeat: View {
    var size: CGFloat = 66

    var body: some View {
        Circle()
            .strokeBorder(L19CityChannelPalette.dashed, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            .overlay(Image(systemName: "plus").font(.title3).foregroundStyle(L19CityChannelPalette.secondary))
            .frame(width: size, height: size)
    }
}

/// The character in the middle of the circle, on its glow (`.orb .cc`). The stills come from lane city-pet's assets; while
/// they are not in the bundle only the glow is drawn.
struct L19CityFigure: View {
    let pose: Int

    #if canImport(UIKit)
    private var image: UIImage? {
        for path in ["city-pet/cat\(pose).png", "dolls/cat\(pose).png", "cat\(pose).png"] {
            if let image = CheinAssets.uiImage(path) { return image }
        }
        return nil
    }
    #endif

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [L19CityChannelPalette.glowInner, L19CityChannelPalette.glowOuter, .clear],
                                     center: .center, startRadius: 0, endRadius: 150))
                .frame(width: 300, height: 300)
            #if canImport(UIKit)
            if let image {
                Image(uiImage: image).resizable().scaledToFit().frame(width: 92, height: 109)
            }
            #endif
        }
        .accessibilityHidden(true)
    }
}

/// Fixed places around the character, measured from the middle (the first four are the phone's C2 faces, 320 pt wide).
/// A person keeps their slot (`L19CityPlayRules.slots`). Slots 0–7 are full size, 8–19 a smaller outer ring.
enum L19CityOrbit {
    static let height: CGFloat = 360

    static func point(_ slot: Int) -> CGPoint {
        let inner: [CGPoint] = [
            CGPoint(x: -86, y: -78), CGPoint(x: 86, y: -92), CGPoint(x: -96, y: 70), CGPoint(x: 94, y: 62),
            CGPoint(x: 0, y: -132), CGPoint(x: 0, y: 128), CGPoint(x: -140, y: -6), CGPoint(x: 140, y: -14)
        ]
        if slot < inner.count { return inner[slot] }
        let k = Double(slot - inner.count)
        let angle = (k * 30 + 15) * .pi / 180
        return CGPoint(x: 160 * cos(angle), y: 158 * sin(angle))
    }

    static func size(_ slot: Int) -> CGFloat { slot < 8 ? 66 : 40 }

    /// The four seats of C3 / C5: me at the bottom, then left, right, top (the phones' places).
    static func seat(_ index: Int) -> CGPoint {
        [CGPoint(x: 0, y: 92), CGPoint(x: -98, y: -23), CGPoint(x: 98, y: -23), CGPoint(x: 0, y: -103)][index % 4]
    }
}
