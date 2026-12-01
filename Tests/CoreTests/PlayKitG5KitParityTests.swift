import XCTest
@testable import QuestifyCore

/// G5-kits: MP playkit rules (feature/wave2-integrated-1130) ported to Core.
final class PlayKitG5KitParityTests: XCTestCase {
    private func wire(_ json: String) throws -> PlayWireValue {
        try JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8))
    }

    // hand-mark.js: `^\[手写\][ 　]?` → ''
    func testHandMarkStripsOneLeadingMarkerAndOneSpace() {
        XCTAssertEqual(PlayKitHandMark.strip("[手写] 对了"), "对了")
        XCTAssertEqual(PlayKitHandMark.strip("[手写]\u{3000}对了"), "对了")
        XCTAssertEqual(PlayKitHandMark.strip("[手写]  两个空格"), " 两个空格")
        XCTAssertEqual(PlayKitHandMark.strip("中间[手写]不动"), "中间[手写]不动")
        XCTAssertNil(PlayKitHandMark.strip(nil as String?))
    }

    func testKitFeedbackAndWrongReplyHideHandMark() throws {
        let segment = try wire(#"{"attempts":1,"passed":false,"lastFeedback":"[手写] 再看看门牌"}"#)
        XCTAssertEqual(PlayKitWrongReply.text(segment: segment), "再看看门牌")
        XCTAssertEqual(PlayKitScreenProjection(kind: .qa, segment: segment).feedback, "再看看门牌")
        XCTAssertNil(PlayKitWrongReply.text(segment: try wire(#"{"attempts":1,"lastFeedback":"[手写]"}"#)))
    }

    // playkit-view.js cooldownOf: seg → playKit → 0; >0 ? min(30, floor) : 0
    func testCooldownSecondsReadSegmentThenPlayKit() throws {
        XCTAssertEqual(PlayKitMistakeCooldownSource.seconds(segment: try wire(#"{"mistakeCooldownSec":8.9}"#)), 8)
        XCTAssertEqual(PlayKitMistakeCooldownSource.seconds(segment: try wire(#"{}"#), playKit: try wire(#"{"mistakeCooldownSec":"5"}"#)), 5)
        XCTAssertEqual(PlayKitMistakeCooldownSource.seconds(segment: try wire(#"{"mistakeCooldownSec":0}"#), playKit: try wire(#"{"mistakeCooldownSec":9}"#)), 0)
        XCTAssertEqual(PlayKitMistakeCooldownSource.seconds(segment: try wire(#"{"mistakeCooldownSec":99}"#)), 30)
        XCTAssertEqual(PlayKitMistakeCooldownSource.seconds(segment: try wire(#"{}"#)), 0)
    }

    func testCooldownStartsOnlyOnANewJudgedWrongAnswer() {
        XCTAssertTrue(PlayKitMistakeCooldownSource.isNewMistake(previousAttempts: 0, attempts: 1, passed: false, finished: false))
        XCTAssertFalse(PlayKitMistakeCooldownSource.isNewMistake(previousAttempts: nil, attempts: 1, passed: false, finished: false))
        XCTAssertFalse(PlayKitMistakeCooldownSource.isNewMistake(previousAttempts: 1, attempts: 1, passed: false, finished: false))
        XCTAssertFalse(PlayKitMistakeCooldownSource.isNewMistake(previousAttempts: 1, attempts: 2, passed: true, finished: false))
        XCTAssertFalse(PlayKitMistakeCooldownSource.isNewMistake(previousAttempts: 1, attempts: 2, passed: false, finished: true))
    }

    // mistake-cooldown.js startCooldown: pct = round(left / total * 100), clears at 0.
    func testCooldownClockTicksDownToZero() {
        var clock = PlayKitCooldownClock()
        clock.start(3)
        XCTAssertEqual(clock.left, 3); XCTAssertEqual(clock.percent, 100)
        clock.tick(); XCTAssertEqual(clock.percent, 67)
        clock.tick(); XCTAssertEqual(clock.percent, 33)
        clock.tick(); XCTAssertFalse(clock.active); XCTAssertEqual(clock.percent, 0)
        clock.start(45); XCTAssertEqual(clock.left, 30)
        clock.clear(); XCTAssertFalse(clock.active)
        clock.start(0); XCTAssertFalse(clock.active)
    }

    // referenceUrlOf: seg.referenceImage → seg.remoteFallbackImage → playKit.remoteFallbackImage
    func testReferenceImageFallsBackToPlayKitRemoteFallback() throws {
        let kit = try wire(#"{"remoteFallbackImage":"https://example.invalid/root.jpg"}"#)
        XCTAssertEqual(PlayKitReferenceImage.source(in: try wire(#"{"referenceImage":"a"}"#), playKit: kit), "a")
        XCTAssertEqual(PlayKitReferenceImage.source(in: try wire(#"{"remoteFallbackImage":"b"}"#), playKit: kit), "b")
        XCTAssertEqual(PlayKitReferenceImage.source(in: try wire(#"{}"#), playKit: kit), "https://example.invalid/root.jpg")
        XCTAssertNil(PlayKitReferenceImage.source(in: try wire(#"{}"#), playKit: .null))
    }

    // playkit-hangman overLimit: non-blank code points > editable cells.
    func testHangmanOverLimitCountsNonBlankCharacters() throws {
        let segment = try wire(#"{"slots":[{"i":0,"kind":"BLANK"},{"i":1,"kind":"BLANK"},{"i":2,"kind":"PREFILLED","ch":"城"}]}"#)
        let projection = PlayKitHangmanProjection(segment: segment)
        XCTAssertEqual(projection.blankCount, 2)
        XCTAssertFalse(projection.overLimit("城 瘾"))
        XCTAssertTrue(projection.overLimit("城瘾啊"))
        XCTAssertEqual(projection.stationFeedback(passText: "[手写] 解开了"), "")
    }

    // kitDraft: per (account, run, node, kind); empty drafts are dropped.
    func testKitDraftStoreIsScopedAndDropsEmpty() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PlayKitG5KitParityTests"))
        defaults.removePersistentDomain(forName: "PlayKitG5KitParityTests")
        let store = PlayKitDraftStore(defaults: defaults)
        XCTAssertNil(PlayKitDraftStore.key(account: nil, sessionID: 1, nodeID: 2, kind: .note))
        let a = try XCTUnwrap(PlayKitDraftStore.key(account: "cn.7", sessionID: 1, nodeID: 2, kind: .note))
        let b = try XCTUnwrap(PlayKitDraftStore.key(account: "cn.8", sessionID: 1, nodeID: 2, kind: .note))
        XCTAssertNotEqual(a, b)
        store.save(note: "留一句", key: a)
        XCTAssertEqual(store.note(a), "留一句"); XCTAssertNil(store.note(b))
        store.save(note: "", key: a); XCTAssertNil(store.note(a))
        let p = try XCTUnwrap(PlayKitDraftStore.key(account: "cn.7", sessionID: 1, nodeID: 2, kind: .profile))
        store.save(answers: ["q1": "猫", "q2": ""], key: p)
        XCTAssertEqual(store.answers(p), ["q1": "猫"])
        store.drop(p); XCTAssertNil(store.answers(p))
    }

    // wave2 client-capabilities.js FEATURES declares qa.table; the evidence table view renders it.
    func testClientDeclaresEvidenceTable() {
        XCTAssertTrue(PlayClientCapabilities.keys.contains("qa.table"))
    }

    // QaEvidenceTableSupport.validate: table allows 2–12 options, single select only, rules need a table.
    func testEvidenceTableQAValidation() throws {
        func qa(_ json: String) throws -> [String: PlayWireValue] { try XCTUnwrap(try wire(json).object) }
        let rows = (1...6).map { #"{"id":"r\#($0)","cells":["甲","\#($0)"]}"# }.joined(separator: ",")
        let options = (1...6).map { #"{"id":"r\#($0)","label":"第\#($0)行","correct":\#($0 == 3)}"# }.joined(separator: ",")
        let valid = #"{"enabled":true,"mode":"PICK","title":"谁在说谎","options":[\#(options)],"table":{"columns":["人","时间"],"rows":[\#(rows)]},"rules":[{"k":"A","t":"只有一人说谎"}]}"#
        XCTAssertNoThrow(try ContentContractV1.validateQA(try qa(valid)))
        XCTAssertThrowsError(try ContentContractV1.validateQA(try qa(valid.replacingOccurrences(of: #""mode":"PICK""#, with: #""mode":"PICK","multi":true"#))))
        XCTAssertThrowsError(try ContentContractV1.validateQA(try qa(valid.replacingOccurrences(of: #""columns":["人","时间"]"#, with: #""columns":["人"]"#))))
        let noTable = #"{"enabled":true,"mode":"PICK","title":"t","options":[{"id":"a","label":"A","correct":true},{"id":"b","label":"B"}],"rules":[{"k":"A","t":"x"}]}"#
        XCTAssertThrowsError(try ContentContractV1.validateQA(try qa(noTable)))
    }

    // playkit-compass: SUBMIT_COMPASS may carry a fresh attemptId (sensor-contract withAttempt).
    func testCompassSubmitAcceptsAttemptID() throws {
        XCTAssertTrue(PlayKitChallengeAttempt.kinds.contains(.compass))
        XCTAssertEqual(PlayKitChallengeAttempt.fresh(current: .integer(7), atRunStart: 6), 7)
        XCTAssertNil(PlayKitChallengeAttempt.fresh(current: .integer(7), atRunStart: 7))
    }
}
