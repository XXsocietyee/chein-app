import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, k60-contracts-c slice 7: `api/im/poll/*` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Each test drives the real `GroupPollService` through a recording transport and pins the HTTP method,
/// the query/body parameter names and the fields decoded from a realistic fixture.
/// No secrets: hosts are `*.example.test`, tokens are dummy strings.
private final class K60PollRecorder: HTTPTransport {
    var requests: [URLRequest] = []
    var reply = Data()
    var status = 200
    func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, status) }
}

@MainActor final class K60GroupPollContractTests: XCTestCase {
    private let base = URL(string: "https://poll.example.test")!
    private let token = "test-only-k60-poll-token"
    private let pollKey = "6f1c2d3e-4a5b-4c6d-8e9f-0a1b2c3d4e5f"
    private let allPaths: Set<String> = ["api/im/poll/create-receipt", "api/im/poll/result", "api/im/poll/create", "api/im/poll/vote", "api/im/poll/close"]

    private func scope() throws -> IMScope { try .init(identity: .init(accountID: 7, epoch: 1), conversationID: 12) }

    private func service(_ recorder: K60PollRecorder, paths: Set<String>? = nil) throws -> GroupPollService {
        GroupPollService(configuration: try APIConfiguration(baseURL: base), transport: recorder, enabledPaths: paths ?? allPaths)
    }

    private func pollRow(_ overrides: [String: Any] = [:]) -> [String: Any] {
        var row: [String: Any] = ["id": 31, "conversationId": 12, "creatorMemberId": 7, "clientPollKey": pollKey,
            "question": "周六去哪条路线？", "selectionMode": "SINGLE", "visibility": "PUBLIC", "status": "OPEN",
            "deadlineAt": 4_102_444_800_000, "version": 1, "messageId": 44,
            "options": [["id": 51, "pollId": 31, "position": 1, "content": "外滩夜跑", "voteCount": 2],
                        ["id": 52, "pollId": 31, "position": 2, "content": "西岸滨江", "voteCount": 1]],
            "totalVoters": 3, "myOptionId": 51]
        row.merge(overrides) { _, new in new }
        return row
    }

    private func envelope(_ data: [String: Any]) throws -> Data {
        let root: [String: Any] = ["code": 200, "msg": "ok", "data": data]
        return try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])
    }

    private func reference() throws -> GroupPollReference {
        let poll = try JSONDecoder().decode(GroupPoll.self, from: JSONSerialization.data(withJSONObject: pollRow()))
        return GroupPollReference(poll: poll)
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func jsonKeys(_ request: URLRequest) throws -> Set<String> {
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        return Set(object.keys)
    }

    func testCreationReceiptIsGetWithConversationAndPollKeyAndDecodesAppliedPoll() async throws {
        let recorder = K60PollRecorder()
        recorder.reply = try envelope(["source": "original-poll-create-v1", "state": "APPLIED", "conversation_id": "12",
            "creator_member_id": "7", "client_poll_key": pollKey, "poll_id": "31", "message_id": "44",
            "request_hash": String(repeating: "ab", count: 32), "poll": pollRow()])
        let receipt = try await service(recorder).creationReceipt(scope: try scope(), clientPollKey: pollKey, token: token)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(recorder.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.url?.path, "/api/im/poll/create-receipt")
        XCTAssertEqual(queryNames(request), ["conversation_id", "client_poll_key"])
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertEqual(receipt.state, .applied)
        XCTAssertEqual(receipt.requestHash, String(repeating: "ab", count: 32))
        let poll = try XCTUnwrap(receipt.poll)
        XCTAssertEqual(poll.id, 31)
        XCTAssertEqual(poll.messageId, 44)
        XCTAssertEqual(poll.question, "周六去哪条路线？")
        XCTAssertEqual(poll.options.map(\.content), ["外滩夜跑", "西岸滨江"])
        XCTAssertEqual(poll.options.compactMap(\.voteCount), [2, 1])
        XCTAssertEqual(poll.totalVoters, 3)
        XCTAssertEqual(poll.myOptionId, 51)
        XCTAssertEqual(poll.deadlineAt?.value, Date(timeIntervalSince1970: 4_102_444_800))
    }

    func testResultIsPostFormWithPollIDAndDecodesTalliesAndMyChoice() async throws {
        let recorder = K60PollRecorder()
        recorder.reply = try envelope(pollRow(["status": "CLOSED", "version": 2]))
        let poll = try await service(recorder).result(try reference(), token: token)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/poll/result")
        XCTAssertEqual(queryNames(request), [])
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        let body = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        XCTAssertTrue(body.contains("name=\"poll_id\"\r\n\r\n31\r\n"))
        XCTAssertEqual(poll.status, "CLOSED")
        XCTAssertFalse(poll.isOpen())
        XCTAssertTrue(poll.hasResults)
        XCTAssertEqual(poll.totalVoters, 3)
        XCTAssertEqual(poll.options.map(\.position), [1, 2])
    }

    func testCreateIsPostJSONWithDraftKeysAndDecodesTheNewCard() async throws {
        let recorder = K60PollRecorder()
        recorder.reply = try envelope(pollRow(["options": [["id": 51, "pollId": 31, "position": 1, "content": "外滩夜跑"],
                                                         ["id": 52, "pollId": 31, "position": 2, "content": "西岸滨江"]],
                                               "totalVoters": NSNull(), "myOptionId": NSNull()]))
        let draft = try GroupPollDraft(conversationID: 12, question: "周六去哪条路线？", options: ["外滩夜跑", "西岸滨江"],
                                       deadline: Date(timeIntervalSince1970: 4_102_444_800), clientPollKey: pollKey)
        let poll = try await service(recorder).perform(.create(draft), scope: try scope(), reference: nil, token: token)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/poll/create")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try jsonKeys(request), ["conversationId", "clientPollKey", "question", "options", "deadlineAt"])
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(object["deadlineAt"] as? Int64, 4_102_444_800_000)
        XCTAssertEqual(object["options"] as? [String], ["外滩夜跑", "西岸滨江"])
        XCTAssertEqual(poll.clientPollKey, pollKey)
        XCTAssertEqual(poll.creatorMemberId, 7)
        XCTAssertFalse(poll.hasResults)
        XCTAssertTrue(poll.isOpen(now: Date(timeIntervalSince1970: 1_800_000_000)))
    }

    func testVoteIsPostJSONWithPollAndOptionAndDecodesMyOption() async throws {
        let recorder = K60PollRecorder()
        recorder.reply = try envelope(pollRow(["myOptionId": 52, "options": [["id": 51, "pollId": 31, "position": 1, "content": "外滩夜跑", "voteCount": 2],
                                                                             ["id": 52, "pollId": 31, "position": 2, "content": "西岸滨江", "voteCount": 2]],
                                               "totalVoters": 4]))
        let poll = try await service(recorder).perform(.vote(pollID: 31, optionID: 52), scope: try scope(), reference: try reference(), token: token)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/poll/vote")
        XCTAssertEqual(try jsonKeys(request), ["pollId", "optionId"])
        XCTAssertEqual(poll.myOptionId, 52)
        XCTAssertEqual(poll.totalVoters, 4)
    }

    func testCloseIsPostJSONWithPollAndExpectedVersionAndDecodesClosedNextVersion() async throws {
        let recorder = K60PollRecorder()
        recorder.reply = try envelope(pollRow(["status": "CLOSED", "version": 2]))
        let poll = try await service(recorder).perform(.close(pollID: 31, expectedVersion: 1), scope: try scope(), reference: try reference(), token: token)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/poll/close")
        XCTAssertEqual(try jsonKeys(request), ["pollId", "expectedVersion"])
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(object["expectedVersion"] as? Int, 1)
        XCTAssertEqual(poll.status, "CLOSED")
        XCTAssertEqual(poll.version, 2)
    }

    func testRoutesOutsideTheEnabledGrantSendNothing() async throws {
        let recorder = K60PollRecorder()
        let closed = try service(recorder, paths: [])
        do { _ = try await closed.result(try reference(), token: token); XCTFail("result sent without its grant") } catch {}
        do { _ = try await closed.perform(.vote(pollID: 31, optionID: 51), scope: try scope(), reference: try reference(), token: token); XCTFail("vote sent without its grant") } catch {}
        do { _ = try await closed.creationReceipt(scope: try scope(), clientPollKey: pollKey, token: token); XCTFail("receipt sent without its grant") } catch {}
        XCTAssertEqual(recorder.requests.count, 0)
    }
}
