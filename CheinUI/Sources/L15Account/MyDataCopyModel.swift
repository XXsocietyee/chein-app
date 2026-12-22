import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

// ui-1 · st-data-copy (WIP). Pure rules for 我的资料副本 (page `my-data-copy`, design ui1-settings A2 + A3) and the
// 确认是你 proof that 账号注销 shares. No SwiftUI, no network: the live provider (App) and the tests call these.
// Server contract: backend draft #476, not live and not on TEST.

// MARK: - 确认是你 (shared with 账号注销)

/// One way to prove it is the account holder, as `precheck.verificationMethod` / `availableMethods` name it.
public enum AccountProofMethod: String, Sendable, Equatable, CaseIterable {
    case sms = "SMS"
    /// Mini-program code: the app cannot produce one.
    case wechatMiniProgram = "WECHAT"
    case wechatApp = "WECHAT_APP"
    case apple = "APPLE"
    case unavailable = "UNAVAILABLE"
}

/// What this phone can do right now. The live provider fills it; tests pass it in.
public struct AccountProofDevice: Sendable, Equatable {
    public var hasPhoneNumber: Bool
    public var canUseWeChatApp: Bool
    public var canUseApple: Bool

    public init(hasPhoneNumber: Bool, canUseWeChatApp: Bool, canUseApple: Bool) {
        self.hasPhoneNumber = hasPhoneNumber
        self.canUseWeChatApp = canUseWeChatApp
        self.canUseApple = canUseApple
    }
}

public enum AccountProofPlan {
    /// The methods to offer, in the server's order. `listed` is `availableMethods` when the server sends it, else nil;
    /// `single` is the older single `verificationMethod`. A member with a phone number must use the SMS code.
    public static func offered(listed: [String]?, single: String?, device: AccountProofDevice) -> [AccountProofMethod] {
        let raw: [String] = listed ?? single.map { [$0] } ?? []
        var seen = Set<AccountProofMethod>()
        let server = raw.compactMap { AccountProofMethod(rawValue: $0.trimmingCharacters(in: .whitespaces).uppercased()) }
            .filter { seen.insert($0).inserted }
        if device.hasPhoneNumber {
            // The phone rule wins over the list, but only when the server accepts SMS at all.
            return server.contains(.sms) ? [.sms] : []
        }
        return server.filter { method in
            switch method {
            case .sms: return false
            case .wechatApp: return device.canUseWeChatApp
            case .apple: return device.canUseApple
            case .wechatMiniProgram, .unavailable: return false
            }
        }
    }
}

/// The exact form-field sets a proof may carry. The transport allowlist accepts these and nothing else.
public enum AccountProofFields {
    public static let sms: Set<String> = ["requestId", "smscode"]
    public static let wechatApp: Set<String> = ["requestId", "wxcode"]
    public static let apple: Set<String> = ["requestId", "identityToken", "rawNonce"]
    public static let appleWithCode: Set<String> = ["requestId", "identityToken", "rawNonce", "authorizationCode"]
    public static let allowed: [Set<String>] = [sms, wechatApp, apple, appleWithCode]

    public static func isAllowed(_ keys: Set<String>) -> Bool {
        allowed.contains(keys)
    }

    public static func method(for keys: Set<String>) -> AccountProofMethod? {
        switch keys {
        case sms: return .sms
        case wechatApp: return .wechatApp
        case apple, appleWithCode: return .apple
        default: return nil
        }
    }
}

/// The proof the page collected. Secrets live only here, in memory, for one request; never logged.
public enum AccountProof: Sendable, Equatable {
    case sms(code: String)
    case wechatApp(code: String)
    case apple(identityToken: String, rawNonce: String, authorizationCode: String?)

    public var method: AccountProofMethod {
        switch self {
        case .sms: return .sms
        case .wechatApp: return .wechatApp
        case .apple: return .apple
        }
    }

    /// The fields for the request body (without `requestId`).
    public var fields: [String: String] {
        switch self {
        case .sms(let code): return ["smscode": code]
        case .wechatApp(let code): return ["wxcode": code]
        case .apple(let token, let nonce, let code):
            var out = ["identityToken": token, "rawNonce": nonce]
            if let code, !code.isEmpty { out["authorizationCode"] = code }
            return out
        }
    }
}

// MARK: - requestId

public enum MyDataCopyRequestID {
    private static let allowed = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-")

    /// 8–64 of A-Z a-z 0-9 _ -.
    public static func isValid(_ value: String) -> Bool {
        (8...64).contains(value.count) && value.allSatisfy { allowed.contains($0) }
    }

    /// A fresh id for one 申请副本. The same id is sent again after a lost answer (the server answers the same).
    public static func make() -> String {
        "dc-" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
    }
}

// MARK: - status

public enum MyDataCopyState: String, Sendable, Equatable {
    case ready = "READY"
    case expired = "EXPIRED"
    case usedUp = "USED_UP"
}

/// `POST /api/privacy/data-copy/status` → the latest request. Every value is the server's; nil means it was not sent.
public struct MyDataCopyStatus: Sendable, Equatable {
    public let requestNo: String
    public let state: MyDataCopyState
    public let requestedAt: Date?
    public let expiresAt: Date?
    public let maxDownloads: Int?
    public let downloadCount: Int?
    public let downloadsLeft: Int?

    public init(requestNo: String, state: MyDataCopyState, requestedAt: Date?, expiresAt: Date?,
                maxDownloads: Int?, downloadCount: Int?, downloadsLeft: Int?) {
        self.requestNo = requestNo
        self.state = state
        self.requestedAt = requestedAt
        self.expiresAt = expiresAt
        self.maxDownloads = maxDownloads
        self.downloadCount = downloadCount
        self.downloadsLeft = downloadsLeft
    }

    /// 下载 is offered only for a READY copy with downloads left (an unknown count does not block it).
    public var canDownload: Bool {
        state == .ready && (downloadsLeft.map { $0 > 0 } ?? true)
    }

    /// Reads `data` (an object, or null for "no request yet"). Nil `status` = null; throws on a malformed answer.
    public static func decode(_ body: Data) throws -> MyDataCopyStatus? {
        guard let root = try JSONSerialization.jsonObject(with: body) as? [String: Any] else { throw MyDataCopyDecodeError.malformed }
        if let failure = MyDataCopyFailure.from(root) { throw failure }
        let payload = root["data"]
        if payload == nil || payload is NSNull { return nil }
        guard let object = payload as? [String: Any],
              let number = object["requestNo"] as? String, !number.isEmpty,
              let raw = object["state"] as? String, let state = MyDataCopyState(rawValue: raw) else {
            throw MyDataCopyDecodeError.malformed
        }
        return MyDataCopyStatus(
            requestNo: number, state: state,
            requestedAt: date(object["requestedAt"]), expiresAt: date(object["expiresAt"]),
            maxDownloads: int(object["maxDownloads"]), downloadCount: int(object["downloadCount"]),
            downloadsLeft: int(object["downloadsLeft"]))
    }

    static func int(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        let v = number.intValue
        return v >= 0 ? v : nil
    }

    /// ISO-8601 (with or without fractions) or epoch milliseconds.
    static func date(_ value: Any?) -> Date? {
        if let text = value as? String, !text.isEmpty {
            let f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let d = f.date(from: text) { return d }
            f.formatOptions = [.withInternetDateTime]
            return f.date(from: text)
        }
        if let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(), number.doubleValue > 0 {
            return Date(timeIntervalSince1970: number.doubleValue / 1000)
        }
        return nil
    }
}

public enum MyDataCopyDecodeError: Error, Equatable {
    case malformed
}

// MARK: - errors

public enum MyDataCopyErrorCode: String, Sendable, Equatable, CaseIterable {
    case featureOff = "DATA_COPY_FEATURE_OFF"
    case loginRequired = "DATA_COPY_LOGIN_REQUIRED"
    case requestIDInvalid = "DATA_COPY_REQUEST_ID_INVALID"
    case smsFailed = "DATA_COPY_PROOF_SMS_FAILED"
    case wechatFailed = "DATA_COPY_PROOF_WECHAT_FAILED"
    case requestLimit = "DATA_COPY_REQUEST_LIMIT"
    case notFound = "DATA_COPY_NOT_FOUND"
    case expired = "DATA_COPY_EXPIRED"
    case downloadLimit = "DATA_COPY_DOWNLOAD_LIMIT"
    case tooLarge = "DATA_COPY_TOO_LARGE"
    /// The file can only be downloaded in the session that gave the proof.
    case otherSession = "DATA_COPY_OTHER_SESSION"

    /// The one action that helps.
    public enum Remedy: Sendable, Equatable {
        case none
        case signIn
        /// A new requestId and a new proof.
        case requestAgain
        case contactSupport
    }

    public var remedy: Remedy {
        switch self {
        case .featureOff, .requestLimit: return .none
        case .loginRequired: return .signIn
        case .requestIDInvalid, .smsFailed, .wechatFailed, .notFound, .expired, .downloadLimit, .otherSession: return .requestAgain
        case .tooLarge: return .contactSupport
        }
    }
}

/// A JSON failure answer: `code` (not 200) and `errorCode`.
public struct MyDataCopyFailure: Error, Sendable, Equatable {
    public let errorCode: String
    public var known: MyDataCopyErrorCode? { MyDataCopyErrorCode(rawValue: errorCode) }

    public init(errorCode: String) { self.errorCode = errorCode }

    static func from(_ root: [String: Any]) -> MyDataCopyFailure? {
        if let code = root["errorCode"] as? String, !code.isEmpty { return MyDataCopyFailure(errorCode: code) }
        // HTTP 200 with a body code 401 is signed out, not "couldn't load".
        if let number = root["code"] as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(), number.intValue == 401 {
            return MyDataCopyFailure(errorCode: MyDataCopyErrorCode.loginRequired.rawValue)
        }
        if let number = root["code"] as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(), number.intValue != 200, root["format"] == nil {
            return MyDataCopyFailure(errorCode: "")
        }
        return nil
    }
}

// MARK: - the downloaded file

public enum MyDataCopyFileCheck: Equatable {
    /// A data-copy file (`format` at the top level). `complete` false = cut off; the page says so.
    case file(complete: Bool)
    case failure(MyDataCopyFailure)
    case malformed
}

public enum MyDataCopyFile {
    /// Decides from the body what the server sent, before anything is saved. Never logs the body.
    public static func check(_ body: Data) -> MyDataCopyFileCheck {
        guard let root = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return .malformed }
        if root["format"] != nil {
            if let flag = root["complete"] as? NSNumber, CFGetTypeID(flag) == CFBooleanGetTypeID() {
                return .file(complete: flag.boolValue)
            }
            // No `complete` flag: not proven whole, so it is treated as cut off.
            return .file(complete: false)
        }
        if let failure = MyDataCopyFailure.from(root) { return .failure(failure) }
        return .malformed
    }
}

/// The one temporary place the file may live: a private folder under tmp, complete file protection, excluded from
/// backup. The file exists only while the system share sheet is open; it is removed when the sheet closes, at
/// sign-out and at the next launch.
public enum MyDataCopyFileStore {
    public static let folderName = "chein-data-copy"

    public static func folder(base: URL = FileManager.default.temporaryDirectory) -> URL {
        base.appendingPathComponent(folderName, isDirectory: true)
    }

    /// Writes the body and returns its URL. Any earlier copy is removed first (one file at a time).
    public static func write(_ body: Data, requestNo: String, base: URL = FileManager.default.temporaryDirectory) throws -> URL {
        purgeAll(base: base)
        let dir = folder(base: base)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var resource = URLResourceValues()
        resource.isExcludedFromBackup = true
        var mutableDir = dir
        try? mutableDir.setResourceValues(resource)
        let safe = String(requestNo.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }.prefix(40))
        let url = dir.appendingPathComponent("chein-data-copy-\(safe.isEmpty ? "file" : safe).json")
        #if os(iOS)
        try body.write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try body.write(to: url, options: [.atomic])
        #endif
        var fileURL = url
        try? fileURL.setResourceValues(resource)
        return url
    }

    public static func remove(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }

    /// Removes every copy (launch, sign-out, account change). Safe to call when nothing is there.
    public static func purgeAll(base: URL = FileManager.default.temporaryDirectory) {
        try? FileManager.default.removeItem(at: folder(base: base))
    }

    public static func isEmpty(base: URL = FileManager.default.temporaryDirectory) -> Bool {
        let items = (try? FileManager.default.contentsOfDirectory(atPath: folder(base: base).path)) ?? []
        return items.isEmpty
    }
}

// MARK: - entry

public enum MyDataCopyEntry {
    /// The 我的资料副本 row and page exist only when the server switch is on, the member is signed in, and there is a
    /// proof this phone can give (an SMS code for a member with a phone number, or a listed method it can do).
    public static func isVisible(featureOn: Bool, signedIn: Bool, offered: [AccountProofMethod]) -> Bool {
        featureOn && signedIn && !offered.isEmpty
    }
}

// MARK: - the masked phone line

public enum MyDataCopyPhoneHint {
    /// The last four digits only, for "验证码已发到尾号 ····". Nil when there are not four digits.
    public static func tail(_ phone: String) -> String? {
        let digits = phone.filter(\.isNumber)
        guard digits.count >= 4 else { return nil }
        return String(digits.suffix(4))
    }
}

// MARK: - Sign in with Apple nonce (same rule as 账号注销, PR #488 helper not ported)

public enum AccountProofNonce {
    /// `request.nonce = sha256hex(rawNonce)`. The raw nonce goes to the server; neither is ever logged.
    public static func sha256Hex(_ raw: String) -> String {
        #if canImport(CryptoKit)
        return SHA256.hash(data: Data(raw.utf8)).map { String(format: "%02x", $0) }.joined()
        #else
        return ""
        #endif
    }
}

// MARK: - transport allowlist (pure)

/// The three data-copy routes and the exact bodies the app may send. The App transport glue calls this; nothing else
/// under `/api/privacy/data-copy/` passes.
public enum MyDataCopyRoute {
    public static let requestPath = "api/privacy/data-copy/request"
    public static let statusPath = "api/privacy/data-copy/status"
    public static let downloadPath = "api/privacy/data-copy/download"
    public static let paths = [requestPath, statusPath, downloadPath]
    static let maxBody = 8192
    static let maxValue = 4096

    /// `body` is the raw JSON body (nil for none). Returns true only for an allowed shape.
    public static func acceptsBody(path: String, body: Data?) -> Bool {
        switch path {
        case statusPath:
            return body == nil || body?.isEmpty == true
        case downloadPath:
            guard let object = object(body), Set(object.keys) == ["requestNo"],
                  let number = object["requestNo"], (1...64).contains(number.count),
                  number.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { return false }
            return true
        case requestPath:
            guard let object = object(body), AccountProofFields.isAllowed(Set(object.keys)),
                  let id = object["requestId"], MyDataCopyRequestID.isValid(id) else { return false }
            if let code = object["smscode"], !(4...8).contains(code.count) || !code.allSatisfy({ $0.isASCII && $0.isNumber }) { return false }
            return object.values.allSatisfy { !$0.isEmpty && $0.count <= maxValue }
        default:
            return false
        }
    }

    /// The JSON body for 申请副本: `requestId` plus the proof's fields, keys sorted (one canonical byte form).
    public static func requestBody(requestID: String, proof: AccountProof) throws -> Data {
        var object = proof.fields
        object["requestId"] = requestID
        return try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    }

    public static func downloadBody(requestNo: String) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["requestNo": requestNo], options: [.sortedKeys])
    }

    /// A flat JSON object of strings only, or nil.
    private static func object(_ body: Data?) -> [String: String]? {
        guard let body, !body.isEmpty, body.count <= maxBody,
              let raw = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return nil }
        var out: [String: String] = [:]
        for (key, value) in raw {
            guard let text = value as? String else { return nil }
            out[key] = text
        }
        return out
    }
}
