import CheinRoute
import CheinDesign

// Live data for journey-xmas-city: the city as the app's route catalogue has it, each route with its published topic,
// and the player's unfinished run. Whether the pages show at all is still decided by `L05JourneyData.l05Xmas()`.

@MainActor public protocol L05XmasHuntData: AnyObject {
    /// One city of the catalogue. A route has a `topicID` only while the server publishes that topic. `.empty`: the
    /// catalogue has no such city.
    func l05XmasCity(id: String) async -> CheinLoad<L05City>

    /// The topic, out of `topicIDs`, whose run the signed-in player paused last; nil when there is none or it is not known.
    func l05XmasUnfinished(topicIDs: [String]) async -> String?
}

/// Where the live city page leads. Plain ids only.
enum L05XmasWays {
    /// 选择这条路线 → 出发: the page of the route's own topic; nil without a published topic (no button then).
    static func topic(_ route: L05Route) -> String? {
        route.topicID.flatMap { L05LandingIDs.plain($0) ? "topic-detail?id=" + $0 : nil }
    }

    /// A tap on a city: its first published topic. The mini-program opens the topic of the first route; a city whose
    /// first topic is not published opens the next one that is. Nil: none is published.
    static func topic(of city: L05City) -> String? {
        city.routes.lazy.compactMap { topic($0) }.first
    }

    /// 继续: the paused play of a route.
    static func play(_ route: L05Route) -> String? {
        route.topicID.flatMap { L05LandingIDs.plain($0) ? "play-session?topicId=" + $0 : nil }
    }
}
