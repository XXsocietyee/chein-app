import XCTest
@testable import QuestifyCore

/// sys-spotlight: filter, digest and add / remove, without the system index.
final class TopicSpotlightPlanTests: XCTestCase {
    private func row(_ json: String) throws -> TopicSummary {
        try JSONDecoder().decode(TopicSummary.self, from: Data(json.utf8))
    }

    private func record(_ id: Int, _ title: String = "Theme") -> TopicSpotlightRecord {
        TopicSpotlightRecord(id: id, title: title)
    }

    // MARK: filter

    func testRecordKeepsOnlyPublicListFields() throws {
        let summary = try row(#"{"id":12,"name":"  苏州河胶片计划 ","description":"沿河走一圈\n第二行","cityName":"上海","imgUrl":"https://img.invalid/a.jpg","isLike":1,"likeNum":9,"signupCount":4}"#)
        let value = try XCTUnwrap(TopicSpotlightPlan.record(summary))
        XCTAssertEqual(value, TopicSpotlightRecord(id: 12, title: "苏州河胶片计划", city: "上海", line: "沿河走一圈",
                                                   coverURL: "https://img.invalid/a.jpg"))
    }

    func testRecordWithoutTitleIsLeftOut() throws {
        XCTAssertNil(TopicSpotlightPlan.record(try row(#"{"id":3,"name":"   "}"#)))
    }

    func testCityFallsBackAndMissingValuesStayNil() throws {
        let value = try XCTUnwrap(TopicSpotlightPlan.record(try row(#"{"id":4,"name":"A","city":"杭州","imgUrl":"file:///x.jpg"}"#)))
        XCTAssertEqual(value.city, "杭州")
        XCTAssertNil(value.line)
        XCTAssertNil(value.coverURL, "only a web cover URL is kept")
    }

    func testShortLineIsCut() {
        let long = String(repeating: "长", count: 200)
        let line = TopicSpotlightPlan.shortLine(long)
        XCTAssertEqual(line?.count, TopicSpotlightPlan.lineLimit)
        XCTAssertEqual(line?.last, "…")
        XCTAssertEqual(TopicSpotlightPlan.shortLine("\n  a   b \n c"), "a b")
        XCTAssertNil(TopicSpotlightPlan.shortLine(" \n "))
    }

    func testRecordsDropHiddenAndRepeatedThemes() throws {
        let rows = try [row(#"{"id":1,"name":"A"}"#), row(#"{"id":2,"name":"B"}"#), row(#"{"id":1,"name":"A again"}"#)]
        XCTAssertEqual(TopicSpotlightPlan.records(rows).map(\.id), [1, 2])
        XCTAssertEqual(TopicSpotlightPlan.records(rows, hidden: [2]).map(\.id), [1])
    }

    // MARK: club members-only themes

    func testThemeWithoutClubGoesIn() throws {
        XCTAssertNotNil(TopicSpotlightPlan.record(try row(#"{"id":1,"name":"A"}"#)))
        XCTAssertNotNil(TopicSpotlightPlan.record(try row(#"{"id":1,"name":"A","clubId":0}"#)))
    }

    func testClubThemeWithoutMarkStaysOut() throws {
        let summary = try row(#"{"id":1,"name":"A","clubId":7}"#)
        XCTAssertNil(summary.clubMemberOnly, "an absent mark stays nil, never 0")
        XCTAssertNil(TopicSpotlightPlan.record(summary))
    }

    func testClubThemeMarkedPublicGoesIn() throws {
        XCTAssertNotNil(TopicSpotlightPlan.record(try row(#"{"id":1,"name":"A","clubId":7,"clubMemberOnly":0}"#)))
    }

    func testClubThemeMarkedMembersOnlyStaysOut() throws {
        XCTAssertNil(TopicSpotlightPlan.record(try row(#"{"id":1,"name":"A","clubId":7,"clubMemberOnly":1}"#)))
        XCTAssertNil(TopicSpotlightPlan.record(try row(#"{"id":1,"name":"A","clubId":"7","clubMemberOnly":"1"}"#)))
    }

    func testThemeNowMembersOnlyIsRemovedAtOnceOnPageOneOfThree() throws {
        // Signed-in read: the member sees the club theme 2, now marked members-only.
        let member = try [row(#"{"id":1,"name":"A","isLike":1}"#), row(#"{"id":2,"name":"B","clubId":7,"clubMemberOnly":1,"isLike":1}"#)]
        // Guest read: the server sends the same row with the same mark.
        let guest = try [row(#"{"id":1,"name":"A"}"#), row(#"{"id":2,"name":"B","clubId":7,"clubMemberOnly":1}"#)]
        for rows in [member, guest] {
            let old = TopicSpotlightState(language: "zh", records: [record(1, "A"), record(2, "B"), record(9, "Later page")])
            var pass = TopicSpotlightPass()
            pass.accept(page: 1, TopicSpotlightPlan.page(rows), hasMore: true)
            let change = try XCTUnwrap(TopicSpotlightPlan.change(from: old, pass: pass, language: "zh"))
            XCTAssertEqual(change.remove, [2])
            XCTAssertEqual(Set(change.state?.records.map(\.id) ?? []), [1, 9], "a theme not read yet still stays")
        }
    }

    func testPageRemembersLeftOutIDs() throws {
        let rows = try [row(#"{"id":1,"name":"A"}"#), row(#"{"id":2,"name":"B","clubId":7}"#), row(#"{"id":3,"name":"C"}"#)]
        let page = TopicSpotlightPlan.page(rows, hidden: [3])
        XCTAssertEqual(page.records.map(\.id), [1])
        XCTAssertEqual(page.readIDs, [1, 2, 3])
    }

    func testLeftOutOnOnePageIsNotBroughtBackByALaterPage() throws {
        var pass = TopicSpotlightPass()
        pass.accept(page: 1, TopicSpotlightPlan.page(try [row(#"{"id":2,"name":"B","clubId":7,"clubMemberOnly":1}"#)]), hasMore: true)
        pass.accept(page: 2, TopicSpotlightPlan.page(try [row(#"{"id":2,"name":"B"}"#)]), hasMore: false)
        XCTAssertEqual(pass.records, [])
        XCTAssertEqual(pass.readIDs, [2])
    }

    // MARK: identity

    func testIdentifierIsTheThemeIDOnly() {
        XCTAssertEqual(TopicSpotlightPlan.identifier(42), "topic-42")
        XCTAssertEqual(TopicSpotlightPlan.themeID("topic-42"), 42)
        XCTAssertNil(TopicSpotlightPlan.themeID("topic-042"))
        XCTAssertNil(TopicSpotlightPlan.themeID("topic-0"))
        XCTAssertNil(TopicSpotlightPlan.themeID("club-42"))
        XCTAssertNil(TopicSpotlightPlan.themeID("42"))
    }

    // MARK: digest

    func testDigestIgnoresOrderButNotContentOrLanguage() {
        let a = [record(1, "A"), record(2, "B")]
        let digest = TopicSpotlightPlan.digest(a, language: "zh")
        XCTAssertEqual(digest.count, 16)
        XCTAssertEqual(digest, TopicSpotlightPlan.digest(a.reversed(), language: "zh"))
        XCTAssertNotEqual(digest, TopicSpotlightPlan.digest(a, language: "en"))
        XCTAssertNotEqual(digest, TopicSpotlightPlan.digest([record(1, "A"), record(2, "C")], language: "zh"))
        XCTAssertNotEqual(digest, TopicSpotlightPlan.digest([record(1, "A")], language: "zh"))
    }

    // MARK: pass

    func testPassFollowsPagesInOrder() {
        var pass = TopicSpotlightPass()
        pass.accept(page: 2, records: [record(9)], hasMore: false)
        XCTAssertFalse(pass.started, "a later page before page 1 is ignored")
        pass.accept(page: 1, records: [record(1), record(2)], hasMore: true)
        XCTAssertFalse(pass.complete)
        pass.accept(page: 3, records: [record(3)], hasMore: false)
        XCTAssertEqual(pass.records.map(\.id), [1, 2], "a skipped page is ignored")
        pass.accept(page: 2, records: [record(2), record(3)], hasMore: false)
        XCTAssertEqual(pass.records.map(\.id), [1, 2, 3])
        XCTAssertTrue(pass.complete)
        pass.accept(page: 1, records: [record(5)], hasMore: true)
        XCTAssertEqual(pass.records.map(\.id), [5], "page 1 starts again")
    }

    // MARK: add / remove

    func testFirstReadAddsEverything() throws {
        var pass = TopicSpotlightPass()
        pass.accept(page: 1, records: [record(1), record(2)], hasMore: false)
        let change = try XCTUnwrap(TopicSpotlightPlan.change(from: nil, pass: pass, language: "zh"))
        XCTAssertEqual(change.upsert.map(\.id), [1, 2])
        XCTAssertEqual(change.remove, [])
        XCTAssertEqual(change.state?.records.map(\.id), [1, 2])
    }

    func testUnchangedListDoesNothing() {
        let old = TopicSpotlightState(language: "zh", records: [record(1), record(2)])
        var pass = TopicSpotlightPass()
        pass.accept(page: 1, records: [record(2), record(1)], hasMore: false)
        XCTAssertNil(TopicSpotlightPlan.change(from: old, pass: pass, language: "zh"))
    }

    func testThemeGoneFromCompleteListIsRemoved() throws {
        let old = TopicSpotlightState(language: "zh", records: [record(1), record(2), record(3)])
        var pass = TopicSpotlightPass()
        pass.accept(page: 1, records: [record(1), record(3, "Renamed")], hasMore: false)
        let change = try XCTUnwrap(TopicSpotlightPlan.change(from: old, pass: pass, language: "zh"))
        XCTAssertEqual(change.remove, [2])
        XCTAssertEqual(change.upsert, [record(3, "Renamed")], "only the changed theme is written again")
        XCTAssertEqual(change.state?.records.map(\.id), [1, 3])
    }

    func testThemeNotReadYetStaysWhileMorePagesExist() throws {
        let old = TopicSpotlightState(language: "zh", records: [record(1), record(2)])
        var pass = TopicSpotlightPass()
        pass.accept(page: 1, records: [record(1), record(4)], hasMore: true)
        let change = try XCTUnwrap(TopicSpotlightPlan.change(from: old, pass: pass, language: "zh"))
        XCTAssertEqual(change.remove, [])
        XCTAssertEqual(change.upsert.map(\.id), [4])
        XCTAssertEqual(Set(change.state?.records.map(\.id) ?? []), [1, 2, 4])
    }

    func testEmptyCompleteListRemovesAll() throws {
        let old = TopicSpotlightState(language: "zh", records: [record(1), record(2)])
        var pass = TopicSpotlightPass()
        pass.accept(page: 1, records: [], hasMore: false)
        let change = try XCTUnwrap(TopicSpotlightPlan.change(from: old, pass: pass, language: "zh"))
        XCTAssertEqual(change.remove, [1, 2])
        XCTAssertEqual(change.state?.records, [])
    }

    func testNoPassNoChange() {
        XCTAssertNil(TopicSpotlightPlan.change(from: nil, pass: TopicSpotlightPass(), language: "zh"))
    }

    func testLanguageChangeWritesEverythingAgain() throws {
        let old = TopicSpotlightState(language: "zh", records: [record(1), record(2)])
        var pass = TopicSpotlightPass()
        pass.accept(page: 1, records: [record(1), record(2)], hasMore: false)
        let change = try XCTUnwrap(TopicSpotlightPlan.change(from: old, pass: pass, language: "en"))
        XCTAssertEqual(change.upsert.map(\.id), [1, 2])
        XCTAssertEqual(change.state?.language, "en")

        let rebuild = try XCTUnwrap(TopicSpotlightPlan.rebuild(old, language: "en"))
        XCTAssertEqual(rebuild.upsert.map(\.id), [1, 2])
        XCTAssertEqual(rebuild.remove, [])
        XCTAssertNil(TopicSpotlightPlan.rebuild(old, language: "zh"))
        XCTAssertNil(TopicSpotlightPlan.rebuild(nil, language: "en"))
    }

    func testSwitchOffRemovesWholeIndex() {
        let old = TopicSpotlightState(language: "zh", records: [record(1), record(2)])
        let change = TopicSpotlightPlan.removal(old)
        XCTAssertEqual(change.remove, [1, 2])
        XCTAssertEqual(change.upsert, [])
        XCTAssertNil(change.state)
    }

    func testStateDecodesWhatItEncodes() throws {
        let state = TopicSpotlightState(language: "en", records: [TopicSpotlightRecord(id: 1, title: "A", city: "上海")])
        let back = try JSONDecoder().decode(TopicSpotlightState.self, from: JSONEncoder().encode(state))
        XCTAssertEqual(back, state)
    }

    func testDescriptionJoinsWhatExists() {
        XCTAssertEqual(TopicSpotlightPlan.description(TopicSpotlightRecord(id: 1, title: "A", city: "上海", line: "x")), "上海 · x")
        XCTAssertEqual(TopicSpotlightPlan.description(TopicSpotlightRecord(id: 1, title: "A", line: "x")), "x")
        XCTAssertNil(TopicSpotlightPlan.description(record(1)))
        XCTAssertEqual(TopicSpotlightPlan.kindWord(language: "en"), "Theme")
        XCTAssertEqual(TopicSpotlightPlan.kindWord(language: "en+entity"), "Theme")
        XCTAssertEqual(TopicSpotlightPlan.kindWord(language: "zh"), "主题")
    }
}
