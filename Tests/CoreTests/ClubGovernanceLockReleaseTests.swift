import Foundation
import XCTest
@testable import QuestifyCore

/// Production lock (no offline writes, durable journal): a definite answer releases `createSeries`, `updateSeries`
/// and `correctAttendance`; no answer keeps the lock across a restart until 查看结果 finds a clear one. Every other
/// operation keeps today's lock.
@MainActor final class ClubGovernanceLockReleaseTests: XCTestCase {
    /// The synthetic club, but sending the way a production build does (`allowsOfflineWrites` false).
    @MainActor final class ProductionAccess: ClubGovernanceAccess {
        let inner = ClubGovernanceFixtureAccess()
        var writeFailure: ClubGovernanceFailure?
        var onSend: (() -> Void)?
        private(set) var sent: [ClubGovernanceCommand] = []
        var identity: ClubReadIdentity? {
            get { inner.identity }
            set { inner.identity = newValue }
        }
        var isConfigured: Bool { inner.isConfigured }
        var storageNamespace: String { inner.storageNamespace }
        var allowsOfflineWrites: Bool { false }
        func canDispatch(_ command: ClubGovernanceCommand) -> Bool { true }
        func read(_ operation: ClubGovernanceRead, scope: ClubGovernanceScope, options: [String: ClubGovernanceValue]) async throws -> ClubGovernanceSnapshot {
            try await inner.read(operation, scope: scope, options: options)
        }
        func send(_ review: ClubGovernanceReview) async throws -> ClubGovernanceValue {
            sent.append(review.command); onSend?()
            if let writeFailure { throw writeFailure }
            return ClubGovernanceFixtures.receipt(review.command.operation)
        }
    }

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

    /// The same mark with another `arrived` (更正未到 after 标记到场).
    private func mark(arrived: Bool) throws -> ClubGovernanceCommand {
        let base = try ClubGovernanceFixtures.command(.correctAttendance)
        var values = base.fields
        for key in ["clubId", "activityId", "memberId"] { values.removeValue(forKey: key) }
        values["arrived"] = .bool(arrived)
        return try ClubGovernanceCommand(operation: .correctAttendance, scope: base.scope, values: values)
    }

    func testTwoEventsOnOneThemeOneAfterTheOther() async throws {
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.createSeries)
        let coordinator = coordinator(access, url)
        _ = try await send(coordinator, command)
        XCTAssertEqual(coordinator.state, .acknowledged)
        XCTAssertFalse(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
        _ = try await send(coordinator, command)
        XCTAssertEqual(access.sent.count, 2)
        // Released in the journal too: a restarted app is not locked either.
        XCTAssertFalse(self.coordinator(access, url).isLocked(command, identity: try XCTUnwrap(access.identity)))
    }

    func testRefusedCreateIsReleasedAndCanBeCorrectedAndSent() async throws {
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.createSeries)
        let coordinator = coordinator(access, url)
        access.writeFailure = .rejected(code: 400, message: "首次日期已过")
        do { _ = try await send(coordinator, command); XCTFail() } catch {
            XCTAssertEqual(error as? ClubGovernanceFailure, .rejected(code: 400, message: "首次日期已过"))
        }
        XCTAssertEqual(coordinator.state, .rejected)
        XCTAssertFalse(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
        access.writeFailure = nil
        _ = try await send(coordinator, command)
        XCTAssertEqual(access.sent.count, 2)
    }

    func testOnlyARealRefusalOrConflictIsDefinite() {
        XCTAssertTrue(ClubGovernanceCoordinator.isDefinite(.rejected(code: 400, message: nil)))
        XCTAssertTrue(ClubGovernanceCoordinator.isDefinite(.rejected(code: 403, message: nil)))
        XCTAssertTrue(ClubGovernanceCoordinator.isDefinite(.conflict(message: nil)))
        XCTAssertFalse(ClubGovernanceCoordinator.isDefinite(.rejected(code: 408, message: nil)))
        XCTAssertFalse(ClubGovernanceCoordinator.isDefinite(.rejected(code: 500, message: nil)))
        XCTAssertFalse(ClubGovernanceCoordinator.isDefinite(.rejected(code: nil, message: nil)))
        XCTAssertFalse(ClubGovernanceCoordinator.isDefinite(.unknown(message: nil)))
        XCTAssertEqual(ClubGovernanceCoordinator.releasableOperations, [.createSeries, .updateSeries, .correctAttendance, .sendNotification, .saveCustomer, .retryNotification, .issueGroupCode, .hostApply, .ban, .unban, .appeal])
    }

    // MARK: the server's in-transaction refusals (ClubSessionServiceImpl.open)

    private func envelope(code: Int, msg: String?, errorCode: String? = nil) -> Data {
        var body: [String: ClubGovernanceValue] = ["code": .integer(code), "data": .null]
        if let msg { body["msg"] = .string(msg) }
        if let errorCode { body["errorCode"] = .string(errorCode) }
        return try! JSONEncoder().encode(ClubGovernanceValue.object(body))
    }

    func testAnInTransactionRefusalIsRecognised() {
        let taken = "这个时间已有一场，请换个时间或直接修改那一场"
        XCTAssertEqual(ClubGovernanceService.transactionalRefusal(data: envelope(code: 500, msg: taken), status: 200)?.message, taken)
        XCTAssertEqual(ClubGovernanceService.transactionalRefusal(data: envelope(code: 501, msg: "主题还没开售，开售后才能开一场"), status: 200)?.code, 501)
        XCTAssertNotNil(ClubGovernanceService.transactionalRefusal(data: envelope(code: 500, msg: taken, errorCode: "SESSION_TAKEN"), status: 200))
        // Unclear: the general text, an internal errorCode, no text, another HTTP status, another code.
        XCTAssertNil(ClubGovernanceService.transactionalRefusal(data: envelope(code: 500, msg: "系统繁忙，请稍后重试"), status: 200))
        XCTAssertNil(ClubGovernanceService.transactionalRefusal(data: envelope(code: 500, msg: taken, errorCode: "INTERNAL_ERROR"), status: 200))
        XCTAssertNil(ClubGovernanceService.transactionalRefusal(data: envelope(code: 500, msg: taken, errorCode: "UPSTREAM_UNAVAILABLE"), status: 200))
        XCTAssertNil(ClubGovernanceService.transactionalRefusal(data: envelope(code: 500, msg: "  "), status: 200))
        XCTAssertNil(ClubGovernanceService.transactionalRefusal(data: envelope(code: 500, msg: nil), status: 200))
        XCTAssertNil(ClubGovernanceService.transactionalRefusal(data: envelope(code: 500, msg: taken), status: 500))
        XCTAssertNil(ClubGovernanceService.transactionalRefusal(data: envelope(code: 502, msg: taken), status: 200))
        // A technical message without Chinese leaves the outcome unknown (the commit may have happened).
        XCTAssertNil(ClubGovernanceService.transactionalRefusal(data: envelope(code: 500, msg: "Could not commit JDBC transaction"), status: 200))
        XCTAssertFalse(ClubGovernanceCoordinator.isDefinite(.rejected(code: 500, message: "Could not commit JDBC transaction"), operation: .createSeries))
        XCTAssertEqual(ClubGovernanceCoordinator.transactionRefusalOperations, [.createSeries, .updateSeries, .correctAttendance, .ban, .unban, .appeal, .hostApply])
        // Definite only for the releasable operations.
        XCTAssertTrue(ClubGovernanceCoordinator.isDefinite(.rejected(code: 500, message: taken), operation: .createSeries))
        XCTAssertFalse(ClubGovernanceCoordinator.isDefinite(.rejected(code: 500, message: taken), operation: .cancelOccurrence))
        XCTAssertFalse(ClubGovernanceCoordinator.isDefinite(.rejected(code: 500, message: taken)))
        XCTAssertFalse(ClubGovernanceCoordinator.isDefinite(.rejected(code: 500, message: nil), operation: .createSeries))
    }

    func testAnInTransactionRefusalOnAFirstSendReleasesAndKeepsItsText() async throws {
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.createSeries)
        let coordinator = coordinator(access, url)
        let taken = "这个时间已有一场，请换个时间或直接修改那一场"
        access.writeFailure = .rejected(code: 500, message: taken)
        do { _ = try await send(coordinator, command); XCTFail() } catch {
            XCTAssertEqual((error as? ClubGovernanceFailure)?.message, taken)
        }
        XCTAssertEqual(coordinator.state, .rejected)
        XCTAssertFalse(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
        // A corrected create goes out.
        access.writeFailure = nil
        _ = try await send(coordinator, command)
        XCTAssertEqual(access.sent.count, 2)
    }

    func testAJDBCCommitMessageOnAFirstSendKeepsTheLock() async throws {
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.createSeries)
        let coordinator = coordinator(access, url)
        access.writeFailure = .rejected(code: 500, message: "Could not commit JDBC transaction")
        do { _ = try await send(coordinator, command); XCTFail() } catch {}
        XCTAssertEqual(coordinator.state, .unknown)
        XCTAssertTrue(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
    }

    func testTheGeneralErrorTextKeepsTheLock() async throws {
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.createSeries)
        let coordinator = coordinator(access, url)
        // The service leaves the general text unclear (`.unknown`), as before.
        access.writeFailure = .unknown(message: "系统繁忙，请稍后重试")
        do { _ = try await send(coordinator, command); XCTFail() } catch {}
        XCTAssertTrue(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
    }

    func testAnInTransactionRefusalOfACancelKeepsTheLock() async throws {
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.cancelOccurrence)
        let coordinator = coordinator(access, url)
        access.writeFailure = .rejected(code: 500, message: "本场已有退款处理中")
        do { _ = try await send(coordinator, command); XCTFail() } catch {}
        XCTAssertTrue(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
    }

    func testConflictOnAnEditIsReleased() async throws {
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.updateSeries)
        let coordinator = coordinator(access, url)
        access.writeFailure = .conflict(message: nil)
        do { _ = try await send(coordinator, command); XCTFail() } catch {}
        XCTAssertEqual(coordinator.state, .conflict)
        XCTAssertFalse(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
    }

    func testNoAnswerKeepsTheLock() async throws {
        let failures: [ClubGovernanceFailure] = [.unknown(message: nil), .rejected(code: 500, message: nil), .rejected(code: nil, message: nil),
                                                 .rejected(code: 408, message: nil), .malformed]
        for failure in failures {
            let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.createSeries)
            let coordinator = coordinator(access, url)
            access.writeFailure = failure
            do { _ = try await send(coordinator, command); XCTFail() } catch {}
            XCTAssertEqual(coordinator.state, .unknown, "\(failure)")
            XCTAssertTrue(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)), "\(failure)")
        }
    }

    func testAccountChangedDuringTheSendKeepsTheLockEvenOnARefusal() async throws {
        let access = ProductionAccess(), url = directory(), command = try mark(arrived: true)
        let coordinator = coordinator(access, url), first = try XCTUnwrap(access.identity)
        access.onSend = { access.identity = .init(accountID: 701, epoch: 9) }
        access.writeFailure = .rejected(code: 400, message: nil)
        do { _ = try await send(coordinator, command); XCTFail() } catch {}
        XCTAssertTrue(coordinator.isLocked(command, identity: first))
    }

    func testLostAnswerStaysLockedAfterRestartAndCheckResultReleasesIt() async throws {
        let access = ProductionAccess(), url = directory(), command = try mark(arrived: true)
        access.writeFailure = .unknown(message: nil)
        do { _ = try await send(coordinator(access, url), command); XCTFail() } catch {}
        let restarted = coordinator(access, url), identity = try XCTUnwrap(access.identity)
        XCTAssertTrue(restarted.isLocked(command, identity: identity))
        do { _ = try await restarted.prepare(command); XCTFail() } catch { XCTAssertEqual(error as? ClubGovernanceFailure, .outcomeLocked) }
        // 查看结果: the roster is read again; the version is the one sent, so the late first request can't apply too.
        let settlement = await restarted.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .current(changed: false))
        XCTAssertFalse(restarted.isLocked(command, identity: identity))
        XCTAssertEqual(access.sent.count, 1)
    }

    func testLostEditAnswerIsReleasedByReadingTheSeries() async throws {
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.updateSeries)
        access.writeFailure = .unknown(message: nil)
        let coordinator = coordinator(access, url)
        do { _ = try await send(coordinator, command); XCTFail() } catch {}
        let settlement = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .current(changed: false))
        XCTAssertFalse(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
    }

    func testLostCreateWithoutAnOriginalResultReaderStaysLocked() async throws {
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.createSeries)
        access.writeFailure = .unknown(message: nil)
        let coordinator = coordinator(access, url)
        do { _ = try await send(coordinator, command); XCTFail() } catch {}
        let settlement = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .unknown)
        XCTAssertTrue(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
    }

    func testAMarkCorrectedBack() async throws {
        let access = ProductionAccess(), url = directory()
        let coordinator = coordinator(access, url)
        _ = try await send(coordinator, try mark(arrived: true))
        _ = try await send(coordinator, try mark(arrived: false))
        XCTAssertEqual(access.sent.map { $0.fields["arrived"] }, [.bool(true), .bool(false)])
    }

    /// A file journal that lets a test act right after the reservation (the page closed, the account changed).
    @MainActor final class HookJournal: ClubGovernanceIntentStoring {
        let file: ClubGovernanceFileIntentStore
        var onReserve: (() -> Void)?
        init(directory: URL) { file = ClubGovernanceFileIntentStore(directory: directory) }
        var isDurable: Bool { true }
        func contains(_ key: String) throws -> Bool { try file.contains(key) }
        func reserve(_ key: String) async throws { try await file.reserve(key); onReserve?() }
        func release(_ key: String) throws { try file.release(key) }
    }

    func testADismissedSendRightAfterTheReservationLeavesNoLockForACreateButOneForACancel() async throws {
        for operation in [ClubGovernanceMutation.createSeries, .updateSeries, .correctAttendance, .cancelOccurrence] {
            let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(operation)
            let journal = HookJournal(directory: url.appendingPathComponent("journal"))
            let series = ClubSeriesOriginalRequestFileStore(directory: url.appendingPathComponent("series"))
            let coordinator = ClubGovernanceCoordinator(access: access, journal: journal, seriesRequests: series)
            let identity = try XCTUnwrap(access.identity)
            let review = try await coordinator.prepare(command)
            journal.onReserve = { access.identity = .init(accountID: 701, epoch: 99) }
            do { _ = try await coordinator.confirm(review); XCTFail() } catch {
                XCTAssertEqual(error as? ClubGovernanceFailure, .staleReview)
            }
            XCTAssertTrue(access.sent.isEmpty)
            let locked = coordinator.isLocked(command, identity: identity)
            if operation == .cancelOccurrence {
                XCTAssertTrue(locked, "cancel keeps its lock")
            } else {
                XCTAssertFalse(locked, "\(operation)")
                XCTAssertFalse(ClubGovernanceCoordinator(access: access, journal: HookJournal(directory: url.appendingPathComponent("journal")),
                    seriesRequests: series).isLocked(command, identity: identity), "\(operation) after a restart")
            }
        }
    }

    func testCancelStaysLockedAfterAnAnswer() async throws {
        let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(.cancelOccurrence)
        let coordinator = coordinator(access, url)
        _ = try await send(coordinator, command)
        XCTAssertTrue(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
        do { _ = try await coordinator.prepare(command); XCTFail() } catch { XCTAssertEqual(error as? ClubGovernanceFailure, .outcomeLocked) }
        let settlement = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .unknown)
        XCTAssertEqual(access.sent.count, 1)
    }

    func testOtherOperationsKeepTheirLockAfterARefusal() async throws {
        for operation in [ClubGovernanceMutation.cancelOccurrence, .transferOwner] {
            let access = ProductionAccess(), url = directory(), command = try ClubGovernanceFixtures.command(operation)
            let coordinator = coordinator(access, url)
            access.writeFailure = .rejected(code: 400, message: nil)
            do { _ = try await send(coordinator, command); XCTFail() } catch {}
            XCTAssertTrue(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)), "\(operation)")
        }
    }
}

/// 查看结果 after an unconfirmed create reads the retained original: found, or absent once the first send is more than 60
/// seconds old, releases. A read without a clear answer sends the stored request again; the lock stays until that has one.
@MainActor final class ClubSeriesCheckResultReleaseTests: XCTestCase {
    private func fixture() throws -> ClubSeriesOriginalResultTests.Fixture {
        let f = try ClubSeriesOriginalResultTests.Fixture()
        addTeardownBlock { try? FileManager.default.removeItem(at: f.directory) }
        return f
    }

    private func command(_ original: ClubSeriesOriginalRequest) throws -> ClubGovernanceCommand {
        var values = original.fields
        values.removeValue(forKey: "clubId"); values.removeValue(forKey: "topicId")
        return try ClubGovernanceCommand(operation: .createSeries, scope: ClubGovernanceScope(clubID: 81, topicID: 91), values: values)
    }

    func testFoundOriginalIsDoneAndReleased() async throws {
        let f = try fixture(), original = try f.original()
        try f.store.reserve(original); try f.respond(f.applied())
        let command = try command(original), identity = try XCTUnwrap(f.access.identity)
        XCTAssertTrue(f.coordinator.isLocked(command, identity: identity))
        let settlement = await f.coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .applied(ownRequest: true))
        XCTAssertFalse(try f.store.contains(lockKey: original.lockKey))
        XCTAssertFalse(f.coordinator.isLocked(command, identity: identity))
        XCTAssertTrue(f.access.sent.isEmpty)
    }

    func testServerWithoutTheRequestReleasesForTheSameRequestId() async throws {
        let f = try fixture(), first = try f.original()
        let command = try command(first)
        // Sent more than 60 seconds ago: the first request can't still arrive.
        let original = try ClubSeriesOriginalRequest(realm: first.realm, accountID: first.accountID, lockKey: first.lockKey,
                                                     command: command, sentAt: Date(timeIntervalSinceNow: -120))
        try f.store.reserve(original); try f.respond(f.unknown())
        let settlement = await f.coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .absent)
        XCTAssertFalse(f.coordinator.isLocked(command, identity: try XCTUnwrap(f.access.identity)))
        // The form may send again with the same requestId.
        XCTAssertEqual(command.fields["requestId"], original.fields["requestId"])
        XCTAssertTrue(f.access.sent.isEmpty)
    }

    func testNoClearAnswerKeepsTheLock() async throws {
        let f = try fixture(), original = try f.original()
        try f.store.reserve(original)
        f.wire.response = (Data(), 500)
        f.access.writeFailure = .unknown(message: nil)
        let command = try command(original)
        let settlement = await f.coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .unknown)
        // The read had no answer, so the stored request went out again, unchanged; that had no answer either.
        XCTAssertEqual(f.access.sent.map(\.fields), [original.fields])
        XCTAssertTrue(try f.store.contains(lockKey: original.lockKey))
        XCTAssertTrue(f.coordinator.isLocked(command, identity: try XCTUnwrap(f.access.identity)))
    }
}

/// A lost create: "not found" counts only after 60 seconds, the form then sends the same `requestId`, and a refusal of
/// that resend keeps the lock (the first one may have arrived).
@MainActor final class ClubSeriesResendLockTests: XCTestCase {
    private var clock = Date(timeIntervalSince1970: 1_800_000_000)

    private func make(_ f: ClubSeriesOriginalResultTests.Fixture) -> (ClubGovernanceLockReleaseTests.ProductionAccess, ClubGovernanceCoordinator) {
        let access = ClubGovernanceLockReleaseTests.ProductionAccess()
        access.inner.storageNamespace = f.access.storageNamespace
        access.identity = f.access.identity
        let journal = ClubGovernanceFileIntentStore(directory: f.directory.appendingPathComponent("journal"))
        let coordinator = ClubGovernanceCoordinator(access: access, journal: journal, seriesRequests: f.store,
                                                    seriesResults: f.reader, now: { [unowned self] in self.clock })
        return (access, coordinator)
    }

    private func notFound(_ f: ClubSeriesOriginalResultTests.Fixture, _ command: ClubGovernanceCommand) throws {
        var value = f.unknown()
        value["requestId"] = command.fields["requestId"]
        try f.respond(value)
    }

    func testNotFoundReleasesOnlyAfterSixtySecondsAndTheResendKeepsTheRequestId() async throws {
        let f = try ClubSeriesOriginalResultTests.Fixture()
        addTeardownBlock { try? FileManager.default.removeItem(at: f.directory) }
        let (access, coordinator) = make(f)
        let command = try ClubGovernanceFixtures.command(.createSeries), identity = try XCTUnwrap(access.identity)
        access.writeFailure = .unknown(message: nil)
        do { _ = try await coordinator.confirm(try await coordinator.prepare(command)); XCTFail() } catch {}
        XCTAssertTrue(coordinator.isLocked(command, identity: identity))
        try notFound(f, command)

        clock += 59
        let early = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(early, .unknown)
        XCTAssertTrue(coordinator.isLocked(command, identity: identity))

        clock += 2
        let late = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(late, .absent)
        XCTAssertFalse(coordinator.isLocked(command, identity: identity))

        // The same request goes out again.
        access.writeFailure = nil
        _ = try await coordinator.confirm(try await coordinator.prepare(command))
        XCTAssertEqual(access.sent.count, 2)
        XCTAssertEqual(access.sent[0].fields["requestId"], access.sent[1].fields["requestId"])
        XCTAssertFalse(coordinator.isLocked(command, identity: identity))
    }

    func testARefusedResendStaysLocked() async throws {
        let f = try ClubSeriesOriginalResultTests.Fixture()
        addTeardownBlock { try? FileManager.default.removeItem(at: f.directory) }
        let (access, coordinator) = make(f)
        let command = try ClubGovernanceFixtures.command(.createSeries), identity = try XCTUnwrap(access.identity)
        access.writeFailure = .unknown(message: nil)
        do { _ = try await coordinator.confirm(try await coordinator.prepare(command)); XCTFail() } catch {}
        try notFound(f, command)
        clock += 61
        let settlement = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .absent)

        // The resend is refused (for instance 409 requestId 已用于不同系列配置): the first may have arrived.
        for failure: ClubGovernanceFailure in [.rejected(code: 400, message: nil), .conflict(message: "requestId 已用于不同系列配置")] {
            access.writeFailure = failure
            do { _ = try await coordinator.confirm(try await coordinator.prepare(command)); XCTFail() } catch {}
            XCTAssertEqual(coordinator.state, .unknown)
            XCTAssertTrue(coordinator.isLocked(command, identity: identity))
            // A restarted app is locked too.
            let restarted = ClubGovernanceCoordinator(access: access,
                journal: ClubGovernanceFileIntentStore(directory: f.directory.appendingPathComponent("journal")),
                seriesRequests: ClubSeriesOriginalRequestFileStore(directory: f.directory), seriesResults: f.reader)
            XCTAssertTrue(restarted.isLocked(command, identity: identity))
            clock += 61
            let again = await coordinator.settleUnconfirmed(command)
            XCTAssertEqual(again, .absent)
        }
    }

    /// No original-result route on the server yet: 查看结果 sends the identical stored request again.
    private func lostCreateWithoutTheRoute() async throws -> (ClubSeriesOriginalResultTests.Fixture, ClubGovernanceLockReleaseTests.ProductionAccess,
                                                               ClubGovernanceCoordinator, ClubGovernanceCommand) {
        let f = try ClubSeriesOriginalResultTests.Fixture()
        addTeardownBlock { try? FileManager.default.removeItem(at: f.directory) }
        let (access, coordinator) = make(f)
        let command = try ClubGovernanceFixtures.command(.createSeries)
        access.writeFailure = .unknown(message: nil)
        do { _ = try await coordinator.confirm(try await coordinator.prepare(command)); XCTFail() } catch {}
        f.wire.response = (Data(#"{"status":404,"error":"Not Found"}"#.utf8), 404)
        return (f, access, coordinator, command)
    }

    func testMissingRouteStaysLockedAndTheResendIsIdentical() async throws {
        let (_, access, coordinator, command) = try await lostCreateWithoutTheRoute()
        let identity = try XCTUnwrap(access.identity)
        clock += 600
        for failure: ClubGovernanceFailure in [.unknown(message: nil), .rejected(code: 408, message: nil), .rejected(code: 503, message: nil)] {
            access.writeFailure = failure
            let settlement = await coordinator.settleUnconfirmed(command)
            XCTAssertEqual(settlement, .unknown, "\(failure)")
            XCTAssertTrue(coordinator.isLocked(command, identity: identity), "\(failure)")
        }
        // Each 查看结果 sent the stored request again, byte for byte: same requestId, same fields.
        XCTAssertEqual(access.sent.count, 4)
        for resent in access.sent.dropFirst() {
            XCTAssertEqual(resent.fields, access.sent[0].fields)
            XCTAssertEqual(resent.fields["requestId"], command.fields["requestId"])
        }
    }

    func testResendSuccessIsAppliedAndReleased() async throws {
        let (_, access, coordinator, command) = try await lostCreateWithoutTheRoute()
        access.writeFailure = nil
        let settlement = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .applied(ownRequest: true))
        XCTAssertFalse(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
    }

    func testResendConflictShowsTheExistingSeries() async throws {
        let (_, access, coordinator, command) = try await lostCreateWithoutTheRoute()
        access.writeFailure = .conflict(message: "requestId 已用于不同系列配置")
        let settlement = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .arrivedElsewhere(ownRequest: true))
        XCTAssertFalse(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
        XCTAssertEqual(access.sent.count, 2)
    }

    func testAnotherConflictOnTheResendStaysLockedAndIsNotCreated() async throws {
        for message in ["系列创建冲突", "系列创建失败", "系列场次创建失败", "系列场次关联失败", "默认负责人绑定失败", nil] as [String?] {
            let (_, access, coordinator, command) = try await lostCreateWithoutTheRoute()
            access.writeFailure = .conflict(message: message)
            let settlement = await coordinator.settleUnconfirmed(command)
            XCTAssertEqual(settlement, .unknown, "\(String(describing: message))")
            XCTAssertNotEqual(settlement, .arrivedElsewhere(ownRequest: true))
            XCTAssertTrue(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
        }
        XCTAssertTrue(ClubGovernanceCoordinator.isRequestIDReplay("requestId 已用于不同系列配置"))
        XCTAssertFalse(ClubGovernanceCoordinator.isRequestIDReplay("系列创建冲突"))
        XCTAssertFalse(ClubGovernanceCoordinator.isRequestIDReplay(nil))
    }

    func testAnInTransactionRefusalOfTheResendStaysLocked() async throws {
        let (_, access, coordinator, command) = try await lostCreateWithoutTheRoute()
        access.writeFailure = .rejected(code: 500, message: "这个时间已有一场，请换个时间或直接修改那一场")
        let settlement = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .unknown)
        XCTAssertTrue(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
    }

    func testARefusedResendReleasesOnlyAfterTwentyFourHoursWithTheListRead() async throws {
        let (_, access, coordinator, command) = try await lostCreateWithoutTheRoute()
        let identity = try XCTUnwrap(access.identity)
        access.writeFailure = .rejected(code: 400, message: "首次日期已过")
        clock += 60 * 60
        let early = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(early, .unknown)
        XCTAssertTrue(coordinator.isLocked(command, identity: identity))
        // A 5xx or no answer keeps it even past 24 hours.
        clock += 24 * 60 * 60
        access.writeFailure = .rejected(code: 503, message: nil)
        let unclear = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(unclear, .unknown)
        XCTAssertTrue(coordinator.isLocked(command, identity: identity))
        access.writeFailure = .rejected(code: 400, message: "首次日期已过")
        let late = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(late, .refusedLongAfter)
        XCTAssertFalse(coordinator.isLocked(command, identity: identity))
    }

    func testARefusedResendWithoutAStoredTimeStaysLocked() async throws {
        let f = try ClubSeriesOriginalResultTests.Fixture()
        addTeardownBlock { try? FileManager.default.removeItem(at: f.directory) }
        let (access, coordinator) = make(f)
        let original = try f.original()
        try f.store.reserve(original)
        var values = original.fields
        values.removeValue(forKey: "clubId"); values.removeValue(forKey: "topicId")
        let command = try ClubGovernanceCommand(operation: .createSeries, scope: f.scope, values: values)
        f.wire.response = (Data(), 404)
        access.writeFailure = .rejected(code: 400, message: "首次日期已过")
        clock += 30 * 24 * 60 * 60
        let settlement = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .unknown)
        XCTAssertTrue(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
    }

    func testAnOlderStoredCreateIsNotTheFormsOwn() async throws {
        let (_, access, coordinator, stored) = try await lostCreateWithoutTheRoute()
        // A new form for the same theme, typed after a restart: another requestId, other values.
        var values = stored.fields
        for key in ["clubId", "topicId"] { values.removeValue(forKey: key) }
        values["requestId"] = .string("new-form-request")
        values["startTime"] = .string("20:00")
        let form = try ClubGovernanceCommand(operation: .createSeries, scope: stored.scope, values: values)
        access.writeFailure = nil
        let settlement = await coordinator.settleUnconfirmed(form)
        XCTAssertEqual(settlement, .applied(ownRequest: false))
        // What went out again was the stored request, never the form's values.
        XCTAssertEqual(access.sent.last?.fields, access.sent.first?.fields)
        XCTAssertEqual(access.sent.last?.fields["requestId"], stored.fields["requestId"])
        XCTAssertFalse(coordinator.isLocked(form, identity: try XCTUnwrap(access.identity)))
    }

    func testAnotherRefusalOfTheResendStaysLocked() async throws {
        let (_, access, coordinator, command) = try await lostCreateWithoutTheRoute()
        access.writeFailure = .rejected(code: 400, message: "容量需为 1–10000")
        let settlement = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .unknown)
        XCTAssertTrue(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
    }

    func testTheFirstSendIsStoredWithItsTime() async throws {
        let f = try ClubSeriesOriginalResultTests.Fixture()
        addTeardownBlock { try? FileManager.default.removeItem(at: f.directory) }
        let (access, coordinator) = make(f)
        let command = try ClubGovernanceFixtures.command(.createSeries)
        access.writeFailure = .unknown(message: nil)
        do { _ = try await coordinator.confirm(try await coordinator.prepare(command)); XCTFail() } catch {}
        let key = "\(access.journalRealm)|701|createSeries|clubId=81&topicId=91"
        let original = try XCTUnwrap(f.store.read(lockKey: key, realm: access.journalRealm, accountID: 701))
        XCTAssertEqual(original.sentAtEpochMs, 1_800_000_000_000)
    }
}
