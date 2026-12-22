#if DEBUG
import XCTest
import CoreLocation
@testable import Questify

final class StudioCompanionTests: XCTestCase {
    private let base = URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)!
    private let room = UUID()
    private let scope = String(repeating: "d", count: 64)
    private let cell = StudioCompanionCell(row: 6137, column: 51342)

    private func command(_ feature: StudioCompanionRoute.Feature, _ action: StudioCompanionRoute.Action,
                         cell: StudioCompanionCell? = nil) -> StudioCompanionRoute {
        .act(.init(teamId: 8, roomId: room, slot: 2, scope: scope, expectedRevision: 6,
                   feature: feature, action: action, cell: cell))
    }

    private func state(_ area: StudioCompanionState.Status, _ mine: StudioCompanionCell? = nil,
                       peer: StudioCompanionCell? = nil, role: StudioCompanionState.Status = .none,
                       disclosed: String? = nil, seconds: Int = 60) -> StudioCompanionState {
        .init(teamId: 8, roomId: room, mySlot: 1, slot: 2, scope: scope, revision: 7, again: .none,
              role: role, area: area, peerRole: disclosed, secondsLeft: seconds, myArea: mine, peerArea: peer)
    }

    func testCellCentersRoundTripAndDoNotEncodeCoordinates() throws {
        for latitude in [-79.999, -3.25, 0.0, 35.42, 79.999] {
            for longitude in [-180.0, -89.42, 0, 120.32, 179.99, 180.0] {
                let cursor = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
                let cell = try XCTUnwrap(StudioCompanionCell(cursor: cursor))
                let center = try XCTUnwrap(cell.center)
                XCTAssertEqual(StudioCompanionCell(cursor: center), cell)
                let from = CLLocation(latitude: latitude, longitude: longitude)
                XCTAssertLessThan(from.distance(from: CLLocation(latitude: center.latitude, longitude: center.longitude)), 405)
                let object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(cell)) as? [String: Int])
                XCTAssertEqual(Set(object.keys), ["row", "column"])
            }
        }
        XCTAssertNil(StudioCompanionCell(cursor: .init(latitude: .nan, longitude: 0)))
        XCTAssertNil(StudioCompanionCell(cursor: .init(latitude: 80, longitude: 0)))
        XCTAssertNil(StudioCompanionCell(row: Int.max, column: 2).center)
        XCTAssertNil(StudioCompanionCell(row: 0, column: 72_000).center)
    }

    func testCanonicalTransportIsTestOnlyAndCannotAttachCoordinatesOrPlayerClaims() throws {
        let routes: [StudioCompanionRoute] = [.state(8, room, 2), command(.again, .offer),
            command(.role, .decline), command(.area, .accept), command(.area, .withdraw), command(.area, .mark, cell: cell)]
        for route in routes {
            var request = try route.request(baseURL: base, token: "unit")
            XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
            XCTAssertFalse(request.httpShouldHandleCookies)
            if let data = request.httpBody {
                request.httpBody = Data(data.dropLast()) + Data(#","latitude":1.23}"#.utf8)
            } else {
                request.url = URL(string: try XCTUnwrap(request.url).absoluteString + "&memberId=2")
            }
            XCTAssertFalse(StudioCompanionRoute.accepts(request, baseURL: base))
        }
        for route in [command(.role, .mark, cell: cell), command(.area, .accept, cell: cell),
                      command(.area, .mark), command(.area, .mark, cell: .init(row: 3, column: -1))] {
            XCTAssertThrowsError(try route.request(baseURL: base, token: "unit"))
        }
    }

    func testReceiptsRejectWrongSeatsRoomRoleAndUnconsentedOrExpiredArea() {
        let read = StudioCompanionRoute.state(8, room, 2)
        func valid(_ state: StudioCompanionState) -> Bool { state.matches(read, mine: 1, expectedRole: "B") }
        XCTAssertTrue(valid(state(.sent)))
        XCTAssertTrue(valid(state(.closed, seconds: 0)))
        XCTAssertFalse(valid(state(.sent, peer: cell)))
        XCTAssertFalse(valid(state(.received, cell)))
        XCTAssertFalse(valid(state(.mutual, cell, seconds: 0)))
        XCTAssertFalse(valid(state(.mutual, cell, seconds: 121)))
        XCTAssertFalse(valid(state(.mutual, peer: .init(row: 99999, column: 0))))
        XCTAssertFalse(valid(state(.mutual, disclosed: "B")))
        XCTAssertFalse(valid(state(.mutual, role: .mutual, disclosed: "A")))
        let confirmed = state(.mutual, cell, role: .mutual, disclosed: "B")
        XCTAssertTrue(valid(confirmed))
        XCTAssertFalse(confirmed.matches(.state(8, UUID(), 2), mine: 1, expectedRole: "B"))
        XCTAssertFalse(confirmed.matches(read, mine: 3, expectedRole: "B"))
        XCTAssertFalse(confirmed.matches(.state(8, room, 3), mine: 1, expectedRole: "B"))
        XCTAssertTrue(confirmed.matches(command(.area, .mark, cell: cell), mine: 1, expectedRole: "B"))
        XCTAssertFalse(confirmed.matches(command(.area, .withdraw), mine: 1, expectedRole: "B"))
        XCTAssertFalse(confirmed.matches(command(.area, .mark, cell: .init(row: 1, column: 5)), mine: 1, expectedRole: "B"))
    }
}
#endif
