import CheinDesign
import Foundation

/// Home / roam pictures that are not per-fixture (proto/pages/home-search/00-shared.js, feed.js).
extension L01Pictures {
    /// A topic (`t…`) or activity (`a…`) id → its own cover (`hs.feedTopics[].img = T[i].img`, `P.data.activities[].img`).
    static func aItem(_ id: String) -> String {
        if id.hasPrefix("a") { return activity(id) }
        return topic(id)
    }

    /// `hs.xmasCities[].img`.
    static func aXmas(_ id: String) -> String {
        switch id {
        case "sh": return "fe-night.jpg"
        case "bj": return "city-camera.jpg"
        default: return "home-search/fog.jpg"
        }
    }

    /// 成为俱乐部 / 成为商家 full-bleed pages.
    static let aClubPage = "home-search/club.jpg"
    static let aShopPage = "home-search/shop.jpg"
}

extension L01HomeData.Reco { var picture: String { L01Pictures.aItem(id) } }
extension L01HomeData.Event { var picture: String { L01Pictures.aItem(id) } }
extension L01HomeData.XmasCity { var picture: String { L01Pictures.aXmas(id) } }
extension L01HomeData.FeedItem { var picture: String { L01Pictures.aItem(id) } }

/// 漫游护照 (proto/pages/roam-journey/passport.js `A(n) = assets/roam-journey/passport/`).
extension L01Pictures {
    /// `PP.tiles[].icon`.
    static func aPassportIcon(_ key: String) -> String {
        switch key {
        case "history": return "roam-journey/passport/history.png"
        case "stamp": return "roam-journey/passport/stamp.png"
        case "seasons": return "badges/set-winter-old.webp"
        default: return "roam-journey/passport/goals.png"
        }
    }

    /// `PP.plays[].cover`.
    static func aPassportCover(_ key: String) -> String {
        switch key {
        case "event": return "roam-journey/passport/event.webp"
        case "routes": return "roam-journey/passport/routes.webp"
        default: return "roam-journey/passport/discover.webp"
        }
    }
}
