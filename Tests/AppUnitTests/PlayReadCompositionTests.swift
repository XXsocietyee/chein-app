import XCTest
import SwiftUI
import UIKit
@testable import Questify

@MainActor final class PlayReadCompositionTests: XCTestCase {
    private typealias Identity = CompositionHTTPTransport.SessionIdentity
    private let base = URL(string: "https://play-read.example/native")!
    private let readIssuance = UUID()
    private func deployment(rootRead: Bool = true) throws -> ReviewedAppDeployment {
        try .init(market: .china, baseURL: base.absoluteString, approvedBaseURLs: [.china: [base.absoluteString]],
            verifiedCapabilities: [.domesticChinaPhone], bundleIdentifier: "test.questify.play-read", realm: "synthetic",
            reads: rootRead ? [.playNodesAndRouteState] : [])
    }
    private func configuration(_ deployment: ReviewedAppDeployment, reads: Bool = true, accountID: Int = 7,
                               paths: Set<String> = ["api/play/nodes", "api/play/route-state"],
                               extraCapabilities: Set<PlayExperienceCapability> = [],
                               issuance: UUID? = nil) throws -> RuntimeDependencyConfiguration {
        .init(market: .china, endpoints: try .init(baseURL: base, namespace: deployment.storageScope.service,
            accountID: accountID, paths: paths), play: (reads ? Set<PlayExperienceCapability>([.reads]) : []).union(extraCapabilities),
            playReadApprovalID: issuance ?? readIssuance)
    }
    private func root(_ wire: PlayReadWire, rootRead: Bool = true, runtimeRead: Bool = true,
                      accountID: Int = 7, paths: Set<String> = ["api/play/nodes", "api/play/route-state"],
                      approvalActive: @escaping @MainActor () -> Bool = { true },
                      extraCapabilities: Set<PlayExperienceCapability> = [],
                      approvalIssuance: (@MainActor () -> UUID)? = nil,
                      recovery: PlayRecoveryConstruction? = nil,
                      journeyReads: Bool = false, journeyChecks: Bool = false) throws -> AppCompositionRoot {
        let deployment = try deployment(rootRead: rootRead)
        let endpoints = try OperationEndpointApproval(baseURL: base, namespace: deployment.storageScope.service, accountID: accountID, paths: paths)
        let stableIssuance = readIssuance
        let capabilities = (runtimeRead ? Set<PlayExperienceCapability>([.reads]) : []).union(extraCapabilities)
        let suite = "play-read-test-" + UUID().uuidString, defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        let vault = PlayReadVault()
        // Every rich AppSession test stays entirely in synthetic storage, including load().
        let recovery = recovery ?? .synthetic(anchors: PlayReadAnchors(), ciphertexts: PlayReadCiphertexts())
        return .init(deployment: .reviewed(deployment), storage: .init(defaults: defaults,
            tokenStore: { _ in vault }, playRecovery: recovery),
            makeTransport: { wire }, sessionDependencies: { _ in
                // Production-style selector reconstructs values on each evaluation,
                // but the reviewed authority owns a stable issuance for its lifetime.
                guard approvalActive() else { return .dormant }
                return .init(configuration: .init(market: .china, endpoints: endpoints, play: capabilities,
                    journeyReads: journeyReads, journeyChecks: journeyChecks,
                    playReadApprovalID: approvalIssuance?() ?? stableIssuance))
            })
    }
    private func login(_ session: AppSession) async throws {
        session.authChannels.cancel()
        await session.authChannels.loginWithPhone(phone: "10000000000", code: "123456")
        XCTAssertEqual(session.account?.id, 7)
        // Stop failed setup before dependent readers or continuation waits run.
        guard session.account?.id == 7 else { throw APIError.malformedResponse }
    }
    private func request(_ path: String = "api/play/nodes", query: String = "activityId=41", method: String = "GET") -> URLRequest {
        var request = URLRequest(url: URL(string: base.absoluteString + "/" + path + "?" + query)!)
        request.httpMethod = method; request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("synthetic-7", forHTTPHeaderField: "Authorization")
        return request
    }
    private func direct(_ wire: PlayReadWire) throws -> CompositionHTTPTransport {
        let deployment = try deployment(), config = try configuration(deployment)
        let transport = CompositionHTTPTransport(deployment: deployment, underlying: wire)
        transport.current = { .init(epoch: 1, accountID: 7, role: "player", token: "synthetic-7", viewerRevision: 1) }
        transport.playReadConfiguration = { _ in config }
        return transport
    }
    func testInvalidPhoneIdentityCannotAuthorizePlayReads() async throws {
        for (response, userInfoCount) in [
            (#"{"code":200,"token":"synthetic-7"}"#, 0),
            (#"{"code":200,"token":"synthetic-7","data":{"id":0}}"#, 0),
            (#"{"code":200,"token":"synthetic-7","data":{"id":8}}"#, 1)
        ] {
            let wire = PlayReadWire(); wire.phoneResponse = response
            let session = try root(wire).makeSession()
            session.authChannels.cancel()
            await session.authChannels.loginWithPhone(phone: "10000000000", code: "123456")
            XCTAssertNil(session.account)
            XCTAssertEqual(wire.requests.filter { $0.url?.lastPathComponent == "userInfo" }.count, userInfoCount)
            do { _ = try await session.playReader(for: .activity(41)).playSession(); XCTFail() } catch {}
            XCTAssertNil(session.playExperience(for: .activity(41)))
            XCTAssertTrue(wire.playRequests.isEmpty)
        }
    }
    func testNormalAppSessionBothReadersDispatchExactAuthenticatedBranchReads() async throws {
        let wire = PlayReadWire(), session = try root(wire).makeSession()
        try await login(session)
        for scope in [PlaySessionScope.activity(41), .topic(71)] {
            let legacy = session.playReader(for: scope)
            let snapshot = try await legacy.playSession()
            XCTAssertEqual(snapshot.visibleNodes.map(\.id), [1, 2]); XCTAssertTrue(snapshot.isLocked(snapshot.visibleNodes[1]))
            XCTAssertFalse(legacy.canSubmitAnswer); XCTAssertFalse(legacy.supportsAnswerSubmission)
            let rich = try XCTUnwrap(session.playExperience(for: scope)); await rich.load()
            XCTAssertEqual(rich.phase, .ready); XCTAssertEqual(rich.snapshot?.visibleNodes.map(\.id), [1, 2])
            XCTAssertFalse(rich.canWrite)
        }
        XCTAssertEqual(wire.playRequests.count, 8)
        XCTAssertEqual(wire.playRequests.map { $0.url?.lastPathComponent }, Array(repeating: ["nodes", "route-state"], count: 4).flatMap { $0 })
        XCTAssertEqual(wire.playRequests.map { $0.url?.query }, Array(repeating: "activityId=41", count: 4) + Array(repeating: "topicId=71", count: 4))
        XCTAssertTrue(wire.playRequests.allSatisfy { $0.httpMethod == "GET" && $0.httpBody == nil && $0.value(forHTTPHeaderField: "Authorization") == "synthetic-7" })
    }
    func testGuestUnconfiguredMissingRootMissingRuntimeAndWrongAccountNeverDispatch() async throws {
        let wire = PlayReadWire(), guest = try root(wire).makeSession()
        _ = PlaySessionView(reader: guest.playReader(for: .activity(41))).body
        await PlayViewModel(reader: guest.playReader(for: .activity(41))).load()
        XCTAssertNil(guest.playReader(for: .activity(41)).identity)
        XCTAssertFalse(guest.playReader(for: .activity(41)).isConfigured)
        let unconfigured = AppCompositionRoot(makeTransport: { wire }).makeSession()
        XCTAssertFalse(unconfigured.playReader(for: .activity(41)).isConfigured)
        XCTAssertNil(unconfigured.playExperience(for: .activity(41)))
        for (rootRead, runtimeRead, account) in [(false, true, 7), (true, false, 7), (true, true, 8)] {
            let session = try root(wire, rootRead: rootRead, runtimeRead: runtimeRead, accountID: account).makeSession()
            try await login(session)
            do { _ = try await session.playReader(for: .activity(41)).playSession(); XCTFail() } catch {}
            if let rich = session.playExperience(for: .activity(41)) { await rich.load(); XCTAssertNil(rich.snapshot) }
        }
        do { _ = try await guest.playReader(for: .activity(0)).playSession(); XCTFail() }
        catch { XCTAssertEqual(error as? APIError, .invalidRequest) }
        XCTAssertTrue(wire.playRequests.isEmpty)
    }
    func testIncompleteIdentityWrongMethodQueryScopeAndUnreviewedRoutesFailClosed() async throws {
        let wire = PlayReadWire(), transport = try direct(wire)
        for identity in [Identity(epoch: 1, accountID: nil, role: nil, token: nil),
                         .init(epoch: 1, accountID: 7, role: nil, token: "synthetic-7"),
                         .init(epoch: 1, accountID: nil, role: "player", token: "synthetic-7"),
                         .init(epoch: 1, accountID: 7, role: " ", token: "synthetic-7"),
                         .init(epoch: 1, accountID: 7, role: "player", token: nil)] {
            transport.current = { identity }
            do { _ = try await transport.send(request()); XCTFail() } catch {}
        }
        transport.current = { .init(epoch: 1, accountID: 7, role: "player", token: "synthetic-7") }
        for query in ["actId=41", "activityId=0", "activityId=01", "activityId=41&topicId=71", "activityId=41&activityId=41", "activityId=%34%31", "activityId=41&nodeId=1"] {
            do { _ = try await transport.send(request(query: query)); XCTFail(query) } catch {}
        }
        for method in ["POST", "PUT", "DELETE", "HEAD"] {
            do { _ = try await transport.send(request(method: method)); XCTFail(method) } catch {}
        }
        for path in ["api/play/ending", "api/play/run-session", "api/play/run-session/list", "api/play/answer", "api/play/leaderboard", "api/play/start", "api/play/nodes/"] {
            do { _ = try await transport.send(request(path)); XCTFail(path) } catch {}
        }
        var body = request(); body.httpBody = Data("x".utf8)
        do { _ = try await transport.send(body); XCTFail() } catch {}
        var wrongToken = request(); wrongToken.setValue("synthetic-other", forHTTPHeaderField: "Authorization")
        do { _ = try await transport.send(wrongToken); XCTFail() } catch {}
        XCTAssertTrue(wire.requests.isEmpty)
    }
    func testRootGrantAloneNeverBypassesRuntimeApproval() async throws {
        let wire = PlayReadWire(), transport = CompositionHTTPTransport(deployment: try deployment(), underlying: wire)
        transport.current = { .init(epoch: 1, accountID: 7, role: "player", token: "synthetic-7") }
        do { _ = try await transport.send(request()); XCTFail() } catch {}
        XCTAssertTrue(wire.requests.isEmpty)
    }
    func testRuntimeEndingApprovalStillCannotExpandNormalRootReadFamily() async throws {
        let wire = PlayReadWire(), transport = try direct(wire)
        let config = try configuration(deployment(), paths: ["api/play/nodes", "api/play/route-state", "api/play/ending"])
        transport.playReadConfiguration = { _ in config }
        do { _ = try await transport.send(request("api/play/ending")); XCTFail() } catch {}
        XCTAssertTrue(wire.requests.isEmpty)
    }
    func testExactEndpointApprovalDoesNotImplyRouteState() async throws {
        let wire = PlayReadWire(), session = try root(wire, paths: ["api/play/nodes"]).makeSession()
        try await login(session)
        do { _ = try await session.playReader(for: .activity(41)).playSession(); XCTFail() } catch {}
        XCTAssertEqual(wire.playRequests.map { $0.url?.lastPathComponent }, ["nodes"])
    }
    func testEmptyRegistrationGateMissingPassAndErrorNeverManufactureProgress() async throws {
        let wire = PlayReadWire(), session = try root(wire).makeSession(); try await login(session)
        let reader = session.playReader(for: .topic(71)), model = PlayViewModel(reader: reader)
        wire.nodes = #"{"code":200,"data":{"topicId":71,"nodes":[],"registered":true,"playable":true}}"#
        await model.load(); XCTAssertEqual(model.visibleSnapshot?.availability, .empty)
        _ = PlaySessionView(reader: reader).body
        wire.nodes = #"{"code":200,"data":{"topicId":71,"nodes":[{"nodeId":1}],"registered":false,"leadSpectator":true,"playable":true}}"#
        // MP loadData: a lead spectator is never stopped by the 未报名 state (PlayProgression.availability).
        await model.load(); XCTAssertEqual(model.visibleSnapshot?.availability, .active)
        XCTAssertEqual(model.visibleSnapshot?.result.leadSpectator, true)
        XCTAssertEqual(model.visibleSnapshot?.result.registered, false)
        wire.nodes = #"{"code":402,"msg":"synthetic missing pass"}"#
        await model.load(); XCTAssertNil(model.visibleSnapshot); XCTAssertEqual(model.visibleIssue?.titleKey, "play.passRequired")
        wire.nodes = #"{"code":500,"msg":"synthetic unavailable"}"#
        await model.load(); XCTAssertNil(model.visibleSnapshot); XCTAssertEqual(model.visibleIssue?.titleKey, "play.loadFailed")
        wire.nodes = "{}"
        await model.load(); XCTAssertNil(model.visibleSnapshot)
    }
    func testCurrentHTTPAndBusiness401ExpireMatchingSessionForBothReaders() async throws {
        for rich in [false, true] {
            for status in [200, 401] {
                let wire = PlayReadWire(), session = try root(wire).makeSession(); try await login(session)
                wire.nodes = #"{"code":401}"#; wire.status = status
                if rich { await session.playExperience(for: .activity(41))?.load() }
                else { do { _ = try await session.playReader(for: .activity(41)).playSession(); XCTFail() } catch {} }
                XCTAssertNil(session.account)
            }
        }
    }
    func testLateRoleABASuccessAnd401CannotPopulateOrExpireSameEpochSession() async throws {
        for rich in [false, true] {
            for unauthorized in [false, true] {
                let wire = PlayReadWire(), session = try root(wire).makeSession(); try await login(session)
                let reader = session.playReader(for: .activity(41)), model = PlayViewModel(reader: reader)
                let coordinator = try XCTUnwrap(session.playExperience(for: .activity(41)))
                wire.pause = true
                let started = expectation(description: "Play read paused"); wire.onPaused = { started.fulfill() }
                let task = Task { if rich { await coordinator.load() } else { await model.load() } }
                await fulfillment(of: [started], timeout: 2)
                guard wire.hasPending else { task.cancel(); return XCTFail("Read did not reach recorder") }
                let epoch = session.sessionRevision
                wire.role = "merchant"; await session.refreshOwnAccount(); wire.role = "player"; await session.refreshOwnAccount()
                wire.finish(unauthorized: unauthorized); await task.value
                XCTAssertEqual(session.account?.role, "player"); XCTAssertEqual(session.sessionRevision, epoch)
                XCTAssertNil(model.visibleSnapshot); XCTAssertNil(coordinator.snapshot); XCTAssertNil(reader.identity)
                let count = wire.playRequests.count
                do { _ = try await reader.playSession(); XCTFail() } catch {}
                await coordinator.load(); XCTAssertEqual(wire.playRequests.count, count)
                XCTAssertFalse(reader === session.playReader(for: .activity(41)))
                XCTAssertFalse(coordinator === session.playExperience(for: .activity(41)))
            }
        }
    }
    func testLate401AfterLogoutReloginAndCancellationNeverExpiresReplacement() async throws {
        for cancel in [false, true] {
            let wire = PlayReadWire(), session = try root(wire).makeSession(); try await login(session)
            let reader = session.playReader(for: .activity(41)); wire.pause = true
            let started = expectation(description: "Read paused"); wire.onPaused = { started.fulfill() }
            let task = Task { try await reader.playSession() }
            await fulfillment(of: [started], timeout: 2)
            guard wire.hasPending else { task.cancel(); return XCTFail("Read did not reach recorder") }
            if cancel { task.cancel() } else { await session.logout(); try await login(session) }
            let epoch = session.sessionRevision
            wire.finish(unauthorized: true)
            do { _ = try await task.value; XCTFail() } catch is CancellationError {} catch { XCTFail("Unexpected error: \(error)") }
            XCTAssertEqual(session.account?.id, 7); XCTAssertEqual(session.sessionRevision, epoch)
        }
    }
    func testNormalSessionRevocationDropsLateSuccessAnd401ForBothReaders() async throws {
        for rich in [false, true] {
            for unauthorized in [false, true] {
                var approved = true
                let wire = PlayReadWire(), session = try root(wire, approvalActive: { approved }).makeSession()
                try await login(session)
                let model = PlayViewModel(reader: session.playReader(for: .activity(41)))
                let coordinator = try XCTUnwrap(session.playExperience(for: .activity(41)))
                wire.pause = true
                let started = expectation(description: "Normal Play read paused")
                wire.onPaused = { started.fulfill() }
                let task = Task { if rich { await coordinator.load() } else { await model.load() } }
                await fulfillment(of: [started], timeout: 2)
                guard wire.hasPending else { task.cancel(); return XCTFail("Read did not reach recorder") }
                approved = false; wire.finish(unauthorized: unauthorized); await task.value
                XCTAssertEqual(session.account?.id, 7)
                XCTAssertNil(model.visibleSnapshot); XCTAssertNil(coordinator.snapshot)
                let count = wire.playRequests.count
                if rich { await coordinator.load() } else { await model.load() }
                XCTAssertEqual(wire.playRequests.count, count)
            }
        }
    }
    func testLoadedSnapshotsAreNotProjectedAfterApprovalRevocation() async throws {
        var approved = true
        let wire = PlayReadWire(), session = try root(wire, approvalActive: { approved }).makeSession()
        try await login(session)
        let reader = session.playReader(for: .activity(41)), model = PlayViewModel(reader: reader)
        let coordinator = try XCTUnwrap(session.playExperience(for: .activity(41)))
        await model.load(); await coordinator.load()
        XCTAssertNotNil(model.visibleSnapshot); XCTAssertNotNil(coordinator.snapshot)
        approved = false
        XCTAssertNil(reader.identity); XCTAssertNil(model.visibleSnapshot); XCTAssertNil(coordinator.snapshot)
        XCTAssertFalse(coordinator.hasCurrentMediaSnapshot); XCTAssertFalse(coordinator.canWrite)
        XCTAssertEqual(session.account?.id, 7)
    }
    func testNormalSelectorGrantReissueCannotReviveAnEscapedReader() async throws {
        for rich in [false, true] {
            var issuance = UUID()
            let wire = PlayReadWire(), session = try root(wire, approvalIssuance: { issuance }).makeSession()
            try await login(session)
            let reader = session.playReader(for: .activity(41))
            let model = PlayViewModel(reader: reader)
            let coordinator = try XCTUnwrap(session.playExperience(for: .activity(41)))
            wire.pause = true
            let started = expectation(description: "Read paused before grant replacement")
            wire.onPaused = { started.fulfill() }
            let task = Task { if rich { await coordinator.load() } else { await model.load() } }
            await fulfillment(of: [started], timeout: 2)
            guard wire.hasPending else { task.cancel(); return XCTFail("Read did not reach recorder") }
            issuance = UUID(); wire.finish(unauthorized: true); await task.value
            XCTAssertEqual(session.account?.id, 7); XCTAssertNil(model.visibleSnapshot); XCTAssertNil(coordinator.snapshot)
            XCTAssertNil(reader.identity)
            let fresh = session.playReader(for: .activity(41))
            XCTAssertFalse(reader === fresh); _ = try await fresh.playSession()
            let freshCoordinator = try XCTUnwrap(session.playExperience(for: .activity(41)))
            XCTAssertFalse(coordinator === freshCoordinator); await freshCoordinator.load()
            XCTAssertNotNil(freshCoordinator.snapshot)
        }
    }
    func testFreshEntryUsesNewApprovalRatherThanRetainedDormantDependencies() async throws {
        var approved = false
        let wire = PlayReadWire(), session = try root(wire, approvalActive: { approved }).makeSession()
        try await login(session)
        let dormant = session.playReader(for: .activity(41)); XCTAssertFalse(dormant.isConfigured)
        approved = true
        let fresh = session.playReader(for: .activity(41)); XCTAssertFalse(fresh === dormant)
        _ = try await fresh.playSession(); XCTAssertNil(dormant.identity)
        let coordinator = try XCTUnwrap(session.playExperience(for: .activity(41))); await coordinator.load()
        XCTAssertNotNil(coordinator.snapshot); XCTAssertFalse(coordinator.canWrite)
    }
    /// games-1223 #1/#3: the live player configuration leaves journey reads and checks off, so the stop gets no
    /// journey check (it falls back to PlayCheckRuntimeSection) and no 问答 row; with them on, both are built.
    func testJourneyCheckAndNarrativeFollowAcceptedJourneyCapabilities() async throws {
        let live = try root(PlayReadWire()).makeSession(); try await login(live)
        XCTAssertNil(live.journeyCheck(scope: .activity(41), topicID: 71, nodeID: 701))
        XCTAssertNil(live.journeyNarrative(scope: .activity(41), topicID: 71, query: .questions(nodeID: 701)))
        let readsOnly = try root(PlayReadWire(), journeyReads: true).makeSession(); try await login(readsOnly)
        XCTAssertNil(readsOnly.journeyCheck(scope: .activity(41), topicID: 71, nodeID: 701))
        XCTAssertNotNil(readsOnly.journeyNarrative(scope: .activity(41), topicID: 71, query: .questions(nodeID: 701)))
        let checksOnly = try root(PlayReadWire(), journeyChecks: true).makeSession(); try await login(checksOnly)
        XCTAssertNil(checksOnly.journeyCheck(scope: .activity(41), topicID: 71, nodeID: 701))
        XCTAssertNil(checksOnly.journeyNarrative(scope: .activity(41), topicID: 71, query: .questions(nodeID: 701)))
        let journey = try root(PlayReadWire(), journeyReads: true, journeyChecks: true).makeSession(); try await login(journey)
        XCTAssertNotNil(journey.journeyCheck(scope: .activity(41), topicID: 71, nodeID: 701))
        XCTAssertNotNil(journey.journeyNarrative(scope: .activity(41), topicID: 71, query: .questions(nodeID: 701)))
    }
    /// games-1223 #2: the stop page's check loader starts from "nothing loaded" (no binding while the topic is unknown)
    /// and its task id changes when the binding arrives, even with no route session; the loader then asks the server.
    func testLiveStopCheckLoaderStartsEmptyAndRunsAgainWhenTheBindingArrives() async throws {
        let session = try root(PlayReadWire()).makeSession(); try await login(session)
        XCTAssertNil(PlayRuntimeGapBridge.binding(session: session, scope: .activity(41), topicID: nil))
        let before = PlayCheckRuntimeLoader.id(nodeID: 701, routeSessionID: nil, binding: nil)
        let nothing = await PlayCheckRuntimeLoader.load(binding: nil, nodeID: 701, routeSessionID: nil, nodeDone: false)
        XCTAssertNil(nothing)
        let calls = LiveStopLoaderCalls()
        let skipped: Int? = await PlayCheckRuntimeLoader.load(nodeDone: false, ask: nil, make: { _ in calls.made += 1; return 1 })
        XCTAssertNil(skipped); XCTAssertEqual(calls.made, 0)
        let binding = try XCTUnwrap(PlayRuntimeGapBridge.binding(session: session, scope: .activity(41), topicID: 71))
        let after = PlayCheckRuntimeLoader.id(nodeID: 701, routeSessionID: nil, binding: binding)
        XCTAssertNotEqual(before, after)
        // QA-482: the server offers a check only after arrival, so arriving on the open page asks again.
        XCTAssertNotEqual(after, PlayCheckRuntimeLoader.id(nodeID: 701, routeSessionID: nil, arrived: true, binding: binding))
        XCTAssertEqual(after, PlayCheckRuntimeLoader.id(nodeID: 701, routeSessionID: nil,
                                                       binding: PlayRuntimeGapBridge.binding(session: session, scope: .activity(41), topicID: 71)))
        let none: Int? = await PlayCheckRuntimeLoader.load(nodeDone: false, ask: { calls.encounters += 1; return .noCheck },
                                                          make: { _ in calls.made += 1; return 1 })
        XCTAssertNil(none); XCTAssertEqual(calls.encounters, 1); XCTAssertEqual(calls.made, 0)
        let done: Int? = await PlayCheckRuntimeLoader.load(nodeDone: true, ask: { calls.encounters += 1; return .noCheck },
                                                          make: { _ in calls.made += 1; return 1 })
        XCTAssertNil(done); XCTAssertEqual(calls.encounters, 1)
    }
    /// No answer is not "no check": it is asked again, what the page showed stays, and an open check outlives its offer.
    func testUnansweredCheckIsAskedAgainAndKeepsWhatIsShown() async throws {
        let raw = try JSONDecoder().decode(PlayWireValue.self, from: Data(
            #"{"allowedActions":["check"],"check":{"checkId":"c1","skill":"Lore","tier":"easy"}}"#.utf8))
        let problem = try XCTUnwrap(JourneyCheckProblem(encounter: raw))
        let calls = LiveStopLoaderCalls(), short: [Duration] = [.milliseconds(1), .milliseconds(1)]
        let late: Int? = await PlayCheckRuntimeLoader.load(nodeDone: false, pauses: short,
            ask: { calls.encounters += 1; return calls.encounters < 3 ? .unread : .check(problem) }, make: { _ in 7 })
        XCTAssertEqual(late, 7); XCTAssertEqual(calls.encounters, 3)
        calls.encounters = 0
        let offline: Int? = await PlayCheckRuntimeLoader.load(nodeDone: false, shown: 5, pauses: short,
            ask: { calls.encounters += 1; return .unread }, make: { _ in 7 })
        XCTAssertEqual(offline, 5); XCTAssertEqual(calls.encounters, 3)
        let open: Int? = await PlayCheckRuntimeLoader.load(nodeDone: false, shown: 5, keeps: { _ in true }, ask: { .noCheck }, make: { _ in 7 })
        XCTAssertEqual(open, 5)
        let settled: Int? = await PlayCheckRuntimeLoader.load(nodeDone: false, shown: 5, ask: { .noCheck }, make: { _ in 7 })
        XCTAssertNil(settled)

        func answer(_ status: Int, _ code: Int?, _ data: PlayWireValue = .null) -> PlayCheckAnswer {
            PlayCheckAnswer(PlayRuntimeEnvelope(status: status, code: code, msg: nil, errorCode: nil, data: data))
        }
        XCTAssertEqual(answer(200, 200, raw), .check(problem)); XCTAssertEqual(answer(200, 200), .noCheck)
        XCTAssertEqual(answer(200, 403), .noCheck); XCTAssertEqual(answer(503, nil), .unread); XCTAssertEqual(answer(200, 500), .unread)
    }
    /// The page's task starts again with every route version. A question in flight survives that and is asked once;
    /// the arrival replaces a question from before it.
    func testCheckQuestionSurvivesANewRouteVersion() async {
        let ask = PlayCheckAsk(), check = LiveStopLoaderCalls(), calls = LiveStopLoaderCalls(), gone = LiveStopLoaderCalls()
        let slow: @MainActor () async -> Void = {
            calls.encounters += 1
            guard calls.made == 0 else { return } // the coordinator does not repeat an answered question
            try? await Task.sleep(for: .milliseconds(150))
            if Task.isCancelled { gone.made += 1 } else { calls.made += 1 }
        }
        let first = Task { await ask.ask(for: check, arrived: true, slow) }
        try? await Task.sleep(for: .milliseconds(30))
        first.cancel()
        let second = Task { await ask.ask(for: check, arrived: true, slow) }
        await first.value; await second.value
        XCTAssertEqual(gone.made, 0); XCTAssertEqual(calls.made, 1); XCTAssertEqual(calls.encounters, 2)

        calls.made = 0; calls.encounters = 0
        let before = Task { await ask.ask(for: check, arrived: false, slow) }
        try? await Task.sleep(for: .milliseconds(30))
        await ask.ask(for: check, arrived: true, slow)
        await before.value
        XCTAssertEqual(gone.made, 1); XCTAssertEqual(calls.made, 1)
    }
    func testContinueWithoutPhotoIsDoneOnlyWhenRecorded() {
        func step(_ phase: String, can: Bool = false, own: Bool = false, asked: Bool = true, recorded: Bool = false) -> PlayContinueWithoutPhoto.Step {
            PlayContinueWithoutPhoto.step(phase: phase, canInteract: can, own: own, asked: asked, recorded: recorded)
        }
        XCTAssertEqual(step("idle", asked: false), .hidden)
        XCTAssertEqual(step("ready", can: true, asked: false), .offer)
        XCTAssertEqual(step("submitting", own: true), .sending)
        XCTAssertEqual(step("unknown", own: true), .check)
        XCTAssertEqual(step("retryable", own: true), .retry)
        XCTAssertEqual(step("rejected"), .refused)
        XCTAssertEqual(step("stale", own: true), .hidden)
        XCTAssertEqual(step("ready", recorded: true), .done)
    }
    func testUnsentSubmissionHasALineAndASentOneHasNone() {
        let zh = Locale(identifier: "zh-Hans")
        for quiet in [nil, .unauthorized, .rejected(400, "x")] as [PlayExperienceError?] { XCTAssertNil(PlayUnsentLine.text(quiet, locale: zh)) }
        for said in [.staleSession, .unknownResult, .invalidAction, .disabled] as [PlayExperienceError] {
            XCTAssertEqual(PlayUnsentLine.text(said, locale: zh)?.isEmpty, false)
        }
    }
    /// games-1223 #4: the appeal host starts with no flow, its load key changes when the gap service arrives, and a
    /// second load for the same owner keeps the one flow (the server alone decides eligibility and the submitted state).
    func testGuardAppealHostLoadsFromNothingAndAgainWhenTheServiceArrives() async throws {
        let suite = "guard-appeal-host-" + UUID().uuidString, defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        let host = PlayGuardAppealHost()
        XCTAssertNil(host.flow); XCTAssertFalse(host.composing)
        let before = PlayGuardAppealHost.loadKey(service: nil, scope: .activity(41), reference: nil)
        await host.load(service: nil, scope: .activity(41), reference: nil, store: PlayCreatorTailDefaultsStore(defaults: defaults))
        XCTAssertNil(host.flow)
        let wire = PlayReadWire()
        let service = PlayerGapService(baseURL: base, accountID: 7, token: { "synthetic-7" }, transport: wire)
        let after = PlayGuardAppealHost.loadKey(service: service, scope: .activity(41), reference: nil)
        XCTAssertNotEqual(before, after)
        await host.load(service: service, scope: .activity(41), reference: nil, store: PlayCreatorTailDefaultsStore(defaults: defaults))
        let first = try XCTUnwrap(host.flow)
        XCTAssertNil(first.entry); XCTAssertFalse(first.canSubmit)
        await host.load(service: service, scope: .activity(41), reference: nil, store: PlayCreatorTailDefaultsStore(defaults: defaults))
        XCTAssertTrue(host.flow === first)
        // Another account or another play never keeps the empty flow of the one before.
        let other = PlayerGapService(baseURL: base, accountID: 8, token: { "synthetic-8" }, transport: wire)
        await host.load(service: other, scope: .activity(41), reference: nil, store: PlayCreatorTailDefaultsStore(defaults: defaults))
        let second = try XCTUnwrap(host.flow)
        XCTAssertFalse(second === first)
        await host.load(service: other, scope: .activity(42), reference: nil, store: PlayCreatorTailDefaultsStore(defaults: defaults))
        XCTAssertFalse(host.flow === second)
        XCTAssertTrue(wire.requests.isEmpty)
    }
    func testMissingExplicitPlayIssuanceCannotDispatch() async throws {
        let wire = PlayReadWire(), transport = try direct(wire), deployment = try deployment()
        let config = RuntimeDependencyConfiguration(market: .china,
            endpoints: try .init(baseURL: base, namespace: deployment.storageScope.service, accountID: 7, paths: ["api/play/nodes"]), play: [.reads])
        transport.playReadConfiguration = { _ in config }
        do { _ = try await transport.send(request()); XCTFail() } catch {}
        XCTAssertTrue(wire.requests.isEmpty)
    }
    func testReadOnlyNormalSessionRunAndMutationPathsNeverDispatch() async throws {
        let wire = PlayReadWire(), session = try root(wire, extraCapabilities: [.runPersistence, .classicCompletion, .hints, .leader, .thoughtClaims]).makeSession(); try await login(session)
        wire.nodes = String(decoding: PlayExperienceSyntheticFixtures.envelope(PlayExperienceSyntheticFixtures.classic), as: UTF8.self)
        let coordinator = try XCTUnwrap(session.playExperience(for: .activity(41))); await coordinator.load()
        XCTAssertFalse(coordinator.canWrite); XCTAssertFalse(coordinator.canManageRun)
        coordinator.startRun(now: 10); await coordinator.pauseRun(now: 20, savedAt: 100)
        await coordinator.endRun(now: 30, savedAt: 200); await coordinator.restoreRun()
        await coordinator.requestHint(nodeID: 701, level: nil); await coordinator.performLead(.start)
        await coordinator.claimVisibleThoughts(chapterID: 1); await coordinator.retryExactBranchAfterReadback()
        XCTAssertThrowsError(try coordinator.review(nodeID: 701, evidence: .answer("synthetic")))
        XCTAssertEqual(coordinator.clock.phase, .idle); XCTAssertFalse(coordinator.remoteRunSaveFailed)
        XCTAssertEqual(wire.playRequests.count, 1)
    }
    func testNormalChildFactoriesKeepReadLifetimeImmutableAcrossModeChanges() async throws {
        let wire = PlayReadWire(), session = try root(wire).makeSession(); try await login(session)
        wire.nodes = String(decoding: PlayExperienceSyntheticFixtures.envelope(PlayExperienceSyntheticFixtures.classic), as: UTF8.self)
        let play = try XCTUnwrap(session.playExperience(for: .activity(41))); await play.load()
        let first = try XCTUnwrap(play.makeInteractionLifetime())
        XCTAssertNil(session.playAdvanced(scope: .activity(41), nodeID: 701, topicID: 71))
        XCTAssertNil(session.playPreference(scope: .activity(41), nodeID: 701))
        let advanced = try XCTUnwrap(session.playAdvanced(scope: .activity(41), nodeID: 701, topicID: 71, lifetime: first))
        let preference = try XCTUnwrap(session.playPreference(scope: .activity(41), nodeID: 701, lifetime: first))
        let device = session.playDevice(scope: .activity(41), nodeID: 701, lifetime: first)
        let configuration = try PlayStillnessConfiguration(durationSeconds: 1)
        let stillness = try XCTUnwrap(session.playStillness(scope: .activity(41), nodeID: 701, configuration: configuration, lifetime: first))
        XCTAssertEqual(advanced.readLifetimeID, first.identity); XCTAssertEqual(preference.readLifetimeID, first.identity)
        XCTAssertEqual(device.readLifetimeID, first.identity); XCTAssertEqual(stillness.readLifetimeID, first.identity)
        XCTAssertTrue(advanced === session.playAdvanced(scope: .activity(41), nodeID: 701, topicID: 71, lifetime: first))
        wire.nodes = String(decoding: PlayExperienceSyntheticFixtures.envelope(PlayExperienceSyntheticFixtures.mode2), as: UTF8.self)
        await play.load(); let second = try XCTUnwrap(play.makeInteractionLifetime())
        XCTAssertNotEqual(first.identity, second.identity); XCTAssertFalse(first.isCurrent)
        let count = wire.requests.count
        await advanced.start(); await preference.load(); await device.capture(.scan); await stillness.start()
        XCTAssertEqual(wire.requests.count, count)
        XCTAssertNil(session.playAdvanced(scope: .activity(41), nodeID: 701, topicID: 71, lifetime: first))
        let freshAdvanced = try XCTUnwrap(session.playAdvanced(scope: .activity(41), nodeID: 701, topicID: 71, lifetime: second))
        let freshPreference = try XCTUnwrap(session.playPreference(scope: .activity(41), nodeID: 701, lifetime: second))
        let freshDevice = session.playDevice(scope: .activity(41), nodeID: 701, lifetime: second)
        let freshStillness = try XCTUnwrap(session.playStillness(scope: .activity(41), nodeID: 701, configuration: configuration, lifetime: second))
        XCTAssertFalse(advanced === freshAdvanced); XCTAssertFalse(preference === freshPreference)
        XCTAssertFalse(device === freshDevice); XCTAssertFalse(stillness === freshStillness)
        XCTAssertFalse(advanced.hasCurrentReadLifetime); XCTAssertFalse(preference.hasCurrentReadLifetime)
        XCTAssertEqual(freshAdvanced.readLifetimeID, second.identity)
    }
    private func seedUnknown(_ construction: PlayRecoveryConstruction, app: AppSession,
                             role: String = "player") async throws -> (PlayDurableRecovery, PlayCompletionRecoverySnapshot, String) {
        let deployment = try deployment()
        let owner = try PlayExperienceSession(accountID: 7, epoch: app.sessionRevision,
            namespace: deployment.storageScope.service, token: "synthetic-7", role: role)
        let key = PlayRunStorageKey.make(session: owner, scope: .activity(41))
        let journal = try construction.make(session: owner, scope: .activity(41),
            regionalConfiguration: deployment.regional, storageScope: deployment.storageScope)
        XCTAssertFalse(journal.isSystemBacked)
        let intent = PlayCompletionIntent(review: .init(nodeID: 701, evidence: .answer("synthetic pending answer"),
            advance: nil, session: owner, generation: 1, routeSessionID: nil))
        let prepared = try await journal.prepare(intent, key: key)
        let dispatched = try await journal.transition(prepared, to: .dispatching, key: key)
        let unknown = try await journal.transition(dispatched, to: .unknown, key: key)
        return (journal, unknown, key)
    }
    func testRootReopenKeepsUnknownCompletionAndNeverSendsDuplicate() async throws {
        let construction = PlayRecoveryConstruction.synthetic(anchors: PlayReadAnchors(), ciphertexts: PlayReadCiphertexts())
        let wire = PlayReadWire(), first = try root(wire, recovery: construction).makeSession()
        wire.nodes = String(decoding: PlayExperienceSyntheticFixtures.envelope(PlayExperienceSyntheticFixtures.classic), as: UTF8.self)
        try await login(first)
        let (journal, pending, key) = try await seedUnknown(construction, app: first)
        let original = try XCTUnwrap(first.playExperience(for: .activity(41)))
        XCTAssertTrue(original === first.playExperience(for: .activity(41)))
        await original.load(); XCTAssertEqual(original.phase, .unknown)
        await first.logout(); XCTAssertNil(original.snapshot)
        let reopened = try root(wire, recovery: construction).makeSession(); try await login(reopened)
        let restored = try XCTUnwrap(reopened.playExperience(for: .activity(41)))
        XCTAssertFalse(original === restored)
        await restored.load(); await restored.retryExactBranchAfterReadback()
        XCTAssertEqual(restored.phase, .unknown); XCTAssertNil(restored.reward)
        XCTAssertFalse(restored.canWrite); XCTAssertFalse(restored.canManageRun)
        XCTAssertThrowsError(try restored.review(nodeID: 701, evidence: .answer("must not duplicate")))
        let kept = try await journal.read(key); XCTAssertEqual(kept, pending)
        let otherScope = try XCTUnwrap(reopened.playExperience(for: .topic(71)))
        await otherScope.load(); XCTAssertEqual(otherScope.phase, .ready)
        XCTAssertEqual(wire.playRequests.count, 3)
        XCTAssertTrue(wire.playRequests.allSatisfy { $0.httpMethod == "GET" && $0.url?.lastPathComponent == "nodes" })
    }
    func testRootUnavailableLockedAndCorruptRecoveryNeverBecomesEmptyOrDispatches() async throws {
        let unavailableWire = PlayReadWire()
        let unavailable = try root(unavailableWire, recovery: .unavailable).makeSession(); try await login(unavailable)
        XCTAssertNil(unavailable.playExperience(for: .activity(41))); XCTAssertTrue(unavailableWire.playRequests.isEmpty)
        for corrupt in [false, true] {
            let anchors = PlayReadAnchors(), blobs = PlayReadCiphertexts()
            let construction = PlayRecoveryConstruction.synthetic(anchors: anchors, ciphertexts: blobs)
            let wire = PlayReadWire(), app = try root(wire, recovery: construction).makeSession(); try await login(app)
            let (journal, pending, key) = try await seedUnknown(construction, app: app)
            if corrupt { await blobs.corrupt() } else { await anchors.setLocked(true) }
            let model = try XCTUnwrap(app.playExperience(for: .activity(41)))
            await model.load(); await model.retryExactBranchAfterReadback(); await model.restoreRun()
            XCTAssertEqual(model.phase, .failed); XCTAssertEqual(model.issue, .persistenceUnavailable)
            XCTAssertNil(model.snapshot); XCTAssertFalse(model.canWrite); XCTAssertFalse(model.canManageRun)
            XCTAssertTrue(wire.playRequests.isEmpty)
            if !corrupt {
                await anchors.setLocked(false)
                let kept = try await journal.read(key); XCTAssertEqual(kept, pending)
            }
        }
    }
    func testRootRoleBindingRejectsArbitraryRolesAndCannotReadAnotherRolePending() async throws {
        let construction = PlayRecoveryConstruction.synthetic(anchors: PlayReadAnchors(), ciphertexts: PlayReadCiphertexts())
        let wire = PlayReadWire(), app = try root(wire, recovery: construction).makeSession(); try await login(app)
        wire.nodes = String(decoding: PlayExperienceSyntheticFixtures.envelope(PlayExperienceSyntheticFixtures.classic), as: UTF8.self)
        let (journal, pending, key) = try await seedUnknown(construction, app: app)
        let original = try XCTUnwrap(app.playExperience(for: .activity(41))); await original.load()
        let before = wire.playRequests.count
        wire.role = "merchant"; await app.refreshOwnAccount()
        let foreign = try XCTUnwrap(app.playExperience(for: .activity(41))); await foreign.load()
        XCTAssertEqual(foreign.issue, .persistenceUnavailable); XCTAssertNil(original.snapshot)
        XCTAssertEqual(wire.playRequests.count, before)
        for role in ["administrator", "Player", " player", "player ", "merchant/admin"] {
            wire.role = role; await app.refreshOwnAccount()
            // Malformed readback cannot replace the last authoritative merchant account.
            // Recovery continues to belong to that exact retained owner, never this wire role.
            XCTAssertEqual(app.account?.role, "merchant", role)
            let retained = try XCTUnwrap(app.playExperience(for: .activity(41)), role)
            XCTAssertTrue(retained === foreign, role)
            XCTAssertEqual(retained.issue, .persistenceUnavailable, role)
            XCTAssertNil(retained.snapshot, role)
            XCTAssertFalse(retained.canWrite, role)
            XCTAssertFalse(retained.canManageRun, role)
            XCTAssertEqual(wire.playRequests.count, before, role)
        }
        wire.role = "player"; await app.refreshOwnAccount()
        let fresh = try XCTUnwrap(app.playExperience(for: .activity(41)))
        XCTAssertFalse(original === fresh); await fresh.load(); XCTAssertEqual(fresh.phase, .unknown)
        let kept = try await journal.read(key); XCTAssertEqual(kept, pending)
        XCTAssertEqual(wire.playRequests.count, before + 1)
    }
    func testSyntheticConstructionChecksRegionalNamespaceAndRoleWithoutProductionStorage() throws {
        let construction = PlayRecoveryConstruction.synthetic(anchors: PlayReadAnchors(), ciphertexts: PlayReadCiphertexts())
        let deployment = try deployment()
        let otherScope = try RegionalSessionStorageScope(configuration: deployment.regional,
            bundleIdentifier: "test.questify.play-read", realm: "other")
        for role in ["player", "club", "merchant"] {
            let owner = try PlayExperienceSession(accountID: 7, epoch: 1,
                namespace: deployment.storageScope.service, token: "synthetic-7", role: role)
            let valid = try construction.make(session: owner, scope: .activity(41),
                regionalConfiguration: deployment.regional, storageScope: deployment.storageScope)
            XCTAssertFalse(valid.isSystemBacked)
            XCTAssertThrowsError(try construction.make(session: owner, scope: .activity(41),
                regionalConfiguration: deployment.regional, storageScope: otherScope))
            XCTAssertThrowsError(try construction.make(session: owner, scope: .activity(0),
                regionalConfiguration: deployment.regional, storageScope: deployment.storageScope))
        }
        for role in ["unverified", "administrator", "Player", " player", "player ", "merchant/admin"] {
            let invalid = try PlayExperienceSession(accountID: 7, epoch: 1,
                namespace: deployment.storageScope.service, token: "synthetic-7", role: role)
            XCTAssertThrowsError(try construction.make(session: invalid, scope: .activity(41),
                regionalConfiguration: deployment.regional, storageScope: deployment.storageScope)) { error in
                XCTAssertEqual(error as? PlayExperienceError, .persistenceUnavailable, role)
            }
        }
    }
    func testRevokedRuntimeApprovalDropsLate401AtCompositionBoundary() async throws {
        let wire = PlayReadWire(), transport = try direct(wire)
        wire.pause = true
        let started = expectation(description: "Read paused"); wire.onPaused = { started.fulfill() }
        let task = Task { try await transport.send(self.request()) }
        await fulfillment(of: [started], timeout: 2)
        guard wire.hasPending else { task.cancel(); return XCTFail("Read did not reach recorder") }
        transport.playReadConfiguration = { _ in nil }; wire.finish(unauthorized: true)
        do { _ = try await task.value; XCTFail() } catch is CancellationError {} catch { XCTFail("Unexpected error: \(error)") }
    }

    /// games-1224: a stop's sound button only for an address that can play; never a tap that does nothing.
    func testStopSoundButtonOnlyForAPlayableAddress() {
        XCTAssertTrue(NodeNarrationAVPlayer.playable(" https://cdn.example/a.mp3 "))
        XCTAssertFalse(NodeNarrationAVPlayer.playable("http://cdn.example/a.mp3"))
        XCTAssertFalse(NodeNarrationAVPlayer.playable("/audio/a.mp3"))
        XCTAssertFalse(NodeNarrationAVPlayer.playable(""))
    }

    /// games-1224: 等待处理 only before a decision; a failed read says 加载失败, never 正在查看….
    func testGuardAppealTextsFollowTheServerState() {
        XCTAssertTrue(PlayGuardAppealSection.awaitsDecision(nil))
        XCTAssertTrue(PlayGuardAppealSection.awaitsDecision("SUBMITTED"))
        XCTAssertTrue(PlayGuardAppealSection.awaitsDecision("REVIEWING"))
        XCTAssertFalse(PlayGuardAppealSection.awaitsDecision("REJECTED"))
        XCTAssertFalse(PlayGuardAppealSection.awaitsDecision("WITHDRAWN"))
        XCTAssertFalse(PlayGuardAppealSection.awaitsDecision("ACCEPTED"))
        XCTAssertEqual(PlayGuardAppealSection.readKey(.readFailed), "guard.readFailed")
        XCTAssertEqual(PlayGuardAppealSection.readKey(.originMismatch), "guard.originMismatch")
        XCTAssertEqual(PlayGuardAppealSection.readKey(nil), "guard.reading")
    }
}

@MainActor private final class PlayReadVault: AppTokenStorage {
    var value: String?
    func read() throws -> String? { value }
    func write(_ token: String) throws { value = token }
    func clear() throws { value = nil }
}
@MainActor private final class PlayReadWire: HTTPTransport {
    var requests: [URLRequest] = []
    var playRequests: [URLRequest] { requests.filter { $0.url?.path.contains("/api/play/") == true } }
    var phoneResponse = #"{"code":200,"token":"synthetic-7","data":{"id":7}}"#
    var role = "player", pause = false, status = 200
    static let route = #"{"routeMode":"BRANCH_GRAPH","sessionId":99,"version":1,"status":"ACTIVE","nodeStates":{"1":"PLAYABLE","2":"DISCOVERED_LOCKED","3":"HIDDEN"}}"#
    var nodes = #"{"code":200,"data":{"topicId":71,"registered":true,"playable":true,"nodes":[{"nodeId":1},{"nodeId":2},{"nodeId":3}],"routeState":ROUTE}}"#.replacingOccurrences(of: "ROUTE", with: PlayReadWire.route)
    private var pending: CheckedContinuation<(Data, Int), Error>?
    var onPaused: (() -> Void)?
    var hasPending: Bool { pending != nil }
    func finish(unauthorized: Bool) {
        let continuation = pending; pending = nil; pause = false
        continuation?.resume(returning: (Data((unauthorized ? #"{"code":401}"# : nodes).utf8), 200))
    }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        switch request.url?.lastPathComponent {
        case "phone": return (Data(phoneResponse.utf8), 200)
        case "userInfo": return (Data("{\"code\":200,\"appUser\":{\"id\":7,\"role\":\"\(role)\"}}".utf8), 200)
        case "logout": return (Data(#"{"code":200}"#.utf8), 200)
        case "nodes":
            if pause { return try await withCheckedThrowingContinuation { pending = $0; onPaused?() } }
            return (Data(nodes.utf8), status)
        case "route-state": return (Data("{\"code\":200,\"data\":\(Self.route)}".utf8), 200)
        default: XCTFail("Unreviewed request reached recorder"); throw APIError.invalidRequest
        }
    }
}

/// In-memory primitives exercise the real encrypted journal without OS paths or Keychain.
private actor PlayReadAnchors: ContentDraftAnchorStore {
    private var values: [String: ContentDraftAnchorItem] = [:]
    private var locked = false
    func setLocked(_ value: Bool) { locked = value }
    func read(slot: String) throws -> ContentDraftAnchorItem? {
        guard !locked else { throw ContentDraftIssue.storageUnavailable }; return values[slot]
    }
    func insert(slot: String, item: ContentDraftAnchorItem) throws -> Bool {
        guard !locked else { throw ContentDraftIssue.storageUnavailable }
        guard values[slot] == nil else { return false }; values[slot] = item; return true
    }
    func exchange(slot: String, matchingTag: Data, item: ContentDraftAnchorItem) throws -> Bool {
        guard !locked else { throw ContentDraftIssue.storageUnavailable }
        guard values[slot]?.tag == matchingTag else { return false }; values[slot] = item; return true
    }
}
private actor PlayReadCiphertexts: ContentDraftCiphertextStore {
    private var values: [String: Data] = [:]
    private var presence: Set<String> = []
    func createPresence(slot: String) -> Bool { presence.insert(slot).inserted }
    func hasPresence(slot: String) -> Bool { presence.contains(slot) }
    func insert(name: String, bytes: Data) throws {
        guard values[name] == nil else { throw ContentDraftIssue.storageUnavailable }; values[name] = bytes
    }
    func readDurably(name: String, limit: Int) throws -> Data {
        guard let value = values[name], value.count <= limit else { throw ContentDraftIssue.storageUnavailable }; return value
    }
    func removeDurably(name: String) { values[name] = nil }
    func corrupt() { for name in values.keys { values[name] = Data([0]) } }
}

/// games-1223: counts the live stop loader's calls.
@MainActor private final class LiveStopLoaderCalls { var encounters = 0; var made = 0 }

/// games lead 12-24 (#1122): a sensor stop (`validationMethod` 7: still, steps, audio_clip) that is not done starts
/// nothing; a done stop, a photo stop (filter_shot is 2) and the other task kinds are unchanged.
final class PlaySensorTaskGateTests: XCTestCase {
    func testOpenSensorStopDoesNotStart() {
        // still, steps and audio_clip are all validationMethod 7.
        XCTAssertFalse(PlaySensorTaskGate.mayStart(validationMethod: 7, done: false))
    }

    func testDoneSensorStopIsUnchanged() {
        XCTAssertTrue(PlaySensorTaskGate.mayStart(validationMethod: 7, done: true))
    }

    func testPhotoGameAndOtherStopsAreUnchanged() {
        // filter_shot (2), arrival with a game task (0, 5, 8, 9, 10), answer, scan, questionnaire, unknown.
        for method in [nil, 0, 1, 2, 3, 4, 5, 6, 8, 9, 10] as [Int?] {
            XCTAssertTrue(PlaySensorTaskGate.mayStart(validationMethod: method, done: false), "\(String(describing: method))")
        }
    }
}

@MainActor final class PlayAnswerOptionMarkTests: XCTestCase {
    func testLetterAndDigitKeysUseTheCircleSymbol() {
        XCTAssertEqual(PlayAnswerOptionMark.symbol(for: "A", on: false), "a.circle")
        XCTAssertEqual(PlayAnswerOptionMark.symbol(for: "b", on: true), "b.circle.fill")
        XCTAssertEqual(PlayAnswerOptionMark.symbol(for: "3", on: false), "3.circle")
    }

    func testOtherKeysKeepTheirText() {
        XCTAssertNil(PlayAnswerOptionMark.symbol(for: "AB", on: false))
        XCTAssertNil(PlayAnswerOptionMark.symbol(for: "甲", on: true))
        XCTAssertNil(PlayAnswerOptionMark.symbol(for: "", on: false))
    }
}

/// games lead 12-24 (#1122): the station page's status card, 取消 and recording lines.
@MainActor final class PlayStationPageDecisionTests: XCTestCase {
    func testStatusCardOnlyForStatesTheHeaderDoesNotCarry() {
        XCTAssertTrue(PlayStationStatusCardGate.shows(.submitting(requestId: nil)))
        XCTAssertTrue(PlayStationStatusCardGate.shows(.retryableFailure(requestId: nil, detail: "x", onQueryOriginalReceipt: nil, onRetry: {})))
        XCTAssertTrue(PlayStationStatusCardGate.shows(.offlineAwaitingSync(draftId: nil, savedAt: "x", onSyncNow: {}, onViewDraft: {})))
        XCTAssertFalse(PlayStationStatusCardGate.shows(.available(methodLabel: "x", onStart: {})))
        XCTAssertFalse(PlayStationStatusCardGate.shows(.locked(requirement: "x")))
        XCTAssertFalse(PlayStationStatusCardGate.shows(.completed(receiptNo: nil, completedAt: "x")))
    }

    func testCancelOnlyWithSomethingToCancel() {
        XCTAssertFalse(PlayDeviceTaskSection.hasSomethingToCancel(busy: false, hasOutput: false))
        XCTAssertTrue(PlayDeviceTaskSection.hasSomethingToCancel(busy: true, hasOutput: false))
        XCTAssertTrue(PlayDeviceTaskSection.hasSomethingToCancel(busy: false, hasOutput: true))
    }

    func testRecordingLinesFollowTheReason() {
        XCTAssertEqual(PlayAudioClipStreamView.retryKey(failureReason: "duration_below_minimum"), "playx.audioClip.retryShort")
        XCTAssertEqual(PlayAudioClipStreamView.retryKey(failureReason: "interrupted"), "playx.audioClip.retryInterrupted")
        XCTAssertEqual(PlayAudioClipStreamView.retryKey(failureReason: "invalid_media_url"), "playx.audioClip.retryHint")
        XCTAssertEqual(PlayAudioClipStreamView.retryKey(failureReason: nil), "playx.audioClip.retryHint")
    }
}
