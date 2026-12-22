import XCTest
@testable import Questify

final class StudioRouteSurveyTests: XCTestCase {
    private typealias Sheet = StudioRouteSurveyRecord
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func site(_ name: String, _ route: StudioStory.Route = .both) -> StudioStory.Scene {
        .init(game: .field, prompt: "私题面", items: "site", payoff: "私回应", route: route,
              clueA: name, clueB: "档案证据\n答案：隐藏答案")
    }

    private var draft: StudioStory {
        .init(title: "私有草稿", style: .paper, scenes: [site("甲公园"), site("乙公园")])
    }

    private func complete(_ story: StudioStory, _ path: Sheet.Path) throws -> Sheet {
        var value = try Sheet(story)
        value.start = "0900"
        value.goal = "30"
        for row in Sheet.rows(path) {
            var sample = Sheet.Sample()
            sample.minutes = "10"
            sample.metres = "520"
            sample.opens = "0900"
            sample.closes = "0930"
            sample.measuredAt = now.addingTimeInterval(-3600)
            sample.reviewThrough = now.addingTimeInterval(3600)
            sample.weather = .dry
            for item in row.checks { sample.checks[item] = .yes }
            value.samples[row.id] = sample
        }
        return value
    }

    func testOnlyAdjacentReachableCandidatesCreateLegsAcrossIndependentBranches() {
        let fork = StudioStory.Scene(game: .fork, prompt: "分支", items: "左\n右", payoff: "继续")
        var next = fork
        next.id = UUID()
        let story = StudioStory(title: "排练", style: .paper, scenes: [
            site("甲站"), fork, site("乙站", .first), site("虚构旧站", .second),
            next, site("丙站", .first), site("丁站", .second), site("戊站")
        ])
        let paths = StudioRehearsalPlan(story: story).routes
        XCTAssertEqual(paths.map { Sheet.rows($0).filter { $0.from != nil }.map(\.id) },
                       [["1-3", "3-6", "6-8"], ["1-3", "3-7", "7-8"], ["1-6", "6-8"], ["1-7", "7-8"]])
        XCTAssertEqual(paths.last?.archiveOnly, [4])
    }

    func testExactClosingTimeAndTwentyPercentToleranceIncludeBothBoundaries() throws {
        let story = draft
        let path = try XCTUnwrap(StudioRehearsalPlan(story: story).routes.first)
        var sheet = try complete(story, path)
        sheet.goal = "25"
        let report = sheet.report(path, now: now)
        XCTAssertEqual(report.total, 30)
        XCTAssertEqual(report.distance, 520)
        XCTAssertTrue(report.risks.isEmpty)
        XCTAssertTrue(report.pending.isEmpty)
        sheet.goal = "24"
        sheet.samples["2"]?.closes = "0929"
        XCTAssertEqual(sheet.report(path, now: now).risks.count, 2)
        sheet.samples["2"]?.closes = "0930"
        sheet.goal = "35"
        sheet.samples["1"]?.minutes = "8"
        XCTAssertTrue(sheet.report(path, now: now).risks.isEmpty)
        sheet.samples["1"]?.minutes = "7"
        XCTAssertEqual(sheet.report(path, now: now).risks.count, 1)
    }

    func testNoInventedArrivalForMissingWalkAndMapEstimateNeverCountsAsFieldEvidence() throws {
        let story = draft
        let path = try XCTUnwrap(StudioRehearsalPlan(story: story).routes.first)
        var sheet = try complete(story, path)
        sheet.samples["1-2"] = .init()
        let missing = sheet.report(path, now: now)
        XCTAssertNil(missing.total)
        XCTAssertNil(missing.distance)
        XCTAssertTrue(missing.pending.contains(where: { $0.contains("到离时间待核") }))
        sheet.samples["1-2"]?.estimate = .init(seconds: 541, distance: 507.2)
        let estimated = sheet.report(path, now: now)
        XCTAssertEqual(estimated.total, 30)
        XCTAssertEqual(estimated.distance, 508)
        XCTAssertFalse(estimated.pending.isEmpty)
        XCTAssertTrue(estimated.details.contains(where: { $0.contains("Apple 地图估算") }))
        XCTAssertNil(Sheet.Estimate(seconds: .infinity, distance: 324))
        XCTAssertNil(Sheet.Estimate(seconds: 50, distance: .nan))
        XCTAssertNil(Sheet.Estimate(seconds: 50, distance: 0))
    }

    func testWeatherAccessAndExpiredOrFutureAttestationsRemainDistinct() throws {
        let story = draft
        let path = try XCTUnwrap(StudioRehearsalPlan(story: story).routes.first)
        var sheet = try complete(story, path)
        sheet.samples["1"]?.weather = .hazard
        sheet.samples["1-2"]?.checks[.mobility] = .no
        sheet.samples["2"]?.checks[.fallback] = .unknown
        let report = sheet.report(path, now: now)
        XCTAssertEqual(report.risks.count, 2)
        XCTAssertEqual(report.pending.count, 1)
        XCTAssertGreaterThan(sheet.report(path, now: now.addingTimeInterval(3601)).pending.count, 1)
        XCTAssertGreaterThan(sheet.report(path, now: now.addingTimeInterval(-3601)).pending.count, 1)
        XCTAssertNil(Sheet.clock("2460"))
        XCTAssertNil(Sheet.clock("2400"))
        XCTAssertEqual(Sheet.clock("2400", end: true), 1440)
        sheet.start = "2350"
        XCTAssertTrue(sheet.report(path, now: now).pending.contains(where: { $0.contains("跨日") }))
    }

    func testLandmarkQueryAndChecklistCannotForwardArbitraryStoryText() throws {
        XCTAssertEqual(Sheet.publicQuery("  上海 人民公园 "), "上海 人民公园")
        for key in ["虚构车站", "地址\n答案", "公寓楼", "A@B.com", "电话12345678901", "31.02,121.32", "https://example.invalid"] {
            XCTAssertNil(Sheet.publicQuery(key))
        }
        let story = StudioStory(title: "私有草稿", style: .paper, scenes: [
            .init(game: .fork, prompt: "私题面", items: "私有路线\n另一条", payoff: "后续"),
            site("仅查档旧街", .first), site("未核验旧城", .second)
        ])
        let paths = StudioRehearsalPlan(story: story).routes
        let sheet = try complete(story, try XCTUnwrap(paths.first))
        let text = sheet.checklist(paths, now: now)
        XCTAssertTrue(text.contains("替换绑定"))
        XCTAssertTrue(text.contains("没有现场候选"))
        for secret in [story.title, "私题面", "私有路线", "私回应", "旧街", "旧城", "档案证据", "隐藏答案", sheet.digest] {
            XCTAssertFalse(text.contains(secret))
        }
    }

    func testSavedRecordIsBoundToAllDraftBytesEvenWithSameSceneIDs() throws {
        var story = draft
        let path = try XCTUnwrap(StudioRehearsalPlan(story: story).routes.first)
        let sheet = try complete(story, path)
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try sheet.save(in: folder)
        XCTAssertEqual(try Sheet.load(story, in: folder), sheet)
        story.scenes[0].clueB = "档案证据\n答案：另一解"
        XCTAssertTrue(try Sheet.load(story, in: folder).samples.isEmpty)
        let other = try Sheet(story)
        try FileManager.default.copyItem(at: folder.appending(path: sheet.digest + ".json"),
                                         to: folder.appending(path: other.digest + ".json"))
        XCTAssertThrowsError(try Sheet.load(story, in: folder))
    }
}
