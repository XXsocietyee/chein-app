import Foundation

/// Pure client-side send gate for a direct message (DEC-03).
/// An existing non-friend session stays sendable; it is refused only when blocked, banned or self-rejected.
/// A brand-new stranger DM is never opened by this gate. No network, no storage, no clock.
public struct DirectMessageSendGate: Equatable, Sendable {
    public struct Facts: Equatable, Sendable {
        public var hasExistingSession: Bool
        public var isFriend: Bool
        /// Either direction of a block between the two members.
        public var blocked: Bool
        public var banned: Bool
        /// The viewer's own DM-reject preference for this conversation.
        public var selfRejected: Bool
        public init(hasExistingSession: Bool, isFriend: Bool = false, blocked: Bool = false, banned: Bool = false, selfRejected: Bool = false) {
            self.hasExistingSession = hasExistingSession; self.isFriend = isFriend
            self.blocked = blocked; self.banned = banned; self.selfRejected = selfRejected
        }
    }
    public enum Refusal: Equatable, Sendable { case banned, blocked, selfRejected, noSession }
    public enum Decision: Equatable, Sendable { case allowed, refused(Refusal) }

    public init() {}

    /// Priority: banned > blocked > self-rejected > no session. Friendship never overrides a refusal.
    public func decide(_ facts: Facts) -> Decision {
        if facts.banned { return .refused(.banned) }
        if facts.blocked { return .refused(.blocked) }
        if facts.selfRejected { return .refused(.selfRejected) }
        guard facts.hasExistingSession || facts.isFriend else { return .refused(.noSession) }
        return .allowed
    }
}

/// O8: the recipient's 谁可以私信我 choice (proto channel/zz-social.js `social-privacy`:
/// 所有人 / 我关注的人 / 同俱乐部成员 / 不允许, default 同俱乐部成员) decides whether a stranger may open a
/// brand-new conversation. An existing conversation keeps `DirectMessageSendGate`; a block always wins.
/// Pure: the server must enforce the same rule, the client only hides an entry that would be refused.
public enum DirectMessageAudience: Int, CaseIterable, Equatable, Sendable {
    case everyone = 0
    case following = 1
    case clubMembers = 2
    case nobody = 3

    public static let `default`: DirectMessageAudience = .clubMembers

    public struct Relation: Equatable, Sendable {
        /// The recipient follows the sender ("我关注的人" is from the recipient's side).
        public var recipientFollowsSender: Bool
        public var sharesClub: Bool
        /// Either direction of a block.
        public var blocked: Bool
        public init(recipientFollowsSender: Bool = false, sharesClub: Bool = false, blocked: Bool = false) {
            self.recipientFollowsSender = recipientFollowsSender; self.sharesClub = sharesClub; self.blocked = blocked
        }
    }

    public func permitsNewConversation(_ relation: Relation) -> Bool {
        if relation.blocked { return false }
        switch self {
        case .everyone: return true
        case .following: return relation.recipientFollowsSender
        case .clubMembers: return relation.sharesClub || relation.recipientFollowsSender
        case .nobody: return false
        }
    }
}
