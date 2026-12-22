import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// st-account-delete: the exact form sets that may leave the phone for `POST /api/user/deregister/apply`,
/// the method the phone offers from the precheck, the Apple nonce and the refusal codes. Synthetic values only.
final class AccountDeleteProofTests: XCTestCase {
    private let jwt = "eyJhbGciOiJSUzI1NiJ9.eyJzdWIiOiJhcHBsZSJ9.c2ln"
    private let nonce = String(repeating: "0123456789abcdef", count: 4)
    private let requestID = "3f1c0e7a-synthetic-request"
    private let base = URL(string: "https://fixture.example")!

    // MARK: Exact sets

    func testSMSSetIsAccepted() {
        XCTAssertTrue(AccountDeleteApplyForm.accepts(["requestId": requestID, "smscode": "123456"]))
        XCTAssertTrue(AccountDeleteApplyForm.accepts(["requestId": requestID, "smscode": "123456", "method": "SMS"]))
    }

    func testWeChatAppSetIsAccepted() {
        XCTAssertTrue(AccountDeleteApplyForm.accepts(["requestId": requestID, "wxcode": "071synthetic"]))
        XCTAssertTrue(AccountDeleteApplyForm.accepts(["requestId": requestID, "wxcode": "071synthetic", "method": "WECHAT_APP"]))
    }

    func testAppleSetWithNonceIsAccepted() {
        XCTAssertTrue(AccountDeleteApplyForm.accepts(["requestId": requestID, "identityToken": jwt, "rawNonce": nonce]))
        XCTAssertTrue(AccountDeleteApplyForm.accepts(["requestId": requestID, "identityToken": jwt, "rawNonce": nonce,
                                                      "authorizationCode": "c0de.synthetic"]))
        XCTAssertTrue(AccountDeleteApplyForm.accepts(["requestId": requestID, "identityToken": jwt, "rawNonce": nonce,
                                                      "authorizationCode": "c0de.synthetic", "method": "APPLE"]))
    }

    func testMixedSetsAreRefused() {
        // Two proofs at once.
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": requestID, "smscode": "123456", "identityToken": jwt, "rawNonce": nonce]))
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": requestID, "smscode": "123456", "wxcode": "071synthetic"]))
        // A method that names another proof.
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": requestID, "smscode": "123456", "method": "APPLE"]))
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": requestID, "wxcode": "071synthetic", "method": "WECHAT"]))
        // The mini-program WECHAT method is not a set the app sends.
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": requestID, "wxcode": "071synthetic", "method": "UNAVAILABLE"]))
    }

    func testIncompleteOrExtraSetsAreRefused() {
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": requestID]))
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["smscode": "123456"]))
        // Apple without the nonce (today's request) never leaves the phone.
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": requestID, "identityToken": jwt]))
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": requestID, "identityToken": jwt, "authorizationCode": "c0de"]))
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": requestID, "rawNonce": nonce, "authorizationCode": "c0de"]))
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": requestID, "smscode": "123456", "phone": "13800000000"]))
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": requestID, "smscode": "123456", "authorizationCode": "c0de"]))
    }

    func testFieldValuesAreChecked() {
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": String(repeating: "a", count: 65), "smscode": "123456"]))
        XCTAssertTrue(AccountDeleteApplyForm.accepts(["requestId": String(repeating: "a", count: 64), "smscode": "123456"]))
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": "  ", "smscode": "123456"]))
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": requestID, "smscode": "12a456"]))
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": requestID, "wxcode": "has space"]))
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": requestID, "identityToken": "not-a-jwt", "rawNonce": nonce]))
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": requestID, "identityToken": jwt, "rawNonce": nonce.uppercased()]))
        XCTAssertFalse(AccountDeleteApplyForm.accepts(["requestId": requestID, "identityToken": jwt, "rawNonce": "abc"]))
    }

    // MARK: Builder matches the sets

    private func fields(_ request: URLRequest) -> [String: String] {
        let text = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        var out: [String: String] = [:]
        for pair in text.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
            out[parts[0]] = parts.count == 2 ? (parts[1].removingPercentEncoding ?? parts[1]) : ""
        }
        return out
    }

    func testAppleRequestCarriesNonceAndPassesTheSet() throws {
        let proof = try XCTUnwrap(DeregistrationAppleProof(identityToken: jwt, authorizationCode: "c0de.synthetic", rawNonce: nonce))
        let request = try AccountPublishMPContract.deregisterApplyRequest(baseURL: base, requestID: requestID, appleProof: proof,
                                                                          method: "APPLE", token: "synthetic-test-token")
        let sent = fields(request)
        XCTAssertEqual(Set(sent.keys), ["requestId", "identityToken", "rawNonce", "authorizationCode", "method"])
        XCTAssertEqual(sent["rawNonce"], nonce)
        XCTAssertTrue(AccountDeleteApplyForm.accepts(sent))
    }

    func testAppleRequestWithoutNonceFailsTheSet() throws {
        let proof = try XCTUnwrap(DeregistrationAppleProof(identityToken: jwt, authorizationCode: nil))
        let request = try AccountPublishMPContract.deregisterApplyRequest(baseURL: base, requestID: requestID, appleProof: proof)
        XCTAssertFalse(AccountDeleteApplyForm.accepts(fields(request)))
    }

    func testSMSAndWeChatRequestsPassTheirSets() throws {
        let sms = try AccountPublishMPContract.deregisterApplyRequest(baseURL: base, requestID: requestID, smsCode: "123456")
        XCTAssertEqual(Set(fields(sms).keys), ["requestId", "smscode"])
        XCTAssertTrue(AccountDeleteApplyForm.accepts(fields(sms)))
        let wx = try AccountPublishMPContract.deregisterApplyRequest(baseURL: base, requestID: requestID, wxCode: "071synthetic", method: "WECHAT_APP")
        XCTAssertTrue(AccountDeleteApplyForm.accepts(fields(wx)))
    }

    func testProofRejectsMalformedNonce() {
        XCTAssertNil(DeregistrationAppleProof(identityToken: jwt, authorizationCode: nil, rawNonce: "short"))
        XCTAssertNotNil(DeregistrationAppleProof(identityToken: jwt, authorizationCode: nil, rawNonce: nonce))
    }

    // MARK: Offered methods

    func testOfferedFollowsServerOrderAndThisPhone() {
        XCTAssertEqual(AccountDeleteProofMethod.offered(availableMethods: ["APPLE", "SMS"], verificationMethod: "SMS"), [.apple, .sms])
        XCTAssertEqual(AccountDeleteProofMethod.offered(availableMethods: ["WECHAT", "WECHAT_APP", "SMS"], verificationMethod: nil), [.sms])
        XCTAssertEqual(AccountDeleteProofMethod.offered(availableMethods: ["WECHAT_APP"], verificationMethod: nil,
                                                        phoneCan: [.sms, .apple, .wechatApp]), [.wechatApp])
        XCTAssertEqual(AccountDeleteProofMethod.offered(availableMethods: ["WECHAT", "UNAVAILABLE"], verificationMethod: nil), [])
        XCTAssertEqual(AccountDeleteProofMethod.offered(availableMethods: "SMS", verificationMethod: nil), [])
    }

    func testOfferedFallsBackToSingleValue() {
        XCTAssertEqual(AccountDeleteProofMethod.offered(availableMethods: nil, verificationMethod: nil), [.sms])
        XCTAssertEqual(AccountDeleteProofMethod.offered(availableMethods: NSNull(), verificationMethod: "APPLE"), [.apple])
        XCTAssertEqual(AccountDeleteProofMethod.offered(availableMethods: nil, verificationMethod: "WECHAT"), [])
        XCTAssertEqual(AccountDeleteProofMethod.offered(availableMethods: nil, verificationMethod: "WECHAT_APP"), [])
    }

    func testPrecheckReadsAvailableMethods() throws {
        let list = try XCTUnwrap(AccountPublishMPContract.deregisterPrecheck(from: Data(
            #"{"code":200,"data":{"status":"ELIGIBLE","blockers":[],"verificationMethod":"SMS","availableMethods":["WECHAT","APPLE","SMS"]}}"#.utf8)))
        XCTAssertEqual(list.verificationMethod, "APPLE")
        XCTAssertTrue(list.sendsMethod)
        let none = try XCTUnwrap(AccountPublishMPContract.deregisterPrecheck(from: Data(
            #"{"code":200,"data":{"status":"ELIGIBLE","blockers":[],"availableMethods":["WECHAT"]}}"#.utf8)))
        XCTAssertEqual(none.verificationMethod, "UNAVAILABLE")
        XCTAssertFalse(none.sendsMethod)
        let single = try XCTUnwrap(AccountPublishMPContract.deregisterPrecheck(from: Data(
            #"{"code":200,"data":{"status":"ELIGIBLE","blockers":[],"verificationMethod":"APPLE"}}"#.utf8)))
        XCTAssertEqual(single.verificationMethod, "APPLE")
        XCTAssertFalse(single.sendsMethod)
        let wechatApp = try XCTUnwrap(AccountPublishMPContract.deregisterPrecheck(from: Data(
            #"{"code":200,"data":{"status":"ELIGIBLE","blockers":[],"verificationMethod":"WECHAT_APP"}}"#.utf8)))
        XCTAssertEqual(wechatApp.verificationMethod, "UNAVAILABLE")
    }

    // MARK: Nonce and refusals

    func testNonceRequestAndAnswer() throws {
        let request = try AccountDeleteAppleNonce.request(baseURL: base)
        XCTAssertEqual(request.url?.path, "/api/login/apple/nonce")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        let ok = Data(#"{"code":200,"data":{"rawNonce":"\#(nonce)"}}"#.utf8)
        XCTAssertEqual(AccountDeleteAppleNonce.rawNonce(from: ok, status: 200), nonce)
        XCTAssertNil(AccountDeleteAppleNonce.rawNonce(from: ok, status: 404))
        XCTAssertNil(AccountDeleteAppleNonce.rawNonce(from: Data(#"{"code":500}"#.utf8), status: 200))
        XCTAssertNil(AccountDeleteAppleNonce.rawNonce(from: Data(#"{"code":200,"data":{"rawNonce":"ABC"}}"#.utf8), status: 200))
    }

    #if canImport(CryptoKit)
    func testNonceHashIsLowercaseHexSHA256() {
        // SHA-256("abc"), a published test vector.
        XCTAssertEqual(AccountDeleteAppleNonce.sha256Hex("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }
    #endif

    func testRefusalCodes() {
        XCTAssertEqual(AccountDeleteRefusal.from(Data(#"{"code":500,"errorCode":"DEREGISTER_APPLE_WRONG_ACCOUNT"}"#.utf8)), .appleWrongAccount)
        XCTAssertEqual(AccountDeleteRefusal.from(Data(#"{"code":500,"errorCode":"DEREGISTER_APPLE_NONCE_EXPIRED"}"#.utf8)), .apple)
        XCTAssertEqual(AccountDeleteRefusal.from(Data(#"{"code":500,"data":{"errorCode":"DEREGISTER_WECHAT_APP_FAILED"}}"#.utf8)), .weChatApp)
        XCTAssertNil(AccountDeleteRefusal.from(Data(#"{"code":500,"errorCode":"SOMETHING_ELSE"}"#.utf8)))
        XCTAssertEqual(AccountDeleteRefusal.appleWrongAccount.messageKey, "compliance.apple.wrongAccount")
        XCTAssertNil(AccountDeleteRefusal.apple.messageKey)
    }
}
