import Foundation

// studio2-public · 公开 (ui2-1222; HTML `proto/pages/studio2/zz-studio2-public.js`, its object `E`).
//
// Three steps for a free story: 1 the author's permission (30 days), 2 the review of this one version, 3 who sees it
// (a region and a share of every 100 team leaders). The fields and limits are the studio engine's
// (`feature/questify-city-play-1220` @ f37143db7: StudioPublisherGrant, StudioPublicPanel, StudioDirectory). The engine
// is read, not copied: this page keeps its own small protocol so one app file can later connect the two.
//
// Privacy: this page never shows, asks for, logs or stores a name or an identity number. The permission only reads
// `identityRegistered`; the registration itself is the existing publish page's real-name step.

// MARK: - What the server says

/// The author's permission to publish free stories (engine: publisher grant). Valid for 30 days.
public struct Studio2PublicGrant: Equatable, Sendable, Codable {
    public enum Status: String, Equatable, Sendable, Codable {
        case none = "NONE", pending = "PENDING", active = "ACTIVE", rejected = "REJECTED"
        case withdrawn = "WITHDRAWN", revoked = "REVOKED", expired = "EXPIRED"
    }

    public var grantId: Int
    public var status: Status
    /// Whether the existing real-name registration is done. The page never sees the registration itself.
    public var identityRegistered: Bool
    /// The operator's reason (up to 200 characters), e.g. why a request was refused.
    public var reason: String
    /// Milliseconds since 1970.
    public var appliedAt: Int64?
    /// Milliseconds since 1970.
    public var expiresAt: Int64?

    public init(grantId: Int, status: Status, identityRegistered: Bool, reason: String = "",
                appliedAt: Int64? = nil, expiresAt: Int64? = nil) {
        self.grantId = grantId
        self.status = status
        self.identityRegistered = identityRegistered
        self.reason = reason
        self.appliedAt = appliedAt
        self.expiresAt = expiresAt
    }

    public static func none(registered: Bool) -> Self {
        Self(grantId: 0, status: .none, identityRegistered: registered)
    }
}

/// The review of one version for the public (engine: public review). It belongs to one version and one permission.
public struct Studio2PublicReview: Equatable, Sendable, Codable {
    public enum Status: String, Equatable, Sendable, Codable {
        case none = "NONE", pending = "PENDING", approved = "APPROVED", rejected = "REJECTED"
        case withdrawn = "WITHDRAWN", revoked = "REVOKED", invalidated = "INVALIDATED"
    }

    public var reviewId: Int
    /// The permission this review was made with.
    public var grantId: Int
    public var status: Status
    /// The reviewer's reason (up to 200 characters). Empty when nobody wrote one.
    public var reason: String
    public var appliedAt: Int64?
    /// Set when this review is an appeal of an earlier one, read by someone else.
    public var appealOf: Int?

    public init(reviewId: Int, grantId: Int, status: Status, reason: String = "", appliedAt: Int64? = nil, appealOf: Int? = nil) {
        self.reviewId = reviewId
        self.grantId = grantId
        self.status = status
        self.reason = reason
        self.appliedAt = appliedAt
        self.appealOf = appealOf
    }

    public static let none = Self(reviewId: 0, grantId: 0, status: .none)
}

/// The public release of the story (engine: public pointer). `revision` 0 = never released; rollout 0 = stopped.
public struct Studio2PublicRelease: Equatable, Sendable, Codable {
    public var revision: Int
    /// The version that is (or was last) public.
    public var version: Int
    /// How many of every 100 team leaders see it: 0, 1, 10, 25, 50 or 100.
    public var rollout: Int
    /// `CN` or `CN-` plus six digits.
    public var region: String
    /// Why it changed (1–200 characters, stored in the public record).
    public var reason: String
    public var visible: Bool
    /// The review the release was made with.
    public var reviewId: Int?
    /// When this revision was written (milliseconds). Not in the engine's pointer: listed under Needs from the server.
    public var changedAt: Int64?

    public init(revision: Int, version: Int, rollout: Int, region: String, reason: String, visible: Bool,
                reviewId: Int? = nil, changedAt: Int64? = nil) {
        self.revision = revision
        self.version = version
        self.rollout = rollout
        self.region = region
        self.reason = reason
        self.visible = visible
        self.reviewId = reviewId
        self.changedAt = changedAt
    }

    public static let never = Self(revision: 0, version: 0, rollout: 0, region: "CN", reason: "", visible: false)
}

/// One read of the page: everything the three steps need.
public struct Studio2PublicSnapshot: Equatable, Sendable {
    public var grant: Studio2PublicGrant
    public var review: Studio2PublicReview
    public var release: Studio2PublicRelease
    /// Earlier revisions of the release, newest first (the 公开记录 list).
    public var history: [Studio2PublicRelease]
    /// This version is live for invited teams (studio2-versions). A release needs it.
    public var versionLive: Bool

    public init(grant: Studio2PublicGrant, review: Studio2PublicReview, release: Studio2PublicRelease,
                history: [Studio2PublicRelease], versionLive: Bool) {
        self.grant = grant
        self.review = review
        self.release = release
        self.history = history
        self.versionLive = versionLive
    }
}

// MARK: - What the page sends

/// 申请资格. Applying never makes anything public.
public struct Studio2PublicAsk: Equatable, Sendable, Codable {
    public var requestId: UUID
    /// The consent tick: 故事免费公开，原创和内容由我负责.
    public var accepted: Bool
    /// The permission the page saw (0 = none).
    public var expectedGrantId: Int
}

/// 撤回申请 (pending) or 放弃资格 (active).
public struct Studio2PublicGiveBack: Equatable, Sendable, Codable {
    public var requestId: UUID
    public var grantId: Int
    public var expectedStatus: Studio2PublicGrant.Status
}

/// 送审 (or the appeal after a refusal with the same permission).
public struct Studio2PublicSend: Equatable, Sendable, Codable {
    public var requestId: UUID
    public var work: String
    public var version: Int
    public var grantId: Int
    public var expectedReviewId: Int
    public var materialsAuthorized: Bool
    public var privacyAuthorized: Bool
}

/// 撤回送审.
public struct Studio2PublicTakeBack: Equatable, Sendable, Codable {
    public var requestId: UUID
    public var work: String
    public var version: Int
    public var reviewId: Int
    public var expectedStatus: Studio2PublicReview.Status
}

/// 公开 / 放给更多人 / 换成第 N 版 / 停止公开 (rollout 0).
public struct Studio2PublicChange: Equatable, Sendable, Codable {
    public var requestId: UUID
    public var work: String
    public var version: Int
    public var expectedRevision: Int
    /// The review the release stands on. For a stop it is the release's own id from the status answer; when that
    /// is missing it is left out (not invented): the server is making it optional for a stop (chengyin#478).
    public var reviewId: Int?
    public var rollout: Int
    public var region: String
    public var reason: String
}

/// One write, kept until its answer is known so a retry carries the same request id.
public enum Studio2PublicWrite: Equatable, Sendable {
    case ask(Studio2PublicAsk)
    case giveBack(Studio2PublicGiveBack)
    case send(Studio2PublicSend)
    case takeBack(Studio2PublicTakeBack)
    case change(Studio2PublicChange)

    public var requestId: UUID {
        switch self {
        case .ask(let w): w.requestId
        case .giveBack(let w): w.requestId
        case .send(let w): w.requestId
        case .takeBack(let w): w.requestId
        case .change(let w): w.requestId
        }
    }

    /// The same write with another request id (to compare content).
    func with(requestId id: UUID) -> Self {
        switch self {
        case .ask(var w): w.requestId = id; return .ask(w)
        case .giveBack(var w): w.requestId = id; return .giveBack(w)
        case .send(var w): w.requestId = id; return .send(w)
        case .takeBack(var w): w.requestId = id; return .takeBack(w)
        case .change(var w): w.requestId = id; return .change(w)
        }
    }

    /// Same content, ignoring the request id: a retry of this write must reuse its id.
    func sameContent(as other: Self) -> Bool { with(requestId: other.requestId) == other }
}

public enum Studio2PublicFailure: Error, Equatable, Sendable {
    /// The routes are not on the server yet.
    case notOpen
    case signedOut
    /// The server answered and did not do it (4xx): nothing changed.
    case refused
    /// No answer, or one that cannot say whether the write landed (timeout, 5xx, lost connection).
    case unknown
    /// A read failed.
    case unavailable
}

/// What the page needs from the server. The app registers one with `CheinData.register(Studio2PublicSource.self, …)`;
/// until the routes exist it registers `Studio2PublicClosedSource` (or nothing) and the page says "not open yet".
/// Every write carries one request id that stays the same on a retry. The page reads again after every write and
/// shows success only when that read proves it.
@MainActor
public protocol Studio2PublicSource: AnyObject {
    func read(work: String, version: Int) async throws -> Studio2PublicSnapshot
    func ask(_ write: Studio2PublicAsk) async throws
    func giveBack(_ write: Studio2PublicGiveBack) async throws
    func send(_ write: Studio2PublicSend) async throws
    func takeBack(_ write: Studio2PublicTakeBack) async throws
    func change(_ write: Studio2PublicChange) async throws
}

/// The live source until the server has these routes: every call reports "not open yet".
@MainActor
public final class Studio2PublicClosedSource: Studio2PublicSource {
    public init() {}
    public func read(work: String, version: Int) async throws -> Studio2PublicSnapshot { throw Studio2PublicFailure.notOpen }
    public func ask(_ write: Studio2PublicAsk) async throws { throw Studio2PublicFailure.notOpen }
    public func giveBack(_ write: Studio2PublicGiveBack) async throws { throw Studio2PublicFailure.notOpen }
    public func send(_ write: Studio2PublicSend) async throws { throw Studio2PublicFailure.notOpen }
    public func takeBack(_ write: Studio2PublicTakeBack) async throws { throw Studio2PublicFailure.notOpen }
    public func change(_ write: Studio2PublicChange) async throws { throw Studio2PublicFailure.notOpen }
}

// MARK: - Rules (the HTML engine `E`, on the server's fields). Pure: no I/O, no SwiftUI.

enum Studio2PublicLogic {
    static let days = 30
    static let shares = [1, 10, 25, 50, 100]
    private static let day: Int64 = 86_400_000

    static func millis(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 * 1_000).rounded(.down)) }

    // MARK: step 1 · permission

    /// A valid permission: active, registered, and not run out. A permission at 0 days counts as none.
    static func passOK(_ g: Studio2PublicGrant, now: Date) -> Bool {
        guard g.status == .active, g.identityRegistered, g.grantId > 0, let end = g.expiresAt else { return false }
        return end > millis(now)
    }

    /// The status the page shows: an active permission past its end is expired.
    static func passStatus(_ g: Studio2PublicGrant, now: Date) -> Studio2PublicGrant.Status {
        if g.status == .active && !passOK(g, now: now) { return .expired }
        return g.status
    }

    /// Whole days left, rounded up, 0…30.
    static func daysLeft(_ g: Studio2PublicGrant, now: Date) -> Int {
        guard passOK(g, now: now), let end = g.expiresAt else { return 0 }
        let left = end - millis(now)
        return min(days, max(0, Int((left + day - 1) / day)))
    }

    static func canAsk(_ g: Studio2PublicGrant, now: Date) -> Bool {
        g.identityRegistered && g.status != .pending && !passOK(g, now: now)
    }

    // MARK: step 2 · review of this version

    /// The review as it counts now: a review made with another permission is spent (要重新送审).
    static func checkStatus(_ s: Studio2PublicSnapshot) -> Studio2PublicReview.Status {
        let r = s.review
        if r.status != .none && r.grantId != s.grant.grantId { return .invalidated }
        return r.status
    }

    static func checkOK(_ s: Studio2PublicSnapshot, now: Date) -> Bool {
        passOK(s.grant, now: now) && checkStatus(s) == .approved && s.review.reviewId > 0
    }

    static func canSend(_ s: Studio2PublicSnapshot, now: Date, materials: Bool, privacy: Bool) -> Bool {
        materials && privacy && passOK(s.grant, now: now)
            && [.none, .rejected, .withdrawn, .revoked, .invalidated].contains(checkStatus(s))
    }

    /// A reviewer's decision with this permission: the next request is an appeal, read by someone else.
    /// REVOKED alone cannot say who did it (an operator or the author): only a reviewer's reason tells.
    static func offersAppeal(_ s: Studio2PublicSnapshot) -> Bool {
        switch checkStatus(s) {
        case .rejected: return true
        case .revoked: return !s.review.reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        default: return false
        }
    }

    // MARK: step 3 · who sees it

    enum Step: Int, Equatable { case pass = 1, check, who }

    static func step(_ s: Studio2PublicSnapshot, now: Date) -> Step {
        !passOK(s.grant, now: now) ? .pass : !checkOK(s, now: now) ? .check : .who
    }

    static func isOut(_ s: Studio2PublicSnapshot) -> Bool { s.release.rollout > 0 && s.release.visible }
    static func isMine(_ s: Studio2PublicSnapshot, version: Int) -> Bool { isOut(s) && s.release.version == version }

    /// Needs: this version live, a valid permission, and a review passed with that same permission.
    static func canRelease(_ s: Studio2PublicSnapshot, now: Date) -> Bool {
        step(s, now: now) == .who && s.versionLive
    }

    enum Change: Equatable { case first, swap, edit, same }

    static func change(_ s: Studio2PublicSnapshot, version: Int, share: Int, region: String) -> Change {
        guard isOut(s) else { return .first }
        guard isMine(s, version: version) else { return .swap }
        // An old municipality code reads as its city: only a real change counts.
        return share != s.release.rollout || region != Studio2PublicRegions.current(s.release.region) ? .edit : .same
    }

    // MARK: share, region, reason

    static func validShare(_ n: Int) -> Bool { shares.contains(n) }

    /// `CN`, or `CN-` plus six ASCII digits (engine `validRegion`).
    static func validRegion(_ value: String) -> Bool {
        value == "CN" || (value.hasPrefix("CN-") && value.utf8.count == 9
            && value.utf8.dropFirst(3).allSatisfy { (48...57).contains($0) })
    }

    private static let links = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

    /// The engine's reason rule: 1–200 characters after trimming, one line, no link, phone number or way to reach
    /// someone (it is stored in the public record). Full-width digits and letters are folded first (NFKC).
    /// Returns the trimmed text, or nil.
    static func cleanReason(_ input: String) -> String? {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...200).contains(value.unicodeScalars.count),
              value.rangeOfCharacter(from: .controlCharacters) == nil,
              value.rangeOfCharacter(from: .newlines) == nil else { return nil }
        let text = value.precomposedStringWithCompatibilityMapping
        let pattern = #"(?i)(?:[a-z][a-z0-9+.-]*://|https?:|www\.|mailto:|(?:[a-z0-9-]+\.)+[a-z]{2,})"#
        guard text.range(of: pattern, options: .regularExpression) == nil,
              text.range(of: #"1[3-9][0-9]{9}|私信|聊天记录|私聊|微信号"#, options: .regularExpression) == nil
        else { return nil }
        if let links, links.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil { return nil }
        return value
    }

    enum ReasonProblem: Equatable { case empty, tooLong, contact }

    static func reasonProblem(_ input: String) -> ReasonProblem? {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { return .empty }
        if value.unicodeScalars.count > 200 { return .tooLong }
        return cleanReason(input) == nil ? .contact : nil
    }

    // MARK: answers

    /// An answer older than what the page already shows (a lower revision or id) is dropped.
    static func isOlder(_ read: Studio2PublicSnapshot, than current: Studio2PublicSnapshot?) -> Bool {
        guard let current else { return false }
        return read.release.revision < current.release.revision
            || read.grant.grantId < current.grant.grantId
            || read.review.reviewId < current.review.reviewId
    }

    /// Whether `read` proves that `write`, made on `base`, landed. Nothing else counts as success.
    static func proves(_ write: Studio2PublicWrite, base: Studio2PublicSnapshot, read: Studio2PublicSnapshot) -> Bool {
        switch write {
        case .ask(let w):
            return read.grant.grantId > w.expectedGrantId && read.grant.status != .none
        case .giveBack(let w):
            let expected: Studio2PublicGrant.Status = w.expectedStatus == .pending ? .withdrawn : .revoked
            return read.grant.grantId == w.grantId && read.grant.status == expected
        case .send(let w):
            return read.review.reviewId > w.expectedReviewId && read.review.grantId == w.grantId
                && read.review.status == .pending
        case .takeBack(let w):
            return read.review.reviewId == w.reviewId && read.review.status == .withdrawn
        case .change(let w):
            let r = read.release
            return r.revision == w.expectedRevision + 1 && r.version == w.version && r.rollout == w.rollout
                && r.region == w.region && r.reason == w.reason && r.visible == (w.rollout > 0)
                && (w.reviewId == nil || r.reviewId == nil || r.reviewId == w.reviewId)
        }
    }

    /// The read shows something the write did not do: somebody changed it elsewhere.
    static func changedElsewhere(base: Studio2PublicSnapshot, read: Studio2PublicSnapshot) -> Bool {
        base.grant != read.grant || base.review != read.review || base.release != read.release
            || base.versionLive != read.versionLive
    }
}
