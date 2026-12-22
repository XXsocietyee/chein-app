#if DEBUG
import XCTest
@testable import Questify

final class StudioPublicPanelTests: XCTestCase {
    private typealias Model = StudioPublicPanelState
    private let submission = UUID()
    private let otherSubmission = UUID()
    private let work = UUID()
    private let digest = String(repeating: "a", count: 64)
    private let otherDigest = String(repeating: "b", count: 64)
    private let now = Date(timeIntervalSince1970: 1_700_000_000)
    private let applied: Int64 = 1_699_900_000_000
    private let expiry: Int64 = 1_702_492_000_000

    private func release(listed: Bool = true) -> StudioReleaseInfo {
        .init(submissionId: submission, digest: digest, revision: 3,
              listed: listed, runs: 12, completed: 7)
    }

    private func grant(
        _ status: StudioPublisherGrant.Status = .active,
        id: Int = 7,
        registered: Bool = true
    ) -> StudioPublisherGrant {
        let hasExpiry = [.active, .revoked, .expired].contains(status)
        return .init(grantId: status == .none ? 0 : id, status: status,
                     identityRegistered: registered, reason: "",
                     appliedAt: status == .none ? nil : applied,
                     expiresAt: hasExpiry ? expiry : nil)
    }

    private func review(
        _ status: StudioPublicReview.Status,
        id: Int = 11,
        grantId: Int = 7,
        submissionId: UUID? = nil,
        digest value: String? = nil,
        appliedAt: Int64? = nil,
        reason: String = "",
        appealOf: Int? = nil
    ) -> StudioPublicReview {
        .init(reviewId: status == .none ? 0 : id,
              submissionId: submissionId ?? submission, digest: value ?? digest,
              grantId: status == .none ? 0 : grantId, status: status,
              reason: reason, appliedAt: status == .none ? nil : (appliedAt ?? applied), appealOf: appealOf)
    }

    private func pointer(
        current: Bool = true,
        revision: Int = 4,
        rollout: Int = 10,
        region: String = "CN-310000",
        reviewId: Int = 11,
        reason: String = "首轮发布",
        workId: UUID? = nil,
        digest value: String? = nil,
        visible: Bool? = nil
    ) -> StudioPublicPointer {
        .init(workId: workId ?? work, revision: revision, version: 2, rollout: rollout,
              submissionId: current ? submission : otherSubmission,
              digest: value ?? (current ? digest : otherDigest), region: region,
              reason: reason, topicId: 41, activityId: 83, reviewId: reviewId,
              visible: visible ?? (rollout > 0))
    }

    private func state(
        _ status: StudioPublicReview.Status = .approved,
        listed: Bool = true,
        grant customGrant: StudioPublisherGrant? = nil,
        review customReview: StudioPublicReview? = nil,
        pointer customPointer: StudioPublicPointer? = nil
    ) -> Model {
        Model(info: release(listed: listed), grant: customGrant ?? grant(),
              review: customReview ?? review(status), pointer: customPointer ?? pointer())
    }

    private var authorized: Model.Draft {
        var draft = Model.Draft()
        draft.materials = true
        draft.privacy = true
        draft.reason = "调整公开范围"
        return draft
    }

    private func attempt(
        _ action: Model.Action,
        on model: Model,
        draft: Model.Draft? = nil,
        id: UUID = UUID()
    ) throws -> Model.Attempt {
        try XCTUnwrap(model.attempt(action, draft: draft ?? authorized,
                                    at: now, requestId: id))
    }

    func testFreshInvitationReadFollowsRevisionAndControlsPublishing() {
        let source = release(listed: false)
        let listed = StudioReleaseInfo(submissionId: submission, digest: digest,
                                       revision: 4, listed: true, runs: nil, completed: nil)
        let removed = StudioReleaseInfo(submissionId: submission, digest: digest,
                                        revision: 5, listed: false, runs: nil, completed: nil)
        let first = Model(info: listed, grant: grant(), review: review(.approved),
                          pointer: pointer(current: false))
        let next = Model(info: removed, grant: grant(), review: review(.approved),
                         pointer: pointer(current: false))
        XCTAssertTrue(first.matches(source, after: nil))
        XCTAssertTrue(first.allows(.publish, at: now))
        XCTAssertTrue(next.matches(source, after: listed))
        XCTAssertFalse(next.allows(.publish, at: now))
        XCTAssertFalse(first.matches(source, after: removed))
        XCTAssertFalse(state().matches(source, after: nil))
        for mismatch in [
            StudioReleaseInfo(submissionId: otherSubmission, digest: digest, revision: 3,
                              listed: false, runs: nil, completed: nil),
            StudioReleaseInfo(submissionId: submission, digest: otherDigest, revision: 3,
                              listed: false, runs: nil, completed: nil)
        ] {
            XCTAssertFalse(first.matches(mismatch, after: nil))
        }
    }

    func testVisiblePointerNeedsMatchingLiveApprovalAndCannotConfirmHiddenPublish() throws {
        XCTAssertTrue(state().matches(release(), after: nil))
        XCTAssertFalse(state(listed: false).matches(release(listed: false), after: nil))
        XCTAssertFalse(state(.revoked).matches(release(), after: nil))
        XCTAssertFalse(state(grant: grant(.expired)).matches(release(), after: nil))
        XCTAssertFalse(state(grant: grant(id: 8)).matches(release(), after: nil))
        XCTAssertFalse(state(pointer: pointer(reviewId: 12)).matches(release(), after: nil))
        var write = try attempt(.publish, on: state(pointer: pointer(current: false)))
        let hidden = pointer(revision: 5, rollout: 1, region: "CN",
                             reason: authorized.reason, visible: false)
        write.receipt = .pointer(hidden)
        XCTAssertTrue(state(pointer: hidden).valid)
        XCTAssertFalse(write.verified(by: state(pointer: hidden)))
    }

    func testDefinitiveRefusalDoesNotClassifyLostReceiptsAsFailures() {
        for code in [400, 403, 404, 409, 429] {
            XCTAssertNotNil(Model.refusal(APIError.businessCode(code)))
            XCTAssertNotNil(Model.refusal(APIError.httpStatus(code)))
        }
        XCTAssertNotNil(Model.refusal(APIError.businessCode(503)))
        XCTAssertNil(Model.refusal(APIError.httpStatus(503)))
        XCTAssertNil(Model.refusal(APIError.malformedResponse))
        XCTAssertNil(Model.refusal(URLError(.timedOut)))
    }

    func testDirectoryReasonRejectsPrivateContactAndMultilineBeforeWrite() {
        for reason in ["私信说明", "聊天记录", "微信号", "私聊", "甲\n乙"] {
            XCTAssertNil(Model.cleanReason(reason), reason)
        }
    }

    func testSnapshotRequiresMatchingReviewAndAcceptsAnotherPublishedVersion() {
        let previous = state(pointer: pointer(current: false))
        XCTAssertTrue(previous.valid)
        XCTAssertTrue(previous.allows(.publish, at: now))
        XCTAssertFalse(previous.allows(.remove, at: now))

        let wrongSubmission = review(.approved, submissionId: otherSubmission)
        XCTAssertFalse(state(review: wrongSubmission).valid)
        XCTAssertFalse(state(review: review(.approved, digest: otherDigest)).valid)
        XCTAssertFalse(state(pointer: pointer(digest: otherDigest)).valid)
        XCTAssertFalse(state(grant: grant(.active, id: 0)).valid)

        let invalid = StudioReleaseInfo(submissionId: submission, digest: digest,
                                        revision: -1, listed: true, runs: 1, completed: 2)
        let snapshot = Model(info: invalid, grant: grant(),
                             review: review(.approved), pointer: pointer())
        XCTAssertFalse(snapshot.valid)
        XCTAssertFalse(snapshot.allows(.publish, at: now))
        XCTAssertFalse(snapshot.allows(.remove, at: now))
    }

    func testApplicationEligibilityExhaustsReviewStatuses() {
        let eligible: [StudioPublicReview.Status] = [
            .none, .rejected, .withdrawn, .revoked, .invalidated
        ]
        for status in eligible {
            let model = state(status)
            XCTAssertTrue(model.allows(.apply, at: now), status.rawValue)
            XCTAssertFalse(model.allows(.withdraw, at: now), status.rawValue)
            XCTAssertFalse(model.allows(.revoke, at: now), status.rawValue)
            XCTAssertFalse(model.allows(.publish, at: now), status.rawValue)
        }
        XCTAssertFalse(state(.pending).allows(.apply, at: now))
        XCTAssertFalse(state(.approved).allows(.apply, at: now))
        XCTAssertTrue(state(.pending).allows(.withdraw, at: now))
        XCTAssertTrue(state(.approved).allows(.revoke, at: now))
    }

    func testApplicationRequiresTwoIndependentExplicitConsents() throws {
        let model = state(.rejected)
        var draft = Model.Draft()
        XCTAssertFalse(draft.materials)
        XCTAssertFalse(draft.privacy)
        let id = UUID()

        for (materials, privacy) in [(false, false), (true, false), (false, true)] {
            draft.materials = materials
            draft.privacy = privacy
            XCTAssertNil(model.attempt(.apply, draft: draft, at: now, requestId: id))
        }

        draft.materials = true
        draft.privacy = true
        let write = try attempt(.apply, on: model, draft: draft, id: id)
        guard case .apply(let payload) = write.route else {
            return XCTFail("申请必须使用 apply 路由")
        }
        XCTAssertEqual(payload.submissionId, submission)
        XCTAssertEqual(payload.digest, digest)
        XCTAssertEqual(payload.grantId, 7)
        XCTAssertEqual(payload.expectedReviewId, 11)
        XCTAssertTrue(payload.materialsAuthorized)
        XCTAssertTrue(payload.privacyAuthorized)
        XCTAssertEqual(payload.requestId, id)

        let initial = try attempt(.apply, on: state(.none))
        guard case .apply(let first) = initial.route else {
            return XCTFail("首次申请路由错误")
        }
        XCTAssertEqual(first.expectedReviewId, 0)
    }

    func testGrantExpiryRegistrationAndGrantBinding() {
        let boundary = StudioPublisherGrant.date(expiry)
        let before = boundary.addingTimeInterval(-0.001)
        XCTAssertTrue(state(.none).allows(.apply, at: before))
        XCTAssertFalse(state(.none).allows(.apply, at: boundary))
        XCTAssertTrue(state().allows(.publish, at: before))
        XCTAssertFalse(state().allows(.publish, at: boundary))

        let inactive: [StudioPublisherGrant.Status] = [
            .none, .pending, .rejected, .withdrawn, .revoked, .expired
        ]
        for status in inactive {
            let g = grant(status)
            XCTAssertFalse(state(.none, grant: g).allows(.apply, at: now))
            XCTAssertFalse(state(grant: g).allows(.publish, at: now))
        }

        let unregistered = grant(registered: false)
        XCTAssertFalse(state(.none, grant: unregistered).allows(.apply, at: now))
        XCTAssertFalse(state(grant: unregistered).allows(.publish, at: now))
        XCTAssertFalse(state(grant: grant(id: 8)).allows(.publish, at: now))
        XCTAssertFalse(state(listed: false).allows(.publish, at: now))
        XCTAssertTrue(state(.rejected, grant: grant(id: 8)).allows(.apply, at: now))
    }

    func testWithdrawalAndRevocationBindOriginalStatusAndNumber() throws {
        let cases: [(StudioPublicReview.Status, Model.Action, StudioPublicReview.Status)] = [
            (.pending, .withdraw, .withdrawn),
            (.approved, .revoke, .revoked)
        ]
        for (original, action, result) in cases {
            let model = state(original, grant: grant(.revoked))
            let id = UUID()
            var write = try attempt(action, on: model, id: id)
            guard case .withdraw(let payload) = write.route else {
                return XCTFail("撤回和撤销必须使用 withdraw 路由")
            }
            XCTAssertEqual(payload.submissionId, submission)
            XCTAssertEqual(payload.reviewId, 11)
            XCTAssertEqual(payload.expectedStatus, original)
            XCTAssertEqual(payload.requestId, id)
            XCTAssertFalse(write.warning.isEmpty)

            let returned = review(result)
            write.receipt = .review(returned)
            XCTAssertTrue(write.verified(by: state(grant: model.grant, review: returned)))
            XCTAssertFalse(write.verified(by: state(review: review(result, id: 12))))

            let wrongStatus = review(original)
            write.receipt = .review(wrongStatus)
            XCTAssertFalse(write.verified(by: state(review: wrongStatus)))

            let wrongGrant = review(result, grantId: 8)
            write.receipt = .review(wrongGrant)
            XCTAssertFalse(write.verified(by: state(review: wrongGrant)))

            let wrongTime = review(result, appliedAt: applied + 1)
            write.receipt = .review(wrongTime)
            XCTAssertFalse(write.verified(by: state(review: wrongTime)))
        }
        XCTAssertFalse(state(.pending).allows(.revoke, at: now))
        XCTAssertFalse(state(.approved).allows(.withdraw, at: now))
    }

    func testRegionAllowsOnlyNationwideOrSixASCIIDigits() {
        for value in ["CN", "CN-000000", "CN-310000", "CN-999999"] {
            XCTAssertTrue(Model.validRegion(value), value)
        }
        for value in ["", "cn", "CN-", "CN-12345", "CN-1234567", "CN-１２３４５６",
                      "CN-12a456", " CN", "CN-310000 ", "US-123456", "310000"] {
            XCTAssertFalse(Model.validRegion(value), value)
        }
    }

    func testReasonTrimmingScalarLimitAndLinkRejection() {
        XCTAssertEqual(Model.cleanReason("  灰度调整\n"), "灰度调整")
        XCTAssertEqual(Model.cleanReason("上"), "上")
        let limit = String(repeating: "城", count: 200)
        XCTAssertEqual(Model.cleanReason(limit), limit)
        XCTAssertNil(Model.cleanReason(limit + "瘾"))
        XCTAssertNil(Model.cleanReason(String(repeating: "e\u{301}", count: 101)))
        for reason in ["", " \n\t ", "见 https://example.com/path", "HTTP://EXAMPLE.COM",
                       "访问www.example.com", "查看 example.org", "mailto:test@example.com",
                       "自定义 questify://studio", "ｈｔｔｐｓ：／／example.com"] {
            XCTAssertNil(Model.cleanReason(reason), reason)
        }
    }

    func testPublishAndRollbackBindCurrentPointerAndApprovedVersion() throws {
        let model = state(pointer: pointer(current: false, revision: 18, reviewId: 5))
        let id = UUID()
        var draft = authorized
        draft.reason = "  回滚到已审版本  "
        draft.regional = true
        draft.code = "440100"

        for rollout in [1, 10, 25, 50, 100] {
            draft.rollout = rollout
            let write = try attempt(.publish, on: model, draft: draft, id: id)
            guard case .change(let payload) = write.route else {
                return XCTFail("上架必须使用 change 路由")
            }
            XCTAssertEqual(payload.submissionId, submission)
            XCTAssertEqual(payload.digest, digest)
            XCTAssertEqual(payload.expectedRevision, 18)
            XCTAssertEqual(payload.reviewId, 11)
            XCTAssertEqual(payload.rollout, rollout)
            XCTAssertEqual(payload.region, "CN-440100")
            XCTAssertEqual(payload.reason, "回滚到已审版本")
            XCTAssertEqual(payload.requestId, id)
        }

        for invalid in [-1, 0, 2, 20, 99, 101] {
            draft.rollout = invalid
            XCTAssertNil(model.attempt(.publish, draft: draft, at: now, requestId: id))
        }
        draft.rollout = 10
        draft.code = "12345"
        XCTAssertNil(model.attempt(.publish, draft: draft, at: now, requestId: id))
        draft.regional = false
        let national = try attempt(.publish, on: model, draft: draft)
        guard case .change(let payload) = national.route else {
            return XCTFail("全国上架路由错误")
        }
        XCTAssertEqual(payload.region, "CN")
    }

    func testRemovalPreservesPointerEvenWithoutActiveGrantOrApproval() throws {
        let old = pointer(revision: 8, rollout: 25, region: "CN-110000",
                          reviewId: 5, visible: false)
        let model = state(.revoked, listed: false, grant: grant(.expired), pointer: old)
        XCTAssertFalse(model.allows(.publish, at: now))
        XCTAssertTrue(model.allows(.remove, at: now))
        var draft = authorized
        draft.code = "错误地区"
        draft.regional = true
        draft.rollout = 100
        let id = UUID()
        var write = try attempt(.remove, on: model, draft: draft, id: id)
        guard case .change(let payload) = write.route else {
            return XCTFail("下架必须使用 change 路由")
        }
        XCTAssertEqual(payload.submissionId, submission)
        XCTAssertEqual(payload.digest, digest)
        XCTAssertEqual(payload.expectedRevision, 8)
        XCTAssertEqual(payload.region, old.region)
        XCTAssertEqual(payload.reviewId, old.reviewId)
        XCTAssertEqual(payload.rollout, 0)
        XCTAssertEqual(payload.requestId, id)

        let removed = pointer(revision: 9, rollout: 0, region: old.region,
                              reviewId: 5, reason: draft.reason, visible: false)
        write.receipt = .pointer(removed)
        let read = state(.revoked, listed: false, grant: grant(.expired), pointer: removed)
        XCTAssertTrue(write.verified(by: read))
        XCTAssertFalse(read.allows(.remove, at: now))
        XCTAssertFalse(state(pointer: pointer(current: false)).allows(.remove, at: now))
    }

    func testBothPointerChangesRequireReason() {
        let model = state()
        for action in [Model.Action.publish, .remove] {
            for reason in [" ", "https://example.com", String(repeating: "字", count: 201)] {
                var draft = authorized
                draft.reason = reason
                XCTAssertNil(model.attempt(action, draft: draft, at: now, requestId: UUID()))
            }
        }
    }

    func testReviewReceiptMustMatchIndependentReadAndExpectedTransition() throws {
        let model = state(.rejected)
        var write = try attempt(.apply, on: model)
        let pending = review(.pending, id: 12)
        XCTAssertFalse(write.verified(by: state(review: pending)))

        write.receipt = .review(pending)
        XCTAssertTrue(write.verified(by: state(review: pending)))
        XCTAssertFalse(write.verified(by: state(review: review(.approved, id: 12))))
        XCTAssertFalse(write.verified(by: state(review: review(.pending, id: 13))))

        for invalid in [review(.pending, id: 11), review(.pending, id: 12, grantId: 8),
                        review(.approved, id: 12), review(.pending, id: 12, digest: otherDigest)] {
            write.receipt = .review(invalid)
            XCTAssertFalse(write.verified(by: state(review: invalid)))
        }
        write.receipt = .pointer(pointer())
        XCTAssertFalse(write.verified(by: state(review: pending)))
    }

    func testAppealParentComesFromTheServerAndRemainsBoundToTheReview() throws {
        let hidden = pointer(visible: false)
        let prior = state(.rejected, pointer: hidden)
        var apply = try attempt(.apply, on: prior)
        let pending = review(.pending, id: 12, appealOf: 11)
        let active = state(review: pending, pointer: hidden)
        apply.receipt = .review(pending)
        XCTAssertTrue(apply.verified(by: active))
        let wrong = review(.pending, id: 12, appealOf: 10)
        XCTAssertFalse(apply.verified(by: state(review: wrong, pointer: hidden)))
        apply.receipt = .review(wrong)
        XCTAssertFalse(apply.verified(by: state(review: wrong, pointer: hidden)))

        var withdraw = try attempt(.withdraw, on: active)
        let withdrawn = review(.withdrawn, id: 12, appealOf: 11)
        withdraw.receipt = .review(withdrawn)
        let stopped = state(review: withdrawn, pointer: hidden)
        XCTAssertTrue(withdraw.verified(by: stopped))
        for original in [nil, 10] as [Int?] {
            let altered = review(.withdrawn, id: 12, appealOf: original)
            let changed = state(review: altered, pointer: hidden)
            withdraw.receipt = .review(altered)
            XCTAssertFalse(withdraw.verified(by: changed))
            XCTAssertFalse(changed.matches(release(), after: release(), priorReview: pending))
        }
        // Withdrawing a pending appeal is not a new manual decision.
        var retry = try attempt(.apply, on: stopped)
        let next = review(.pending, id: 13, appealOf: 11)
        retry.receipt = .review(next)
        XCTAssertTrue(retry.verified(by: state(review: next, pointer: hidden)))
        let rejected = state(review: review(.rejected, id: 13, appealOf: 11), pointer: hidden)
        XCTAssertEqual(rejected.possibleAppeal, 13)
        XCTAssertNil(state(.withdrawn).possibleAppeal)
        XCTAssertNil(state(.rejected, grant: grant(id: 8)).possibleAppeal)
        var authorRevoke = try attempt(.apply, on: state(.revoked, pointer: hidden))
        let ordinary = review(.pending, id: 12)
        authorRevoke.receipt = .review(ordinary)
        XCTAssertTrue(authorRevoke.verified(by: state(review: ordinary, pointer: hidden)))
    }

    func testApprovedAppealLeavesOldListingHiddenUntilAuthorUsesTheNewApproval() throws {
        let approved = review(.approved, id: 12, appealOf: 11)
        let old = pointer(reviewId: 11, visible: false)
        let model = state(review: approved, pointer: old)
        XCTAssertTrue(model.matches(release(), after: nil, priorReview: review(.pending, id: 12, appealOf: 11)))
        XCTAssertTrue(model.needsRelistingAfterAppeal)
        XCTAssertFalse(state(review: approved, pointer: pointer(reviewId: 11)).matches(release(), after: nil))
        XCTAssertFalse(state(listed: false, review: approved, pointer: old).allows(.publish, at: now))
        XCTAssertFalse(state(grant: grant(id: 8), review: approved, pointer: old).allows(.publish, at: now))
        var publish = try attempt(.publish, on: model)
        guard case .change(let request) = publish.route else { return XCTFail("Expected an explicit listing") }
        XCTAssertEqual(request.reviewId, 12)
        XCTAssertEqual(request.expectedRevision, old.revision)
        let visible = pointer(revision: 5, rollout: 1, region: "CN", reviewId: 12, reason: authorized.reason)
        publish.receipt = .pointer(visible)
        let confirmed = state(review: approved, pointer: visible)
        XCTAssertTrue(publish.verified(by: confirmed))
        XCTAssertFalse(confirmed.needsRelistingAfterAppeal)
        XCTAssertFalse(publish.verified(by: state(review: review(.approved, id: 12), pointer: visible)))
    }

    func testRehearsalWireAllowsLegacyAbsenceAndValidatesEveryHistoryEntry() throws {
        func decode(_ extra: String) throws -> StudioPublicPointer {
            let json = """
            {"workId":"\(work)","submissionId":"\(submission)","digest":"\(digest)",
             "revision":4,"version":2,"rollout":10,"region":"CN-310000","reason":"首轮发布",
             "topicId":41,"activityId":83,"reviewId":11,"visible":true\(extra)}
            """
            return try JSONDecoder().decode(StudioPublicPointer.self, from: Data(json.utf8))
        }
        let legacy = try decode("")
        XCTAssertEqual(legacy, pointer())
        XCTAssertEqual(try decode(#","rehearsal":null"#), legacy)
        XCTAssertThrowsError(try decode(#","rehearsal":{"revision":4}"#))
        let checked = try decode(#","rehearsal":{"revision":4,"scenes":24,"paths":4,"visits":80,"turns":88,"cooperative":8,"kitBoards":24}"#)
        let walk = try XCTUnwrap(checked.rehearsal)
        XCTAssertEqual(walk, .init(revision: 4, scenes: 24, paths: 4, visits: 80,
                                   turns: 88, cooperative: 8, kitBoards: 24))
        XCTAssertTrue(state(pointer: checked).matches(release(), after: nil))
        let removed = pointer(revision: 5, rollout: 0)
        let history = StudioDirectoryHistory(items: [removed, checked, pointer(revision: 3)], nextBeforeRevision: nil)
        XCTAssertTrue(history.matches(workId: work, before: nil))
        var swapped = pointer(revision: 3)
        swapped.rehearsal = checked.rehearsal
        let invalid = StudioDirectoryHistory(items: [checked, swapped], nextBeforeRevision: nil)
        XCTAssertFalse(invalid.matches(workId: work, before: nil))
        XCTAssertFalse(state(pointer: legacy).matches(release(), after: release(), priorPointer: checked))
        XCTAssertFalse(state(pointer: checked).matches(release(), after: release(), priorPointer: legacy))
    }

    func testRehearsalBoundsCannotOverflowOrDoubleCountScenes() {
        func valid(scenes: Int = 24, paths: Int = 4, visits: Int = 80, turns: Int = 88,
                   cooperative: Int = 8, kit: Int = 24, rollout: Int = 10) -> Bool {
            var p = pointer(rollout: rollout, visible: false)
            p.rehearsal = .init(revision: p.revision, scenes: scenes, paths: paths, visits: visits,
                                turns: turns, cooperative: cooperative, kitBoards: kit)
            return p.valid
        }
        XCTAssertTrue(valid())
        XCTAssertTrue(valid(scenes: 1, paths: 1, visits: 1, turns: 1, cooperative: 0, kit: 1))
        XCTAssertTrue(valid(scenes: 128, paths: 16, visits: 2048, turns: 2048, cooperative: 0, kit: 0))
        XCTAssertFalse(valid(rollout: 0))
        for n in [Int.min, 0, 129, Int.max] { XCTAssertFalse(valid(scenes: n)) }
        for n in [Int.min, 0, 3, 32, Int.max] { XCTAssertFalse(valid(paths: n)) }
        XCTAssertFalse(valid(visits: 23, turns: 31, kit: 1))
        XCTAssertFalse(valid(visits: 97, turns: 105))
        XCTAssertFalse(valid(visits: .max, turns: .max))
        XCTAssertFalse(valid(turns: 87))
        XCTAssertFalse(valid(turns: 79, cooperative: -1))
        XCTAssertFalse(valid(cooperative: .max))
        XCTAssertFalse(valid(kit: -1))
        XCTAssertFalse(valid(kit: 73))
        XCTAssertFalse(valid(kit: .max))
    }

    func testRehearsalBindsReceiptRefreshAndRetryToThePublicationRevision() throws {
        let previous = pointer(current: false)
        var write = try attempt(.publish, on: state(pointer: previous))
        var next = pointer(revision: 5, rollout: 1, region: "CN", reason: authorized.reason)
        next.rehearsal = .init(revision: 5, scenes: 3, paths: 2, visits: 4, turns: 5, cooperative: 1, kitBoards: 1)
        write.receipt = .pointer(next)
        let read = state(pointer: next)
        XCTAssertTrue(read.matches(release(), after: release(), priorPointer: previous))
        XCTAssertTrue(write.verified(by: read))
        var swapped = next
        swapped.rehearsal = .init(revision: 5, scenes: 3, paths: 2, visits: 4, turns: 5, cooperative: 1, kitBoards: 0)
        XCTAssertTrue(swapped.valid)
        XCTAssertFalse(write.verified(by: state(pointer: swapped)))
        XCTAssertFalse(state(pointer: swapped).matches(release(), after: release(), priorPointer: next))
        let removal = try attempt(.remove, on: read)
        XCTAssertFalse(removal.canSend(over: state(pointer: swapped), at: now))
        let removed = pointer(revision: 6, rollout: 0)
        XCTAssertTrue(state(pointer: removed).matches(release(), after: release(), priorPointer: next))
        XCTAssertFalse(read.matches(release(), after: release(), priorPointer: removed))
        var relisted = pointer(current: false, revision: 7)
        relisted.rehearsal = .init(revision: 7, scenes: 2, paths: 1, visits: 2, turns: 2, cooperative: 0, kitBoards: 2)
        XCTAssertTrue(state(pointer: relisted).matches(release(), after: release(), priorPointer: removed))
    }

    func testPointerReceiptRejectsConcurrentUpdatesAndWrongParameters() throws {
        let model = state(pointer: pointer(current: false))
        var draft = authorized
        draft.rollout = 25
        let reason = draft.reason
        var write = try attempt(.publish, on: model, draft: draft)
        let returned = pointer(revision: 5, rollout: 25, region: "CN", reason: reason)
        write.receipt = .pointer(returned)
        XCTAssertTrue(write.verified(by: state(pointer: returned)))

        let subsequent = pointer(revision: 6, rollout: 25, region: "CN", reason: reason)
        XCTAssertFalse(write.verified(by: state(pointer: subsequent)))
        let differentVisibility = pointer(revision: 5, rollout: 25, region: "CN",
                                          reason: reason, visible: false)
        XCTAssertFalse(write.verified(by: state(pointer: differentVisibility)))

        let invalid = [
            subsequent,
            pointer(revision: 4, rollout: 25, region: "CN", reason: reason),
            pointer(revision: 5, rollout: 10, region: "CN", reason: reason),
            pointer(revision: 5, rollout: 25, region: "CN-310000", reason: reason),
            pointer(revision: 5, rollout: 25, region: "CN", reviewId: 12, reason: reason),
            pointer(revision: 5, rollout: 25, region: "CN", reason: "其他操作"),
            pointer(revision: 5, rollout: 25, region: "CN", reason: reason, workId: UUID()),
            pointer(current: false, revision: 5, rollout: 25, region: "CN", reason: reason)
        ]
        for value in invalid {
            write.receipt = .pointer(value)
            XCTAssertFalse(write.verified(by: state(pointer: value)))
        }
    }

    func testUnknownResultRetainsImmutablePayloadAndRequestID() throws {
        let base = state()
        let id = UUID()
        var draft = authorized
        draft.rollout = 50
        draft.regional = true
        draft.code = "510100"
        var write = try attempt(.publish, on: base, draft: draft, id: id)
        guard case .change(let original) = write.route else {
            return XCTFail("缺少原始变更请求")
        }

        draft.rollout = 1
        draft.reason = "另一次操作"
        draft.code = "110000"
        XCTAssertTrue(write.canSend(over: nil, at: now))
        XCTAssertTrue(write.canSend(over: base, at: now))
        guard case .change(let retry) = write.route else {
            return XCTFail("重试丢失原始路由")
        }
        XCTAssertEqual(retry, original)
        XCTAssertEqual(retry.requestId, id)
        XCTAssertEqual(retry.rollout, 50)
        XCTAssertEqual(retry.region, "CN-510100")
        XCTAssertNotEqual(retry.reason, draft.reason)

        XCTAssertFalse(write.canSend(over: state(pointer: pointer(revision: 5)), at: now))
        XCTAssertFalse(write.canSend(over: state(.revoked), at: now))
        XCTAssertFalse(write.canSend(over: state(grant: grant(id: 8)), at: now))
        XCTAssertFalse(write.canSend(over: state(listed: false), at: now))
        XCTAssertFalse(write.canSend(over: nil, at: StudioPublisherGrant.date(expiry)))

        write.receipt = .pointer(pointer())
        XCTAssertFalse(write.canSend(over: base, at: now))
    }

    func testReviewRetryCannotOverwriteNewReviewOrGrant() throws {
        let base = state(.rejected)
        let id = UUID()
        let apply = try attempt(.apply, on: base, id: id)
        XCTAssertTrue(apply.canSend(over: base, at: now))
        XCTAssertFalse(apply.canSend(over: state(.pending), at: now))
        XCTAssertFalse(apply.canSend(over: state(.rejected, grant: grant(id: 8)), at: now))
        XCTAssertFalse(apply.canSend(over: state(review: review(.rejected, id: 12)), at: now))
        guard case .apply(let payload) = apply.route else {
            return XCTFail("申请重试缺少原始参数")
        }
        XCTAssertEqual(payload.requestId, id)

        let withdraw = try attempt(.withdraw, on: state(.pending))
        XCTAssertTrue(withdraw.canSend(over: state(.pending, grant: grant(.revoked)), at: now))
        XCTAssertFalse(withdraw.canSend(over: state(.approved), at: now))
        XCTAssertFalse(withdraw.canSend(over: state(review: review(.pending, id: 12)), at: now))
    }

    func testRemovalRetryIsIndependentOfGrantButBoundToPointer() throws {
        let write = try attempt(.remove, on: state())
        XCTAssertTrue(write.canSend(over: state(.revoked, grant: grant(.expired)), at: now))
        XCTAssertTrue(write.canSend(over: nil, at: StudioPublisherGrant.date(expiry)))
        XCTAssertFalse(write.canSend(over: state(pointer: pointer(revision: 5)), at: now))
        XCTAssertFalse(write.canSend(over: state(pointer: pointer(reviewId: 12)), at: now))
        XCTAssertFalse(write.canSend(over: state(pointer: pointer(region: "CN")), at: now))
        XCTAssertFalse(write.canSend(over: state(pointer: pointer(current: false)), at: now))
        XCTAssertFalse(write.canSend(over: state(pointer: pointer(rollout: 0)), at: now))
    }
}
#endif
