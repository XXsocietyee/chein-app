import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/user/*` (receipt `docs/release/receipts/k60-contracts-d-r3.md`).
@MainActor final class K60UserContractTests: XCTestCase {
    private final class UserRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let userBase = URL(string: "https://user.test/")!

    private func userContext() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: userBase, role: "player",
              session: try .init(accountID: 2, epoch: 1, namespace: "k60-user", token: "test-token", role: "player"))
    }

    private func userQuery(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var values: [String: String] = [:]
        for item in parts.queryItems ?? [] { values[item.name] = item.value ?? "" }
        return values
    }

    // MARK: ProfileFollowListService

    func testFollowListIsGetWithKindCursorLimitAndDecodesRows() async throws {
        let c = try userContext(), t = UserRecorder()
        let endpoint = try OperationEndpointApproval(baseURL: c.baseURL, namespace: c.session.namespace,
                                                     accountID: c.session.accountID, paths: ProfileFollowListApproval.paths)
        let approval = try ProfileFollowListApproval(endpoint: endpoint, expiresAt: Date().addingTimeInterval(600))
        let service = try ProfileFollowListService(context: c, approval: approval, transport: t,
                                                   current: { c }, currentApproval: { approval })
        t.reply = Data(#"{"code":200,"msg":"ok","data":{"owner_id":2,"kind":"following","rows":[{"id":9,"nickname":"阿青","avatar":"https://cdn.user.test/a/9.png","isFollow":true},{"id":14,"nickname":"River Walker","avatar":null,"isFollow":true}],"has_more":false,"next_cursor":null}}"#.utf8)
        let page = try await service.page(kind: .following, cursor: 0)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/user/follow-list")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(userQuery(request), ["kind": "following", "cursor": "0", "limit": "50"])
        XCTAssertEqual(page.ownerID, 2)
        XCTAssertEqual(page.kind, .following)
        XCTAssertFalse(page.hasMore)
        XCTAssertNil(page.nextCursor)
        XCTAssertEqual(page.rows.count, 2)
        XCTAssertEqual(page.rows[0].id, 9)
        XCTAssertEqual(page.rows[0].nickname, "阿青")
        XCTAssertEqual(page.rows[0].avatar, "https://cdn.user.test/a/9.png")
        XCTAssertTrue(page.rows[0].isFollow)
        XCTAssertEqual(page.rows[1].nickname, "River Walker")
        XCTAssertNil(page.rows[1].avatar)
    }

    // MARK: ParticipantService (AddressApi)

    func testAddressSetDefaultIsMultipartPostWithIDAndIsDefault() async throws {
        let t = UserRecorder()
        t.reply = Data(#"{"code":200,"msg":"ok"}"#.utf8)
        let service = ParticipantService(configuration: try APIConfiguration(baseURL: userBase), transport: t)
        try await service.perform(.setDefault(id: 7), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/address/setDefault")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        let body = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        XCTAssertEqual(body.components(separatedBy: "Content-Disposition:").count - 1, 2)
        XCTAssertTrue(body.contains("name=\"id\"\r\n\r\n7\r\n"))
        XCTAssertTrue(body.contains("name=\"isDefault\"\r\n\r\n1\r\n"))
        let fields = try ParticipantMutation.setDefault(id: 7).fields()
        XCTAssertEqual(fields, ["id": "7", "isDefault": "1"])
    }
}
