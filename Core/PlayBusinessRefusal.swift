import Foundation

/// r17 #8: `pages/play/utils/business-refusal.js` `refusalState`. A business refusal (entitlement lost,
/// buyer refunded, run ended) is not a wrong answer and retrying cannot succeed, so the station shows a
/// full-screen state with the next step instead of an inline error. Only the server's machine `errorCode` counts.
public struct PlayBusinessRefusal: Equatable, Sendable {
    public enum Next: String, Equatable, Sendable {
        /// Self-play: buy a pass again.
        case needPass
        /// Activity run: sign up again.
        case signup
        /// The run has ended; nothing to buy.
        case missing
    }
    public static let seatSourceRefunded = "SEAT_SOURCE_REFUNDED"
    public static let qualificationLost = "QUALIFICATION_LOST"
    public static let passRequired = "PASS_REQUIRED"
    public static let sessionEnded = "SESSION_ENDED"
    public static let codes: Set<String> = [seatSourceRefunded, qualificationLost, passRequired, sessionEnded]

    public let tip: String
    public let next: Next

    /// nil = not a full-screen business refusal.
    public static func state(errorCode: String?, message: String?, selfPlay: Bool) -> PlayBusinessRefusal? {
        let regain: Next = selfPlay ? .needPass : .signup
        switch errorCode {
        case seatSourceRefunded?:
            return .init(tip: "同行资格已失效（购买人已退款）", next: regain)
        case qualificationLost?, passRequired?:
            let fallback = selfPlay ? "当前自玩资格已失效" : "当前报名资格已失效"
            return .init(tip: (message?.isEmpty == false ? message : nil) ?? fallback, next: regain)
        case sessionEnded?:
            return .init(tip: "本场已结束", next: .missing)
        default:
            return nil
        }
    }
}
