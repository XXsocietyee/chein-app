import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the roam passport private tools (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 5).
/// Drives `RoamPrivateToolsService` (时光胶囊 / 探索目标) and `RoamPassportToolsService` (那年今日) through a recording
/// transport. MP spec: `docs/mp-pages/subpackageTools/exploration-goals/index.md` (list fields target, progress, state,
/// startDate, endDateExclusive; `item.pct >= 0` hides the bar when the count is missing).
final class K60RoamPrivateToolsContractTests: XCTestCase {
    private actor Recorder: HTTPTransport {
        private(set) var requests: [URLRequest] = []
        private let reply: Data
        init(_ json: String) { reply = Data(json.utf8) }
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let baseURL = URL(string: "https://8120.example.test/prod-api/")!
    private let token = "roam-k60-token"
    /// 2026-10-19 12:00 Asia/Shanghai, the same instant as `RoamPassportToolsOfflineClock.asOfMs`.
    private let fixedNow = Date(timeIntervalSince1970: 1_792_382_400)

    private func envelope(_ data: String) -> String { "{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}" }

    private func tools(_ t: Recorder) throws -> RoamPrivateToolsService {
        RoamPrivateToolsService(configuration: try APIConfiguration(baseURL: baseURL), transport: t)
    }

    private func firstRequest(_ t: Recorder) async throws -> URLRequest {
        let requests = await t.requests
        XCTAssertEqual(requests.count, 1)
        return try XCTUnwrap(requests.first)
    }

    private func query(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var result: [String: String] = [:]
        for item in parts.queryItems ?? [] { result[item.name] = item.value ?? "" }
        return result
    }

    private func bodyText(_ request: URLRequest) -> String {
        String(decoding: request.httpBody ?? Data(), as: UTF8.self)
    }

    private let activeGoalJSON = #"{"id":"22","requestId":"goals_request_000001","metric":"DISTINCT_ROUTES","target":5,"startDate":"2026-10-19","endDateExclusive":"2026-11-01","progress":2,"state":"ACTIVE","privateCommemoration":false,"timeZone":"Asia/Shanghai","countingVersion":"COMPLETED_SESSION_AGGREGATE_V1","asOfMs":1792382400000,"createdAtMs":1792300000000}"#
    private let achievedGoalJSON = #"{"id":"21","requestId":"goals_request_000000","metric":"EXPLORATION_DAYS","target":3,"startDate":"2026-09-01","endDateExclusive":"2026-10-01","progress":3,"state":"ACHIEVED","privateCommemoration":true,"timeZone":"Asia/Shanghai","countingVersion":"COMPLETED_SESSION_AGGREGATE_V1","asOfMs":1792382400000,"createdAtMs":1790000000000}"#

    // MARK: 时光胶囊 api/capsules/*

    func testCapsuleListIsGetWithLimitThenBeforeIDAndRedactsLockedContent() async throws {
        let t = Recorder(envelope(#"{"items":[{"id":"12","state":"OPEN","unlockAtMs":1792339200000,"createdAtMs":1760000000000,"body":"Synthetic note to myself","photoUrl":"https://friend.test/capsule-12.jpg"},{"id":11,"state":"LOCKED","unlockAtMs":1823875200000,"createdAtMs":1761000000000,"body":"must not show","photoUrl":"https://friend.test/hidden.jpg"}],"hasMore":true,"nextBeforeId":"11"}"#))
        let service = try tools(t)
        let page = try await service.capsules(beforeID: nil, token: token)
        _ = try await service.capsules(beforeID: "11", token: token)
        let requests = await t.requests
        XCTAssertEqual(requests.count, 2)
        let first = try XCTUnwrap(requests.first), second = try XCTUnwrap(requests.last)
        XCTAssertEqual(first.httpMethod, "GET")
        XCTAssertEqual(first.url?.path, "/prod-api/api/capsules/list")
        XCTAssertEqual(RoamPrivateToolsRoute.capsuleList, "api/capsules/list")
        XCTAssertEqual(query(first), ["limit": "20"])
        XCTAssertEqual(query(second), ["limit": "20", "beforeId": "11"])
        XCTAssertNil(first.httpBody)
        XCTAssertEqual(first.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertEqual(page.items.map(\.id), ["12", "11"])
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.nextBeforeID, "11")
        let open = try XCTUnwrap(page.items.first), locked = try XCTUnwrap(page.items.last)
        XCTAssertEqual(open.state, .open)
        XCTAssertEqual(open.body, "Synthetic note to myself")
        XCTAssertEqual(open.photoURL, "https://friend.test/capsule-12.jpg")
        XCTAssertEqual(open.createdAtMs, 1_760_000_000_000)
        XCTAssertEqual(locked.state, .locked)
        XCTAssertNil(locked.body)
        XCTAssertNil(locked.photoURL)
        XCTAssertEqual(locked.unlockAtMs, 1_823_875_200_000)
        XCTAssertEqual(locked.unlockDateText, "2027-10-19")
    }

    func testCapsuleDetailIsGetWithIDAndDecodesOpenBody() async throws {
        let t = Recorder(envelope(#"{"id":"12","state":"OPEN","unlockAtMs":1792339200000,"createdAtMs":1760000000000,"body":"Synthetic note to myself","photoUrl":""}"#))
        let capsule = try await tools(t).capsule(id: "12", token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/capsules/detail")
        XCTAssertEqual(RoamPrivateToolsRoute.capsuleDetail, "api/capsules/detail")
        XCTAssertEqual(query(request), ["id": "12"])
        XCTAssertEqual(capsule.id, "12")
        XCTAssertEqual(capsule.state, .open)
        XCTAssertEqual(capsule.body, "Synthetic note to myself")
        XCTAssertNil(capsule.photoURL)
    }

    func testCapsuleReceiptIsGetWithRequestIDAndDecodesCapsule() async throws {
        let t = Recorder(envelope(#"{"id":13,"state":"LOCKED","unlockAtMs":1823875200000,"createdAtMs":1792382400000}"#))
        let capsule = try await tools(t).capsuleReceipt(requestID: "capsule_request_0001", token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/capsules/receipt")
        XCTAssertEqual(RoamPrivateToolsRoute.capsuleReceipt, "api/capsules/receipt")
        XCTAssertEqual(query(request), ["requestId": "capsule_request_0001"])
        XCTAssertEqual(capsule.id, "13")
        XCTAssertEqual(capsule.state, .locked)
        XCTAssertEqual(capsule.unlockDateText, "2027-10-19")
    }

    func testCapsuleCreateIsPostJSONWithOrderedRequestBodyPhotoUnlockDate() async throws {
        let t = Recorder(envelope(#"{"id":"13","state":"LOCKED","unlockAtMs":1823875200000,"createdAtMs":1792382400000}"#))
        let draft = RoamCapsuleDraft(requestID: "capsule_request_0001", body: "Open me next autumn", unlockDate: "2027-10-19")
        let capsule = try await tools(t).createCapsule(draft, now: fixedNow, token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/capsules/create")
        XCTAssertEqual(RoamPrivateToolsRoute.capsuleCreate, "api/capsules/create")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(bodyText(request), #"{"requestId":"capsule_request_0001","body":"Open me next autumn","photoUrl":"","unlockDate":"2027-10-19"}"#)
        XCTAssertEqual(capsule.id, "13")
        XCTAssertEqual(capsule.state, .locked)
        XCTAssertNil(capsule.body)
    }

    func testCapsuleDeleteIsPostFormWithIDAndRequiresDeletedEcho() async throws {
        let t = Recorder(envelope(#"{"id":"13","state":"DELETED","unlockAtMs":1823875200000,"createdAtMs":1792382400000}"#))
        let capsule = try await tools(t).deleteCapsule(id: "13", token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/capsules/delete")
        XCTAssertEqual(RoamPrivateToolsRoute.capsuleDelete, "api/capsules/delete")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        XCTAssertEqual(bodyText(request), "id=13")
        XCTAssertEqual(capsule.id, "13")
        XCTAssertEqual(capsule.state, .deleted)
    }

    // MARK: 探索目标 api/exploration-goals/*

    func testGoalListIsGetWithLimitAndDecodesMPListFields() async throws {
        let t = Recorder(envelope("{\"items\":[" + activeGoalJSON + "," + achievedGoalJSON + "],\"hasMore\":true,\"nextBeforeId\":\"21\"}"))
        let service = try tools(t)
        let page = try await service.goals(beforeID: nil, token: token)
        _ = try await service.goals(beforeID: "21", token: token)
        let requests = await t.requests
        XCTAssertEqual(requests.count, 2)
        let first = try XCTUnwrap(requests.first), second = try XCTUnwrap(requests.last)
        XCTAssertEqual(first.httpMethod, "GET")
        XCTAssertEqual(first.url?.path, "/prod-api/api/exploration-goals/list")
        XCTAssertEqual(RoamPrivateToolsRoute.goalList, "api/exploration-goals/list")
        XCTAssertEqual(query(first), ["limit": "20"])
        XCTAssertEqual(query(second), ["limit": "20", "beforeId": "21"])
        XCTAssertEqual(page.items.map(\.id), ["22", "21"])
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.nextBeforeID, "21")
        let active = try XCTUnwrap(page.items.first), achieved = try XCTUnwrap(page.items.last)
        XCTAssertEqual(active.requestID, "goals_request_000001")
        XCTAssertEqual(active.metric, .distinctRoutes)
        XCTAssertEqual(active.target, 5)
        XCTAssertEqual(active.startDate, "2026-10-19")
        XCTAssertEqual(active.endDateExclusive, "2026-11-01")
        XCTAssertEqual(active.progress, 2)
        XCTAssertEqual(active.knownPercent, 40)
        XCTAssertEqual(active.state, .active)
        XCTAssertTrue(active.state.isCancellable)
        XCTAssertFalse(active.privateCommemoration)
        XCTAssertEqual(active.asOfMs, 1_792_382_400_000)
        XCTAssertEqual(active.createdAtMs, 1_792_300_000_000)
        XCTAssertEqual(achieved.metric, .explorationDays)
        XCTAssertEqual(achieved.state, .achieved)
        XCTAssertTrue(achieved.privateCommemoration)
        XCTAssertEqual(achieved.knownPercent, 100)
    }

    func testGoalDetailIsGetWithIDAndKeepsMissingProgressUnknown() async throws {
        let withoutProgress = activeGoalJSON.replacingOccurrences(of: "\"progress\":2,", with: "")
        let t = Recorder(envelope(withoutProgress))
        let goal = try await tools(t).goal(id: "22", token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/exploration-goals/detail")
        XCTAssertEqual(RoamPrivateToolsRoute.goalDetail, "api/exploration-goals/detail")
        XCTAssertEqual(query(request), ["id": "22"])
        XCTAssertEqual(goal.id, "22")
        XCTAssertNil(goal.progress)
        XCTAssertNil(goal.knownPercent)
        XCTAssertEqual(goal.percent, 0)
    }

    func testGoalReceiptIsGetWithRequestIDAndMustEchoTheDraft() async throws {
        let t = Recorder(envelope(activeGoalJSON))
        let draft = RoamGoalDraft(requestID: "goals_request_000001", metric: .distinctRoutes, target: 5, startDate: "2026-10-19", endDateExclusive: "2026-11-01")
        let goal = try await tools(t).goalReceipt(requestID: "goals_request_000001", draft: draft, token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/exploration-goals/receipt")
        XCTAssertEqual(RoamPrivateToolsRoute.goalReceipt, "api/exploration-goals/receipt")
        XCTAssertEqual(query(request), ["requestId": "goals_request_000001"])
        XCTAssertEqual(goal.requestID, "goals_request_000001")
        XCTAssertEqual(goal.state, .active)
    }

    func testGoalCreateIsPostJSONWithOrderedRequestMetricTargetDates() async throws {
        let t = Recorder(envelope(activeGoalJSON))
        let draft = RoamGoalDraft(requestID: "goals_request_000001", metric: .distinctRoutes, target: 5, startDate: "2026-10-19", endDateExclusive: "2026-11-01")
        let goal = try await tools(t).createGoal(draft, now: fixedNow, token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/exploration-goals/create")
        XCTAssertEqual(RoamPrivateToolsRoute.goalCreate, "api/exploration-goals/create")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(bodyText(request), #"{"requestId":"goals_request_000001","metric":"DISTINCT_ROUTES","target":5,"startDate":"2026-10-19","endDateExclusive":"2026-11-01"}"#)
        XCTAssertEqual(goal.id, "22")
        XCTAssertEqual(goal.progress, 2)
    }

    func testGoalCancelIsPostFormWithIDAndRequiresCancelledEcho() async throws {
        let cancelled = activeGoalJSON.replacingOccurrences(of: "\"state\":\"ACTIVE\"", with: "\"state\":\"CANCELLED\"")
        let t = Recorder(envelope(cancelled))
        let goal = try await tools(t).cancelGoal(id: "22", token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/exploration-goals/cancel")
        XCTAssertEqual(RoamPrivateToolsRoute.goalCancel, "api/exploration-goals/cancel")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        XCTAssertEqual(bodyText(request), "id=22")
        XCTAssertEqual(goal.state, .cancelled)
        XCTAssertFalse(goal.state.isCancellable)
    }

    // MARK: 那年今日 api/exploration-anniversary

    func testAnniversaryIsGetWithLimitMonthDayAndDecodesMemories() async throws {
        let t = Recorder(envelope(#"{"month":10,"day":19,"referenceYear":2026,"timeZone":"Asia/Shanghai","asOfMs":1792382400000,"items":[{"id":501,"topicId":12,"title":"West Lake Night Walk","completedAt":"2024-10-19 21:30:05.120","year":2024,"yearsAgo":2}],"hasMore":false,"nextCursor":null,"leapDayRule":"EXACT_MONTH_DAY_ONLY","coverage":"RECORDED_OWN_COMPLETED_SESSIONS_WITH_CURRENT_VISIBLE_ROUTE","metadataMode":"CURRENT_ROUTE_METADATA"}"#))
        let now = fixedNow
        let service = RoamPassportToolsService(configuration: try APIConfiguration(baseURL: baseURL), transport: t, now: { now })
        let page = try await service.anniversary(RoamAnniversaryQuery(month: 10, day: 19, limit: 20), token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/exploration-anniversary")
        XCTAssertEqual(RoamPassportToolsService.paths.first, "api/exploration-anniversary")
        XCTAssertEqual(query(request), ["limit": "20", "month": "10", "day": "19"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(page.month, 10)
        XCTAssertEqual(page.day, 19)
        XCTAssertEqual(page.referenceYear, 2026)
        XCTAssertEqual(page.asOfMs, 1_792_382_400_000)
        XCTAssertFalse(page.hasMore)
        XCTAssertNil(page.nextCursor)
        let memory = try XCTUnwrap(page.items.first)
        XCTAssertEqual(memory.id, "501")
        XCTAssertEqual(memory.topicID, "12")
        XCTAssertEqual(memory.title, "West Lake Night Walk")
        XCTAssertEqual(memory.year, 2024)
        XCTAssertEqual(memory.yearsAgo, 2)
        XCTAssertEqual(memory.completedMinuteText, "2024-10-19 21:30")
    }
}
