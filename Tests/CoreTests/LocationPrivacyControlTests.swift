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

    private final class Scripted: HTTPTransport, @unchecked Sendable {
        var state: String?, consent: String?, sync: String? = #"{"code":200,"data":{"available":true,"share":true,"mutual":true,"teams":[]}}"#
        var consentBodies: [String] = []
        var lastSyncBody: String?
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            let body = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
            let path = request.url?.path ?? ""
            let reply: String?
            if path.hasSuffix("trail/state") { reply = state }
            else if path.hasSuffix("trail/consent") { consentBodies.append(body); reply = consent }
            else { lastSyncBody = body; reply = sync }
            guard let reply else { throw URLError(.notConnectedToInternet) }
            return (Data(reply.utf8), 200)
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
