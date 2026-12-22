import XCTest
@testable import Questify

final class PlayReviewTests: XCTestCase {
    func testScoreRequiresAllTenRatingsAndPreservesCityWeight() {
        XCTAssertNil(PlayReviewEvent.grade([]))
        XCTAssertNil(PlayReviewEvent.grade(Array(repeating: 11, count: 10)))
        XCTAssertNil(PlayReviewEvent.grade(Array(repeating: -1, count: 10)))
        XCTAssertEqual(PlayReviewEvent.grade([2,5,8,8,7,4,5,6,7,4]), 52)
        XCTAssertEqual(PlayReviewEvent.grade(Array(repeating: 10, count: 10)), 100)
    }

    @MainActor func testNoWritesUntilConsentAndClearAllVersions() throws {
        let suite = UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        let story = UUID(), scene = UUID()
        func add(_ version: Int) {
            PlayReviewEvent.note(storyID: story, version: version, sceneID: scene, action: .wrong, store: store)
        }
        add(1)
        XCTAssertNil(store.data(forKey: PlayReviewEvent.recordsKey))
        store.set(true, forKey: PlayReviewEvent.consentKey)
        add(1); add(1); add(2); add(0)
        XCTAssertEqual(PlayReviewEvent.samples(store).map { $0.count(.wrong) }, [2, 1])
        PlayReviewEvent.erase(store)
        add(2)
        XCTAssertNil(store.data(forKey: PlayReviewEvent.recordsKey))
        XCTAssertFalse(store.bool(forKey: PlayReviewEvent.consentKey))
    }

    @MainActor func testRoundsBelongToStoryVersionAndEraseRemovesChoice() throws {
        let suite = UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        let story = UUID(), scene = UUID()
        func choose(_ round: Int) {
            PlayReviewEvent.selectRound(round, storyID: story, version: 3, store: store)
        }
        choose(2)
        store.set(true, forKey: PlayReviewEvent.consentKey)
        XCTAssertEqual(PlayReviewEvent.round(storyID: story, version: 3, store: store), 1)
        PlayReviewEvent.note(storyID: story, version: 3, sceneID: scene, action: .visit, store: store)
        choose(2)
        choose(0)
        XCTAssertEqual(PlayReviewEvent.round(storyID: story, version: 3, store: store), 2)
        XCTAssertEqual(PlayReviewEvent.round(storyID: story, version: 4, store: store), 1)
        XCTAssertEqual(PlayReviewEvent.round(storyID: UUID(), version: 3, store: store), 1)
        PlayReviewEvent.note(storyID: story, version: 3, sceneID: scene, action: .hint, store: store)
        PlayReviewEvent.note(storyID: story, version: 3, sceneID: scene, action: .hint, store: store, round: 3)
        let rows = PlayReviewEvent.samples(store)
        XCTAssertEqual(rows.map(\.round), [1, 2])
        XCTAssertEqual(rows.map { $0.count(.hint) }, [0, 1])
        PlayReviewEvent.erase(store)
        XCTAssertNil(PlayReviewEvent.csv(storyID: story, version: 3, store: store))
        store.set(true, forKey: PlayReviewEvent.consentKey)
        XCTAssertEqual(PlayReviewEvent.round(storyID: story, version: 3, store: store), 1)
        XCTAssertTrue(PlayReviewEvent.samples(store).isEmpty)
    }

    @MainActor func testLegacyRowsShareOnlyScopedTypedColumnsAndRespectWithdrawalAtReadTime() throws {
        let suite = UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        let story = UUID(), scene = UUID(), another = UUID()
        let v1: [[String: Any]] = [[
            "storyID": story.uuidString, "version": 4, "sceneID": scene.uuidString,
            "counts": ["wrong": 2, "=ignored": 99], "text": "不可分享"
        ]]
        store.set(try JSONSerialization.data(withJSONObject: v1), forKey: PlayReviewEvent.recordsKey)
        XCTAssertNil(PlayReviewEvent.csv(storyID: story, version: 4, store: store))
        store.set(true, forKey: PlayReviewEvent.consentKey)
        XCTAssertEqual(PlayReviewEvent.samples(store).first?.round, 1)
        PlayReviewEvent.note(storyID: story, version: 4, sceneID: scene, action: .wrong, store: store)
        PlayReviewEvent.note(storyID: story, version: 4, sceneID: scene, action: .solve, store: store, round: 2)
        PlayReviewEvent.note(storyID: story, version: 4, sceneID: another, action: .visit, store: store)
        PlayReviewEvent.note(storyID: story, version: 5, sceneID: scene, action: .exit, store: store)
        PlayReviewEvent.note(storyID: UUID(), version: 4, sceneID: scene, action: .finish, store: store)
        let data = try XCTUnwrap(PlayReviewEvent.csv(storyID: story, version: 4, sceneID: scene, store: store))
        XCTAssertEqual(String(decoding: data, as: UTF8.self),
            "project_id,version,round,scene_id,visit,hint,wrong,solve,finish,exit,replay\r\n" +
            "\(story),4,1,\(scene),0,0,3,0,0,0,0\r\n" +
            "\(story),4,2,\(scene),0,0,0,1,0,0,0\r\n")
        let all = try XCTUnwrap(PlayReviewEvent.csv(storyID: story, version: 4, store: store))
        let lines = String(decoding: all, as: UTF8.self).split(whereSeparator: \.isNewline)
        XCTAssertEqual(lines.count, 4)
        XCTAssertTrue(lines.contains { $0.contains(another.uuidString) })
        store.set(false, forKey: PlayReviewEvent.consentKey)
        XCTAssertNil(PlayReviewEvent.csv(storyID: story, version: 4, store: store))
    }
}
