import Foundation
import Testing
@testable import QuestifyCore

/// T2 (wave-1224): location privacy helpers — coarsening, banding and consent gating. Coordinates are synthetic.
private func consent(_ event: String?, version: String? = "v2.1", scene: String = "home_city_location",
                     docType: String = "privacy_policy", scopeId: Int? = nil) -> ComplianceConsent {
    ComplianceConsent(docType: docType, docVersion: version, scene: scene, scopeType: scopeId == nil ? nil : "MERCHANT",
                      scopeId: scopeId, eventType: event, occurredAt: nil)
}

@Suite("T2 home-city location consent")
struct T2HomeCityConsentTests {
    @Test("No row asks; a current agreement or a revoke hides the card; anything else asks")
    func shouldAsk() {
        #expect(HomeCityLocationConsentRecord.shouldAsk(.init(consent: nil, requestID: nil)))
        #expect(!HomeCityLocationConsentRecord.shouldAsk(.init(consent: consent("AGREE"), requestID: "r1")))
        #expect(!HomeCityLocationConsentRecord.shouldAsk(.init(consent: consent("REVOKE"), requestID: nil)))
        // Agreement to an older policy, without a request id, or to a different scene asks again.
        #expect(HomeCityLocationConsentRecord.shouldAsk(.init(consent: consent("AGREE", version: "v1.0"), requestID: "r1")))
        #expect(HomeCityLocationConsentRecord.shouldAsk(.init(consent: consent("AGREE"), requestID: "  ")))
        #expect(HomeCityLocationConsentRecord.shouldAsk(.init(consent: consent("AGREE", scene: "roam_location"), requestID: "r1")))
        #expect(HomeCityLocationConsentRecord.shouldAsk(.init(consent: consent("AGREE", scopeId: 4), requestID: "r1")))
        #expect(HomeCityLocationConsentRecord.shouldAsk(.init(consent: consent("SOMETHING"), requestID: "r1")))
    }

    @Test("Revoke stops a locate silently; other rows do not")
    func revoked() {
        #expect(HomeCityLocationConsentRecord.isRevoked(.init(consent: consent("REVOKE"), requestID: nil)))
        #expect(!HomeCityLocationConsentRecord.isRevoked(.init(consent: consent("AGREE"), requestID: "r")))
        #expect(!HomeCityLocationConsentRecord.isRevoked(.init(consent: nil, requestID: nil)))
        #expect(!HomeCityLocationConsentRecord.isRevoked(.init(consent: consent("REVOKE", scene: "roam_location"), requestID: nil)))
    }

    @Test("Expected request id: empty with no row, the trimmed id with a well-formed row, malformed otherwise")
    func expectedRequestID() throws {
        #expect(try HomeCityLocationConsentRecord.expectedRequestID(nil, rawRequestID: nil) == "")
        #expect(throws: ComplianceFailure.malformed) { try HomeCityLocationConsentRecord.expectedRequestID(nil, rawRequestID: "r") }
        #expect(try HomeCityLocationConsentRecord.expectedRequestID(consent("AGREE"), rawRequestID: " r9 ") == "r9")
        #expect(try HomeCityLocationConsentRecord.expectedRequestID(consent("REVOKE", scene: "roam_location"), rawRequestID: "r",
                                                                     scene: "roam_location") == "r")
        for (row, raw) in [(consent("AGREE"), nil), (consent("AGREE"), 7 as Any?), (consent("AGREE"), "  " as Any?),
                           (consent("AGREE", version: " "), "r" as Any?), (consent("OTHER"), "r" as Any?),
                           (consent("AGREE", scopeId: 3), "r" as Any?), (consent("AGREE", docType: "x"), "r" as Any?)] {
            #expect(throws: ComplianceFailure.malformed) { try HomeCityLocationConsentRecord.expectedRequestID(row, rawRequestID: raw) }
        }
    }

    @Test("A location agree is accepted only with the echoed request id and the current policy version")
    func echo() {
        let current = consent("AGREE")
        #expect(HomeCityLocationConsentRecord.acceptsEcho(current, subject: .homeCityLocation, event: .agree, requestID: "r", rawRequestID: "r"))
        #expect(!HomeCityLocationConsentRecord.acceptsEcho(current, subject: .homeCityLocation, event: .agree, requestID: "r", rawRequestID: "s"))
        #expect(!HomeCityLocationConsentRecord.acceptsEcho(current, subject: .homeCityLocation, event: .agree, requestID: "r", rawRequestID: nil))
        #expect(!HomeCityLocationConsentRecord.acceptsEcho(consent("AGREE", version: "v2.0"), subject: .homeCityLocation, event: .agree,
                                                           requestID: "r", rawRequestID: "r"))
        #expect(!HomeCityLocationConsentRecord.acceptsEcho(current, subject: .roamLocation, event: .agree, requestID: "r", rawRequestID: "r"))
        // Revokes and non-location scenes do not depend on the echo.
        #expect(HomeCityLocationConsentRecord.acceptsEcho(current, subject: .homeCityLocation, event: .revoke, requestID: "r", rawRequestID: nil))
        #expect(HomeCityLocationConsentRecord.acceptsEcho(current, subject: .signup, event: .agree, requestID: "r", rawRequestID: nil))
    }

    @Test("City labels: blank and UNKNOWN are a dash, never a city")
    func cityLabel() {
        #expect(HomeCityLocationConsentRecord.cityLabel(nil) == "—")
        #expect(HomeCityLocationConsentRecord.cityLabel("  ") == "—")
        #expect(HomeCityLocationConsentRecord.cityLabel("unknown") == "—")
        #expect(HomeCityLocationConsentRecord.cityLabel(" 西安 ") == "西安")
    }
}

@Suite("T2 location share gating")
struct T2LocationShareTests {
    @Test("Precise grants stay disabled until reviewed")
    func featureFlag() {
        var draft = LocationShareDraft()
        draft.choose(audience: .team(3))
        LocationShareDisclosure.allCases.forEach { draft.acknowledge($0) }
        #expect(draft.missingDisclosures.isEmpty)
        #expect(throws: LocationShareFailure.featureDisabled) { try draft.request(consentVersion: "v1") }
    }

    @Test("Defaults are the most private choice; changing a choice withdraws its acknowledgement")
    func draftAcknowledgements() {
        var draft = LocationShareDraft()
        #expect(draft.precision == .distanceOnly && draft.duration == .fifteenMinutes && draft.audience == nil)
        LocationShareDisclosure.allCases.forEach { draft.acknowledge($0) }
        draft.choose(precision: .distanceOnly)
        #expect(draft.missingDisclosures.isEmpty)
        draft.choose(precision: .exact)
        #expect(draft.missingDisclosures == [.precision])
        draft.choose(audience: .member(2))
        #expect(Set(draft.missingDisclosures) == [.precision, .audience])
        draft.choose(duration: .oneHour)
        #expect(Set(draft.missingDisclosures) == [.precision, .audience, .duration])
        #expect(!LocationShareAudience.member(0).isValid && LocationShareAudience.team(1).isValid)
    }

    static let start = Date(timeIntervalSince1970: 1_800_000_000)
    static func grant(_ id: String = "g", precision: LocationSharePrecision = .coarse, minutes: Double = 15,
                      status: LocationShareGrant.Status = .active, version: Int = 1) -> LocationShareGrant {
        .init(grantID: id, audience: .team(1), precision: precision, startsAt: start,
              expiresAt: start.addingTimeInterval(minutes * 60), status: status, version: version)
    }
    static func request() -> LocationShareGrantRequest {
        .init(requestID: UUID(), audience: .team(1), precision: .coarse, purpose: .teamActivity, duration: .fifteenMinutes,
              consentVersion: "v1", background: false)
    }

    @Test("Owner: stop wins over a late create response")
    func stopWins() {
        var owner = LocationShareOwnerState()
        let request = Self.request()
        do { let ok = owner.begin(request); #expect(ok) }
        do { let ok = owner.begin(Self.request()); #expect(!ok) }
        owner.stop()
        owner.finishCreate(request.requestID, grant: Self.grant())
        #expect(!owner.isSharing)
        owner.finishRevoke()
        #expect(owner.phase == .off)
    }

    @Test("Owner: a grant expires locally; session change ends sharing at once")
    func ownerLifecycle() {
        var owner = LocationShareOwnerState()
        let request = Self.request()
        owner.begin(request)
        owner.finishCreate(UUID(), grant: Self.grant())
        #expect(owner.phase == .requesting(request.requestID))
        owner.finishCreate(request.requestID, grant: Self.grant())
        #expect(owner.isSharing)
        owner.expireIfNeeded(now: Self.start.addingTimeInterval(60))
        #expect(owner.isSharing)
        owner.expireIfNeeded(now: Self.start.addingTimeInterval(15 * 60))
        #expect(owner.phase == .off)

        var other = LocationShareOwnerState()
        let second = Self.request()
        other.begin(second)
        other.endForSessionChange()
        other.finishCreate(second.requestID, grant: Self.grant())
        #expect(other.phase == .off)
        var unknown = LocationShareOwnerState()
        let third = Self.request()
        unknown.begin(third)
        unknown.finishCreate(third.requestID, grant: nil)
        #expect(unknown.phase == .unknown)
        unknown.stop()
        #expect(unknown.phase == .revoking(""))
    }

    static func point(accuracy: Double?) throws -> MapCoordinateObservation {
        try MapCoordinateObservation(latitude: 34.26, longitude: 108.94, datum: .wgs84, source: .backend, accuracyMeters: accuracy)
    }

    @Test("Receiver: distance-only grants never accept a point; points need an accuracy")
    func precisionEnforced() throws {
        var board = SharedPeerLocationBoard()
        board.replaceGrants([Self.grant("d", precision: .distanceOnly), Self.grant("c", precision: .coarse)], now: Self.start)
        let now = Self.start.addingTimeInterval(30)
        #expect(throws: LocationShareFailure.precisionViolation) {
            try board.apply(.init(grantID: "d", ownerID: 1, revision: 1, payload: .point(try Self.point(accuracy: 500)), observedAt: now), now: now)
        }
        try board.apply(.init(grantID: "d", ownerID: 1, revision: 1, payload: .band(.under1km), observedAt: now), now: now)
        #expect(throws: LocationShareFailure.precisionViolation) {
            try board.apply(.init(grantID: "c", ownerID: 1, revision: 1, payload: .point(try Self.point(accuracy: nil)), observedAt: now), now: now)
        }
        try board.apply(.init(grantID: "c", ownerID: 1, revision: 1, payload: .point(try Self.point(accuracy: 500)), observedAt: now), now: now)
        #expect(board.latest.count == 2)
    }

    @Test("Receiver: unknown, revoked and expired grants are refused; out-of-order updates rejected")
    func authorization() throws {
        var board = SharedPeerLocationBoard()
        let now = Self.start.addingTimeInterval(30)
        let update = SharedPeerLocation(grantID: "g", ownerID: 1, revision: 2, payload: .band(.under500m), observedAt: now)
        #expect(throws: LocationShareFailure.notAuthorized) { try board.apply(update, now: now) }
        board.replaceGrants([Self.grant(version: 1), Self.grant(minutes: 30, version: 2), Self.grant("old", status: .revoked)], now: Self.start)
        #expect(board.grants.keys.sorted() == ["g"])
        #expect(board.grants["g"]?.version == 2)
        try board.apply(update, now: now)
        #expect(throws: LocationShareFailure.outOfOrder) {
            try board.apply(.init(grantID: "g", ownerID: 1, revision: 2, payload: .band(.under1km), observedAt: now), now: now)
        }
        #expect(throws: LocationShareFailure.stale) {
            try board.apply(.init(grantID: "g", ownerID: 1, revision: 3, payload: .band(.under1km), observedAt: now.addingTimeInterval(120)), now: now)
        }
        #expect(!board.isStale(grantID: "g", now: now.addingTimeInterval(10), maxAge: 60))
        #expect(board.isStale(grantID: "g", now: now.addingTimeInterval(61), maxAge: 60))
        board.revoke(grantID: "g")
        #expect(board.latest.isEmpty && board.isStale(grantID: "g", now: now, maxAge: 60))
        // A refresh that drops a grant removes its last position at once.
        board.replaceGrants([Self.grant("h")], now: Self.start)
        try board.apply(.init(grantID: "h", ownerID: 1, revision: 1, payload: .band(.beyond3km), observedAt: now), now: now)
        board.replaceGrants([], now: now)
        #expect(board.latest.isEmpty)
        let late = Self.start.addingTimeInterval(16 * 60)
        #expect(throws: LocationShareFailure.notAuthorized) { try board.apply(update, now: late) }
    }

    @Test("Distance bands are coarse and refuse invalid input", arguments: [
        (0.0, MapDistanceBand.under500m), (499.9, .under500m), (500, .under1km), (999, .under1km), (1_000, .under3km),
        (2_999, .under3km), (3_000, .beyond3km), (1e7, .beyond3km),
    ] as [(Double, MapDistanceBand)])
    func bands(_ meters: Double, _ band: MapDistanceBand) {
        #expect(MapDistanceBand.band(meters: meters) == band)
    }

    @Test("Invalid distances have no band")
    func invalidBands() {
        #expect(MapDistanceBand.band(meters: -1) == nil)
        #expect(MapDistanceBand.band(meters: .nan) == nil)
        #expect(MapDistanceBand.band(meters: .infinity) == nil)
        #expect(PersonalLocationShareDistanceBanding.band(observerLatitude: 91, observerLongitude: 0, latitude: 0, longitude: 0) == nil)
        #expect(PersonalLocationShareDistanceBanding.band(observerLatitude: 34.26, observerLongitude: 108.94,
                                                          latitude: 34.26, longitude: 108.94) == .under500m)
        // ~1.1 km north.
        #expect(PersonalLocationShareDistanceBanding.band(observerLatitude: 34.26, observerLongitude: 108.94,
                                                          latitude: 34.27, longitude: 108.94) == .under3km)
    }
}

@Suite("T2 coarse fix rendering")
struct T2FixRendererTests {
    static func renderer(step: Double = 0.01, places: [PersonalLocationShareSensitivePlace] = []) throws -> PersonalLocationShareFixRenderer {
        try PersonalLocationShareFixRenderer(latitudeStep: step, longitudeStep: step, sensitivePlaces: .init(places: places))
    }

    @Test("Strangers only ever see the cell centre, within half a step of the fix")
    func strangersAreCoarse() throws {
        let renderer = try Self.renderer()
        for (lat, lon) in [(34.2617, 108.9423), (-33.8688, -151.2093), (0.0, 0.0), (89.999, 179.999), (-90.0, -180.0), (90.0, 180.0)] {
            for mode in [PersonalLocationShareMode.exact, .coarse] {
                guard case .coarse(let cLat, let cLon) = renderer.render(latitude: lat, longitude: lon, mode: mode, layer: .stranger) else {
                    Issue.record("stranger saw a non-coarse fix"); continue
                }
                #expect(abs(cLat - lat) <= 0.005 + 1e-9 && abs(cLon - lon) <= 0.005 + 1e-9, "\(lat),\(lon) → \(cLat),\(cLon)")
                #expect((-90...90).contains(cLat) && (-180...180).contains(cLon))
            }
        }
    }

    @Test("Two fixes in the same cell are indistinguishable")
    func sameCellSameOutput() throws {
        let renderer = try Self.renderer()
        #expect(renderer.render(latitude: 34.2601, longitude: 108.9401, mode: .exact, layer: .stranger)
                == renderer.render(latitude: 34.2699, longitude: 108.9499, mode: .exact, layer: .stranger))
    }

    @Test("Friends see exact only in exact mode and outside sensitive places; a coarse fix is never upgraded")
    func friends() throws {
        let home = try PersonalLocationShareSensitivePlace(id: "home", latitude: 34.2617, longitude: 108.9423, radiusMeters: 200)
        let renderer = try Self.renderer(places: [home])
        #expect(renderer.render(latitude: 34.30, longitude: 108.99, mode: .exact, layer: .friend) == .exact(latitude: 34.30, longitude: 108.99))
        if case .exact = renderer.render(latitude: 34.30, longitude: 108.99, mode: .coarse, layer: .friend) { Issue.record("coarse upgraded") }
        if case .exact = renderer.render(latitude: 34.2618, longitude: 108.9424, mode: .exact, layer: .friend) { Issue.record("home shown exactly") }
        #expect(renderer.render(latitude: 120, longitude: 0, mode: .exact, layer: .friend) == .withheld)
        #expect(renderer.render(latitude: .nan, longitude: 0, mode: .exact, layer: .stranger) == .withheld)
    }

    @Test("Steps outside (0, 180] / (0, 360] and bad sensitive places are refused")
    func invalidContracts() {
        for step in [0.0, -1, .nan, .infinity, 181] {
            #expect(throws: PersonalLocationShareFailure.invalidContract) {
                try PersonalLocationShareFixRenderer(latitudeStep: step, longitudeStep: 1, sensitivePlaces: .init(places: []))
            }
        }
        #expect(throws: PersonalLocationShareFailure.invalidContract) {
            try PersonalLocationShareSensitivePlace(id: "", latitude: 0, longitude: 0, radiusMeters: 1)
        }
        #expect(throws: PersonalLocationShareFailure.invalidContract) {
            try PersonalLocationShareSensitivePlace(id: "x", latitude: 0, longitude: 0, radiusMeters: 0)
        }
    }
}
