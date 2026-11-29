import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// K60-B slice 18: the versioned report flow (`GET api/v1/community/capabilities` → `POST api/v1/community/reports`)
/// driven through the real `SquareReportService` + `SquareReportCoordinator`. MP `pages/square/detail` 选择举报原因 sheet
/// lists `reporting.reasons[].label`; `subpackageMember/report-mine` shows the receipt stage.
@MainActor private final class K60CommunityReportWire: SquareReportOfflineTransport {
    var requests: [URLRequest] = []
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let path = request.url?.path ?? ""
        if path == "/native/api/v1/community/capabilities" {
            let json = #"{"code":200,"data":{"posting":{"enabled":true},"reporting":{"policyVersion":"REPORT_POLICY_2026_11","targetTypes":["CONTENT","COMMENT"],"reasonCodes":["DANGEROUS","SPAM","HARASSMENT","OTHER"],"anonymityPolicy":"SUBJECT_HIDDEN","emergencyGuidanceCode":"CONTACT_LOCAL_EMERGENCY_SERVICES","reasons":[{"code":"DANGEROUS","label":"现实人身危险或违法行为","priority":"URGENT","firstResponseMinutes":15,"emergency":true},{"code":"SPAM","label":"垃圾广告或站外导流","priority":"STANDARD","firstResponseMinutes":1440,"emergency":false},{"code":"HARASSMENT","label":"人身攻击或骚扰","priority":"STANDARD","firstResponseMinutes":1440,"emergency":false},{"code":"OTHER","label":"其他","priority":"STANDARD","firstResponseMinutes":1440,"emergency":false}]}}}"#
            return (Data(json.utf8), 200)
        }
        if path == "/native/api/v1/community/reports", request.httpMethod == "POST" {
            guard let body = request.httpBody,
                  case .object(var fields) = try JSONDecoder().decode(SquareGovernanceJSON.self, from: body) else { throw SquareReportFailure.invalid }
            fields["id"] = .integer(5521); fields["stage"] = .string("SUBMITTED"); fields["publicStage"] = .string("RECEIVED")
            fields["version"] = .integer(0); fields["decisionSummary"] = .null
            return (try JSONEncoder().encode(SquareGovernanceJSON.object(["code": .integer(200), "data": .object(fields)])), 200)
        }
        throw SquareReportFailure.invalid
    }
}

@MainActor private final class K60CommunityReportAccess: SquareReportAccess {
    var identity: SquareGovernanceIdentity? = .init(accountID: 81, epoch: 1, namespace: "k60-community-report")
    var token: String? = "synthetic-report-token"
    let post: SquarePost
    let comment: SquareComment?
    init(post: SquarePost, comment: SquareComment?) { self.post = post; self.comment = comment }
    func freshSubject(_ target: SocialActionTarget) async throws -> SocialActionSnapshot {
        SocialActionSnapshot(target: target, post: post, comment: target.commentID == nil ? nil : comment)
    }
}

@MainActor final class K60CommunityReportContractTests: XCTestCase {
    private func k60ReportPost() throws -> SquarePost {
        let json = #"{"post":{"id":705,"authorId":82,"version":6,"lifecycle":"PUBLISHED","body":"周末西湖夜徒步，报名链接见评论","authorNickname":"湖边漫步者","audience":"PUBLIC","commentPolicy":"EVERYONE","likeCount":12,"commentCount":3},"viewerCanComment":true,"media":[],"references":[]}"#
        return try JSONDecoder().decode(SquarePost.self, from: Data(json.utf8)).qualified(as: .communityV1)
    }

    private func k60ReportComment() throws -> SquareComment {
        let json = #"{"id":905,"post_id":705,"author_id":83,"version":2,"body":"加我私聊领优惠","lifecycle":"PUBLISHED","author_approval_state":"VISIBLE","author_nickname":"路人甲"}"#
        return try JSONDecoder().decode(SquareComment.self, from: Data(json.utf8)).qualified(as: .communityV1)
    }

    private func k60ReportService(_ wire: K60CommunityReportWire) throws -> SquareReportService {
        SquareReportService(offlineConfiguration: try APIConfiguration(baseURL: URL(string: "https://friend.test/native")!), transport: wire)
    }

    func testCapabilitiesIsGetWithoutQueryAndDecodesReportingPolicyAndReasonLabels() async throws {
        let wire = K60CommunityReportWire()
        let policy = try await k60ReportService(wire).policy(token: "synthetic-report-token", check: {})
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/v1/community/capabilities")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-report-token")
        XCTAssertEqual(policy.version, "REPORT_POLICY_2026_11")
        XCTAssertEqual(policy.targetTypes, ["CONTENT", "COMMENT"])
        XCTAssertEqual(policy.anonymityPolicy, "SUBJECT_HIDDEN")
        XCTAssertEqual(policy.emergencyGuidanceCode, "CONTACT_LOCAL_EMERGENCY_SERVICES")
        XCTAssertEqual(policy.reasons.map(\.id), ["DANGEROUS", "SPAM", "HARASSMENT", "OTHER"])
        XCTAssertEqual(policy.reasons.map(\.label), ["现实人身危险或违法行为", "垃圾广告或站外导流", "人身攻击或骚扰", "其他"])
        XCTAssertEqual(policy.reasons.first?.emergency, true)
        XCTAssertEqual(policy.reasons.first?.priority, "URGENT")
        XCTAssertEqual(policy.reasons.first?.firstResponseMinutes, 15)
    }

    func testReportIsPostJSONWithTargetReasonPolicyDescriptionEmptyEvidenceAndRequestID() async throws {
        let wire = K60CommunityReportWire()
        let post = try k60ReportPost()
        let comment = try k60ReportComment()
        let access = K60CommunityReportAccess(post: post, comment: comment)
        let coordinator = SquareReportCoordinator(service: try k60ReportService(wire), journal: .ephemeral(), caseStore: .ephemeral())
        let target = try SquareReportTarget(post: access.post, comment: access.comment)
        let snapshot = try await coordinator.load(target: target, access: access)
        let review = try coordinator.prepare(snapshot: snapshot, reasonCode: "SPAM", description: "  评论里引导加私人微信  ", access: access)
        let receipt = try await coordinator.confirm(review, access: access)

        let posts = wire.requests.filter { $0.httpMethod == "POST" }
        XCTAssertEqual(posts.count, 1)
        let request = try XCTUnwrap(posts.first)
        XCTAssertEqual(request.url?.path, "/native/api/v1/community/reports")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-report-token")
        let data = try XCTUnwrap(request.httpBody)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["targetType", "targetId", "reasonCode", "policyVersion", "description", "evidenceAssetIds", "requestId"])
        XCTAssertEqual(body["targetType"] as? String, "COMMENT")
        XCTAssertEqual(body["targetId"] as? Int, 905)
        XCTAssertEqual(body["reasonCode"] as? String, "SPAM")
        XCTAssertEqual(body["policyVersion"] as? String, "REPORT_POLICY_2026_11")
        XCTAssertEqual(body["description"] as? String, "评论里引导加私人微信")
        XCTAssertEqual((body["evidenceAssetIds"] as? [Any])?.count, 0)
        XCTAssertEqual(body["requestId"] as? String, review.requestID)
        XCTAssertTrue(review.requestID.hasPrefix("square-report-"))

        XCTAssertEqual(receipt.id, 5521)
        XCTAssertEqual(receipt.targetType, "COMMENT")
        XCTAssertEqual(receipt.targetID, 905)
        XCTAssertEqual(receipt.reasonCode, "SPAM")
        XCTAssertEqual(receipt.stage, "SUBMITTED")
        XCTAssertEqual(receipt.publicStage, "RECEIVED")
        XCTAssertNil(receipt.decisionSummary)
    }
}
