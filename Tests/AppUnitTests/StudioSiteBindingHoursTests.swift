#if DEBUG
import CryptoKit
import XCTest
@testable import Questify

final class StudioSiteBindingHoursTests: XCTestCase {
    @MainActor func testReviewedPublicPlaceSearchOnlyUsesAuthorizedRequestAndForwardCursor() throws {
        typealias Search = StudioSiteBindingRoute.Search
        typealias Place = StudioPlacePage.Place
        let base = URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)!
        let submission = UUID(), project = UUID(), scene = UUID()
        let digest = String(repeating: "a", count: 64)
        let input = Search(submissionId: submission, projectId: project, version: 3,
                           sceneId: scene, city: "SH", query: "外滩", afterId: 100)
        XCTAssertTrue(input.valid)
        let request = try StudioRemoteRoute.site(.search(input)).request(baseURL: base, token: "unit")
        let url = try XCTUnwrap(request.url)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(url, base.appendingPathComponent("api/studio/sites/search"))
        XCTAssertNil(url.query)
        XCTAssertNil(url.fragment)
        XCTAssertFalse(try XCTUnwrap(url.absoluteString.removingPercentEncoding).contains(input.query))
        XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
        XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
        let previous = TestHostOnlyRouteAdmission.testHostActive
        defer { TestHostOnlyRouteAdmission.testHostActive = previous }
        TestHostOnlyRouteAdmission.testHostActive = true
        try TestHostOnlyRouteAdmission.$studioRequest.withValue(request) {
            try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request)
            var changed = request
            changed.httpBody = Data()
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(changed))
        }

        let body = try XCTUnwrap(request.httpBody)
        XCTAssertEqual(try JSONDecoder().decode(Search.self, from: body), input)
        var fields = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(Set(fields.keys), Set(["submissionId", "projectId", "version",
                                              "sceneId", "city", "query", "afterId"]))
        XCTAssertEqual(fields["query"] as? String, "外滩")
        XCTAssertEqual(fields["afterId"] as? Int, 100)
        var extra = request
        fields["confirmVisit"] = true
        extra.httpBody = try JSONSerialization.data(withJSONObject: fields)
        XCTAssertFalse(StudioRemoteRoute.accepts(extra, baseURL: base))

        let boundary = String(repeating: "\u{20000}", count: 48)
        for city in ["SH", "BJ", "HZ", "CD", "XA", "CQ", "SZ", "GZ", "WH", "HK", "XM"] {
            let first = Search(submissionId: submission, projectId: project, version: 3,
                               sceneId: scene, city: city, query: boundary, afterId: nil)
            XCTAssertTrue(first.valid, city)
        }
        let invalid: [(String, String, Int?)] = [
            ("XX", "外滩", nil), ("sh", "外滩", nil), ("SH", "", nil),
            ("SH", "\u{20000}", nil), ("SH", boundary + "路", nil),
            ("SH", " 外滩", nil), ("SH", "外滩\u{3000}", nil),
            ("SH", "外\n滩", nil), ("SH", "外\u{0000}滩", nil),
            ("SH", "https://example.com", nil), ("SH", "test@example.com", nil),
            ("SH", "13800138000", nil), ("SH", "外滩", 0), ("SH", "外滩", -1)
        ]
        for (city, query, cursor) in invalid {
            let bad = Search(submissionId: submission, projectId: project, version: 3,
                             sceneId: scene, city: city, query: query, afterId: cursor)
            XCTAssertFalse(bad.valid)
            var malformed = request
            malformed.httpBody = try JSONEncoder().encode(bad)
            XCTAssertFalse(StudioRemoteRoute.accepts(malformed, baseURL: base))
        }

        let places = (101...121).map { Place(placeId: $0, name: "外滩步道\($0)", address: "中山东一路") }
        let a = places[0], b = places[1]
        XCTAssertEqual(a.id, a.placeId)
        let pages: [([Place], Int?, Bool)] = [
            ([], 120, true), ([], nil, true), ([a, b], 120, true), ([a, b], nil, true),
            (Array(places.prefix(20)), 120, true), (places, nil, false),
            ([a, a], 120, false), ([b, a], 120, false),
            ([Place(placeId: 100, name: "外滩", address: "中山东一路")], nil, false),
            ([], 100, false), ([], 99, false), ([a, b], 101, false)
        ]
        for (items, next, expected) in pages {
            let page = StudioPlacePage(submissionId: submission, digest: digest, sceneId: scene,
                                       city: "SH", items: items, nextAfterId: next)
            XCTAssertEqual(page.matches(input, digest: digest), expected,
                           "ids=\(items.map(\.placeId)), next=\(String(describing: next))")
        }
        let mismatches: [(UUID, String, UUID, String)] = [
            (UUID(), digest, scene, "SH"), (submission, String(repeating: "b", count: 64), scene, "SH"),
            (submission, digest, UUID(), "SH"), (submission, digest, scene, "BJ")
        ]
        for (sid, hash, sceneId, city) in mismatches {
            let page = StudioPlacePage(submissionId: sid, digest: hash, sceneId: sceneId,
                                       city: city, items: [a], nextAfterId: nil)
            XCTAssertFalse(page.matches(input, digest: digest))
        }
    }

    private typealias Command = StudioSiteBindingRoute.Command
    private let submission = UUID(), project = UUID(), scene = UUID(), binding = UUID()

    func testApprovedSiteAccessRequiresSameOwnerCopyAndFreshStatusEvenBeyondVaultLimit() throws {
        let story = StudioStory.ferry()
        let data = try story.encodedFile()
        let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        let other = String(repeating: "0", count: 64)
        let vault = UUID()
        let item = StudioReleasePage.Item(id: 20, submissionId: submission, title: story.title, version: 7,
                                          digest: hash, revision: 0, listed: false, runs: nil, completed: nil)
        func source(_ id: UUID? = nil, version: Int = 7, digest: String? = nil,
                    suffix: String = "", owner: Int = 23) -> StudioReleaseSiteSource? {
            let copy = StudioManuscript(submissionId: id ?? submission, vaultId: vault, projectId: project,
                                        version: version, digest: digest ?? hash,
                                        document: String(decoding: data, as: UTF8.self) + suffix)
            return StudioReleaseSiteSource(owner: owner, item: item, copy: copy)
        }
        XCTAssertNil(source(UUID()))
        XCTAssertNil(source(version: 6))
        XCTAssertNil(source(digest: other))
        XCTAssertNil(source(suffix: " "))
        XCTAssertNil(source(owner: 0))
        let bound = try XCTUnwrap(source())
        guard case .submissionStatus(let lineage, let work, let number) = bound.statusRoute else {
            return XCTFail("Expected retained submission lookup")
        }
        XCTAssertEqual(lineage, vault)
        XCTAssertEqual(work, project)
        XCTAssertEqual(number, 7)
        func accepts(_ status: StudioReviewReceipt.Status = .approved, id: UUID? = nil,
                     lineage: UUID? = nil, work: UUID? = nil, version: Int = 7,
                     digest: String? = nil, viewer: Int? = 23) -> Bool {
            bound.matches(.init(submissionId: id ?? submission, vaultId: lineage ?? vault, projectId: work ?? project,
                                version: version, status: status, digest: digest ?? hash, feedback: nil), viewer: viewer)
        }
        XCTAssertTrue(accepts())
        XCTAssertFalse(accepts(.pending))
        XCTAssertFalse(accepts(.withdrawn))
        XCTAssertFalse(accepts(.rejected))
        XCTAssertFalse(accepts(viewer: nil))
        XCTAssertFalse(accepts(viewer: 24))
        XCTAssertFalse(accepts(id: UUID()))
        XCTAssertFalse(accepts(lineage: UUID()))
        XCTAssertFalse(accepts(work: UUID()))
        XCTAssertFalse(accepts(version: 8))
        XCTAssertFalse(accepts(digest: other))
    }

    private func candidate(end: String = "02:00", dates: [String]? = nil) -> Command {
        Command(submissionId: submission, projectId: project, version: 1, sceneId: scene,
                requestId: UUID(), expectedRevision: 0, mode: "candidate", placeId: 42,
                observation: "广场停稳", accessibleAlternative: "室内查档",
                opensAt: "22:00", closesAt: end, closedDates: dates)
    }

    func testOvernightSupportsRealCalendarDaysAndLegacyRequests() throws {
        XCTAssertTrue(candidate().valid)
        XCTAssertFalse(candidate(end: "22:00").valid)
        XCTAssertFalse(candidate(end: "24:00").valid)
        XCTAssertFalse(candidate(dates: ["2026-02-29"]).valid)
        XCTAssertFalse(candidate(dates: ["2028-02-29", "2028-02-29"]).valid)
        XCTAssertTrue(candidate(dates: ["2028-02-29"]).valid)
        let encoded = try JSONEncoder().encode(candidate())
        XCTAssertFalse(String(decoding: encoded, as: UTF8.self).contains("closedDates"))
        XCTAssertTrue(try JSONDecoder().decode(Command.self, from: encoded).valid)
    }

    func testClosureConfirmationCannotReopenOtherDatesOrChangeVerifiedPlace() throws {
        func snapshot(_ revision: Int, _ dates: [String], place: Int = 42) throws -> StudioSiteBindingStatus {
            let json: [String: Any] = [
                "submissionId": submission.uuidString, "projectId": project.uuidString, "version": 1,
                "sceneId": scene.uuidString, "bindingId": binding.uuidString, "bindingRevision": revision,
                "placeId": place, "mode": "reviewed", "canVisit": false, "validUntil": 1_900_000_000_000,
                "opensAt": "22:00", "closesAt": "02:00", "closedDates": dates
            ]
            return try JSONDecoder().decode(StudioSiteBindingStatus.self,
                                            from: JSONSerialization.data(withJSONObject: json))
        }
        let previous = try snapshot(2, ["2026-12-24"])
        var restriction = Command(submissionId: submission, projectId: project, version: 1, sceneId: scene,
                                  requestId: UUID(), expectedRevision: 2, mode: "closures", placeId: nil,
                                  observation: nil, accessibleAlternative: nil, opensAt: nil, closesAt: nil)
        XCTAssertFalse(restriction.valid)
        restriction.closedDates = ["2026-12-25"]
        XCTAssertTrue(restriction.valid)
        let days = ["2026-12-24", "2026-12-25"]
        XCTAssertTrue(try snapshot(3, days).confirms(restriction, after: previous))
        XCTAssertFalse(try snapshot(3, ["2026-12-25"]).confirms(restriction, after: previous))
        XCTAssertFalse(try snapshot(3, days, place: 43).confirms(restriction, after: previous))
        XCTAssertFalse(try snapshot(4, days).confirms(restriction, after: previous))
    }
}
#endif
