import Foundation
import Testing
@testable import L15Account

// ui-1 · st-data-copy (WIP). NOT RUN: written without a Swift toolchain.

// MARK: 确认是你

@Test func memberWithPhoneMustUseSMS() {
    let device = AccountProofDevice(hasPhoneNumber: true, canUseWeChatApp: true, canUseApple: true)
    #expect(AccountProofPlan.offered(listed: ["APPLE", "SMS", "WECHAT_APP"], single: nil, device: device) == [.sms])
    #expect(AccountProofPlan.offered(listed: nil, single: "SMS", device: device) == [.sms])
    // The server does not take SMS: nothing to offer, the entry hides.
    #expect(AccountProofPlan.offered(listed: ["APPLE"], single: nil, device: device).isEmpty)
}

@Test func memberWithoutPhoneGetsWhatThisPhoneCanDoInServerOrder() {
    let both = AccountProofDevice(hasPhoneNumber: false, canUseWeChatApp: true, canUseApple: true)
    #expect(AccountProofPlan.offered(listed: ["APPLE", "WECHAT", "WECHAT_APP", "SMS"], single: nil, device: both) == [.apple, .wechatApp])
    let appleOnly = AccountProofDevice(hasPhoneNumber: false, canUseWeChatApp: false, canUseApple: true)
    #expect(AccountProofPlan.offered(listed: ["WECHAT_APP", "APPLE"], single: nil, device: appleOnly) == [.apple])
    // The list wins over the single value; unknown and duplicate entries are dropped.
    #expect(AccountProofPlan.offered(listed: ["NFC", "APPLE", "APPLE"], single: "WECHAT_APP", device: both) == [.apple])
    // Mini-program code and UNAVAILABLE are never offered.
    #expect(AccountProofPlan.offered(listed: nil, single: "WECHAT", device: both).isEmpty)
    #expect(AccountProofPlan.offered(listed: nil, single: "UNAVAILABLE", device: both).isEmpty)
    #expect(AccountProofPlan.offered(listed: nil, single: nil, device: both).isEmpty)
}

@Test func proofFieldSetsAreExact() {
    #expect(AccountProofFields.isAllowed(["requestId", "smscode"]))
    #expect(AccountProofFields.isAllowed(["requestId", "wxcode"]))
    #expect(AccountProofFields.isAllowed(["requestId", "identityToken", "rawNonce"]))
    #expect(AccountProofFields.isAllowed(["requestId", "identityToken", "rawNonce", "authorizationCode"]))
    // Mixed or partial sets are refused.
    #expect(!AccountProofFields.isAllowed(["requestId", "smscode", "wxcode"]))
    #expect(!AccountProofFields.isAllowed(["requestId", "smscode", "identityToken", "rawNonce"]))
    #expect(!AccountProofFields.isAllowed(["requestId", "identityToken"]))
    #expect(!AccountProofFields.isAllowed(["smscode"]))
    #expect(!AccountProofFields.isAllowed(["requestId", "smscode", "method"]))
    #expect(AccountProof.sms(code: "123456").fields == ["smscode": "123456"])
    #expect(AccountProof.apple(identityToken: "t", rawNonce: "n", authorizationCode: nil).fields.keys.sorted() == ["identityToken", "rawNonce"])
    #expect(AccountProof.apple(identityToken: "t", rawNonce: "n", authorizationCode: "c").fields.count == 3)
}

@Test func requestIDRule() {
    #expect(MyDataCopyRequestID.isValid("abcd_EF-9"))
    #expect(!MyDataCopyRequestID.isValid("short"))
    #expect(!MyDataCopyRequestID.isValid(String(repeating: "a", count: 65)))
    #expect(!MyDataCopyRequestID.isValid("has space1"))
    #expect(!MyDataCopyRequestID.isValid("中文中文中文中文"))
    let made = MyDataCopyRequestID.make()
    #expect(MyDataCopyRequestID.isValid(made))
    #expect(made != MyDataCopyRequestID.make())
}

// MARK: transport allowlist

private func json(_ object: [String: Any]) -> Data {
    try! JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
}

@Test func routeAcceptsOnlyTheContractBodies() {
    let id = "dc-0123456789abcdef"
    #expect(MyDataCopyRoute.acceptsBody(path: MyDataCopyRoute.statusPath, body: nil))
    #expect(!MyDataCopyRoute.acceptsBody(path: MyDataCopyRoute.statusPath, body: json(["x": "1"])))
    #expect(MyDataCopyRoute.acceptsBody(path: MyDataCopyRoute.requestPath, body: json(["requestId": id, "smscode": "123456"])))
    #expect(MyDataCopyRoute.acceptsBody(path: MyDataCopyRoute.requestPath, body: json(["requestId": id, "wxcode": "wx"])))
    #expect(MyDataCopyRoute.acceptsBody(path: MyDataCopyRoute.requestPath, body: json(["requestId": id, "identityToken": "t", "rawNonce": "n"])))
    #expect(!MyDataCopyRoute.acceptsBody(path: MyDataCopyRoute.requestPath, body: json(["requestId": id, "smscode": "123456", "wxcode": "wx"])))
    #expect(!MyDataCopyRoute.acceptsBody(path: MyDataCopyRoute.requestPath, body: json(["requestId": "bad id", "smscode": "123456"])))
    #expect(!MyDataCopyRoute.acceptsBody(path: MyDataCopyRoute.requestPath, body: json(["requestId": id, "smscode": "12ab56"])))
    #expect(!MyDataCopyRoute.acceptsBody(path: MyDataCopyRoute.requestPath, body: json(["requestId": id, "smscode": 123456])))
    #expect(MyDataCopyRoute.acceptsBody(path: MyDataCopyRoute.downloadPath, body: json(["requestNo": "DC20261222001"])))
    #expect(!MyDataCopyRoute.acceptsBody(path: MyDataCopyRoute.downloadPath, body: json(["requestNo": "DC1", "extra": "1"])))
    #expect(!MyDataCopyRoute.acceptsBody(path: "api/privacy/data-copy/other", body: nil))
    let body = try! MyDataCopyRoute.requestBody(requestID: id, proof: .sms(code: "123456"))
    #expect(MyDataCopyRoute.acceptsBody(path: MyDataCopyRoute.requestPath, body: body))
}

// MARK: status and errors

@Test func statusDecodes() throws {
    let ready = json(["code": 200, "data": ["requestNo": "DC1", "state": "READY", "requestedAt": "2026-12-22T06:20:00Z",
                                             "expiresAt": "2026-12-29T06:20:00Z", "maxDownloads": 3, "downloadCount": 1, "downloadsLeft": 2]])
    let status = try #require(try MyDataCopyStatus.decode(ready))
    #expect(status.state == .ready)
    #expect(status.downloadsLeft == 2)
    #expect(status.requestedAt != nil)
    #expect(status.canDownload)
    #expect(try MyDataCopyStatus.decode(json(["code": 200, "data": NSNull()])) == nil)
    // Missing values stay nil, never 0.
    let bare = try #require(try MyDataCopyStatus.decode(json(["code": 200, "data": ["requestNo": "DC1", "state": "USED_UP"]])))
    #expect(bare.downloadsLeft == nil && bare.maxDownloads == nil && bare.requestedAt == nil)
    #expect(!bare.canDownload)
    #expect(throws: MyDataCopyFailure(errorCode: "DATA_COPY_REQUEST_LIMIT")) {
        try MyDataCopyStatus.decode(json(["code": 429, "errorCode": "DATA_COPY_REQUEST_LIMIT"]))
    }
}

@Test func bodyCode401IsSignedOutNotAFailedLoad() {
    #expect(throws: MyDataCopyFailure(errorCode: "DATA_COPY_LOGIN_REQUIRED")) {
        try MyDataCopyStatus.decode(json(["code": 401, "msg": "login"]))
    }
    #expect(MyDataCopyFile.check(json(["code": 401])) == .failure(MyDataCopyFailure(errorCode: "DATA_COPY_LOGIN_REQUIRED")))
}

@Test func everyErrorHasOneLineAndARemedy() {
    for code in MyDataCopyErrorCode.allCases {
        #expect(!MyDataCopyCopy.line(code).zh.isEmpty && !MyDataCopyCopy.line(code).en.isEmpty)
    }
    #expect(MyDataCopyErrorCode.tooLarge.remedy == .contactSupport)
    #expect(MyDataCopyErrorCode.loginRequired.remedy == .signIn)
    #expect(MyDataCopyErrorCode.requestLimit.remedy == .none)
    #expect(MyDataCopyErrorCode.expired.remedy == .requestAgain)
    #expect(MyDataCopyErrorCode.otherSession.remedy == .requestAgain)
    #expect(MyDataCopyFile.check(json(["code": 403, "errorCode": "DATA_COPY_OTHER_SESSION"])) == .failure(MyDataCopyFailure(errorCode: "DATA_COPY_OTHER_SESSION")))
}

@Test func entryNeedsSwitchSignInAndAProof() {
    #expect(MyDataCopyEntry.isVisible(featureOn: true, signedIn: true, offered: [.sms]))
    #expect(!MyDataCopyEntry.isVisible(featureOn: false, signedIn: true, offered: [.sms]))
    #expect(!MyDataCopyEntry.isVisible(featureOn: true, signedIn: false, offered: [.sms]))
    #expect(!MyDataCopyEntry.isVisible(featureOn: true, signedIn: true, offered: []))
}

@Test func phoneHintKeepsOnlyTheLastFour() {
    #expect(MyDataCopyPhoneHint.tail("13800000000") == "0000")
    #expect(MyDataCopyPhoneHint.tail("12") == nil)
}

// MARK: the file

@Test func fileCheckTellsFileFromFailure() {
    #expect(MyDataCopyFile.check(json(["format": "chein-data-copy/1", "complete": true])) == .file(complete: true))
    #expect(MyDataCopyFile.check(json(["format": "chein-data-copy/1", "complete": false])) == .file(complete: false))
    // No flag: not proven whole.
    #expect(MyDataCopyFile.check(json(["format": "chein-data-copy/1"])) == .file(complete: false))
    #expect(MyDataCopyFile.check(json(["code": 410, "errorCode": "DATA_COPY_EXPIRED"])) == .failure(MyDataCopyFailure(errorCode: "DATA_COPY_EXPIRED")))
    #expect(MyDataCopyFile.check(Data("not json".utf8)) == .malformed)
    #expect(MyDataCopyFile.check(json(["hello": "x"])) == .malformed)
}

private func scratch() -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("mdc-test-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

@Test func fileIsDeletedWhenTheShareSheetCloses() throws {
    let base = scratch()
    defer { try? FileManager.default.removeItem(at: base) }
    let url = try MyDataCopyFileStore.write(json(["format": "x", "complete": true]), requestNo: "DC1", base: base)
    #expect(FileManager.default.fileExists(atPath: url.path))
    #expect(url.deletingLastPathComponent().lastPathComponent == MyDataCopyFileStore.folderName)
    #expect((try? url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup) == true)
    MyDataCopyFileStore.remove(url)
    #expect(!FileManager.default.fileExists(atPath: url.path))
    #expect(MyDataCopyFileStore.isEmpty(base: base))
}

@Test func signOutAndLaunchPurgeEveryCopy() throws {
    let base = scratch()
    defer { try? FileManager.default.removeItem(at: base) }
    let first = try MyDataCopyFileStore.write(json(["format": "x"]), requestNo: "DC1", base: base)
    // A second download replaces the first: only one file at a time.
    let second = try MyDataCopyFileStore.write(json(["format": "x"]), requestNo: "DC2", base: base)
    #expect(!FileManager.default.fileExists(atPath: first.path))
    #expect(FileManager.default.fileExists(atPath: second.path))
    MyDataCopyFileStore.purgeAll(base: base)
    #expect(!FileManager.default.fileExists(atPath: second.path))
    #expect(MyDataCopyFileStore.isEmpty(base: base))
    // Purging an empty place is fine.
    MyDataCopyFileStore.purgeAll(base: base)
}

@Test func fileNameNeverCarriesOddCharacters() throws {
    let base = scratch()
    defer { try? FileManager.default.removeItem(at: base) }
    let url = try MyDataCopyFileStore.write(Data("{}".utf8), requestNo: "../../etc/DC 1", base: base)
    #expect(url.deletingLastPathComponent().lastPathComponent == MyDataCopyFileStore.folderName)
    #expect(url.lastPathComponent == "chein-data-copy-etcDC1.json")
}

#if canImport(CryptoKit)
@Test func appleNonceIsSHA256Hex() {
    #expect(AccountProofNonce.sha256Hex("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
}
#endif
