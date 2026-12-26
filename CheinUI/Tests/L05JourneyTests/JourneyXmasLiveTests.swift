import Testing
import CheinDesign
import CheinRoute
@testable import L05Journey

// journey-xmas-city on live data: a route leads to its own published topic, and a paused run to its play.

private func route(_ topicID: String?) -> L05Route {
    let name = CheinCopy(zh: "江边市集", en: "Riverside market")
    return L05Route(name: name, kilometers: "3.3", minutes: 83, story: 166, rests: 3, from: name, fit: name, paid: [],
                    stops: [0], topicID: topicID)
}

@Test func aPublishedRouteOpensItsOwnTopicAndPlay() {
    #expect(L05XmasWays.topic(route("9920201")) == "topic-detail?id=9920201")
    #expect(L05XmasWays.play(route("9920201")) == "play-session?topicId=9920201")
    let frame = L05Frame.parse("topic-detail?id=9920201")
    #expect(frame.id == "topic-detail")
    #expect(frame.params == ["id": "9920201"])
}

@Test func aRouteWithoutAPublishedTopicLeadsNowhere() {
    #expect(L05XmasWays.topic(route(nil)) == nil)
    #expect(L05XmasWays.play(route(nil)) == nil)
    // Only plain digits ever go into a link.
    #expect(L05XmasWays.topic(route("07")) == nil)
    #expect(L05XmasWays.topic(route("7&x=1")) == nil)
}

@Test func aCityOpensItsFirstPublishedTopic() {
    func city(_ topics: [String?]) -> L05City {
        let name = CheinCopy(zh: "香港", en: "Hong Kong")
        return L05City(id: "hk", name: name, blurb: name, best: name, trees: [], routes: topics.map { route($0) })
    }
    #expect(L05XmasWays.topic(of: city(["9920101", "9920201"])) == "topic-detail?id=9920101")
    #expect(L05XmasWays.topic(of: city([nil, "9920201"])) == "topic-detail?id=9920201")
    #expect(L05XmasWays.topic(of: city([nil, nil])) == nil)
}

/// The system bar of a pushed page is in the safe area already: it is not counted a second time.
@MainActor @Test func theHuntStartsRightUnderTheBar() {
    #expect(L05XmsNav.ownBar(systemBack: true) == 0)
    #expect(L05XmsNav.ownBar(systemBack: false) == CheinSpace.hit)
}

/// The samples carry no topic, so a preview can never open a real one.
@Test func theSampleRoutesNameNoTopic() {
    for city in L05Xmas.cities {
        #expect(city.routes.allSatisfy { $0.topicID == nil })
        #expect(city.routes.allSatisfy { route in route.stops.allSatisfy { city.trees.indices.contains($0) } })
    }
}
