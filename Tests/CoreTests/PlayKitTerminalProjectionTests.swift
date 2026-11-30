import XCTest
@testable import QuestifyCore

/// MP `components/playkit` terminal-result (G1-playkit-a).
final class PlayKitTerminalProjectionTests: XCTestCase {
    private func state(_ status: String, _ extra: String = "") throws -> PlayAdvancedState {
        let text = #"{"sessionId":1,"nodeId":2,"version":3,"activityId":0,"topicId":4,"status":""# + status + "\"" + extra + "}"
        return try PlayAdvancedState(JSONDecoder().decode(PlayWireValue.self, from: Data(text.utf8)))
    }

    func testRunningSessionHasNoTerminalPanel() throws {
        XCTAssertNil(PlayKitTerminalProjection(state: try state("RUNNING")))
        XCTAssertNil(PlayKitTerminalProjection(state: try state("COMPLETED", #","canRetry":true"#)), "a plain completed run is not terminal")
    }

    func testFailedAndExpiredCarryServerLinesOnly() throws {
        let failed = try XCTUnwrap(PlayKitTerminalProjection(state: try state("FAILED", #","score":0,"completedUnits":2,"outcomeFeedback":{"reply":"再来。  好","images":["https://a/1.png",""]}"#)))
        XCTAssertFalse(failed.expired); XCTAssertNil(failed.score); XCTAssertEqual(failed.completedUnits, 2)
        XCTAssertEqual(failed.feedback, "再来。好"); XCTAssertEqual(failed.images, ["https://a/1.png"]); XCTAssertFalse(failed.canRetry)
        let expired = try XCTUnwrap(PlayKitTerminalProjection(state: try state("EXPIRED", #","score":5,"canRetry":true,"ownerType":2"#)))
        XCTAssertTrue(expired.expired); XCTAssertEqual(expired.score, 5); XCTAssertTrue(expired.canRetry); XCTAssertTrue(expired.leader); XCTAssertFalse(expired.challenge)
    }

    func testCompletedChallengeWithRetryIsTerminalAndR5NeedsChallengeOrPlainOutcome() throws {
        XCTAssertNotNil(PlayKitTerminalProjection(state: try state("COMPLETED", #","canRetry":true,"challenge":{"goal":3}"#)))
        XCTAssertNil(PlayKitTerminalProjection(state: try state("FAILED", #","config":{"outcomeRulesVersion":1}"#)))
        XCTAssertNotNil(PlayKitTerminalProjection(state: try state("FAILED", #","config":{"outcomeRulesVersion":1},"plainOutcome":true"#)))
    }

    func testTidyJoinsChineseNumerals() {
        XCTAssertEqual(PlayKitTerminalProjection.tidy("第二十三站"), "第二\u{2060}十\u{2060}三站")
        XCTAssertEqual(PlayKitTerminalProjection.tidy("好，  走"), "好，走")
    }
}

/// MP `playkit-album` upload states (G1-playkit-a).
final class PlayKitAlbumUploadStateTests: XCTestCase {
    func testCtaAndLineFollowMPOrder() {
        XCTAssertEqual(PlayKitAlbumUploadState.none.ctaKey, "playkit.album.complete")
        XCTAssertNil(PlayKitAlbumUploadState.none.lineKey)
        XCTAssertEqual(PlayKitAlbumUploadState.uploaded.ctaKey, "playkit.album.cta.resubmit")
        XCTAssertTrue(PlayKitAlbumUploadState.uploaded.offersReselect)
        XCTAssertEqual(PlayKitAlbumUploadState.retry.lineKey, "playkit.album.status.retry")
        XCTAssertEqual(PlayKitAlbumUploadState.rejected.ctaKey, "playkit.album.cta.reselect")
        XCTAssertFalse(PlayKitAlbumUploadState.reselect.offersReselect)
    }
    func testFailureMapping() {
        XCTAssertEqual(PlayKitAlbumUploadState.failure(.unknownResult), .retry)
        XCTAssertEqual(PlayKitAlbumUploadState.failure(.rejected(400, "照片审核中")), .reviewPending)
        XCTAssertEqual(PlayKitAlbumUploadState.failure(.rejected(400, "审核未通过")), .rejected)
        XCTAssertEqual(PlayKitAlbumUploadState.failure(.malformed), .reselect)
    }
}

/// MP `utils/kit-draft.js` (G1-playkit-a).
final class PlayKitDraftStoreTests: XCTestCase {
    func testDraftRoundTripAndEmptyScopeStoresNothing() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PlayKitDraftStoreTests"))
        defaults.removePersistentDomain(forName: "PlayKitDraftStoreTests")
        let store = PlayKitDraftStore(defaults: defaults)
        XCTAssertNil(PlayKitDraftStore.key(scope: nil, kind: "note"))
        XCTAssertNil(PlayKitDraftStore.key(scope: "", kind: "note"))
        let key = PlayKitDraftStore.key(scope: "cn:7:s1:n2", kind: "note")
        XCTAssertEqual(key, "cy_kit_draft:cn:7:s1:n2:note")
        store.write(key, ["text": "半句话"])
        XCTAssertEqual(store.read(key), ["text": "半句话"])
        store.clear(key)
        XCTAssertEqual(store.read(key), [:])
    }
}
