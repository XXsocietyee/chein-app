import Foundation

/// Both direct join and an approval request use the source /join route. No approval,
/// payment, administrator, invite, or owner-transfer route is implied by these cases.
public enum ClubAction: String, Codable, Equatable { case join, apply, leave }

/// MP club/detail `joinMessageError`: the trimmed message, at most 60 characters counted by code point
/// (`Array.from`), the same count as the backend's `codePointCount` on the trimmed text. Overlong text is
/// rejected, never sliced. The MP sends the trimmed text (`submitJoin(String(r.content).trim())`).
public enum ClubApplicationMessage {
    public static let maximumCharacterCount = 60
    public static func trimmed(_ message: String) -> String {
        message.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    public static func isMissingRequiredMessage(_ message: String) -> Bool {
        trimmed(message).isEmpty
    }
    public static func isValid(_ message: String, for action: ClubAction) -> Bool {
        (action == .apply ? !isMissingRequiredMessage(message) : message.isEmpty)
            && trimmed(message).unicodeScalars.count <= maximumCharacterCount
    }
}

public enum ClubActionAvailability: Equatable {
    case available(ClubAction), owner, pending, merchant, unsupportedStatus
    public static func resolve(_ club: ClubRecord, viewerIsMerchant: Bool) -> Self {
        // Successful detail may contain default/partial membership after a source read failure.
        guard !club.viewerIdentityUnavailable else { return .unsupportedStatus }
        if club.isOwner { return .owner }
        if club.isJoined { return .available(.leave) }
        // Owner ruling 2026-10-22 (MP detail wxml:63-64): merchants may join a club; only
        // activity signup stays blocked for them. `.merchant` is kept for older readers.
        _ = viewerIsMerchant
        if club.joinPending { return .pending }
        if let status = club.myJoinStatus, ![1, 2].contains(status) { return .unsupportedStatus }
        return .available(club.needsApproval ? .apply : .join)
    }
}

public struct ClubActionResponseFailure: Error, Equatable {
    public let httpStatus: Int?
    public let code: Int?
    public let message: String?
    public var isUnauthorized: Bool { httpStatus == 401 || code == 401 }
    public init(httpStatus: Int? = nil, code: Int? = nil, message: String? = nil) {
        self.httpStatus = httpStatus; self.code = code; self.message = message
    }
}

public enum ClubActionIssue: Equatable {
    case cancelled, transport, malformedResponse, accountChanged
    case response(ClubActionResponseFailure)
}
public enum ClubActionWriteError: Error, Equatable {
    case notSent(APIError), cancelledBeforeDispatch, eligibilityChanged
    case preflightFailed
    case rejected(ClubActionResponseFailure)
    case outcomeUnknown(ClubActionIssue)
}

/// Acknowledgment is not a membership fact. In particular nil/unknown state is never
/// converted to joined or pending; a subsequent /detail is the visible source of truth.
public struct ClubActionReceipt: Equatable {
    public let state: String?
    public let message: String?
    public init(state: String?, message: String?) { self.state = state; self.message = message }
}
