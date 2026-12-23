import Foundation
import XCTest
@testable import QuestifyCore

/// Production lock for the writes of the pages already merged: a definite answer to the first send releases the lock;
/// an unclear one keeps it, also after a restart, until a read shows the result. A write without such a read stays
/// locked. Cancel, end topic, dissolve and owner transfer stay locked after any answer.
@MainActor final class ClubGovernanceMergedPagesLockTests: XCTestCase {
    typealias ProductionAccess = ClubGovernanceLockReleaseTests.ProductionAccess

    private func directory() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    private func coordinator(_ access: ProductionAccess, _ url: URL) -> ClubGovernanceCoordinator {
        ClubGovernanceCoordinator(access: access, journal: ClubGovernanceFileIntentStore(directory: url.appendingPathComponent("journal")),
                                  seriesRequests: ClubSeriesOriginalRequestFileStore(directory: url.appendingPathComponent("series")))
    }

    private func send(_ coordinator: ClubGovernanceCoordinator, _ command: ClubGovernanceCommand) async throws -> ClubGovernanceValue {
        let review = try await coordinator.prepare(command)
        return try await coordinator.confirm(review)
    }

    private func json(_ text: String) -> ClubGovernanceValue {
        (try? JSONDecoder().decode(ClubGovernanceValue.self, from: Data(text.utf8))) ?? .null
    }

    // MARK: shared cases

    private func assertTwoSendsOneAfterTheOther(_ operation: ClubGovernanceMutation, file: StaticString = #filePath, line: UInt = #line) async throws {
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(operation)
        let coordinator = coordinator(access, url), identity = try XCTUnwrap(access.identity)
        _ = try await send(coordinator, command)
        XCTAssertEqual(coordinator.state, .acknowledged, file: file, line: line)
        XCTAssertFalse(coordinator.isLocked(command, identity: identity), file: file, line: line)
        XCTAssertFalse(self.coordinator(access, url).isLocked(command, identity: identity), file: file, line: line)
        _ = try await send(coordinator, try ClubGovernanceFixtures.command(operation))
        XCTAssertEqual(access.sent.count, 2, file: file, line: line)
    }

    private func assertRefusalCorrectedAndSent(_ operation: ClubGovernanceMutation, _ failure: ClubGovernanceFailure,
                                               file: StaticString = #filePath, line: UInt = #line) async throws {
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(operation)
        let coordinator = coordinator(access, url), identity = try XCTUnwrap(access.identity)
        access.writeFailure = failure
        do { _ = try await send(coordinator, command); XCTFail(file: file, line: line) } catch {
            XCTAssertEqual(error as? ClubGovernanceFailure, failure, file: file, line: line)
        }
        XCTAssertFalse(coordinator.isLocked(command, identity: identity), file: file, line: line)
        access.writeFailure = nil
        _ = try await send(coordinator, try ClubGovernanceFixtures.command(operation))
        XCTAssertEqual(access.sent.count, 2, file: file, line: line)
        XCTAssertEqual(coordinator.state, .acknowledged, file: file, line: line)
    }

    /// Returns the coordinator restarted on the same directory, still locked.
    @discardableResult
    private func assertUnclearStaysLocked(_ operation: ClubGovernanceMutation, file: StaticString = #filePath, line: UInt = #line) async throws
        -> (ProductionAccess, ClubGovernanceCoordinator, ClubGovernanceCommand) {
        let failures: [ClubGovernanceFailure] = [.unknown(message: nil), .rejected(code: 408, message: nil),
                                                 .rejected(code: 500, message: nil), .rejected(code: nil, message: nil)]
        var last: (ProductionAccess, ClubGovernanceCoordinator, ClubGovernanceCommand)?
        for failure in failures {
            let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(operation)
            let coordinator = coordinator(access, url), identity = try XCTUnwrap(access.identity)
            access.writeFailure = failure
            do { _ = try await send(coordinator, command); XCTFail(file: file, line: line) } catch {}
            XCTAssertEqual(coordinator.state, .unknown, "\(failure)", file: file, line: line)
            XCTAssertTrue(coordinator.isLocked(command, identity: identity), "\(failure)", file: file, line: line)
            let restarted = self.coordinator(access, url)
            XCTAssertTrue(restarted.isLocked(command, identity: identity), "\(failure)", file: file, line: line)
            do { _ = try await restarted.prepare(command); XCTFail(file: file, line: line) } catch {
                XCTAssertEqual(error as? ClubGovernanceFailure, .outcomeLocked, file: file, line: line)
            }
            XCTAssertEqual(access.sent.count, 1, file: file, line: line)
            access.writeFailure = nil
            last = (access, restarted, command)
        }
        return try XCTUnwrap(last, file: file, line: line)
    }

    // MARK: sendNotification

    func testNotificationTwoSendsOneAfterTheOther() async throws { try await assertTwoSendsOneAfterTheOther(.sendNotification) }
    func testNotificationRefusalCorrectedAndSent() async throws {
        try await assertRefusalCorrectedAndSent(.sendNotification, .rejected(code: 400, message: "通知标题不合法"))
    }
    /// The campaign exists before `dispatch`, and dispatch can still answer 409: nobody may be notified twice.
    func testNotificationConflictKeepsTheLock() async throws {
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.sendNotification)
        let coordinator = coordinator(access, url)
        access.writeFailure = .conflict(message: "通知任务汇总回执缺失，请刷新后重试")
        do { _ = try await send(coordinator, command); XCTFail() } catch {}
        XCTAssertEqual(coordinator.state, .unknown)
        XCTAssertTrue(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
        XCTAssertFalse(ClubGovernanceCoordinator.isDefinite(.conflict(message: nil), for: .sendNotification))
    }
    /// Without a stored original (a store not configured, or a lock from an older build) nothing is sent again.
    func testNotificationUnclearWithoutAStoredOriginalStaysLocked() async throws {
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.sendNotification)
        let coordinator = ClubGovernanceCoordinator(access: access,
            journal: ClubGovernanceFileIntentStore(directory: url.appendingPathComponent("journal")))
        access.writeFailure = .unknown(message: nil)
        do { _ = try await send(coordinator, command); XCTFail() } catch {}
        access.writeFailure = nil
        let settlement = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .unknown)
        XCTAssertTrue(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
        XCTAssertEqual(access.sent.count, 1)
    }
    /// 查看结果 sends the stored notice exactly as first sent, also when the form was changed since, and after a restart.
    func testNotificationCheckResultSendsTheFirstNoticeAgain() async throws {
        let (access, restarted, first) = try await assertUnclearStaysLocked(.sendNotification)
        let identity = try XCTUnwrap(access.identity)
        var draft = ClubGovernanceFormDraft(operation: .sendNotification, scope: ClubGovernanceFixtures.scope)
        draft.text["title"] = "Changed title"; draft.text["content"] = "Changed content"
        let changed = try draft.command()
        let settlement = await restarted.settleUnconfirmed(changed)
        XCTAssertEqual(settlement, .applied(ownRequest: false))
        XCTAssertEqual(access.sent.count, 2)
        XCTAssertEqual(access.sent[1].fields, first.fields)
        XCTAssertEqual(access.sent[1].fields["requestId"], first.fields["requestId"])
        XCTAssertNotNil(restarted.settledReceipt)
        XCTAssertFalse(restarted.isLocked(first, identity: identity))
    }
    func testNotificationCheckResultNeverSendsForAnotherAccount() async throws {
        let (access, restarted, command) = try await assertUnclearStaysLocked(.sendNotification)
        access.identity = .init(accountID: 702, epoch: 1)
        let settlement = await restarted.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .unknown)
        XCTAssertEqual(access.sent.count, 1)
        access.identity = .init(accountID: 701, epoch: 1)
        XCTAssertTrue(restarted.isLocked(command, identity: try XCTUnwrap(access.identity)))
    }
    func testNotificationConflictOrRefusalOnTheResendKeepsTheLock() async throws {
        for failure: ClubGovernanceFailure in [.conflict(message: "requestId 已用于不同通知内容"), .rejected(code: 400, message: "通知标题不合法"),
                                               .rejected(code: 500, message: "单次通知最多 500 人，请缩小受众"), .unknown(message: nil)] {
            let (access, restarted, command) = try await assertUnclearStaysLocked(.sendNotification)
            access.writeFailure = failure
            let settlement = await restarted.settleUnconfirmed(command)
            XCTAssertEqual(settlement, .unknown, "\(failure)")
            XCTAssertEqual(access.sent.count, 2, "\(failure)")
            XCTAssertTrue(restarted.isLocked(command, identity: try XCTUnwrap(access.identity)), "\(failure)")
            XCTAssertNil(restarted.settledReceipt)
        }
    }

    // MARK: retryNotification

    func testRetryTwoSendsOneAfterTheOther() async throws { try await assertTwoSendsOneAfterTheOther(.retryNotification) }
    func testRetryRefusalCorrectedAndSent() async throws {
        try await assertRefusalCorrectedAndSent(.retryNotification, .conflict(message: "通知 delivery 状态不一致"))
    }
    func testRetryUnclearIsReleasedByTheCampaignStatus() async throws {
        let (access, restarted, command) = try await assertUnclearStaysLocked(.retryNotification)
        access.inner.readFailure = .unknown(message: nil)
        let unread = await restarted.settleUnconfirmed(command)
        XCTAssertEqual(unread, .unknown)
        XCTAssertTrue(restarted.isLocked(command, identity: try XCTUnwrap(access.identity)))
        access.inner.readFailure = nil
        let settlement = await restarted.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .current(changed: false))
        XCTAssertFalse(restarted.isLocked(command, identity: try XCTUnwrap(access.identity)))
        XCTAssertEqual(access.sent.count, 1)
    }

    // MARK: issueGroupCode

    func testGroupCodeTwoIssuesOneAfterTheOther() async throws { try await assertTwoSendsOneAfterTheOther(.issueGroupCode) }
    func testGroupCodeRefusalCorrectedAndIssued() async throws {
        try await assertRefusalCorrectedAndSent(.issueGroupCode, .rejected(code: 403, message: "您没有该场次的团码核销权限"))
    }
    /// Issuing stores nothing on the server: no answer, a 500 and a 408 release too, also on a restarted app.
    func testGroupCodeEveryAnswerReleases() async throws {
        let failures: [ClubGovernanceFailure] = [.unknown(message: nil), .rejected(code: 408, message: nil),
                                                 .rejected(code: 500, message: "团码二维码生成失败，请稍后重试"), .rejected(code: nil, message: nil),
                                                 .conflict(message: nil)]
        for failure in failures {
            let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.issueGroupCode)
            let coordinator = coordinator(access, url), identity = try XCTUnwrap(access.identity)
            access.writeFailure = failure
            do { _ = try await send(coordinator, command); XCTFail() } catch {}
            XCTAssertFalse(coordinator.isLocked(command, identity: identity), "\(failure)")
            XCTAssertFalse(self.coordinator(access, url).isLocked(command, identity: identity), "\(failure)")
            access.writeFailure = nil
            _ = try await send(coordinator, command)
            XCTAssertEqual(access.sent.count, 2, "\(failure)")
        }
        XCTAssertTrue(ClubGovernanceCoordinator.releasedOnAnyAnswer == [.issueGroupCode])
    }
    /// A lock left by an older build: 查看结果 releases it without a read.
    func testGroupCodeOldLockIsReleasedWithoutARead() async throws {
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.issueGroupCode)
        let identity = try XCTUnwrap(access.identity)
        let journal = ClubGovernanceFileIntentStore(directory: url.appendingPathComponent("journal"))
        try await journal.reserve("\(access.journalRealm)|701|issueGroupCode|activityId=101&clubId=81")
        let coordinator = coordinator(access, url)
        XCTAssertTrue(coordinator.isLocked(command, identity: identity))
        let settlement = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .current(changed: false))
        XCTAssertFalse(coordinator.isLocked(command, identity: identity))
        XCTAssertTrue(access.sent.isEmpty)
    }

    // MARK: hostApply

    func testHostApplyTwoSendsOneAfterTheOther() async throws { try await assertTwoSendsOneAfterTheOther(.hostApply) }
    func testHostApplyRefusalCorrectedAndSent() async throws {
        try await assertRefusalCorrectedAndSent(.hostApply, .rejected(code: 403, message: "资质图片不属于当前账号，请重新上传"))
    }
    /// Review: "club" is applied at once; any other role, or no read, releases only once the first send is more than
    /// 60 seconds old.
    func testHostApplyUnclearIsReleasedAfterSixtySeconds() async throws {
        var clock = Date(timeIntervalSince1970: 1_800_000_000)
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.hostApply)
        let identity = try XCTUnwrap(access.identity)
        let coordinator = ClubGovernanceCoordinator(access: access,
            journal: ClubGovernanceFileIntentStore(directory: url.appendingPathComponent("journal")), now: { clock })
        access.writeFailure = .unknown(message: nil)
        do { _ = try await send(coordinator, command); XCTFail() } catch {}
        XCTAssertTrue(coordinator.isLocked(command, identity: identity))
        clock += 10
        let early = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(early, .unknown)
        XCTAssertTrue(coordinator.isLocked(command, identity: identity))
        clock += 51
        let late = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(late, .current(changed: false))
        XCTAssertFalse(coordinator.isLocked(command, identity: identity))
        XCTAssertEqual(access.sent.count, 1)
    }
    func testHostApplyUnclearIsReleasedAtOnceByTheClubRole() async throws {
        let clock = Date(timeIntervalSince1970: 1_800_000_000)
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.hostApply)
        let coordinator = ClubGovernanceCoordinator(access: access,
            journal: ClubGovernanceFileIntentStore(directory: url.appendingPathComponent("journal")), now: { clock })
        access.writeFailure = .unknown(message: nil)
        do { _ = try await send(coordinator, command); XCTFail() } catch {}
        access.inner.overrideValue[.hostStatus] = json(#"{"registered":true,"accountRole":"club","accountID":702}"#)
        let other = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(other, .unknown, "another account's status")
        access.inner.overrideValue[.hostStatus] = json(#"{"registered":true,"accountRole":"club","accountID":701}"#)
        let settlement = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .applied(ownRequest: true))
        XCTAssertFalse(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
    }
    /// After a restart the send time is gone: the lock counts as old, even without a status read.
    func testHostApplyUnclearAfterARestartCountsAsOld() async throws {
        let (access, restarted, command) = try await assertUnclearStaysLocked(.hostApply)
        access.inner.readFailure = .unknown(message: nil)
        let settlement = await restarted.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .current(changed: false))
        XCTAssertFalse(restarted.isLocked(command, identity: try XCTUnwrap(access.identity)))
        XCTAssertEqual(access.sent.count, 1)
    }
    /// The server's refusal inside the write's transaction (code 500, a Chinese sentence) answers the first send.
    func testInTransactionRefusalReleasesBanUnbanAppealAndHostApply() async throws {
        for operation in [ClubGovernanceMutation.ban, .unban, .appeal, .hostApply] {
            try await assertRefusalCorrectedAndSent(operation, .rejected(code: 500, message: "目标账号不是本俱乐部正常成员"))
        }
        for operation in [ClubGovernanceMutation.saveCustomer, .retryNotification, .sendNotification] {
            XCTAssertFalse(ClubGovernanceCoordinator.transactionRefusalOperations.contains(operation), "\(operation)")
            XCTAssertFalse(ClubGovernanceCoordinator.isDefinite(.rejected(code: 500, message: "这位客户没有在本俱乐部的成交记录"), for: operation), "\(operation)")
        }
        XCTAssertFalse(ClubGovernanceCoordinator.isDefinite(.rejected(code: 500, message: "Could not commit JDBC transaction"), for: .ban))
    }

    // MARK: ban

    func testBanTwoBansOneAfterTheOther() async throws { try await assertTwoSendsOneAfterTheOther(.ban) }
    func testBanRefusalCorrectedAndSent() async throws {
        try await assertRefusalCorrectedAndSent(.ban, .conflict(message: "该成员已在有效封禁期内"))
    }
    func testBanUnclearIsReleasedByTheBanList() async throws {
        let (access, restarted, command) = try await assertUnclearStaysLocked(.ban)
        let identity = try XCTUnwrap(access.identity)
        access.inner.readFailure = .unknown(message: nil)
        let unread = await restarted.settleUnconfirmed(command)
        XCTAssertEqual(unread, .unknown)
        XCTAssertTrue(restarted.isLocked(command, identity: identity))
        access.inner.readFailure = nil
        // The fixture list holds an active ban for member 704: the ban arrived.
        let settlement = await restarted.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .applied(ownRequest: true))
        XCTAssertFalse(restarted.isLocked(command, identity: identity))
        XCTAssertEqual(access.sent.count, 1)
    }
    func testBanUnclearWithoutAnActiveBanIsReleasedToo() async throws {
        let (access, restarted, command) = try await assertUnclearStaysLocked(.ban)
        access.inner.overrideValue[.bans] = .array([])
        let settlement = await restarted.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .current(changed: false))
        XCTAssertFalse(restarted.isLocked(command, identity: try XCTUnwrap(access.identity)))
    }

    // MARK: unban

    func testUnbanTwoSendsOneAfterTheOther() async throws { try await assertTwoSendsOneAfterTheOther(.unban) }
    func testUnbanRefusalCorrectedAndSent() async throws {
        try await assertRefusalCorrectedAndSent(.unban, .conflict(message: "封禁状态已变化，请刷新"))
    }
    func testUnbanUnclearIsReleasedByTheBanList() async throws {
        let (access, restarted, command) = try await assertUnclearStaysLocked(.unban)
        let identity = try XCTUnwrap(access.identity)
        // Still active with the sent version.
        let same = await restarted.settleUnconfirmed(command)
        XCTAssertEqual(same, .current(changed: false))
        XCTAssertFalse(restarted.isLocked(command, identity: identity))
    }
    /// The ban isn't in the list at all: released and the list shown, without saying it was lifted.
    func testUnbanUnclearWithoutTheRowIsReleasedAsChanged() async throws {
        let (access, restarted, command) = try await assertUnclearStaysLocked(.unban)
        access.inner.overrideValue[.bans] = .array([])
        let settlement = await restarted.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .current(changed: true))
        XCTAssertFalse(restarted.isLocked(command, identity: try XCTUnwrap(access.identity)))
    }
    func testUnbanUnclearFoundUnbannedIsApplied() async throws {
        let (access, restarted, command) = try await assertUnclearStaysLocked(.unban)
        access.inner.overrideValue[.bans] = json(#"[{"id":161,"clubId":81,"targetMemberId":704,"targetNickname":"Fixture member","version":3,"sourceType":"CLUB","status":"UNBANNED","banReason":"Fixture reason","expiresAt":"2026-10-08 09:00:00"}]"#)
        let settlement = await restarted.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .applied(ownRequest: true))
        XCTAssertFalse(restarted.isLocked(command, identity: try XCTUnwrap(access.identity)))
    }

    // MARK: appeal

    func testAppealTwoSendsOneAfterTheOther() async throws { try await assertTwoSendsOneAfterTheOther(.appeal) }
    func testAppealRefusalCorrectedAndSent() async throws {
        try await assertRefusalCorrectedAndSent(.appeal, .rejected(code: 400, message: "申诉原因不能为空"))
    }
    func testAppealUnclearIsReleasedByMyCases() async throws {
        let (access, restarted, command) = try await assertUnclearStaysLocked(.appeal)
        let identity = try XCTUnwrap(access.identity)
        access.inner.readFailure = .unknown(message: nil)
        let unread = await restarted.settleUnconfirmed(command)
        XCTAssertEqual(unread, .unknown)
        XCTAssertTrue(restarted.isLocked(command, identity: identity))
        access.inner.readFailure = nil
        access.inner.overrideValue[.cases] = json(#"[{"id":172,"clubId":81,"caseType":"APPEAL","targetType":"BAN","targetId":161,"status":"PENDING","version":0,"reason":"Fixture reason"}]"#)
        let settlement = await restarted.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .applied(ownRequest: true))
        XCTAssertFalse(restarted.isLocked(command, identity: identity))
        XCTAssertEqual(access.sent.count, 1)
    }

    // MARK: saveCustomer

    func testCustomerTwoSavesOneAfterTheOther() async throws { try await assertTwoSendsOneAfterTheOther(.saveCustomer) }
    func testCustomerRefusalCorrectedAndSaved() async throws {
        try await assertRefusalCorrectedAndSent(.saveCustomer, .rejected(code: 403, message: "当前岗位没有客户编辑权限"))
    }
    /// Reading the detail settles it: what was sent is applied, anything else is released too. No read keeps it.
    func testCustomerUnclearIsReleasedByReadingTheDetail() async throws {
        let (access, restarted, command) = try await assertUnclearStaysLocked(.saveCustomer)
        let identity = try XCTUnwrap(access.identity)
        access.inner.readFailure = .unknown(message: nil)
        let unread = await restarted.settleUnconfirmed(command)
        XCTAssertEqual(unread, .unknown)
        XCTAssertTrue(restarted.isLocked(command, identity: identity))
        access.inner.readFailure = nil
        // The detail still shows the old note: released, not saved.
        let other = await restarted.settleUnconfirmed(command)
        XCTAssertEqual(other, .current(changed: true))
        XCTAssertFalse(restarted.isLocked(command, identity: identity))
        XCTAssertEqual(access.sent.count, 1)
    }
    func testCustomerUnclearFoundSavedIsApplied() async throws {
        let (access, restarted, command) = try await assertUnclearStaysLocked(.saveCustomer)
        let identity = try XCTUnwrap(access.identity)
        var detail = ClubGovernanceFixtures.value(.customer).object ?? [:]
        detail["tags"] = command.fields["tags"] ?? .array([])
        detail["remark"] = command.fields["remark"] ?? .string("")
        access.inner.overrideValue[.customer] = .object(detail)
        let after = await restarted.settleUnconfirmed(command)
        XCTAssertEqual(after, .applied(ownRequest: true))
        XCTAssertFalse(restarted.isLocked(command, identity: identity))
        XCTAssertEqual(access.sent.count, 1)
    }

    // MARK: never released

    func testCancelEndTopicDissolveAndTransferStayLockedAfterAnAnswer() async throws {
        let answers: [ClubGovernanceFailure?] = [nil, .rejected(code: 400, message: nil), .conflict(message: nil)]
        for operation in [ClubGovernanceMutation.cancelOccurrence, .endTopic, .dissolve, .transferOwner] {
            XCTAssertFalse(ClubGovernanceCoordinator.releasableOperations.contains(operation), "\(operation)")
            for answer in answers {
                let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(operation)
                let coordinator = coordinator(access, url), identity = try XCTUnwrap(access.identity)
                access.writeFailure = answer
                do { _ = try await send(coordinator, command); if answer != nil { XCTFail() } } catch {}
                XCTAssertTrue(coordinator.isLocked(command, identity: identity), "\(operation) \(String(describing: answer))")
                XCTAssertTrue(self.coordinator(access, url).isLocked(command, identity: identity), "\(operation)")
                let settlement = await coordinator.settleUnconfirmed(command)
                XCTAssertEqual(settlement, .unknown, "\(operation)")
                XCTAssertTrue(coordinator.isLocked(command, identity: identity), "\(operation)")
            }
        }
        XCTAssertFalse(ClubGovernanceCoordinator.releasableOperations.contains(.assignRole))
        XCTAssertFalse(ClubGovernanceCoordinator.releasableOperations.contains(.revokeRole))
    }
}
