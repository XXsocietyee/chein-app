import XCTest
@testable import Questify

/// G8-journey sub-lane R: tests for the MP-vs-app comparison fixes (docs/parity-g8/journey.md).
@MainActor final class G8JourneyRTests: XCTestCase {
    func testTableNameIsStable() {
        XCTAssertEqual(G8JR.table, "ParityG8JourneyR")
    }

    /// MP pages/roam/index.js:1953-1973 `verifyEventArrival`: 报名 → 暂停 → 进行中 → 实时定位 → 本次会话.
    func testOfficialArrivalGuardsFollowMiniProgramOrder() {
        typealias S = RoamOfficialArrivalSection
        XCTAssertEqual(S.verifyBlockKey(signed: false, paused: true, status: 1, hasLocation: false, sessionID: nil),
                       "roam.official.feedback.signup")
        XCTAssertEqual(S.verifyBlockKey(signed: true, paused: true, status: 1, hasLocation: false, sessionID: nil),
                       "roam.official.feedback.paused")
        XCTAssertEqual(S.verifyBlockKey(signed: true, paused: false, status: 2, hasLocation: false, sessionID: nil),
                       "roam.official.feedback.notLive")
        XCTAssertEqual(S.verifyBlockKey(signed: true, paused: false, status: nil, hasLocation: true, sessionID: 7),
                       "roam.official.feedback.notLive")
        // Location off and no session yet: the MP asks for live location first (`_realOn` before `_roamSid`).
        XCTAssertEqual(S.verifyBlockKey(signed: true, paused: false, status: 3, hasLocation: false, sessionID: nil),
                       "roam.official.feedback.location")
        XCTAssertEqual(S.verifyBlockKey(signed: true, paused: false, status: 3, hasLocation: true, sessionID: nil),
                       "roam.official.feedback.session")
        XCTAssertEqual(S.verifyBlockKey(signed: true, paused: false, status: 3, hasLocation: true, sessionID: 0),
                       "roam.official.feedback.session")
        XCTAssertNil(S.verifyBlockKey(signed: true, paused: false, status: 3, hasLocation: true, sessionID: 42))
    }

    /// MP pages/roam/index.js:779: the 漫游记录 tile counts the server summary trips; the local count is the fallback.
    func testPassportHistoryTilePrefersServerTrips() {
        XCTAssertEqual(RoamHomePassportView.historyTileCount(serverTrips: 12, localCount: 3), 12)
        XCTAssertEqual(RoamHomePassportView.historyTileCount(serverTrips: 0, localCount: 3), 0)
        XCTAssertEqual(RoamHomePassportView.historyTileCount(serverTrips: nil, localCount: 3), 3)
        XCTAssertNil(RoamHomePassportView.historyTileCount(serverTrips: nil, localCount: nil))
    }

    /// The pre-roam arrival rule names the MP 确认到点 button through the G8 table; other bodies keep their keys.
    func testPreflightArrivalRuleUsesG8Copy() {
        XCTAssertEqual(RoamPreflightRule.g8TableKey(for: "roam.live.ruleArrival"), "g8jr.rule.arrival")
        for key in RoamPreflightRule.allCases.flatMap(\.bodyKeys) where key != "roam.live.ruleArrival" {
            XCTAssertNil(RoamPreflightRule.g8TableKey(for: key), key)
        }
    }

    /// Every key the R fixes use resolves to the verbatim MP Chinese in the zh-Hans table.
    func testTableHasVerbatimChineseForEveryUsedKey() throws {
        let app = Bundle(for: ComplianceViewModel.self)
        let bundle = try XCTUnwrap(Bundle(path: XCTUnwrap(app.path(forResource: "zh-Hans", ofType: "lproj"))))
        let expected = [
            "g8jr.unstarted.note": "尚未产生已上报的探索格子，本次会话还未建立；本机记录已保留，可继续探索后再结束",
            "g8jr.unstarted.continue": "继续本次探索",
            "g8jr.place.confirm": "确认到点",
            "g8jr.place.arrived": "已到达",
            "g8jr.shop.checkedIn": "打卡成功 · 可拍照留邮票",
            "g8jr.hud.rules": "查看玩法说明",
            "g8jr.passport.stampUnreadable": "本机邮票暂不可读",
        ]
        for (key, zh) in expected {
            XCTAssertEqual(bundle.localizedString(forKey: key, value: nil, table: G8JR.table), zh, key)
        }
    }
}

extension G8JourneyRTests {
    /// MP utils/roam-poi-presentation.js:5-24: the live place card meta line uses the MP category labels.
    func testLivePlaceCardKindFollowsMiniProgramCategory() {
        XCTAssertEqual(RoamLivePlaceCardFacts.kindKeyName(.park), "roam.cityGuide.category.park")
        XCTAssertEqual(RoamLivePlaceCardFacts.kindKeyName(.street), "roam.cityGuide.category.street")
        XCTAssertEqual(RoamLivePlaceCardFacts.kindKeyName(.shop), "roam.cityGuide.category.shop")
        XCTAssertEqual(RoamLivePlaceCardFacts.kindKeyName(.landmark), "roam.cityGuide.category.landmark")
        XCTAssertEqual(RoamLivePlaceCardFacts.kindKeyName(.merchant), "nativeR2.mapHome.kind.merchant")
    }
}
