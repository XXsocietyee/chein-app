import Foundation
import CheinDesign

// roam-nearby with live places (ui-1 allin2-03): the 地点玩法 and 商家 layers read `api/roam/pois` around the same point
// as the teams (`L03RoamLiveData.nearbyPlaces`). What the page shows of them, apart from the view so a test can pin it.

extension L03LivePlace {
    /// Teams and places count their own ids; in one strip a place keeps its own.
    var nearbyID: String { "place-" + id }
    var located: Bool { latitude != nil && longitude != nil }
}

enum L03NearbyPlaces {
    /// The chips: 0 全部, 1 主题队伍, 2 地点玩法 and 3 商家 (each with a kind of the read, or all).
    static func shown(_ places: [L03LivePlace], filter: Int, tag: String) -> [L03LivePlace] {
        switch filter {
        case 0: return places
        case 2: return places.filter { !$0.isShop && (tag.isEmpty || $0.tags.contains(tag)) }
        case 3: return places.filter { $0.isShop && (tag.isEmpty || $0.tags.contains(tag)) }
        default: return []
        }
    }

    /// The mini-program lists at most twelve kinds under a chip.
    static let kindLimit = 12

    /// The options under 地点玩法 or 商家: the server's own words, each once, in the order they come.
    static func tags(_ places: [L03LivePlace], shops: Bool = false) -> [String] {
        var out: [String] = []
        for place in places where place.isShop == shops {
            for tag in place.tags where !out.contains(tag) { out.append(tag) }
        }
        return Array(out.prefix(kindLimit))
    }

    /// Nearest first; places without a point last, in the server's order.
    static func nearestFirst(_ places: [L03LivePlace], latitude: Double, longitude: Double) -> [L03LivePlace] {
        let shrink = cos(latitude * Double.pi / 180)
        func distance(_ place: L03LivePlace) -> Double {
            guard let lat = place.latitude, let lng = place.longitude else { return .infinity }
            let north = lat - latitude
            let east = (lng - longitude) * shrink
            return north * north + east * east
        }
        // In steps: as one chain the compiler gives up on the types.
        let distances: [Double] = places.map(distance)
        let order: [Int] = places.indices.sorted { (a: Int, b: Int) -> Bool in
            if distances[a] == distances[b] { return a < b }
            return distances[a] < distances[b]
        }
        return order.map { places[$0] }
    }

    /// The map draws the nearest ones; the strip and the list keep every place.
    static let pinLimit = 150
    static func pins(_ places: [L03LivePlace]) -> [L03LivePlace] {
        Array(places.lazy.filter { $0.located }.prefix(pinLimit))
    }

    /// `.xcxn-badge` / `.xcxn-chip2`: 商家, or the place's first tag.
    static func badge(_ place: L03LivePlace) -> CheinCopy {
        if place.isShop { return L03NearbyCopy.shop }
        guard let tag = place.tags.first else { return L03POILiveCopy.cityNode }
        return CheinCopy(zh: tag, en: tag)
    }

    /// `nbHeader`: 附近 · N 支队伍 · N 处地点 · N 家商家; places and shops only when there are any.
    static func header(teams: Int, places: [L03LivePlace], lang: CheinLang) -> String {
        let shops = places.filter { $0.isShop }.count
        let spots = places.count - shops
        if teams == 0 && places.isEmpty { return L03NearbyCopy.zeroNodes.text(lang) }
        var parts: [String]
        if lang == .en {
            parts = ["Nearby", "\(teams) \(teams == 1 ? "team" : "teams")"]
            if spots > 0 { parts.append("\(spots) \(spots == 1 ? "place" : "places")") }
            if shops > 0 { parts.append("\(shops) \(shops == 1 ? "shop" : "shops")") }
        } else {
            parts = ["附近", "\(teams) 支队伍"]
            if spots > 0 { parts.append("\(spots) 处地点") }
            if shops > 0 { parts.append("\(shops) 家商家") }
        }
        return parts.joined(separator: " · ")
    }

    /// The place card's words; what the server did not send stays empty and its line is left out.
    static func card(_ place: L03LivePlace) -> L03NearbyPlace {
        func same(_ text: String) -> CheinCopy { CheinCopy(zh: text, en: text) }
        let chip = badge(place)
        return L03NearbyPlace(
            name: same(place.name), letter: String(chip.zh.prefix(1)), chip: chip, address: same(place.address),
            desc: same(place.summary), tags: same(place.tags.joined(separator: " · ")), image: place.photo, sources: []
        )
    }

    /// The page state once the teams have answered without a team: the places decide it. No answer about the places is
    /// not an empty area.
    static func modeWithoutTeams(places: Int, failed: Bool) -> String {
        if places > 0 { return "normal" }
        return failed ? "error" : "empty"
    }
}

/// What the place read (`api/city/nodes/{id}`) adds to the card: whether the place has a challenge and how it starts.
struct L03NearbyPlaceFacts: Equatable {
    enum Start: Equatable {
        /// 开始挑战 opens `poi-challenge`.
        case challenge
        /// A typed answer, a code or the location alone: checked in on the place page.
        case checkIn
        /// Done; the reward waits on the place page.
        case redeem
        case done
        /// Not published: no challenge on the card.
        case closed
    }

    let title: String?
    /// 拍照 · 观察题, only what the place asks for.
    let parts: [CheinCopy]
    let start: Start

    init(_ place: L03LivePlaceDetail, challengeOpen: Bool) {
        title = place.challengeTitle
        parts = place.checkIn.challengeParts
        if place.pendingRedeem { start = .redeem }
        else if place.completed { start = .done }
        else if !place.published { start = .closed }
        else { start = place.checkIn.challengeFinishes && challengeOpen ? .challenge : .checkIn }
    }

    var hasGame: Bool { start != .closed }

    /// The card's main button.
    var button: CheinCopy {
        switch start {
        case .challenge, .closed: return L03NearbyStateCopy.startChallenge
        case .checkIn: return L03PartsCopy.checkIn
        case .redeem: return L03Text.placeDetails
        case .done: return L03Text.challengeDone
        }
    }
}
