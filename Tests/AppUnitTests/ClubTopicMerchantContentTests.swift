import XCTest
@testable import Questify

@MainActor final class ClubTopicMerchantContentTests: XCTestCase {
    @MainActor private final class Access: ClubGovernanceAccess {
        var identity: ClubReadIdentity? = .init(accountID: 701, epoch: 1)
        var isConfigured = true
        var storageNamespace = "synthetic-topic-merchants"
        let allowsOfflineWrites = false
        var authorizationGeneration: UUID? = UUID()
        var sends = 0
        var reads = 0
        var nodes: [ClubGovernanceValue] = [.object(["nodeId": .integer(11), "merchantName": .string("Merchant"), "name": .string("Station"), "state": .string("ASSIGNED")])]
        var allowed = true
        var scope = ClubGovernanceScope(clubID: 81, topicID: 91)
        func response() throws -> ClubGovernanceSnapshot {
            let permissions = try ClubGovernancePermissions(value: .object(["active": .bool(true), "club": .object(["id": .integer(81)]), "roleCodes": .array([]),
                "permissions": .array(allowed ? [.string("club:activity:read")] : []), "canManageRoles": .bool(false)]), scope: scope)
            return .init(operation: .recruit, scope: scope, permissions: permissions, value: .object(["nodes": .array(nodes)]))
        }
        func read(_ operation: ClubGovernanceRead, scope: ClubGovernanceScope, options: [String: ClubGovernanceValue]) async throws -> ClubGovernanceSnapshot {
            reads += 1; XCTAssertEqual(operation, .recruit); XCTAssertEqual(scope, self.scope); XCTAssertTrue(options.isEmpty); return try response()
        }
        func send(_ review: ClubGovernanceReview) async throws -> ClubGovernanceValue { sends += 1; throw ClubGovernanceFailure.notConfigured }
    }
    private func context(_ a: Access) -> ClubGovernanceReadContext {
        .init(operation: .recruit, scope: a.scope, identity: a.identity, viewerRevision: 0, authorizationGeneration: a.authorizationGeneration, accessIdentity: ObjectIdentifier(a))
    }
    private func state(_ snapshot: ClubGovernanceSnapshot, _ context: ClubGovernanceReadContext, _ a: Access, generation: UInt64 = 3) -> ClubTopicMerchantReadGate.State {
        ClubTopicMerchantReadGate.state(snapshot: snapshot, context: context, snapshotGeneration: 3, readGeneration: generation, access: a)
    }
    private func rows(_ state: ClubTopicMerchantReadGate.State) -> [ClubTopicMerchantRow]? {
        if case .ready(let list) = state { return list.rows }; return nil
    }
    func testActualAcceptedSnapshotShowsRowsWithoutAdditionalRequestsOrWrites() throws {
        let a = Access(), result = state(try a.response(), context(a), a)
        XCTAssertEqual(rows(result)?.map(\.id), [11]); XCTAssertEqual(a.reads, 0); XCTAssertEqual(a.sends, 0)
    }
    func testParentReadRefreshCanReplaceListWithGenuineEmpty() async throws {
        let a = Access(), c = context(a)
        let first = try await a.read(.recruit, scope: a.scope, options: [:]); XCTAssertEqual(rows(state(first, c, a))?.count, 1)
        a.nodes = [.object(["nodeId": .integer(11), "state": .string("OPEN")])]
        let second = try await a.read(.recruit, scope: a.scope, options: [:]); XCTAssertTrue(rows(state(second, c, a))?.isEmpty == true)
        XCTAssertEqual(a.reads, 2); XCTAssertEqual(a.sends, 0)
    }
    func testNewReadGenerationHidesOldRows() throws {
        let a = Access(); XCTAssertEqual(state(try a.response(), context(a), a, generation: 4), .stale)
    }
    func testAccountOrEpochChangeHidesOldRows() throws {
        let a = Access(), c = context(a), source = try a.response()
        a.identity = .init(accountID: 702, epoch: 2); XCTAssertEqual(state(source, c, a), .stale)
        a.identity = .init(accountID: 701, epoch: 2); XCTAssertEqual(state(source, c, a), .stale)
    }
    func testAuthorityChangeConfigurationAndReaderReplacementHideOldRows() throws {
        let a = Access(), c = context(a), source = try a.response(), other = Access()
        other.authorizationGeneration = a.authorizationGeneration; XCTAssertEqual(state(source, c, other), .stale)
        a.authorizationGeneration = UUID(); XCTAssertEqual(state(source, c, a), .stale)
        a.authorizationGeneration = c.authorizationGeneration; a.isConfigured = false; XCTAssertEqual(state(source, c, a), .stale)
    }
    func testPermissionLossIsFailureNotEmptyList() throws {
        let a = Access(); a.allowed = false
        XCTAssertEqual(state(try a.response(), context(a), a), .failed(.forbidden))
    }
    func testMalformedRowsAreFailureNotEmptyList() throws {
        let a = Access(); a.nodes = [.object(["merchantName": .string("No target")])]
        XCTAssertEqual(state(try a.response(), context(a), a), .failed(.malformed))
    }
    func testForeignTopicResponseDoesNotRenderInCurrentRoute() throws {
        let a = Access(), c = context(a); a.scope = .init(clubID: 81, topicID: 92)
        XCTAssertEqual(state(try a.response(), c, a), .failed(.targetChanged))
    }

    // MARK: Session starts and 档期 at the route's place (ClubTopicPlaceTime; fixed zones and dates)

    private func when(_ date: String?, _ time: String?, _ zone: String?) -> String {
        let start = ClubTopicPlaceTime.start(date: date, time: time, timezone: zone)
        return ClubGroupCodePort.formatStart(date: start.date, time: start.time)
    }

    func testSessionStartsStayChinaTimeWithoutAZone() {
        for zone in [nil, "", "+08:00", "Etc/GMT-8", "Mars/Base"] as [String?] {
            XCTAssertEqual(when("2026-12-12", "08:40", zone), "12月12日 08:40")
            XCTAssertEqual(when("2026-12-12 08:40:00", nil, zone), "12月12日 08:40")
            let kept = ClubTopicPlaceTime.start(date: "2026-12-12", time: "08:40", timezone: zone)
            XCTAssertEqual(kept.date, "2026-12-12"); XCTAssertEqual(kept.time, "08:40")
            XCTAssertEqual(ClubTopicPlaceTime.wall("2026-12-12 08:40:00", utc: nil, timezone: zone), "2026-12-12 08:40:00")
        }
        // A day alone or a one-digit hour is not moved.
        XCTAssertEqual(when("2026-12-12", "8:40", "America/Los_Angeles"), "12月12日 08:40")
        XCTAssertEqual(ClubTopicPlaceTime.wall("2026-12-12", utc: nil, timezone: "America/Los_Angeles"), "2026-12-12")
    }

    func testSessionStartsAreThePlacesTime() {
        // Los Angeles in winter: the evening before the China day.
        XCTAssertEqual(when("2026-12-12", "08:40", "America/Los_Angeles"), "12月11日 16:40")
        XCTAssertEqual(when("2026-12-12 08:40:00", nil, "America/Los_Angeles"), "12月11日 16:40")
        // 2026-03-08, the night the clocks go forward: 01:30 PST, an hour later 03:30 PDT.
        XCTAssertEqual(when("2026-03-08", "17:30", "America/Los_Angeles"), "3月8日 01:30")
        XCTAssertEqual(when("2026-03-08", "18:30", "America/Los_Angeles"), "3月8日 03:30")
        // A China route on a China phone: as today.
        XCTAssertEqual(when("2026-12-12", "08:40", "Asia/Shanghai"), "12月12日 08:40")
        // 档期: the UTC field wins, the pattern stays the server's.
        XCTAssertEqual(ClubTopicPlaceTime.wall("2026-12-12 08:40:00", utc: "2026-12-12T00:40:00Z", timezone: "America/Los_Angeles"), "2026-12-11 16:40:00")
    }
}
