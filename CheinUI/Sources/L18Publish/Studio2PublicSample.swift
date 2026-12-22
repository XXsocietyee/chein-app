#if DEBUG
import Foundation

/// studio2-public: the sample for every catalogue state (the HTML `build(state)`), for CheinHost and previews only.
/// Writes change the sample in memory, so the page can be operated; nothing is sent or stored.
@MainActor
final class Studio2PublicSampleSource: Studio2PublicSource {
    private var s: Studio2PublicSnapshot
    private let start: Date
    /// The `unknown` state: the change the page is waiting for lands on the next read.
    private var lands: Studio2PublicRelease?
    /// Reads before it lands: the page's first read still shows the old state.
    private var readsBeforeLanding = 1

    static let work = "雨夜的来信"
    static let version = 3

    init(state: String, now: Date = Date()) {
        start = now
        s = Self.build(state, now: now)
        if state == "unknown" {
            var r = s.release
            r.revision += 1
            r.rollout = 50
            r.reason = "反馈不错，多放一些"
            r.changedAt = Studio2PublicLogic.millis(now)
            lands = r
        }
    }

    // MARK: Studio2PublicSource

    func read(work: String, version: Int) async throws -> Studio2PublicSnapshot {
        if lands != nil, readsBeforeLanding > 0 {
            readsBeforeLanding -= 1
        } else if let r = lands {
            s.history.insert(s.release, at: 0)
            s.release = r
            lands = nil
        }
        return s
    }

    func ask(_ w: Studio2PublicAsk) async throws {
        guard w.accepted, w.expectedGrantId == s.grant.grantId else { throw Studio2PublicFailure.refused }
        s.grant = Studio2PublicGrant(grantId: s.grant.grantId + 1, status: .pending, identityRegistered: true,
                                     appliedAt: Self.ms(Date()))
    }

    func giveBack(_ w: Studio2PublicGiveBack) async throws {
        guard w.grantId == s.grant.grantId, w.expectedStatus == s.grant.status else { throw Studio2PublicFailure.refused }
        if w.expectedStatus == .pending {
            s.grant.status = .withdrawn
        } else {
            s.grant.status = .revoked
            s.grant.reason = ""
            if s.release.rollout > 0 { stopRelease(reason: "放弃资格") }
        }
    }

    func send(_ w: Studio2PublicSend) async throws {
        guard w.grantId == s.grant.grantId, w.expectedReviewId == s.review.reviewId else { throw Studio2PublicFailure.refused }
        let appeal = [.rejected, .revoked].contains(s.review.status) && s.review.grantId == w.grantId && !s.review.reason.isEmpty
        s.review = Studio2PublicReview(reviewId: s.review.reviewId + 1, grantId: w.grantId, status: .pending,
                                       appliedAt: Self.ms(Date()), appealOf: appeal ? s.review.reviewId : nil)
    }

    func takeBack(_ w: Studio2PublicTakeBack) async throws {
        guard w.reviewId == s.review.reviewId, s.review.status == .pending else { throw Studio2PublicFailure.refused }
        s.review.status = .withdrawn
    }

    func change(_ w: Studio2PublicChange) async throws {
        guard w.expectedRevision == s.release.revision else { throw Studio2PublicFailure.refused }
        if s.release.revision > 0 { s.history.insert(s.release, at: 0) }
        s.release = Studio2PublicRelease(revision: w.expectedRevision + 1, version: w.version, rollout: w.rollout,
                                         region: w.region, reason: w.reason, visible: w.rollout > 0,
                                         reviewId: w.reviewId, changedAt: Self.ms(Date()))
    }

    private func stopRelease(reason: String) {
        s.history.insert(s.release, at: 0)
        s.release.revision += 1
        s.release.rollout = 0
        s.release.visible = false
        s.release.reason = reason
        s.release.changedAt = Self.ms(Date())
    }

    // MARK: the states (same ids and samples as the HTML)

    private static let day: Int64 = 86_400_000
    private static func ms(_ d: Date) -> Int64 { Studio2PublicLogic.millis(d) }

    static func build(_ state: String, now: Date) -> Studio2PublicSnapshot {
        let t = ms(now)
        // An active permission with 22 days left, granted 8 days ago.
        var grant = Studio2PublicGrant(grantId: 7, status: .active, identityRegistered: true,
                                       appliedAt: t - 8 * day, expiresAt: t + 22 * day - 3_600_000)
        var review = Studio2PublicReview(reviewId: 12, grantId: 7, status: .approved, appliedAt: t - 2 * day)
        var release = Studio2PublicRelease.never
        var history: [Studio2PublicRelease] = []
        var live = true

        func noPass(_ status: Studio2PublicGrant.Status = .none, reason: String = "") {
            grant = status == .none ? .none(registered: true)
                : Studio2PublicGrant(grantId: 7, status: status, identityRegistered: true, reason: reason, appliedAt: t - day)
            review = .none
        }
        func out(version: Int = 3, rollout: Int = 10) {
            history = [Studio2PublicRelease(revision: 1, version: version, rollout: 1, region: "CN", reason: "第一次公开",
                                            visible: true, reviewId: 12, changedAt: t - 2 * day)]
            release = Studio2PublicRelease(revision: 2, version: version, rollout: rollout, region: "CN",
                                           reason: rollout == 0 ? "资格到期" : "反馈不错，多放一些",
                                           visible: rollout > 0, reviewId: 12, changedAt: t - day)
        }

        switch state {
        case "pass-none", "pass-ask": noPass()
        case "pass-id": noPass(); grant.identityRegistered = false
        case "pass-wait": noPass(.pending)
        case "pass-no": noPass(.rejected, reason: "你的上一个故事还有一处没改完。改好后再申请。")
        case "pass-back": noPass(.withdrawn)
        case "pass-soon":
            grant.appliedAt = t - 27 * day
            grant.expiresAt = t + 3 * day - 3_600_000
            out()
        case "pass-out":
            grant = Studio2PublicGrant(grantId: 7, status: .expired, identityRegistered: true,
                                       appliedAt: t - 32 * day, expiresAt: t - 2 * day)
            out(rollout: 0)
        case "pass-off":
            grant = Studio2PublicGrant(grantId: 7, status: .revoked, identityRegistered: true,
                                       reason: "有人举报故事用了没授权的照片，核实属实。", appliedAt: t - 10 * day, expiresAt: t + 20 * day)
            out(rollout: 0)
        case "pass-drop": out()
        case "check-none": review = .none
        case "check-wait": review = Studio2PublicReview(reviewId: 12, grantId: 7, status: .pending, appliedAt: t - day)
        case "check-no":
            review = Studio2PublicReview(reviewId: 12, grantId: 7, status: .rejected, reason: "第 2 章的照片里能看清路人的脸。", appliedAt: t - day)
        case "check-back": review = Studio2PublicReview(reviewId: 12, grantId: 7, status: .withdrawn, appliedAt: t - day)
        case "check-off":
            review = Studio2PublicReview(reviewId: 12, grantId: 7, status: .revoked, reason: "有人举报第 3 章的地址是真实住家。", appliedAt: t - day)
            out(rollout: 0)
        case "check-void":
            // Made with the previous permission (6): it cannot be used with permission 7.
            review = Studio2PublicReview(reviewId: 11, grantId: 6, status: .approved, appliedAt: t - 32 * day)
        case "not-live": live = false
        case "live", "more", "stop", "unknown", "changed": out()
        case "swap": out(version: 2)
        case "stopped":
            out(rollout: 0)
            release.reason = "要改故事"
        case "appeal-won":
            review = Studio2PublicReview(reviewId: 14, grantId: 7, status: .approved, appliedAt: t - day, appealOf: 13)
            out(rollout: 0)
            release.reason = "审核被收回"
        default: break
        }
        return Studio2PublicSnapshot(grant: grant, review: review, release: release, history: history, versionLive: live)
    }
}
#endif
