import Foundation
import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// K2 (wave-1224): synthetic JSON recorded from the chengyin backend's MockMvc contract tests
/// (`AppAuthWireContractTest`, `AppActivityListWireContractTest`, chengyin PR #449). Each body is the
/// exact envelope shape the backend emits (`AjaxResult` map + `LoginResponseVO` / `userInfoView` /
/// `TableDataInfo` + `PublicActivityListVO`), with synthetic ids, names and tokens only.
private final class K2RecordedTransport: HTTPTransport {
    var responses: [String]
    var requests: [URLRequest] = []
    init(_ responses: [String]) { self.responses = responses }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        guard !responses.isEmpty else { throw URLError(.badServerResponse) }
        return (Data(responses.removeFirst().utf8), 200)
    }
}

@MainActor
final class K2BackendWireContractTests: XCTestCase {
    private func service(_ transport: K2RecordedTransport) throws -> AuthChannelService {
        try AuthChannelService(configuration: APIConfiguration(baseURL: URL(string: "https://api.example.com")!), transport: transport)
    }

    // POST /api/login/phone — AjaxResult{msg,code,token,data:LoginResponseVO}
    private let phoneLogin = #"{"msg":"操作成功","code":200,"token":"synthetic.jwt.token","data":{"id":42,"userType":1,"avatar":"","nickname":"合成用户","role":"club"}}"#
    // POST /api/userInfo — appUser is the whitelisted session view plus the K2 `role` field.
    private let userInfo = #"{"msg":"操作成功","code":200,"appUser":{"createBy":null,"createTime":null,"updateBy":null,"updateTime":null,"remark":null,"userId":42,"userName":null,"nickName":"合成用户","email":null,"mobile":null,"sex":null,"avatar":null,"status":null,"delFlag":null,"loginIp":null,"loginDate":null,"userType":1,"role":"merchant"}}"#
    // Same response from a backend without the K2 role field (pre-#449 deployments).
    private let userInfoWithoutRole = #"{"msg":"操作成功","code":200,"appUser":{"userId":42,"nickName":"合成用户","avatar":null,"userType":1}}"#

    func testRecordedPhoneLoginAndUserInfoDecode() async throws {
        let transport = K2RecordedTransport([phoneLogin, userInfo])
        let service = try service(transport)
        let login = try await service.loginWithPhone(phone: "13800000000", code: "123456")
        XCTAssertEqual(login.token, "synthetic.jwt.token")
        XCTAssertEqual(login.account.id, 42)
        XCTAssertEqual(login.account.role, "club")
        XCTAssertEqual(login.account.userType, 1)
        let current = try await service.currentAccount(token: login.token)
        XCTAssertEqual(current.id, 42)
        XCTAssertEqual(current.nickname, "合成用户")
        XCTAssertEqual(current.avatar, "", "null avatar decodes as empty, not a failure")
        XCTAssertEqual(current.role, "merchant")
    }

    func testUserInfoWithoutRoleStillFailsClosedUnlessFallbackIsAllowed() async throws {
        do { _ = try await service(K2RecordedTransport([userInfoWithoutRole])).currentAccount(token: "synthetic.jwt.token"); XCTFail("Must fail") }
        catch { XCTAssertEqual(error as? APIError, .malformedResponse) }
        let fallback = try AuthChannelService(configuration: APIConfiguration(baseURL: URL(string: "https://api.example.com")!),
                                              transport: K2RecordedTransport([userInfoWithoutRole]), allowLoginRoleFallback: true)
        let account = try await fallback.currentAccount(token: "synthetic.jwt.token", loginFallbackRole: "player")
        XCTAssertEqual(account.role, "player")
    }

    func testRecordedSMSErrorCodesMapToUserFacingStates() async throws {
        let mapped: [(String, AuthChannelError)] = [
            ("SMS_RATE_LIMITED", .rateLimited), ("SMS_DAILY_LIMIT", .smsDailyLimit),
            ("SMS_INTL_NOT_CONFIGURED", .smsRegionUnavailable), ("SMS_INVALID_PHONE", .invalidPhone)
        ]
        for (code, expected) in mapped {
            let body = #"{"msg":"合成失败文案","code":500,"errorCode":""# + code + #""}"#
            do { try await service(K2RecordedTransport([body])).sendSMSCode(phone: "13800000000"); XCTFail("Must fail \(code)") }
            catch { XCTAssertEqual(error as? AuthChannelError, expected, code) }
        }
        // Operator-side failures stay on the generic structured path.
        for code in ["SMS_NOT_CONFIGURED", "SMS_SEND_FAILED"] {
            let body = #"{"msg":"合成失败文案","code":500,"errorCode":""# + code + #""}"#
            do { try await service(K2RecordedTransport([body])).sendSMSCode(phone: "13800000000"); XCTFail("Must fail \(code)") }
            catch { XCTAssertEqual(error as? APIError, .businessCode(500), code) }
        }
        let success = #"{"msg":"验证码已发送","code":200}"#
        try await service(K2RecordedTransport([success])).sendSMSCode(phone: "13800000000")
    }

    func testRecordedRejectedCodeMapsToCodeRejected() async throws {
        let body = #"{"msg":"验证码错误或已过期","code":500}"#
        do { _ = try await service(K2RecordedTransport([body])).loginWithPhone(phone: "13800000000", code: "000000"); XCTFail("Must fail") }
        catch { XCTAssertEqual(error as? AuthChannelError, .codeRejected) }
    }

    // POST /api/activity/list — AjaxResult{data:TableDataInfo{total,rows:[PublicActivityListVO],code,msg}}
    func testRecordedActivityListDecodesIncludingNullableName() throws {
        let body = #"""
        {"msg":"操作成功","code":200,"data":{"total":2,"code":200,"msg":"查询成功","rows":[
          {"id":7,"memberId":3,"topicId":3,"productType":2,"name":"合成活动","description":null,"imgUrl":null,"imgArr":null,
           "categoryIds":"1","addressName":null,"longitude":"121.4","latitude":"31.2","address":null,"distance":"850",
           "startDate":"2027-01-01 08:00:00","endDate":null,"isLiked":1,"isFollowTheUser":0,"minAmout":9.5,
           "viewCount":0,"rating":0.0,"ratingTotal":0,"sysCategoryList":[{"categoryName":"城市漫步"}]},
          {"id":8,"memberId":3,"topicId":null,"productType":null,"name":null,"startDate":null,"endDate":null,
           "isLiked":null,"minAmout":null,"sysCategoryList":null}
        ]}}
        """#
        let page = try JSONDecoder().decode(ActivityListResponse.self, from: Data(body.utf8))
        XCTAssertEqual(page.total, 2)
        XCTAssertEqual(page.rows.map(\.id), [7, 8])
        let first = page.rows[0]
        XCTAssertEqual(first.minimumAmount, Decimal(string: "9.5"))
        XCTAssertEqual(first.startDate, "2027-01-01 08:00:00")
        XCTAssertEqual(first.latitude, 31.2)
        XCTAssertEqual(first.distanceMeters, 850)
        XCTAssertEqual(first.likeState, .liked)
        XCTAssertEqual(first.linkedTopicID, 3)
        XCTAssertEqual(first.categoryNames, ["城市漫步"])
        let unnamed = page.rows[1]
        XCTAssertEqual(unnamed.name, "", "cms_activity.name is nullable; one unnamed row must not fail the list")
        XCTAssertNil(unnamed.minimumAmount)
        XCTAssertNil(unnamed.linkedTopicID)
    }

    func testRecordedActivityListBusinessFailuresStayTyped() {
        XCTAssertThrowsError(try JSONDecoder().decode(ActivityListResponse.self, from: Data(#"{"msg":"请先登录","code":401}"#.utf8))) {
            XCTAssertEqual($0 as? APIError, .unauthorized)
        }
        XCTAssertThrowsError(try JSONDecoder().decode(ActivityListResponse.self, from: Data(#"{"msg":"x","code":500}"#.utf8))) {
            XCTAssertEqual($0 as? APIError, .businessCode(500))
        }
    }
}
