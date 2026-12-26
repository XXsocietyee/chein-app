import XCTest
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

@MainActor final class OrientScoreReviewWriterTests: XCTestCase {
    private func score(status: Int = 1) throws -> OrientSessionScore {
        let json = """
        {"sessionId":9,"topicId":3,"activityId":0,"status":\(status),"totalCenti":1700,\
        "byDimension":{"TASK":2000,"PUZZLE":0,"BONUS":0,"PENALTY":-300,"ADJUSTMENT":0},\
        "timeline":[{"entryId":30,"dimension":"TASK","deltaCenti":2000,"runningCenti":2000,"reasonCode":"TASK_DONE"}],\
        "settlement":null,"appeals":[],"disputes":[]}
        """
        return try JSONDecoder().decode(OrientSessionScore.self, from: Data(json.utf8))
    }

    private func writer(_ transport: OrientTestTransport, status: Int = 1) throws -> OrientScoreReviewWriter {
        try OrientScoreReviewWriter(
            configuration: APIConfiguration(baseURL: URL(string: "https://example.test")!),
            transport: transport, token: { "synthetic-token" },
            ownerNamespace: "synthetic-cn-realm", accountID: 1, role: "player",
            score: try score(status: status),
            grantedPaths: [OrientScoreReviewWriter.appealPath, OrientScoreReviewWriter.disputePath])
    }

    private func record(reason: String = "申请复核", key: String = "score-key-01", entry: Int? = 30, status: Int = 0) -> String {
        let entryField = entry.map { "\"entryId\":\"\($0)\"" } ?? "\"entryId\":null"
        return """
        {"id":"72","sessionId":"9","memberId":"1",\(entryField),"nodeId":null,"reason":"\(reason)",\
        "status":\(status),"idempotencyKey":"\(key)","resolutionEntryId":null,"resolutionNote":null,"windowDeadline":null}
        """
    }

    private func paths(_ transport: OrientTestTransport) -> [String] {
        transport.requests.compactMap { $0.url?.path }
    }

    func testAppealSuccessDoesNotRereadOrCallSyncSettlePurchaseOrPayout() async throws {
        let transport = OrientTestTransport()
        transport.append(record())
        let writer = try self.writer(transport)
        try await writer.submit(kind: .appeal, reason: " 申请复核 ", key: "score-key-01", entryID: 30)
        XCTAssertNil(writer.lockedKey)
        XCTAssertEqual(paths(transport), ["/api/orient/scoring/appeal"])
        let body = String(data: transport.requests[0].httpBody ?? Data(), encoding: .utf8)
        XCTAssertEqual(body, "entryId=30&idempotencyKey=score-key-01&reason=%E7%94%B3%E8%AF%B7%E5%A4%8D%E6%A0%B8&sessionId=9")
        XCTAssertFalse(paths(transport).contains { $0.contains("sync") || $0.contains("settle") || $0.contains("purchase") || $0.contains("payout") })
    }

    func testClientErrorReleasesTheIdWithoutAReceiptRead() async throws {
        let transport = OrientTestTransport()
        transport.append("null", code: 400, status: 400)
        let writer = try self.writer(transport)
        do {
            try await writer.submit(kind: .appeal, reason: "申请复核", key: "score-key-01", entryID: 30)
            XCTFail("a 4xx is not success")
        } catch let outcome as OrientScoreReviewOutcome {
            guard case .rejected = outcome else { return XCTFail("expected a confirmed rejection") }
        }
        XCTAssertNil(writer.lockedKey)
        XCTAssertEqual(paths(transport), ["/api/orient/scoring/appeal"])
    }

    func testTransportFailureStaysLockedUntilTheReceiptMatches() async throws {
        let transport = OrientTestTransport()
        transport.replies.append(.failure(URLError(.networkConnectionLost)))
        transport.append("{\"state\":\"NOT_FOUND\",\"kind\":\"APPEAL\",\"idempotencyKey\":\"score-key-01\"}")
        let writer = try self.writer(transport)
        do {
            try await writer.submit(kind: .appeal, reason: "申请复核", key: "score-key-01", entryID: 30)
            XCTFail("an unknown transport result is not success")
        } catch let outcome as OrientScoreReviewOutcome {
            XCTAssertEqual(outcome, .unknown)
        }
        XCTAssertEqual(writer.lockedKey, "score-key-01")
        XCTAssertEqual(paths(transport), ["/api/orient/scoring/appeal", "/api/orient/scoring/receipt"])
        let firstBody = transport.requests[0].httpBody

        do {
            try await writer.submit(kind: .appeal, reason: "改写理由", key: "other-key", entryID: 31)
            XCTFail("a new id must not replace a locked one")
        } catch let outcome as OrientScoreReviewOutcome {
            XCTAssertEqual(outcome, .unknown)
        }
        XCTAssertEqual(writer.lockedKey, "score-key-01")
        XCTAssertEqual(transport.requests.count, 2)

        transport.append("{\"state\":\"NOT_FOUND\",\"kind\":\"APPEAL\",\"idempotencyKey\":\"score-key-01\"}")
        transport.append(record())
        do {
            try await writer.submit(kind: .appeal, reason: "改写理由", key: "score-key-01", entryID: 31)
            XCTFail("the replay sent the earlier text, so the new one is not reported as sent")
        } catch let outcome as OrientScoreReviewOutcome {
            XCTAssertEqual(outcome, .rejected("上一次的内容已提交，这次的没有提交"))
        }
        XCTAssertNil(writer.lockedKey)
        XCTAssertEqual(transport.requests[3].httpBody, firstBody)
        XCTAssertEqual(transport.requests[3].url, transport.requests[0].url)
        XCTAssertEqual(paths(transport).filter { $0.hasSuffix("/appeal") }.count, 2)
        XCTAssertTrue(paths(transport).allSatisfy {
            $0 == "/api/orient/scoring/appeal" || $0 == "/api/orient/scoring/receipt"
        })
    }

    func testServerErrorThenMatchingReceiptIsSuccess() async throws {
        let transport = OrientTestTransport()
        transport.append("null", code: 500, status: 500)
        let wrapped = "{\"state\":\"PENDING\",\"kind\":\"APPEAL\",\"idempotencyKey\":\"score-key-01\",\"record\":\(record())}"
        transport.append(wrapped)
        let writer = try self.writer(transport)
        try await writer.submit(kind: .appeal, reason: "申请复核", key: "score-key-01", entryID: 30)
        XCTAssertNil(writer.lockedKey)
        XCTAssertEqual(paths(transport), ["/api/orient/scoring/appeal", "/api/orient/scoring/receipt"])
        XCTAssertEqual(transport.requests[1].url?.query, "idempotencyKey=score-key-01&kind=APPEAL&sessionId=9")
    }

    /// A lost answer, then the same text again: the receipt has it, so it is sent.
    func testTheSameTextAfterALostAnswerIsSubmitted() async throws {
        let transport = OrientTestTransport()
        let writer = try await lockedWriter(transport)
        transport.append("{\"state\":\"PENDING\",\"kind\":\"APPEAL\",\"idempotencyKey\":\"score-key-01\",\"record\":\(record())}")
        try await writer.submit(kind: .appeal, reason: " 申请复核 ", key: "score-key-01", entryID: 30)
        XCTAssertNil(writer.lockedKey)
        XCTAssertEqual(paths(transport).filter { $0.hasSuffix("/appeal") }.count, 1)
    }

    /// The server holds the earlier appeal. Another text, entry, stop or kind was not sent, and the next id is free for it.
    func testAChangedRequestIsNeverReportedAsTheEarlierOne() async throws {
        let changed: [(OrientScoreReviewModel.Kind, String, Int?, Int?)] = [
            (.appeal, "改写理由", 30, nil), (.appeal, "申请复核", 31, nil), (.appeal, "申请复核", nil, 12), (.dispute, "申请复核", nil, nil)
        ]
        for (kind, reason, entry, node) in changed {
            let transport = OrientTestTransport()
            let writer = try await lockedWriter(transport)
            transport.append("{\"state\":\"PENDING\",\"kind\":\"APPEAL\",\"idempotencyKey\":\"score-key-01\",\"record\":\(record())}")
            do {
                try await writer.submit(kind: kind, reason: reason, key: "score-key-01", entryID: entry, nodeID: node)
                XCTFail("only the earlier appeal is on the server")
            } catch let outcome as OrientScoreReviewOutcome {
                XCTAssertEqual(outcome, .rejected("上一次的内容已提交，这次的没有提交"))
            }
            XCTAssertNil(writer.lockedKey)
        }
    }

    func testAChangedRequestAfterTheEarlierOneWasRefusedAsksToSubmitAgain() async throws {
        let transport = OrientTestTransport()
        let writer = try await lockedWriter(transport)
        transport.append("{\"state\":\"NOT_FOUND\",\"kind\":\"APPEAL\",\"idempotencyKey\":\"score-key-01\"}")
        transport.append("null", code: 400, status: 400)
        do {
            try await writer.submit(kind: .appeal, reason: "改写理由", key: "score-key-01", entryID: 30)
            XCTFail("nothing was accepted")
        } catch let outcome as OrientScoreReviewOutcome {
            XCTAssertEqual(outcome, .rejected("这次的内容还没有提交，请再提交一次"))
        }
        XCTAssertNil(writer.lockedKey)
    }

    func testARefusalSaysTheServersOwnSafeSentence() async throws {
        for (message, shown) in [("这条计分已经申诉过", "这条计分已经申诉过"), ("java.lang.Exception 错误", "服务器没有接受这次提交。")] {
            let transport = OrientTestTransport()
            transport.replies.append(.success((Data("{\"code\":400,\"msg\":\"\(message)\",\"data\":null}".utf8), 200)))
            let made = try writer(transport)
            do {
                try await made.submit(kind: .appeal, reason: "申请复核", key: "score-key-01", entryID: 30)
                XCTFail("a refusal is not success")
            } catch let outcome as OrientScoreReviewOutcome {
                XCTAssertEqual(outcome, .rejected(shown))
            }
        }
    }

    /// The scoring service refuses with HTTP 200, `code` 500 and its own `errorCode`: nothing was written, the id is free,
    /// no receipt is asked for, and the player reads why.
    func testARefusalOfTheScoringServiceIsNotALostAnswer() async throws {
        defer { W8Text.languageOverride = nil }
        let refusals = [("ORIENT_WINDOW_CLOSED", "已超过申诉期限", "The deadline has passed"),
                        ("ORIENT_ALREADY_OPEN", "该条目已有待处理的申诉", "One request is already being reviewed"),
                        ("ORIENT_NOT_FOUND", "计分条目不存在", "The server did not accept this.")]
        for (code, message, english) in refusals {
            for language in ["zh-Hans", "en"] {
                W8Text.languageOverride = language
                let transport = OrientTestTransport()
                let reply = "{\"code\":500,\"msg\":\"\(message)\",\"errorCode\":\"\(code)\"}"
                transport.replies.append(.success((Data(reply.utf8), 200)))
                let made = try writer(transport)
                do {
                    try await made.submit(kind: .appeal, reason: "申请复核", key: "score-key-01", entryID: 30)
                    XCTFail("a refusal is not success")
                } catch let outcome as OrientScoreReviewOutcome {
                    XCTAssertEqual(outcome, .rejected(language == "en" ? english : message))
                }
                XCTAssertNil(made.lockedKey)
                XCTAssertEqual(paths(transport), ["/api/orient/scoring/appeal"])
            }
        }
    }

    /// `code` 500 without a code of the scoring service says nothing about the write.
    func testAServerErrorWithoutAScoringCodeStaysUnknown() async throws {
        let transport = OrientTestTransport()
        transport.append("null", code: 500)
        transport.append("{\"state\":\"NOT_FOUND\",\"kind\":\"APPEAL\",\"idempotencyKey\":\"score-key-01\"}")
        let made = try writer(transport)
        do {
            try await made.submit(kind: .appeal, reason: "申请复核", key: "score-key-01", entryID: 30)
            XCTFail("an unknown result is not success")
        } catch let outcome as OrientScoreReviewOutcome {
            XCTAssertEqual(outcome, .unknown)
        }
        XCTAssertEqual(made.lockedKey, "score-key-01")
    }

    /// Entry 30 with 申请复核 was sent and its answer lost.
    private func lockedWriter(_ transport: OrientTestTransport) async throws -> OrientScoreReviewWriter {
        transport.replies.append(.failure(URLError(.networkConnectionLost)))
        transport.append("{\"state\":\"NOT_FOUND\",\"kind\":\"APPEAL\",\"idempotencyKey\":\"score-key-01\"}")
        let made = try writer(transport)
        do {
            try await made.submit(kind: .appeal, reason: "申请复核", key: "score-key-01", entryID: 30)
            XCTFail("a lost answer is not success")
        } catch let outcome as OrientScoreReviewOutcome {
            XCTAssertEqual(outcome, .unknown)
        }
        return made
    }

    func testDisputeUsesItsOwnPathAndRefusesAnOpenRound() async throws {
        let transport = OrientTestTransport()
        let open = try writer(transport, status: 0)
        do {
            try await open.submit(kind: .dispute, reason: "成绩异议", key: "score-key-02", entryID: nil)
            XCTFail("an open round cannot dispute")
        } catch let outcome as OrientScoreReviewOutcome {
            guard case .rejected = outcome else { return XCTFail("expected a client rejection") }
        }
        XCTAssertNil(open.lockedKey)
        XCTAssertTrue(transport.requests.isEmpty)

        transport.append(record(reason: "成绩异议", key: "score-key-02", entry: nil))
        let finished = try writer(transport, status: 1)
        try await finished.submit(kind: .dispute, reason: "成绩异议", key: "score-key-02", entryID: nil)
        XCTAssertEqual(paths(transport), ["/api/orient/scoring/dispute"])
        let body = String(data: transport.requests[0].httpBody ?? Data(), encoding: .utf8) ?? ""
        XCTAssertFalse(body.contains("entryId="))
        XCTAssertFalse(body.contains("nodeId="))
        XCTAssertNil(finished.lockedKey)
    }

    func testMissedTaskAppealSendsNodeIdWithoutAnEntry() async throws {
        let transport = OrientTestTransport()
        transport.append("""
        {"id":"72","sessionId":"9","memberId":"1","entryId":null,"nodeId":"12","reason":"漏记任务",\
        "status":0,"idempotencyKey":"score-key-node","resolutionEntryId":null,"resolutionNote":null,"windowDeadline":null}
        """)
        let writer = try self.writer(transport)
        try await writer.submit(kind: .appeal, reason: "漏记任务", key: "score-key-node", entryID: nil, nodeID: 12)
        XCTAssertNil(writer.lockedKey)
        XCTAssertEqual(paths(transport), ["/api/orient/scoring/appeal"])
        let body = String(data: transport.requests[0].httpBody ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(body.contains("nodeId=12"))
        XCTAssertFalse(body.contains("entryId="))
        XCTAssertTrue(body.contains("sessionId=9"))
    }

    func testMissingEntryDoesNotBuildARequest() async throws {
        let transport = OrientTestTransport()
        let writer = try self.writer(transport)
        do {
            try await writer.submit(kind: .appeal, reason: "申请复核", key: "score-key-01", entryID: nil)
            XCTFail("an appeal needs a ledger entry")
        } catch is OrientScoreReviewOutcome {}
        XCTAssertNil(writer.lockedKey)
        XCTAssertTrue(transport.requests.isEmpty)
    }

    func testGrantWithoutTheTwoWritesCannotBeConstructed() {
        XCTAssertThrowsError(try OrientScoreReviewWriter(
            configuration: APIConfiguration(baseURL: URL(string: "https://example.test")!),
            transport: OrientTestTransport(), token: { "synthetic-token" },
            ownerNamespace: "synthetic-cn-realm", accountID: 1, role: "player",
            score: try score(),
            grantedPaths: [OrientScoreReviewWriter.appealPath]))
    }
}
