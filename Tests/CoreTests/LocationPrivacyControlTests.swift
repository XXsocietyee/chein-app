import XCTest
@testable import QuestifyCore

/// O9 (wave-1224) location privacy. All coordinates are synthetic grid points, not anyone's real location.
final class LocationPrivacyControlTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private func trail(_ lat: Double, _ lng: Double = 121.4) -> [TeamTrailPoint] { [TeamTrailPoint(latitude: lat, longitude: lng)] }

    // MARK: access + no-location paths

    func testAccessMapsAuthorizationAndAccuracy() {
        XCTAssertEqual(LocationAccess.make(servicesEnabled: false, authorizationRawValue: 4, accuracyRawValue: 0), .servicesOff)
        XCTAssertEqual(LocationAccess.make(servicesEnabled: true, authorizationRawValue: 0, accuracyRawValue: 0), .notDetermined)
        XCTAssertEqual(LocationAccess.make(servicesEnabled: true, authorizationRawValue: 1, accuracyRawValue: 0), .restricted)
        XCTAssertEqual(LocationAccess.make(servicesEnabled: true, authorizationRawValue: 2, accuracyRawValue: 0), .denied)
        XCTAssertEqual(LocationAccess.make(servicesEnabled: true, authorizationRawValue: 4, accuracyRawValue: 0), .precise)
        XCTAssertEqual(LocationAccess.make(servicesEnabled: true, authorizationRawValue: 4, accuracyRawValue: 1), .approximate)
        XCTAssertEqual(LocationAccess.make(servicesEnabled: true, authorizationRawValue: 3, accuracyRawValue: 1), .approximate)
    }

    func testEveryFeatureHasAWorkingPathInEveryAccessState() {
        for feature in LocationFeature.allCases {
            for access in LocationAccess.allCases {
                let path = LocationNoLocationMatrix.path(feature, access)
                if access == .precise { XCTAssertEqual(path, .live) } else { XCTAssertNotEqual(path, .live, "\(feature) \(access)") }
            }
        }
        XCTAssertEqual(LocationNoLocationMatrix.path(.roam, .denied), .roamWithoutTrace)
        XCTAssertEqual(LocationNoLocationMatrix.path(.roam, .approximate), .roamWithoutTrace, "a 1–3 km fix must not reveal 60 m fog")
        XCTAssertEqual(LocationNoLocationMatrix.path(.cityStamp, .denied), .archiveWithoutLocation)
        XCTAssertEqual(LocationNoLocationMatrix.path(.homeCity, .denied), .manualPlacePick)
        XCTAssertEqual(LocationNoLocationMatrix.path(.nearby, .servicesOff), .manualPlacePick)
        XCTAssertEqual(LocationNoLocationMatrix.path(.playArrival, .restricted), .arriveByCode)
        XCTAssertEqual(LocationNoLocationMatrix.path(.teamShare, .approximate), .liveApproximate, "coarse sharing works with Precise off")
        XCTAssertEqual(LocationNoLocationMatrix.path(.teamShare, .denied), .notShared)
    }

    func testPromptGateNeverLoops() {
        var gate = LocationPromptGate()
        XCTAssertEqual(gate.decide(.roam, access: .notDetermined, userInitiated: false), .useFallback, "never from onAppear")
        XCTAssertEqual(gate.decide(.roam, access: .notDetermined, userInitiated: true), .systemPrompt)
        XCTAssertEqual(gate.decide(.roam, access: .notDetermined, userInitiated: true), .useFallback, "one prompt per feature per launch")
        XCTAssertEqual(gate.decide(.roam, access: .denied, userInitiated: false), .useFallback, "no automatic Settings jump")
        XCTAssertEqual(gate.decide(.roam, access: .denied, userInitiated: true), .openSettings)
        XCTAssertEqual(gate.decide(.roam, access: .servicesOff, userInitiated: true), .openSettings)
        XCTAssertEqual(gate.decide(.roam, access: .restricted, userInitiated: true), .useFallback, "the player cannot change restricted")
        XCTAssertEqual(gate.decide(.roam, access: .approximate, userInitiated: true), .temporaryFullAccuracy(purposeKey: "RoamFog"))
        XCTAssertEqual(gate.decide(.roam, access: .approximate, userInitiated: true), .openSettings, "temporary full accuracy asked once")
        XCTAssertEqual(gate.decide(.teamShare, access: .approximate, userInitiated: true), .useFallback, "area sharing never asks for Precise")
    }

    // MARK: coarse areas

    func testCoarseAreaHidesPositionInsideACell() throws {
        let a = try XCTUnwrap(CoarseArea(latitude: 31.1995, longitude: 121.4001))
        let b = try XCTUnwrap(CoarseArea(latitude: 31.2025, longitude: 121.4030))
        XCTAssertEqual(a, b, "two fixes ~420 m apart in one cell are indistinguishable")
        XCTAssertEqual(a.centre, b.centre)
        let far = try XCTUnwrap(CoarseArea(latitude: 31.2100, longitude: 121.4001))
        XCTAssertNotEqual(a, far)
        // The centre is within one cell of the fix and never equals it.
        let dLat = abs(a.centreLatitude - 31.1995) * 111_320
        XCTAssertLessThanOrEqual(dLat, CoarseArea.defaultCellMeters)
        XCTAssertNotEqual(a.centreLatitude, 31.1995)
        XCTAssertNil(CoarseArea(latitude: .nan, longitude: 121))
        XCTAssertNil(CoarseArea(latitude: 31, longitude: 121, cellMeters: 10), "cells finer than 100 m are not coarse")
        XCTAssertEqual(CoarseArea.latest(of: trail(31.1995, 121.4001) + trail(31.2100, 121.4001)), far, "only the newest point counts")
    }

    // MARK: team area share session

    func testSharingNeedsPermissionAndBothSides() {
        var s = TeamAreaShareSession()
        XCTAssertEqual(s.optIn(now: t0, access: .denied, peerConsented: true), [])
        XCTAssertFalse(s.isRecording)
        XCTAssertEqual(s.optIn(now: t0, access: .approximate, peerConsented: false), [.startSampling])
        XCTAssertTrue(s.isRecording); XCTAssertTrue(s.showsIndicator)
        XCTAssertFalse(s.isUploading, "one-sided consent uploads nothing")
        XCTAssertFalse(s.showsPeers)
        XCTAssertEqual(s.sample(trail(31.2), now: t0, access: .approximate), [])
        XCTAssertEqual(s.peerConsent(true, now: t0.addingTimeInterval(5)), [])
        XCTAssertTrue(s.isUploading); XCTAssertTrue(s.showsPeers)
        guard case .upload(let area) = s.sample(trail(31.2), now: t0.addingTimeInterval(6), access: .approximate).first else {
            return XCTFail("expected an upload")
        }
        XCTAssertEqual(area, CoarseArea(latitude: 31.2, longitude: 121.4))
        XCTAssertEqual(s.sample(trail(31.2005), now: t0.addingTimeInterval(7), access: .approximate), [], "same area is not resent")
        XCTAssertEqual(s.peerConsent(false, now: t0.addingTimeInterval(8)), [.hidePeers], "teammate withdrew: back to waiting")
        XCTAssertFalse(s.isUploading)
    }

    func testEveryStopReasonStopsRecordingAndSharingInOneTransition() {
        for reason in TeamShareStopReason.allCases {
            var s = TeamAreaShareSession()
            _ = s.optIn(now: t0, access: .precise, peerConsented: true)
            let effects = s.stop(reason)
            XCTAssertTrue(effects.contains(.stopSampling), "\(reason)")
            XCTAssertTrue(effects.contains(.purgeLocal), "\(reason)")
            XCTAssertTrue(effects.contains(.hidePeers), "\(reason)")
            XCTAssertEqual(effects.contains(.revokeOnServer), reason != .serverEnded, "\(reason)")
            XCTAssertFalse(s.isRecording); XCTAssertFalse(s.isUploading); XCTAssertFalse(s.showsIndicator)
            XCTAssertNil(s.lastUploaded, "cleared: nothing to read back")
            XCTAssertEqual(s.stop(reason), [], "idempotent")
            XCTAssertEqual(s.sample(trail(31.2), now: t0, access: .precise), [], "no upload after stop")
        }
    }

    func testExpiryAndPermissionRevokeStopWithoutANewFix() {
        var s = TeamAreaShareSession(ttl: 10 * 60)
        _ = s.optIn(now: t0, access: .precise, peerConsented: true)
        XCTAssertEqual(s.remaining(now: t0.addingTimeInterval(60)), 9 * 60)
        XCTAssertEqual(s.tick(now: t0.addingTimeInterval(9 * 60), access: .precise), [])
        let expired = s.tick(now: t0.addingTimeInterval(10 * 60), access: .precise)
        XCTAssertTrue(expired.contains(.stopSampling) && expired.contains(.revokeOnServer))
        XCTAssertEqual(s.phase, .ended(.expired))
        XCTAssertTrue(s.revokePending)
        s.revokeConfirmed()
        XCTAssertFalse(s.revokePending)

        var r = TeamAreaShareSession()
        _ = r.optIn(now: t0, access: .precise, peerConsented: true)
        let revoked = r.sample(trail(31.2), now: t0.addingTimeInterval(30), access: .denied)
        XCTAssertFalse(revoked.contains { if case .upload = $0 { return true }; return false }, "no upload after revoke")
        XCTAssertEqual(r.phase, .ended(.permissionRevoked))
    }

    func testTTLIsShortAndBounded() {
        XCTAssertLessThanOrEqual(TeamAreaShareSession.defaultTTL, 60 * 60)
        XCTAssertEqual(TeamAreaShareSession(ttl: 24 * 3600).ttl, 2 * 3600)
        XCTAssertEqual(TeamAreaShareSession(ttl: 1).ttl, 60)
    }

    // MARK: fog / roam progress

    func testOnlyOwnRoamFixesWriteFogOrProgress() {
        for source in LocationSampleSource.allCases {
            XCTAssertEqual(RoamProgressWritePolicy.mayWriteFog(source), source == .ownDeviceRoamFix, "\(source)")
            XCTAssertEqual(RoamProgressWritePolicy.mayWriteRoamProgress(source), source == .ownDeviceRoamFix, "\(source)")
        }
        XCTAssertFalse(RoamProgressWritePolicy.mayWriteFog(.studioAreaShare))
        XCTAssertFalse(RoamProgressWritePolicy.mayWriteFog(.teamPeerArea))
    }

    // MARK: latency (measured on the virtual clock, reported in handoff/O9-LOCATION-PRIVACY-1224.md)

    func testTeamSyncVisibilityLatencyIsMeasuredNotAssumed() {
        let steady = TeamShareLatencyFixture().measure()
        let flaky = TeamShareLatencyFixture(failureRate: 0.2).measure()
        print(String(format: "O9 latency steady: n=%ld p50=%.1fs p95=%.1fs max=%.1fs mean=%.1fs",
                     steady.samples, steady.p50, steady.p95, steady.max, steady.mean))
        print(String(format: "O9 latency 20%% failures: n=%ld p50=%.1fs p95=%.1fs max=%.1fs mean=%.1fs",
                     flaky.samples, flaky.p50, flaky.p95, flaky.max, flaky.mean))
        XCTAssertEqual(steady.samples, 2_000)
        // Two independent 12 s polls in series: the median is about one interval, the tail about two.
        XCTAssertGreaterThan(steady.p50, 2, "a 12 s poll cannot give sub-2 s visibility")
        XCTAssertGreaterThan(steady.p50, 9); XCTAssertLessThan(steady.p50, 15)
        XCTAssertGreaterThan(steady.p95, 18); XCTAssertLessThanOrEqual(steady.max, 2 * TeamTrailModel.interval + 1)
        XCTAssertGreaterThan(flaky.p95, steady.p95, "backoff makes the tail longer")
        XCTAssertEqual(TeamShareLatencyFixture().measure(), steady, "deterministic")
    }

    // MARK: model integration (no network: a refusing transport)

    @MainActor func testModelStopsLocallyBeforeTheServerAnswers() async {
        let transport = Refusing()
        let service = PlayerGapService(baseURL: URL(string: "https://fixture.example")!, accountID: 7, token: { "fixture-token" }, transport: transport)
        var clock = t0
        let model = TeamTrailModel(service: service, activityID: 9, ttl: 60, now: { clock }, access: { .precise })
        _ = await model.consent(true)
        XCTAssertFalse(model.canRun, "an unconfirmed opt-in shares nothing")
        XCTAssertFalse(model.showsSharingIndicator)
        clock = clock.addingTimeInterval(120)
        _ = await model.stopSharing(.leftTeam)
        XCTAssertFalse(model.canRun)
        XCTAssertTrue(model.teams.isEmpty)
    }

    @MainActor func testOptInWithoutPermissionNeverTellsTheServerSharingIsOn() async {
        let transport = Recording()
        let service = PlayerGapService(baseURL: URL(string: "https://fixture.example")!, accountID: 7, token: { "fixture-token" }, transport: transport)
        let model = TeamTrailModel(service: service, activityID: 9, access: { .denied })
        let confirmed = await model.consent(true)
        XCTAssertFalse(confirmed)
        XCTAssertFalse(model.canRun)
        XCTAssertFalse(transport.bodies.contains { $0.contains("\"share\":true") }, "no share=true request without permission")
    }

    /// Review #592 point 1: a stop is confirmed only when both the consent-off and the drop succeed.
    @MainActor func testStopIsNotConfirmedWhenConsentOffFails() async {
        let transport = Scripted()
        let service = PlayerGapService(baseURL: URL(string: "https://fixture.example")!, accountID: 7, token: { "fixture-token" }, transport: transport)
        let model = TeamTrailModel(service: service, activityID: 9, access: { .precise })
        transport.consent = #"{"code":200,"data":{"available":true,"share":true,"mutual":true}}"#
        _ = await model.consent(true)
        XCTAssertTrue(model.canRun)
        transport.consent = nil // consent-off fails; the drop succeeds
        let stopped = await model.stopSharing(.playerStopped)
        XCTAssertFalse(stopped)
        XCTAssertFalse(model.canRun, "local stop happens anyway")
        XCTAssertTrue(model.session.revokePending, "keeps retrying until both succeed")
        XCTAssertTrue(model.wantsTick)
        transport.consent = #"{"code":200,"data":{"available":true,"share":false}}"#
        _ = await model.tick(points: [], done: 0)
        XCTAssertFalse(model.session.revokePending)
    }

    /// Review #592 point 2: a missing `mutual` flag is not consent.
    @MainActor func testMissingMutualFlagUploadsNothing() async {
        let transport = Scripted()
        let service = PlayerGapService(baseURL: URL(string: "https://fixture.example")!, accountID: 7, token: { "fixture-token" }, transport: transport)
        let model = TeamTrailModel(service: service, activityID: 9, access: { .precise })
        transport.consent = #"{"code":200,"data":{"available":true,"share":true}}"#
        transport.sync = #"{"code":200,"data":{"available":true,"share":true,"teams":[]}}"#
        _ = await model.consent(true)
        XCTAssertFalse(model.session.isUploading)
        _ = await model.tick(points: trail(31.2), done: 0)
        XCTAssertEqual(transport.lastSyncBody?.contains("[]"), true, "no area without a teammate's consent")
        XCTAssertFalse(model.session.isUploading)
    }

    /// Review #592 point 3: after a relaunch the server may still say share=true; the page shows off, asks again,
    /// and the server is told to stop.
    @MainActor func testRelaunchWithServerSharingOnShowsOffAndStopsTheServer() async {
        let transport = Scripted()
        let service = PlayerGapService(baseURL: URL(string: "https://fixture.example")!, accountID: 7, token: { "fixture-token" }, transport: transport)
        let model = TeamTrailModel(service: service, activityID: 9, access: { .precise })
        transport.state = #"{"code":200,"data":{"available":true,"share":true,"decided":true}}"#
        transport.consent = #"{"code":200,"data":{"available":true,"share":false}}"#
        await model.load()
        XCTAssertFalse(model.state.share)
        XCTAssertTrue(model.needsConsent, "asked again")
        XCTAssertFalse(model.canRun)
        XCTAssertTrue(transport.consentBodies.contains { $0.contains("\"share\":false") })
        XCTAssertEqual(transport.lastSyncBody?.contains("\"finished\":true"), true)
    }

    // MARK: teammates-only team area routes (api/team/area/*)

    private func ms(_ date: Date) -> String { String(Int64(date.timeIntervalSince1970 * 1000)) }
    @MainActor private func scriptedModel(_ transport: Scripted, clock: @escaping () -> Date, waits: [TimeInterval] = [0, 0, 0, 0, 0],
                               service: PlayerGapService? = nil, activityID: Int = 9) -> (TeamTrailModel, PlayerGapService) {
        let service = service ?? PlayerGapService(baseURL: URL(string: "https://api.example.com")!, accountID: 7,
                                                  token: { "fixture-token" }, transport: transport)
        return (TeamTrailModel(service: service, activityID: activityID, now: clock, access: { .precise }, stopRetryWaits: waits), service)
    }

    func testServerExpiryOnlyShortensTheLocalLimit() {
        var s = TeamAreaShareSession()
        _ = s.optIn(now: t0, access: .precise, peerConsented: true)
        XCTAssertEqual(s.serverExpiry(nil, now: t0), [], "missing: the local timer stays")
        XCTAssertEqual(s.remaining(now: t0), 30 * 60)
        XCTAssertEqual(s.serverExpiry(t0.addingTimeInterval(2 * 3600), now: t0), [])
        XCTAssertEqual(s.remaining(now: t0), 30 * 60, "a longer server time never extends the player's yes")
        XCTAssertEqual(s.serverExpiry(t0.addingTimeInterval(10 * 60), now: t0), [])
        XCTAssertEqual(s.remaining(now: t0), 10 * 60, "a shorter server time wins")
        XCTAssertEqual(s.serverExpiry(t0.addingTimeInterval(20 * 60), now: t0), [])
        XCTAssertEqual(s.remaining(now: t0), 10 * 60, "a later reply never extends it again")
        let ended = s.serverExpiry(t0.addingTimeInterval(-1), now: t0)
        XCTAssertTrue(ended.contains(.stopSampling) && ended.contains(.revokeOnServer))
        XCTAssertEqual(s.phase, .ended(.expired))
        var off = TeamAreaShareSession()
        XCTAssertEqual(off.serverExpiry(t0, now: t0), [], "not sharing: nothing to shorten")
    }

    @MainActor func testShorterServerExpiresAtEndsSharingAndTheRowComesBack() async {
        let transport = Scripted()
        var clock = t0
        let (model, _) = scriptedModel(transport, clock: { clock })
        transport.consent = #"{"code":200,"data":{"available":true,"share":true,"decided":true,"mutual":true,"expiresAt":\#(ms(t0.addingTimeInterval(10 * 60)))}}"#
        _ = await model.consent(true)
        XCTAssertTrue(model.canRun)
        XCTAssertEqual(model.remaining(), 10 * 60, "minutes left follow the server's sooner end")
        // A sync with a later expiresAt never extends it.
        transport.sync = #"{"code":200,"data":{"available":true,"share":true,"decided":true,"mutual":true,"expiresAt":\#(ms(t0.addingTimeInterval(40 * 60))),"teams":[]}}"#
        clock = t0.addingTimeInterval(60)
        _ = await model.tick(points: trail(31.2), done: 0)
        XCTAssertEqual(model.remaining(), 9 * 60)
        transport.consent = #"{"code":200,"data":{"available":true,"share":false,"decided":false,"mutual":false,"expiresAt":null}}"#
        clock = t0.addingTimeInterval(10 * 60)
        _ = await model.tick(points: trail(31.2), done: 0)
        XCTAssertFalse(model.canRun)
        XCTAssertFalse(model.showsSharingIndicator)
        XCTAssertFalse(model.state.share)
        XCTAssertTrue(model.needsConsent, "the row to share again comes back")
        XCTAssertTrue(model.decidedThisEntry, "mid-run: only the row asks, the sheet does not open by itself")
        XCTAssertFalse(model.session.revokePending, "the server was told to stop")
        XCTAssertEqual(transport.lastSyncBody?.contains("\"finished\":true"), true)
    }

    @MainActor func testLongerServerExpiresAtIsCappedAtThirtyMinutesFromTheYes() async {
        let transport = Scripted()
        var clock = t0
        let (model, _) = scriptedModel(transport, clock: { clock })
        transport.consent = #"{"code":200,"data":{"available":true,"share":true,"decided":true,"mutual":true,"expiresAt":\#(ms(t0.addingTimeInterval(3 * 3600)))}}"#
        _ = await model.consent(true)
        XCTAssertEqual(model.remaining(), 30 * 60)
        transport.sync = #"{"code":200,"data":{"available":true,"share":true,"decided":true,"mutual":true,"expiresAt":\#(ms(t0.addingTimeInterval(3 * 3600))),"teams":[]}}"#
        clock = t0.addingTimeInterval(29 * 60)
        _ = await model.tick(points: trail(31.2), done: 0)
        XCTAssertTrue(model.canRun)
        transport.consent = #"{"code":200,"data":{"available":true,"share":false,"decided":false}}"#
        clock = t0.addingTimeInterval(30 * 60)
        _ = await model.tick(points: trail(31.2), done: 0)
        XCTAssertFalse(model.canRun, "the local limit ends it even though the server says later")
        XCTAssertTrue(model.needsConsent)
    }

    @MainActor func testMissingExpiresAtKeepsTheLocalTimerAndANewYesStartsANewThirtyMinutes() async {
        let transport = Scripted()
        var clock = t0
        let (model, _) = scriptedModel(transport, clock: { clock })
        transport.consent = #"{"code":200,"data":{"available":true,"share":true,"decided":true,"mutual":true}}"#
        _ = await model.consent(true)
        XCTAssertEqual(model.remaining(), 30 * 60)
        clock = t0.addingTimeInterval(20 * 60)
        _ = await model.tick(points: trail(31.2), done: 0)
        XCTAssertEqual(model.remaining(), 10 * 60, "a sync never extends it")
        _ = await model.consent(true)
        XCTAssertEqual(model.remaining(), 30 * 60, "saying yes again starts a new 30 minutes")
    }

    @MainActor func testDecidedFalseFromSyncEndsSharingAndAsksAgainWithTheRow() async {
        let transport = Scripted()
        let (model, _) = scriptedModel(transport, clock: { self.t0 })
        transport.consent = #"{"code":200,"data":{"available":true,"share":true,"decided":true,"mutual":true}}"#
        _ = await model.consent(true)
        XCTAssertFalse(model.needsConsent)
        transport.sync = #"{"code":200,"data":{"available":true,"share":false,"decided":false,"mutual":false,"expiresAt":null,"teams":[]}}"#
        _ = await model.tick(points: trail(31.2), done: 0)
        XCTAssertFalse(model.canRun)
        XCTAssertTrue(model.needsConsent)
        XCTAssertTrue(model.teams.isEmpty)
        XCTAssertTrue(model.decidedThisEntry)
    }

    @MainActor func testAvailableFalseAloneShowsNothing() async {
        let transport = Scripted()
        let (model, _) = scriptedModel(transport, clock: { self.t0 })
        transport.state = #"{"code":200,"data":{"available":false}}"#
        await model.load()
        XCTAssertEqual(model.state, TeamTrailState())
        XCTAssertFalse(model.needsConsent, "the server switch is off: no row, no sheet")
        XCTAssertFalse(model.canRun)
        XCTAssertEqual(transport.log.count, 1, "nothing else is sent")
        // Mid-share, a switch turned off ends sharing.
        transport.consent = #"{"code":200,"data":{"available":true,"share":true,"decided":true,"mutual":true}}"#
        _ = await model.consent(true)
        transport.sync = #"{"code":200,"data":{"available":false}}"#
        _ = await model.tick(points: trail(31.2), done: 0)
        XCTAssertFalse(model.state.available)
        XCTAssertFalse(model.canRun)
        XCTAssertTrue(model.teams.isEmpty)
    }

    @MainActor func testOlderServerAnswering404IsNotAvailable() async {
        let transport = Scripted()
        transport.status = 404
        transport.state = #"{"timestamp":"x","status":404,"error":"Not Found"}"#
        let (model, _) = scriptedModel(transport, clock: { self.t0 })
        await model.load()
        XCTAssertEqual(model.state, TeamTrailState())
        XCTAssertFalse(model.needsConsent)
        XCTAssertFalse(model.canRun)
    }

    @MainActor func testMutualFalseUploadsNothingAndShowsNoTeammates() async {
        let transport = Scripted()
        let (model, _) = scriptedModel(transport, clock: { self.t0 })
        transport.consent = #"{"code":200,"data":{"available":true,"share":true,"decided":true,"mutual":false}}"#
        transport.sync = #"{"code":200,"data":{"available":true,"share":true,"decided":true,"mutual":false,"teams":[{"key":"m1","name":"小狐","avatar":"","done":1,"pts":[[30.25,120.15]],"ago":5}]}}"#
        _ = await model.consent(true)
        XCTAssertTrue(model.showsSharingIndicator, "waiting for a teammate is still visible")
        _ = await model.tick(points: trail(31.2), done: 0)
        XCTAssertEqual(transport.lastSyncBody?.contains("\"pts\":[]"), true, "no area while no teammate shares")
        XCTAssertFalse(model.session.isUploading)
        XCTAssertTrue(model.teams.isEmpty)
    }

    @MainActor func testFailedStopIsRetriedUntilShareIsNotTrue() async {
        let transport = Scripted()
        let (model, _) = scriptedModel(transport, clock: { self.t0 })
        transport.consent = #"{"code":200,"data":{"available":true,"share":true,"decided":true,"mutual":true}}"#
        transport.sync = #"{"code":200,"data":{"available":true,"share":true,"decided":true,"mutual":true,"teams":[{"key":"m1","name":"小狐","avatar":"","done":1,"pts":[[30.25,120.15]],"ago":5}]}}"#
        _ = await model.consent(true)
        _ = await model.tick(points: trail(31.2), done: 0)
        XCTAssertEqual(model.teams.count, 1)
        let purged = model.purgeGeneration
        transport.log = []
        // An error reply, then a reply that still says share=true, then the confirmed off.
        transport.consentQueue = [nil, #"{"code":200,"data":{"available":true,"share":true}}"#,
                                  #"{"code":200,"data":{"available":true,"share":false,"decided":false,"expiresAt":null}}"#]
        transport.sync = #"{"code":200,"data":{"available":true,"share":false,"decided":false}}"#
        await model.finish(.leftTeam)
        XCTAssertGreaterThan(model.purgeGeneration, purged, "local buffer purged")
        XCTAssertTrue(model.teams.isEmpty, "teammates hidden")
        XCTAssertFalse(model.showsSharingIndicator)
        XCTAssertFalse(model.session.revokePending, "confirmed on the third try")
        let consentOffs = transport.log.filter { $0.hasPrefix("consent") }
        XCTAssertEqual(consentOffs.count, 3)
        XCTAssertTrue(consentOffs.allSatisfy { $0.contains("\"share\":false") }, "nothing but the stop")
        XCTAssertTrue(transport.log.filter { $0.hasPrefix("sync") }.allSatisfy { $0.contains("\"finished\":true") && $0.contains("\"pts\":[]") })
        XCTAssertFalse(transport.log.contains { $0.hasPrefix("state") })
    }

    @MainActor func testFailedStopGivesUpAfterAFixedNumberOfTries() async {
        let transport = Scripted()
        let (model, service) = scriptedModel(transport, clock: { self.t0 })
        transport.consent = #"{"code":200,"data":{"available":true,"share":true,"decided":true,"mutual":true}}"#
        _ = await model.consent(true)
        transport.consent = nil
        transport.consentBodies = []
        await model.finish()
        XCTAssertEqual(transport.consentBodies.count, TeamAreaStopRetry.waits.count)
        XCTAssertLessThanOrEqual(TeamAreaStopRetry.waits.reduce(0, +), 90, "about a minute, not forever")
        XCTAssertFalse(TeamAreaStopRetry.isRunning(service: service, activityID: 9))
        XCTAssertFalse(model.canRun)
    }

    @MainActor func testANewYesIsNotUndoneByAnOldRetry() async {
        let transport = Scripted()
        // The old page's model: its stop keeps failing and waits long between tries.
        let (old, service) = scriptedModel(transport, clock: { self.t0 }, waits: [0, 30, 30, 30, 30])
        transport.consent = #"{"code":200,"data":{"available":true,"share":true,"decided":true,"mutual":true}}"#
        _ = await old.consent(true)
        transport.consent = nil
        let oldStop = Task { await old.finish() }
        for _ in 0..<400 where transport.consentBodies.last?.contains("\"share\":false") != true {
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTAssertTrue(TeamAreaStopRetry.isRunning(service: service, activityID: 9))
        // The player opens the page again and says yes.
        let (fresh, _) = scriptedModel(transport, clock: { self.t0 }, service: service)
        transport.consent = #"{"code":200,"data":{"available":true,"share":true,"decided":true,"mutual":true}}"#
        let yes = await fresh.consent(true)
        XCTAssertTrue(yes)
        await oldStop.value
        XCTAssertFalse(TeamAreaStopRetry.isRunning(service: service, activityID: 9), "the old retry ended")
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(transport.consentBodies.last?.contains("\"share\":true"), true, "no stop after the new yes")
        XCTAssertTrue(fresh.canRun)
    }

    // MARK: late yes after a stop

    private let yesReply = #"{"code":200,"data":{"available":true,"share":true,"decided":true,"mutual":true}}"#
    private let offReply = #"{"code":200,"data":{"available":true,"share":false,"decided":false,"expiresAt":null}}"#

    /// Short polls on the main actor until `done` holds (at most about 2 s).
    @MainActor private func until(_ done: () -> Bool) async {
        for _ in 0..<400 where !done() { try? await Task.sleep(nanoseconds: 5_000_000) }
    }

    @MainActor private func assertEndsWithTheStop(_ transport: Scripted, file: StaticString = #filePath, line: UInt = #line) {
        let last = Array(transport.log.suffix(2))
        XCTAssertEqual(last.count, 2, file: file, line: line)
        XCTAssertEqual(last.first?.hasPrefix("consent"), true, file: file, line: line)
        XCTAssertEqual(last.first?.contains("\"share\":false"), true, "consent off", file: file, line: line)
        XCTAssertEqual(last.last?.hasPrefix("sync"), true, file: file, line: line)
        XCTAssertEqual(last.last?.contains("\"finished\":true"), true, file: file, line: line)
        XCTAssertEqual(last.last?.contains("\"pts\":[]"), true, "nothing but the drop", file: file, line: line)
    }

    @MainActor func testFinishWhileTheYesIsInFlightWinsOverALateShareTrue() async {
        let transport = Scripted()
        let (model, service) = scriptedModel(transport, clock: { self.t0 })
        transport.consentQueue = [yesReply]
        transport.consent = offReply
        transport.holdNextConsent()
        let yes = Task { await model.consent(true) }
        await until { transport.isHolding }
        XCTAssertTrue(transport.isHolding, "the yes is in flight")
        await model.finish()
        transport.release()
        let confirmed = await yes.value
        XCTAssertFalse(confirmed)
        XCTAssertFalse(model.session.isRecording, "the sampler must not start again after the run ended")
        XCTAssertFalse(model.showsSharingIndicator)
        XCTAssertFalse(model.canRun)
        XCTAssertFalse(model.state.share)
        XCTAssertTrue(model.teams.isEmpty)
        XCTAssertFalse(TeamAreaStopRetry.isRunning(service: service, activityID: 9))
        assertEndsWithTheStop(transport)
        let count = transport.log.count
        _ = await model.tick(points: trail(31.2), done: 0)
        XCTAssertEqual(transport.log.count, count, "no upload after the stop")
        XCTAssertFalse(model.session.isRecording)
    }

    @MainActor func testPlayerStopWhileTheYesIsInFlightWinsOverALateShareTrue() async {
        let transport = Scripted()
        let (model, service) = scriptedModel(transport, clock: { self.t0 })
        transport.consentQueue = [yesReply]
        // The player's own off is a decision.
        transport.consent = #"{"code":200,"data":{"available":true,"share":false,"decided":true,"expiresAt":null}}"#
        transport.holdNextConsent()
        let yes = Task { await model.consent(true) }
        await until { transport.isHolding }
        XCTAssertTrue(transport.isHolding, "the yes is in flight")
        _ = await model.stopSharing(.playerStopped)
        transport.release()
        let confirmed = await yes.value
        XCTAssertFalse(confirmed)
        XCTAssertFalse(model.session.isRecording)
        XCTAssertFalse(model.showsSharingIndicator)
        XCTAssertFalse(model.canRun)
        XCTAssertFalse(model.state.share)
        XCTAssertTrue(model.teams.isEmpty)
        XCTAssertFalse(model.needsConsent, "the player decided: off")
        XCTAssertFalse(TeamAreaStopRetry.isRunning(service: service, activityID: 9))
        assertEndsWithTheStop(transport)
        let count = transport.log.count
        _ = await model.tick(points: trail(31.2), done: 0)
        XCTAssertEqual(transport.log.count, count, "no upload after the stop")
    }

    @MainActor func testAFailedYesSendsTheStopAndANewYesIsNotUndoneByIt() async {
        let transport = Scripted()
        let (model, service) = scriptedModel(transport, clock: { self.t0 }, waits: [0, 30, 30, 30, 30])
        // The yes fails (the server may still have stored it), then the stop's first try fails too.
        transport.consentQueue = [nil, nil]
        transport.consent = yesReply
        let first = await model.consent(true)
        XCTAssertFalse(first)
        XCTAssertFalse(model.canRun)
        XCTAssertTrue(TeamAreaStopRetry.isRunning(service: service, activityID: 9), "registered before consent returns")
        await until { transport.log.last?.hasPrefix("sync") == true }
        assertEndsWithTheStop(transport)
        XCTAssertEqual(transport.consentBodies.count, 2)
        XCTAssertTrue(TeamAreaStopRetry.isRunning(service: service, activityID: 9), "waiting for its next try")
        let again = await model.consent(true)
        XCTAssertTrue(again)
        XCTAssertTrue(model.canRun)
        XCTAssertFalse(TeamAreaStopRetry.isRunning(service: service, activityID: 9), "the stop was cancelled first")
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(transport.consentBodies.last?.contains("\"share\":true"), true, "no stop after the new yes")
        XCTAssertEqual(transport.consentBodies.count, 3)
        XCTAssertTrue(model.session.isRecording)
    }

    @MainActor func testFinishWhileWaitingForAnEarlierRetrySendsNoYes() async {
        let transport = Scripted()
        // The old page's model shared; its stop's first try is held in flight and then fails.
        let (old, service) = scriptedModel(transport, clock: { self.t0 }, waits: [0, 30, 30, 30, 30])
        transport.consent = yesReply
        _ = await old.consent(true)
        transport.consent = nil
        transport.holdNextConsent()
        let oldStop = Task { await old.finish() }
        await until { transport.isHolding }
        XCTAssertTrue(transport.isHolding, "the old stop is in flight")
        let mark = transport.consentBodies.count
        // A new page: the yes waits for the old retry to end.
        let (fresh, _) = scriptedModel(transport, clock: { self.t0 }, service: service)
        let yes = Task { await fresh.consent(true) }
        await until { !TeamAreaStopRetry.isRunning(service: service, activityID: 9) }
        XCTAssertFalse(TeamAreaStopRetry.isRunning(service: service, activityID: 9), "the yes cancelled the old retry")
        // The run ends while the yes still waits.
        await fresh.finish()
        transport.consent = offReply
        transport.release()
        let confirmed = await yes.value
        await oldStop.value
        XCTAssertFalse(confirmed)
        await until { !TeamAreaStopRetry.isRunning(service: service, activityID: 9) }
        let after = Array(transport.consentBodies.suffix(from: mark - 1))
        XCTAssertTrue(after.allSatisfy { $0.contains("\"share\":false") }, "no yes at all: \(after)")
        XCTAssertGreaterThanOrEqual(after.count, 2, "the stop that was still owed was sent again")
        assertEndsWithTheStop(transport)
        XCTAssertFalse(fresh.session.isRecording)
        XCTAssertFalse(fresh.showsSharingIndicator)
        XCTAssertFalse(fresh.canRun)
    }

    private final class Scripted: HTTPTransport, @unchecked Sendable {
        var state: String?, consent: String?, sync: String? = #"{"code":200,"data":{"available":true,"share":true,"mutual":true,"teams":[]}}"#
        /// One reply per consent call, used before `consent` (nil: the request fails).
        var consentQueue: [String?] = []
        /// HTTP status for every reply (404: an older server without the team area routes).
        var status = 200
        var consentBodies: [String] = []
        var lastSyncBody: String?
        /// Every request in order: "<last path segment> <body>".
        var log: [String] = []
        /// Holds the reply to the next consent request until `release()`. The request is logged and its reply
        /// picked when it arrives; only the answer waits.
        private let lock = NSLock()
        private var holdNext = false
        private var held: CheckedContinuation<Void, Never>?
        func holdNextConsent() { lock.lock(); holdNext = true; lock.unlock() }
        var isHolding: Bool { lock.lock(); defer { lock.unlock() }; return held != nil }
        func release() {
            lock.lock(); let waiting = held; held = nil; lock.unlock()
            waiting?.resume()
        }
        private func takeHold() -> Bool {
            lock.lock(); defer { lock.unlock() }
            let hold = holdNext; holdNext = false; return hold
        }
        private func park(_ continuation: CheckedContinuation<Void, Never>) { lock.lock(); held = continuation; lock.unlock() }
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            let body = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
            let path = request.url?.path ?? ""
            XCTAssertTrue(path.contains("/api/team/area/"), "only the teammates-only routes: \(path)")
            log.append("\(path.split(separator: "/").last ?? "") \(body)")
            let reply: String?
            var hold = false
            if path.hasSuffix("area/state") { reply = state }
            else if path.hasSuffix("area/consent") {
                consentBodies.append(body)
                reply = consentQueue.isEmpty ? consent : consentQueue.removeFirst()
                hold = takeHold()
            }
            else { lastSyncBody = body; reply = sync }
            if hold { await withCheckedContinuation { park($0) } }
            guard let reply else { throw URLError(.notConnectedToInternet) }
            return (Data(reply.utf8), status)
        }
    }

    private final class Recording: HTTPTransport, @unchecked Sendable {
        var bodies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            bodies.append(String(decoding: request.httpBody ?? Data(), as: UTF8.self))
            return (Data(#"{"code":200,"data":{"available":true,"share":true}}"#.utf8), 200)
        }
    }

    private final class Refusing: HTTPTransport, @unchecked Sendable {
        func send(_ request: URLRequest) async throws -> (Data, Int) { throw URLError(.notConnectedToInternet) }
    }
}
