import XCTest
@testable import QuestifyCore

final class TopicSessionSelectionTests: XCTestCase {
    private func detail(_ fields: String) throws -> TopicDetail {
        try JSONDecoder().decode(TopicDetail.self, from: Data("{\"id\":7,\"name\":\"Synthetic\",\(fields)}".utf8))
    }

    func testResolutionDistinguishesMissingEmptyUnavailableAndReady() throws {
        let missing = try detail("")
        XCTAssertNil(missing.activities)
        XCTAssertEqual(TopicSessionSelectionResolution.resolve(activities: missing.activities, hasDestination: true), .missingData)

        let empty = try detail("\"activityList\":[]")
        XCTAssertEqual(TopicSessionSelectionResolution.resolve(activities: empty.activities, hasDestination: true), .empty)
        XCTAssertEqual(TopicSessionSelectionResolution.resolve(activities: empty.activities, hasDestination: false), .empty)

        let listed = try detail("\"activityList\":[{\"id\":41,\"name\":\"Morning session\"},{\"id\":42,\"name\":\"Evening session\"}]")
        let activities = try XCTUnwrap(listed.activities)
        XCTAssertEqual(TopicSessionSelectionResolution.resolve(activities: activities, hasDestination: false), .destinationUnavailable(activities))
        XCTAssertEqual(TopicSessionSelectionResolution.resolve(activities: activities, hasDestination: true), .ready(activities))
    }

    /// MP session-picker.js sessionRows (P-18/P-30): drop the auto-created topic window when real sessions exist, sort by start.
    func testSessionRowsDropTheTopicWindowAndSortByStart() throws {
        let listed = try detail("\"activityList\":[{\"id\":40,\"name\":\"Window\",\"startDate\":\"2026-12-01 00:00:00\",\"endDate\":\"2026-12-31 23:59:00\"},{\"id\":42,\"name\":\"Evening\",\"startDate\":\"2026-12-13 19:30:00\",\"endDate\":\"2026-12-13 21:30:00\"},{\"id\":43,\"name\":\"Undated\"},{\"id\":41,\"name\":\"Morning\",\"startDate\":\"2026-12-13 09:00:00\",\"endDate\":\"2026-12-13 11:00:00\"}]")
        let activities = try XCTUnwrap(listed.activities)
        let rows = TopicSessionSelectionResolution.sessionRows(activities)
        XCTAssertEqual(rows.map(\.id), [41, 42, 43])
        let resolved = TopicSessionSelectionResolution.resolve(activities: activities, hasDestination: true)
        XCTAssertEqual(resolved.activities.map(\.id), [41, 42, 43])

        let windowOnly = try XCTUnwrap(activities.first)
        XCTAssertTrue(TopicSessionSelectionResolution.isWindow(windowOnly))
        XCTAssertEqual(TopicSessionSelectionResolution.sessionRows([windowOnly]).map(\.id), [40], "Only the window left: keep it")
        let end = try XCTUnwrap(TopicSessionSelectionResolution.windowEnd(windowOnly))
        XCTAssertEqual(end.month, 12)
        XCTAssertEqual(end.day, 31)
        XCTAssertNil(TopicSessionSelectionResolution.windowEnd(rows[0]), "A real session has no window end")
    }

    func testSelectionUsesOnlyRealActivityIDsFromTheCapturedSnapshot() throws {
        // Ticket 99 exists on the topic but has no activity mapping; its id
        // must never be accepted as an activity id.
        let listed = try detail("\"activityList\":[{\"id\":41,\"name\":\"Morning session\"}],\"omsTicketList\":[{\"id\":99,\"name\":\"Ticket only\"}]")
        XCTAssertEqual(listed.tickets.map(\.id), [99])
        var flow = TopicSessionSelectionFlow()
        let scope = UUID()
        flow.open(scope: scope, activityIDs: try XCTUnwrap(listed.activities).map(\.id))
        XCTAssertNil(flow.select(activityID: 99, hasDestination: true))
        XCTAssertNil(flow.select(activityID: 7, hasDestination: true), "The topic id is not an activity id")
        XCTAssertEqual(flow.select(activityID: 41, hasDestination: true), 41)
    }

    func testDuplicateTapAndMissingDestinationCannotSelect() throws {
        var flow = TopicSessionSelectionFlow()
        flow.open(scope: UUID(), activityIDs: [41, 42])
        XCTAssertNil(flow.select(activityID: 41, hasDestination: false))
        XCTAssertEqual(flow.select(activityID: 41, hasDestination: true), 41)
        XCTAssertNil(flow.select(activityID: 42, hasDestination: true), "A second tap must not push another activity")
        XCTAssertNil(flow.select(activityID: 41, hasDestination: true))
        flow.returnedFromActivity()
        XCTAssertEqual(flow.select(activityID: 42, hasDestination: true), 42, "Returning re-arms an explicit new choice")
    }

    func testCloseReopenBackgroundAndScopeChangeRejectStaleIDs() throws {
        var flow = TopicSessionSelectionFlow()
        let firstScope = UUID()
        let firstPresentation = flow.open(scope: firstScope, activityIDs: [41])
        XCTAssertEqual(flow.open(scope: firstScope, activityIDs: [41]), firstPresentation, "Reopening while presented is a no-op")
        flow.close()
        XCTAssertNil(flow.select(activityID: 41, hasDestination: true))

        let secondPresentation = flow.open(scope: firstScope, activityIDs: [42])
        XCTAssertGreaterThan(secondPresentation, firstPresentation)
        XCTAssertNil(flow.select(activityID: 41, hasDestination: true), "An id from the earlier presentation is stale")
        XCTAssertEqual(flow.select(activityID: 42, hasDestination: true), 42)

        flow.returnedFromActivity()
        flow.backgrounded()
        XCTAssertFalse(flow.isPresented)
        XCTAssertNil(flow.select(activityID: 42, hasDestination: true), "Nothing is replayed after backgrounding")

        flow.open(scope: firstScope, activityIDs: [42])
        XCTAssertTrue(flow.scopeChanged(to: UUID()))
        XCTAssertFalse(flow.isPresented)
        XCTAssertNil(flow.select(activityID: 42, hasDestination: true), "An account change discards the snapshot")
        XCTAssertFalse(flow.scopeChanged(to: UUID()), "No sheet is presented to dismiss after invalidation")
    }
}
