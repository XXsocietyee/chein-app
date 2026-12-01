import Foundation

/// MP `pages/team/utils/team-applicant-rows.js` `applicantRows().sub`:
/// `['持本场票', ago(appliedAt), left ? left + '后失效' : ''].filter(Boolean).join(' · ')`.
/// The server only returns pending applications that were ticket-checked when made, so 持本场票 always leads.
public enum TeamApplicantSubPart: Equatable, Sendable {
    case ticket
    case justNow
    case minutesAgo(Int)
    case hoursAgo(Int)
    case daysAgo(Int)
    case expiresMinutes(Int)
    case expiresHours(Int)

    public static func parts(appliedAt: Date?, expireAt: Date?, now: Date) -> [TeamApplicantSubPart] {
        var parts: [TeamApplicantSubPart] = [.ticket]
        if let ago = ago(appliedAt, now: now) { parts.append(ago) }
        if let left = expireLeft(expireAt, now: now) { parts.append(left) }
        return parts
    }

    /// MP `ago`: whole minutes since the application, never negative.
    static func ago(_ at: Date?, now: Date) -> TeamApplicantSubPart? {
        guard let at else { return nil }
        let minutes = max(0, Int((now.timeIntervalSince(at) / 60).rounded(.down)))
        if minutes < 1 { return .justNow }
        if minutes < 60 { return .minutesAgo(minutes) }
        if minutes < 1440 { return .hoursAgo(minutes / 60) }
        return .daysAgo(minutes / 1440)
    }

    /// MP `expireLeft`: the server `applyExpireTime` (min(applied + 24 h, session start)); gone or past hides it.
    static func expireLeft(_ at: Date?, now: Date) -> TeamApplicantSubPart? {
        guard let at else { return nil }
        let diff = at.timeIntervalSince(now)
        guard diff > 0 else { return nil }
        let minutes = Int((diff / 60).rounded(.down))
        if minutes < 1 { return .expiresMinutes(1) }
        if minutes < 60 { return .expiresMinutes(minutes) }
        return .expiresHours(minutes / 60)
    }
}
