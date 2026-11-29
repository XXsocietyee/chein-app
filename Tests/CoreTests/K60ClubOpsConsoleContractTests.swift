import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 16): the club operations
/// console routes of MP `pages/club/customers`, `pages/club/customer-detail`, `pages/club/event-ops`,
/// `pages/club/notify` and `pages/club/topic-detail` (topic settings, topic customers, stats, node answer, end topic),
/// plus the compensation hour report. Drives the real `ClubGovernanceService` (`read`, which preflights
/// `api/club/access/me` as the app does, and `dispatch` through an offline recording transport).
/// Cancel-occurrence, end-topic and hour-report are money-adjacent writes: request shape only, no grant or switch changes.
@MainActor final class K60ClubOpsConsoleContractTests: XCTestCase {
    private final class OpsRecorder: ClubGovernanceOfflineTransport {
        var requests: [URLRequest] = []
        var replies: [String: String] = [:]
        var fallback = #"{"code":200,"msg":"ok","data":null}"#
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let path = request.url?.path ?? ""
            return (Data((replies[path] ?? fallback).utf8), 200)
        }
    }
    private let opsBase = URL(string: "https://clubops.example.test/")!
    private let opsToken = "k60-club-ops-console-test-token"
    private let opsAccess = #"{"code":200,"msg":"ok","data":{"active":true,"club":{"id":81,"name":"Riverside Runners"},"roleCodes":["CLUB_OWNER"],"permissions":["club:content:manage","club:member:manage","club:notify:send","club:activity:manage","club:event:operate","club:event:checkin","club:member:list:read"],"canManageRoles":true,"eventAccesses":[]}}"#

    private func envelope(_ data: String) -> String { "{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}" }
    private func readService(_ t: OpsRecorder) throws -> ClubGovernanceService {
        ClubGovernanceService(configuration: try APIConfiguration(baseURL: opsBase), transport: t)
    }
    private func writeService(_ t: OpsRecorder) throws -> ClubGovernanceService {
        ClubGovernanceService(offlineConfiguration: try APIConfiguration(baseURL: opsBase), offlineTransport: t, risks: [.administrative, .financial])
    }
    private func opsSession() throws -> ClubGovernanceSession {
        try ClubGovernanceSession(accountID: 701, epoch: 1, token: opsToken)
    }
    private func jsonFields(_ request: URLRequest) throws -> [String: ClubGovernanceValue] {
        let body = try XCTUnwrap(request.httpBody)
        return try JSONDecoder().decode([String: ClubGovernanceValue].self, from: body)
    }
    private func assertJSONPost(_ request: URLRequest, path: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(request.httpMethod, "POST", file: file, line: line)
        XCTAssertEqual(request.url?.path, path, file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json", file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), opsToken, file: file, line: line)
    }
    /// Reads go through the access/me preflight first; returns the snapshot and the operation request.
    private func read(_ operation: ClubGovernanceRead, scope: ClubGovernanceScope, options: [String: ClubGovernanceValue] = [:], data: String) async throws -> (ClubGovernanceSnapshot, URLRequest) {
        let t = OpsRecorder()
        t.replies["/api/club/access/me"] = opsAccess
        t.replies["/" + operation.path] = envelope(data)
        let snapshot = try await readService(t).read(operation, scope: scope, options: options, session: try opsSession(), check: {})
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/club/access/me", "/" + operation.path])
        let request = try XCTUnwrap(t.requests.last)
        assertJSONPost(request, path: "/" + operation.path)
        return (snapshot, request)
    }
    private func dispatch(_ operation: ClubGovernanceMutation, scope: ClubGovernanceScope, values: [String: ClubGovernanceValue], data: String = "null") async throws -> (URLRequest, ClubGovernanceValue) {
        let t = OpsRecorder()
        t.fallback = envelope(data)
        let command = try ClubGovernanceCommand(operation: operation, scope: scope, values: values)
        let value = try await writeService(t).dispatch(command, session: try opsSession(), check: {})
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        assertJSONPost(request, path: "/" + operation.path)
        return (request, value)
    }

    // MARK: CRM (MP pages/club/customers, pages/club/customer-detail)

    func testCRMCustomerCountIsPostJSONWithClubIDAndDecodesTotal() async throws {
        let (snapshot, request) = try await read(.customerCount, scope: .init(clubID: 81), data: #"{"total":37}"#)
        XCTAssertEqual(ClubGovernanceRead.customerCount.path, "api/club/crm/customers/count")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81)])
        XCTAssertEqual(snapshot.value["total"], .integer(37))
    }

    func testCRMCustomerListIsPostJSONWithFilterKeywordAndPagingAndKeepsEveryRowFieldTheMPShows() async throws {
        let data = #"{"total":37,"monthNew":4,"canEdit":true,"items":[{"memberId":704,"displayName":"Lin","avatar":"https://cdn.example.test/a/704.png","verifiedCount":3,"pendingCount":1,"lastTopicName":"Bund night walk","lastVisitDate":"2026-11-22","phoneText":"138****0704","phone":"13800000704","remark":"Brings friends"},{"memberId":705,"displayName":"Zhou","verifiedCount":0,"pendingCount":2,"lastTopicName":"Old town hunt","lastVisitDate":"2026-11-27","phoneText":"139****0705","remark":""}]}"#
        let (snapshot, request) = try await read(.customers, scope: .init(clubID: 81), options: ["filter": .string("repeat"), "keyword": .string("Lin")], data: data)
        XCTAssertEqual(ClubGovernanceRead.customers.path, "api/club/crm/customers/list")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "filter": .string("repeat"), "keyword": .string("Lin"), "pageNum": .integer(1), "pageSize": .integer(50)])
        XCTAssertEqual(ClubOpsCustomerListPresentation.pageSize, 50)
        XCTAssertEqual(snapshot.value["total"], .integer(37))
        XCTAssertEqual(snapshot.value["monthNew"], .integer(4))
        let items = try XCTUnwrap(snapshot.value["items"].array)
        XCTAssertEqual(items.compactMap { $0["memberId"].int }, [704, 705])
        XCTAssertEqual(items[0]["displayName"], .string("Lin"))
        XCTAssertEqual(items[0]["avatar"], .string("https://cdn.example.test/a/704.png"))
        XCTAssertEqual(items[0]["lastTopicName"], .string("Bund night walk"))
        XCTAssertEqual(items[0]["lastVisitDate"], .string("2026-11-22"))
        XCTAssertEqual(items[0]["verifiedCount"], .integer(3))
        XCTAssertEqual(items[0]["phoneText"], .string("138****0704"))
        XCTAssertEqual(items[0]["phone"], .null)
        XCTAssertEqual(items[0]["remark"], .string("Brings friends"))
        XCTAssertThrowsError(try ClubGovernanceRead.customers.fields(scope: .init(clubID: 81), options: ["filter": .string("vip")]))
    }

    func testCRMCustomerDetailIsPostJSONWithClubAndMemberIDsAndDecodesSummaryRecordsTagsAndRemark() async throws {
        let data = #"{"summary":{"memberId":704,"displayName":"Lin","avatar":"https://cdn.example.test/a/704.png","arrivedCount":3,"pendingCount":1,"refundedCount":0,"paidAmount":"128.00","phoneText":"138****0704","phone":"13800000704"},"records":[{"key":"r121","topicId":91,"title":"Bund night walk","dayText":"22","monthText":"Nov","tone":"done","statusCode":"VERIFIED","statusLabel":"Checked in"},{"key":"r122","topicId":92,"title":"Old town hunt","dayText":"06","monthText":"Dec","tone":"pending","statusCode":"PENDING","statusLabel":"Pending"}],"tags":["Regular","Photographer"],"remark":"Brings friends","canEdit":true}"#
        let (snapshot, request) = try await read(.customer, scope: .init(clubID: 81, memberID: 704), data: data)
        XCTAssertEqual(ClubGovernanceRead.customer.path, "api/club/crm/customers/detail")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "memberId": .integer(704)])
        XCTAssertEqual(snapshot.value["summary"]["arrivedCount"], .integer(3))
        XCTAssertEqual(snapshot.value["summary"]["paidAmount"], .string("128.00"))
        XCTAssertEqual(snapshot.value["summary"]["phoneText"], .string("138****0704"))
        XCTAssertEqual(snapshot.value["summary"]["phone"], .null)
        let records = try XCTUnwrap(snapshot.value["records"].array)
        XCTAssertEqual(records.compactMap { $0["topicId"].int }, [91, 92])
        XCTAssertEqual(records[0]["title"], .string("Bund night walk"))
        XCTAssertEqual(records[0]["dayText"], .string("22"))
        XCTAssertEqual(records[0]["monthText"], .string("Nov"))
        XCTAssertEqual(records[0]["tone"], .string("done"))
        XCTAssertEqual(records[0]["statusLabel"], .string("Checked in"))
        XCTAssertEqual(snapshot.value["tags"], .array([.string("Regular"), .string("Photographer")]))
        XCTAssertEqual(snapshot.value["remark"], .string("Brings friends"))
        XCTAssertEqual(snapshot.value["canEdit"], .bool(true))
    }

    func testCRMCheckinDetailIsPostJSONWithClubAndRegistrationIDsAndDecodesRailAndStatus() async throws {
        let data = #"{"registrationId":121,"displayName":"Lin","topicName":"Bund night walk","sessionText":"Sat 22 Nov 19:30","statusCode":"VERIFIED","statusText":"Checked in","railStep":3,"phoneText":"138****0704","paidAmountText":"128.00","canRefund":false}"#
        let (snapshot, request) = try await read(.checkin, scope: .init(clubID: 81, registrationID: 121), data: data)
        XCTAssertEqual(ClubGovernanceRead.checkin.path, "api/club/crm/checkin/detail")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "registrationId": .integer(121)])
        XCTAssertEqual(snapshot.value["railStep"], .integer(3))
        XCTAssertEqual(snapshot.value["statusCode"], .string("VERIFIED"))
        XCTAssertEqual(snapshot.value["statusText"], .string("Checked in"))
        XCTAssertEqual(snapshot.value["sessionText"], .string("Sat 22 Nov 19:30"))
        XCTAssertEqual(snapshot.value["paidAmountText"], .string("128.00"))
        XCTAssertEqual(snapshot.value["canRefund"], .bool(false))
    }

    func testCRMTagRemarkIsPostJSONWithClubMemberTagsRemarkAndRequestID() async throws {
        let (request, _) = try await dispatch(.saveCustomer, scope: .init(clubID: 81, memberID: 704), values: ["tags": .array([.string("Regular"), .string("Photographer")]), "remark": .string("Brings friends"), "requestId": .string("k60-crm-tag-1")])
        XCTAssertEqual(ClubGovernanceMutation.saveCustomer.path, "api/club/crm/customers/tag-remark")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "memberId": .integer(704), "tags": .array([.string("Regular"), .string("Photographer")]), "remark": .string("Brings friends"), "requestId": .string("k60-crm-tag-1")])
        XCTAssertThrowsError(try ClubGovernanceCommand(operation: .saveCustomer, scope: .init(clubID: 81, memberID: 704), values: ["tags": .array([.string("A"), .string("A")]), "remark": .string(""), "requestId": .string("k60-crm-tag-2")]))
    }

    // MARK: Event ops (MP pages/club/event-ops)

    func testEventOpsTopicsIsPostJSONWithClubIDAndDecodesTopicRows() async throws {
        let (snapshot, request) = try await read(.eventTopics, scope: .init(clubID: 81), data: #"[{"id":91,"name":"Bund night walk","signupCount":12,"status":1},{"id":92,"name":"Old town hunt","signupCount":0,"status":1}]"#)
        XCTAssertEqual(ClubGovernanceRead.eventTopics.path, "api/club/event-ops/topics")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81)])
        let rows = try XCTUnwrap(snapshot.value.array)
        XCTAssertEqual(rows.compactMap { $0["id"].int }, [91, 92])
        XCTAssertEqual(rows[0]["name"], .string("Bund night walk"))
        XCTAssertEqual(rows[0]["signupCount"], .integer(12))
    }

    func testEventOpsSeriesListIsPostJSONWithClubIDAndDecodesSeriesRows() async throws {
        let data = #"[{"id":111,"clubId":81,"topicId":91,"topicName":"Bund night walk","defaultLeadMemberId":704,"leadName":"Lin","version":3,"recurrenceType":"WEEKLY","defaultCapacity":12,"waitlistEnabled":true,"offerMinutes":60,"futureDates":["2026-12-06","2026-12-13"]}]"#
        let (snapshot, request) = try await read(.series, scope: .init(clubID: 81), data: data)
        XCTAssertEqual(ClubGovernanceRead.series.path, "api/club/event-ops/series/list")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81)])
        let rows = try XCTUnwrap(snapshot.value.array)
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows[0]["recurrenceType"], .string("WEEKLY"))
        XCTAssertEqual(rows[0]["topicName"], .string("Bund night walk"))
        XCTAssertEqual(rows[0]["leadName"], .string("Lin"))
        XCTAssertEqual(rows[0]["defaultCapacity"], .integer(12))
        XCTAssertEqual(rows[0]["futureDates"], .array([.string("2026-12-06"), .string("2026-12-13")]))
    }

    func testEventOpsSeriesDetailIsPostJSONWithClubAndSeriesIDsAndDecodesVersionAndSchedule() async throws {
        let data = #"{"id":111,"clubId":81,"topicId":91,"defaultLeadMemberId":704,"version":3,"recurrenceType":"WEEKLY","startDate":"2026-12-06","startTime":"19:30","occurrenceCount":4,"defaultCapacity":12,"waitlistEnabled":true,"offerMinutes":60,"futureDates":["2026-12-06","2026-12-13","2026-12-20","2026-12-27"]}"#
        let (snapshot, request) = try await read(.seriesDetail, scope: .init(clubID: 81, seriesID: 111), data: data)
        XCTAssertEqual(ClubGovernanceRead.seriesDetail.path, "api/club/event-ops/series/detail")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "seriesId": .integer(111)])
        XCTAssertEqual(snapshot.value["version"], .integer(3))
        XCTAssertEqual(snapshot.value["startTime"], .string("19:30"))
        XCTAssertEqual(snapshot.value["occurrenceCount"], .integer(4))
        XCTAssertEqual(snapshot.value["offerMinutes"], .integer(60))
        XCTAssertEqual(snapshot.value["futureDates"].array?.count, 4)
    }

    func testEventOpsSeriesOccurrencesIsPostJSONWithClubAndSeriesIDsAndKeepsUnknownCountsAsNull() async throws {
        let data = #"[{"occurrenceId":112,"activityId":101,"occurrenceAt":"2026-12-06 19:30:00","status":"ACTIVE","signupCount":9,"refundedCount":1,"editable":true},{"occurrenceId":113,"activityId":null,"occurrenceAt":"2026-12-13 19:30:00","status":"PLANNED","signupCount":null,"refundedCount":null,"editable":false,"lockReason":"Count pending"}]"#
        let (snapshot, request) = try await read(.occurrences, scope: .init(clubID: 81, seriesID: 111), data: data)
        XCTAssertEqual(ClubGovernanceRead.occurrences.path, "api/club/event-ops/series/occurrences")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "seriesId": .integer(111)])
        let rows = try XCTUnwrap(snapshot.value.array)
        XCTAssertEqual(rows.compactMap { $0["occurrenceId"].int }, [112, 113])
        XCTAssertEqual(rows[0]["occurrenceAt"], .string("2026-12-06 19:30:00"))
        XCTAssertEqual(rows[0]["signupCount"], .integer(9))
        XCTAssertEqual(rows[0]["refundedCount"], .integer(1))
        XCTAssertEqual(rows[1]["signupCount"], .null)
        XCTAssertEqual(rows[1]["lockReason"], .string("Count pending"))
        XCTAssertEqual(rows[1]["editable"], .bool(false))
    }

    func testEventOpsOccurrenceStatusIsPostJSONWithClubAndActivityIDsAndDecodesCancellationFacts() async throws {
        let data = #"{"activityId":101,"occurrenceStatus":"CANCELLED","activityCancelled":true,"publishStatus":0,"cancelReason":"Typhoon warning","refundStatus":"ACCEPTED_WITH_MANUAL_REVIEW"}"#
        let (snapshot, request) = try await read(.occurrenceStatus, scope: .init(clubID: 81, activityID: 101), data: data)
        XCTAssertEqual(ClubGovernanceRead.occurrenceStatus.path, "api/club/event-ops/occurrence/status")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "activityId": .integer(101)])
        XCTAssertEqual(snapshot.value["occurrenceStatus"], .string("CANCELLED"))
        XCTAssertEqual(snapshot.value["activityCancelled"], .bool(true))
        XCTAssertEqual(snapshot.value["publishStatus"], .integer(0))
        XCTAssertEqual(snapshot.value["cancelReason"], .string("Typhoon warning"))
        XCTAssertEqual(snapshot.value["refundStatus"], .string("ACCEPTED_WITH_MANUAL_REVIEW"))
    }

    func testEventOpsRosterIsPostJSONWithClubAndActivityIDsAndKeepsTheFourBucketsAndCorrectionVersions() async throws {
        let data = #"{"phoneIncluded":true,"registered":[{"memberId":704,"nickname":"Lin","phone":"13800000704","phoneText":"138****0704","correctionVersion":2,"state":"REGISTERED"}],"waitlist":[{"memberId":707,"nickname":"Qian","correctionVersion":0,"state":"WAITLIST","position":1}],"arrived":[{"memberId":705,"nickname":"Zhou","correctionVersion":1,"state":"ARRIVED","arrivedAt":"2026-12-06 19:24:00"}],"noShow":[{"memberId":706,"nickname":"Wu","state":"NO_SHOW"}]}"#
        let (snapshot, request) = try await read(.roster, scope: .init(clubID: 81, activityID: 101), data: data)
        XCTAssertEqual(ClubGovernanceRead.roster.path, "api/club/event-ops/roster")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "activityId": .integer(101)])
        XCTAssertEqual(snapshot.value["phoneIncluded"], .bool(true))
        let registered = try XCTUnwrap(snapshot.value["registered"].array)
        XCTAssertEqual(registered[0]["nickname"], .string("Lin"))
        XCTAssertEqual(registered[0]["correctionVersion"], .integer(2))
        XCTAssertEqual(registered[0]["phone"], .string("13800000704"))
        XCTAssertEqual(registered[0]["phoneText"], .null)
        XCTAssertEqual(snapshot.value["waitlist"].array?.first?["position"], .integer(1))
        XCTAssertEqual(snapshot.value["arrived"].array?.first?["arrivedAt"], .string("2026-12-06 19:24:00"))
        XCTAssertEqual(snapshot.value["noShow"].array?.first?["correctionVersion"], .null)
    }

    func testEventOpsSeriesCreateIsPostJSONWithClubTopicScheduleAndRequestID() async throws {
        let values: [String: ClubGovernanceValue] = ["recurrenceType": .string("WEEKLY"), "startDate": .string("2026-12-06"), "startTime": .string("19:30"), "occurrenceCount": .integer(4), "customDates": .null, "capacity": .integer(12), "defaultLeadMemberId": .integer(704), "waitlistEnabled": .bool(true), "offerMinutes": .integer(60), "requestId": .string("k60-series-create-1")]
        let (request, value) = try await dispatch(.createSeries, scope: .init(clubID: 81, topicID: 91), values: values, data: #"{"id":111,"version":0}"#)
        XCTAssertEqual(ClubGovernanceMutation.createSeries.path, "api/club/event-ops/series/create")
        var expected = values
        expected["clubId"] = .integer(81); expected["topicId"] = .integer(91)
        XCTAssertEqual(try jsonFields(request), expected)
        XCTAssertEqual(value["id"], .integer(111))
    }

    func testEventOpsSeriesUpdateFutureIsPostJSONWithSeriesIDAndExpectedVersionInsteadOfRequestID() async throws {
        let values: [String: ClubGovernanceValue] = ["recurrenceType": .string("CUSTOM_DATES"), "startDate": .string("2026-12-06"), "startTime": .string("20:00"), "occurrenceCount": .integer(2), "customDates": .array([.string("2026-12-06"), .string("2026-12-20")]), "capacity": .null, "defaultLeadMemberId": .integer(704), "waitlistEnabled": .bool(false), "offerMinutes": .integer(30), "expectedVersion": .integer(3)]
        let (request, value) = try await dispatch(.updateSeries, scope: .init(clubID: 81, topicID: 91, seriesID: 111), values: values, data: #"{"id":111,"version":4}"#)
        XCTAssertEqual(ClubGovernanceMutation.updateSeries.path, "api/club/event-ops/series/update-future")
        let fields = try jsonFields(request)
        var expected = values
        expected["clubId"] = .integer(81); expected["topicId"] = .integer(91); expected["seriesId"] = .integer(111)
        XCTAssertEqual(fields, expected)
        XCTAssertNil(fields["requestId"])
        XCTAssertEqual(value["version"], .integer(4))
    }

    func testEventOpsCancelIsPostJSONWithClubActivityReasonAndRequestIDOnly() async throws {
        let (request, value) = try await dispatch(.cancelOccurrence, scope: .init(clubID: 81, activityID: 101), values: ["reason": .string("Typhoon warning"), "requestId": .string("k60-cancel-1")], data: #"{"activityId":101,"refundStatus":"ACCEPTED_WITH_MANUAL_REVIEW"}"#)
        XCTAssertEqual(ClubGovernanceMutation.cancelOccurrence.path, "api/club/event-ops/cancel")
        XCTAssertEqual(ClubGovernanceMutation.cancelOccurrence.risk, .financial)
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "activityId": .integer(101), "reason": .string("Typhoon warning"), "requestId": .string("k60-cancel-1")])
        XCTAssertEqual(value["refundStatus"], .string("ACCEPTED_WITH_MANUAL_REVIEW"))
        XCTAssertThrowsError(try ClubGovernanceCommand(operation: .cancelOccurrence, scope: .init(clubID: 81, activityID: 101), values: ["reason": .string("x"), "requestId": .string("k60-cancel-2")]))
    }

    func testEventOpsAttendanceCorrectIsPostJSONWithMemberArrivedExpectedVersionReasonAndRequestID() async throws {
        let (request, value) = try await dispatch(.correctAttendance, scope: .init(clubID: 81, activityID: 101, memberID: 704), values: ["arrived": .bool(true), "expectedVersion": .integer(2), "reason": .string("Scanned late at the gate"), "requestId": .string("k60-attendance-1")], data: #"{"id":211,"memberId":704,"arrived":true}"#)
        XCTAssertEqual(ClubGovernanceMutation.correctAttendance.path, "api/club/event-ops/attendance/correct")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "activityId": .integer(101), "memberId": .integer(704), "arrived": .bool(true), "expectedVersion": .integer(2), "reason": .string("Scanned late at the gate"), "requestId": .string("k60-attendance-1")])
        XCTAssertEqual(value["id"], .integer(211))
    }

    // MARK: Event notifications (MP pages/club/notify)

    func testEventNotificationAudienceCountsIsPostJSONWithClubAndNullableActivityAndKeepsUnknownCounts() async throws {
        let (snapshot, request) = try await read(.audienceCounts, scope: .init(clubID: 81), data: #"{"counts":{"ALL_MEMBERS":42,"ADMINS":3,"REGISTERED":null,"WAITLIST":null,"NO_SHOW":null,"INACTIVE":11}}"#)
        XCTAssertEqual(ClubGovernanceRead.audienceCounts.path, "api/club/event-notification/audience-counts")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "activityId": .null])
        XCTAssertEqual(snapshot.value["counts"]["ALL_MEMBERS"], .integer(42))
        XCTAssertEqual(snapshot.value["counts"]["INACTIVE"], .integer(11))
        XCTAssertEqual(snapshot.value["counts"]["REGISTERED"], .null)
    }

    func testEventNotificationPreviewIsPostJSONWithAudienceTitleContentInAppChannelAndNullRequestID() async throws {
        let options: [String: ClubGovernanceValue] = ["audienceType": .string("ALL_MEMBERS"), "title": .string("Route change"), "content": .string("We start at the north gate this Saturday.")]
        let (snapshot, request) = try await read(.notificationPreview, scope: .init(clubID: 81), options: options, data: #"{"recipientCount":42,"phoneIncluded":false,"inApp":"AVAILABLE","wechatSubscription":"UNAVAILABLE"}"#)
        XCTAssertEqual(ClubGovernanceRead.notificationPreview.path, "api/club/event-notification/preview")
        var expected = options
        expected["clubId"] = .integer(81); expected["activityId"] = .null; expected["channel"] = .string("IN_APP"); expected["requestId"] = .null
        XCTAssertEqual(try jsonFields(request), expected)
        XCTAssertEqual(snapshot.value["recipientCount"], .integer(42))
        XCTAssertEqual(snapshot.value["inApp"], .string("AVAILABLE"))
        XCTAssertEqual(snapshot.value["wechatSubscription"], .string("UNAVAILABLE"))
    }

    func testEventNotificationStatusIsPostJSONWithCampaignIDAndDecodesDeliveryCounts() async throws {
        let (snapshot, request) = try await read(.notificationStatus, scope: .init(clubID: 81, campaignID: 131), data: #"{"id":131,"status":"PARTIAL","totalCount":42,"successCount":39,"failedCount":2}"#)
        XCTAssertEqual(ClubGovernanceRead.notificationStatus.path, "api/club/event-notification/status")
        XCTAssertEqual(try jsonFields(request), ["campaignId": .integer(131)])
        XCTAssertEqual(snapshot.value["totalCount"], .integer(42))
        XCTAssertEqual(snapshot.value["successCount"], .integer(39))
        XCTAssertEqual(snapshot.value["failedCount"], .integer(2))
        XCTAssertEqual(snapshot.value["status"], .string("PARTIAL"))
    }

    func testEventNotificationSendIsPostJSONWithAudienceTitleContentRequestIDActivityAndInAppChannel() async throws {
        let (request, value) = try await dispatch(.sendNotification, scope: .init(clubID: 81, activityID: 101), values: ["audienceType": .string("REGISTERED"), "title": .string("Route change"), "content": .string("We start at the north gate."), "requestId": .string("k60-notify-1")], data: #"{"id":131,"totalCount":9,"successCount":0,"failedCount":0}"#)
        XCTAssertEqual(ClubGovernanceMutation.sendNotification.path, "api/club/event-notification/send")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "activityId": .integer(101), "channel": .string("IN_APP"), "audienceType": .string("REGISTERED"), "title": .string("Route change"), "content": .string("We start at the north gate."), "requestId": .string("k60-notify-1")])
        XCTAssertEqual(value["id"], .integer(131))
        XCTAssertEqual(value["totalCount"], .integer(9))
        XCTAssertThrowsError(try ClubGovernanceCommand(operation: .sendNotification, scope: .init(clubID: 81), values: ["audienceType": .string("WAITLIST"), "title": .string("t"), "content": .string("c"), "requestId": .string("k60-notify-2")]))
    }

    func testEventNotificationRetryIsPostJSONWithCampaignIDOnlyAndChecksTheSameCampaign() async throws {
        let (request, value) = try await dispatch(.retryNotification, scope: .init(clubID: 81, campaignID: 131), values: [:], data: #"{"id":131,"totalCount":42,"successCount":41,"failedCount":0}"#)
        XCTAssertEqual(ClubGovernanceMutation.retryNotification.path, "api/club/event-notification/retry")
        XCTAssertEqual(try jsonFields(request), ["campaignId": .integer(131)])
        XCTAssertEqual(value["successCount"], .integer(41))
    }

    // MARK: Topic console (MP pages/club/topic-detail)

    func testClubTopicsIsPostJSONWithIDOnlyAndDecodesTopicRows() async throws {
        let (snapshot, request) = try await read(.topics, scope: .init(clubID: 81), data: #"[{"id":91,"name":"Bund night walk","cover":"https://cdn.example.test/t/91.jpg","status":1,"signupCount":12},{"id":92,"name":"Old town hunt","status":0,"signupCount":0}]"#)
        XCTAssertEqual(ClubGovernanceRead.topics.path, "api/club/topics")
        XCTAssertEqual(try jsonFields(request), ["id": .integer(81)])
        let rows = try XCTUnwrap(snapshot.value.array)
        XCTAssertEqual(rows.compactMap { $0["id"].int }, [91, 92])
        XCTAssertEqual(rows[0]["cover"], .string("https://cdn.example.test/t/91.jpg"))
        XCTAssertEqual(rows[1]["status"], .integer(0))
    }

    func testTopicSettingDetailIsPostJSONWithClubAndTopicIDsAndDecodesTogglesChaptersAndEpoch() async throws {
        let data = #"{"topicName":"Bund night walk","coopOpen":true,"pinned":false,"memberOnly":true,"canManage":true,"cancellationEpoch":"3","chapters":[{"chapterId":151,"name":"Chapter 1: The tide gate","recruiting":true,"merchantCount":2,"finishTime":""}]}"#
        let (snapshot, request) = try await read(.topicSettings, scope: .init(clubID: 81, topicID: 91), data: data)
        XCTAssertEqual(ClubGovernanceRead.topicSettings.path, "api/club/topic-setting/detail")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "topicId": .integer(91)])
        XCTAssertEqual(snapshot.value["topicName"], .string("Bund night walk"))
        XCTAssertEqual(snapshot.value["coopOpen"], .bool(true))
        XCTAssertEqual(snapshot.value["memberOnly"], .bool(true))
        XCTAssertEqual(snapshot.value["canManage"], .bool(true))
        XCTAssertEqual(snapshot.value["cancellationEpoch"], .string("3"))
        let chapters = try XCTUnwrap(snapshot.value["chapters"].array)
        XCTAssertEqual(chapters[0]["chapterId"], .integer(151))
        XCTAssertEqual(chapters[0]["recruiting"], .bool(true))
        XCTAssertEqual(chapters[0]["merchantCount"], .integer(2))
    }

    func testTopicSettingSaveIsPostJSONWithClubTopicAndTheThreeToggles() async throws {
        let reply = #"{"topicName":"Bund night walk","coopOpen":false,"pinned":true,"memberOnly":false,"canManage":true,"chapters":[]}"#
        let (request, value) = try await dispatch(.saveTopicSettings, scope: .init(clubID: 81, topicID: 91), values: ["coopOpen": .bool(false), "pinned": .bool(true), "memberOnly": .bool(false)], data: reply)
        XCTAssertEqual(ClubGovernanceMutation.saveTopicSettings.path, "api/club/topic-setting/save")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "topicId": .integer(91), "coopOpen": .bool(false), "pinned": .bool(true), "memberOnly": .bool(false)])
        XCTAssertEqual(value["pinned"], .bool(true))
    }

    func testTopicSettingEndIsPostJSONWithClubTopicAndDecimalStringCancellationEpoch() async throws {
        let reply = #"{"cancellationEpoch":"3","cancellationState":"PENDING","sessionTotal":4,"cancelledSessions":3,"refundedOrders":7,"manualOrders":1,"closedPendingOrders":0,"failedSessions":["Sat 27 Dec 19:30"]}"#
        let (request, value) = try await dispatch(.endTopic, scope: .init(clubID: 81, topicID: 91), values: ["cancellationEpoch": .string("3")], data: reply)
        XCTAssertEqual(ClubGovernanceMutation.endTopic.path, "api/club/topic-setting/end")
        XCTAssertEqual(ClubGovernanceMutation.endTopic.risk, .financial)
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "topicId": .integer(91), "cancellationEpoch": .string("3")])
        XCTAssertEqual(value["refundedOrders"], .integer(7))
        XCTAssertEqual(value["manualOrders"], .integer(1))
        XCTAssertEqual(value["failedSessions"], .array([.string("Sat 27 Dec 19:30")]))
        XCTAssertThrowsError(try ClubGovernanceCommand(operation: .endTopic, scope: .init(clubID: 81, topicID: 91), values: ["cancellationEpoch": .integer(3)]))
    }

    func testCRMTopicCustomersIsPostJSONWithClubTopicAndFilterAndDecodesSessionRows() async throws {
        let data = #"{"soldCount":12,"pendingCount":4,"verifiedCount":8,"sessions":[{"timeText":"Sat 6 Dec 19:30","rows":[{"key":"r121","displayName":"Lin","phoneText":"138****0704","statusCode":"pending","statusText":"Pending"}]}]}"#
        let (snapshot, request) = try await read(.topicCustomers, scope: .init(clubID: 81, topicID: 91), options: ClubTopicCustomerFilter.pending.options, data: data)
        XCTAssertEqual(ClubGovernanceRead.topicCustomers.path, "api/club/crm/topic-customers")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "topicId": .integer(91), "filter": .string("pending")])
        XCTAssertEqual(snapshot.value["soldCount"], .integer(12))
        XCTAssertEqual(snapshot.value["verifiedCount"], .integer(8))
        let sessions = try XCTUnwrap(snapshot.value["sessions"].array)
        XCTAssertEqual(sessions[0]["timeText"], .string("Sat 6 Dec 19:30"))
        XCTAssertEqual(sessions[0]["rows"].array?.first?["displayName"], .string("Lin"))
        XCTAssertEqual(sessions[0]["rows"].array?.first?["statusCode"], .string("pending"))
    }

    func testCRMTopicManageStatsIsPostJSONWithClubTopicAndNullableActivityAndDecodesCounters() async throws {
        let data = #"{"canDirect":true,"canManageSessions":true,"canViewVerify":true,"nodeCount":6,"sessionHeadcount":12,"pendingVerifyCount":3,"verifiedByMeCount":5}"#
        let (snapshot, request) = try await read(.topicStats, scope: .init(clubID: 81, topicID: 91), data: data)
        XCTAssertEqual(ClubGovernanceRead.topicStats.path, "api/club/crm/topic-manage-stats")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "topicId": .integer(91), "activityId": .null])
        XCTAssertEqual(snapshot.value["nodeCount"], .integer(6))
        XCTAssertEqual(snapshot.value["sessionHeadcount"], .integer(12))
        XCTAssertEqual(snapshot.value["pendingVerifyCount"], .integer(3))
        XCTAssertEqual(snapshot.value["verifiedByMeCount"], .integer(5))
        XCTAssertEqual(snapshot.value["canViewVerify"], .bool(true))
    }

    func testTopicNodeAnswerIsPostJSONWithClubTopicAndNodeIDsAndKeepsTheHostAnswer() async throws {
        let data = #"{"nodeId":141,"question":"Which year is carved on the tide gate?","answerReveal":"1921","hints":["Look at the left pillar","Four digits"],"feedbackText":"Right, the gate opened in 1921."}"#
        let (snapshot, request) = try await read(.nodeAnswer, scope: .init(clubID: 81, topicID: 91, nodeID: 141), data: data)
        XCTAssertEqual(ClubGovernanceRead.nodeAnswer.path, "api/club/topic-node-answer")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "topicId": .integer(91), "nodeId": .integer(141)])
        XCTAssertEqual(snapshot.value["question"], .string("Which year is carved on the tide gate?"))
        XCTAssertEqual(snapshot.value["answerReveal"], .string("1921"))
        XCTAssertEqual(snapshot.value["hints"], .array([.string("Look at the left pillar"), .string("Four digits")]))
        XCTAssertEqual(snapshot.value["feedbackText"], .string("Right, the gate opened in 1921."))
    }

    // MARK: Compensation (owner-only hour report)

    func testCompensationHoursReportIsPostJSONWithClubTopicHourKindAndActualHours() async throws {
        let (request, _) = try await dispatch(.reportHours, scope: .init(clubID: 81, topicID: 91), values: ["hourKind": .string("ONSITE"), "actualHours": .decimal(2.5)])
        XCTAssertEqual(ClubGovernanceMutation.reportHours.path, "api/club-compensation/hours/report")
        XCTAssertEqual(ClubGovernanceMutation.reportHours.risk, .financial)
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "topicId": .integer(91), "hourKind": .string("ONSITE"), "actualHours": .decimal(2.5)])
        XCTAssertThrowsError(try ClubGovernanceCommand(operation: .reportHours, scope: .init(clubID: 81, topicID: 91), values: ["hourKind": .string("TRAVEL"), "actualHours": .decimal(1)]))
    }
}
