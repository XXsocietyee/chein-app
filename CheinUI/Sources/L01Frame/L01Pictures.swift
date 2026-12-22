import CheinAssets
import CheinDesign
import SwiftUI

/// Per-item prototype pictures (`proto/data.js`, `proto/pages/channel/threads.js`), keyed by fixture id.
/// Paths are relative to `assets/`, exactly as the prototype writes them after `assets/`.
enum L01Pictures {
    /// `P.data.me.avatar`.
    static let meAvatar = "avatar.jpg"
    /// `assets/member/logo.webp` — official / sponsored accounts.
    static let officialFace = "member/logo.webp"
    /// The prototype's `FACES` ring (threads.js / roots.js).
    static let faces = ["member/memoji-1.webp", "member/memoji-2.webp", "member/memoji-3.webp", "avatar.jpg"]
    /// `me` / `post-feed` backdrop (`bg: 'assets/member/profile-hero.jpg'`, zz-bg presets).
    static let profileHero = "member/profile-hero.jpg"
    /// zz-bg.js background presets, in order.
    static let backdropPresets = ["member/profile-hero.jpg", "fe-night.jpg", "home-bg.jpg", "gameplay/ch-9914611.jpg", "gameplay/cover-9913601.jpg", "gameplay/cover-9914301.jpg"]
    /// The dark city map tile (`map:assets/gameplay/map-9914601-dark.jpg`).
    static let darkMap = "gameplay/map-9914601-dark.jpg"

    static func cover(_ name: String) -> String { "topic-template/covers/" + name + ".jpg" }

    static func face(_ index: Int) -> String { faces[((index % faces.count) + faces.count) % faces.count] }

    static func topic(_ id: String) -> String {
        switch id {
        case "t1": return "flavor-tour.jpg"
        case "t2": return "shanghai-slice.jpg"
        case "t3": return "heat-escape.jpg"
        case "t4": return "treasure-hunter.jpg"
        case "t5": return "midlife-day.jpg"
        case "t6": return "city-camera.jpg"
        default: return "fe-night.jpg"
        }
    }

    static func activity(_ id: String) -> String {
        switch id {
        case "a1": return "fe-night.jpg"
        case "a2": return "city-camera.jpg"
        case "a3": return "treasure-hunter.jpg"
        default: return "fe-night.jpg"
        }
    }

    /// A live club without a cover, as the club page draws it (`cl.cover || A.img('club_cover_default.jpg')`).
    static let clubCoverDefault = "clubs-a/club_cover_default.jpg"

    static func club(_ id: String) -> String {
        switch id {
        case "c1": return "club_apply_hero.jpg"
        case "c2": return "shanghai-slice.jpg"
        case "c3": return "flavor-tour.jpg"
        default: return "club_apply_hero.jpg"
        }
    }

    /// Photos of a thread card (`imgs`), by feed id.
    static func feedPhotos(_ id: String) -> [String] {
        switch id {
        case "th-a": return ["fe-night.jpg", "shanghai-slice.jpg", cover("topic-old-movie")]
        case "th-b": return ["city-camera.jpg"]
        case "th-e": return ["flavor-tour.jpg", cover("game-signature-dish"), cover("topic-fe-tea")]
        case "p1": return ["fe-night.jpg"]
        case "p2": return ["shanghai-slice.jpg"]
        case "official": return ["fe-night.jpg", "shanghai-slice.jpg", "flavor-tour.jpg"]
        default: return []
        }
    }

    /// Avatar of a thread card (`face`), by feed id.
    static func feedFace(_ id: String) -> String {
        switch id {
        case "th-a", "th-d": return officialFace
        case "th-b": return faces[1]
        case "th-c": return faces[2]
        case "th-e": return faces[0]
        case "p1": return meAvatar
        case "p2": return faces[2]
        case "official": return faces[1]
        default: return faces[0]
        }
    }

    /// Cover of a thread card's play attachment (`play.img`), by feed id.
    static func feedPlay(_ id: String) -> String? {
        switch id {
        case "th-c": return cover("topic-anomaly-coordinate")
        case "th-d": return cover("topic-treasure-hunter")
        case "th-e": return cover("game-signature-dish")
        default: return nil
        }
    }

    /// `T.recs[].img`, by rec id.
    static func rec(_ id: String) -> String {
        switch id {
        case "zhou": return faces[2]
        case "kiki": return faces[0]
        case "man": return faces[1]
        default: return meAvatar
        }
    }
}

extension L01Fixtures.Topic { var picture: String { L01Pictures.topic(id) } }
extension L01Fixtures.Activity { var picture: String { L01Pictures.activity(id) } }
extension L01Fixtures.Club { var picture: String { L01Pictures.club(id) } }
extension L01Fixtures.Post { var pictures: [String] { L01Pictures.feedPhotos(id) } }
extension L01Fixtures.FeedCard {
    var pictures: [String] { L01Pictures.feedPhotos(id) }
    var face: String { L01Pictures.feedFace(id) }
    var playPicture: String? { L01Pictures.feedPlay(id) }
}
extension L01Fixtures.FeedRec { var picture: String { L01Pictures.rec(id) } }

/// A round avatar picture (`<img class="avatar">`).
struct L01Avatar: View {
    let path: String
    let size: CGFloat

    var body: some View {
        CheinPicture(path)
            .frame(width: size, height: size)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }
}
