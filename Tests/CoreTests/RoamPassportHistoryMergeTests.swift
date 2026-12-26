import XCTest
@testable import QuestifyCore

/// QA-051: after a reinstall the device history is empty, so 漫游记录 comes from the server page. As in the
/// mini-program, a device record only supplements the server walk with the same session ID.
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

    func testReinstallWithNoDeviceHistoryHasNoSupplements() throws {
        let server = try facts(["42", "41"])
        XCTAssertTrue(server.allSatisfy { RoamPassportHistoryContract.localRecord(for: $0, in: []) == nil })
    }

    func testADeviceRecordSupplementsOnlyItsOwnServerWalk() throws {
        let server = try facts(["42", "41"])
        let local = [try record(ts: 1_766_074_560_000, session: 42), try record(ts: 1_766_000_000_000, session: nil)]
        XCTAssertEqual(RoamPassportHistoryContract.localRecord(for: server[0], in: local)?.ts, 1_766_074_560_000)
        XCTAssertNil(RoamPassportHistoryContract.localRecord(for: server[1], in: local))
    }

    /// The server rows end at finishedAt 1766074560000; a walk finished here after that and not listed is syncing.
    func testAJustFinishedWalkTheServerDoesNotListIsSyncing() throws {
        let server = try facts(["42"])
        let local = [try record(ts: 1_766_080_000_000, session: 43), try record(ts: 1_766_090_000_000, session: nil)]
        XCTAssertEqual(RoamPassportHistoryContract.pendingSync(local, facts: server).map(\.ts), [1_766_080_000_000, 1_766_090_000_000])
    }

    /// The server names a walk by the city of its start; blank, placeholder, malformed or absent leaves it unnamed.
    func testTheServerZoneNamesTheWalk() throws {
        func zone(_ field: String) throws -> String? {
            try JSONDecoder().decode(RoamPassportHistoryFact.self, from: Data("{\"sessionId\":\"42\"\(field)}".utf8)).zone
        }
        XCTAssertEqual(try zone(",\"zone\":\" 上海市 \""), "上海市")
        for field in ["", ",\"zone\":null", ",\"zone\":\"  \"", ",\"zone\":\"这片街区\"", ",\"zone\":7"] {
            XCTAssertNil(try zone(field), field)
        }
    }

    func testListedOrOlderDeviceWalksAreNotSyncing() throws {
        let server = try facts(["42"])
        let local = [try record(ts: 1_766_080_000_000, session: 42), try record(ts: 1_766_000_000_000, session: nil)]
        XCTAssertTrue(RoamPassportHistoryContract.pendingSync(local, facts: server).isEmpty)
    }
}
