import CoreLocation
import XCTest
@testable import Questify

final class StudioSiteTests: XCTestCase {
    #if DEBUG
    func testPreviewCapabilitiesRejectMissingAndFutureAdapters() {
        let story = StudioStory(title: "信封", style: .paper, scenes: [
            .init(game: .shake, prompt: "打开信封", payoff: "一封信")
        ])
        var report = StudioRemoteReport(playable: true, issues: [], paths: [.init(route: .both, scenes: [1])])
        report.requiredGames = []
        XCTAssertFalse(report.matches(story))
        for version in [1, 2] {
            report.requiredGames = [.init(key: "shake", input: "none", resolution: "local",
                                         device: "motion", fallback: "tap", version: version, channelMembers: 1)]
            XCTAssertEqual(report.matches(story), version == 1)
        }
    }

    func testReleasedLandmarkRequiresMatchingReviewedDetailsOrArchive() {
        var room = StudioChannelState(roomId: UUID(), revision: 0, scene: 1, game: "field", prompt: "观察",
            options: [], clue: "钟楼\n可查档", waiting: false, finished: false, feedback: "", field: "site",
            releaseId: UUID())
        XCTAssertFalse(room.valid)
        room.visit = .init(landmark: "钟楼", address: "广场", observation: "广场停稳", alternative: "读档案", revision: 1)
        XCTAssertTrue(room.valid)
        room.visit = .init(landmark: "门楼", address: "广场", observation: "广场停稳", alternative: "读档案", revision: 2)
        XCTAssertFalse(room.valid)
    }

    func testVersionJourneyAllowsSkippedScenesWithoutDoubleCounting() {
        let id = UUID()
        let first = StudioJourney.Stage(scene: 1, entered: 2, passed: 2)
        let third = StudioJourney.Stage(scene: 3, entered: 1, passed: 0)
        XCTAssertTrue(StudioJourney(submissionId: id, digest: "a", stages: [first, third]).matches(id, "a"))
        XCTAssertFalse(StudioJourney(submissionId: id, digest: "a", stages: [first, first]).matches(id, "a"))
        XCTAssertFalse(StudioJourney(submissionId: id, digest: "a",
            stages: [.init(scene: 1, entered: 1, passed: 2)]).matches(id, "a"))
    }

    func testHistoryAndLandmarksStayBoundToTheApprovedSubmission() throws {
        let id = UUID(), digest = String(repeating: "a", count: 64)
        let row = """
        {"id":6,"title":"档案","submissionId":"\(id)","vaultId":"\(UUID())","projectId":"\(UUID())",
         "version":2,"status":"APPROVED","digest":"\(digest)"}
        """
        let page = try JSONDecoder().decode(StudioReviewHistory.self, from: Data("""
        {"items":[\(row)],"hasMore":false}
        """.utf8))
        XCTAssertTrue(page.valid(after: []))
        XCTAssertFalse(page.valid(after: page.items))
        let item = try XCTUnwrap(page.items.first)
        XCTAssertTrue(item.receipt.matches(.init(history: item)))
        let entry = StudioLandmarks.Entry(number: 4, sceneId: UUID(), landmark: "钟楼")
        XCTAssertTrue(StudioLandmarks(submissionId: id, digest: digest, sites: [entry]).matches(item.receipt))
        XCTAssertFalse(StudioLandmarks(submissionId: UUID(), digest: digest, sites: [entry]).matches(item.receipt))
        XCTAssertFalse(StudioLandmarks(submissionId: id, digest: digest, sites: [entry, entry]).matches(item.receipt))
    }
    #endif

    func testForkRecommendationRequiresExplicitAuthorChoiceAndDoesNotReuseOtherClues() {
        var scene = StudioStory.Scene(game: .fork, prompt: "去哪里", items: "问人\n查档", payoff: "出发")
        XCTAssertFalse(scene.suggestsRoute)
        scene.clueA = StudioStory.Scene.directedFork
        XCTAssertTrue(scene.suggestsRoute)
        let story = StudioStory(title: "探访", style: .paper, scenes: [scene])
        XCTAssertTrue(story.emptyAdaptation().differentSteps(from: story).isEmpty)
        scene.clueB = "旧线索"
        XCTAssertFalse(scene.suggestsRoute)
    }

    func testWeatherSuggestionRequiresFreshObservationAndExcludesStoryEffects() {
        let now = Date(timeIntervalSince1970: 12000)
        func read(_ source: WeatherContext.Source, _ seconds: Double, kind: WeatherSceneKind = .rain) -> Bool? {
            let weather = WeatherContext(kind: kind, daypart: .morning, source: source,
                                         observedAt: now.addingTimeInterval(-seconds))
            return StudioWeatherChoice.rain(weather, now: now)
        }
        XCTAssertNil(read(.story, 1))
        XCTAssertNil(read(.daylightOnly, 1))
        XCTAssertNil(read(.mapAmbience, WeatherContext.mapFreshFor))
        XCTAssertNil(read(.weatherKit, -1))
        XCTAssertEqual(read(.weatherKit, 10, kind: .storm), true)
        XCTAssertEqual(read(.environment, 20, kind: .clear), false)
    }

    func testWeatherSuggestionRequiresCurrentAuthorizedFixAndMatchingCell() throws {
        let now = Date(timeIntervalSince1970: 12_000)
        func weather(_ cell: String) throws -> WeatherContext {
            try XCTUnwrap(WeatherContext.compose(map: ("rain", 0.5),
                mapOrigin: .init(cell: cell, fetchedAt: now, observedAt: now), now: now))
        }
        let local = try weather("20:40")
        let remote = try weather("21:40")
        var reads = 0
        func check(_ shown: WeatherContext, current: WeatherContext? = nil, active: Bool = true,
                   status: CLAuthorizationStatus = .authorizedWhenInUse, latitude: Double = 1.025,
                   accuracy: Double = 10, age: TimeInterval = 1, attribution: Bool = false) -> Bool? {
            func cached() -> CLLocation {
                reads += 1
                return CLLocation(coordinate: .init(latitude: latitude, longitude: 2.025), altitude: 0,
                                  horizontalAccuracy: accuracy, verticalAccuracy: -1,
                                  timestamp: now.addingTimeInterval(-age))
            }
            return StudioWeatherChoice.suggestion(shown, current: current ?? shown, active: active, status: status,
                                                  location: cached(), hasAttribution: attribution, now: now)
        }
        for status in [CLAuthorizationStatus.notDetermined, .denied, .restricted] {
            XCTAssertNil(check(local, status: status))
        }
        XCTAssertNil(check(local, active: false))
        XCTAssertNil(check(local, current: remote))
        XCTAssertEqual(reads, 0)
        XCTAssertEqual(check(local), true)
        XCTAssertEqual(check(local, status: .authorizedAlways), true)
        XCTAssertNil(check(remote))
        XCTAssertNil(check(local, latitude: 1.075))
        XCTAssertNil(check(local, latitude: 1.04999))
        XCTAssertNil(check(local, age: 31))
        XCTAssertNil(check(local, age: -1))
        XCTAssertNil(check(local, accuracy: -1))
        XCTAssertNil(check(local, accuracy: 101))
        XCTAssertNil(StudioWeatherChoice.suggestion(local, current: local, active: true, status: .authorizedAlways,
                                                    location: nil, hasAttribution: false, now: now))
        let apple = try XCTUnwrap(WeatherContext.compose(device: .init(kind: .clear, temperatureCelsius: 21,
            isDaylight: true, origin: .init(cell: "20:40", fetchedAt: now, observedAt: now)), now: now))
        XCTAssertNil(check(apple))
        XCTAssertEqual(check(apple, attribution: true), false)
    }

    func testWeatherServerCellUsesProjectedDeviceCoordinate() throws {
        let now = Date(timeIntervalSince1970: 12_000)
        let fix = CLLocation(coordinate: .init(latitude: 31.225, longitude: 121.499), altitude: 0,
                             horizontalAccuracy: 5, verticalAccuracy: -1, timestamp: now)
        let point = try XCTUnwrap(RoamCoordinate(latitude: fix.coordinate.latitude, longitude: fix.coordinate.longitude))
        let gcj = try RuntimeLocationProjection.gcj02MapCenter(.init(coordinate: point, datum: .wgs84)).coordinate
        let cell = try XCTUnwrap(MapSearchPlayerService.cell(latitude: gcj.latitude, longitude: gcj.longitude))
        let raw = try XCTUnwrap(MapSearchPlayerService.cell(latitude: point.latitude, longitude: point.longitude))
        XCTAssertNotEqual(cell.1, raw.1)
        func choice(_ key: (Int, Int)) throws -> Bool? {
            let origin = WeatherReadingOrigin(cell: "\(key.0):\(key.1)", fetchedAt: now, observedAt: now)
            let context = try XCTUnwrap(WeatherContext.compose(map: ("fog", 0.8), mapOrigin: origin, now: now))
            return StudioWeatherChoice.suggestion(context, current: context, active: true, status: .authorizedWhenInUse,
                                                  location: fix, hasAttribution: false, now: now)
        }
        XCTAssertEqual(try choice(cell), false)
        XCTAssertNil(try choice(raw))
    }

    private func sample() -> StudioStory.Scene {
        .init(game: .field, prompt: "从门前的示意图里只数相连的站点，一共几座？",
              items: "site", payoff: "你找到了信上画的那条线。", hint: "没有连线的点不算。",
              clueA: "  上海 外白渡桥  ",
              clueB: "虚构档案\r\n甲连乙，乙连丙。丁在另一岸，没有连线。\r\n答案：3|三|三座\r\n")
    }

    func testEvidenceExcludesTheAnswerLineAndRequiresAChosenRoute() throws {
        let scene = sample()
        XCTAssertNil(scene.issue)
        let puzzle = try XCTUnwrap(StudioSitePuzzle(scene: scene))
        XCTAssertEqual(puzzle.landmark, "上海 外白渡桥")
        XCTAssertEqual(puzzle.evidence, "虚构档案\n甲连乙，乙连丙。丁在另一岸，没有连线。")
        XCTAssertFalse(puzzle.accepts("3", via: nil))
        for route in [StudioSitePuzzle.Route.field, .archive] {
            for value in ["四", "三座以上", "1 2", "13", "", " ", "三|三座"] {
                XCTAssertFalse(puzzle.accepts(value, via: route))
            }
            for value in [" 3 ", "３", "三", "三座\n"] {
                XCTAssertTrue(puzzle.accepts(value, via: route))
            }
        }
    }

    func testLocalSiteFiltersPrivateLabelsBeforeSearchAndArchiveStillRequiresTheAnswer() throws {
        for text in ["31.001,121.001", "电话 13800000000", "住 宅", "公·寓", "答-案", "我 家",
                     "某处 仅查档", "https://example.invalid", "　　－　", "住宅\u{200B}内"] {
            var scene = sample()
            scene.clueA = text
            let puzzle = try XCTUnwrap(StudioSitePuzzle(scene: scene))
            XCTAssertNil(StudioSiteLookup(landmark: puzzle.landmark, reviewedAddress: nil))
            XCTAssertFalse(puzzle.accepts("", via: .archive))
            XCTAssertFalse(puzzle.accepts("四", via: .archive))
            XCTAssertTrue(puzzle.accepts("三", via: .archive))
        }
    }

    func testPublicLandmarkCanBeSearchedWithoutLocationButStaleCallbacksCannotOpenMaps() throws {
        let puzzle = try XCTUnwrap(StudioSitePuzzle(scene: sample()))
        let first = try XCTUnwrap(StudioSiteLookup(landmark: puzzle.landmark, reviewedAddress: nil))
        XCTAssertEqual(first.query, "上海 外白渡桥")
        XCTAssertTrue(first.accepts(name: "外白渡桥", title: nil, isCurrentLocation: false))
        XCTAssertFalse(first.accepts(name: "外白渡桥", title: nil, isCurrentLocation: true))
        XCTAssertFalse(first.accepts(name: "其他公园", title: nil, isCurrentLocation: false))
        XCTAssertFalse(first.accepts(name: "外白渡桥公寓", title: nil, isCurrentLocation: false))
        XCTAssertTrue(first.isCurrent(first, active: true))
        XCTAssertFalse(first.isCurrent(first, active: false))
        XCTAssertFalse(first.isCurrent(nil, active: true))
        let retry = try XCTUnwrap(StudioSiteLookup(landmark: puzzle.landmark, reviewedAddress: nil))
        XCTAssertFalse(first.isCurrent(retry, active: true))
        XCTAssertFalse(first.isCurrent(StudioSiteLookup(landmark: "另一站", reviewedAddress: nil), active: true))
    }

    func testReviewedSearchRequiresMatchingNameAndAddressEvenForNamedAddressResults() throws {
        let target = try XCTUnwrap(StudioSiteLookup(landmark: "展馆2号门", reviewedAddress: "测试路8号"))
        XCTAssertEqual(target.query, "测试路8号 展馆2号门")
        XCTAssertTrue(target.accepts(name: "展馆2号门", title: "市区测试路8号", isCurrentLocation: false))
        XCTAssertFalse(target.accepts(name: "展馆2号门", title: "测试路9号", isCurrentLocation: false))
        XCTAssertFalse(target.accepts(name: "展馆2号门", title: nil, isCurrentLocation: false))
        XCTAssertFalse(target.accepts(name: "展馆", title: "测试路8号", isCurrentLocation: false))
        XCTAssertFalse(target.accepts(name: "展馆2号门", title: "测试路8号", isCurrentLocation: true))
        for address in ["", "31.001，121.001", "GPS: 0", "地标\n其他", "138 0000 0000", "https://example.invalid"] {
            XCTAssertNil(StudioSiteLookup(landmark: "展馆", reviewedAddress: address))
        }
    }

    func testOneShotGameRequiresASecondSolutionIfTheFirstCouldNotBeSaved() {
        var attempt = StudioFieldAttempt()
        let original = attempt.id
        attempt.restart(original)
        XCTAssertEqual(attempt.id, original)
        var saves = 0
        func finish(_ token: UUID, moves: String) {
            guard StudioDialRound.validates(moves), attempt.consume(token, active: true, enabled: true) else { return }
            saves += 1
        }
        finish(original, moves: "001")
        XCTAssertFalse(attempt.ended)
        finish(original, moves: "002")
        XCTAssertTrue(attempt.ended)
        finish(original, moves: "002")
        XCTAssertEqual(saves, 1)
        // No successful parent transition. Retrying recreates the controls, without resending.
        attempt.restart(original)
        let retry = attempt.id
        XCTAssertNotEqual(retry, original)
        XCTAssertFalse(attempt.ended)
        finish(original, moves: "002")
        finish(retry, moves: "001")
        XCTAssertEqual(saves, 1)
        XCTAssertFalse(attempt.ended)
        finish(retry, moves: "200")
        XCTAssertEqual(saves, 2)
    }

    func testUnavailableOrBackgroundGameCannotAdvanceFromALateCompletion() {
        for (active, enabled) in [(false, true), (true, false), (false, false)] {
            var attempt = StudioFieldAttempt()
            let id = attempt.id
            XCTAssertFalse(attempt.consume(id, active: active, enabled: enabled))
            XCTAssertTrue(attempt.ended)
            XCTAssertFalse(attempt.consume(id, active: true, enabled: true))
            attempt.restart(UUID())
            XCTAssertEqual(attempt.id, id)
            attempt.restart(id)
            XCTAssertFalse(attempt.ended)
            XCTAssertFalse(attempt.consume(id, active: true, enabled: true))
            XCTAssertTrue(attempt.consume(attempt.id, active: true, enabled: true))
        }
    }

    func testArchiveOnlyAndFictionalSitesNeverOfferNavigation() throws {
        for title in ["虚构车站", " 仅查档 · 旧地图", "示例城 · 虚构渡口", "示例城",
                      "某区站台（仅查档）", "某城 · 虚 构车站", "公园 · 待绑定", "站台（未核验）",
                      "站台（占位）", "某城 · 虚\u{200B}构地点", "Station (FICTIONAL)", "Archive only · Pier"] {
            var scene = sample()
            scene.clueA = title
            let puzzle = try XCTUnwrap(StudioSitePuzzle(scene: scene))
            XCTAssertFalse(StudioSitePuzzle.allowsVisit(title))
            XCTAssertFalse(puzzle.accepts("3", via: .field))
            XCTAssertTrue(puzzle.accepts("3", via: .archive))
        }
        XCTAssertTrue(StudioSitePuzzle.allowsVisit("上海 外白渡桥"))
        XCTAssertFalse(StudioSitePuzzle.allowsVisit("   "))
        XCTAssertFalse(StudioSitePuzzle.allowsVisit("　ＰＬＡＣＥＨＯＬＤＥＲ　"))
    }

    func testMalformedArchiveCannotRevealKeysOrFreeze() {
        var scene = sample()
        for bad in ["", "答案：三", "档案", "旧图\n答案：", "旧图\n答案：3||三", "旧图\n答案：3|",
                    "旧图\n答案:3\n答案：三", "旧图\n答案：三\n附注"] {
            scene.clueB = bad
            XCTAssertNil(StudioSitePuzzle(scene: scene))
            XCTAssertNotNil(scene.issue)
            var project = StudioProject(draft: .init(title: "排练", style: .paper, scenes: [scene]))
            XCTAssertThrowsError(try project.freeze())
        }
    }

    func testSearchTermMustBeOneSeparateNonEmptyLine() {
        var scene = sample()
        for name in [" ", "街口\n档案", "\r\n"] {
            scene.clueA = name
            XCTAssertNil(StudioSitePuzzle(scene: scene))
            XCTAssertNotNil(scene.issue)
        }
        scene = sample()
        scene.items = "dial"
        XCTAssertNil(StudioSitePuzzle(scene: scene))
    }

    func testAliasesSurviveEditionRoundTripAndReplayUsesFrozenKey() throws {
        var scene = sample()
        scene.clueB = "虚构档案\n字母在 Z 前一位，编号排第二。\n答案: Y2｜Y-2"
        var project = StudioProject(draft: .init(title: "排练", style: .paper, scenes: [scene]))
        try project.freeze()
        project.draft.scenes[0].clueB = "新版\n答案：3"
        let saved = try JSONDecoder().decode(StudioProject.self, from: JSONEncoder().encode(project))
        let edition = try XCTUnwrap(saved.editions.first)
        let puzzle = try XCTUnwrap(StudioSitePuzzle(scene: edition.story.scenes[0]))
        XCTAssertTrue(puzzle.accepts("ｙ２", via: .field))
        XCTAssertTrue(puzzle.accepts("y-2", via: .archive))
        XCTAssertFalse(puzzle.accepts("3", via: .archive))
        var run = edition.run
        XCTAssertFalse(run.submit(.field, for: UUID(), in: edition.story))
        XCTAssertTrue(run.submit(.field, for: scene.id, in: edition.story))
        XCTAssertFalse(run.submit(.field, for: scene.id, in: edition.story))
    }
}

final class StudioRehearsalPlanTests: XCTestCase {
    private func scene(_ game: StudioStory.Game, _ items: String = "", _ route: StudioStory.Route = .both,
                       place: String = "") -> StudioStory.Scene {
        .init(game: game, prompt: "核对", items: items, payoff: "收下", route: route,
              clueA: game == .partners ? "甲" : place, clueB: game == .partners ? "乙" : "档案记录\n答案：三")
    }

    private func plan(_ scenes: [StudioStory.Scene]) -> [StudioRehearsalPlan.Path] {
        StudioRehearsalPlan(story: .init(title: "排练", style: .paper, scenes: scenes)).routes
    }

    func testOriginalNumbersRemainStableAcrossBranchesAndRejoin() {
        let routes = plan([
            scene(.field, "duet"), scene(.fork, " 人物线 \n物证线"),
            scene(.partners, "甲\n乙", .first), scene(.field, "site", .second, place: "示例城 · 虚构渡口"),
            scene(.field, "site", .first, place: "上海 外白渡桥"), scene(.field, "beacon", .second),
            scene(.field, "site", place: "仅查档 · 旧地图")
        ])
        XCTAssertEqual(routes, [
            .init(id: .first, name: "人物线", numbers: [1, 2, 3, 5, 7], cooperative: [1, 3],
                  fieldCandidates: [5], archiveOnly: [7]),
            .init(id: .second, name: "物证线", numbers: [1, 2, 4, 6, 7], cooperative: [1],
                  archiveOnly: [4, 7], spatial: [6])
        ])
    }

    func testOnlyRegisteredFieldKeysAffectLinearRehearsal() {
        let routes = plan([scene(.scratch, "site"), scene(.scratch, "beacon"), scene(.scratch, "duet"),
                           scene(.field, "walk"), scene(.field, "beacon"), scene(.field, "site", place: "待绑定")])
        XCTAssertEqual(routes, [.init(id: .both, name: "主线", numbers: [1, 2, 3, 4, 5, 6],
                                      archiveOnly: [6], spatial: [5])])
    }

    func testUnfinishedDraftNeverInventsAnEarlyBranch() {
        XCTAssertEqual(plan([]), [.init(id: .both, name: "主线")])
        let routes = plan([scene(.field, "duet", .second), scene(.fork, "东\n"),
                           scene(.shake, "", .first), scene(.field, "beacon")])
        XCTAssertEqual(routes.map(\.name), ["东", "第二条路线"])
        XCTAssertEqual(routes.map(\.numbers), [[2, 3, 4], [2, 4]])
        XCTAssertTrue(routes.allSatisfy { $0.cooperative.isEmpty && $0.spatial == [4] })
    }
}
