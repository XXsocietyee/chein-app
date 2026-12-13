import CheinDesign
import Foundation

/// 频道 pictures (proto/pages/channel/discord.js `LOOK`, _shared.js `CH.people`).
extension L01Pictures {
    /// `CH.people.hub.avatar` — the 城瘾Hub / official account photo.
    static let cHub = "channel/d_profile.jpg"
    /// `look(c)` fallback banner for a server without its own look.
    static let cDefaultBanner = "clubs-a/club_cover_default.jpg"

    /// `.dc-sv .ic img`: the server's rail icon photo; nil keeps the letter tile (c3 has no icon).
    static func cServerIcon(_ server: String) -> String? {
        switch server {
        case "c1": return "fe-night.jpg"
        case "c2": return "shanghai-slice.jpg"
        case "c4": return cHub
        default: return nil
        }
    }

    /// `.dc-banner` background (center 30% / cover); the page ambient follows it (zz-bg.js hookChannel).
    static func cServerBanner(_ server: String) -> String {
        switch server {
        case "c1": return "fe-night.jpg"
        case "c2": return "shanghai-slice.jpg"
        case "c3": return "treasure-hunter.jpg"
        case "c4": return "city-camera.jpg"
        default: return cDefaultBanner
        }
    }
}
