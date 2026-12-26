import Combine
import Foundation

/// What a report is about. Ids are server ids from live data; sample rows have none and cannot be reported.
public enum CheinReportTarget: Sendable, Hashable {
    /// Community post (Square, post detail): community-trust `CONTENT`.
    case post(id: Int)
    /// Community post comment: community-trust `COMMENT`.
    case comment(id: Int)
    /// `POST api/club/post/report {id}`.
    case clubPost(clubID: Int, postID: Int)
    /// `POST api/club/post/comment/report {id}`.
    case clubPostComment(id: Int)
    /// `POST api/topic/report` form `id`, `reason`.
    case topic(id: Int)
    /// community-trust `MEMBER`.
    case member(id: Int)
    /// community-trust `CLUB`.
    case club(id: Int)
    /// community-trust `ACTIVITY`.
    case activity(id: Int)
    /// A place review (`api/comment/add` on a city node): `POST api/comment/report`, the target the old review card
    /// reported.
    case review(id: Int)
}

/// The backend's fixed report policy (`CommunityReportPolicy`, `COMMUNITY_REPORT_POLICY_V1`).
public enum CheinReportReason: String, CaseIterable, Sendable {
    case dangerous = "DANGEROUS"
    case minorSafety = "MINOR_SAFETY"
    case selfHarm = "SELF_HARM"
    case sexual = "SEXUAL_CONTENT"
    case harassment = "HARASSMENT"
    case hate = "HATE"
    case fraud = "FRAUD"
    case impersonation = "IMPERSONATION"
    case falseInformation = "FALSE_INFORMATION"
    case spam = "SPAM"
    case privacy = "PRIVACY"
    case intellectualProperty = "INTELLECTUAL_PROPERTY"
    case other = "OTHER"

    /// The policy code for a page's own reason wording (zh), so every lane keeps its reason list.
    public static func matching(_ label: String) -> CheinReportReason {
        let rules: [(CheinReportReason, [String])] = [
            (.minorSafety, ["未成年"]),
            (.selfHarm, ["自伤", "自杀"]),
            (.spam, ["广告", "引流", "刷屏", "导流"]),
            (.sexual, ["色情", "低俗"]),
            (.harassment, ["辱骂", "人身攻击", "骚扰", "侮辱"]),
            (.hate, ["仇恨", "歧视"]),
            (.fraud, ["诈骗"]),
            (.impersonation, ["冒充"]),
            (.falseInformation, ["虚假", "不实"]),
            (.intellectualProperty, ["版权", "盗用", "知识产权"]),
            (.privacy, ["隐私"]),
            (.dangerous, ["危险", "违法", "违规"])
        ]
        for (reason, words) in rules where words.contains(where: { label.contains($0) }) {
            return reason
        }
        return .other
    }
}

public enum CheinSafetyResult: Sendable, Equatable {
    case done
    case signedOut
    /// The server's own message when it gave one.
    case failed(message: String?)
    /// The request may have reached the server (it timed out, the connection was lost after it went out, or the answer
    /// was an HTTP 5xx or had no readable code), so the result is not known. Nothing is sent again on its own; a request
    /// the server refused stays `failed`.
    case unconfirmed
}

public struct CheinBlockedMember: Sendable, Identifiable, Equatable {
    public let id: Int
    public let name: String

    public init(id: Int, name: String) {
        self.id = id
        self.name = name
    }
}

public struct CheinBlockedList: Sendable, Equatable {
    public let members: [CheinBlockedMember]
    /// True when the server list route is absent on this host (not allowlisted or 404): only blocks made on this
    /// device are known, and the page says so.
    public let deviceOnly: Bool

    public init(members: [CheinBlockedMember], deviceOnly: Bool) {
        self.members = members
        self.deviceOnly = deviceOnly
    }
}

/// Report and block for every lane. The app registers it with `CheinData.register((any CheinSafetyData).self, …)`.
@MainActor
public protocol CheinSafetyData: AnyObject {
    var isSignedIn: Bool { get }
    var viewerID: Int? { get }
    /// `reason` is the page's own wording; it is sent as the label and mapped to a policy code.
    func report(_ target: CheinReportTarget, reason: String, note: String) async -> CheinSafetyResult
    func block(memberID: Int, name: String) async -> CheinSafetyResult
    func unblock(memberID: Int) async -> CheinSafetyResult
    func blockedMembers() async -> CheinLoad<CheinBlockedList>
}

public enum CheinSafety {
    @MainActor public static var data: (any CheinSafetyData)? { CheinData.resolve((any CheinSafetyData).self) }

    /// Fixed copy for the result of a live safety write.
    public static func failureText(_ result: CheinSafetyResult) -> (zh: String, en: String) {
        switch result {
        case .done: return ("", "")
        case .signedOut: return ("请先登录", "Sign in first")
        case .failed(let message):
            let own: (zh: String, en: String) = ("没有提交成功，请稍后再试", "That didn't go through. Try again later.")
            // The server's sentence only on the Chinese page, and only one a player can read; English keeps our line.
            guard let sentence = serverSentence(message) else { return own }
            return (sentence, own.en)
        case .unconfirmed: return ("暂时无法确认结果", "Result not confirmed")
        }
    }

    /// The server's sentence when a player may read it: it has Chinese characters, at most 80 of them in all, and
    /// neither "exception" nor "error". nil otherwise, and the page shows its own line.
    public static func serverSentence(_ message: String?) -> String? {
        guard let text = message?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty, text.count <= 80 else { return nil }
        let chinese: Bool = text.unicodeScalars.contains { scalar in
            (0x3400...0x4DBF).contains(scalar.value) || (0x4E00...0x9FFF).contains(scalar.value) || (0xF900...0xFAFF).contains(scalar.value)
        }
        let lower: String = text.lowercased()
        guard chinese, !lower.contains("exception"), !lower.contains("error") else { return nil }
        return text
    }

    /// A report whose result is not known: the title, the one line under it and the action's page (the report
    /// history shows whether it arrived).
    public static let reportUnconfirmedTitle = (zh: "暂时无法确认提交结果", en: "Submission not confirmed")
    public static let reportUnconfirmedLine = (zh: "请在举报记录中查看", en: "Check your reports")
    public static let reportUnconfirmedPage = "report-list"

    /// The server's limit of a report's note, in UTF-16 units (`UGCContentSafetyHTTPService.reportTextLimit`).
    public static let reportNoteLimit = 2000

    /// True for a transport error after which the request may have arrived (timeout, connection lost after it went
    /// out). Every other error, and every answer of the server, is a plain failure.
    public static func isUnconfirmed(_ error: Error) -> Bool {
        guard let transport = error as? URLError else { return false }
        switch transport.code {
        case .timedOut, .networkConnectionLost: return true
        default: return false
        }
    }
}

/// Members the viewer has blocked, for hiding their posts and comments right away (the server also filters
/// them out of feeds on the next read). Fed by the app's safety provider.
@MainActor
public final class CheinBlocked: ObservableObject {
    public static let shared = CheinBlocked()

    @Published public private(set) var ids: Set<Int> = []

    public init() {}

    public func contains(_ id: Int?) -> Bool {
        guard let id, id > 0 else { return false }
        return ids.contains(id)
    }

    public func replace(_ next: Set<Int>) {
        if next != ids { ids = next }
    }
}
