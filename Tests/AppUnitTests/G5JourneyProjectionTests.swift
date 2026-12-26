import XCTest
@testable import Questify

/// G5-journey: wave2 settle medal / quote wiring and the seat "one token per empty seat" rule.
@MainActor final class G5JourneyProjectionTests: XCTestCase {
    private func ok(_ json: String) -> JourneyEnvelope {
        JourneyEnvelope(httpStatus: 200, code: "200", netFail: false, message: nil, dataJSON: Data(json.utf8), receiptReread: false)
    }

    func testSettleReportCarriesMedalAndQuoteAndTopicFillsOnlyGaps() throws {
        let scope = JourneyRunScope(activityID: nil, topicID: "9", runID: nil, topicName: nil, registrationID: nil)
        guard case .ready(let report) = PlayerJourneyProjection.report(ok(#"""
        {"topicId":9,"scopeKind":"RUN","runState":"COMPLETED","completionKind":"LEGITIMATE_COMPLETION","finishMedalName":"夜巡者","endingQuote":"城市记得你"}
        """#), scope: scope, surface: .settle) else { return XCTFail("ready") }
        XCTAssertEqual(report.medalName, "夜巡者")
        XCTAssertNil(report.medalImageURL)
        XCTAssertEqual(report.endingQuote, "城市记得你")
        let head = try XCTUnwrap(PlayerJourneyProjection.topicHead(ok(#"""
        {"name":"城","imgUrl":"https://cdn.example.com/cover.jpg,https://cdn.example.com/2.jpg","finishMedalImg":"https://cdn.example.com/m.png","finishMedalName":"别的名字"}
        """#)))
        let filled = PlayerJourneyProjection.fillMedal(report, from: head)
        XCTAssertEqual(filled.medalImageURL, "https://cdn.example.com/m.png", "the topic fills a missing image")
        XCTAssertEqual(filled.medalName, "夜巡者", "the report's own name wins")
        XCTAssertNil(report.coverURL, "the report sends no cover")
        XCTAssertEqual(filled.coverURL, "https://cdn.example.com/cover.jpg", "the topic's first picture is the cover")
    }

    func testFreeSeatsRemainOnlyWithInviteRightAndAnOpenSeat() {
        let open = #"""
        {"registrationId":5,"topicId":9,"seatCount":3,"freeSeats":1,"buyerIsCaller":true,"readOnly":false,
         "seats":[{"seatNo":1,"state":"BUYER"},{"seatNo":2,"state":"INVITED","invitationId":44},{"seatNo":3,"state":"AVAILABLE"}]}
        """#
        guard case .ready(let lobby) = PlayerJourneyProjection.seats(ok(open), choices: nil, registrationID: "5") else { return XCTFail("ready") }
        XCTAssertTrue(PlayerJourneyProjection.freeSeatsRemain(lobby), "another empty seat: the shared token is spent")
        let full = #"""
        {"registrationId":5,"topicId":9,"seatCount":2,"freeSeats":0,"buyerIsCaller":true,"readOnly":false,
         "seats":[{"seatNo":1,"state":"BUYER"},{"seatNo":2,"state":"INVITED","invitationId":44}]}
        """#
        guard case .ready(let last) = PlayerJourneyProjection.seats(ok(full), choices: nil, registrationID: "5") else { return XCTFail("ready") }
        XCTAssertFalse(PlayerJourneyProjection.freeSeatsRemain(last), "the last INVITED seat keeps its token")
    }
}
