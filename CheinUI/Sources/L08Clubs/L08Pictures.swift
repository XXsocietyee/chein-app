import SwiftUI
import CheinDesign
import CheinAssets
#if canImport(Photos)
import Photos
#endif

/// Prototype picture helpers for the clubs lane (`proto/pages/clubs-a`).
/// Paths are the prototype's own, relative to `assets/`.
enum L08Pic {
    /// `.clubs-a-cover` height: A.px(420) = 420 * 402 / 750.
    static let coverHeight: CGFloat = 225
    /// `.clubs-a-logo`: A.px(140).
    static let logoSide: CGFloat = 75
    /// `.clubs-a-ev .cv`: A.px(320).
    static let eventCoverHeight: CGFloat = 172
    /// `.clubs-a-post .img`.
    static let postImageHeight: CGFloat = 170

    /// The cover / logo picker pool used by club-create / club-edit (`forms.js`).
    static let pool: [String] = ["fe-night.jpg", "city-camera.jpg", "shanghai-slice.jpg", "treasure-hunter.jpg", "flavor-tour.jpg"]

    /// Legacy picker labels from wave 1 mapped to their pool pictures.
    static func path(forLabel label: String) -> String {
        if label.hasSuffix(".jpg") || label.hasSuffix(".png") || label.hasSuffix(".webp") { return label }
        switch label {
        case "夜色", "Dusk", "Night": return "fe-night.jpg"
        case "相机", "Camera": return "city-camera.jpg"
        case "城市", "City", "City slice": return "shanghai-slice.jpg"
        case "寻宝", "Treasure": return "treasure-hunter.jpg"
        case "风味", "Flavor", "Food": return "flavor-tour.jpg"
        case "拍摄", "Shoot": return "home-bg.jpg"
        default: return ""
        }
    }

    /// `.clubs-a-cover::after` — linear-gradient(rgba(0,0,0,.35), rgba(0,0,0,0) 40%, rgba(0,0,0,.85)).
    static var coverScrim: LinearGradient {
        let ink: Color = CheinPaper.onPrimary
        return LinearGradient(
            stops: [
                Gradient.Stop(color: ink.opacity(0.35), location: 0),
                Gradient.Stop(color: ink.opacity(0), location: 0.4),
                Gradient.Stop(color: ink.opacity(0.85), location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

/// A prototype picture, or the prototype's dark fill (`#222`/`#2a2a2c`) when the fixture has none.
struct L08Photo: View {
    let path: String
    var mode: ContentMode = .fill
    var symbol = "photo"

    /// The prototype's stand-in for a club without a logo (`A.img('d_logo.png')`).
    static let defaultClubMark = "clubs-a/d_logo.png"

    var body: some View {
        if path.isEmpty {
            CheinPaper.card
        } else if path == Self.defaultClubMark {
            // `.clubs-a-logo` / `.clubs-a-clubrow img`: the raised tile behind it. The mark itself is black, which
            // cannot be read on the dark tile, so it is drawn in the light ink (its own shape as the mask).
            CheinPaper.raised
                .overlay {
                    CheinPaper.ink
                        .mask { CheinPicture(path, mode: .fit) }
                        .padding(CheinRadius.xs)
                }
        } else if path.hasPrefix("https://") || path.hasPrefix("http://"), let url = URL(string: path) {
            // Live data (club covers, member avatars) carries remote URLs.
            CheinRemotePicture(url: url, mode: mode, symbol: symbol, fill: CheinPaper.card, ink: CheinPaper.ink2)
        } else {
            CheinPicture(path, mode: mode)
        }
    }
}

/// Round avatar (`img.avatar`, object-fit: cover).
struct L08Face: View {
    let path: String
    var side: CGFloat = 40

    var body: some View {
        Group {
            if path.isEmpty {
                Image(systemName: "person.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(CheinPaper.ink3)
                    .padding(side / 4)
                    .background(CheinColor.secondaryFill)
            } else {
                L08Photo(path: path, symbol: "person.fill")
            }
        }
        .frame(width: side, height: side)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// Rounded-rectangle thumbnail (`object-fit: cover` + border-radius).
struct L08Thumb: View {
    let path: String
    var width: CGFloat
    var height: CGFloat
    var radius: CGFloat = CheinRadius.s

    var body: some View {
        L08Photo(path: path)
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Add-only Photos access, asked when the player taps save. False when denied or nothing to write.
@MainActor
enum L08PhotoSave {
    static func save(_ data: Data?) async -> Bool {
        #if canImport(Photos) && canImport(UIKit)
        guard let data, !data.isEmpty else { return false }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
            }
            return true
        } catch {
            return false
        }
        #else
        return false
        #endif
    }
}
