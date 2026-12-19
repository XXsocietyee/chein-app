import XCTest
@testable import QuestifyCore

/// QA-051: after a reinstall the device history is empty, so 漫游记录 must come from the server page.
final class RoamPassportHistoryMergeTests: XCTestCase {
    private func facts(_ ids: [String]) throws -> [RoamPassportHistoryFact] {
        let rows = ids.map { "{\"sessionId\":\"\($0)\",\"finishedAt\":1766074560000,\"distanceM\":120}" }
        let data = Data("{\"items\":[\(rows.joined(separator: ","))],\"hasMore\":false,\"nextBefore\":null}".utf8)
        return try RoamPassportHistoryContract.page(data).items
    }

    private func record(ts: Int64, session: Int?) throws -> RoamHistoryRecord {
        let sessionField = session.map { ",\"serverSessionID\":\($0)" } ?? ""
        return try JSONDecoder().decode(RoamHistoryRecord.self, from: Data("{\"ts\":\(ts)\(sessionField)}".utf8))
    }

    func testReinstallWithNoDeviceHistoryKeepsEveryServerWalk() throws {
        let server = try facts(["42", "41"])
        XCTAssertEqual(RoamPassportHistoryContract.serverOnly(server, local: []).map(\.sessionID), ["42", "41"])
    }

    func testAWalkHeldOnThisDeviceIsNotListedTwice() throws {
        let server = try facts(["42", "41"])
        let local = [try record(ts: 1_766_074_560_000, session: 42), try record(ts: 1_766_000_000_000, session: nil)]
        XCTAssertEqual(RoamPassportHistoryContract.serverOnly(server, local: local).map(\.sessionID), ["41"])
    }
}
