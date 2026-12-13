import SwiftUI
import CheinAssets

/// Prototype picture paths (relative to `assets/`) for every L02 fixture, exactly as
/// `proto/data.js` and `proto/pages/home-search/00-shared.js` assign them.
enum L02Pic {
    static let avatar = "avatar.jpg"
    static let merchantNode = "home-search/mer1.jpg"
    static let club = "home-search/club.jpg"
    static let shop = "home-search/shop.jpg"
    /// feed.js splash: three rotating ads.
    static let splashAds = ["fe-night.jpg", "home-search/fog.jpg", "home-search/friends.jpg"]
    /// merchant.js upload samples (brand photos cycle through these; license = fe-night).
    static let uploadSamples = ["fe-night.jpg", "shanghai-slice.jpg", "flavor-tour.jpg", "heat-escape.jpg", "midlife-day.jpg", "treasure-hunter.jpg"]
    static let license = "fe-night.jpg"

    /// proto/data.js `P.data.topics[].img`.
    static func topic(_ id: String) -> String {
        switch id {
        case "t1": return "flavor-tour.jpg"
        case "t2": return "shanghai-slice.jpg"
        case "t3": return "heat-escape.jpg"
        case "t4": return "treasure-hunter.jpg"
        case "t5": return "midlife-day.jpg"
        case "t6": return "city-camera.jpg"
        default: return "flavor-tour.jpg"
        }
    }

    /// proto/data.js `P.data.activities[].img` and feed.js activity-list covers.
    static func activity(_ id: String) -> String? {
        switch id {
        case "a1": return "fe-night.jpg"
        case "a2": return "city-camera.jpg"
        case "a3": return "treasure-hunter.jpg"
        default: return nil
        }
    }

    /// feed.js `activity-list` (`EVENTS[].img`; a4 has no cover).
    static func event(_ id: String) -> String? {
        switch id {
        case "a1": return "fe-night.jpg"
        case "a2": return "shanghai-slice.jpg"
        case "a5": return "city-camera.jpg"
        default: return nil
        }
    }

    /// 00-shared.js `xmasCities[].img`.
    static func xmas(_ id: String) -> String {
        switch id {
        case "bj": return "city-camera.jpg"
        case "gz": return "home-search/fog.jpg"
        default: return "fe-night.jpg"
        }
    }

    /// proto/data.js posts.
    static func post(_ id: String) -> String {
        id == "p2" ? "shanghai-slice.jpg" : "fe-night.jpg"
    }

    /// proto/data.js clubs.
    static func clubCover(_ id: String) -> String {
        switch id {
        case "c2": return "shanghai-slice.jpg"
        case "c3": return "flavor-tour.jpg"
        default: return "club_apply_hero.jpg"
        }
    }

    /// search.js `RESULTS[].img` (by type + id).
    static func result(type: String, id: String) -> String {
        switch type {
        case "topic", "template": return topic(id)
        case "activity": return activity(id) ?? "fe-night.jpg"
        case "post": return post(id)
        case "club": return clubCover(id)
        case "merchant": return merchantNode
        default: return "fe-night.jpg"
        }
    }

    /// social.js `FAV_NODES[].img`.
    static func node(_ id: String) -> String {
        switch id {
        case "m2": return "city-camera.jpg"
        default: return merchantNode
        }
    }

    /// 00-shared.js `mapPoints[].img`.
    static func mapPoint(_ id: String) -> String {
        if id == "m1" { return merchantNode }
        return activity(id) ?? "fe-night.jpg"
    }
}

/// Rounded prototype picture used across the lane (aspect-fill, clipped to `radius`).
struct L02Photo: View {
    let path: String
    var radius: CGFloat = 0
    var mode: ContentMode = .fill

    init(_ path: String, radius: CGFloat = 0, mode: ContentMode = .fill) {
        self.path = path
        self.radius = radius
        self.mode = mode
    }

    var body: some View {
        CheinPicture(path, mode: mode)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .accessibilityHidden(true)
    }
}
