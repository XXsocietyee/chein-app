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

/// 查看结果 after an unconfirmed create reads the retained original: found or clearly absent releases, anything else keeps.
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
        XCTAssertEqual(settlement, .applied)
        XCTAssertFalse(try f.store.contains(lockKey: original.lockKey))
        XCTAssertFalse(f.coordinator.isLocked(command, identity: identity))
        XCTAssertTrue(f.access.sent.isEmpty)
    }

    func testServerWithoutTheRequestReleasesForTheSameRequestId() async throws {
        let f = try fixture(), original = try f.original()
        try f.store.reserve(original); try f.respond(f.unknown())
        let command = try command(original)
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
        let command = try command(original)
        let settlement = await f.coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .unknown)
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
        XCTAssertEqual(settlement, .applied)
        XCTAssertFalse(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
    }

    func testResendConflictShowsTheExistingSeries() async throws {
        let (_, access, coordinator, command) = try await lostCreateWithoutTheRoute()
        access.writeFailure = .conflict(message: "requestId 已用于不同系列配置")
        let settlement = await coordinator.settleUnconfirmed(command)
        XCTAssertEqual(settlement, .arrivedElsewhere)
        XCTAssertFalse(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
        XCTAssertEqual(access.sent.count, 2)
    }

    func testAnotherConflictOnTheResendStaysLockedAndIsNotCreated() async throws {
        for message in ["系列创建冲突", "系列创建失败", "系列场次创建失败", "系列场次关联失败", "默认负责人绑定失败", nil] as [String?] {
            let (_, access, coordinator, command) = try await lostCreateWithoutTheRoute()
            access.writeFailure = .conflict(message: message)
            let settlement = await coordinator.settleUnconfirmed(command)
            XCTAssertEqual(settlement, .unknown, "\(String(describing: message))")
            XCTAssertNotEqual(settlement, .arrivedElsewhere)
            XCTAssertTrue(coordinator.isLocked(command, identity: try XCTUnwrap(access.identity)))
        }
        XCTAssertTrue(ClubGovernanceCoordinator.isRequestIDReplay("requestId 已用于不同系列配置"))
        XCTAssertFalse(ClubGovernanceCoordinator.isRequestIDReplay("系列创建冲突"))
        XCTAssertFalse(ClubGovernanceCoordinator.isRequestIDReplay(nil))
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
