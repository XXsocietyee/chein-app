import Foundation

/// QA-226: what the app can tell about a seat invitation code without a server read (seat codes have none for a
/// guest). The server issues `st1.<publicId>.<expEpochSec>.<sig>` (chengyin SeatInvitationTokenCodec /
/// MarketingClaimTokenCodec: publicId `[0-9a-z]{16,32}`, base64url HMAC, at most 128 characters) and refuses any other
/// code with 席位邀请码无效. The signature is not checked here; a well-formed code still goes to the server's claim.
enum JourneySeatTokenFormat {
    enum Verdict: Equatable { case plausible, malformed, expired }

    static let prefix = "st1"
    static let maxLength = 128

    static func check(_ token: String, now: Date) -> Verdict {
        let value = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value.utf8.count <= maxLength else { return .malformed }
        let parts = value.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 4, parts[0] == prefix,
              parts[1].range(of: "\\A[0-9a-z]{16,32}\\z", options: .regularExpression) != nil,
              parts[2].range(of: "\\A[0-9]{1,19}\\z", options: .regularExpression) != nil,
              parts[3].range(of: "\\A[A-Za-z0-9_-]{16,128}\\z", options: .regularExpression) != nil,
              let expiry = Int64(parts[2]) else { return .malformed }
        // Server rule: exp 0 never expires; otherwise now > exp is TOKEN_EXPIRED.
        if expiry > 0, Int64(now.timeIntervalSince1970) > expiry { return .expired }
        return .plausible
    }

    /// The server's own refusals for a code it does not know or that has expired (RegistrationSeatInvitationServiceImpl
    /// claim): the link is dead, not the seat taken. Other refusals (seat claimed, scope changed) keep their message.
    static let invalidLinkRefusals: Set<String> = ["席位邀请码无效", "席位邀请码已过期", "请提供席位邀请码"]

    static func isInvalidLinkRefusal(_ message: String?) -> Bool {
        guard let text = message?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return false }
        return invalidLinkRefusals.contains(text)
    }
}
