import CheinRoute
import Foundation

// ui-1 · st-data-copy (WIP). Live data for 我的资料副本 (`my-data-copy`). The app registers `MyDataCopyData`
// (App/CheinDataL15SettingsLive.swift, `MyDataCopyLive`). Without a provider (previews, CheinHost, tests) the page
// shows its sample only in DEBUG; in Release it shows the plain "not available" line.

/// What the page needs before it shows anything.
public enum MyDataCopyGate: Sendable, Equatable {
    case signedOut
    /// Switch off, route not admitted, or no proof this phone can give: no entry, no error.
    case unavailable
    case failed
    case ready(MyDataCopyStatus?, offered: [AccountProofMethod])
}

/// Result of 获取验证码 (SMS) for the 确认是你 sheet.
public enum MyDataCopyCodeResult: Sendable, Equatable {
    /// `tail` = the last four digits of the bound number, when known.
    case sent(tail: String?)
    /// The server refused the send (HTTP 200 with a body `code`): too many codes now, or the daily limit.
    case limited(daily: Bool)
    case signedOut
    case failed(MyDataCopyFailure?)
}

public enum MyDataCopyRequestResult: Sendable, Equatable {
    case ready(MyDataCopyStatus)
    case failed(MyDataCopyFailure?)
}

public enum MyDataCopyDownloadResult: Sendable, Equatable {
    /// A protected temporary file, ready for the share sheet. `complete` false = the file is cut off.
    case file(URL, complete: Bool, status: MyDataCopyStatus?)
    case failed(MyDataCopyFailure?)
}

@MainActor public protocol MyDataCopyData: AnyObject {
    /// Switch, sign-in, latest request and the proof methods this phone can give.
    func dataCopyGate() async -> MyDataCopyGate
    /// Sends the SMS code to the bound number (the same send as 账号注销).
    func dataCopySendCode() async -> MyDataCopyCodeResult
    /// The WeChat app sign-in the login page uses; returns its one-time `wxcode`, nil when cancelled or not possible.
    func dataCopyWeChatCode() async -> String?
    /// `POST /api/login/apple/nonce` → a one-time `rawNonce`; the page sets `request.nonce = sha256hex(rawNonce)`.
    func dataCopyAppleNonce() async -> String?
    /// `requestId` is kept by the page and sent again after a lost answer.
    func dataCopyRequest(requestID: String, proof: AccountProof) async -> MyDataCopyRequestResult
    /// Streams the file to the protected temporary folder and checks it before handing it over.
    func dataCopyDownload(requestNo: String) async -> MyDataCopyDownloadResult
    /// The share sheet closed: the file is deleted.
    func dataCopyShareClosed(_ url: URL)
}

@MainActor enum MyDataCopySource {
    static var data: MyDataCopyData? { CheinData.resolve(MyDataCopyData.self) }
}
