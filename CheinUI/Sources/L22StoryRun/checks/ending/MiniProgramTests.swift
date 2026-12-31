import Foundation
import SRCore
import SRSamples
import XCTest
@testable import SRStory

final class MiniProgramTests: XCTestCase {
    struct Expected: Decodable {
        let look: Look, kind: String, n: Int, distance: String, spreads: [[Int]], km: String, dice: [Int]
        let noHint: Bool, whole: Bool, ms: Int, still: Int
    }

    func testRouteLabels() {
        for width in [320.0, 390.0, 430.0] {
            for n in [1, 2, 8, 16] {
                var stops: [SRRouteStop] = []
                for i in 0..<n {
                    let lat: Double? = i == 1 ? nil : Double.pi + Double(i) / 100.0
                    stops.append(SRRouteStop(id: i, name: String(i + 1), latitude: lat,
                                             longitude: Double.pi, isDone: true, hasRoll: false))
                }
                let map = SRRouteMap(stops: stops, width: width, height: 620, top: 24)
                let names = map.names + map.listed
                XCTAssertEqual(names.map(\.stop).sorted(), Array(0..<n))
                for label in names {
                    XCTAssertGreaterThanOrEqual(label.box.left, 0)
                    XCTAssertLessThanOrEqual(label.box.right, width)
                    XCTAssertLessThanOrEqual(label.box.bottom, 520)
                }
            }
        }
    }

    func testEndingAgainstMiniProgram() throws {
        let url = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["A5_ORACLE"]))
        let cases = try JSONDecoder().decode([Expected].self, from: Data(contentsOf: url))
        XCTAssertEqual(cases.count, 4 * 4 * 32)
        for row in cases {
            var run = Samples.run(row.kind == "遗憾" ? "遗憾" : "圆满")
            if row.kind == "归零" { run.heals.hp = 1 }
            if row.kind == "幸运" { run.end?.lucky = true }
            run.start?.n = 3
            run.start?.total = 9
            run.mid?.total = 18
            run.end?.total = 27
            let test = row.n % 5
            run.swaps = test == 1 ? 1 : 0
            run.side?.hints = test == 2 ? ["1"] : []
            let stops = (1...row.n).map { StoryToolsStop(id: $0, name: String($0), done: true) }
            var read = StoryToolsRead(scope: "test", topic: "最后一件失物", stops: stops, kilometres: String(Double(row.n) / 4))
            for stop in stops {
                let used: [String]? = stop.id == 1 ? (test == 3 ? nil : test == 4 ? ["1"] : []) : []
                read.tripNodes[stop.id] = .init(usedHints: used)
            }
            let trip = try XCTUnwrap(StoryTrip(read, finished: true, run: run) { _ in nil })
            var points: [StoryGeo] = []
            for i in 0..<row.n {
                let lat = Double.pi + Double(i) / 100.0
                points.append(StoryGeo(latitude: lat, longitude: Double.pi))
            }
            XCTAssertEqual(StoryTrip.distance(points) ?? "", row.distance)
            let spreads = trip.book.pages.compactMap { page -> [Int]? in
                if case .stops(let ids) = page { return ids }
                return nil
            }
            let base = StoryEnding(id: "", name: "", blocks: [], perfect: nil)
            XCTAssertEqual(StoryWeave.ending(base, run: run).perfect, row.whole)
            XCTAssertEqual(spreads, row.spreads)
            XCTAssertEqual(trip.read.kilometres, row.km)
            XCTAssertEqual(trip.recap.dice.map(\.shown), row.dice)
            XCTAssertEqual(trip.recap.chips.contains(.noHint), row.noHint)
            XCTAssertEqual(StoryPassportFlow.duration(row.look, reduced: false), row.ms)
            XCTAssertEqual(StoryPassportFlow.duration(row.look, reduced: true), row.still)
        }
    }
}
