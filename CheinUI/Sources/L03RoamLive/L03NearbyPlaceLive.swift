import Foundation
import CheinDesign
import CheinRoute

// roam-nearby with live places (ui-1 allin2-03): the 地点玩法 and 商家 layers read `api/roam/pois` around the same point
// as the teams (`L03RoamLiveData.nearbyPlaces`). What the page shows of them, apart from the view so a test can pin it.

extension L03LivePlace {
    /// Teams, places, themes and events count their own ids; in one strip each keeps its own.
    var nearbyID: String {
        switch kind {
        case .place: return "place-" + id
        case .theme: return "theme-" + id
        case .event: return "event-" + id
        }
    }

    /// The kinds it is listed under: the server's tags, or 主题 / 活动.
    var kindWords: [String] {
        switch kind {
        case .place: return tags
        case .theme: return [L03NearbyCopy.theme.zh]
        case .event: return [L03NearbyCopy.event.zh]
        }
    }

    /// The page a theme or an event opens; nil for a place, which opens its card.
    var ownPage: String? {
        switch kind {
        case .place: return nil
        case .theme: return "topic-detail"
        case .event: return "activity-detail"
        }
    }

    /// The mark of a row without a picture.
    var symbol: String {
        switch kind {
        case .place: return isShop ? "storefront" : "mappin"
        case .theme: return "flag"
        case .event: return "ticket"
        }
    }
    var located: Bool { latitude != nil && longitude != nil }
}

enum L03NearbyPlaces {
    /// The chips: 0 全部, 1 主题队伍, 2 地点玩法 and 3 商家 (each with a kind of the read, or all).
    static func shown(_ places: [L03LivePlace], filter: Int, tag: String) -> [L03LivePlace] {
        switch filter {
        case 0: return places
        case 2: return places.filter { !$0.isShop && (tag.isEmpty || $0.kindWords.contains(tag)) }
        case 3: return places.filter { $0.isShop && (tag.isEmpty || $0.tags.contains(tag)) }
        default: return []
        }
    }

    /// The mini-program lists at most twelve kinds under a chip.
    static let kindLimit = 12

    /// The options under 地点玩法 or 商家: 主题 and 活动 where there are any, then the server's own words, each once, in the
    /// order they come.
    static func tags(_ places: [L03LivePlace], shops: Bool = false) -> [String] {
        var out: [String] = []
        for place in places where !shops && place.kind != .place {
            for word in place.kindWords where !out.contains(word) { out.append(word) }
        }
        for place in places where place.isShop == shops {
            for tag in place.tags where !out.contains(tag) { out.append(tag) }
        }
        return Array(out.prefix(kindLimit))
    }

    /// The label of a kind: 主题 and 活动 are ours, every other word is the server's.
    static func word(_ tag: String) -> CheinCopy {
        for own in [L03NearbyCopy.theme, L03NearbyCopy.event] where own.zh == tag { return own }
        return CheinCopy(zh: tag, en: tag)
    }

    /// The places and the themes and events as one answer. One read without an answer leaves the rows of the other;
    /// `cut` says that something is missing.
    static func joined(_ places: CheinLoad<[L03LivePlace]>, _ events: CheinLoad<[L03LivePlace]>) -> (load: CheinLoad<[L03LivePlace]>, cut: Bool) {
        var rows: [L03LivePlace] = []
        var cut = false
        for load in [places, events] {
            switch load {
            case .loading: return (.loading, false)
            case .loaded(let more): rows += more
            case .empty: break
            case .failed: cut = true
            }
        }
        if !rows.isEmpty { return (.loaded(rows), cut) }
        return cut ? (.failed(message: ""), false) : (.empty, false)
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

    /// `.xcxn-badge` / `.xcxn-chip2`: 商家, the place's first tag, or what kind of theme or event it is.
    static func badge(_ place: L03LivePlace) -> CheinCopy {
        switch place.kind {
        case .theme(let free): return free ? L03NearbyCopy.freeExplore : L03NearbyCopy.orienteering
        case .event: return L03NearbyCopy.popularEvent
        case .place: break
        }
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
    /// 4.8 分 · 12 条评价, as on the place page.
    let score: CheinCopy?
    /// 拍照 · 观察题, only what the place asks for.
    let parts: [CheinCopy]
    let start: Start

    init(_ place: L03LivePlaceDetail, challengeOpen: Bool) {
        title = place.challengeTitle
        score = L03PartsCopy.score(place.rating, count: place.ratingCount)
        parts = place.checkIn.challengeParts
        if place.pendingRedeem { start = .redeem }
        else if place.completed { start = .done }
        else if !place.published { start = .closed }
        else { start = place.checkIn.challengeFinishes && challengeOpen ? .challenge : .checkIn }
    }

    var hasGame: Bool { start != .closed }

    /// `.pb__rt` under the address: the rating, then 已完成挑战, or 到过 for a place found on a walk.
    static func line(_ facts: L03NearbyPlaceFacts?, visited: Bool, lang: CheinLang) -> String {
        var parts: [String] = []
        if let score = facts?.score { parts.append(score.text(lang)) }
        if facts?.start == .done { parts.append(L03Text.didChallenge.text(lang)) }
        else if visited { parts.append(L03NearbyCopy.visited.text(lang)) }
        return parts.joined(separator: " · ")
    }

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
