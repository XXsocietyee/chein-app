import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// QA-412: the separate photo agreement before a checked stop photo is sent for checking.
@MainActor private final class FakePhotoConsent: PhotoModelConsentRecording {
    var accountID: Int? = 7
    var agreed = false
    var readFails = false
    var saveFails = false
    var log: [String] = []
    var onSave: (@MainActor () -> Void)?
    func hasAgreement() async throws -> Bool {
        log.append("read")
        if readFails { throw ComplianceFailure.malformed }
        return agreed
    }
    func recordAgreement() async throws {
        log.append("save"); onSave?()
        if saveFails { throw ComplianceFailure.readbackMismatch }
        agreed = true
    }
}

private final class PhotoConsentHTTPFake: HTTPTransport {
    var requests: [URLRequest] = []
    var responses: [String]
    init(_ responses: [String]) { self.responses = responses }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        guard !responses.isEmpty else { throw URLError(.timedOut) }
        return (Data(responses.removeFirst().utf8), 200)
    }
    func body(_ index: Int) -> [String: Any] {
        (try? JSONSerialization.jsonObject(with: requests[index].httpBody ?? Data())) as? [String: Any] ?? [:]
    }
}

@MainActor final class PhotoCheckAgreementTests: XCTestCase {
    private func makeGate(_ market: RegionalMarket?, _ recorder: FakePhotoConsent) -> PhotoModelConsentGate {
        PhotoModelConsentGate(market: { market }, recorder: { recorder }, modelCheckEnabled: true)
    }
    private func ticket(_ start: PhotoModelConsentGate.Start, file: StaticString = #filePath, line: UInt = #line) throws -> PhotoModelConsentGate.Ticket {
        guard case .ask(let open) = start else { XCTFail("expected a question, got \(start)", file: file, line: line); throw ComplianceFailure.unavailable }
        return open
    }

    // MARK: the real rule in 1.0: the photo check is off in every market

    func testTheRealRuleIsOffInEveryMarket() {
        XCTAssertFalse(PhotoCheckPolicy.modelCheckEnabled)
        for market in [RegionalMarket.china, .unitedStates, nil] {
            XCTAssertFalse(PhotoCheckPolicy.allowsModelCheck(market: market))
            XCTAssertFalse(PhotoCheckPolicy.asksForModelAgreement(market: market))
            XCTAssertFalse(PhotoCheckPolicy.asksForModelAgreement(market: market, agreementRequired: true))
        }
    }

    func testWithTheRealRuleNoMarketAsksReadsUploadsOrSubmitsForChecking() async {
        for market in [RegionalMarket.china, .unitedStates, nil] {
            let recorder = FakePhotoConsent(); let log = EventLog()
            let gate = PhotoModelConsentGate(market: { market }, recorder: { recorder })   // the real rule
            XCTAssertFalse(gate.allowsModelCheck, "the page shows only going on without a photo")
            let start = await gate.begin(agreementRequired: true)
            XCTAssertEqual(start, .noModelCheck)
            await tapSubmitThisPhoto(gate, ending: .answer(.agree), log: log)
            XCTAssertEqual(log.items, [], "no question, no upload, no submission for checking")
            XCTAssertEqual(recorder.log, [], "the latest agreement is not even read")
        }
        // What the player can send instead, after their own tap: SUBMIT_PHOTO_RECORD {textConfirmed: true}.
        let segment: PlayWireValue = .object(["title": .string("Synthetic photo"), "mode": .string("PHOTO")])
        XCTAssertEqual(PlayKitInputContract.recordBody(.textConfirmed), ["textConfirmed": .bool(true)])
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "photoCheck", action: PlayKitInputContract.recordAction,
            payload: PlayKitInputContract.recordBody(.textConfirmed), segment: segment))
    }

    // MARK: the one market rule (switch on, tests only)

    func testOnlyChinaHasTheModelCheck() {
        // With the switch on (tests only), only China.
        XCTAssertTrue(PhotoCheckPolicy.allowsModelCheck(market: .china, enabled: true))
        XCTAssertFalse(PhotoCheckPolicy.allowsModelCheck(market: .unitedStates, enabled: true))
        XCTAssertFalse(PhotoCheckPolicy.allowsModelCheck(market: nil, enabled: true))
        for market in [RegionalMarket.china, .unitedStates, nil] {
            XCTAssertEqual(PhotoCheckPolicy.asksForModelAgreement(market: market, enabled: true),
                           PhotoCheckPolicy.allowsModelCheck(market: market, enabled: true))
        }
    }

    func testUSAndUnknownMarketNeverAskNorReadNorAllowAPhotoForChecking() async {
        for market in [RegionalMarket.unitedStates, nil] {
            let recorder = FakePhotoConsent()
            let gate = makeGate(market, recorder)
            let start = await gate.begin()
            XCTAssertEqual(start, .noModelCheck)
            XCTAssertFalse(gate.allowsModelCheck)
            XCTAssertEqual(recorder.log, [], "nothing read or saved")
        }
    }

    func testRecordOnlyStopNeverAsks() {
        XCTAssertFalse(PhotoCheckPolicy.sendsPhotoToModel(action: "SUBMIT_PHOTO_CHECK", mode: "RECORD"))
        XCTAssertFalse(PhotoCheckPolicy.sendsPhotoToModel(action: "SUBMIT_PHOTO_CHECK", mode: "record"))
        XCTAssertFalse(PhotoCheckPolicy.sendsPhotoToModel(action: PlayKitInputContract.recordAction, mode: "PHOTO"))
        XCTAssertTrue(PhotoCheckPolicy.sendsPhotoToModel(action: "SUBMIT_PHOTO_CHECK", mode: nil))
        XCTAssertTrue(PhotoCheckPolicy.sendsPhotoToModel(action: "SUBMIT_PHOTO_CHECK", mode: "CARD"))
    }

    // MARK: asking

    func testAsksWhenTheServerHasNoAgreement() async throws {
        let recorder = FakePhotoConsent()
        let start = await makeGate(.china, recorder).begin()
        _ = try ticket(start)
        XCTAssertEqual(recorder.log, ["read"])
    }

    func testDoesNotAskWhenTheServerAlreadyHasOne() async {
        let recorder = FakePhotoConsent(); recorder.agreed = true
        let gate = makeGate(.china, recorder)
        let first = await gate.begin(); XCTAssertEqual(first, .proceed)
        let second = await gate.begin(); XCTAssertEqual(second, .proceed)
        XCTAssertEqual(recorder.log, ["read"], "remembered for this account; never saved again")
    }

    func testAFailedReadAsksRatherThanSkips() async throws {
        let recorder = FakePhotoConsent(); recorder.agreed = true; recorder.readFails = true
        let start = await makeGate(.china, recorder).begin()
        _ = try ticket(start)
    }

    func testSignedOutIsNeverAsked() async {
        let recorder = FakePhotoConsent(); recorder.accountID = nil
        let start = await makeGate(.china, recorder).begin()
        XCTAssertEqual(start, .signedOut); XCTAssertEqual(recorder.log, [])
    }

    // MARK: answers

    func testDeclineRecordsAndSendsNothingAndOffersGoingOnWithoutAPhoto() async throws {
        let recorder = FakePhotoConsent(); let gate = makeGate(.china, recorder)
        let start1 = await gate.begin()
        let open = try ticket(start1)
        let result = await gate.finish(open, answer: .decline, pageStillCurrent: { true })
        XCTAssertEqual(result, .declined)
        XCTAssertFalse(recorder.log.contains("save"))
        // Going on without a photo at a checked stop: SUBMIT_PHOTO_RECORD {textConfirmed: true}, never an image.
        XCTAssertEqual(PlayPhotoRecordSubmission.validateCheckedStopWithoutPhoto(mode: "PHOTO", imageURL: nil, textConfirmed: true), .success(.textConfirmed))
        XCTAssertEqual(PlayPhotoRecordSubmission.validateCheckedStopWithoutPhoto(mode: "PHOTO", imageURL: "https://a.example/p.jpg", textConfirmed: true), .failure(.imageURL))
        XCTAssertEqual(PlayPhotoRecordSubmission.validateCheckedStopWithoutPhoto(mode: "CARD", imageURL: nil, textConfirmed: false), .failure(.missing))
        let segment: PlayWireValue = .object(["title": .string("Synthetic photo"), "mode": .string("PHOTO")])
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "photoCheck", action: PlayKitInputContract.recordAction,
            payload: PlayKitInputContract.recordBody(.textConfirmed), segment: segment))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "photoCheck", action: PlayKitInputContract.recordAction,
            payload: ["imageUrl": .string("https://a.example/p.jpg")], segment: segment))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "photoCheck", action: PlayKitInputContract.recordAction,
            payload: ["textConfirmed": .bool(false)], segment: segment))
        // The old rule for a record-only stop is unchanged.
        XCTAssertEqual(PlayPhotoRecordSubmission.validate(mode: "PHOTO", imageURL: nil, textConfirmed: true, submitPhotoCheck: false), .failure(.textConfirmedOnOrdinary))
    }

    func testAgreeSavesFirstAndOnlyThenLetsThePhotoGoOn() async throws {
        let recorder = FakePhotoConsent(); let gate = makeGate(.china, recorder)
        let events = EventLog()
        recorder.onSave = { events.items.append("save") }
        let start2 = await gate.begin()
        let open = try ticket(start2)
        let result = await gate.finish(open, answer: .agree, pageStillCurrent: { true })
        if result == .proceed { events.items.append("submit") }
        XCTAssertEqual(events.items, ["save", "submit"])
        let again = await gate.begin()
        XCTAssertEqual(again, .proceed, "a second photo at this account is not asked again")
    }

    func testAFailedSaveSubmitsNothing() async throws {
        let recorder = FakePhotoConsent(); recorder.saveFails = true; let gate = makeGate(.china, recorder)
        let start3 = await gate.begin()
        let open = try ticket(start3)
        let result = await gate.finish(open, answer: .agree, pageStillCurrent: { true })
        XCTAssertEqual(result, .failed)
        let start4 = await gate.begin()
        let again = try ticket(start4)
        _ = again
        XCTAssertEqual(recorder.log, ["read", "save", "read"], "not remembered: the next tap asks again")
    }

    func testAccountChangeWhileTheQuestionIsOpenRecordsNothing() async throws {
        let recorder = FakePhotoConsent(); let gate = makeGate(.china, recorder)
        let start5 = await gate.begin()
        let open = try ticket(start5)
        recorder.accountID = 8
        let result = await gate.finish(open, answer: .agree, pageStillCurrent: { true })
        XCTAssertEqual(result, .reconfirm)
        XCTAssertFalse(recorder.log.contains("save"))
    }

    func testPageChangeWhileTheQuestionIsOpenRecordsNothing() async throws {
        let recorder = FakePhotoConsent(); let gate = makeGate(.china, recorder)
        let start6 = await gate.begin()
        let open = try ticket(start6)
        let result = await gate.finish(open, answer: .agree, pageStillCurrent: { false })
        XCTAssertEqual(result, .reconfirm)
        XCTAssertFalse(recorder.log.contains("save"))
        let stale = await gate.finish(open, answer: .agree, pageStillCurrent: { true })
        XCTAssertEqual(stale, .reconfirm, "an answered ticket cannot be used twice")
    }

    func testAnotherAccountIsAlwaysAskedAgain() async throws {
        let recorder = FakePhotoConsent(); let gate = makeGate(.china, recorder)
        let start7 = await gate.begin()
        let open = try ticket(start7)
        let agreed = await gate.finish(open, answer: .agree, pageStillCurrent: { true })
        XCTAssertEqual(agreed, .proceed)
        recorder.accountID = 8; recorder.agreed = false
        let start8 = await gate.begin()
        _ = try ticket(start8)
    }

    func testTheServerReasonLeadsToExactlyOneNewQuestion() async throws {
        let recorder = FakePhotoConsent(); recorder.agreed = true   // latest still shows an older AGREE
        let gate = makeGate(.china, recorder)
        let first = await gate.begin(); XCTAssertEqual(first, .proceed)
        let refused = PlayPhotoModelConsentRefused(sessionID: 601, version: 2, key: "k1", imageURL: "https://a.example/p.jpg")
        gate.forget()
        XCTAssertTrue(gate.claimResubmit(refused))
        let start9 = await gate.begin(askAgain: true)
        let open = try ticket(start9)
        XCTAssertEqual(recorder.log, ["read"], "the new question does not trust the old latest row")
        let result = await gate.finish(open, answer: .agree, pageStillCurrent: { true })
        XCTAssertEqual(result, .proceed); XCTAssertEqual(recorder.log, ["read", "save"])
        XCTAssertFalse(gate.claimResubmit(refused), "a second refusal at the same stop state never loops")
        XCTAssertTrue(gate.claimResubmit(PlayPhotoModelConsentRefused(sessionID: 601, version: 3, key: "k2", imageURL: nil)))
    }

    func testAfterTheServerReasonALaterTapStillAsksUntilANewAgreement() async throws {
        let recorder = FakePhotoConsent(); recorder.agreed = true   // latest still shows an older AGREE
        let gate = makeGate(.china, recorder)
        gate.forget()
        let declinedStart = await gate.begin()
        let declinedOpen = try ticket(declinedStart)
        let declined = await gate.finish(declinedOpen, answer: .decline, pageStillCurrent: { true })
        XCTAssertEqual(declined, .declined)
        let retapStart = await gate.begin()
        let retap = try ticket(retapStart)
        XCTAssertEqual(recorder.log, [], "the old latest row is not read again")
        let agreed = await gate.finish(retap, answer: .agree, pageStillCurrent: { true })
        XCTAssertEqual(agreed, .proceed)
        let afterAgree = await gate.begin()
        XCTAssertEqual(afterAgree, .proceed)
        XCTAssertEqual(recorder.log, ["save"])
    }

    // MARK: the server field `photoCheck.agreementRequired` (chengyin #532) and the player's market

    func testAgreementRequiredFieldInTheOneRule() {
        XCTAssertTrue(PhotoCheckPolicy.asksForModelAgreement(market: .china, agreementRequired: nil, enabled: true), "missing: ask")
        XCTAssertTrue(PhotoCheckPolicy.asksForModelAgreement(market: .china, agreementRequired: true, enabled: true))
        XCTAssertFalse(PhotoCheckPolicy.asksForModelAgreement(market: .china, agreementRequired: false, enabled: true))
        XCTAssertFalse(PhotoCheckPolicy.asksForModelAgreement(market: .unitedStates, agreementRequired: true, enabled: true), "never switches the check on for the US")
        XCTAssertFalse(PhotoCheckPolicy.asksForModelAgreement(market: nil, agreementRequired: true, enabled: true))
        XCTAssertNil(PhotoCheckPolicy.agreementRequired(segment: .object(["requirement": .string("x"), "maxTries": .int(3)])))
        XCTAssertEqual(PhotoCheckPolicy.agreementRequired(segment: .object(["agreementRequired": .bool(false)])), false)
    }

    func testFieldMissingAsks() async throws {
        let recorder = FakePhotoConsent()
        let start = await makeGate(.china, recorder).begin(agreementRequired: nil)
        _ = try ticket(start)
    }

    func testFieldYesAsks() async throws {
        let recorder = FakePhotoConsent()
        let start = await makeGate(.china, recorder).begin(agreementRequired: true)
        _ = try ticket(start)
    }

    func testFieldNoTakesThePhotoWithoutAQuestion() async {
        let recorder = FakePhotoConsent()
        let start = await makeGate(.china, recorder).begin(agreementRequired: false)
        XCTAssertEqual(start, .proceed)
        XCTAssertEqual(recorder.log, [], "nothing read, nothing saved")
    }

    func testUSWithFieldYesIsNeverAsked() async {
        let recorder = FakePhotoConsent()
        let gate = makeGate(.unitedStates, recorder)
        let start = await gate.begin(agreementRequired: true)
        XCTAssertEqual(start, .noModelCheck); XCTAssertFalse(gate.allowsModelCheck); XCTAssertEqual(recorder.log, [])
    }

    func testARecordedStopIsNeverShownAsChecked() {
        XCTAssertTrue(PhotoCheckPolicy.recordedWithoutCheck(segment: .object(["passed": .bool(true), "verdict": .string("RECORDED"), "photoVerified": .bool(false)])))
        XCTAssertFalse(PhotoCheckPolicy.recordedWithoutCheck(segment: .object(["passed": .bool(true), "verdict": .string("PASS"), "photoVerified": .bool(true)])))
    }

    /// The deployment (the compliance session) is China for every player of the one App Store build; only the
    /// player's market decides. Deployment China + player US / unknown: not asked, nothing read or sent for checking.
    func testDeploymentChinaWithPlayerUSOrUnknownIsNotAsked() async throws {
        let deployment = ComplianceSession(accountID: 7, epoch: 1, market: "CN", namespace: "test")
        for player in [RegionalMarket.unitedStates, nil] {
            let fake = PhotoConsentHTTPFake([])
            let (recorder, _) = try compliance(fake, session: deployment)
            let gate = PhotoModelConsentGate(market: { player }, recorder: { recorder }, modelCheckEnabled: true)
            let start = await gate.begin()
            XCTAssertEqual(start, .noModelCheck)
            XCTAssertFalse(gate.allowsModelCheck, "the checked stop offers only going on without a photo")
            XCTAssertTrue(fake.requests.isEmpty, "no agreement read or write")
        }
    }

    func testDeploymentChinaWithPlayerChinaIsAsked() async throws {
        let deployment = ComplianceSession(accountID: 7, epoch: 1, market: "CN", namespace: "test")
        let fake = PhotoConsentHTTPFake([#"{"code":200}"#])
        let (recorder, _) = try compliance(fake, session: deployment)
        let start = await PhotoModelConsentGate(market: { .china }, recorder: { recorder }, modelCheckEnabled: true).begin()
        _ = try ticket(start)
        XCTAssertEqual(fake.requests.map { $0.url?.path }, ["/api/compliance/consents/latest"])
    }

    func testThePlayerMarketIsReadAtEachTap() async throws {
        var player: RegionalMarket? = .china
        let recorder = FakePhotoConsent()
        let gate = PhotoModelConsentGate(market: { player }, recorder: { recorder }, modelCheckEnabled: true)
        let first = await gate.begin(); _ = try ticket(first)
        player = .unitedStates
        let second = await gate.begin()
        XCTAssertEqual(second, .noModelCheck)
    }

    // MARK: ask before the upload (mini-program `_ensurePhotoConsent(...).then(upload)`)

    /// The photo input's order: the agreement first, the upload only in `go`, then the submit (`prepare`), which the
    /// gate lets through because it remembers the agreement.
    @MainActor private final class EventLog { var items: [String] = [] }
    private enum Ending { case answer(SeparateConsentFeature.Answer), closed, accountChanged(FakePhotoConsent), pageChanged }
    private func tapSubmitThisPhoto(_ gate: PhotoModelConsentGate, answer: SeparateConsentFeature.Answer, log: EventLog) async {
        await tapSubmitThisPhoto(gate, ending: .answer(answer), log: log)
    }
    private func tapSubmitThisPhoto(_ gate: PhotoModelConsentGate, ending: Ending, agreementRequired: Bool? = nil, log: EventLog) async {
        let start = await gate.begin(agreementRequired: agreementRequired)
        if case .ask(let open) = start {
            log.items.append("ask")
            let result: PhotoModelConsentGate.Finish
            switch ending {
            case .answer(let answer): result = await gate.finish(open, answer: answer, pageStillCurrent: { true })
            case .closed: gate.abandon(open); result = await gate.finish(open, answer: .agree, pageStillCurrent: { true })
            case .accountChanged(let recorder): recorder.accountID = 8; result = await gate.finish(open, answer: .agree, pageStillCurrent: { true })
            case .pageChanged: result = await gate.finish(open, answer: .agree, pageStillCurrent: { false })
            }
            guard result == .proceed else { return }
        } else if start != .proceed { return }
        log.items.append("upload")
        // The later `prepare` passes the same gate.
        let atSubmit = await gate.begin(agreementRequired: agreementRequired)
        if case .ask = atSubmit { log.items.append("ask") }
        guard atSubmit == .proceed else { return }
        log.items.append("submit")
    }

    func testClosingTheQuestionOrAChangeWhileItIsOpenUploadsAndSubmitsNothing() async {
        for make in [{ (r: FakePhotoConsent) in Ending.closed }, { r in Ending.accountChanged(r) }, { _ in Ending.pageChanged }] {
            let recorder = FakePhotoConsent(); let log = EventLog()
            await tapSubmitThisPhoto(makeGate(.china, recorder), ending: make(recorder), log: log)
            XCTAssertEqual(log.items, ["ask"], "no upload, no submission")
            XCTAssertFalse(recorder.log.contains("save"), "nothing recorded")
        }
    }

    func testAgreeGivesExactlyOneUploadOneSubmissionAndNoSecondQuestion() async {
        let recorder = FakePhotoConsent(); let log = EventLog()
        await tapSubmitThisPhoto(makeGate(.china, recorder), answer: .agree, log: log)
        XCTAssertEqual(log.items, ["ask", "upload", "submit"])
        XCTAssertEqual(recorder.log.filter { $0 == "save" }.count, 1)
    }

    func testAgreementRequiredFalseUploadsWithoutAQuestion() async {
        let recorder = FakePhotoConsent(); let log = EventLog()
        await tapSubmitThisPhoto(makeGate(.china, recorder), ending: .answer(.agree), agreementRequired: false, log: log)
        XCTAssertEqual(log.items, ["upload", "submit"]); XCTAssertEqual(recorder.log, [])
    }

    func testUSAndUnknownMarketUploadNothingAtACheckedStop() async {
        for market in [RegionalMarket.unitedStates, nil] {
            let recorder = FakePhotoConsent(); let log = EventLog()
            await tapSubmitThisPhoto(makeGate(market, recorder), ending: .answer(.agree), agreementRequired: true, log: log)
            XCTAssertEqual(log.items, []); XCTAssertEqual(recorder.log, [])
        }
    }

    func testAfterDeclineThereIsNoUploadAndNoSubmission() async {
        let recorder = FakePhotoConsent(); let log = EventLog()
        await tapSubmitThisPhoto(makeGate(.china, recorder), answer: .decline, log: log)
        XCTAssertEqual(log.items, ["ask"], "asked, then no upload and no submission"); XCTAssertFalse(recorder.log.contains("save"))
    }

    func testAgreeSavesBeforeTheUploadAndTheSubmit() async {
        let recorder = FakePhotoConsent(); let log = EventLog()
        recorder.onSave = { log.items.append("save") }
        await tapSubmitThisPhoto(makeGate(.china, recorder), answer: .agree, log: log)
        XCTAssertEqual(log.items, ["ask", "save", "upload", "submit"])
    }

    @available(macOS 14.0, *)
    func testDeclineAfterTheServerRefusalReleasesTheStopForGoingOnWithoutAPhoto() async throws {
        let (player, wire) = try await refusedPhotoPlayer(notExecuted: true)
        let refused = try XCTUnwrap(player.photoModelConsentRefusal)
        XCTAssertTrue(refused.notExecuted)
        XCTAssertFalse(player.canInteract, "rejected: read-only until the state is read again")
        let released = await player.releaseRefusedPhoto(refused)
        XCTAssertTrue(released); XCTAssertTrue(player.canInteract); XCTAssertNil(player.pending)
        await PlayKitInputContract.postRecord(.textConfirmed, through: player)
        let actions = wire.requests.filter { $0.url?.path == "/api/play/advanced/action" }
        XCTAssertEqual(actions.count, 2, "the refused photo is not sent again")
        let body = (try? JSONSerialization.jsonObject(with: actions[1].httpBody ?? Data())) as? [String: Any] ?? [:]
        XCTAssertEqual(body["action"] as? String, PlayKitInputContract.recordAction)
        XCTAssertEqual((body["payload"] as? [String: Any])?["textConfirmed"] as? Bool, true)
    }

    @available(macOS 14.0, *)
    func testWithoutTheServersProofNothingIsReleased() async throws {
        let (player, _) = try await refusedPhotoPlayer(notExecuted: false)
        let refused = try XCTUnwrap(player.photoModelConsentRefusal)
        let released = await player.releaseRefusedPhoto(refused)
        XCTAssertFalse(released); XCTAssertEqual(player.photoModelConsentRefusal, refused)
    }

    @available(macOS 14.0, *)
    private func refusedPhotoPlayer(notExecuted: Bool) async throws -> (PlayAdvancedCoordinator, PlayRecoveryRecordingTransport) {
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "synthetic-gp", token: "synthetic-token")
        let wire = PlayRecoveryRecordingTransport()
        wire.responses["/api/play/advanced/start"] = .reply(PlayExperienceSyntheticFixtures.envelope(Self.photoView), 200)
        wire.responses["/api/play/advanced/state"] = .reply(PlayExperienceSyntheticFixtures.envelope(Self.photoView), 200)
        let proof = notExecuted ? #","intentNotExecuted":true"# : ""
        wire.queues["/api/play/advanced/action"] = [
            .reply(Data(#"{"code":400,"msg":"synthetic","data":{"reason":"PHOTO_MODEL_CONSENT_REQUIRED"\#(proof)}}"#.utf8), 200),
            .reply(PlayExperienceSyntheticFixtures.envelope(Self.photoView.replacingOccurrences(of: "\"version\":2", with: "\"version\":3")), 200)
        ]
        let player = PlayAdvancedCoordinator(activityID: 41, topicID: 71, nodeID: 701,
            service: .init(configuration: try .init(baseURL: URL(string: "https://example.test")!), transport: wire, enabled: [.reads, .advanced]),
            currentSession: { session })
        await player.start()
        await player.submit(kind: "photoCheck", action: "SUBMIT_PHOTO_CHECK", detail: ["imageUrl": .string("https://a.example/p.jpg")])
        return (player, wire)
    }

    // MARK: withdrawing from outside play (QA-419 entry points)

    func testForgettingForTheCurrentAccountAsksAgainAtTheNextCheckedStop() async throws {
        let recorder = FakePhotoConsent(); recorder.agreed = true
        let gate = makeGate(.china, recorder)
        let first = await gate.begin(); XCTAssertEqual(first, .proceed)
        gate.forgetAgreementForCurrentAccount()
        let next = await gate.begin()
        _ = try ticket(next)
        XCTAssertEqual(recorder.log, ["read"], "the old AGREE row is not trusted again")
    }

    func testWithdrawalSendsRevokeForThePhotoAgreement() async throws {
        let session = ComplianceSession(accountID: 7, epoch: 1, market: "CN", namespace: "test")
        let revoked = #"{"code":200,"data":{"docType":"photo_model_processing","scene":"object_photo","eventType":"REVOKE","docVersion":"server"}}"#
        let fake = PhotoConsentHTTPFake([#"{"code":200}"#, revoked])
        let (recorder, journal) = try compliance(fake, session: session)
        try await recorder.recordWithdrawal()
        XCTAssertEqual(fake.requests.map { $0.url?.path }, ["/api/compliance/consents", "/api/compliance/consents/latest"])
        let body = fake.body(0)
        XCTAssertEqual(body["docType"] as? String, "photo_model_processing")
        XCTAssertEqual(body["scene"] as? String, "object_photo")
        XCTAssertEqual(body["eventType"] as? String, "REVOKE")
        XCTAssertNil(try journal.pending(scope: session.journalScope, operation: ComplianceSubject.photoModelProcessing.operation))
    }

    // MARK: the existing compliance client

    private func compliance(_ fake: PhotoConsentHTTPFake, session: ComplianceSession) throws -> (AccountCompliancePhotoModelConsent, ComplianceFileJournal) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("journal.json")
        let journal = ComplianceFileJournal(url: url)
        let service = AccountComplianceService(configuration: try APIConfiguration(baseURL: URL(string: "https://fixture.example")!), transport: fake,
            journal: journal, current: { session }, token: { "synthetic-test-token" }, readsEnabled: true, writesEnabled: true,
            legalApproved: { subject, _ in subject == .photoModelProcessing }, authoritativeMerchantID: { nil })
        return (AccountCompliancePhotoModelConsent(context: { (service, session) }), journal)
    }
    private let agreeRow = #"{"code":200,"data":{"docType":"photo_model_processing","scene":"object_photo","eventType":"AGREE","docVersion":"server"}}"#

    func testRecordsTheMiniProgramTripleAndReadsItBack() async throws {
        let session = ComplianceSession(accountID: 7, epoch: 1, market: "CN", namespace: "test")
        let fake = PhotoConsentHTTPFake([#"{"code":200}"#, #"{"code":200}"#, agreeRow])
        let (recorder, journal) = try compliance(fake, session: session)
        let before = try await recorder.hasAgreement()
        XCTAssertFalse(before)
        try await recorder.recordAgreement()
        XCTAssertEqual(fake.requests.map { $0.url?.path }, ["/api/compliance/consents/latest", "/api/compliance/consents", "/api/compliance/consents/latest"])
        let body = fake.body(1)
        XCTAssertEqual(body["docType"] as? String, "photo_model_processing")
        XCTAssertEqual(body["scene"] as? String, "object_photo")
        XCTAssertEqual(body["eventType"] as? String, "AGREE")
        XCTAssertNil(body["docVersion"], "the server picks the current version")
        XCTAssertNil(try journal.pending(scope: session.journalScope, operation: ComplianceSubject.photoModelProcessing.operation))
    }

    func testALostAnswerIsReconciledNotSentAsASecondAgreement() async throws {
        let session = ComplianceSession(accountID: 7, epoch: 1, market: "CN", namespace: "test")
        let fake = PhotoConsentHTTPFake([])   // the first write's answer is lost
        let (recorder, journal) = try compliance(fake, session: session)
        do { try await recorder.recordAgreement(); XCTFail("a lost answer is not a confirmation") } catch {}
        XCTAssertNotNil(try journal.pending(scope: session.journalScope, operation: ComplianceSubject.photoModelProcessing.operation))
        let afterLost = try await recorder.hasAgreement()
        XCTAssertFalse(afterLost, "an unsettled write is not counted as agreed")
        // It did land: the read settles it and nothing is written again.
        fake.responses = [agreeRow]
        try await recorder.recordAgreement()
        XCTAssertEqual(fake.requests.filter { $0.url?.path == "/api/compliance/consents" }.count, 1)
        XCTAssertNil(try journal.pending(scope: session.journalScope, operation: ComplianceSubject.photoModelProcessing.operation))
    }

    func testALostAnswerThatDidNotLandIsSentAgainWithTheSameRequestID() async throws {
        let session = ComplianceSession(accountID: 7, epoch: 1, market: "CN", namespace: "test")
        let fake = PhotoConsentHTTPFake([])
        let (recorder, _) = try compliance(fake, session: session)
        do { try await recorder.recordAgreement(); XCTFail() } catch {}
        let firstID = fake.body(0)["requestId"] as? String
        fake.responses = [#"{"code":200}"#, #"{"code":200}"#, agreeRow]   // reconcile: no row; write; read back
        try await recorder.recordAgreement()
        let writes = fake.requests.enumerated().filter { $0.element.url?.path == "/api/compliance/consents" }
        XCTAssertEqual(writes.count, 2)
        XCTAssertNotNil(firstID)
        XCTAssertEqual(fake.body(writes[1].offset)["requestId"] as? String, firstID, "same request id: the server keeps one row")
    }

    // MARK: the server's reason through the special-game coordinator

    private static let photoView = PlayExperienceSyntheticFixtures.advanced.replacingOccurrences(
        of: #""playKit":{"coinFlip":{"title":"Synthetic coin"}}"#,
        with: #""playKit":{"photoCheck":{"title":"Synthetic photo","mode":"PHOTO","tries":0}}"#)

    func testTheRefusalReasonIsKept() async throws {
        let wire = PlayRecoveryRecordingTransport()
        wire.responses["/api/play/advanced/action"] = .reply(Data(#"{"code":400,"msg":"synthetic","data":{"reason":"PHOTO_MODEL_CONSENT_REQUIRED","intentNotExecuted":true}}"#.utf8), 200)
        let service = PlayExperienceService(configuration: try .init(baseURL: URL(string: "https://example.test")!), transport: wire, enabled: [.reads, .advanced])
        let pending = PlayAdvancedPending(sessionID: 601, version: 2, key: "k1", action: "SUBMIT_PHOTO_CHECK", payload: ["imageUrl": .string("https://a.example/p.jpg")])
        do { _ = try await service.advancedAction(pending, token: "synthetic-token"); XCTFail() }
        catch { XCTAssertEqual(error as? PlayPhotoModelConsentRefusal, PlayPhotoModelConsentRefusal(code: 400, message: "synthetic", notExecuted: true)) }
        // Any other refusal stays the ordinary rejection.
        wire.responses["/api/play/advanced/action"] = .reply(Data(#"{"code":400,"msg":"other","data":{"reason":"SOMETHING_ELSE"}}"#.utf8), 200)
        do { _ = try await service.advancedAction(pending, token: "synthetic-token"); XCTFail() }
        catch { XCTAssertEqual(error as? PlayExperienceError, .rejected(400, "other")) }
    }

    @available(macOS 14.0, *)
    func testARefusedPhotoIsSentOnceMoreOnlyAfterANewAgreement() async throws {
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "synthetic-gp", token: "synthetic-token")
        let wire = PlayRecoveryRecordingTransport()
        wire.responses["/api/play/advanced/start"] = .reply(PlayExperienceSyntheticFixtures.envelope(Self.photoView), 200)
        wire.responses["/api/play/advanced/state"] = .reply(PlayExperienceSyntheticFixtures.envelope(Self.photoView), 200)
        wire.queues["/api/play/advanced/action"] = [
            .reply(Data(#"{"code":400,"msg":"synthetic","data":{"reason":"PHOTO_MODEL_CONSENT_REQUIRED","intentNotExecuted":true}}"#.utf8), 200),
            .reply(PlayExperienceSyntheticFixtures.envelope(Self.photoView.replacingOccurrences(of: "\"version\":2", with: "\"version\":3")), 200)
        ]
        let player = PlayAdvancedCoordinator(activityID: 41, topicID: 71, nodeID: 701,
            service: .init(configuration: try .init(baseURL: URL(string: "https://example.test")!), transport: wire, enabled: [.reads, .advanced]),
            currentSession: { session })
        await player.start()
        let photo = "https://a.example/p.jpg"
        await player.submit(kind: "photoCheck", action: "SUBMIT_PHOTO_CHECK", detail: ["imageUrl": .string(photo)])
        let refused = try XCTUnwrap(player.photoModelConsentRefusal)
        XCTAssertEqual(refused.imageURL, photo); XCTAssertEqual(refused.stateKey, "601:2")
        XCTAssertEqual(player.phase, "rejected")

        let recorder = FakePhotoConsent(); recorder.agreed = true
        let gate = makeGate(.china, recorder)
        let atSave = EventLog()
        let actions = { wire.requests.filter { $0.url?.path == "/api/play/advanced/action" } }
        recorder.onSave = { atSave.items.append(String(wire.requests.filter { $0.url?.path == "/api/play/advanced/action" }.count)) }
        gate.forget()
        XCTAssertTrue(gate.claimResubmit(refused))
        let start10 = await gate.begin(askAgain: true)
        let open = try ticket(start10)
        let answer = await gate.finish(open, answer: .agree, pageStillCurrent: { player.photoModelConsentRefusal == refused })
        XCTAssertEqual(answer, .proceed)
        let sent = await player.resubmitPhotoAfterConsent(refused)
        XCTAssertTrue(sent)
        XCTAssertEqual(atSave.items, ["1"], "the agreement was saved before the photo went again")
        XCTAssertEqual(actions().count, 2)
        let body = (try? JSONSerialization.jsonObject(with: actions()[1].httpBody ?? Data())) as? [String: Any] ?? [:]
        XCTAssertEqual(body["action"] as? String, "SUBMIT_PHOTO_CHECK")
        XCTAssertEqual((body["payload"] as? [String: Any])?["imageUrl"] as? String, photo, "the same photo, not a new upload")
        XCTAssertEqual(player.state?.version, 3)
        // No second automatic resubmit without a new refusal.
        let again = await player.resubmitPhotoAfterConsent(refused)
        XCTAssertFalse(again); XCTAssertEqual(actions().count, 2)
    }
}
