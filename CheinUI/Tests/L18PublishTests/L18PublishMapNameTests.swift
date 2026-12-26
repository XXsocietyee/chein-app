import CoreLocation
import Testing
@testable import L18Publish

@MainActor struct L18PublishMapNameTests {
    @Test func closeStopsWriteTheirNamesOnOppositeSides() {
        let points: [CLLocationCoordinate2D] = [
            .init(latitude: 31.2170, longitude: 121.4660), .init(latitude: 31.2175, longitude: 121.4672),
            .init(latitude: 31.2290, longitude: 121.4740), .init(latitude: 31.2310, longitude: 121.4750),
        ]
        #expect(PublishMapScreen.namesAbove(points) == [false, true, false, true])
        #expect(PublishMapScreen.namesAbove([points[0], points[0]]) == [true, false])
        #expect(PublishMapScreen.namesAbove([points[0]]) == [false])
        #expect(PublishMapScreen.namesAbove([]).isEmpty)
    }
}
