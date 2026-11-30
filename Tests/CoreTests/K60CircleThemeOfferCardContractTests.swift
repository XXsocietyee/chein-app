import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 22): the two circle-theme
/// reads of MP `pages/play/circle/index` that slice 13 left open, `GET api/circle-theme/instance/{topicId}/offers`
/// (the offer list: candidateCode, candidateName, supplyName, offerId, completed) and
/// `GET api/circle-theme/session/{sessionId}/card` (the session card the writes are confirmed by).
/// Drives the real `PlayExperienceService` through a recording transport. Dummy tokens only.
@MainActor private final class K60CircleOfferWire: HTTPTransport {
    var requests: [URLRequest] = []
    var reply = Data(#"{"code":200,"msg":"ok","data":null}"#.utf8)
    func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
}

@MainActor final class K60CircleThemeOfferCardContractTests: XCTestCase {
    private let offerBase = URL(string: "https://circle-offer.example.test/prod-api")!
    private let offerToken = "k60-circle-offer-token"

    private func play(_ wire: K60CircleOfferWire, enabled: Set<PlayExperienceCapability> = [.reads, .circle]) throws -> PlayExperienceService {
        PlayExperienceService(configuration: try APIConfiguration(baseURL: offerBase), transport: wire, enabled: enabled)
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    func testOffersIsBareGetOnTopicPathAndKeepsEveryOfferRow() async throws {
        let wire = K60CircleOfferWire()
        wire.reply = envelope(#"[{"offerId":3301,"candidateCode":"FRIENDS","candidateName":"湖滨咖啡","supplyName":"双人拿铁","completed":false},{"offerId":3302,"candidateCode":"FRIENDS","candidateName":"外滩书店","supplyName":"明信片一张","completed":true},{"offerId":3303,"candidateCode":"FRIENDS","candidateName":"江边甜品","supplyName":"半价甜点","completed":false}]"#)
        let rows = try await play(wire).circleOffers(topicID: 7901, token: offerToken)
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/circle-theme/instance/7901/offers")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), offerToken)
        XCTAssertEqual(rows.count, 3)
        XCTAssertEqual(rows.map { $0["offerId"].integer }, [3301, 3302, 3303])
        XCTAssertEqual(rows.map { $0["candidateName"].text }, ["湖滨咖啡", "外滩书店", "江边甜品"])
        XCTAssertEqual(rows[0]["candidateCode"].text, "FRIENDS")
        XCTAssertEqual(rows[1]["supplyName"].text, "明信片一张")
        XCTAssertEqual(rows[1]["completed"].bool, true)
    }

    func testOffersThatAreNotObjectRowsAreMalformedAndBadTopicSendsNothing() async throws {
        let wire = K60CircleOfferWire()
        wire.reply = envelope(#"[{"offerId":3301},"bad-row"]"#)
        do { _ = try await play(wire).circleOffers(topicID: 7901, token: offerToken); XCTFail("Every row must be an object") }
        catch { XCTAssertEqual(error as? PlayExperienceError, .malformed) }
        wire.reply = envelope(#"{"offerId":3301}"#)
        do { _ = try await play(wire).circleOffers(topicID: 7901, token: offerToken); XCTFail("The list must be an array") }
        catch { XCTAssertEqual(error as? PlayExperienceError, .malformed) }
        do { _ = try await play(wire).circleOffers(topicID: 0, token: offerToken); XCTFail("Topic id must be positive") } catch {}
        do { _ = try await play(wire, enabled: []).circleOffers(topicID: 7901, token: offerToken); XCTFail("Reads capability is required") }
        catch { XCTAssertEqual(error as? PlayExperienceError, .disabled) }
        XCTAssertEqual(wire.requests.count, 2)
    }

    func testCardIsBareGetOnSessionPathAndDecodesThemeRecordsAnswersAndMemoryLines() async throws {
        let wire = K60CircleOfferWire()
        wire.reply = envelope(#"{"id":"cs_8801","themeCode":"friends","status":"OPEN","recordedMerchantCount":2,"records":[{"offerId":3301,"note":"拿铁不加糖"},{"offerId":3302,"note":""}],"answers":[{"answerStage":"PRE_WISH","answerValue":"一起看日落"}],"memoryLines":["第一站：湖滨咖啡","第二站：外滩书店"]}"#)
        let card = try await play(wire).circleCard(sessionID: "cs_8801", token: offerToken)
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/circle-theme/session/cs_8801/card")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(card.sessionID, "cs_8801")
        XCTAssertEqual(card.themeCode, "FRIENDS")
        XCTAssertEqual(card.status, "OPEN")
        XCTAssertEqual(card.records.count, 2)
        XCTAssertEqual(card.answers.count, 1)
        XCTAssertEqual(card.memoryLines, ["第一站：湖滨咖啡", "第二站：外滩书店"])
        XCTAssertEqual(card.stages, ["NEXT_PICK"])
        XCTAssertTrue(card.confirms(.record(offerID: "3302", note: "")))
        XCTAssertTrue(card.confirms(.answer(stage: "PRE_WISH", value: "一起看日落")))
    }

    func testCardForAnotherSessionIsMalformedAndUnsafeSessionIDSendsNothing() async throws {
        let wire = K60CircleOfferWire()
        wire.reply = envelope(#"{"sessionId":"cs_9999","themeCode":"DATE","status":"OPEN"}"#)
        do { _ = try await play(wire).circleCard(sessionID: "cs_8801", token: offerToken); XCTFail("Card for another session") }
        catch { XCTAssertEqual(error as? PlayExperienceError, .malformed) }
        do { _ = try await play(wire).circleCard(sessionID: "../cs_8801", token: offerToken); XCTFail("Path characters are refused") } catch {}
        XCTAssertEqual(wire.requests.count, 1)
    }
}
