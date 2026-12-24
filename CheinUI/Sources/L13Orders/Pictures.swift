import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

/// Prototype pictures per fixture (`proto/pages/ticketing-b/00-shared.js` → `img: img('…')`,
/// `zz-opt.js` seat avatars). Paths are relative to `assets/`, exactly as the prototype writes them.
enum L13Pictures {
    static func order(_ id: String) -> String {
        switch id {
        case "o1", "o9": return "fe-night.jpg"
        case "o2": return "flavor-tour.jpg"
        case "o3": return "shanghai-slice.jpg"
        case "o4": return "heat-escape.jpg"
        case "o5": return "midlife-day.jpg"
        case "o6", "o8": return "treasure-hunter.jpg"
        case "o7": return "city-camera.jpg"
        default: return "fe-night.jpg"
        }
    }

    /// `nil` = the prototype draws the route illustration instead of a picture (w5, `img: ''`).
    static func ticket(_ id: String) -> String? {
        switch id {
        case "w1": return "fe-night.jpg"
        case "w2": return "flavor-tour.jpg"
        case "w3": return "shanghai-slice.jpg"
        case "w4": return "midlife-day.jpg"
        case "w6": return "heat-escape.jpg"
        case "w7": return "treasure-hunter.jpg"
        default: return nil
        }
    }

    /// Wallet backdrop: `t.img || 'assets/home-bg.jpg'`.
    static func walletBackdrop(_ id: String) -> String {
        ticket(id) ?? "home-bg.jpg"
    }

    static let linAvatar = "member/memoji-1.webp"
    static let ayouAvatar = "member/memoji-2.webp"
}

/// A live order's cover, or the prototype picture for a sample order. Missing, loading or failed: the dark card
/// colour with the symbol in ink2, as the other modules draw it.
struct L13CoverPicture: View {
    let path: String
    let url: String?

    private var remote: URL? {
        guard let text = url?.trimmingCharacters(in: .whitespacesAndNewlines), text.lowercased().hasPrefix("https://") else { return nil }
        return URL(string: text)
    }

    /// A live order without a cover gets the placeholder, never a bundled sample (QA-404).
    static func showsSample(url: String?, live: Bool) -> Bool { url == nil && !live }

    var body: some View {
        if !Self.showsSample(url: url, live: CheinData.resolve(L13OrdersData.self) != nil) {
            CheinRemotePicture(url: remote, symbol: "ticket", fill: CheinPaper.card, ink: CheinPaper.ink2)
        } else {
            CheinPicture(path)
        }
    }
}

/// Round avatar picture (`.ob-seat img`: 40 pt circle, object-fit cover).
struct L13Avatar: View {
    let path: String
    var size: CGFloat = 40

    var body: some View {
        CheinPicture(path)
            .frame(width: size, height: size)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }
}

/// Rounded cover thumbnail (`.ticketing-b-ob .tu` 118×74 r8, `.lrow img` 112×70 r16).
struct L13Thumb: View {
    let path: String
    let width: CGFloat
    let height: CGFloat
    let radius: CGFloat
    /// Live cover; when set the bundled picture is not drawn underneath.
    var url: String? = nil

    var body: some View {
        L13CoverPicture(path: path, url: url)
            .frame(width: width, height: height)
            .background(CheinPaper.card)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .accessibilityHidden(true)
    }
}
