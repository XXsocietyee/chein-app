import CheinDesign
import CheinRoute
import Foundation
import SwiftUI

/// What a play-session link carries beside its play: the registration the play was opened from, and the 同行 invitation
/// of a shared play link (mini-program pages/play/index `inviteCode`).
enum L19PlayEntry {
    /// The registration (`registrationId`, plain digits), or nil.
    static func registration(_ params: [String: String]) -> Int? {
        guard let raw = params["registrationId"], let id = Int(raw), id > 0, String(id) == raw else { return nil }
        return id
    }

    /// The invitation: only of a topic's play, 1 to 64 letters, digits, `-` or `_` (Core's `PlayCircleLegacyLink`).
    static func inviteCode(_ params: [String: String]) -> String? {
        guard case .topic? = L19PlayScope.from(params: params), let raw = params["inviteCode"],
              raw.range(of: "\\A[A-Za-z0-9_-]{1,64}\\z", options: .regularExpression) != nil else { return nil }
        return raw
    }
}

private struct L19PlayRegistrationKey: EnvironmentKey {
    static let defaultValue: Int? = nil
}

extension EnvironmentValues {
    /// The registration the open play came from; nil when the link named none.
    public var l19PlayRegistration: Int? {
        get { self[L19PlayRegistrationKey.self] }
        set { self[L19PlayRegistrationKey.self] = newValue }
    }
}

/// What came of the one try to join.
public enum L19InviteOutcome: Sendable, Equatable {
    case joined
    /// The player already has a group for this play; nothing was sent.
    case alreadyInGroup
    /// The server's sentence for the Chinese page, empty when it gave none that can be shown; English shows our line.
    case refused(String)
    /// Sent, but the answer did not arrive.
    case unconfirmed
    /// Playing together is not open for this play.
    case notOpen
    case failed
    case signedOut
}

/// Joining by an invitation, live. Nothing is registered in previews and CheinHost, so nothing is sent there.
@MainActor public protocol L19PlayInviteData: AnyObject {
    func l19JoinInvite(topicID: Int, code: String) async -> L19InviteOutcome
}

enum L19InviteCopy {
    static let joined = CheinCopy(zh: "已加入同行", en: "You joined the group")
    static let alreadyInGroup = CheinCopy(zh: "你已在同行中，未使用这份邀请", en: "You're already in a group, so this invite wasn't used")
    static let refused = CheinCopy(zh: "邀请无法使用，可照常游玩", en: "This invite can't be used. You can still play")
    static let unconfirmed = CheinCopy(zh: "未确认是否加入同行，可照常游玩", en: "Joining isn't confirmed. You can still play")
    static let notOpen = CheinCopy(zh: "这个玩法暂不支持同行，可照常游玩", en: "Group play isn't open here. You can still play")
    static let failed = CheinCopy(zh: "网络不稳，未能加入同行，可照常游玩", en: "Connection problem, so you didn't join. You can still play")

    static func line(_ outcome: L19InviteOutcome) -> CheinCopy {
        switch outcome {
        case .joined: return joined
        case .alreadyInGroup: return alreadyInGroup
        case .refused(let message): return message.isEmpty ? refused : CheinCopy(zh: message, en: refused.en)
        case .unconfirmed: return unconfirmed
        case .notOpen: return notOpen
        case .failed: return failed
        case .signedOut: return L19Copy.signedOut
        }
    }
}

extension L19Session {
    /// One try per opened link, for a signed-in player whose play was read. A guest signs in first; the page keeps the
    /// code until then, as it keeps the play's id. Any answer but a join says one line and the play stays as it is.
    func joinInviteOnce() {
        guard pageID == "play-session", let code = inviteCode, let scope = livePlay?.scope, case .topic(let topicID) = scope,
              CheinData.resolve(L19GamesData.self)?.l19SignedIn == true,
              let data = CheinData.resolve(L19PlayInviteData.self) else { return }
        inviteCode = nil
        // Not the view's task: a redraw must not cancel a join that is already on its way.
        Task {
            let outcome = await data.l19JoinInvite(topicID: topicID, code: code)
            guard pageID == "play-session", livePlay?.scope == scope else { return }
            report(L19InviteCopy.line(outcome), haptic: outcome == .joined ? .success : .warning)
        }
    }
}
